#!/usr/bin/env bash
# Kiem thu chap nhan Bai 7: ghi nhat ky an ninh, phat hien, ung pho. Chay tren MAY AO (can quyen docker)
# voi ca hai cach trien khai. Ket qua ghi vao ketqua_bai7.txt.
#   bash 04_kiemthu.sh              K1-K12, K14 (KHONG pha du lieu nguon)
#   bash 04_kiemthu.sh --pha-huy    them K13: CAT RONG nhat ky API de mo phong xoa dau vet.
#                                   CHI dung tren lab danh rieng cho kiem thu - lam mat nhat ky nguon.
# Trang thai: DAT / KHONG DAT / LOI (khong thu duoc bang chung hop le -> khong ket luan) / BO QUA.
# Ma thoat: 0 = moi kiem thu chay deu DAT; 1 = co KHONG DAT; 2 = co LOI.
# Kiem thu CO GAY RA su kien (dang nhap sai, do don hang...) va thu hoi phien cua khach A; chi chay tren lab.
# Khong in mat khau, token hay bi mat nao ra ket qua.
# Dieu kien ban dau: lab dang chay (03_khoi_dong.sh). Moi kiem thu tu tao doi tuong rieng (tai khoan gia ngau
# nhien, request_id) hoac cho het thoi gian giam lap cua quy tac -> chay lai lien tiep van cho ket qua dung.
set -uo pipefail
cd "$(dirname "$0")"
OUT=${OUT:-ketqua_bai7.txt}
PHA_HUY=0; [ "${1:-}" = --pha-huy ] && PHA_HUY=1
[ -f .che_do ] || { echo "Chua dung lab (hoac lan khoi dong truoc bi loi): chay bash 03_khoi_dong.sh [truoc]"; exit 2; }
F=$(cat .che_do)
command -v python3 >/dev/null || { echo "Can python3 tren may ao de doc nhat ky JSON."; exit 2; }
TRUOC=0; [ "$F" = docker-compose.truoc.yml ] && TRUOC=1
C() { echo "minishop-$1-1"; }
TEP_API=/var/log/minishop/su_kien.jsonl
TEP_WEB=/var/log/nginx/truy_cap.jsonl

NKD=0; NLOI=0; KQ=""
row() {   # row <ma> <ky_vong> <thuc_te> <mo_ta>
  if [ "${3#LOI}" != "$3" ]; then kq="LOI - khong ket luan"; NLOI=$((NLOI + 1))
  elif [ "${3#BO QUA}" != "$3" ]; then kq=""
  elif [ "$3" = "$2" ]; then kq=DAT
  else kq="KHONG DAT"; NKD=$((NKD + 1)); fi
  KQ+=$(printf "%-4s %-60s ky vong=%-20s thuc te=%-20s %s" "$1" "$4" "$2" "$3" "$kq")$'\n'
}
GHI=""; info() { GHI+="     $*"$'\n'; }
py() { python3 -c "$1"; }
tk() { printf '%s' "$1" | python3 -c 'import sys,hashlib; print("tk_" + hashlib.sha256(sys.stdin.read().encode()).hexdigest()[:12])'; }

