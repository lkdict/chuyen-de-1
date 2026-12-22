#!/usr/bin/env bash
# Dung MiniShop Bai 6 tu dau.
#   bash 03_khoi_dong.sh          trien khai gia co (docker-compose.yml)
#   bash 03_khoi_dong.sh truoc    trien khai kieu Bai 4-5 (docker-compose.truoc.yml) de do "truoc"
set -euo pipefail
cd "$(dirname "$0")"
[ -f pki/out/jwt/jwt_private.pem ] || { echo "Chua co khoa: chay bash 01_tao_pki.sh truoc."; exit 1; }
for f in docker-compose.yml docker-compose.truoc.yml; do
  docker compose -f "$f" --profile tools down -v --remove-orphans >/dev/null 2>&1 || true
done
if [ "${1:-}" = "truoc" ]; then
  F=docker-compose.truoc.yml
else
  [ -f secrets/db_password ] || { echo "Chua co bi mat: chay bash 02_tao_bimat.sh truoc."; exit 1; }
  F=docker-compose.yml
fi
echo "$F" > .che_do                       # 04_kiemthu.sh doc tep nay
docker compose -f "$F" up -d --build --wait web api db cache 2>&1 | grep -v "^ *\(Network\|Volume\|Container\|Image\)" || true
docker compose -f "$F" ps --format "table {{.Service}}\t{{.State}}\t{{.Status}}"
echo "Dang chay: $F"
