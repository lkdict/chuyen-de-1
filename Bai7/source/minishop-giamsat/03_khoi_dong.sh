#!/usr/bin/env bash
# Dung (hoac dung lai) MiniShop Bai 7.
#   bash 03_khoi_dong.sh                    ban giam sat (docker-compose.yml), GIU du lieu CSDL va nhat ky neu da co
#   bash 03_khoi_dong.sh truoc              ban gia co cua Bai 6 (docker-compose.truoc.yml) de do "truoc"
#   bash 03_khoi_dong.sh --xoa-du-lieu      XOA volume CSDL va nhat ky (dbdata, nhatky_*, giamsat_dl) roi dung lai
# Chi bao "dang chay" khi docker compose up thanh cong va moi dich vu da running/healthy;
# loi khoi dong tra ma loi khac 0 (khong de loi trien khai bien thanh ket qua kiem thu sai).
set -euo pipefail
cd "$(dirname "$0")"
MODE=sau; XOA=0
for a in "$@"; do
  case "$a" in
    truoc) MODE=truoc ;;
    --xoa-du-lieu) XOA=1 ;;
    *) echo "Dung: bash 03_khoi_dong.sh [truoc] [--xoa-du-lieu]"; exit 2 ;;
  esac
done
[ -f pki/out/jwt/jwt_private.pem ] || { echo "Chua co khoa: chay bash 01_tao_pki.sh truoc."; exit 1; }

# Dung ban dang chay cua ca hai kieu trien khai (dung chung ten du an, cong, volume dbdata).
# Khong dung -v: volume du lieu va nhat ky (bang chung!) duoc giu, tru khi chon --xoa-du-lieu.
docker compose -f docker-compose.truoc.yml --profile tools down --remove-orphans >/dev/null 2>&1 || true
docker compose -f docker-compose.yml --profile tools down --remove-orphans >/dev/null 2>&1 || true
rm -f .che_do
if [ "$XOA" = 1 ]; then
  echo "CANH BAO: xoa volume CSDL va nhat ky cua lab; CSDL se duoc tao lai tu db/init.sql."
  docker volume rm minishop_dbdata minishop_nhatky_api minishop_nhatky_web minishop_giamsat_dl >/dev/null 2>&1 || true
fi

[ -f secrets/db_password ] || { echo "Chua co bi mat: chay bash 02_tao_bimat.sh truoc."; exit 1; }
if [ "$MODE" = truoc ]; then F=docker-compose.truoc.yml; DV="web api db cache"
else F=docker-compose.yml; DV="web api db cache giamsat"; fi

LOG=$(mktemp)
if ! docker compose -f "$F" up -d --build --wait --wait-timeout 180 $DV >"$LOG" 2>&1; then
  grep -v "^ *\(Network\|Volume\|Container\|Image\)" "$LOG" | tail -n 20 || true
  rm -f "$LOG"
  docker compose -f "$F" ps -a --format "table {{.Service}}\t{{.State}}\t{{.Status}}" || true
  echo "LOI: khoi dong $F that bai - xem 'docker compose -f $F logs'. Chua chay kiem thu."
  exit 1
fi
rm -f "$LOG"
echo "$F" > .che_do                       # 04_kiemthu.sh doc tep nay
docker compose -f "$F" ps --format "table {{.Service}}\t{{.State}}\t{{.Status}}"
echo "Dang chay: $F"
