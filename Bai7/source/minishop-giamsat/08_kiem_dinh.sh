#!/usr/bin/env bash
# Kiem dinh HOI QUY mot so yeu cau OWASP ASVS 5.0.0 tren CHINH ban trien khai dang chay (Bai 7).
# Bang chung cua Bai 2-6 la bang chung LICH SU (ban trien khai khac); script nay do lai tren ban hien tai.
# Ket qua ghi vao ketqua_kiemdinh.txt kem dinh danh phien ban (thoi diem, commit neu co, ma image).
# Trang thai moi muc: DAT / KHONG DAT / LOI. "DAT" chi co nghia: dat tren MAU da kiem (ghi trong cot pham vi),
# khong phai "dat toan bo yeu cau". V16 (nhat ky) xem 04_kiemthu.sh.
# Co gay ra su kien (dang nhap sai, khoa tam tai khoan c@ roi mo lai). Chi chay tren lab. Khong in bi mat.
set -uo pipefail
cd "$(dirname "$0")"
OUT=${OUT:-ketqua_kiemdinh.txt}
[ -f .che_do ] || { echo "Chua dung lab: bash 03_khoi_dong.sh"; exit 2; }
F=$(cat .che_do)
C() { echo "minishop-$1-1"; }
N_KD=0; N_LOI=0; KQ=""
row() {  # row <asvs> <ky_vong> <thuc_te> <mo_ta> <pham_vi>
  if [ "${3#LOI}" != "$3" ] || [ -z "$3" ]; then k="LOI"; N_LOI=$((N_LOI + 1))
  elif [ "$3" = "$2" ]; then k="DAT (tren mau)"; else k="KHONG DAT"; N_KD=$((N_KD + 1)); fi
  KQ+=$(printf "%-7s %-48s ky vong=%-22s thuc te=%-22s %s" "$1" "$4" "$2" "${3:-LOI}" "$k")$'\n'"        pham vi: $5"$'\n'
}
LIB='H=shop.minishop.lab; U=https://$H
c() { curl -s --max-time 10 --cacert /pki/out/root-ca.pem --connect-to $H:443:vm:443 "$@"; }
tok() { c -X POST -H "Content-Type: application/json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" $U/api/auth/login | jq -r .access_token; }
code() { c -o /dev/null -w "%{http_code}" "$@"; }
'
tools() { docker compose -f "$F" --profile tools run --rm -T "${@:2}" tools -c "$LIB$1" 2>/dev/null; }
redis() { docker exec "$(C cache)" sh -c "REDISCLI_AUTH=\"\$(sed -n 's/^requirepass //p' /run/secrets/redis.conf)\" redis-cli $*" >/dev/null 2>&1; }
lam_sach() { docker restart "$(C web)" >/dev/null 2>&1; sleep 2; redis DEL login_fail:c@example.test; }

