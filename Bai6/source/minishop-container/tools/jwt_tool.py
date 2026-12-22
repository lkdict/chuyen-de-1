#!/usr/bin/env python3
"""Cong cu JWT cho lab Bai 4 (chay trong may tools).
  jwt_tool decode <token>                 xem header va payload (KHONG xac minh)
  jwt_tool none <sub> <role>              token alg=none (khong chu ky)
  jwt_tool forge <sub> <role>             token ES256 ky bang mot khoa la (khong phai khoa MiniShop)
  jwt_tool webhook <body> [lech_giay]     tao header X-Signature cho webhook thanh toan
"""
import base64, hashlib, hmac, json, os, sys, time

import jwt
from cryptography.hazmat.primitives.asymmetric import ec

ISS, AUD = "https://shop.minishop.lab", "minishop-api"
# Bi mat webhook: doc tu tep neu co (Bai 6), neu khong dung gia tri lab cua Bai 4-5.
_f = os.environ.get("PAYMENT_WEBHOOK_SECRET_FILE")
WEBHOOK_SECRET = open(_f, "rb").read().strip() if _f else b"demo_whsec_lab_0000000000000000"


def b64(d):
    return base64.urlsafe_b64encode(json.dumps(d, separators=(",", ":")).encode()).rstrip(b"=").decode()


def payload(sub, role):
    now = int(time.time())
    return {"iss": ISS, "aud": AUD, "sub": sub, "role": role, "iat": now, "exp": now + 900}


cmd = sys.argv[1] if len(sys.argv) > 1 else ""
if cmd == "decode":
    t = sys.argv[2]
    print(json.dumps(jwt.get_unverified_header(t)))
    print(json.dumps(jwt.decode(t, options={"verify_signature": False})))
elif cmd == "none":
    print(b64({"alg": "none", "typ": "at+jwt"}) + "." + b64(payload(sys.argv[2], sys.argv[3])) + ".")
elif cmd == "forge":
    key = ec.generate_private_key(ec.SECP256R1())
    print(jwt.encode(payload(sys.argv[2], sys.argv[3]), key, algorithm="ES256", headers={"typ": "at+jwt"}))
elif cmd == "webhook":
    body = sys.argv[2].encode()
    ts = int(time.time()) - (int(sys.argv[3]) if len(sys.argv) > 3 else 0)
    sig = hmac.new(WEBHOOK_SECRET, f"{ts}.".encode() + body, hashlib.sha256).hexdigest()
    print(f"t={ts},v1={sig}")
else:
    print(__doc__)
    sys.exit(1)
