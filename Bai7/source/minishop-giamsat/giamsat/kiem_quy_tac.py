"""Kiem thu LOGIC quy tac R1-R7 bang su kien JSON gia lap (Bai 7) - on dinh, khong can tai that.
Voi moi quy tac: duoi nguong / dung nguong / vuot nguong (khong bao lap) / hop le khong canh bao /
ngoai cua so / het thoi gian chan lap. Them: su kien lech thu tu, thoi gian loi.
In tung truong hop va dong cuoi "KQ12=<dat>/<tong>". Khong ghi gi vao ban luu that.
"""
import os
import sys

sys.path.insert(0, "/app")
import phathien as P   # noqa: E402

QT = {q["id"]: q for q in P.QUY_TAC}
T0 = 1_800_000_000.0


def iso(t):
    return P.iso(t).replace("Z", ".000Z")


def chay(ds):
    """ds = [(nguon, ev)] -> danh sach (quy tac, gia tri nhom) da canh bao."""
    ra = []
    bd = P.BoDem(phat=lambda qt, g, n, tu, den, mau, **k: ra.append((qt["id"], g, k)))
    for nguon, ev in ds:
        bd.xet(nguon, ev, nhan=T0)
    return ra


def api(t, **k):
    return ("api", {"thoi_gian": iso(t), "request_id": "r", **k})


def web(t, **k):
    return ("web", {"thoi_gian": iso(t), **k})


def sai(t, tk, ip="10.0.0.1"):
    return api(t, su_kien="authn_login_fail", tai_khoan_bam=tk, ip=ip, ket_qua=401)


def mau(qid, tao):
    """tao(i, t) -> su kien thu i tai thoi diem t, cung nhom, gia tri dem khac nhau."""
    q = QT[qid]
    n, w = q["nguong"], q["cua_so_giay"]
    chan = q.get("chan_lap_giay", w)
    deu = [tao(i, T0 + i) for i in range(n - 1)]
    return [
        (f"{qid} duoi nguong ({n - 1})", deu, 0),
        (f"{qid} dung nguong ({n})", deu + [tao(n - 1, T0 + n - 1)], 1),
        (f"{qid} vuot nguong ({n + 3}) - chi 1 canh bao", [tao(i, T0 + i) for i in range(n + 3)], 1),
        (f"{qid} {n} su kien trai qua > cua so {w}s", [tao(i, T0 + i * (w / max(n - 1, 1) + 1)) for i in range(n)],
         0 if n > 1 else n),
        (f"{qid} lan 2 sau khi het chan lap {chan}s", [tao(i, T0 + i) for i in range(n)] +
         [tao(i + n, T0 + chan + 10 + i) for i in range(n)], 2),
    ]


CA = []
CA += mau("R1", lambda i, t: sai(t, "tk_a"))
CA += mau("R2", lambda i, t: sai(t, f"tk_{i}"))
CA += mau("R3", lambda i, t: api(t, su_kien="authz_fail", nguoi_dung="1", tai_nguyen=f"order:{i}", ket_qua=404))
CA += mau("R4", lambda i, t: api(t, su_kien="webhook_signature_fail", ip="10.0.0.9", ket_qua=401))
CA += mau("R5", lambda i, t: api(t, su_kien="authn_token_reuse", nguoi_dung="1", token_id="j1", ket_qua=401))
CA += mau("R6", lambda i, t: api(t, su_kien="authz_fail", nguoi_dung="1", tai_nguyen="admin", ket_qua=403))
CA += mau("R7", lambda i, t: web(t, ip="10.0.0.5", trang_thai=429, gioi_han="REJECTED"))
# Truong hop hop le / gan giong nhung KHONG duoc canh bao
CA += [
    ("R1 hop le: 5 lan sai tren 5 tai khoan khac nhau (khong R1; R2 = 1)",
     [sai(T0 + i, f"tk_k{i}") for i in range(5)], {"R1": 0, "R2": 1}),
    ("R2 hop le: 5 tai khoan sai tu 5 IP khac nhau", [sai(T0 + i, f"tk_m{i}", f"10.1.0.{i}") for i in range(5)],
     {"R2": 0}),
    ("R3 hop le: 6 lan 404 cung MOT don (dem gia tri khac nhau = 1)",
     [api(T0 + i, su_kien="authz_fail", nguoi_dung="1", tai_nguyen="order:9", ket_qua=404) for i in range(6)],
     {"R3": 0}),
    ("R5 hai token khac nhau -> 2 canh bao (nhom theo token_id)",
     [api(T0, su_kien="authn_token_reuse", token_id="a"), api(T0 + 1, su_kien="authn_token_reuse", token_id="b")],
     {"R5": 2}),
    ("R7 hop le: 25 lan 429 do API khoa tai khoan (gioi_han PASSED)",
     [web(T0 + i, ip="10.0.0.6", trang_thai=429, gioi_han="PASSED") for i in range(25)], {"R7": 0}),
    ("Lech thu tu: 5 lan sai den dao nguoc thu tu -> van R1 = 1",
     [sai(T0 + 4 - i, "tk_lt") for i in range(5)], {"R1": 1}),
]

dat = tong = 0
for ten, ds, ky_vong in CA:
    ra = chay(ds)
    if isinstance(ky_vong, dict):
        thuc = {q: sum(1 for x in ra if x[0] == q) for q in ky_vong}
        ok = thuc == ky_vong
    else:
        qid = ten.split()[0]
        thuc = sum(1 for x in ra if x[0] == qid)
        ok = thuc == ky_vong
    tong += 1
    dat += ok
    print(f"{'DAT ' if ok else 'SAI '} {ten}: ky vong {ky_vong}, thuc te {thuc}")

# Thoi gian loi: su kien thieu thoi_gian dung thoi diem nhan VA duoc danh dau trong canh bao
ra = chay([("api", {"su_kien": "authn_login_fail", "tai_khoan_bam": "tk_tg", "ip": "x"}) for _ in range(5)])
ok = len(ra) == 1 and ra[0][2].get("so_su_kien_thoi_gian_loi") == 5
tong += 1
dat += ok
print(f"{'DAT ' if ok else 'SAI '} Thoi gian loi duoc danh dau trong canh bao: {ra[0][2] if ra else 'khong canh bao'}")
print(f"KQ12={dat}/{tong}")
