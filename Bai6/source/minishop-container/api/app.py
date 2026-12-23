"""MiniShop API (Bai 4-6): xac thuc, phan quyen, webhook co chu ky, tim kiem san pham,
khoa tam tai khoan khi dang nhap sai nhieu lan. Bai 6 khong doi logic, chi doi cach trien khai.
"""
import hmac
import os
import hashlib
import time

import jwt
from flask import Flask, abort, jsonify, request

from common import (AUDIENCE, ISSUER, PUBLIC_KEY, WEBHOOK_SECRET, cache, issue_token,
                    query, verify_password)

app = Flask(__name__)
LOCKOUT = os.environ.get("LOGIN_LOCKOUT", "on") == "on"
MAX_FAIL, WINDOW = 5, 900          # cua so CO DINH 15 phut tu lan sai dau; du 5 lan -> chan toi het cua so (<= 15 phut)
EDITABLE = {"full_name", "phone", "address"}          # [API3] danh sach truong duoc phep sua
PROFILE = "id, full_name, phone, address, email, role"  # [API3] danh sach truong duoc tra ve


def claims():
    auth = request.headers.get("Authorization", "")
    if not auth.startswith("Bearer "):
        abort(401)
    token = auth[7:]
    try:
        if jwt.get_unverified_header(token).get("typ") != "at+jwt":   # RFC 9068
            abort(401)
        # [API2] Xac minh day du theo RFC 8725: co dinh thuat toan, kiem tra iss, aud, exp.
        return jwt.decode(token, PUBLIC_KEY, algorithms=["ES256"], audience=AUDIENCE,
                          issuer=ISSUER, options={"require": ["exp", "iat", "sub", "iss", "aud"]})
    except jwt.PyJWTError:
        abort(401)


@app.get("/api/health")
def health():
    return {"status": "ok", "service": "minishop-api", "version": "0.6.0"}


@app.get("/api/products")
def products():
    limit = min(max(request.args.get("limit", 20, type=int), 1), 50)   # [API4] chan tren
    q = request.args.get("q", "")[:100]
    # Truy van tham so hoa: chuoi "1' OR '1'='1" chi la mot tu khoa tim kiem, khong phai SQL.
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
    key = f"login_fail:{email}"
    # Dem theo TAI KHOAN (ke ca email khong ton tai, de khong lo tai khoan nao co that).
    if LOCKOUT and int(cache.get(key) or 0) >= MAX_FAIL:
        return {"error": "too_many_attempts"}, 429, {"Retry-After": str(max(cache.ttl(key), 1))}
    rows = query("SELECT id, role, password_hash FROM customers WHERE email = %s", (email,))
    if not rows or not verify_password(body.get("password", ""), rows[0]["password_hash"]):
        if LOCKOUT:
            pipe = cache.pipeline()
            pipe.incr(key)
            pipe.expire(key, WINDOW, nx=True)
            pipe.execute()
        abort(401)                                  # cung mot loi cho ca sai email va sai mat khau
    cache.delete(key)
    return {"access_token": issue_token(rows[0]), "token_type": "Bearer", "expires_in": 900}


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
        return {"error": "field_not_allowed", "fields": denied}, 400
    for field in EDITABLE & set(body):
        query(f"UPDATE customers SET {field} = %s WHERE id = %s", (str(body[field]), c["sub"]))
    return {"ok": True}


@app.get("/api/orders/<int:order_id>")
def order(order_id):
    c = claims()
    # [API1] Chi tra don hang cua chinh nguoi goi; don cua nguoi khac tra 404 nhu khong ton tai.
    rows = query("SELECT o.id, c.full_name, c.phone, c.address, o.total, o.status "
                 "FROM orders o JOIN customers c ON c.id = o.customer_id "
                 "WHERE o.id = %s AND o.customer_id = %s", (order_id, c["sub"]))
    if not rows:
        abort(404)
    return rows[0]


@app.get("/api/admin/orders")
def admin_orders():
    if claims().get("role") != "admin":             # [API5] kiem tra vai tro o phia may chu
        abort(403)
    return jsonify(query("SELECT o.id, c.full_name, c.phone, o.total, o.status, o.partner "
                         "FROM orders o JOIN customers c ON c.id = o.customer_id ORDER BY o.id"))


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
        abort(403)
    # [API1] Doi tac chi thay don duoc giao cho chinh minh.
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
        abort(401)
    expected = hmac.new(WEBHOOK_SECRET, f"{ts}.".encode() + raw, hashlib.sha256).hexdigest()
    if not hmac.compare_digest(expected, parts.get("v1", "")) or abs(time.time() - ts) > 300:
        abort(401)
    body = request.get_json(force=True)
    if body.get("status") not in {"paid", "failed"}:
        abort(400)
    query("UPDATE orders SET status = %s WHERE id = %s", (body["status"], int(body["order_id"])))
    return {"ok": True}
