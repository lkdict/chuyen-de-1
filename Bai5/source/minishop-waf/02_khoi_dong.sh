#!/usr/bin/env bash
# Dung MiniShop Bai 5 tu dau (xoa du lieu cu de ket qua lap lai duoc).
#   bash 02_khoi_dong.sh            ban Bai 5: WAF chan + gioi han tan suat + khoa tam tai khoan
#   bash 02_khoi_dong.sh phat-hien  nhu tren nhung WAF chi ghi log (DetectionOnly)
#   bash 02_khoi_dong.sh truoc      ban Bai 4: khong WAF, khong gioi han (de do "truoc")
set -euo pipefail
cd "$(dirname "$0")"
[ -f pki/out/jwt/jwt_private.pem ] || { echo "Chua co khoa: chay bash 01_tao_pki.sh truoc."; exit 1; }
docker compose down -v --remove-orphans >/dev/null 2>&1 || true
case "${1:-}" in
  truoc)
    export NGINX_CONF=nginx-bai4.conf LOGIN_LOCKOUT=off
    docker compose up -d --build web api db cache ;;
  phat-hien|"")
    export NGINX_CONF=nginx.conf LOGIN_LOCKOUT=on
    if [ "${1:-}" = "phat-hien" ]; then export WAF_MODE=DetectionOnly; else export WAF_MODE=On; fi
    docker compose up -d --build api db cache waf
    sleep 4                                   # WAF phai chay truoc de Nginx phan giai duoc ten "waf"
    docker compose up -d web ;;
  *) echo "Tham so khong hop le: ${1}"; exit 1 ;;
esac
sleep 6
docker compose ps --format "table {{.Service}}\t{{.State}}\t{{.Ports}}"
echo "Che do: ${1:-chan (On)}"
