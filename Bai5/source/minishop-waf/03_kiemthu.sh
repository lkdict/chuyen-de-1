#!/usr/bin/env bash
# Kiem thu chap nhan Bai 5 (WAF, chong lam dung, gioi han tan suat) tu may tools.
# Chay voi ban "truoc" (Bai 4) va ban Bai 5. Ket qua ghi vao ketqua_bai5.txt.
# Trang thai ban dau cua tung nhom kiem thu duoc kiem soat: khoi dong lai web (xoa bo dem limit_req)
# va xoa bo dem khoa tai khoan trong Redis truoc nhom dau va truoc K5 - de K5 khong bi K6 an bot han muc.
set -euo pipefail
cd "$(dirname "$0")"
OUT=${OUT:-ketqua_bai5.txt}

lam_sach() {                              # dua bo dem ve trang thai ban dau
  docker compose restart web >/dev/null 2>&1
  docker compose exec -T cache sh -c 'redis-cli -a "$REDIS_PASSWORD" --no-auth-warning --scan --pattern "login_fail:*" |
    xargs -r redis-cli -a "$REDIS_PASSWORD" --no-auth-warning del' >/dev/null 2>&1 || true
  sleep 2
}
row() { if [ "$3" = "$2" ]; then kq=DAT; else kq="KHONG DAT"; fi
        printf "%-4s %-50s ky vong=%-10s thuc te=%-10s %s\n" "$1" "$4" "$2" "$3" "$kq"; }

CHUNG='
H=shop.minishop.lab; U=https://$H; CL=/pki/out/clients
row() { if [ "$3" = "$2" ]; then kq=DAT; else kq="KHONG DAT"; fi
        printf "%-4s %-50s ky vong=%-10s thuc te=%-10s %s\n" "$1" "$4" "$2" "$3" "$kq"; }
c()  { curl -s --max-time 10 --cacert /pki/out/root-ca.pem --connect-to $H:443:vm:443 "$@"; }
code() { c -o /dev/null -w "%{http_code}" "$@"; }
login() { c -o /dev/null -w "%{http_code}" -X POST -H "Content-Type: application/json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" $U/api/auth/login; }
token() { c -X POST -H "Content-Type: application/json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" $U/api/auth/login | jq -r .access_token; }
'
RUN=$(date +%s)$$                          # ma lan chay: gan vao K1-K3 de K8 khong khop nhat ky cu
tools() { docker compose run --rm -T tools -c "RUN=$RUN; $CHUNG$1"; }

{
# --- Nhom 1: WAF (K1-K4) va khoa tai khoan (K6). Trang thai: web vua khoi dong lai, chua co bo dem.
lam_sach
T1=$(date -u +%Y-%m-%dT%H:%M:%SZ)
tools '
TA=$(token a@example.test MatKhauA-2026)
row K1 "403" "$(code -G --data-urlencode "q=1'"'"' OR '"'"'1'"'"'='"'"'1" --data-urlencode "lan=$RUN" $U/api/products)" "Mau SQL injection bi tu choi (403)"
row K2 "403" "$(code -G --data-urlencode "q=<script>alert(1)</script>" --data-urlencode "lan=$RUN" $U/api/products)" "Mau XSS bi tu choi (403)"
row K3 "403" "$(code -G --data-urlencode "q=../../../../etc/passwd" --data-urlencode "lan=$RUN" $U/api/products)" "Mau duyet thu muc bi tu choi (403)"
f1=$(code -G --data-urlencode "q=Ban phim co" $U/api/products)
f2=$(code -X PATCH -H "Authorization: Bearer $TA" -H "Content-Type: application/json" -d "{\"address\":\"1 Duong Gia Dinh; Tang 2, P.3\"}" $U/api/me)
row K4 "200/200" "$f1/$f2" "Khong chan nham 2 yeu cau hop le trong bo thu"
for i in 1 2 3 4 5; do login c@example.test sai-mat-khau-$i >/dev/null; done
b=$(c -X POST -H "Content-Type: application/json" -d "{\"email\":\"c@example.test\",\"password\":\"MatKhauC-2026\"}" -w " %{http_code}" $U/api/auth/login)
case "$b" in *too_many_attempts*" 429") k6=429-api ;; *" 429") k6=429-khac ;; *) k6=${b##* } ;; esac
row K6 "429-api" "$k6" "API khoa tam tai khoan sau 5 lan sai (mat khau dung)"
'
# Bang chung them cho K6: Redis co bo dem cua tai khoan c (ban truoc khong co bo dem).
n6=$(docker compose exec -T cache sh -c 'redis-cli -a "$REDIS_PASSWORD" --no-auth-warning get login_fail:c@example.test' 2>/dev/null | tr -d '\r')
echo "     bang chung K6: bo dem Redis login_fail:c@example.test = ${n6:-khong co}"

# --- Nhom 2: gioi han dang nhap theo IP (K5) va tan suat API (K7). Trang thai: lam sach lai.
lam_sach
con=$(docker compose exec -T cache sh -c 'redis-cli -a "$REDIS_PASSWORD" --no-auth-warning --scan --pattern "login_fail:*" | wc -l' 2>/dev/null | tr -d '\r')
echo "     trang thai truoc K5: bo dem login_fail con lai trong Redis = ${con:-khong doc duoc}"
T0=$(date -u +%Y-%m-%dT%H:%M:%SZ)
tools '
# Moi lan chay dung tai khoan moi (khach<i>-<RUN>), moi tai khoan sai 1 lan -> API khong the khoa tai khoan nao;
# 429 cua Nginx (trang HTML) va 429 cua API (JSON too_many_attempts) duoc dem rieng.
ng=0; ap=0
for i in $(seq 1 25); do
  b=$(c -X POST -H "Content-Type: application/json" -d "{\"email\":\"khach$i-$RUN@example.test\",\"password\":\"sai\"}" -w " %{http_code}" $U/api/auth/login)
  case "$b" in *too_many_attempts*" 429") ap=$((ap+1)) ;; *" 429") ng=$((ng+1)) ;; esac
