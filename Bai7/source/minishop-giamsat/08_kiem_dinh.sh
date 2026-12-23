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
if git rev-parse --short HEAD >/dev/null 2>&1; then
  echo "Phien ban nguon: commit $(git rev-parse --short HEAD); tep thay doi chua commit trong thu muc nay: $(git status --porcelain -- . 2>/dev/null | wc -l)"
else echo "Phien ban nguon: ban nguon cuc bo (khong phai repo git / chua co moc phat hanh)"; fi
for i in api giamsat; do echo "Image $i: $(docker image inspect -f '{{.Id}}' minishop-$i 2>/dev/null | cut -c1-19 || echo khong-co)"; done
echo "Nginx: $(docker exec "$(C web)" nginx -v 2>&1)"
lam_sach

# V3 - header an ninh tren nhieu loai phan hoi, ca HAI ten mien trong chung thu (shop.* cho web, api.* cho app).
# Moi mau ghi: ten mau : ma HTTP : nguon (nginx = trang loi Nginx, ungdung = trang loi Flask, json = API, tinh = trang tinh).
o=$(tools '
n=0; m=0; t=0; ds=""
chk() { k=$1; shift
  r=$(c -o /tmp/b -D - -w "MA=%{http_code}" "$@" | tr -d "\r"); ma=${r##*MA=}
  if grep -q "<center>nginx" /tmp/b 2>/dev/null; then ng=nginx                   # trang loi cua Nginx
  elif grep -q "<title>[0-9][0-9][0-9] " /tmp/b 2>/dev/null; then ng=ungdung      # trang loi cua Flask/Werkzeug
  elif head -c1 /tmp/b 2>/dev/null | grep -q "[{[]"; then ng=json; else ng=tinh; fi
  t=$((t+1)); ds="$ds $k:$ma:$ng"
  h=$(printf "%s\n" "$r" | tr "A-Z" "a-z")
  a=$(printf "%s\n" "$h" | sed -n "s/^strict-transport-security: max-age=\([0-9]*\).*/\1/p")
  [ -n "$a" ] && [ "$a" -ge 31536000 ] && n=$((n+1))
  printf "%s\n" "$h" | grep -q "^x-content-type-options: nosniff" && m=$((m+1)); }
for H in shop.minishop.lab api.minishop.lab; do U=https://$H; ds="$ds ${H%%.*}"
  chk trang $U/; chk sp $U/api/products; chk tinh404 $U/khong-ton-tai; chk don $U/api/orders/999
  chk backup $U/backup/a.sql; chk debug $U/api/debug/config; chk dn -X POST -H "Content-Type: application/json" -d "{}" $U/api/auth/login
done
echo "$n/$t $m/$t"; echo "MAU=$ds"')
set -- $(printf '%s\n' "$o" | sed -n 1p)
MAU=$(printf '%s\n' "$o" | sed -n 's/^MAU= //p')
MAU_KV="shop trang:200:tinh sp:200:json tinh404:404:nginx don:401:ungdung backup:404:nginx debug:404:nginx dn:401:ungdung api trang:200:tinh sp:200:json tinh404:404:nginx don:401:ungdung backup:404:nginx debug:404:nginx dn:401:ungdung"
row 3.4.0 "dung-mau" "$([ -z "$MAU" ] && echo LOI || { [ "$MAU" = "$MAU_KV" ] && echo dung-mau || echo "khac-mau"; })" "Tap mau nhan duoc dung ma HTTP + nguon du kien" "${MAU:-khong nhan duoc phan hoi}"
row 3.4.1 "14/14" "${1:-LOI}" "HSTS max-age >= 1 nam tren moi phan hoi mau" "7 mau x 2 ten mien (shop., api.) - xem dong 3.4.0"
row 3.4.4 "14/14" "${2:-LOI}" "X-Content-Type-Options: nosniff" "cung 14 phan hoi"

# V12 - TLS. Phan loai ket qua bat tay nhu 03_kiemthu.sh cua Bai 3 - KHONG gop moi loi thanh "khong":
#  chap-nhan | tu-choi (may chu gui TLS alert) | khong-tls | loi-may-khach (client khong ho tro) | khong-ro
o=$(tools '
tls() { openssl s_client -connect vm:443 -servername $H "$@" -brief </dev/null 2>&1; }
kt() { o=$(tls "$@"); case "$o" in
  *"Protocol version"*) echo chap-nhan ;;
  *"alert"*) echo tu-choi ;;
  *errno=111*|*"Connection refused"*|*"Connection timed out"*|*"No route"*|*"wrong version number"*) echo khong-tls ;;
  *"no cipher"*|*"No cipher"*|*"no protocols available"*|*"unknown option"*|*"bad flag"*) echo loi-may-khach ;;
  *) echo khong-ro ;; esac; }
