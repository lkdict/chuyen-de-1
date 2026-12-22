#!/usr/bin/env bash
# Dung MiniShop Bai 4 tu dau (xoa du lieu cu de ket qua lap lai duoc).
#   bash 02_khoi_dong.sh          ban API da sua (sau)
#   bash 02_khoi_dong.sh v1       ban API co loi (truoc)
set -euo pipefail
cd "$(dirname "$0")"
[ -f pki/out/jwt/jwt_private.pem ] || { echo "Chua co khoa: chay bash 01_tao_pki.sh truoc."; exit 1; }
if [ "${1:-}" = "v1" ]; then export API_APP=app_v1; else export API_APP=app; fi
docker compose down -v --remove-orphans >/dev/null 2>&1 || true
docker compose up -d --build web api db cache
sleep 6
docker compose ps --format "table {{.Service}}\t{{.State}}\t{{.Ports}}"
echo "Dang chay API: $API_APP"