done
k5=$([ "$ng" -gt 0 ] && [ "$ap" -eq 0 ] && echo co-429-nginx || echo "nginx$ng-api$ap")
row K5 "co-429-nginx" "$k5" "Gioi han dang nhap theo IP ($ng/25 bi 429 tai Nginx, $ap tai API)"
res=$(c -o /dev/null -w "%{http_code}\n" --parallel --parallel-max 30 "$U/api/products?n=[1-300]" | sort | uniq -c | tr -s " " | tr "\n" " ")
case "$res" in *429*) k7=co-429 ;; *) k7=khong ;; esac
row K7 "co-429" "$k7" "Gioi han tan suat API (300 yeu cau, 30 song song)"
echo "     phan bo ma tra ve K7: $res"
'
# Nguon cua tung ma 429 o K7: doc nhat ky Nginx (log_format gioihan). Ban truoc khong ghi truong nay.
L=$(docker compose logs --no-log-prefix --since "$T0" web 2>/dev/null | grep '/api/products?n=' || true)
echo "     nguon 429 K7 (nhat ky Nginx): limit_req=$(grep -c ' 429 req=REJECTED' <<<"$L" || true)" \
     "limit_conn=$(grep -c ' 429 .*conn=REJECTED' <<<"$L" || true)"

# --- Nhom 3: luong nghiep vu quan trong van chay (K9, K10). Lam sach lai: K5 vua dung het han muc
# dang nhap theo IP, neu khong K10 se khong lay duoc token (anh huong cheo giua cac kiem thu).
lam_sach
tools '
TA=$(token a@example.test MatKhauA-2026); TAD=$(token admin@example.test QuanTri-2026)
B="{\"order_id\":3,\"status\":\"paid\"}"
w=$(code -X POST -H "Content-Type: application/json" -H "X-Signature: $(jwt_tool webhook "$B")" -d "$B" $U/api/payments/webhook)
p=$(code --cert $CL/giaohangnhanh.pem --key $CL/giaohangnhanh.key $U/api/partner/shipments)
row K9 "200/200" "$w/$p" "Webhook va API doi tac van qua duoc WAF"
f1=$(code $U/api/products); f2=$(code -H "Authorization: Bearer $TA" $U/api/orders/1); f3=$(code -H "Authorization: Bearer $TAD" $U/api/admin/orders)
row K10 "200/200/200" "$f1/$f2/$f3" "Chuc nang: san pham, don cua minh, quan tri"
'

# --- K8: doi chieu TUNG yeu cau K1-K3 voi nhat ky kiem toan cua WAF (403 + luat da khop).
# Ma 403 co the do Nginx, API hay WAF tao ra; chi khi co ban ghi WAF tuong ung moi ket luan WAF chan.
# Chi xet nhat ky tu T1 (dau nhom 1) va chi ban ghi co dung ma lan chay (lan=$RUN): ban ghi cua lan chay
# truoc khong duoc tinh. "http_code":403 la ma phan hoi CUOI CUNG WAF tra (hanh dong chan da thuc hien).
if J=$(docker compose logs --no-log-prefix --since "$T1" waf 2>/dev/null); then
  J=$(grep '^{"transaction"' <<<"$J" | grep -F "lan=$RUN" || true)
  k8=0
  for m in "q=1%27" "q=%3Cscript" "q=..%2F"; do
    r=$(grep -F "$m" <<<"$J" | grep -F '"http_code":403' | grep -o '"ruleId":"[0-9]*"' | sort -u | tr -dc '0-9,\n' | tr '\n' ' ' || true)
    [ -n "$r" ] && k8=$((k8 + 1))
    echo "     WAF ghi cho ${m}... (lan $RUN): ${r:-khong co ban ghi}"
  done; k8="$k8/3"
else k8="LOI-khong-doc-duoc-nhat-ky-waf"; fi
row K8 "3/3" "$k8" "Nhat ky WAF (lan chay nay) xac nhan nguyen nhan 403 cua K1-K3"
} | tee "$OUT" || RC_CHAY=$?
echo "Da ghi ket qua vao $OUT"
# Ma thoat thong nhat ca hoc phan: 0 = moi phep thu bat buoc DAT; 1 = co KHONG DAT;
# 2 = loi moi truong / thieu dong ket qua (khong ket luan). In ra man hinh thoi chua du de tich hop CI.
SO_K=10; n=$(grep -cE '^K[0-9]+ ' "$OUT" || true); kd=$(grep -cE 'KHONG DAT$' "$OUT" || true)
if [ "${RC_CHAY:-0}" -ne 0 ] || [ "$n" -lt "$SO_K" ]; then
  echo "LOI: chi thu duoc $n/$SO_K dong ket qua (ma loi khi chay: ${RC_CHAY:-0}) - khong ket luan. Ma thoat 2."; exit 2; fi
echo "Tong ket: $kd KHONG DAT / $n phep thu."
[ "$kd" -gt 0 ] && exit 1
exit 0
