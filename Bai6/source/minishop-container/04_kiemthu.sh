#!/usr/bin/env bash
# Kiem thu chap nhan Bai 6: bi mat va gia co container. Chay tren MAY AO (can quyen docker)
# voi ca hai cach trien khai. Ket qua ghi vao ketqua_bai6.txt.
set -euo pipefail
cd "$(dirname "$0")"
OUT=${OUT:-ketqua_bai6.txt}
[ -f .che_do ] || { echo "Chua dung lab: chay bash 03_khoi_dong.sh [truoc]"; exit 1; }
F=$(cat .che_do)
if [ "$F" = docker-compose.truoc.yml ]; then
  ENVF=lab.bai5.env; DBPW=$(sed -n 's/^POSTGRES_PASSWORD=//p' lab.bai5.env)
else
  ENVF=lab.env;      DBPW=$(cat secrets/db_password)
fi
C() { echo "minishop-$1-1"; }
row() { if [ "$3" = "$2" ]; then kq=DAT; else kq="KHONG DAT"; fi
        printf "%-4s %-44s ky vong=%-12s thuc te=%-12s %s\n" "$1" "$4" "$2" "$3" "$kq"; }
{
echo "Trien khai: $F"
uid=$(docker exec "$(C api)" id -u)
row K1 "khac-0" "$([ "$uid" != 0 ] && echo khac-0 || echo 0)" "API chay bang nguoi dung khong phai root"

n=0
for s in api db cache; do
  k=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$(C $s)" | grep -v '_FILE=' | grep -cE '(PASSWORD|SECRET|_URL)=' || true)
  n=$((n + k))
done
row K2 "0" "$n" "Bien moi truong khong chua bi mat (api, db, cache)"

ro=$(docker exec "$(C api)" sh -c 'touch /app/.thu 2>/dev/null && echo ghi-duoc || echo chi-doc')
row K3 "chi-doc" "$ro" "He thong tep goc cua API chi doc"

bnd=$(docker exec "$(C api)" sh -c 'sed -n "s/^CapBnd:\t//p" /proc/1/status')
row K4 "0000000000000000" "$bnd" "API khong giu capability nao (CapBnd)"

nnp=$(docker exec "$(C api)" sh -c 'sed -n "s/^NoNewPrivs:\t//p" /proc/1/status')
row K5 "1" "$nnp" "no-new-privileges bat cho API"

m=0
for s in api db cache; do
  read -r mem pids < <(docker inspect -f '{{.HostConfig.Memory}} {{.HostConfig.PidsLimit}}' "$(C $s)")
  if [ "${mem:-0}" -gt 0 ] 2>/dev/null && [ "${pids:-0}" -gt 0 ] 2>/dev/null; then m=$((m + 1)); fi
done
row K6 "3/3" "$m/3" "Gioi han bo nho va so tien trinh (api, db, cache)"

lo=$(docker exec "$(C cache)" sh -c 'env; cat /run/secrets/* 2>/dev/null' | grep -cF "$DBPW" || true)
row K7 "khong" "$([ "$lo" -eq 0 ] && echo khong || echo biet)" "Redis khong biet mat khau CSDL (toi thieu)"

h=""
for s in api db cache; do
  h="$h$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$(C $s)" | cut -c1-4)/"
done
row K8 "heal/heal/heal/" "$h" "Kiem tra suc khoe: api, db, cache healthy"

kb=$(grep -cE '(PASSWORD|SECRET|_URL|_KEY)=' "$ENVF" || true)
row K9 "0" "$kb" "Tep cau hinh ($ENVF) khong chua bi mat"

ok=$(docker compose -f "$F" --profile tools run --rm -T tools -c '
H=shop.minishop.lab; U=https://$H; CL=/pki/out/clients
c() { curl -s --max-time 10 --cacert /pki/out/root-ca.pem --connect-to $H:443:vm:443 "$@"; }
code() { c -o /dev/null -w "%{http_code}\n" "$@"; }
tok() { c -X POST -H "Content-Type: application/json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" $U/api/auth/login | jq -r .access_token; }
TA=$(tok a@example.test MatKhauA-2026); TAD=$(tok admin@example.test QuanTri-2026)
B="{\"order_id\":3,\"status\":\"paid\"}"
{ code $U/api/products
  code -H "Authorization: Bearer $TA" $U/api/orders/1
  code -H "Authorization: Bearer $TAD" $U/api/admin/orders
  code -X POST -H "Content-Type: application/json" -H "X-Signature: $(jwt_tool webhook "$B")" -d "$B" $U/api/payments/webhook
  code --cert $CL/giaohangnhanh.pem --key $CL/giaohangnhanh.key $U/api/partner/shipments
} | grep -c "^200$"' 2>/dev/null | tail -1)
row K10 "5/5" "$ok/5" "Chuc nang: san pham, don, quan tri, webhook, doi tac"
} | tee "$OUT"
echo "Da ghi ket qua vao $OUT"
