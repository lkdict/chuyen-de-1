#!/usr/bin/env bash
# Kiem thu chap nhan TLS cua MiniShop tu goc nhin "Internet" (may tools).
# Chay duoc voi ban Bai 2 (truoc) va Bai 3 (sau). Ket qua ghi vao ketqua_bai3.txt.
set -euo pipefail
cd "$(dirname "$0")"
OUT=${OUT:-ketqua_bai3.txt}
docker compose run --rm -T tools -c '
H=shop.minishop.lab
CA=/pki/out/root-ca.pem
CL=/pki/out/clients
KEY=demo-partner-key-2026            # khoa API doi tac gia dinh trong lab.env
# Tin Root CA noi bo cua lab; sau buoc ACME tin them Root CA cua Pebble.
cat /pki/out/root-ca.pem /pki/out/acme-root.pem > /tmp/ca.pem 2>/dev/null || true
if [ -s /tmp/ca.pem ]; then CA=/tmp/ca.pem; else CA=/etc/ssl/certs/ca-certificates.crt; fi
row() { if [ "$3" = "$2" ]; then kq=DAT; else kq="KHONG DAT"; fi
        printf "%-4s %-42s ky vong=%-9s thuc te=%-9s %s\n" "$1" "$4" "$2" "$3" "$kq"; }
tls() { openssl s_client -connect vm:443 -servername $H "$@" -brief </dev/null 2>&1; }
ver() { tls "$@" | awk -F": " "/^Protocol version/ {print \$2}"; }
# Phan loai ket qua bat tay, KHONG gop moi loi thanh "tu-choi":
#  chap-nhan     bat tay thanh cong
#  tu-choi       may chu gui TLS alert (bang chung may chu tu choi)
#  khong-tls     khong ket noi duoc / khong co dich vu TLS o cong 443
#  loi-may-khach openssl phia may khach khong ho tro tuy chon (khong ket luan duoc ve may chu)
#  khong-ro      con lai - xem log, khong ket luan
kt() { o=$(tls "$@"); case "$o" in
  *"Protocol version"*) echo chap-nhan ;;
  *"alert"*) echo tu-choi ;;
  *errno=111*|*"Connection refused"*|*"Connection timed out"*|*"No route"*|*"wrong version number"*|*"packet length too long"*) echo khong-tls ;;
  *"no cipher"*|*"No cipher"*|*"no protocols available"*|*"unknown option"*|*"bad flag"*) echo loi-may-khach ;;
  *) echo khong-ro ;; esac; }
https() { curl -s -o /dev/null -w "%{http_code}" --max-time 5 --cacert $CA \
          --connect-to $H:443:vm:443 "$@"; }

r=$(curl -s -o /dev/null -w "%{http_code} %{redirect_url}" --max-time 5 -H "Host: $H" http://vm/)
case "$r" in "301 https://"*) v=301-https ;; *) v="${r%% *}" ;; esac
row K1 "301-https" "$v" "HTTP chuyen huong sang HTTPS"

v=$(ver -tls1_3); row K2 "TLSv1.3" "${v:-khong}" "Bat tay TLS 1.3"
row K3 "tu-choi" "$(kt -tls1_1 -cipher "DEFAULT:@SECLEVEL=0")" "TLS 1.1 bi tu choi"
row K4 "tu-choi" "$(kt -tls1_2 -cipher ECDHE-ECDSA-AES128-SHA)" "Bo ma CBC ECDHE-ECDSA-AES128-SHA bi tu choi"

v=$(tls -CAfile $CA -verify_hostname $H -verify_return_error | awk -F": " "/^Verification/ {print \$2}")
row K5 "OK" "${v:-loi}" "Chuoi chung thu + ten mien hop le"

end=$(openssl s_client -connect vm:443 -servername $H </dev/null 2>/dev/null | openssl x509 -noout -checkend 2592000 >/dev/null 2>&1 && echo con-han || echo sap-het)
row K6 "con-han" "$end" "Chung thu con han tren 30 ngay"

hsts=$(curl -sI --max-time 5 --cacert $CA --connect-to $H:443:vm:443 https://$H/ | grep -ci "^strict-transport-security: max-age=63072000" || true)
row K7 "1" "$hsts" "Co HSTS max-age 2 nam"

row K8 "403" "$(https -H "X-Api-Key: $KEY" https://$H/api/partner/shipments)" "API doi tac: khong chung thu -> 403"
row K9 "200" "$(https --cert $CL/giaohangnhanh.pem --key $CL/giaohangnhanh.key -H "X-Api-Key: $KEY" https://$H/api/partner/shipments)" "API doi tac: chung thu hop le -> 200"
row K10 "200" "$(https https://$H/api/products)" "Chuc nang: xem san pham qua HTTPS"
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
