#!/usr/bin/env bash
# Kiem thu chap nhan Bai 6: bi mat va gia co container. Chay tren MAY AO (can quyen docker)
# voi ca hai cach trien khai. Ket qua ghi vao ketqua_bai6.txt.
# Ba trang thai: DAT / KHONG DAT / LOI (khong thu duoc bang chung hop le -> KHONG ket luan, khong tinh la dat).
# Ma thoat: 0 = moi kiem thu DAT; 1 = co KHONG DAT; 2 = co LOI. Khong in gia tri bi mat nao ra ket qua.
set -uo pipefail
cd "$(dirname "$0")"
OUT=${OUT:-ketqua_bai6.txt}
[ -f .che_do ] || { echo "Chua dung lab (hoac lan khoi dong truoc bi loi): chay bash 03_khoi_dong.sh [truoc]"; exit 2; }
F=$(cat .che_do)
if [ "$F" = docker-compose.truoc.yml ]; then ENVF=lab.bai5.env; else ENVF=lab.env; fi
# Danh muc bien nhay cam cua MiniShop (ten bien, khong phai gia tri).
SENS="POSTGRES_PASSWORD DATABASE_URL REDIS_PASSWORD REDIS_URL PAYMENT_GATEWAY_SECRET PAYMENT_WEBHOOK_SECRET PARTNER_API_KEY"

C() { echo "minishop-$1-1"; }
NKD=0; NLOI=0
row() {   # row <ma> <ky_vong> <thuc_te> <mo_ta>   thuc_te bat dau bang LOI -> trang thai LOI
  if [ "${3#LOI}" != "$3" ]; then kq="LOI - khong ket luan"; NLOI=$((NLOI + 1))
  elif [ "$3" = "$2" ]; then kq=DAT
  else kq="KHONG DAT"; NKD=$((NKD + 1)); fi
  printf "%-4s %-58s ky vong=%-12s thuc te=%-14s %s\n" "$1" "$4" "$2" "$3" "$kq"
}
info() { printf "     %s\n" "$*"; }
dexec() { docker exec "$@" 2>&1; }          # docker exec, giu ca thong bao loi de phan loai

main() {
echo "Trien khai: $F"
for s in web api db cache; do
  st=$(docker inspect -f '{{.State.Status}}' "$(C $s)" 2>/dev/null || echo khong-co)
  [ "$st" = running ] || info "CANH BAO: $s dang '$st' - cac kiem thu lien quan se bao LOI"
done

# K1 - tien trinh API chay bang UID nao
uid=$(docker exec "$(C api)" id -u 2>/dev/null) || uid=LOI
row K1 "khac-0" "$([ "$uid" = LOI ] && echo LOI || { [ "$uid" != 0 ] && echo khac-0 || echo 0; })" "API chay bang nguoi dung khong phai root (uid=$uid)"

# K2 - bien moi truong (Config.Env) cua 4 dich vu co mang gia tri cho bien thuoc danh muc nhay cam?
n=0; ct=""; e2=""
for s in web api db cache; do
  env=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$(C $s)" 2>/dev/null) || { e2=LOI; continue; }
  k=0; for v in $SENS; do printf '%s\n' "$env" | grep -q "^$v=." && k=$((k + 1)); done
  n=$((n + k)); ct="$ct $s:$k"
done
row K2 "0" "${e2:-$n}" "Khong co gia tri bi mat truc tiep trong bien thuoc danh muc"
info "so cap (dich vu, bien nhay cam co gia tri):$ct - danh muc: $SENS"

# K3 - (a) cau hinh ReadonlyRootfs; (b) hieu luc: thu ghi vao / bang uid 0 de loai tru loi thieu quyen.
cfg=$(docker inspect -f '{{.HostConfig.ReadonlyRootfs}}' "$(C api)" 2>/dev/null) || cfg=LOI
w=$(dexec -u 0 "$(C api)" sh -c 'touch /.k3_thu && rm -f /.k3_thu && echo GHI_DUOC')
case "$w" in
  *"Read-only file system"*) w=chi-doc ;;
  *GHI_DUOC*) w=ghi-duoc ;;
  *"Permission denied"*) w=LOI-quyen ;;      # khong phai bang chung he thong tep chi doc
  *) w=LOI ;;
