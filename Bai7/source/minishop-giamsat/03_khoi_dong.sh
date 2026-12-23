#!/usr/bin/env bash
# Dung (hoac dung lai) MiniShop Bai 7.
#   bash 03_khoi_dong.sh                    ban giam sat (docker-compose.yml), GIU du lieu CSDL va nhat ky neu da co
#   bash 03_khoi_dong.sh truoc              ban MO PHONG truoc giam sat (docker-compose.truoc.yml) de do "truoc"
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

# Moi bai dung chung ten du an Compose "minishop" (ten container on dinh cho huong dan) -> moi luc CHI MOT
# MiniShop chay. Neu dang co MiniShop cua THU MUC KHAC (vd Bai 6), dung lai thay vi tu go moi truong cua bai do.
KHAC=$(docker ps --filter label=com.docker.compose.project=minishop \
       --format '{{.Label "com.docker.compose.project.working_dir"}}' | sort -u | grep -vxF "$PWD" || true)
if [ -n "$KHAC" ]; then
  echo "Dang co MiniShop cua thu muc khac:"; printf '%s\n' "$KHAC" | sed 's/^/  /'
  echo "Go moi truong do bang script go lab cua bai tuong ung (du lieu cua bai do se mat theo script do),"
  echo "hoac chi dung (giu du lieu cua bai do): docker compose -p minishop stop"
  echo "Script nay khong tu dung/xoa moi truong cua bai khac; chi xet container DANG CHAY."
  exit 1
fi

# Dung ban dang chay cua ca hai kieu trien khai (dung chung ten du an, cong, volume dbdata).
# Khong dung -v: volume du lieu va nhat ky (bang chung!) duoc giu, tru khi chon --xoa-du-lieu.
docker compose -f docker-compose.truoc.yml --profile tools down --remove-orphans >/dev/null 2>&1 || true
docker compose -f docker-compose.yml --profile tools down --remove-orphans >/dev/null 2>&1 || true
rm -f .che_do
if [ "$XOA" = 1 ]; then
  echo "CANH BAO: xoa volume CSDL va nhat ky cua lab; CSDL se duoc tao lai tu db/init.sql."
  # Chi xoa DUNG 4 volume cua Bai 7; kiem tra tung volume: khong ton tai / da xoa / khong xoa duoc.
  docker info >/dev/null 2>&1 || { echo "LOI: khong ket noi duoc Docker daemon; chua xoa gi."; exit 2; }
  conlai=""
  for vol in minishop_b7_dbdata minishop_b7_nhatky_api minishop_b7_nhatky_web minishop_b7_giamsat_dl; do
    if ! docker volume inspect "$vol" >/dev/null 2>&1; then echo "  $vol: khong ton tai (bo qua)"
    elif docker volume rm "$vol" >/dev/null 2>&1 && ! docker volume inspect "$vol" >/dev/null 2>&1; then echo "  $vol: da xoa"
    else echo "  $vol: KHONG xoa duoc (dang duoc container nao dung?)"; conlai="$conlai $vol"; fi
  done
  if [ -n "$conlai" ]; then
    echo "LOI: chua dua moi truong ve trang thai sach (con:$conlai). Kiem tra: docker ps -a --filter volume=<ten>"; exit 1
  fi
fi

[ -f secrets/db_password ] || { echo "Chua co bi mat: chay bash 02_tao_bimat.sh truoc."; exit 1; }
if [ "$MODE" = truoc ]; then F=docker-compose.truoc.yml; DV="web api db cache"
else F=docker-compose.yml; DV="web api db cache giamsat"; fi

goi_y_mat_khau() {
  if docker compose -f "$F" logs api db 2>/dev/null | grep -qi "password authentication failed"; then
    echo "GOI Y: CSDL trong volume minishop_b7_dbdata duoc tao voi mat khau KHAC secrets/db_password hien tai"
    echo "       (vd da tao lai secrets/). PostgreSQL khong doi mat khau cua CSDL da khoi tao."
    echo "       Giu du lieu: khoi phuc secrets/ cu. Bat dau lai: bash 03_khoi_dong.sh --xoa-du-lieu (MAT du lieu lab)."
  fi
}
LOG=$(mktemp)
if ! docker compose -f "$F" up -d --build --wait --wait-timeout 180 $DV >"$LOG" 2>&1; then
  grep -v "^ *\(Network\|Volume\|Container\|Image\)" "$LOG" | tail -n 20 || true
  rm -f "$LOG"
  docker compose -f "$F" ps -a --format "table {{.Service}}\t{{.State}}\t{{.Status}}" || true
  goi_y_mat_khau
  echo "LOI: khoi dong $F that bai - xem 'docker compose -f $F logs'. Chua chay kiem thu."
  exit 1
fi
rm -f "$LOG"
# /api/health khong cham CSDL: thu them mot API doc CSDL de bat loi ket noi/mat khau ngay luc khoi dong.
if ! docker compose -f "$F" exec -T api python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:5000/api/products?limit=1', timeout=5)" >/dev/null 2>&1; then
  goi_y_mat_khau
  echo "LOI: API chay nhung khong doc duoc CSDL (/api/products loi). Chua chay kiem thu."
  exit 1
fi
echo "$F" > .che_do                       # 04_kiemthu.sh doc tep nay
docker compose -f "$F" ps --format "table {{.Service}}\t{{.State}}\t{{.Status}}"
echo "Dang chay: $F"