for v in tls1 tls1_1 tls1_2 tls1_3; do printf "%s," "$(kt -$v -cipher "DEFAULT:@SECLEVEL=0")"; done
echo; c -o /dev/null -w "%{http_code} %{redirect_url}\n" http://$H/ --connect-to $H:80:vm:80
nmap --version 2>/dev/null | sed -n "1s/^Nmap version \([^ ]*\).*/NMAP=\1/p"
nmap --unprivileged -sT -Pn -p 443 --script ssl-enum-ciphers vm 2>/dev/null |
  awk "/^\|   (SSLv3|TLSv1\.[0-3]):/ {v=\$2; sub(\":\",\"\",v)} /^\|  +TLS_/ {print \"BM \" v \" \" \$2}"')
v=$(printf '%s\n' "$o" | sed -n 1p); r=$(printf '%s\n' "$o" | sed -n 2p)
case "$v" in *khong-tls*|*loi-may-khach*|*khong-ro*|"") v="LOI:${v:-khong-chay}" ;; esac
row 12.1.1 "tu-choi,tu-choi,chap-nhan,chap-nhan," "$v" "TLS 1.0/1.1 bi MAY CHU tu choi (TLS alert); 1.2/1.3 duoc chap nhan" "cong 443, ten shop.; client OpenSSL cho phep ban cu (SECLEVEL=0); SSLv3 khong thu"
nv=$(printf '%s\n' "$o" | sed -n 's/^NMAP=//p')
bm=$(printf '%s\n' "$o" | sed -n 's/^BM //p')
if [ -z "$bm" ]; then v2=LOI; v=""; else
  n12=$(printf '%s\n' "$bm" | grep -c '^TLSv1\.2 ' || true); n13=$(printf '%s\n' "$bm" | grep -c '^TLSv1\.3 ' || true)
  x12=$(printf '%s\n' "$bm" | grep '^TLSv1\.2 ' | grep -vc 'ECDHE_.*\(GCM\|CHACHA20_POLY1305\)' || true)
  kh=$(printf '%s\n' "$bm" | grep -vc '^TLSv1\.[23] ' || true)
  v2="$x12/$kh"; v="TLS1.2: $n12 bo ma, TLS1.3: $n13 bo ma"; fi
row 12.1.2 "0/0" "$v2" "TLS1.2: moi bo ma ECDHE + AEAD / khong co bo ma o phien ban khac" "nmap ${nv:-?} ssl-enum-ciphers cong 443: ${v:-?}. Bo ma TLS1.3 luon AEAD, trao doi khoa (nhom) khong nam trong ten bo ma - khong danh gia o day"
row 12.2.1 "301 https://shop.minishop.lab/" "${r:-LOI}" "HTTP chuyen sang HTTPS" "cong 80, duong dan /, ten shop."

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
# Gui SONG SONG (30 luong) de vuot 10r/s + burst 20 bat ke toc do may; gui tuan tu co the cham hon 10r/s
# (moi lan mot bat tay TLS) nen khong bao gio cham nguong -> ket qua phu thuoc may, khong lap lai duoc.
o=$(tools 'c -o /dev/null -w "%{http_code}\n" --parallel --parallel-max 30 "$U/api/products?n=[1-60]" | grep -c "^429$" || true')
row 2.4.1 "co-429" "$([ -n "$o" ] && { [ "$o" -gt 0 ] && echo co-429 || echo khong-429; } || echo LOI)" "60 yeu cau song song (30 luong) bi gioi han" "GET /api/products, 1 IP: $o/60 bi 429"
lam_sach

