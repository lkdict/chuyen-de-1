"""Kiem tra chuoi bam cua ban luu nhat ky (Bai 7).
  python /app/kiem_chuoi.py                         chi kiem tinh nhat quan NOI BO cua chuoi
  python /app/kiem_chuoi.py <so_dong> <bam_neo>     them: dong thu <so_dong> phai co dung <bam_neo>
                                                    (lay tu dong "NEO ... so_dong=N bam=H" cua docker logs)
Ket qua / ma thoat:
  0 KHOP NEO          chuoi hop le VA neo khop; phan sau neo (neu co) chi hop le noi bo, chua co neo bao ve
  3 CHUA XAC MINH NEO chuoi hop le noi bo nhung khong co neo de doi chieu
  1 GAY / KHONG KHOP  mot dong bi sua, xoa, chen hoac doi thu tu; hoac neo khong khop (tep bi tao lai?)
  2 LOI               khong doc duoc tep / du lieu sai dinh dang -> khong ket luan
Chuoi bam chi noi ve TINH TOAN VEN cua nhung ban ghi DA vao ban luu. No khong chung minh moi su kien da
duoc ghi, da den bo thu thap, noi dung goc trung thuc, hay thoi gian dung. Ai sua duoc tep VA tinh lai
toan bo chuoi thi chuoi van "hop le noi bo" - vi vay can neo luu o noi ke sua tep khong voi toi.
"""
import json
import sys

sys.path.insert(0, "/app")
from phathien import LUU_TRU, bam_ban_ghi   # noqa: E402

neo = None
if len(sys.argv) == 3:
    try:
        neo = (int(sys.argv[1]), sys.argv[2])
    except ValueError:
        print("LOI: tham so neo sai dinh dang"); sys.exit(2)
truoc, so, bam_tai = "0" * 64, 0, {}
try:
    with open(LUU_TRU, encoding="utf-8") as f:
        for d in f:
            if not d.endswith("\n"):
                break                                   # dong cuoi dang ghi do
            so += 1
            bg = json.loads(d)
            bam = bam_ban_ghi(truoc, bg)
            if bg["bam_truoc"] != truoc or bg["bam"] != bam:
                print(f"GAY tai dong {so}: noi dung hoac thu tu da bi thay doi"); sys.exit(1)
            truoc = bam
            if neo and so == neo[0]:
                bam_tai[so] = bam
except (OSError, ValueError, KeyError) as e:
    print(f"LOI: khong kiem duoc ban luu ({type(e).__name__}) - khong ket luan"); sys.exit(2)
if neo is None:
    print(f"CHUA XAC MINH NEO: {so} dong hop le noi bo, bam cuoi {truoc} (khong co neo doi chieu)")
    sys.exit(3)
if bam_tai.get(neo[0]) != neo[1]:
    print(f"KHONG KHOP NEO: {so} dong hop le noi bo nhung dong {neo[0]} khong mang bam neo {neo[1][:16]}..."
          " (tep bi tao lai hoac bi cat?)")
    sys.exit(1)
print(f"KHOP NEO: {so} dong hop le; {neo[0]} dong dau khop neo; {so - neo[0]} dong sau neo chi hop le noi bo")
