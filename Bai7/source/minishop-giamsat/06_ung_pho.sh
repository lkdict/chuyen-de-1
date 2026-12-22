#!/usr/bin/env bash
# Cong cu ung pho su co cho MiniShop (Bai 7). Chay tren may ao, can quyen docker.
# Phat hien / dieu tra:
#   bash 06_ung_pho.sh canh-bao [n]            n canh bao moi nhat (mac dinh 10)
#   bash 06_ung_pho.sh trang-thai               tinh trang cua chinh he thong giam sat (tung nguon, do tre, neo)
#   bash 06_ung_pho.sh tra-cuu <request_id>    moi dong nhat ky (Nginx + API) cua mot yeu cau
#   bash 06_ung_pho.sh loc <truong>=<gia_tri>  dong thoi gian theo mot truong, vd. nguoi_dung=1, ip=192.168.0.1
#   bash 06_ung_pho.sh kiem-chuoi              kiem tra chuoi bam cua ban luu, doi chieu NEO moi nhat
# Ngan chan (trang thai luu trong CSDL, giu qua khoi dong lai):
#   bash 06_ung_pho.sh thu-hoi <id>            vo hieu MOI token da cap cho tai khoan <id> (khong chan dang nhap moi)
#   bash 06_ung_pho.sh khoa <id> | mo-khoa <id> khoa quan tri: chan cap token moi cho toi khi mo khoa
#                                              (khong vo hieu token da cap)
#   bash 06_ung_pho.sh ngan-chan <id>          khoa + thu-hoi: dung khi nghi tai khoan bi chiem
# Bang chung:
#   bash 06_ung_pho.sh thu-bang-chung [ly_do]  goi bang chung CO BAN cua lab -> bang_chung/<thoi_gian>/
#                                              (manifest, SHA-256, phieu bang chung); chua phai quy trinh phap chung so
# Moi lenh ngan chan / thu bang chung duoc ghi vao bang_chung/ung_pho.log (thoi gian, ai, lam gi, ly do).
# Nhat ky ung pho chi ghi MA tai khoan, khong ghi email.
set -euo pipefail
cd "$(dirname "$0")"
C() { echo "minishop-$1-1"; }
can_giamsat() { [ "$(docker inspect -f '{{.State.Status}}' "$(C giamsat)" 2>/dev/null)" = running ] ||
  { echo "Dich vu giamsat khong chay (ban 'truoc' khong co giam sat)."; exit 1; }; }
ghi_ung_pho() { mkdir -p bang_chung; chmod 700 bang_chung
  echo "$(date -u +%FT%TZ) nguoi_thuc_hien=$(id -un) $*" >> bang_chung/ung_pho.log; }
gs_py() { docker exec -i "$(C giamsat)" python - "$@"; }
sql() { docker exec "$(C db)" psql -U minishop -d minishop -tAq -v ON_ERROR_STOP=1 -c "$1"; }
can_id() { [[ "${1:-}" =~ ^[0-9]+$ ]] || { echo "Dung: $LENH <id_nguoi_dung> [ly_do]"; exit 2; }
  [ "$(sql "SELECT count(*) FROM customers WHERE id = $1")" = 1 ] || { echo "Khong co tai khoan id=$1"; exit 1; }
  sql "SELECT 1 FROM information_schema.tables WHERE table_name = 'phien_an_ninh'" | grep -q 1 ||
    { echo "CSDL chua co bang phien_an_ninh (ban 'truoc' khong ho tro thu hoi/khoa)."; exit 1; }; }
thu_hoi() { sql "INSERT INTO phien_an_ninh (customer_id, token_version) VALUES ($1, 1) ON CONFLICT (customer_id)
  DO UPDATE SET token_version = phien_an_ninh.token_version + 1, cap_nhat = now()"; }
khoa() { sql "INSERT INTO phien_an_ninh (customer_id, khoa_quan_tri) VALUES ($1, $2) ON CONFLICT (customer_id)
  DO UPDATE SET khoa_quan_tri = $2, cap_nhat = now()"; }

LENH=${1:-}
case "$LENH" in
  canh-bao)
    can_giamsat
    gs_py "${2:-10}" <<'PY'
import json, sys
try: dong = open("/du_lieu/canh_bao.jsonl").read().splitlines()[-int(sys.argv[1]):]
except FileNotFoundError: dong = []
if not dong: print("Chua co canh bao (khong co canh bao KHONG co nghia la khong co gi: xem 'trang-thai').")
for d in dong:
    c = json.loads(d)
    them = f' so_su_kien_thoi_gian_loi={c["so_su_kien_thoi_gian_loi"]}' if "so_su_kien_thoi_gian_loi" in c else ""
    print(f'{c["thoi_gian"]} {c["muc"]:8} {c["quy_tac"]} {c["ten"]:24} {c["nhom_theo"]}={c["gia_tri"]} so_dem={c["so_dem"]}{them}')
    if c["request_id_mau"]: print(f'    request_id: {", ".join(c["request_id_mau"][-3:])}')
PY
    ;;
  trang-thai)
    can_giamsat
    gs_py <<'PY'
