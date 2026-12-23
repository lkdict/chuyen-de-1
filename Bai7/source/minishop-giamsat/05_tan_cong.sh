#!/usr/bin/env bash
# Mo phong tan cong vao MiniShop tu may "tools" (dong vai ke tan cong tren Internet). CHI chay tren lab.
# Moi kich ban in ma HTTP va request_id cua yeu cau cuoi - dung de tra cuu bang 06_ung_pho.sh.
#   bash 05_tan_cong.sh do-mat-khau      6 lan dang nhap sai vao tai khoan b@example.test          (R1)
#   bash 05_tan_cong.sh nhoi             dang nhap sai vao 6 tai khoan khac nhau tu cung mot IP     (R2)
#   bash 05_tan_cong.sh do-don           khach A gui yeu cau toi ma don 2..9 (khong phai cua A)     (R3)
#   bash 05_tan_cong.sh webhook-gia      4 webhook "da thanh toan" chu ky sai                       (R4)
#   bash 05_tan_cong.sh leo-quyen        khach A goi chuc nang quan tri 4 lan                       (R6)
#   bash 05_tan_cong.sh tan-suat         60 yeu cau lien tiep, vuot gioi han tan suat cua Nginx     (R7)
#   bash 05_tan_cong.sh token-bi-lo      ke tan cong dung token cua A "lay trom" (luu vao .token_bi_lo):
#                                        doc ho so + don CUA A (thanh cong!), do don khac, thu quyen quan tri
#   bash 05_tan_cong.sh dung-lai-token   dung lai token da lay trom (sau khi thu hoi -> 401, R5)
# Dieu kien giua cac kich ban (trang thai gioi han / giam lap cua lan truoc con hieu luc):
#   - co dang nhap (do-mat-khau, nhoi, do-don, leo-quyen, token-bi-lo): Nginx cho 10 lan dang nhap/phut/IP
#     (Bai 5) -> cho >= 1 phut; API khoa tai khoan toi het cua so 15 phut (tinh tu lan sai dau) sau 5 lan sai (do-mat-khau khoa b@).
#   - cung quy tac, cung doi tuong: canh bao bi giam lap trong chan_lap_giay (R1-R3, R7: 60 s; R4, R6: 300 s).
#     R5 nhom theo token nen moi token bi lo cho mot canh bao rieng.
set -euo pipefail
cd "$(dirname "$0")"
[ -f .che_do ] || { echo "Chua dung lab: bash 03_khoi_dong.sh"; exit 1; }
F=$(cat .che_do)
LIB='H=shop.minishop.lab; U=https://$H
c() { curl -s --max-time 10 --cacert /pki/out/root-ca.pem --connect-to $H:443:vm:443 -D /tmp/h "$@"; }
rid() { tr -d "\r" < /tmp/h | sed -n "s/^[Xx]-[Rr]equest-[Ii][Dd]: //p"; }
tok() { t=$(c -X POST -H "Content-Type: application/json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" $U/api/auth/login | jq -r .access_token)
  [ "$t" != null ] || echo "(khong dang nhap duoc $1 - co the dang bi gioi han tan suat, cho 1 phut)" >&2; echo "$t"; }
dn() { c -o /dev/null -w "%{http_code} " -X POST -H "Content-Type: application/json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" $U/api/auth/login; }
'
chay() { docker compose -f "$F" --profile tools run --rm -T "${@:2}" tools -c "$LIB$1; echo; echo \"request_id cuoi: \$(rid)\""; }

case "${1:-}" in
  do-mat-khau) chay 'for i in 1 2 3 4 5 6; do dn b@example.test "doan-$i"; done' ;;
  nhoi)        chay 'for i in 1 2 3 4 5 6; do dn "khach$i@example.test" "MatKhau123"; done' ;;
  do-don)      chay 'T=$(tok a@example.test MatKhauA-2026); for i in 2 3 4 5 6 7 8 9; do c -o /dev/null -w "%{http_code} " -H "Authorization: Bearer $T" $U/api/orders/$i; done' ;;
  webhook-gia) chay 'for i in 1 2 3 4; do B="{\"order_id\":4,\"status\":\"paid\"}"; c -o /dev/null -w "%{http_code} " -X POST -H "Content-Type: application/json" -H "X-Signature: t=$(date +%s),v1=$(printf %064d 0)" -d "$B" $U/api/payments/webhook; done' ;;
  leo-quyen)   chay 'T=$(tok a@example.test MatKhauA-2026); for i in 1 2 3 4; do c -o /dev/null -w "%{http_code} " -H "Authorization: Bearer $T" $U/api/admin/orders; done' ;;
  tan-suat)    chay 'for i in $(seq 60); do c -o /dev/null -w "%{http_code} " $U/api/products; done' ;;
  token-bi-lo)
    # Mo phong: token cua A bi lo (vd. qua may tinh nhiem ma doc). Luu tam de dung lai; tep nam trong .gitignore.
    T=$(docker compose -f "$F" --profile tools run --rm -T tools -c "${LIB}tok a@example.test MatKhauA-2026" | tail -1)
    [ -n "$T" ] && [ "$T" != null ] || { echo "Khong lay duoc token."; exit 1; }
    ( umask 077; printf '%s\n' "$T" > .token_bi_lo )
    chay 'g() { c -o /dev/null -w "%{http_code} " -H "Authorization: Bearer $T" "$U/api/$1"; }
      for p in me orders/1 orders/4; do g $p; done; printf "| "
      for i in 2 3 5 6 7; do g orders/$i; done; printf "| "
      for i in 1 2 3; do g admin/orders; done' -e T="$T" ;;
  dung-lai-token)
    [ -f .token_bi_lo ] || { echo "Chay token-bi-lo truoc."; exit 1; }
    chay 'for i in 1 2; do c -o /dev/null -w "%{http_code} " -H "Authorization: Bearer $T" $U/api/me; done' -e T="$(cat .token_bi_lo)" ;;
  *) sed -n '2,19p' "$0"; exit 2 ;;
esac
