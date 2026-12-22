"""Ham dung chung cho hai ban API cua MiniShop Bai 4 (app_v1 co loi, app sua loi)."""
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

DB_URL = os.environ["DATABASE_URL"]
cache = redis.Redis.from_url(os.environ["REDIS_URL"])
ISSUER = os.environ["JWT_ISSUER"]
AUDIENCE = os.environ["JWT_AUDIENCE"]
WEBHOOK_SECRET = os.environ["PAYMENT_WEBHOOK_SECRET"].encode()

with open("/run/secrets/jwt_private.pem", "rb") as f:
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


def issue_token(customer):
    """Cap access token JWT ky ES256, song 15 phut (RFC 9068: typ at+jwt)."""
    now = int(time.time())
    claims = {"iss": ISSUER, "aud": AUDIENCE, "sub": str(customer["id"]),
              "role": customer["role"], "iat": now, "exp": now + 900,
              "jti": uuid.uuid4().hex}
    return jwt.encode(claims, PRIVATE_KEY, algorithm="ES256",
                      headers={"typ": "at+jwt", "kid": "minishop-2026"})
