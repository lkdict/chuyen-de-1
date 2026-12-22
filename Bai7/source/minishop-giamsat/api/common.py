"""Ham dung chung cua API MiniShop (tu Bai 4). Bai 6: doc bi mat tu tep thay vi bien moi truong."""
import base64
import hashlib
import hmac
import os
import time
import uuid

import jwt
from cryptography.hazmat.primitives import serialization
import psycopg
import redis


def secret(name):
    """Doc bi mat tu tep (bien NAME_FILE, vi du /run/secrets/...) neu co; neu khong thi tu bien
    moi truong NAME (cach cu cua Bai 1-5, chi giu de do "truoc" trong Bai 6)."""
    path = os.environ.get(name + "_FILE")
    if path:
        with open(path, encoding="utf-8") as f:
            return f.read().strip()
    return os.environ[name]


DB_URL = secret("DATABASE_URL")
cache = redis.Redis.from_url(secret("REDIS_URL"))
ISSUER = os.environ["JWT_ISSUER"]          # cau hinh, khong phai bi mat
AUDIENCE = os.environ["JWT_AUDIENCE"]
WEBHOOK_SECRET = secret("PAYMENT_WEBHOOK_SECRET").encode()

with open(os.environ.get("JWT_PRIVATE_KEY_FILE", "/run/secrets/jwt_private.pem"), "rb") as f:
    PRIVATE_KEY = f.read()
PUBLIC_KEY = serialization.load_pem_private_key(PRIVATE_KEY, password=None).public_key()


def query(sql, params=()):
    with psycopg.connect(DB_URL) as conn, conn.cursor() as cur:
        cur.execute(sql, params)
        if cur.description is None:
            return []
        cols = [c.name for c in cur.description]
        return [dict(zip(cols, row)) for row in cur.fetchall()]


def verify_password(password, stored):
    """Kiem tra mat khau theo dinh dang pbkdf2_sha256$vong$salt$bam."""
    try:
        algo, rounds, salt, digest = stored.split("$")
    except (AttributeError, ValueError):
        return False
    if algo != "pbkdf2_sha256":
        return False
    calc = hashlib.pbkdf2_hmac("sha256", password.encode(), base64.b64decode(salt), int(rounds))
    return hmac.compare_digest(calc, base64.b64decode(digest))


def issue_token(customer, token_version=0):
    """Cap access token JWT ky ES256, song 15 phut (RFC 9068: typ at+jwt).
    tv = phien ban phien cua tai khoan luc cap (Bai 7: thu hoi = tang phien ban)."""
    now = int(time.time())
    claims = {"iss": ISSUER, "aud": AUDIENCE, "sub": str(customer["id"]),
              "role": customer["role"], "iat": now, "exp": now + 900,
              "jti": uuid.uuid4().hex, "tv": int(token_version)}
    return jwt.encode(claims, PRIVATE_KEY, algorithm="ES256",
                      headers={"typ": "at+jwt", "kid": "minishop-2026"})