# V13 - che do go loi, loi khong lo stack trace; bi mat khong nam trong image / ma nguon
dbg=$(docker exec "$(C api)" python -c "import app; print(app.app.debug)" 2>/dev/null | tail -1)
# Moi phan hoi phai THUC SU nhan duoc va do UNG DUNG tra (khong phai trang loi Nginx, khong rong):
# khong thay traceback trong phan hoi rong thi khong chung minh duoc gi.
o=$(tools ': > /tmp/dem
chk() { r=$(c -o /tmp/b -w "%{http_code}" "$@"); s=$(wc -c < /tmp/b 2>/dev/null || echo 0)
  if [ "${s:-0}" -eq 0 ]; then ng=rong; elif grep -q "<center>nginx" /tmp/b; then ng=nginx; else ng=ungdung; fi
  printf "%s-%s," "${r:-000}" "$ng"; grep -ci "traceback\|werkzeug\|File \"/" /tmp/b >> /tmp/dem || true; }
chk -X POST -H "Content-Type: application/json" -d "{khong-phai-json" $U/api/cart/x; chk $U/api/orders/abc; chk $U/api/console
echo; awk "{s+=\$1} END {print s+0}" /tmp/dem')
mau=$(printf '%s\n' "$o" | sed -n 1p); dem=$(printf '%s\n' "$o" | sed -n 2p)
row 13.4.2 "False/0/400-ungdung,404-ungdung,404-ungdung," "${dbg:-LOI}/${dem:-LOI}/${mau:-LOI}" "Flask debug tat / 0 dau vet stack trace / 3 phan hoi loi do ung dung tra" "cau hinh app.debug; JSON hong, route sai kieu, /api/console (duong dan trinh go loi Werkzeug)"
PAT=$(mktemp); chmod 600 "$PAT"; TMPK=$(mktemp)
# Bon mau BAT BUOC, lay rieng tung nguon: doc duoc, khong rong, dung dang du kien (mot dong, khong khoang trang).
# Thieu bat ky mau nao -> LOI (khong danh gia tiep tren so mau it hon pham vi da cong bo).
mau_loi=""
lay_mau() { # $1 = ten mau, stdin = gia tri
  local v; v=$(head -c 4096 | tr -d '\r\n')
  if [ -z "$v" ]; then mau_loi="$mau_loi,$1-rong-hoac-khong-doc-duoc"
  elif printf '%s' "$v" | grep -q '[[:space:]]'; then mau_loi="$mau_loi,$1-sai-dang"
  else printf '%s\n' "$v" >> "$PAT"; fi; }
lay_mau mk-csdl   < <(cat secrets/db_password 2>/dev/null)
lay_mau webhook   < <(cat secrets/payment_webhook_secret 2>/dev/null)
lay_mau mk-redis  < <(sed -n 's/^requirepass //p' secrets/redis.conf 2>/dev/null)
lay_mau dong-jwt  < <(sed -n 3p pki/out/jwt/jwt_private.pem 2>/dev/null)
np=$(wc -l < "$PAT")
# Moi nguon thu thap co ma thoat RIENG cua cong cu lay du lieu (docker) va cong cu phan tich (grep -F):
# grep 0 = tim thay, 1 = khong thay, >1 = loi. Lay du lieu loi -> LOI, KHONG tinh la 0 phat hien.
tim() { # $1 = nhan nguon; tep du lieu da thu o $TMPK
  grep -qF -f "$PAT" "$TMPK"; case $? in 0) a=$((a + 1)) ;; 1) ;; *) loi="$loi,phan-tich-$1" ;; esac; }
