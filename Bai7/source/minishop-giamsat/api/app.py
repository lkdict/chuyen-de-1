"""MiniShop API (Bai 4-7): xac thuc, phan quyen, webhook co chu ky, khoa tam tai khoan.
Bai 7 them: ghi su kien an ninh (nhatky.py), thao tac quan tri doi trang thai don co ghi vet,
thu hoi phien (token) va khoa quan tri tai khoan khi ung pho su co. Cac tinh nang nay chi bat khi GIAM_SAT=on.

Trang thai an ninh cua phien nam trong CSDL (bang phien_an_ninh), KHONG nam trong Redis: Redis o day la
cache chay tren tmpfs, mat khi container duoc tao lai; mat trang thai thu hoi = token cu dung lai duoc.
  - token_version: moi token mang "tv" = phien ban luc cap; thu hoi = tang phien ban -> MOI token cu
    (ke ca cap cung giay) bi tu choi, token cap sau do dung duoc. Khong phu thuoc do phan giai thoi gian.
  - khoa_quan_tri: chan PHAT HANH token moi (dang nhap) cho toi khi mo khoa; KHONG tu vo hieu token da cap
    -> khi nghi tai khoan bi chiem phai lam ca hai (06_ung_pho.sh ngan-chan).
Khong doc duoc trang thai (CSDL loi) -> tu choi yeu cau (503), khong "mo cua" cho token.
"""
import hmac
import hashlib
import os
import time

import jwt
from flask import Flask, abort, jsonify, request

from common import (AUDIENCE, ISSUER, PUBLIC_KEY, WEBHOOK_SECRET, cache, issue_token,
                    query, verify_password)
from nhatky import BAT as GIAM_SAT, bam_tai_khoan, su_kien

app = Flask(__name__)
LOCKOUT = os.environ.get("LOGIN_LOCKOUT", "on") == "on"
MAX_FAIL, WINDOW = 5, 900          # cua so CO DINH 15 phut tu lan sai dau; du 5 lan -> chan toi het cua so (<= 15 phut)
EDITABLE = {"full_name", "phone", "address"}          # [API3] danh sach truong duoc phep sua
PROFILE = "id, full_name, phone, address, email, role"  # [API3] danh sach truong duoc tra ve
TRANG_THAI = {"pending", "paid", "failed", "shipped", "cancelled"}
# May trang thai don. DON GIAN HOA CUA LAB: mot truong status gop trang thai thanh toan (paid/failed) va
# trang thai xu ly don (shipped/cancelled); he thong that nen tach payment_status va order_status.
# Moi ben chi duoc cac buoc chuyen cua minh - kiem tra BUOC CHUYEN, khong chi kiem gia tri co trong danh sach.
CHUYEN_WEBHOOK = {("pending", "paid"), ("pending", "failed")}            # cong thanh toan
CHUYEN_QUAN_TRI = {("paid", "shipped"), ("paid", "cancelled"),           # quan tri vien: giao van, huy
                   ("pending", "cancelled"), ("failed", "cancelled")}


def doi_trang_thai(order_id, cu, moi):
    """Compare-and-set: chi ghi neu don VAN o trang thai 'cu' (hai thao tac dong thoi khong ghi de nhau).
    Gioi han: su kien nhat ky ghi SAU khi CSDL da cap nhat, ngoai giao dich - neu ghi nhat ky loi thi thay doi
    van con ma khong co vet (xem muc gioi han cua nhat ky kiem toan trong Bai 7)."""
    return bool(query("UPDATE orders SET status = %s WHERE id = %s AND status = %s RETURNING id",
                      (moi, order_id, cu)))

if GIAM_SAT:   # tao bang trang thai phien neu chua co (CSDL tao tu init.sql cu van dung duoc)
    for _ in range(5):       # nhieu worker cung tao bang -> co the va cham, thu lai
        try:
            query("CREATE TABLE IF NOT EXISTS phien_an_ninh (customer_id INTEGER PRIMARY KEY REFERENCES "
                  "customers(id), token_version INTEGER NOT NULL DEFAULT 0, "
                  "khoa_quan_tri BOOLEAN NOT NULL DEFAULT FALSE, cap_nhat TIMESTAMPTZ NOT NULL DEFAULT now())")
            break
        except Exception:                               # noqa: BLE001
            time.sleep(0.5)


