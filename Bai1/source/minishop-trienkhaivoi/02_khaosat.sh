#!/usr/bin/env bash
# Khao sat be mat tan cong cua MiniShop tu "mang khao sat mo phong Internet" (may tools o mang Docker
# rieng, toi may ao qua dia chi cong Docker). Ket qua nay KHONG chung minh dich vu tiep can duoc tu
# Internet cong cong: con phu thuoc NAT, tuong lua, dia chi bind va chinh sach mang cua nha cung cap.
# Chi khao sat may ao lab cua minh (ten "vm"). Ket qua ghi vao ketqua_bai1.txt.
set -euo pipefail
cd "$(dirname "$0")"
OUT=ketqua_bai1.txt
docker compose run --rm -T tools -c '
echo "### 1. Quet toan bo cong TCP va nhan dien dich vu"
nmap -sV -p- --open vm
echo; echo "### 2. Header cua web"
curl -sI http://vm/
echo; echo "### 3. Liet ke thu muc /backup/ va /app/"
curl -s http://vm/backup/; curl -s http://vm/app/
echo; echo "### 4. Endpoint go loi cua API (qua proxy va truc tiep cong 5000)"
curl -s http://vm/api/debug/config; echo; curl -s http://vm:5000/api/debug/config; echo
echo; echo "### 5. Redis co doi mat khau khong? Nguoi dung mac dinh co quyen gi?"
redis-cli -h vm ping
redis-cli -h vm ACL GETUSER default | tr "\n" " "; echo
' | tee "$OUT"
echo "Da ghi ket qua vao $OUT"