esac
if [ "$cfg" = LOI ] || [ "${w#LOI}" != "$w" ]; then v3=LOI; else v3="$cfg/$w"; fi
row K3 "true/chi-doc" "$v3" "He thong tep goc API: cau hinh / hieu luc (ghi bang uid 0)"
own=$(docker exec "$(C api)" stat -c '%U:%G %a' /app/app.py 2>/dev/null || echo "?")
info "rieng ma nguon: /app/app.py $own; tien trinh API uid=$uid (quyen sua ma nguon la cau hoi khac voi he thong tep chi doc)"

# K4 - ba tap capability cua tien trinh 1 trong API
caps=$(docker exec "$(C api)" sh -c 'grep -E "^Cap(Eff|Prm|Bnd):" /proc/1/status' 2>/dev/null) || caps=""
if [ -z "$caps" ]; then v4=LOI; else
  eff=$(printf '%s\n' "$caps" | awk '/^CapEff/ {print $2}'); prm=$(printf '%s\n' "$caps" | awk '/^CapPrm/ {print $2}')
  bnd=$(printf '%s\n' "$caps" | awk '/^CapBnd/ {print $2}')
  z() { [ "$1" = 0000000000000000 ] && echo 0 || echo khac-0; }
  v4="$(z "$eff")/$(z "$prm")/$(z "$bnd")"
  info "CapEff=$eff CapPrm=$prm CapBnd=$bnd"
fi
row K4 "0/0/0" "$v4" "API: CapEff / CapPrm / CapBnd deu rong"

# K5 - NoNewPrivs cua tien trinh 1 trong API
nnp=$(docker exec "$(C api)" sh -c 'sed -n "s/^NoNewPrivs:\t//p" /proc/1/status' 2>/dev/null) || nnp=""
row K5 "1" "${nnp:-LOI}" "no-new-privileges co hieu luc voi tien trinh API"

# K6 - gioi han bo nho / so tien trinh dung bang gia tri thiet ke (khong phai kiem thu hieu nang)
m=0; e6=""; ct=""
for sv in web:67108864:100 api:268435456:100 db:268435456:100 cache:67108864:100; do
  IFS=: read -r s em ep <<<"$sv"
  got=$(docker inspect -f '{{.HostConfig.Memory}}:{{.HostConfig.PidsLimit}}' "$(C $s)" 2>/dev/null) || { e6=LOI; continue; }
  [ "$got" = "$em:$ep" ] && m=$((m + 1)); ct="$ct $s=$got"
done
row K6 "4/4" "${e6:-$m/4}" "Gioi han bo nho:so tien trinh dung thiet ke (4 dich vu)"
info "thuc te (byte:pids):$ct"

# K7 - pham vi phan phoi: cache co duoc GAN bi mat CSDL (tep /run/secrets hoac bien moi truong)?
mnt=$(docker inspect -f '{{range .Mounts}}{{println .Destination}}{{end}}' "$(C cache)" 2>/dev/null) || mnt=LOI
env=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$(C cache)" 2>/dev/null) || env=LOI
if [ "$mnt" = LOI ] || [ "$env" = LOI ]; then v7=LOI
elif printf '%s\n' "$mnt" | grep -qE 'db_password|database_url' || printf '%s\n' "$env" | grep -qE '^(POSTGRES_PASSWORD|DATABASE_URL)=.'; then v7=duoc-gan
else v7=khong; fi
row K7 "khong" "$v7" "Cache khong duoc gan bi mat CSDL (mount + bien moi truong)"

# K8 - trang thai healthcheck cua 3 dich vu co khai bao (web khong co healthcheck)
h=""
for s in api db cache; do
  x=$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$(C $s)" 2>/dev/null) || x=LOI
  h="$h$(printf '%s' "$x" | cut -c1-4)/"