def trang_thai_phien(customer_id):
    """(token_version, khoa_quan_tri) cua tai khoan; loi CSDL -> 503 (fail closed)."""
    try:
        r = query("SELECT token_version, khoa_quan_tri FROM phien_an_ninh WHERE customer_id = %s", (customer_id,))
    except Exception:                                   # noqa: BLE001 - moi loi deu tu choi
        abort(503)
    return (r[0]["token_version"], r[0]["khoa_quan_tri"]) if r else (0, False)


def claims():
    auth = request.headers.get("Authorization", "")
    if not auth.startswith("Bearer "):
        abort(401)
    token = auth[7:]
    try:
        if jwt.get_unverified_header(token).get("typ") != "at+jwt":   # RFC 9068
            abort(401)
        # [API2] Xac minh day du theo RFC 8725: co dinh thuat toan, kiem tra iss, aud, exp.
        c = jwt.decode(token, PUBLIC_KEY, algorithms=["ES256"], audience=AUDIENCE,
                       issuer=ISSUER, options={"require": ["exp", "iat", "sub", "iss", "aud"]})
    except jwt.PyJWTError:
        abort(401)
    if GIAM_SAT:
        # Thu hoi (Bai 7): token mang phien ban cu hon phien ban hien tai cua tai khoan -> tu choi.
        if int(c.get("tv", 0)) != trang_thai_phien(int(c["sub"]))[0]:
            su_kien("authn_token_reuse", "CRITICAL", nguoi_dung=c["sub"], token_id=c.get("jti", "-"),
                    ket_qua=401, ly_do="token_da_thu_hoi")
            abort(401)
    return c


@app.get("/api/health")
def health():
    return {"status": "ok", "service": "minishop-api", "version": "0.7.0"}


@app.get("/api/products")
def products():
    limit = min(max(request.args.get("limit", 20, type=int), 1), 50)   # [API4] chan tren
    q = request.args.get("q", "")[:100]
    return jsonify(query("SELECT id, name, price FROM products WHERE name ILIKE %s "
                         "ORDER BY id LIMIT %s", (f"%{q}%", limit)))


@app.post("/api/cart/<session_id>")
def add_to_cart(session_id):
    item = request.get_json(force=True)
    cache.rpush(f"cart:{session_id}", f"{int(item['product_id'])}:{int(item.get('qty', 1))}")
    return {"ok": True}


@app.post("/api/auth/login")
def login():
    body = request.get_json(force=True)
    email = str(body.get("email", "")).strip().lower()
    tk = bam_tai_khoan(email)
    key = f"login_fail:{email}"
    if LOCKOUT and int(cache.get(key) or 0) >= MAX_FAIL:
        su_kien("authn_login_lock", "WARN", tai_khoan_bam=tk, ly_do="maxretries", ket_qua=429)
        return {"error": "too_many_attempts"}, 429, {"Retry-After": str(max(cache.ttl(key), 1))}
    rows = query("SELECT id, role, password_hash FROM customers WHERE email = %s", (email,))
    tv, bi_khoa = trang_thai_phien(rows[0]["id"]) if (GIAM_SAT and rows) else (0, False)
    if bi_khoa:   # khoa quan tri: khong cap token moi (ke ca dung mat khau); khong tiet lo mat khau dung/sai
        su_kien("authn_login_lock", "WARN", tai_khoan_bam=tk, nguoi_dung=str(rows[0]["id"]),
                ly_do="khoa_quan_tri", ket_qua=403)
        return {"error": "account_locked"}, 403
    if not rows or not verify_password(body.get("password", ""), rows[0]["password_hash"]):
        if LOCKOUT:
            pipe = cache.pipeline()
            pipe.incr(key)
            pipe.expire(key, WINDOW, nx=True)
            pipe.execute()
        # Khong ghi mat khau da nhap, ke ca khi sai (nguoi dung hay go nham mat khau that cua dich vu khac).
        su_kien("authn_login_fail", "WARN", tai_khoan_bam=tk, ket_qua=401,
                ly_do="sai_mat_khau" if rows else "khong_co_tai_khoan")
        abort(401)
    cache.delete(key)
    token = issue_token(rows[0], tv)
    su_kien("authn_login_success", "INFO", tai_khoan_bam=tk, nguoi_dung=str(rows[0]["id"]), ket_qua=200)
    return {"access_token": token, "token_type": "Bearer", "expires_in": 900}


@app.get("/api/me")
def me():
    c = claims()
    return query(f"SELECT {PROFILE} FROM customers WHERE id = %s", (c["sub"],))[0]


