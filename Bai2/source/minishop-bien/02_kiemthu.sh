#!/usr/bin/env bash
# Kiem thu chap nhan bien MiniShop tu "mang khao sat mo phong Internet" (may tools: container o mang
# Docker rieng tren CHINH may ao, goi may ao qua dia chi cong bridge). Khong chung minh ket qua tu Internet that.
# Ma 000 cua curl = khong co phan hoi HTTP (khong ket noi duoc, het gio...), chua chi ra nguyen nhan.
# Moi dong: ma kiem thu, ky vong, ket qua thuc te, DAT/KHONG DAT.
# Chay duoc voi ca ban Bai 1 (truoc) va Bai 2 (sau) de so sanh.
# Ket qua ghi vao ketqua_bai2.txt.
set -euo pipefail
cd "$(dirname "$0")"
OUT=${OUT:-ketqua_bai2.txt}
docker compose run --rm -T tools -c '
code() { curl -s -o /dev/null -w "%{http_code}" "$@"; }
row()  { if [ "$3" = "$2" ]; then kq=DAT; else kq="KHONG DAT"; fi
         printf "%-4s %-44s ky vong=%-6s thuc te=%-6s %s\n" "$1" "$4" "$2" "$3" "$kq"; }

ports=$(nmap -p- --open -T4 vm 2>/dev/null | awk "/^[0-9]+\/tcp/ {split(\$1,a,\"/\"); printf a[1] \" \"}" | sed "s/ $//")
echo "Cong mo nhin tu mang khao sat (may tools): ${ports:-khong co}"
# Cong 22 la SSH cua he dieu hanh (kenh quan tri), khong phai cong MiniShop cong bo: tach rieng.
case " $ports " in *" 22 "*) echo "  (cong 22 - SSH cua may ao - mo tu mang khao sat; khong tinh vao K1)";; esac
app=$(echo " $ports " | sed "s/ 22 / /; s/^ *//; s/ *$//")
row K1 "80" "$app" "Chi mot cong web MiniShop mo (khong tinh 22)"

srv=$(curl -sI http://vm/ | awk -F": " "tolower(\$1)==\"server\" {print \$2}" | tr -d "\r")
case "$srv" in "") v=khong-tra-loi ;; *[0-9]*) v=lo ;; *) v=an ;; esac
row K2 "an" "$v" "Header Server khong lo phien ban ($srv)"

row K3 "404" "$(code http://vm/backup/)" "Khong liet ke /backup/"
row K4 "404" "$(code http://vm/backup/minishop_2026-12-01.sql)" "Khong tai duoc file sao luu"
row K5 "404" "$(code http://vm/api/debug/config)" "Endpoint go loi bi chan"
row K6 "000" "$(code --connect-timeout 3 http://vm:5000/api/health)" "API khong goi truc tiep duoc (cong 5000)"
row K7 "403" "$(code -X DELETE http://vm/api/products)" "Phuong thuc DELETE bi tu choi"
row K8 "200" "$(code http://vm/api/products)" "Chuc nang: xem san pham van chay"
xcto=$(curl -sI http://vm/ | grep -ci "^x-content-type-options: nosniff" || true)
row K9 "1" "$xcto" "Co header X-Content-Type-Options"
r=$(timeout 3 redis-cli -h vm ping 2>&1 | head -1)
case "$r" in PONG) rv=mo ;; *) rv=dong ;; esac
row K10 "dong" "$rv" "Redis khong truy cap duoc tu ngoai"
' | tee "$OUT" || RC_CHAY=$?
echo "Da ghi ket qua vao $OUT"
# Ma thoat thong nhat ca hoc phan: 0 = moi phep thu bat buoc DAT; 1 = co KHONG DAT;
# 2 = loi moi truong / thieu dong ket qua (khong ket luan). In ra man hinh thoi chua du de tich hop CI.
SO_K=10; n=$(grep -cE '^K[0-9]+ ' "$OUT" || true); kd=$(grep -cE 'KHONG DAT$' "$OUT" || true)
if [ "${RC_CHAY:-0}" -ne 0 ] || [ "$n" -lt "$SO_K" ]; then
  echo "LOI: chi thu duoc $n/$SO_K dong ket qua (ma loi khi chay: ${RC_CHAY:-0}) - khong ket luan. Ma thoat 2."; exit 2; fi
echo "Tong ket: $kd KHONG DAT / $n phep thu."
[ "$kd" -gt 0 ] && exit 1
exit 0