import json, time, os
t = json.load(open("/du_lieu/trang_thai.json"))
print(f'cap nhat {t["cap_nhat"]} (vong lap song: {time.time() - os.path.getmtime("/du_lieu/song"):.0f} giay truoc)')
for k, n in t["nguon"].items():
    print(f'  nguon {k:4} {n["trang_thai"]:15} da_doc={n["da_doc"]} kich_thuoc={n["kich_thuoc"]} do_tre_byte={n["do_tre_byte"]}'
          f' dong_moi_cuoi={n["lan_co_dong_moi"]} dong_hong={n["so_dong_hong"]} thoi_gian_loi={n["so_thoi_gian_loi"]}')
print(f'  ban luu {t["ban_luu_so_dong"]} dong; neo cuoi: {t["neo_cuoi"]}')
print(f'  nhom dang dem {t["so_nhom_dang_dem"]}, nhom bi bo qua (het cho) {t["so_nhom_bi_bo_qua"]}')
PY
    ;;
  tra-cuu|loc)
    can_giamsat
    [ -n "${2:-}" ] || { echo "Thieu tham so."; exit 2; }
    gs_py "$1" "$2" <<'PY'
import json, sys
lenh, q = sys.argv[1], sys.argv[2]
k, v = ("request_id", q) if lenh == "tra-cuu" else q.split("=", 1)
ra = []
for tep in ("/nhat_ky/web/truy_cap.jsonl", "/nhat_ky/api/su_kien.jsonl"):
    try: dong = open(tep).read().splitlines()
    except FileNotFoundError: print(f"  (khong doc duoc {tep})"); continue
    for d in dong:
        try: e = json.loads(d)
        except ValueError: continue
        if str(e.get(k)) == v: ra.append(e)
ra.sort(key=lambda e: e.get("thoi_gian", ""))
for e in ra:
    if e.get("dich_vu") == "minishop-web":
        print(f'{e["thoi_gian"]} WEB {e["ip"]:15} {e["phuong_thuc"]:5} {e["duong_dan"]:28} {e["trang_thai"]} gioi_han={e.get("gioi_han") or "-"} rid={e["request_id"][:8]}')
    else:
        chi = {x: e[x] for x in ("nguoi_dung", "tai_khoan_bam", "tai_nguyen", "hanh_dong", "truoc", "sau", "ly_do", "ket_qua") if x in e}
        print(f'{e["thoi_gian"]} API {e.get("ip","-"):15} {e["su_kien"]:22} {chi} rid={e.get("request_id","-")[:8]}')
