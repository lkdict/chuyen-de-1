"""Bo phat hien don gian cua MiniShop (Bai 7) - minh hoa cach mot SIEM lam viec, KHONG thay SIEM that.

Moi giay:
  1. Doc phan moi cua hai tep nhat ky (gan CHI DOC): su kien an ninh cua API, truy cap cua Nginx.
  2. Chep tung dong TRON vao ban luu rieng /du_lieu/luu_tru.jsonl, noi bang chuoi bam SHA-256.
     Moi ban ghi mang vi tri nguon (inode, byte cuoi) va thoi diem NHAN (khac thoi diem su kien xay ra).
     Ban luu cung la diem kiem (checkpoint): khoi dong lai thi doc tiep tu byte cuoi da luu cua moi nguon,
     khong doc lai, khong luu trung, khong canh bao lai su kien cu.
  3. Ap cac quy tac trong quy_tac.json (dem so lan / so gia tri khac nhau trong cua so thoi gian),
     ghi canh bao vao /du_lieu/canh_bao.jsonl va ra stdout.
  4. Tu giam sat: tep nguon bi cat ngan / bi thay -> R0; nguon mat, khong doc duoc -> R8.
     Trang thai tung nguon (do tre, lan cuoi co du lieu, dong hong, thoi gian loi...) ghi vao
     /du_lieu/trang_thai.json; healthcheck doc tep nay.
Gioi han (lab): mot tien trinh, trang thai cua so dem nam trong bo nho (dung lai tu ban luu khi khoi dong),
su kien cua mot nhom gia dinh den gan dung thu tu thoi gian.
"""
import collections
import hashlib
import json
import os
import time
from datetime import datetime, timezone

NGUON = {"api": os.environ.get("NHAT_KY_API", "/nhat_ky/api/su_kien.jsonl"),
         "web": os.environ.get("NHAT_KY_WEB", "/nhat_ky/web/truy_cap.jsonl")}
DL = os.environ.get("DU_LIEU", "/du_lieu")
LUU_TRU, CANH_BAO = f"{DL}/luu_tru.jsonl", f"{DL}/canh_bao.jsonl"
SONG, TRANG_THAI = f"{DL}/song", f"{DL}/trang_thai.json"
QUY_TAC = json.load(open(os.environ.get("QUY_TAC", "/app/quy_tac.json"), encoding="utf-8"))
NEO_GIAY = 60              # chu ky in "neo" (bam moi nhat) ra stdout = mot noi luu khac
MAX_NHOM = 10000           # tran so nhom dang dem (chong phinh bo nho khi so IP/tai khoan tang)