# --- doc nhat ky / giam sat -------------------------------------------------------------------
so_dong() { docker exec "$(C "$1")" sh -c "[ -f $2 ] && wc -l < $2 || echo 0" 2>/dev/null || echo 0; }
tu_dong() { docker exec "$(C "$1")" sh -c "[ -f $2 ] && tail -n +$(($3 + 1)) $2" 2>/dev/null; }   # dong moi sau dong thu N
co_giamsat() { [ "$(docker inspect -f '{{.State.Status}}' "$(C giamsat)" 2>/dev/null)" = running ]; }
gs() { docker exec "$(C giamsat)" "$@" 2>/dev/null; }
so_canh_bao() { gs sh -c '[ -f /du_lieu/canh_bao.jsonl ] && wc -l < /du_lieu/canh_bao.jsonl || echo 0' || echo 0; }
canh_bao_moi() { gs sh -c "tail -n +$(($1 + 1)) /du_lieu/canh_bao.jsonl"; }
cho_canh_bao() {  # cho_canh_bao <quy_tac> <so_dong_truoc> <gia_tri_nhom>: in quy tac neu thay DUNG nhom trong 15 giay
  co_giamsat || { echo khong-co-giam-sat; return; }
  for _ in $(seq 15); do
    canh_bao_moi "$2" | Q="$1" V="$3" py '
import json, os, sys
sys.exit(0 if any(json.loads(d)["quy_tac"] == os.environ["Q"] and str(json.loads(d)["gia_tri"]) == os.environ["V"]
                  for d in sys.stdin if d.strip()) else 1)' && { echo "$1"; return; }
    sleep 1
  done
  echo khong
}
cho_xu_ly() {  # cho bo giam sat doc het hai nguon (do tre 0 byte), toi da 15 giay
  co_giamsat || return 0
  for _ in $(seq 15); do
    gs cat /du_lieu/trang_thai.json | py '
import json, sys
t = json.load(sys.stdin)["nguon"]
sys.exit(0 if all(n["do_tre_byte"] == 0 and n["trang_thai"] in ("ok", "chua_co") for n in t.values()) else 1)' && return 0
    sleep 1
  done; return 1
}
cho_het_chan() {  # cho_het_chan <quy_tac> <gia_tri> <giay>: neu nhom vua canh bao, cho het thoi gian giam lap
  co_giamsat || return 0
  local con
  con=$(gs cat /du_lieu/canh_bao.jsonl | Q="$1" V="$2" S="$3" py '
import json, os, sys, time
from datetime import datetime
t = [datetime.fromisoformat(c["den"]).timestamp() for c in map(json.loads, filter(str.strip, sys.stdin))
     if c["quy_tac"] == os.environ["Q"] and str(c["gia_tri"]) == os.environ["V"]]
print(max(0, int(max(t) + int(os.environ["S"]) + 2 - time.time())) if t else 0)')
  [ "${con:-0}" -gt 0 ] && { info "$1: cho $con giay het giam lap cua lan chay truoc"; sleep "$con"; }
  return 0
}

# --- chay lenh tu may kiem thu tools ---------------------------------------------------------
LIB='H=shop.minishop.lab; U=https://$H
c() { curl -s --max-time 10 --cacert /pki/out/root-ca.pem --connect-to $H:443:vm:443 "$@"; }
tok() { c -X POST -H "Content-Type: application/json" -d "{\"email\":\"$1\",\"password\":\"$2\"}" $U/api/auth/login | jq -r .access_token; }
me() { c -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $1" $U/api/me; }
'
tools() { docker compose -f "$F" --profile tools run --rm -T "${@:2}" tools -c "$LIB$1" 2>/dev/null; }
redis() { docker exec "$(C cache)" sh -c "REDISCLI_AUTH=\"\$(sed -n 's/^requirepass //p' /run/secrets/redis.conf)\" redis-cli $*" 2>/dev/null; }
lam_sach() {  # CHI cho lab kiem thu: dat lai bo dem gioi han cua Nginx (khoi dong lai web) va bo dem dang nhap sai
  docker restart "$(C web)" >/dev/null 2>&1; sleep 2
  for k in $(redis --scan --pattern "'login_fail:*'"); do redis DEL "$k" >/dev/null; done
}

main() {
echo "Trien khai: $F   ($(date -u +%FT%TZ))"
for s in web api db cache; do
  st=$(docker inspect -f '{{.State.Status}}' "$(C $s)" 2>/dev/null || echo khong-co)
  [ "$st" = running ] || echo "     CANH BAO: $s dang '$st' - cac kiem thu lien quan se bao LOI"
done
if [ $TRUOC = 0 ] && ! co_giamsat; then echo "     CANH BAO: dich vu giamsat khong chay - K5, K6, K8, K9, K11-K14 se bao LOI"; fi
lam_sach

# K10 + K8 - chuc nang (kiem thu khoi - smoke test), va luong binh thuong KHONG sinh canh bao tren tap mau nay
cho_xu_ly; cb0=$(so_canh_bao)
ok=$(tools '
TA=$(tok a@example.test MatKhauA-2026); TAD=$(tok admin@example.test QuanTri-2026); CL=/pki/out/clients
B="{\"order_id\":3,\"status\":\"paid\"}"; n=0
c $U/api/products | jq -e "length > 0" >/dev/null && n=$((n+1))
a1=$(c -H "Authorization: Bearer $TA" $U/api/orders/1 | jq -r .id); a2=$(c -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TA" $U/api/orders/2)
[ "$a1" = 1 ] && [ "$a2" = 404 ] && n=$((n+1))
c -X POST -H "Content-Type: application/json" -H "X-Signature: $(jwt_tool webhook "$B")" -d "$B" $U/api/payments/webhook | jq -e ".ok == true" >/dev/null &&
  c -H "Authorization: Bearer $TAD" $U/api/admin/orders | jq -e "any(.[]; .id == 3 and .status == \"paid\")" >/dev/null && n=$((n+1))
q=$(c -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TA" $U/api/admin/orders)
c -H "Authorization: Bearer $TAD" $U/api/admin/orders | jq -e "length >= 4" >/dev/null && [ "$q" = 403 ] && n=$((n+1))
c --cert $CL/giaohangnhanh.pem --key $CL/giaohangnhanh.key $U/api/partner/shipments | jq -e "length > 0 and all(.[]; .partner == \"giaohangnhanh\")" >/dev/null && n=$((n+1))
echo "KQ10=$n"' | sed -n 's/^KQ10=//p')
row K10 "5/5" "$([ -n "$ok" ] && echo "$ok/5" || echo LOI)" "Kiem thu khoi chuc nang: 5 luong co kiem noi dung"
if co_giamsat; then
  sleep 2; cho_xu_ly || info "K8: bo giam sat chua doc het nguon sau 15 giay"
  h=$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{end}}' "$(C giamsat)")
  v8="$(( $(so_canh_bao) - cb0 ))/$h"
elif [ $TRUOC = 1 ]; then v8=khong-co-giam-sat; else v8=LOI; fi
row K8 "0/healthy" "$v8" "Tap luong hop le K10: 0 canh bao moi (da cho xu ly) / healthy"

# K1, K3, K2 - mot lan dang nhap sai (tai khoan gia, mat khau danh dau) + mot lan dang nhap dung
R=$RANDOM$RANDOM; MK="K2-matkhau-$R"; EM="k1-$R@example.test"
na=$(so_dong api $TEP_API); nw=$(so_dong web $TEP_WEB)
o=$(tools '
rid=$(c -o /dev/null -D - -X POST -H "Content-Type: application/json" -d "{\"email\":\"$EM\",\"password\":\"$MK\"}" $U/api/auth/login | tr -d "\r" | sed -n "s/^[Xx]-[Rr]equest-[Ii][Dd]: //p")
echo "RID=${rid:-khong}"
T=$(tok a@example.test MatKhauA-2026); c -o /dev/null -H "Authorization: Bearer $T" $U/api/me; echo "TOK=$T"' -e EM="$EM" -e MK="$MK")
RID=$(printf '%s\n' "$o" | sed -n 's/^RID=//p'); TOK=$(printf '%s\n' "$o" | sed -n 's/^TOK=//p')
sleep 1
EVA=$(tu_dong api $TEP_API "$na"); EVW=$(tu_dong web $TEP_WEB "$nw")
if [ -z "$o" ]; then v1=LOI; else
v1=$(EVA="$EVA" RID="$RID" TK="$(tk "$EM")" py '
import json, os
from datetime import datetime
ky_vong = {"su_kien": "authn_login_fail", "ket_qua": 401, "duong_dan": "/api/auth/login",
           "tai_khoan_bam": os.environ["TK"], "ly_do": "khong_co_tai_khoan", "request_id": os.environ["RID"]}
ra = "khong-co-su-kien"
for d in os.environ["EVA"].splitlines():
    try: e = json.loads(d)
    except ValueError: continue
    if e.get("request_id") != os.environ["RID"]: continue          # DUNG su kien cua yeu cau K1
    sai = [k for k, v in ky_vong.items() if e.get(k) != v]
    sai += [k for k in ("ip", "id_su_kien", "phien_ban_schema") if not e.get(k)]
    try: datetime.fromisoformat(e["thoi_gian"].replace("Z", "+00:00"))
    except (KeyError, ValueError): sai.append("thoi_gian")
    ra = "du" if not sai else "sai:" + ",".join(sai)
print(ra)')
fi
row K1 "du" "$v1" "Su kien CUA yeu cau dang nhap sai: dung loai, gia tri, khi/dau/ai/gi"
if [ -z "$o" ]; then v3=LOI; elif [ "$RID" = khong ] || [ -z "$RID" ]; then v3="0/2"; else
  k=0; printf '%s\n' "$EVW" | grep -q "\"request_id\":\"$RID\"" && k=$((k + 1))
  printf '%s\n' "$EVA" | grep -q "\"request_id\":\"$RID\"" && k=$((k + 1)); v3="$k/2"
fi
row K3 "2/2" "$v3" "Request-ID tra ve co trong nhat ky Nginx va su kien API"
info "K3: request_id cua lan dang nhap sai = ${RID:-khong co}"
if [ -z "$o" ] || [ -z "$TOK" ] || [ "$TOK" = null ]; then v2=LOI; else
  # Truoc het: moi nguon thuoc pham vi phai doc duoc va co du lieu; thieu nguon -> LOI, khong coi la "khong lo".
  NG="web api db cache"; [ $TRUOC = 0 ] && NG="$NG giamsat"; thieu=""
  for s in $NG; do docker logs "$(C $s)" >/dev/null 2>&1 || thieu+=" logs:$s"; done
  if [ $TRUOC = 0 ]; then
    for p in "api $TEP_API" "web $TEP_WEB"; do set -- $p
      docker exec "$(C $1)" sh -c "[ -s $2 ] && [ -r $2 ]" 2>/dev/null || thieu+=" tep:$1"; done
  fi
  if [ -n "$thieu" ]; then v2="LOI-thieu-nguon:${thieu# }"; else
    TAT=$( { [ $TRUOC = 0 ] && { docker exec "$(C api)" cat $TEP_API; docker exec "$(C web)" cat $TEP_WEB; }
             for s in $NG; do docker logs "$(C $s)" 2>&1; done; } 2>/dev/null)
    sig=${TOK##*.}
    v2=$(( $(printf '%s' "$TAT" | grep -c -- "$MK") + $(printf '%s' "$TAT" | grep -c -- "$sig") + $(printf '%s' "$TAT" | grep -ci -- "$EM") + $(printf '%s' "$TAT" | grep -c "Bearer ") ))
  fi
fi
row K2 "0" "$v2" "4 du lieu danh dau trong nhat ky + docker logs (nguon doc duoc)"
info "K2: nguon: docker logs ($( [ $TRUOC = 0 ] && echo 'web api db cache giamsat' || echo 'web api db cache')) $( [ $TRUOC = 0 ] && echo '+ 2 tep nhat ky'); tim mat khau danh dau, chu ky token cua A, email ro, chuoi 'Bearer ' (khong in gia tri)"
TOK=""

# K4 - chong chen nhat ky: ten truong JSON va User-Agent mang chuoi gia dang mot su kien (danh dau nguoi_dung=k4gia)
na=$(so_dong api $TEP_API); nw=$(so_dong web $TEP_WEB)
o=$(tools '
T=$(tok a@example.test MatKhauA-2026)
c -o /dev/null -X PATCH -H "Authorization: Bearer $T" -H "Content-Type: application/json" \
  -d "{\"x\\n{\\\"su_kien\\\":\\\"authn_login_success\\\",\\\"nguoi_dung\\\":\\\"k4gia\\\"}\":1}" $U/api/me
c -o /dev/null -A "k4\",\"su_kien\":\"authn_login_success\",\"nguoi_dung\":\"k4gia" $U/api/products; echo xong')
sleep 1
if [ -z "$o" ]; then v4=LOI; else
v4=$(EVA="$(tu_dong api $TEP_API "$na")" EVW="$(tu_dong web $TEP_WEB "$nw")" py '
import json, os
a, w = os.environ["EVA"].splitlines(), os.environ["EVW"].splitlines()
if not a and not w: print("khong-co-nhat-ky"); raise SystemExit
hong = gia = 0
for d in a + w:
    try: e = json.loads(d)
    except ValueError: hong += 1; continue
    if e.get("nguoi_dung") == "k4gia" or (e.get("dich_vu") == "minishop-web" and "su_kien" in e): gia += 1   # dong gia do chen
co = any("input_validation_fail" in d for d in a)
print(f"{hong}/{gia}" + ("" if co else "/khong-ghi"))')
fi
row K4 "0/0" "$v4" "Chen nhat ky (2 dau vao mau): dong hong / su kien gia"

# K7 - thao tac quan tri doi trang thai don duoc ghi vet (T7 cua Bai 1); buoc chuyen sai bi tu choi.
# Moi lan chay tao mot don THU (cua khach c@, cho thanh toan) de chay lai duoc ma khong dung don mau 1-4.
na=$(so_dong api $TEP_API)
DON=$(docker exec "$(C db)" psql -U minishop -d minishop -qtAc \
      "INSERT INTO orders (customer_id, total, status, partner) VALUES (3, 1000, 'pending', 'giaohangnhanh') RETURNING id" 2>/dev/null | head -1)
if [ -z "$DON" ]; then v7="LOI-khong-tao-duoc-don-thu"; else
o=$(tools '
T=$(tok admin@example.test QuanTri-2026)
c -o /dev/null -w "%{http_code} " -X PATCH -H "Authorization: Bearer $T" -H "Content-Type: application/json" -d "{\"status\":\"cancelled\"}" $U/api/admin/orders/$DON
c -o /dev/null -w "%{http_code}" -X PATCH -H "Authorization: Bearer $T" -H "Content-Type: application/json" -d "{\"status\":\"shipped\"}" $U/api/admin/orders/$DON' -e DON="$DON")
sleep 1
if [ "$o" != "200 409" ]; then v7="LOI-http:${o:-khong}"; else
v7=$(DON=$DON EVA="$(tu_dong api $TEP_API "$na")" py '
import json, os
for d in os.environ["EVA"].splitlines():
    e = json.loads(d)
    if e.get("hanh_dong") == "doi_trang_thai_don" and e.get("tai_nguyen") == "order:" + os.environ["DON"]:
        print("co-vet" if (e.get("nguoi_dung"), e.get("truoc"), e.get("sau")) == ("4", "pending", "cancelled") else "vet-thieu"); break
else: print("khong-vet")')
fi; fi
row K7 "co-vet" "$v7" "Quan tri huy don thu (200) roi giao don da huy (409): vet ai/doi tuong/truoc/sau"

# K5 - R1: 6 lan sai vao MOT tai khoan gia moi tao (nhom moi -> khong bi giam lap cua lan chay truoc)
lam_sach; cb=$(so_canh_bao); EM5="k5-$RANDOM$RANDOM@example.test"
o=$(tools 'for i in 1 2 3 4 5 6; do c -o /dev/null -w "%{http_code} " -X POST -H "Content-Type: application/json" -d "{\"email\":\"$EM5\",\"password\":\"sai-$i\"}" $U/api/auth/login; done' -e EM5="$EM5")
info "K5: ma HTTP 6 lan dang nhap sai: ${o:-khong} (ky vong 5 x 401 roi 429 do API khoa tam)"
if [ -z "$o" ]; then v5=LOI
elif [ "$o" != "401 401 401 401 401 429 " ]; then v5="ma-http-khac"
else v5=$(cho_canh_bao R1 "$cb" "$(tk "$EM5")"); [ "$v5" = khong-co-giam-sat ] && [ $TRUOC = 0 ] && v5=LOI; fi
row K5 "R1" "$v5" "6 lan sai vao 1 tai khoan -> R1 DUNG tai khoan do trong 15 giay"

# K6 - R3: A gui yeu cau toi 6 ma don khong phai cua A (bi tu choi 404)
cho_het_chan R3 1 60; cb=$(so_canh_bao)
o=$(tools 'T=$(tok a@example.test MatKhauA-2026); for i in 2 3 5 6 7 8; do c -o /dev/null -w "%{http_code} " -H "Authorization: Bearer $T" $U/api/orders/$i; done')
info "K6: ma HTTP: ${o:-khong}"
if [ -z "$o" ]; then v6=LOI
elif [ "$o" != "404 404 404 404 404 404 " ]; then v6="ma-http-khac"
else v6=$(cho_canh_bao R3 "$cb" 1); [ "$v6" = khong-co-giam-sat ] && [ $TRUOC = 0 ] && v6=LOI; fi
row K6 "R3" "$v6" "A gui 6 yeu cau don khong duoc phep -> R3 cho nguoi dung 1"

# K11 - vong doi thu hoi: nhieu token, tai khoan khac, quyen thu hoi, token moi, ben vung qua khoi dong lai cache
lam_sach; cb=$(so_canh_bao)
o=$(tools 'echo "A1=$(tok a@example.test MatKhauA-2026)"; echo "A2=$(tok a@example.test MatKhauA-2026)"
  echo "B=$(tok b@example.test MatKhauB-2026)"; echo "AD=$(tok admin@example.test QuanTri-2026)"')
A1=$(printf '%s\n' "$o" | sed -n 's/^A1=//p'); A2=$(printf '%s\n' "$o" | sed -n 's/^A2=//p')
TB=$(printf '%s\n' "$o" | sed -n 's/^B=//p'); AD=$(printf '%s\n' "$o" | sed -n 's/^AD=//p')
if [ -z "$A1" ] || [ "$A1" = null ] || [ -z "$AD" ] || [ "$AD" = null ]; then v11=LOI; else
  RV='c -o /dev/null -w "%{http_code}" -X POST -H "Authorization: Bearer $1" $U/api/admin/customers/1/revoke-sessions'
  m=$(tools "me \$A1; echo -n /; rv() { $RV; }; rv \$B; echo -n /; rv \$AD; echo -n /
    me \$A1; echo -n /; me \$A2; echo -n /; me \$B; echo -n /; me \$(tok a@example.test MatKhauA-2026)" \
    -e A1="$A1" -e A2="$A2" -e B="$TB" -e AD="$AD")
  docker restart "$(C cache)" >/dev/null 2>&1
  for _ in $(seq 20); do [ "$(docker inspect -f '{{.State.Health.Status}}' "$(C cache)")" = healthy ] && break; sleep 1; done
  m2=$(tools 'me $A1' -e A1="$A1")
  if [ $TRUOC = 1 ]; then r=khong; else
    sleep 3; r=$(canh_bao_moi "$cb" | py '
import json, sys
n = sum(1 for d in sys.stdin if d.strip() and json.loads(d)["quy_tac"] == "R5")
print(f"R5x{n}" if n else "khong")')
    co_giamsat || r=LOI
  fi
  v11="$m/$m2/$r"; [ "$r" = LOI ] && v11=LOI
fi
A1=""; A2=""; TB=""; AD=""
row K11 "200/403/200/401/401/200/200/401/R5x2" "$v11" "Thu hoi phien cua A: quyen, 2 token, B, token moi, sau khoi dong lai cache"
info "K11: thu tu = A1 truoc | khach goi thu hoi | admin thu hoi | A1 | A2 | B | A moi | A1 sau khi khoi dong lai cache | canh bao"

# K14 - khoi dong lai bo giam sat: khong doc lai, khong luu trung, khong canh bao lai
if ! co_giamsat; then [ $TRUOC = 1 ] && v14=khong-co-giam-sat || v14=LOI; else
  cho_xu_ly; n0=$(gs sh -c 'wc -l < /du_lieu/luu_tru.jsonl'); c0=$(so_canh_bao)
  docker restart "$(C giamsat)" >/dev/null 2>&1; sleep 3
  for _ in $(seq 20); do [ "$(docker inspect -f '{{.State.Health.Status}}' "$(C giamsat)")" = healthy ] && break; sleep 1; done
  cho_xu_ly; n1=$(gs sh -c 'wc -l < /du_lieu/luu_tru.jsonl'); c1=$(so_canh_bao)
  dup=$(gs cat /du_lieu/luu_tru.jsonl | RID="$RID" py '
import json, sys
print(sum(1 for d in sys.stdin if (b := json.loads(d))["nguon"] == "api" and json.loads(b["dong"]).get("request_id") == __import__("os").environ["RID"]))')
  v14="$((n1 - n0))/${dup:-LOI}/$((c1 - c0))"
fi
row K14 "0/1/0" "$v14" "Khoi dong lai giamsat: dong luu moi / ban sao su kien K1 / canh bao moi"

# K9 - ban luu (khong pha huy): chuoi bam KHOP NEO; ban luu con DUNG su kien K1 cua API
if ! co_giamsat; then [ $TRUOC = 1 ] && v9=khong-co-ban-luu || v9=LOI; else
  set -- $(docker logs "$(C giamsat)" 2>&1 | sed -n 's/^NEO [^ ]* so_dong=\([0-9]*\) bam=\([0-9a-f]*\)$/\1 \2/p' | tail -1)
  gs python /app/kiem_chuoi.py "$@" >/dev/null; rc=$?
  case $rc in 0) k1=khop-neo ;; 3) k1=chua-xac-minh-neo ;; 1) k1=gay ;; *) k1=LOI ;; esac
  info "K9: neo dung de doi chieu: dong ${1:-?} (phan ghi sau neo chi hop le noi bo)"
  k3=$(gs cat /du_lieu/luu_tru.jsonl | RID="$RID" py '
import json, os, sys
for d in sys.stdin:
    b = json.loads(d)
    if b["nguon"] == "api":
        e = json.loads(b["dong"])
        if e.get("request_id") == os.environ["RID"] and e.get("su_kien") == "authn_login_fail": print("con"); break
else: print("mat")')
  v9="$k1/${k3:-LOI}"; [ "$k1" = LOI ] && v9=LOI
fi
row K9 "khop-neo/con" "$v9" "Chuoi bam doi chieu neo / ban luu con su kien K1 (nguon api)"

# K12 - logic quy tac R1-R7 tren su kien gia lap (duoi/dung/vuot nguong, hop le, giam lap, lech thu tu)
if ! co_giamsat; then [ $TRUOC = 1 ] && v12=khong-co-giam-sat || v12=LOI; e12="N/N"; else
  r12=$(gs python /app/kiem_quy_tac.py | sed -n 's/^KQ12=//p'); v12=${r12:-LOI}; e12="${r12#*/}/${r12#*/}"
  [ -z "$r12" ] && e12="N/N"
fi
row K12 "${e12}" "$v12" "Logic quy tac R1-R7 tren su kien gia lap (kiem_quy_tac.py)"

# K13 - (chi voi --pha-huy) mo phong xoa dau vet: cat rong nhat ky API -> R0, ban luu con su kien K1
if [ $PHA_HUY = 0 ]; then v13="BO QUA (--pha-huy)"
elif ! co_giamsat; then [ $TRUOC = 1 ] && v13=khong-co-giam-sat || v13=LOI; else
  cb=$(so_canh_bao)
  docker exec "$(C api)" sh -c ": > $TEP_API" 2>/dev/null          # mo phong ke da chiem API (uid 10001)
  k2=$(cho_canh_bao R0 "$cb" api)
  k3=$(gs grep -c "$RID" /du_lieu/luu_tru.jsonl | awk '{print ($1 > 0) ? "con" : "mat"}')
  v13="$k2/${k3:-mat}"
fi
row K13 "R0/con" "$v13" "Cat rong nhat ky API -> R0 / ban luu con su kien K1"

lam_sach
printf '%s' "$KQ" | sort -t K -k2 -n
printf '%s' "$GHI"
echo "Tong ket: $NKD KHONG DAT, $NLOI LOI"
[ "$NLOI" -gt 0 ] && return 2
[ "$NKD" -gt 0 ] && return 1
return 0
}
main | tee "$OUT"
rc=${PIPESTATUS[0]}
echo "Da ghi ket qua vao $OUT (ma thoat $rc)"
exit "$rc"