done
case "$h" in *LOI*) h=LOI ;; esac
row K8 "heal/heal/heal/" "$h" "Healthcheck api, db, cache bao healthy (khong gom web)"

# K9 - tep cau hinh dua len Git co gan gia tri cho bien thuoc danh muc? (KHONG phai quet bi mat toan repo)
if [ -f "$ENVF" ]; then
  kb=0; for v in $SENS; do grep -q "^$v=." "$ENVF" && kb=$((kb + 1)); done
else kb=LOI; fi
row K9 "0" "$kb" "$ENVF khong gan gia tri cho bien thuoc danh muc"

# K10 - chuc nang (smoke test co kiem tra noi dung toi thieu)
ok=$(docker compose -f "$F" --profile tools run --rm -T tools -c '
H=shop.minishop.lab; U=https://$H; CL=/pki/out/clients
c() { curl -s --max-time 10 --cacert /pki/out/root-ca.pem --connect-to $H:443:vm:443 "$@"; }
tok() { c -X POST -H "Content-Type: application/json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" $U/api/auth/login | jq -r .access_token; }
TA=$(tok a@example.test MatKhauA-2026); TAD=$(tok admin@example.test QuanTri-2026)
B="{\"order_id\":3,\"status\":\"paid\"}"; n=0
c $U/api/products | jq -e "length > 0" >/dev/null && n=$((n+1))
a1=$(c -H "Authorization: Bearer $TA" $U/api/orders/1 | jq -r .id); a2=$(c -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TA" $U/api/orders/2)
[ "$a1" = 1 ] && [ "$a2" = 404 ] && n=$((n+1))
c -X POST -H "Content-Type: application/json" -H "X-Signature: $(jwt_tool webhook "$B")" -d "$B" $U/api/payments/webhook | jq -e ".ok == true" >/dev/null &&
  c -H "Authorization: Bearer $TAD" $U/api/admin/orders | jq -e "any(.[]; .id == 3 and .status == \"paid\")" >/dev/null && n=$((n+1))
q=$(c -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TA" $U/api/admin/orders)
c -H "Authorization: Bearer $TAD" $U/api/admin/orders | jq -e "length >= 4" >/dev/null && [ "$q" = 403 ] && n=$((n+1))
c --cert $CL/giaohangnhanh.pem --key $CL/giaohangnhanh.key $U/api/partner/shipments | jq -e "length > 0 and all(.[]; .partner == \"giaohangnhanh\")" >/dev/null && n=$((n+1))
echo "KQ10=$n"' 2>/dev/null | sed -n 's/^KQ10=//p')
row K10 "5/5" "$([ -n "$ok" ] && echo "$ok/5" || echo LOI)" "Chuc nang + noi dung toi thieu (5 luong, xem ghi chu)"
info "san pham co du lieu; A doc don 1, don 2 -> 404; webhook dat don 3 'paid' va quan tri thay; khach -> admin 403; doi tac chi thay don cua minh"

# K11 - khoa rieng CA co nam trong he thong tep cua web hoac may kiem thu tools?
w11=$(docker exec "$(C web)" sh -c 'find / -name "*ca.key" -not -path "/proc/*" 2>/dev/null | wc -l' 2>/dev/null) || w11=LOI
t11=$(docker compose -f "$F" --profile tools run --rm -T tools -c 'find / -name "*ca.key" -not -path "/proc/*" 2>/dev/null | wc -l' 2>/dev/null | tail -1) || t11=LOI
if [ "$w11" = LOI ] || [ -z "$t11" ] || [ "$t11" = LOI ]; then v11=LOI; else v11="$w11/$t11"; fi
row K11 "0/0" "$v11" "Khoa rieng CA khong co trong web / tools"

echo "Tong ket: $NKD KHONG DAT, $NLOI LOI"
[ "$NLOI" -gt 0 ] && return 2
[ "$NKD" -gt 0 ] && return 1
return 0
}
main | tee "$OUT"
rc=${PIPESTATUS[0]}
echo "Da ghi ket qua vao $OUT (ma thoat $rc)"
exit "$rc"