def bay_gio():
    return datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def iso(t):
    return datetime.fromtimestamp(t, timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def thoi_diem(ev, nhan):
    """(thoi diem su kien, hop_le). Thoi gian thieu/sai -> dung thoi diem nhan VA danh dau, khong am tham."""
    try:
        return datetime.fromisoformat(ev["thoi_gian"].replace("Z", "+00:00")).timestamp(), True
    except (KeyError, TypeError, ValueError, AttributeError):
        return nhan, False


def bam_ban_ghi(truoc, bg):
    noi_dung = json.dumps({k: bg[k] for k in ("nguon", "inode", "cuoi", "nhan_luc", "dong")},
                          ensure_ascii=True, sort_keys=True)
    return hashlib.sha256(f"{truoc}|{noi_dung}".encode()).hexdigest()


class LuuTru:
    """Ban luu chi GHI THEM theo cach lap trinh (khong phai kho bat bien); moi dong mang bam dong truoc."""

    def __init__(self):
        self.bam, self.so, self.diem = "0" * 64, 0, {}     # diem: nguon -> (inode, byte cuoi da luu)
        self.gan_day = []                                   # (nguon, dong) trong 10 phut cuoi, de dung lai bo dem
        if os.path.exists(LUU_TRU):                         # khoi dong lai: noi tiep chuoi va diem kiem
            moc = time.time() - 600
            with open(LUU_TRU, encoding="utf-8") as f:
                for d in f:
                    if not d.endswith("\n"):
                        break                               # dong cuoi ghi do: bo, se doc lai tu nguon
                    bg = json.loads(d)
                    self.bam, self.so = bg["bam"], self.so + 1
                    if "inode" in bg:
                        self.diem[bg["nguon"]] = (bg["inode"], bg["cuoi"])
                    if bg.get("nhan_t", 0) >= moc:
                        self.gan_day.append((bg["nguon"], bg["dong"]))

    def ghi(self, nguon, inode, cuoi, dong):
        nhan = time.time()
        bg = {"nguon": nguon, "inode": inode, "cuoi": cuoi, "nhan_luc": iso(nhan), "dong": dong}
        bam = bam_ban_ghi(self.bam, bg)
        bg.update({"nhan_t": round(nhan, 3), "bam_truoc": self.bam, "bam": bam})
        with open(LUU_TRU, "a", encoding="utf-8") as f:
            f.write(json.dumps(bg, ensure_ascii=True) + "\n")
        self.bam, self.so = bam, self.so + 1
        self.diem[nguon] = (inode, cuoi)
        return nhan


def canh_bao(qt, gia_tri, so_dem, tu, den, mau, **them):
    cb = {"thoi_gian": bay_gio(), "quy_tac": qt["id"], "ten": qt["ten"], "muc": qt["muc"],
          "mo_ta": qt["mo_ta"], "nhom_theo": qt.get("nhom_theo", "-"), "gia_tri": gia_tri,
          "so_dem": so_dem, "cua_so_giay": qt.get("cua_so_giay", 0), "tu": iso(tu), "den": iso(den),
          "request_id_mau": mau}
    cb.update(them)
    dong = json.dumps(cb, ensure_ascii=True)
    with open(CANH_BAO, "a", encoding="utf-8") as f:
        f.write(dong + "\n")
    print("CANH BAO " + dong, flush=True)
    return cb


class BoDem:
    """Dem theo (quy tac, nhom) trong cua so truot.
    - cua_so_giay: cua so phat hien (dem su kien trong bao lau).
    - nguong: so lan / so gia tri khac nhau de canh bao.
    - chan_lap_giay: sau mot canh bao, KHONG canh bao lai cung (quy tac, nhom) trong khoang nay
      (mac dinh = cua_so_giay). Day la giam lap (suppression) theo NHOM: nhom khac van canh bao binh thuong."""

    def __init__(self, phat=canh_bao):
        self.cua_so = collections.defaultdict(collections.deque)   # khoa -> [(t, gia tri, rid, t_hop_le)]
        self.da_bao = {}                                           # khoa -> t canh bao gan nhat
        self.phat, self.bo_nhom = phat, 0

    def xet(self, nguon, ev, nhan=None, im_lang=False):
        nhan = time.time() if nhan is None else nhan
        for qt in QUY_TAC:
            if qt["nguon"] != nguon or any(ev.get(k) != v for k, v in qt["dieu_kien"].items()):
                continue
            t, hop_le = thoi_diem(ev, nhan)
            khoa = (qt["id"], str(ev.get(qt["nhom_theo"], "-")))
            if khoa not in self.cua_so and len(self.cua_so) >= MAX_NHOM:
                self.bo_nhom += 1                                 # het cho: bo qua va DEM so lan bo qua
                continue
            q = self.cua_so[khoa]
            truong = qt["dem"].split(":", 1)[1] if qt["dem"].startswith("khac_nhau:") else None
            q.append((t, ev.get(truong) if truong else None, ev.get("request_id", "-"), hop_le))
            moi_nhat = max(x[0] for x in q)                       # chiu duoc su kien den lech thu tu chut it
            while q and min(x[0] for x in q) < moi_nhat - qt["cua_so_giay"]:
                q.remove(min(q, key=lambda x: x[0]))
            n = len({x[1] for x in q}) if truong else len(q)
            chan = qt.get("chan_lap_giay", qt["cua_so_giay"])
            if n >= qt["nguong"] and self.da_bao.get(khoa, -1e18) < moi_nhat - chan:
                self.da_bao[khoa] = moi_nhat
                if not im_lang:
                    loi = sum(1 for x in q if not x[3])
                    self.phat(qt, khoa[1], n, min(x[0] for x in q), moi_nhat, [x[2] for x in list(q)[-5:]],
                              **({"so_su_kien_thoi_gian_loi": loi} if loi else {}))

    def don_dep(self, bay):
        """Bo nhom khong con su kien trong cua so va het thoi gian chan lap."""
        dai = {qt["id"]: max(qt["cua_so_giay"], qt.get("chan_lap_giay", qt["cua_so_giay"])) for qt in QUY_TAC}
        for khoa in list(self.cua_so):
            q = self.cua_so[khoa]
            if (not q or max(x[0] for x in q) < bay - dai.get(khoa[0], 600)) and \
                    self.da_bao.get(khoa, -1e18) < bay - dai.get(khoa[0], 600):
                del self.cua_so[khoa]
                self.da_bao.pop(khoa, None)


def ghi_trang_thai(tt, luu, dem, neo):
    tam = TRANG_THAI + ".tam"
    with open(tam, "w", encoding="utf-8") as f:
        json.dump({"cap_nhat": bay_gio(), "nguon": tt, "ban_luu_so_dong": luu.so, "neo_cuoi": neo,
                   "so_nhom_dang_dem": len(dem.cua_so), "so_nhom_bi_bo_qua": dem.bo_nhom}, f, ensure_ascii=True)
    os.replace(tam, TRANG_THAI)


def main():
    luu, dem = LuuTru(), BoDem()
    for nguon, dong in luu.gan_day:                    # dung lai cua so dem, KHONG phat lai canh bao cu
        try:
            ev = json.loads(dong)
        except ValueError:
            continue
        if isinstance(ev, dict):
            dem.xet(nguon, ev, im_lang=True)
    tt = {k: {"trang_thai": "chua_co", "inode": None, "da_doc": 0, "kich_thuoc": 0, "do_tre_byte": 0,
              "lan_doc_cuoi": None, "lan_co_dong_moi": None, "so_dong_hong": 0, "so_thoi_gian_loi": 0}
          for k in NGUON}
    vi_tri = {k: [*luu.diem.get(k, (None, 0)), b""] for k in NGUON}   # inode, byte da luu, phan dong chua tron
    lan_neo, lan_don, neo = 0.0, time.time(), None
    print(f"giamsat: bat dau, ban luu co {luu.so} dong, bam cuoi {luu.bam[:16]}..., diem kiem {luu.diem}",
          flush=True)
    while True:
        for nguon, tep in NGUON.items():
            s, vt = tt[nguon], vi_tri[nguon]
            try:
                st = os.stat(tep)
                with open(tep, "rb") as f:
                    if vt[0] is not None and (st.st_ino != vt[0] or st.st_size < vt[1]):
                        canh_bao({"id": "R0", "ten": "NHAT_KY_BI_CAT_HOAC_THAY", "muc": "CRITICAL",
                                  "mo_ta": f"Tep nhat ky {nguon} ngan di hoac bi thay (da luu toi byte {vt[1]}, "
                                           f"nay {st.st_size} byte, inode {vt[0]}->{st.st_ino})",
                                  "nhom_theo": "nguon"}, nguon, 1, time.time(), time.time(), [])
                        vt[1], vt[2] = 0, b""
                    vt[0] = st.st_ino
                    f.seek(vt[1] + len(vt[2]))
                    du_lieu = f.read()
            except FileNotFoundError:
                if s["trang_thai"] not in ("chua_co", "mat"):
                    canh_bao({"id": "R8", "ten": "NGUON_NHAT_KY_LOI", "muc": "CRITICAL",
                              "mo_ta": f"Khong con thay tep nhat ky {nguon}", "nhom_theo": "nguon"},
                             nguon, 1, time.time(), time.time(), [], ly_do="mat_tep")
                s["trang_thai"] = "mat" if s["trang_thai"] != "chua_co" else "chua_co"
                continue
            except PermissionError:
                if s["trang_thai"] != "khong_doc_duoc":
                    canh_bao({"id": "R8", "ten": "NGUON_NHAT_KY_LOI", "muc": "CRITICAL",
                              "mo_ta": f"Khong co quyen doc tep nhat ky {nguon}", "nhom_theo": "nguon"},
                             nguon, 1, time.time(), time.time(), [], ly_do="khong_co_quyen")
                s["trang_thai"] = "khong_doc_duoc"
                continue
            s.update(trang_thai="ok", inode=st.st_ino, kich_thuoc=st.st_size, lan_doc_cuoi=bay_gio())
            khoi = vt[2] + du_lieu
            *dong_tron, vt[2] = khoi.split(b"\n")
            cuoi = vt[1]
            for raw in dong_tron:
                cuoi += len(raw) + 1
                dong = raw.decode("utf-8", "replace")
                if not dong.strip():
                    continue
                nhan = luu.ghi(nguon, st.st_ino, cuoi, dong)
                s["lan_co_dong_moi"] = bay_gio()
                try:
                    ev = json.loads(dong)
                except ValueError:
                    s["so_dong_hong"] += 1                     # dong hong van duoc luu, khong ap quy tac
                    continue
                if isinstance(ev, dict):
                    if not thoi_diem(ev, nhan)[1]:
                        s["so_thoi_gian_loi"] += 1
                    dem.xet(nguon, ev, nhan)
            vt[1] = cuoi
            s["da_doc"], s["do_tre_byte"] = cuoi, st.st_size - cuoi
        if time.time() - lan_neo >= NEO_GIAY:
            lan_neo = time.time()
            neo = {"thoi_gian": bay_gio(), "so_dong": luu.so, "bam": luu.bam}
            print(f"NEO {neo['thoi_gian']} so_dong={luu.so} bam={luu.bam}", flush=True)
        if time.time() - lan_don >= 60:
            lan_don = time.time()
            dem.don_dep(time.time())
        ghi_trang_thai(tt, luu, dem, neo)
        with open(SONG, "w") as f:
            f.write(bay_gio())
        time.sleep(1)


if __name__ == "__main__":
    main()
