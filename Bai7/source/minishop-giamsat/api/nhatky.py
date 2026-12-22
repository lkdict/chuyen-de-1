"""Ghi su kien an ninh cua MiniShop (Bai 7) thanh JSON, moi dong mot su kien.

- Ten su kien theo OWASP Logging Vocabulary (authn_login_fail, authz_fail, authz_admin...);
  su kien rieng cua MiniShop co ghi chu.
- Moi su kien tra loi: KHI NAO (thoi_gian UTC = luc su kien XAY RA tai API; luc bo thu thap NHAN
  duoc ghi rieng trong ban luu), O DAU (dich_vu, mau_duong_dan, request_id), AI (ip, nguoi_dung /
  tai_khoan_bam), CAI GI (su_kien, muc, ket_qua, ly_do, truoc/sau). Them id_su_kien (duy nhat) va
  phien_ban_schema de doi chieu khi dinh dang thay doi.
- KHONG BAO GIO ghi mat khau, token, header Authorization, bi mat webhook.
- json.dumps ma hoa ky tu xuong dong / dau ngoac kep -> du lieu do nguoi dung gui khong tao duoc
  dong nhat ky gia (chong chen nhat ky - log injection).
- Ghi nhat ky loi KHONG duoc lam hong yeu cau cua nguoi dung: loi ghi chi bao ra stderr.
"""
import hashlib
import json
import os
import re
import sys
import uuid
from datetime import datetime, timezone

from flask import has_request_context, request

BAT = os.environ.get("GIAM_SAT", "off") == "on"
TEP = os.environ.get("NHAT_KY_SU_KIEN", "/var/log/minishop/su_kien.jsonl")
DAI_TOI_DA = 200                       # cat chuoi qua dai: nhat ky khong phai noi chua du lieu tuy y
SCHEMA = "1"
RID_HOP_LE = re.compile(r"^[0-9a-f]{32}$")   # dinh dang $request_id cua Nginx (16 byte hex)


def bam_tai_khoan(email):
    """Dinh danh RUT GON (48 bit) cua tai khoan de tuong quan nhat ky, khong ghi email ro.
    Cung email -> cung gia tri, nen van dem duoc 'bao nhieu tai khoan khac nhau'.
    Khong phai an danh (ai co danh sach email thi tinh lai duoc), khong dam bao duy nhat tuyet doi,
    khong dung lam dinh danh tai khoan hay de phan quyen."""
    return "tk_" + hashlib.sha256(email.encode()).hexdigest()[:12]


def _cat(v):
    return v[:DAI_TOI_DA] if isinstance(v, str) else v


def su_kien(ten, muc="INFO", **chi_tiet):
    if not BAT:
        return
    bg = {"thoi_gian": datetime.now(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z"),
          "id_su_kien": uuid.uuid4().hex, "phien_ban_schema": SCHEMA,
          "dich_vu": "minishop-api", "su_kien": ten, "muc": muc}
    if has_request_context():
        rid = request.headers.get("X-Request-ID", "")
        bg.update({# Nginx tao request_id va GHI DE header nay; gia tri sai dinh dang khong duoc ghi nguyen van.
                   "request_id": rid if RID_HOP_LE.match(rid) else "khong-hop-le",
                   # X-Real-IP do Nginx DAT (ghi de), nen tin duoc trong mo hinh nay; API khong nhan ket noi truc tiep.
                   "ip": request.headers.get("X-Real-IP", request.remote_addr),
                   "phuong_thuc": request.method, "duong_dan": request.path,
                   # Mau duong dan (vd /api/orders/<int:order_id>): khong mang gia tri cu the trong URL.
                   "mau_duong_dan": request.url_rule.rule if request.url_rule else "-"})
    bg.update({k: _cat(v) for k, v in chi_tiet.items()})
    dong = json.dumps(bg, ensure_ascii=True, separators=(",", ":")) + "\n"
    try:
        fd = os.open(TEP, os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o644)
        try:
            os.write(fd, dong.encode())          # mot lan write voi O_APPEND: cac worker khong chen lan nhau
        finally:
            os.close(fd)
    except OSError as e:
        print(f"nhatky: khong ghi duoc su kien {ten}: {e}", file=sys.stderr)
