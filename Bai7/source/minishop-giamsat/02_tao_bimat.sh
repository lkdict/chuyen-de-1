#!/usr/bin/env bash
# Tao bi mat ngau nhien cho MiniShop (Bai 6-7) vao thu muc secrets/ (da nam trong .gitignore).
# Moi bi mat la mot tep; docker-compose.yml gan tung tep vao /run/secrets/ cua dung dich vu can no.
# Chay lai khong ghi de bi mat da co (doi bi mat la viec co quy trinh, xem muc "Xoay vong" trong bai).
set -euo pipefail
cd "$(dirname "$0")"
command -v openssl >/dev/null || { echo "Can openssl tren may ao: sudo apt install openssl"; exit 1; }

mkdir -p secrets
chmod 700 secrets            # nguoi dung khac tren may ao khong vao duoc thu muc nay

tao() {                      # tao <ten_tep> <noi_dung>  (chi tao neu chua co)
  [ -d "secrets/$1" ] && rmdir "secrets/$1"   # Docker tao thu muc rong neu gan tep chua ton tai
  if [ -f "secrets/$1" ]; then echo "  giu nguyen secrets/$1"; return; fi
  printf '%s\n' "$2" > "secrets/$1"
  # 644 la THOA HIEP CUA LAB, khong phai chuan: Compose (khong Swarm) gan tep bang bind mount, giu nguyen
  # chu so huu/quyen cua tep tren may ao, ma container chay bang uid khac (10001, 70, 999). Chi chap nhan
  # vi thu muc cha secrets/ la 700 va may ao chi co nguoi hoc. Tren may that: chown dung uid dich vu, quyen 0400.
  chmod 644 "secrets/$1"
  echo "  da tao secrets/$1"
}

if [ -f secrets/db_password ]; then DBPW=$(cat secrets/db_password); else DBPW=$(openssl rand -hex 24); fi
if [ -f secrets/redis.conf ]; then RDPW=$(sed -n 's/^requirepass //p' secrets/redis.conf); else RDPW=$(openssl rand -hex 24); fi

tao db_password            "$DBPW"
tao database_url           "postgresql://minishop:${DBPW}@db:5432/minishop"
tao redis.conf             "$(printf 'requirepass %s\nsave ""\nappendonly no' "$RDPW")"
tao redis_url              "redis://:${RDPW}@cache:6379/0"
tao payment_webhook_secret "whsec_$(openssl rand -hex 24)"
echo "Xong. Khong dua thu muc secrets/ len Git, khong dan noi dung vao phieu ket qua."
