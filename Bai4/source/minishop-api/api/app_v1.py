"""MiniShop API - ban "truoc" cua Bai 4: da co dang nhap va JWT nhung CO Y CHUA LOI.
Moi loi danh dau [APIx] theo OWASP API Security Top 10 (2023). Chi chay trong lab.
"""
from flask import Flask, abort, jsonify, request

from common import cache, issue_token, query, verify_password

app = Flask(__name__)
COLUMNS = {"full_name", "phone", "address", "email", "password_hash", "role"}


def claims():
    import jwt
    auth = request.headers.get("Authorization", "")
    if not auth.startswith("Bearer "):
        abort(401)
    # [API2] "Giai ma" thay vi "xac minh": khong kiem tra chu ky, thuat toan, iss, aud, exp.
    return jwt.decode(auth[7:], options={"verify_signature": False})


@app.get("/api/health")
def health():
    return {"status": "ok", "service": "minishop-api", "version": "0.4.0-v1"}


@app.get("/api/products")
def products():
    limit = request.args.get("limit", "20")          # [API4] khong gioi han so ban ghi
    return jsonify(query("SELECT id, name, price FROM products ORDER BY id LIMIT %s", (limit,)))


@app.post("/api/cart/<session_id>")
def add_to_cart(session_id):
    item = request.get_json(force=True)
    cache.rpush(f"cart:{session_id}", f"{item['product_id']}:{item.get('qty', 1)}")
    return {"ok": True}


@app.post("/api/auth/login")
def login():
    body = request.get_json(force=True)
    rows = query("SELECT id, role, password_hash FROM customers WHERE email = %s",
                 (body.get("email", ""),))
    if not rows or not verify_password(body.get("password", ""), rows[0]["password_hash"]):
        abort(401)
    return {"access_token": issue_token(rows[0]), "token_type": "Bearer", "expires_in": 900}


@app.get("/api/me")
def me():
    c = claims()
    # [API3] Tra ca bang ghi: lo password_hash va cac truong noi bo.
    return query("SELECT * FROM customers WHERE id = %s", (c["sub"],))[0]


@app.patch("/api/me")
def update_me():
    c = claims()
    body = request.get_json(force=True)
    for field, value in body.items():
        if field in COLUMNS:                        # [API3] gan hang loat: sua duoc ca "role"
            query(f"UPDATE customers SET {field} = %s WHERE id = %s", (value, c["sub"]))
    return {"ok": True}


@app.get("/api/orders/<int:order_id>")
def order(order_id):
    claims()
    # [API1] Khong kiem tra don hang co thuoc nguoi goi khong (BOLA/IDOR).
    rows = query("SELECT o.id, c.full_name, c.phone, c.address, o.total, o.status "
                 "FROM orders o JOIN customers c ON c.id = o.customer_id WHERE o.id = %s",
                 (order_id,))
    if not rows:
        abort(404)
    return rows[0]


@app.get("/api/admin/orders")
def admin_orders():
    claims()                                        # [API5] Chi kiem tra "da dang nhap", khong kiem tra vai tro
    return jsonify(query("SELECT o.id, c.full_name, c.phone, o.total, o.status, o.partner "
                         "FROM orders o JOIN customers c ON c.id = o.customer_id ORDER BY o.id"))


@app.get("/api/partner/shipments")
def shipments():
    # [API1] Doi tac nao cung thay moi don da thanh toan, ke ca don cua doi tac khac.
    return jsonify(query("SELECT o.id AS order_id, c.full_name, c.address, c.phone, o.partner "
                         "FROM orders o JOIN customers c ON c.id = o.customer_id "
                         "WHERE o.status = 'paid'"))


@app.post("/api/payments/webhook")
def payment_webhook():
    # [API10] Tin du lieu tu "cong thanh toan" ma khong kiem tra chu ky.
    body = request.get_json(force=True)
    query("UPDATE orders SET status = %s WHERE id = %s", (body["status"], body["order_id"]))
    return {"ok": True}
