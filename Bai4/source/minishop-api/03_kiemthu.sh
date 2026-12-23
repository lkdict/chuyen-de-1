#!/usr/bin/env bash
# Kiem thu chap nhan bao mat API cua MiniShop (OWASP API Top 10 2023) tu may tools.
# Chay voi ca ban v1 (truoc) va ban da sua (sau). Ket qua ghi vao ketqua_bai4.txt.
set -euo pipefail
cd "$(dirname "$0")"
OUT=${OUT:-ketqua_bai4.txt}
docker compose run --rm -T tools -c '
H=shop.minishop.lab; U=https://$H
CL=/pki/out/clients
row() { if [ "$3" = "$2" ]; then kq=DAT; else kq="KHONG DAT"; fi
        printf "%-4s %-44s ky vong=%-12s thuc te=%-12s %s\n" "$1" "$4" "$2" "$3" "$kq"; }
c()  { curl -s --max-time 5 --cacert /pki/out/root-ca.pem --connect-to $H:443:vm:443 "$@"; }
code() { c -o /dev/null -w "%{http_code}" "$@"; }
login() { c -X POST -H "Content-Type: application/json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" $U/api/auth/login | jq -r .access_token; }

TA=$(login a@example.test MatKhauA-2026)       # khach hang A (id 1, so huu don 1 va 4)
TC=$(login c@example.test MatKhauC-2026)       # khach hang C (id 3)

row K1 "401" "$(code -H "Authorization: Bearer $(jwt_tool none 1 customer)" $U/api/me)" "[API2] Token alg=none bi tu choi"
row K2 "401" "$(code -H "Authorization: Bearer $(jwt_tool forge 1 admin)" $U/api/admin/orders)" "[API2] Token ky bang khoa la bi tu choi"
row K3 "404" "$(code -H "Authorization: Bearer $TA" $U/api/orders/2)" "[API1] A khong doc duoc don cua B"

c -o /dev/null -X PATCH -H "Authorization: Bearer $TC" -H "Content-Type: application/json" -d "{\"role\":\"admin\"}" $U/api/me
TC2=$(login c@example.test MatKhauC-2026)
row K4 "customer" "$(c -H "Authorization: Bearer $TC2" $U/api/me | jq -r .role)" "[API3] Khong tu nang vai tro qua PATCH"

has=$(c -H "Authorization: Bearer $TA" $U/api/me | jq -r "has(\"password_hash\")")
row K5 "false" "$has" "[API3] /api/me khong tra password_hash"
row K6 "403" "$(code -H "Authorization: Bearer $TA" $U/api/admin/orders)" "[API5] Khach hang khong goi duoc API quan tri"

own=$(c --cert $CL/giaohangnhanh.pem --key $CL/giaohangnhanh.key \
      $U/api/partner/shipments | jq -r "if length>0 and all(.partner==\"giaohangnhanh\") then \"chi-cua-minh\" else \"lan-sang\" end")
row K7 "chi-cua-minh" "$own" "[API1] Doi tac chi thay don cua minh"

B="{\"order_id\":3,\"status\":\"paid\"}"
row K8 "401" "$(code -X POST -H "Content-Type: application/json" -d "$B" $U/api/payments/webhook)" "[API10] Webhook khong chu ky bi tu choi"
row K9 "401" "$(code -X POST -H "Content-Type: application/json" -H "X-Signature: $(jwt_tool webhook "$B" 600)" -d "$B" $U/api/payments/webhook)" "[API10] Webhook phat lai (cu 10 phut) bi tu choi"

TAD=$(login admin@example.test QuanTri-2026)
f1=$(code -H "Authorization: Bearer $TA" $U/api/orders/1)
f2=$(code -X POST -H "Content-Type: application/json" -H "X-Signature: $(jwt_tool webhook "$B")" -d "$B" $U/api/payments/webhook)
f3=$(code -H "Authorization: Bearer $TAD" $U/api/admin/orders)
row K10 "200/200/200" "$f1/$f2/$f3" "Chuc nang: don cua minh, webhook hop le, admin"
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