main() {
echo "Doi tuong kiem dinh: MiniShop Bai 7, tep trien khai $F, luc $(date -u +%FT%TZ)"
echo "Phien ban nguon: $(git rev-parse --short HEAD 2>/dev/null || echo 'ban nguon cuc bo (khong phai repo git / chua co moc phat hanh)')"
for i in api giamsat; do echo "Image $i: $(docker image inspect -f '{{.Id}}' minishop-$i 2>/dev/null | cut -c1-19 || echo khong-co)"; done
echo "Nginx: $(docker exec "$(C web)" nginx -v 2>&1)"
lam_sach

# V3 - header an ninh tren nhieu loai phan hoi (thanh cong, loi, do Nginx hoac API tra)
o=$(tools '
n=0; m=0; t=0
chk() { h=$(c -o /dev/null -D - "$@" | tr -d "\r" | tr "A-Z" "a-z"); t=$((t+1))
  a=$(printf "%s\n" "$h" | sed -n "s/^strict-transport-security: max-age=\([0-9]*\).*/\1/p")
  [ -n "$a" ] && [ "$a" -ge 31536000 ] && n=$((n+1))
  printf "%s\n" "$h" | grep -q "^x-content-type-options: nosniff" && m=$((m+1)); }
chk $U/; chk $U/api/products; chk $U/khong-ton-tai; chk $U/api/orders/999; chk $U/backup/a.sql
chk $U/api/debug/config; chk -X POST -H "Content-Type: application/json" -d "{}" $U/api/auth/login
echo "$n/$t $m/$t"')
set -- $o
row 3.4.1 "7/7" "${1:-LOI}" "HSTS max-age >= 1 nam tren moi phan hoi mau" "7 phan hoi HTTPS: 200 trang/API, 404 Nginx/API, 401; 1 ten mien"
row 3.4.4 "7/7" "${2:-LOI}" "X-Content-Type-Options: nosniff" "cung 7 phan hoi"

# V12 - TLS: moi phien ban giao thuc (client cho phep ca ban cu de do ma CHINH MAY CHU tu choi), bo ma TLS 1.2
o=$(tools '
for v in tls1 tls1_1 tls1_2 tls1_3; do
  if echo | openssl s_client -connect vm:443 -servername $H -$v -cipher "DEFAULT:@SECLEVEL=0" >/dev/null 2>&1
  then printf "co,"; else printf "khong,"; fi; done
echo; c -o /dev/null -w "%{http_code} %{redirect_url}\n" http://$H/ --connect-to $H:80:vm:80
nmap --unprivileged -sT -Pn -p 443 --script ssl-enum-ciphers vm 2>/dev/null | sed -n "s/^|  *\(TLS_[A-Z0-9_]*\) .*/\1/p" | sort -u')
v=$(printf '%s\n' "$o" | sed -n 1p); r=$(printf '%s\n' "$o" | sed -n 2p)
row 12.1.1 "khong,khong,co,co," "${v:-LOI}" "TLS 1.0/1.1 bi tu choi; 1.2/1.3 duoc chap nhan" "cong 443 (cong TLS duy nhat cong bo); SSLv3 khong thu (client khong ho tro)"
bm=$(printf '%s\n' "$o" | sed -n '3,$p' | grep TLS_ || true)
if [ -z "$bm" ]; then v=LOI; else
  xau=$(printf '%s\n' "$bm" | grep -v '^TLS_AKE\|^TLS_AES\|^TLS_CHACHA20' | grep -vc 'ECDHE_.*\(GCM\|CHACHA20_POLY1305\)')
  v="$(printf '%s\n' "$bm" | wc -l) bo ma/$xau khong AEAD-ECDHE"; v2=$xau; fi
row 12.1.2 "0" "${v2:-LOI}" "Moi bo ma duoc chap nhan deu ECDHE + AEAD" "nmap ssl-enum-ciphers cong 443: ${v:-?}"
row 12.2.1 "301 https://shop.minishop.lab/" "${r:-LOI}" "HTTP chuyen sang HTTPS" "cong 80, duong dan /"

# V8 - phan quyen chuc nang / doi tuong / thuoc tinh voi tung vai tro
o=$(tools '
TA=$(tok a@example.test MatKhauA-2026); TB=$(tok b@example.test MatKhauB-2026); CL=/pki/out/clients
A="-H Authorization:"; ja="Authorization: Bearer $TA"; jb="Authorization: Bearer $TB"
f="$(code -H "$ja" $U/api/admin/orders),$(code -H "$ja" -X PATCH -H "Content-Type: application/json" -d "{\"status\":\"paid\"}" $U/api/admin/orders/1),$(code -H "$ja" -X POST $U/api/admin/customers/2/revoke-sessions)"
g="$(code $U/api/admin/orders),$(code -X PATCH $U/api/admin/orders/1),$(code -X POST $U/api/admin/customers/2/revoke-sessions)"
echo "F=$f/$g/$(code $U/api/partner/shipments)"
n=0; for p in "$ja 1 200" "$ja 4 200" "$ja 2 404" "$ja 3 404" "$jb 2 200" "$jb 1 404" "$jb 4 404"; do
  set -- $p; h="$1 $2 $3"; [ "$(code -H "$h" $U/api/orders/$4)" = "$5" ] && n=$((n+1)); done
c --cert $CL/giaohangnhanh.pem --key $CL/giaohangnhanh.key $U/api/partner/shipments |
  jq -e "length > 0 and all(.[]; .partner == \"giaohangnhanh\")" >/dev/null && n=$((n+1))
echo "O=$n/8"
k=0; [ "$(code -H "$ja" -X PATCH -H "Content-Type: application/json" -d "{\"role\":\"admin\"}" $U/api/me)" = 400 ] && k=$((k+1))
[ "$(code -H "$ja" -X PATCH -H "Content-Type: application/json" -d "{\"email\":\"x@example.test\"}" $U/api/me)" = 400 ] && k=$((k+1))
c -H "$ja" $U/api/me | jq -e "(has(\"password_hash\") | not) and .role == \"customer\" and .email == \"a@example.test\"" >/dev/null && k=$((k+1))
echo "P=$k/3"')
row 8.2.1 "403,403,403/401,401,401/403" "$(printf '%s\n' "$o" | sed -n 's/^F=//p')" "Khach / khong token: 3 chuc nang quan tri; doi tac khong chung thu" "GET, PATCH don; POST thu hoi phien (customer, an danh); GET /api/partner/shipments khong mTLS"
row 8.2.2 "8/8" "$(printf '%s\n' "$o" | sed -n 's/^O=//p')" "Doi tuong: don cua A/B, du lieu theo doi tac" "7 cap (nguoi dung, don) cho A, B; doi tac giaohangnhanh (mTLS) chi thay don cua minh; don 1-4"
row 8.2.3 "3/3" "$(printf '%s\n' "$o" | sed -n 's/^P=//p')" "Thuoc tinh: khong sua role/email, khong lo password_hash" "PATCH/GET /api/me cua A"

# V9 - token tu chua: khong chu ky, khoa la, het han (token mau ky bang khoa CUA API, chi dung trong VM)
mk() { docker exec "$(C api)" python -c "
import jwt, time; from common import PRIVATE_KEY, ISSUER, AUDIENCE
n = int(time.time()); e = n + $1
print(jwt.encode({'iss': ISSUER, 'aud': AUDIENCE, 'sub': '3', 'role': 'customer', 'iat': n - 1000, 'exp': e, 'jti': 'kd', 'tv': 0},
                 PRIVATE_KEY, algorithm='ES256', headers={'typ': 'at+jwt'}))" 2>/dev/null; }
TOK_OK=$(mk 600); TOK_HH=$(mk -60)
o=$(tools 'echo "$(code -H "Authorization: Bearer $(jwt_tool none 3 admin)" $U/api/me)/$(code -H "Authorization: Bearer $(jwt_tool forge 3 admin)" $U/api/me)"
  echo "$(code -H "Authorization: Bearer $OK" $U/api/me)/$(code -H "Authorization: Bearer $HH" $U/api/me)"' -e OK="$TOK_OK" -e HH="$TOK_HH")
TOK_OK=""; TOK_HH=""
row "9.1.1-2" "401/401" "$(printf '%s\n' "$o" | sed -n 1p)" "Token alg=none / ky bang khoa la bi tu choi" "GET /api/me"
row 9.2.1 "200/401" "$(printf '%s\n' "$o" | sed -n 2p)" "Doi chung con han 200 / het han 60 giay 401" "GET /api/me; chua thu nbf, lech dong ho"

# V6 - chong do mat khau: khoa tam van giu khi nhap DUNG mat khau
o=$(tools 'for i in 1 2 3 4 5 6; do printf "%s," $(code -X POST -H "Content-Type: application/json" -d "{\"email\":\"c@example.test\",\"password\":\"sai-$i\"}" $U/api/auth/login); done
  code -X POST -H "Content-Type: application/json" -d "{\"email\":\"c@example.test\",\"password\":\"MatKhauC-2026\"}" $U/api/auth/login')
row 6.3.1 "401,401,401,401,401,429,429" "${o:-LOI}" "5 lan sai -> khoa tam; mat khau dung van bi chan" "tai khoan c@; khong do: nhieu IP, password spraying (R2 chi PHAT HIEN)"
lam_sach

# V2 - chong goi qua muc (anti-automation) cho API cong khai
o=$(tools 'n=0; for i in $(seq 60); do [ "$(code $U/api/products)" = 429 ] && n=$((n+1)); done; echo $n')
row 2.4.1 "co-429" "$([ -n "$o" ] && { [ "$o" -gt 0 ] && echo co-429 || echo khong-429; } || echo LOI)" "60 yeu cau lien tiep bi gioi han" "GET /api/products, 1 IP: $o/60 bi 429"
lam_sach

# V13 - che do go loi, loi khong lo stack trace; bi mat khong nam trong image / ma nguon
dbg=$(docker exec "$(C api)" python -c "import app; print(app.app.debug)" 2>/dev/null | tail -1)
o=$(tools 'b=$(c -X POST -H "Content-Type: application/json" -d "{khong-phai-json" $U/api/cart/x; c $U/api/orders/abc; c $U/console)
  printf "%s" "$b" | grep -ci "traceback\|werkzeug\|File \"/"')
row 13.4.2 "False/0" "${dbg:-LOI}/${o:-LOI}" "Flask debug tat / 0 dau vet stack trace trong 3 phan hoi loi" "JSON hong, route sai, /console"
PAT=$(mktemp); chmod 600 "$PAT"
{ cat secrets/db_password secrets/payment_webhook_secret 2>/dev/null; echo
  sed -n 's/^requirepass //p' secrets/redis.conf 2>/dev/null
  sed -n 3p pki/out/jwt/jwt_private.pem 2>/dev/null; } | grep -v '^$' > "$PAT"
np=$(wc -l < "$PAT")
if [ "$np" -lt 3 ]; then v=LOI; else
  a=0; for i in api giamsat; do
    k=$(docker run --rm -i --network none --entrypoint sh minishop-$i -c \
        'cat > /tmp/p; grep -rIlF -f /tmp/p / --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev 2>/dev/null | grep -vc "^/tmp/p$"' < "$PAT")
    a=$((a + ${k:-0}))
    docker image inspect minishop-$i | grep -qF -f "$PAT" && a=$((a + 1)); done
  s=$(grep -rIlF -f "$PAT" . --exclude-dir=secrets --exclude-dir=out --exclude-dir=bang_chung --exclude="ketqua_*" 2>/dev/null | wc -l)
  v="$a/$s"; fi
rm -f "$PAT"
row 13.3.1 "0/0" "$v" "Gia tri bi mat that cua lab: trong image / ma nguon" "$np gia tri (CSDL, webhook, Redis, 1 dong khoa JWT); image api, giamsat (tep + cau hinh); thu muc lab. Khong gom: lich su Git, CI/CD; mat khau tai khoan mau la du lieu demo cong khai"

printf '%s' "$KQ"
echo "Tong ket: $N_KD KHONG DAT, $N_LOI LOI. 'DAT (tren mau)' khong co nghia dat toan bo yeu cau ASVS tuong ung."
[ "$N_LOI" -gt 0 ] && return 2
[ "$N_KD" -gt 0 ] && return 1
return 0
}
main | tee "$OUT"
rc=${PIPESTATUS[0]}
echo "Da ghi ket qua vao $OUT (ma thoat $rc)"
exit "$rc"