@app.patch("/api/me")
def update_me():
    c = claims()
    body = request.get_json(force=True)
    denied = sorted(set(body) - EDITABLE)
    if denied:                                      # [API3] tu choi ro rang, khong am tham bo qua
        su_kien("input_validation_fail", "WARN", nguoi_dung=c["sub"], truong=",".join(denied), ket_qua=400)
        return {"error": "field_not_allowed", "fields": denied}, 400
    for field in EDITABLE & set(body):
        query(f"UPDATE customers SET {field} = %s WHERE id = %s", (str(body[field]), c["sub"]))
    return {"ok": True}


@app.get("/api/orders/<int:order_id>")
def order(order_id):
    c = claims()
    rows = query("SELECT o.id, c.full_name, c.phone, c.address, o.total, o.status "
                 "FROM orders o JOIN customers c ON c.id = o.customer_id "
                 "WHERE o.id = %s AND o.customer_id = %s", (order_id, c["sub"]))
    if not rows:
        # Tra 404 cho nguoi goi (khong lo don co ton tai), nhung nhat ky ghi la tu choi truy cap tai nguyen.
        su_kien("authz_fail", "WARN", nguoi_dung=c["sub"], tai_nguyen=f"order:{order_id}", ket_qua=404)
        abort(404)
    return rows[0]


def yeu_cau_admin():
    c = claims()
    if c.get("role") != "admin":                    # [API5] kiem tra vai tro o phia may chu
        su_kien("authz_fail", "CRITICAL", nguoi_dung=c["sub"], tai_nguyen="admin", ket_qua=403)
        abort(403)
    return c


@app.get("/api/admin/orders")
def admin_orders():
    c = yeu_cau_admin()
    # Ghi vet SAU khi truy van xong: ket_qua=200 chi khi du lieu DA lay duoc (kem so ban ghi tra ve);
    # loi CSDL sau buoc phan quyen ghi ket_qua=503, khong bao "thanh cong" cho thao tac chua hoan tat.
    try:
        rows = query("SELECT o.id, c.full_name, c.phone, o.total, o.status, o.partner "
                     "FROM orders o JOIN customers c ON c.id = o.customer_id ORDER BY o.id")
    except Exception:
        su_kien("authz_admin", "WARN", nguoi_dung=c["sub"], hanh_dong="xem_danh_sach_don",
                ly_do="loi_csdl_sau_phan_quyen", ket_qua=503)
        abort(503)
    su_kien("authz_admin", "WARN", nguoi_dung=c["sub"], hanh_dong="xem_danh_sach_don", so_ban_ghi=len(rows), ket_qua=200)
    return jsonify(rows)


@app.patch("/api/admin/orders/<int:order_id>")
def admin_update_order(order_id):
    c = yeu_cau_admin()
    moi = str(request.get_json(force=True).get("status", ""))
    if moi not in TRANG_THAI:
        su_kien("input_validation_fail", "WARN", nguoi_dung=c["sub"], truong="status", ket_qua=400)
        abort(400)
    cu = query("SELECT status FROM orders WHERE id = %s", (order_id,))
    if not cu:
        abort(404)
    cu = cu[0]["status"]
    if (cu, moi) not in CHUYEN_QUAN_TRI or not doi_trang_thai(order_id, cu, moi):
        su_kien("input_validation_fail", "WARN", nguoi_dung=c["sub"], truong="status", tai_nguyen=f"order:{order_id}",
                truoc=cu, sau=moi, ly_do="chuyen_trang_thai_khong_hop_le", ket_qua=409)
        return jsonify(error="invalid_transition", status=cu), 409
    # T7 (Bai 1): ai doi, doi cai gi, tu gia tri nao sang gia tri nao.
    su_kien("authz_admin", "WARN", nguoi_dung=c["sub"], hanh_dong="doi_trang_thai_don",
            tai_nguyen=f"order:{order_id}", truoc=cu, sau=moi, ket_qua=200)
    return {"ok": True}


@app.post("/api/admin/customers/<int:customer_id>/revoke-sessions")
def admin_revoke(customer_id):
    """Quan tri vien cham dut moi phien (token) cua mot tai khoan (ASVS 7.4.5)."""
    c = yeu_cau_admin()
    if not GIAM_SAT:
        abort(404)
    if not query("SELECT id FROM customers WHERE id = %s", (customer_id,)):
        abort(404)
    query("INSERT INTO phien_an_ninh (customer_id, token_version) VALUES (%s, 1) ON CONFLICT (customer_id) "
          "DO UPDATE SET token_version = phien_an_ninh.token_version + 1, cap_nhat = now()", (customer_id,))
    su_kien("authz_admin", "WARN", nguoi_dung=c["sub"], hanh_dong="thu_hoi_phien",
            tai_nguyen=f"customer:{customer_id}", ket_qua=200)
    return {"ok": True}