if [ -n "$mau_loi" ] || [ "$np" -ne 4 ]; then v="LOI-mau${mau_loi}"; else
  a=0; loi=""
  for i in api giamsat; do
    if ! docker image inspect minishop-$i >/dev/null 2>&1; then loi="$loi,thieu-image-$i"; continue; fi
    k=$(docker run --rm -i -u 0 --network none --entrypoint sh minishop-$i -c \
        'cat > /tmp/p; grep -rIlF -f /tmp/p / --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev > /tmp/kq 2>/dev/null; rc=$?
         echo "$(grep -vc "^/tmp/p$" /tmp/kq) $rc"' < "$PAT" 2>/dev/null); rcd=$?
    set -- $k
    if [ "$rcd" -ne 0 ]; then loi="$loi,he-tep-$i(docker-$rcd)"
    else case "${2:-x}" in 0|1) a=$((a + $1)) ;; *) loi="$loi,he-tep-$i(grep-${2:-khong-chay})" ;; esac; fi
    if docker image inspect minishop-$i > "$TMPK" 2>/dev/null; then tim inspect-$i; else loi="$loi,inspect-$i"; fi
    if docker image history --no-trunc --format '{{.CreatedBy}}' minishop-$i > "$TMPK" 2>/dev/null && [ -s "$TMPK" ]; then
      tim history-$i; else loi="$loi,history-$i"; fi
  done
  grep -rIlF -f "$PAT" . --exclude-dir=secrets --exclude-dir=out --exclude-dir=bang_chung --exclude="ketqua_*" > /dev/null 2>&1
  case $? in 0) s=1 ;; 1) s=0 ;; *) s=""; loi="$loi,thu-muc-lab" ;; esac
  if [ -n "$loi" ]; then v="LOI${loi}"; else v="$a/$s"; fi; fi
rm -f "$TMPK"
rm -f "$PAT"
row 13.3.1 "0/0" "$v" "Mau bi mat that cua lab: trong 2 image / trong ma nguon lab" "$np mau (mat khau CSDL, bi mat webhook, mat khau Redis, 1 dong cua khoa ky JWT). Image api, giamsat: he tep cuoi (root), cau hinh (inspect), lenh build (history). Thu muc lab TRU secrets/, pki/out/, bang_chung/, ketqua_* (noi bi mat duoc phep nam). KHONG kiem: tung layer, lich su Git, CI/CD, image web/db/cache"

# Nghiep vu (khong gan ma ASVS): webhook CO CHU KY HOP LE nhung lap lai / sai thu tu. Tao don thu moi lan chay.
DON=$(docker exec "$(C db)" psql -U minishop -d minishop -qtAc \
      "INSERT INTO orders (customer_id, total, status, partner) VALUES (3, 1000, 'pending', 'giaohangnhanh') RETURNING id" 2>/dev/null | head -1)
if [ -z "$DON" ]; then v=LOI-khong-tao-duoc-don-thu; else
v=$(tools 'w() { c -o /tmp/b -w "%{http_code}" -X POST -H "Content-Type: application/json" -H "X-Signature: $(jwt_tool webhook "$1")" -d "$1" $U/api/payments/webhook; }
B1="{\"order_id\":$DON,\"status\":\"paid\"}"; B2="{\"order_id\":$DON,\"status\":\"failed\"}"
a=$(w "$B1"); b=$(w "$B1"); grep -q lap_lai /tmp/b && b="$b-lap"; d=$(w "$B2"); echo "$a,$b,$d"' -e DON="$DON"); fi
row NV-whk "200,200-lap,409" "${v:-LOI}" "Webhook chu ky dung: paid / gui lai paid / failed den sau" "1 don thu cho thanh toan; chua kiem: so tien, ma giao dich, su kien den truoc khi tao don"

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
