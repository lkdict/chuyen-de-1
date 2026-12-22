"""MiniShop API - ban "trien khai voi" cho Bai 1.

API dung chung cho website, app mobile va doi tac giao van.
Co y chua loi trien khai de nguoi hoc khao sat; chi chay trong lab.
"""
import os

import psycopg
import redis
from flask import Flask, abort, jsonify, request

app = Flask(__name__)
DB_URL = os.environ["DATABASE_URL"]
cache = redis.Redis.from_url(os.environ["REDIS_URL"])


def query(sql, params=()):
    with psycopg.connect(DB_URL) as conn, conn.cursor() as cur:
        cur.execute(sql, params)
        cols = [c.name for c in cur.description]
        return [dict(zip(cols, row)) for row in cur.fetchall()]


@app.get("/api/health")
def health():
    return {"status": "ok", "service": "minishop-api", "version": "0.1.0"}


@app.get("/api/products")
def products():
    return jsonify(query("SELECT id, name, price FROM products ORDER BY id"))


@app.post("/api/cart/<session_id>")
def add_to_cart(session_id):
    item = request.get_json(force=True)
    cache.rpush(f"cart:{session_id}", f"{item['product_id']}:{item.get('qty', 1)}")
    return {"ok": True}


@app.get("/api/orders/<int:order_id>")
def order(order_id):
    # Chua kiem tra nguoi goi co so huu don hang khong (se xu ly o Bai 4).
    rows = query(
        "SELECT o.id, c.full_name, c.phone, c.address, o.total, o.status "
        "FROM orders o JOIN customers c ON c.id = o.customer_id WHERE o.id = %s",
        (order_id,),
    )
    if not rows:
        abort(404)
    return rows[0]


@app.get("/api/partner/shipments")
def shipments():
    # Doi tac giao van xac thuc bang mot khoa dung chung.
    if request.headers.get("X-Api-Key") != os.environ["PARTNER_API_KEY"]:
        abort(401)
    return jsonify(query(
        "SELECT o.id AS order_id, c.full_name, c.address, c.phone "
        "FROM orders o JOIN customers c ON c.id = o.customer_id "
        "WHERE o.status = 'paid'"))


@app.get("/api/debug/config")
def debug_config():
    # LOI TRIEN KHAI: endpoint go loi quen tat khi dua len moi truong that.
    if os.environ.get("APP_DEBUG") != "1":
        abort(404)
    return {k: v for k, v in os.environ.items()
            if k.startswith(("DATABASE", "REDIS", "PAYMENT", "PARTNER", "POSTGRES"))}