def partner_from_dn(dn):
    """Lay CN tu Subject cua chung thu client do Nginx chuyen sang (vd 'CN=giaohangnhanh,O=...')."""
    for part in dn.split(","):
        key, _, value = part.strip().partition("=")
        if key == "CN" and value:
            return value
    return None


@app.get("/api/partner/shipments")
def shipments():
    partner = partner_from_dn(request.headers.get("X-Client-DN", ""))
    if not partner:
        su_kien("authz_fail", "WARN", tai_nguyen="partner", ket_qua=403)
        abort(403)
    return jsonify(query("SELECT o.id AS order_id, c.full_name, c.address, c.phone, o.partner "
                         "FROM orders o JOIN customers c ON c.id = o.customer_id "
                         "WHERE o.status = 'paid' AND o.partner = %s", (partner,)))


@app.post("/api/payments/webhook")
def payment_webhook():
    # [API10] Kiem tra chu ky HMAC-SHA256 va thoi diem gui (chong phat lai), header dang
    # X-Signature: t=<unix>,v1=<hex(HMAC(secret, "<t>.<body>"))>
    raw = request.get_data()
    parts = dict(p.split("=", 1) for p in request.headers.get("X-Signature", "").split(",") if "=" in p)
    try:
        ts = int(parts.get("t", ""))
    except ValueError:
        ts = None
    # Ly do that bai giup dieu tra (lech dong ho, doi bi mat, gui lai muon...) - khong ghi chu ky hay bi mat.
    if ts is None:
        ly_do = "thieu_thoi_diem"
    elif abs(time.time() - ts) > 300:
        ly_do = "ngoai_cua_so_thoi_gian"
    elif not hmac.compare_digest(hmac.new(WEBHOOK_SECRET, f"{ts}.".encode() + raw, hashlib.sha256).hexdigest(),
                                 parts.get("v1", "")):
        ly_do = "sai_chu_ky"
    else:
        ly_do = None
    if ly_do:
        # Su kien rieng cua MiniShop (khong co trong OWASP Logging Vocabulary).
        su_kien("webhook_signature_fail", "WARN", ly_do=ly_do, ket_qua=401)
        abort(401)
    # Chu ky hop le moi chi chung minh: cong thanh toan gui, noi dung khong bi sua, gui trong 5 phut.
    # KHONG chung minh su kien hop ly ve nghiep vu -> kiem tra them buoc chuyen trang thai.
    body = request.get_json(force=True)
    moi = body.get("status")
    try:
        oid = int(body.get("order_id"))
    except (TypeError, ValueError):
        abort(400)
    if moi not in {"paid", "failed"}:
        abort(400)
    cu = query("SELECT status FROM orders WHERE id = %s", (oid,))
    if not cu:
        su_kien("payment_state_conflict", "WARN", tai_nguyen=f"order:{oid}", ly_do="khong_co_don", ket_qua=404)
        abort(404)
    cu = cu[0]["status"]
    if cu == moi:
        # Cong gui lai cung ket qua (thu lai khi mat phan hoi): khong doi gi, tra 200 de cong ngung gui lai.
        # Gioi han: chong lap theo TRANG THAI, khong theo ma su kien/giao dich, khong doi chieu so tien.
        su_kien("payment_webhook_duplicate", "INFO", tai_nguyen=f"order:{oid}", sau=moi, ket_qua=200)
        return {"ok": True, "lap_lai": True}
    if (cu, moi) not in CHUYEN_WEBHOOK or not doi_trang_thai(oid, cu, moi):
        # Vd "failed" den sau "paid" (sai thu tu), hoac don da giao/huy.
        su_kien("payment_state_conflict", "WARN", tai_nguyen=f"order:{oid}", truoc=cu, sau=moi,
                ly_do="chuyen_trang_thai_khong_hop_le", ket_qua=409)
        return jsonify(error="invalid_transition"), 409
    su_kien("payment_status_change", "INFO", tai_nguyen=f"order:{oid}", truoc=cu, sau=moi, ket_qua=200)
    return {"ok": True}