print(f"-- {len(ra)} dong (chi trong hai tep nhat ky hien tai; dong da bi xoa khoi nguon xem trong ban luu)")
PY
    ;;
  kiem-chuoi)
    can_giamsat
    neo=$(docker logs "$(C giamsat)" 2>&1 | sed -n 's/^NEO \([^ ]*\) so_dong=\([0-9]*\) bam=\([0-9a-f]*\)$/\1 \2 \3/p' | tail -1)
    if [ -z "$neo" ]; then echo "Khong tim thay NEO trong stdout cua giamsat -> chi kiem duoc tinh nhat quan noi bo."
      docker exec "$(C giamsat)" python /app/kiem_chuoi.py || true
    else set -- $neo; echo "NEO moi nhat: luc $1, dong $2, bam ${3:0:16}... (phan ghi sau luc nay CHUA duoc neo bao ve)"
      docker exec "$(C giamsat)" python /app/kiem_chuoi.py "$2" "$3" || true; fi ;;
  thu-hoi)
    can_id "${2:-}"; thu_hoi "$2"; ghi_ung_pho "thu-hoi nguoi_dung=$2 ly_do=${3:--}"
    echo "Da thu hoi MOI token da cap cho nguoi dung $2 (trang thai luu trong CSDL). Dang nhap moi VAN duoc - dung 'khoa' neu can." ;;
  khoa|mo-khoa)
    can_id "${2:-}"; khoa "$2" "$([ "$LENH" = khoa ] && echo true || echo false)"
    ghi_ung_pho "$LENH nguoi_dung=$2 ly_do=${3:--}"
    [ "$LENH" = khoa ] && echo "Da khoa quan tri nguoi dung $2: khong cap token moi. Token da cap VAN dung duoc toi khi het han - dung 'thu-hoi'." \
                       || echo "Da mo khoa nguoi dung $2." ;;
  ngan-chan)
    can_id "${2:-}"; khoa "$2" true; thu_hoi "$2"; ghi_ung_pho "ngan-chan (khoa + thu-hoi) nguoi_dung=$2 ly_do=${3:--}"
    echo "Da khoa va thu hoi moi token cua nguoi dung $2. Mo lai bang 'mo-khoa' sau khi xu ly (vd. dat lai mat khau)." ;;
  thu-bang-chung)
    TS=$(date -u +%Y%m%dT%H%M%SZ); D="bang_chung/$TS"; mkdir -p "$D"; chmod 700 bang_chung "$D"
    M="$D/manifest.tsv"; printf 'nguon\ttep\ttrang_thai\tbyte\tbat_dau\tket_thuc\tghi_chu\n' > "$M"
    THIEU=0
    thu() {  # thu <nguon> <tep> <lenh...> : chay lenh ghi ra tep, ghi ket qua vao manifest
      local ng=$1 tep=$2 bd kt; shift 2; bd=$(date -u +%FT%T.%3NZ)
      if "$@" > "$D/$tep" 2>"$D/.loi" && [ -s "$D/$tep" ]; then kt=$(date -u +%FT%T.%3NZ)
        printf '%s\t%s\tDA_THU\t%s\t%s\t%s\t-\n' "$ng" "$tep" "$(stat -c %s "$D/$tep")" "$bd" "$kt" >> "$M"
      else kt=$(date -u +%FT%T.%3NZ); THIEU=$((THIEU + 1))
        printf '%s\t%s\tTHIEU\t0\t%s\t%s\t%s\n' "$ng" "$tep" "$bd" "$kt" "$(head -c 120 "$D/.loi" | tr '\t\n' '  ')" >> "$M"
        rm -f "$D/$tep"; fi; }
    # 1) Trang thai DANG CHAY truoc (de thay doi nhat), roi 2) tep tren volume.
    thu "docker" container_trang_thai.json docker inspect "$(C web)" "$(C api)" "$(C db)" "$(C cache)" "$(C giamsat)"
    thu "compose" compose_ps.txt docker compose -f "$(cat .che_do 2>/dev/null || echo docker-compose.yml)" ps -a
    thu "giamsat" giamsat_trang_thai.json docker exec "$(C giamsat)" cat /du_lieu/trang_thai.json
    thu "giamsat" giamsat_stdout.log docker logs "$(C giamsat)"
    thu "api" su_kien.jsonl docker exec "$(C api)" cat /var/log/minishop/su_kien.jsonl
    thu "web" truy_cap.jsonl docker exec "$(C web)" cat /var/log/nginx/truy_cap.jsonl
    thu "giamsat" canh_bao.jsonl docker exec "$(C giamsat)" cat /du_lieu/canh_bao.jsonl
    thu "giamsat" luu_tru.jsonl docker exec "$(C giamsat)" cat /du_lieu/luu_tru.jsonl
    thu "ung_pho" ung_pho.log cat bang_chung/ung_pho.log
    thu "phien_ban" phien_ban.txt sh -c 'docker image inspect -f "{{.RepoTags}} {{.Id}}" minishop-api minishop-giamsat 2>/dev/null;
      git rev-parse HEAD 2>/dev/null || echo "git: khong phai repo git (ban nguon cuc bo)"'
    rm -f "$D/.loi"
    TT=$([ "$THIEU" = 0 ] && echo DAY_DU || echo "MOT_PHAN ($THIEU nguon thieu - xem manifest.tsv)")
    cat > "$D/phieu_bang_chung.txt" <<EOF
Ma bang chung   : BC-$TS
Mo ta           : goi bang chung co ban cua lab MiniShop Bai 7 (nhat ky, canh bao, ban luu, trang thai container)
Thoi gian (UTC) : $TS
Nguoi thu thap  : $(id -un)@$(hostname)
Ly do / vu viec : ${2:--}
Tinh trang goi  : $TT
Noi luu giu     : $(pwd)/$D   (quyen 700)
Ban giao        : (ghi tay: thoi gian - tu ai - cho ai - muc dich - ky xac nhan)
EOF
    ( cd "$D" && sha256sum -- * > SHA256SUMS )
    ghi_ung_pho "thu-bang-chung $D tinh_trang=$TT"
    echo "Da luu vao $D - $TT"
    echo "Ghi gia tri sau ra NOI KHAC (so tay, gui nguoi phu trach) de doi chieu ve sau:"
    echo "  sha256(SHA256SUMS) = $(sha256sum "$D/SHA256SUMS" | cut -d' ' -f1)"
    echo "(SHA256SUMS nam cung thu muc voi du lieu: ai sua duoc ca hai thi sha256sum -c van 'OK'.)" ;;
  *) sed -n '2,20p' "$0"; exit 2 ;;
esac
