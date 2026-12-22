# Bài 7 – MiniShop: giám sát, phát hiện, ứng phó sự cố và kiểm định ASVS

Lab của Bài 7 học phần *Chuyên đề 1 – An ninh mạng*. Chỉ chạy trong máy ảo lab.

Bản "trước" là MiniShop gia cố của Bài 6 (`docker-compose.truoc.yml`): Nginx ghi nhật ký chữ ra stdout,
API không ghi sự kiện an ninh, không có giám sát. Bản "sau" (`docker-compose.yml`) thêm:

- `api/nhatky.py`: sự kiện an ninh dạng JSON Lines (tên theo OWASP Logging Vocabulary) vào volume `nhatky_api`.
  Mỗi sự kiện có `id_su_kien`, `phien_ban_schema`, `request_id` (chỉ giá trị đúng định dạng), `mau_duong_dan` (mẫu route),
  `ly_do` khi thất bại. Không ghi mật khẩu, token; email thành định danh rút gọn 48 bit (`tai_khoan_bam`, không phải ẩn danh);
  `json.dumps` chống chèn nhật ký.
- `api/app.py`: ghi `authn_login_*`, `authz_fail`, `authz_admin` (kèm trước/sau), `input_validation_fail`,
  `webhook_signature_fail`. Bảng `phien_an_ninh` trong CSDL: `token_version` (thu hồi phiên – mọi token cũ bị 401,
  `authn_token_reuse`) và `khoa_quan_tri` (chặn đăng nhập mới). Lỗi CSDL → 503 (fail closed).
  API quản trị `POST /api/admin/customers/<id>/revoke-sessions`.
- `web/nginx.conf`: nhật ký truy cập JSON (`escape=json`, có `gioi_han`, `gioi_han_ket_noi`, `upstream`) vào volume `nhatky_web`;
  `X-Request-ID` chuyển cho API và trả về khách.
- `giamsat/`: dịch vụ giám sát (uid 10002, không mạng, đọc nhật ký ở chế độ chỉ đọc).
  - Quy tắc R1–R7 trong `quy_tac.json` (tên mô tả dấu hiệu, không kết luận), R0 (nguồn bị cắt/thay), R8 (nguồn mất/không đọc được).
  - Bản lưu `luu_tru.jsonl` là chuỗi băm và đồng thời là điểm kiểm: khởi động lại đọc tiếp đúng chỗ, không lưu trùng, không cảnh báo lại.
  - Neo `NEO <thời điểm> so_dong=N bam=H` in ra stdout mỗi phút; `kiem_chuoi.py N H`: KHOP NEO / CHUA XAC MINH NEO / GAY / LOI.
  - `trang_thai.json`: tình trạng từng nguồn (độ trễ, dòng hỏng, thời gian lỗi); healthcheck dựa trên nó.
  - `kiem_quy_tac.py`: kiểm thử logic quy tắc trên sự kiện giả lập.

## Các bước

```bash
bash 01_tao_pki.sh && bash 02_tao_bimat.sh
bash 03_khoi_dong.sh truoc                      # Bài 6, không giám sát
OUT=ketqua_truoc.txt bash 04_kiemthu.sh; echo "ma thoat: $?"
bash 03_khoi_dong.sh                            # Bài 7
bash 04_kiemthu.sh; echo "ma thoat: $?"         # K1-K12, K14 -> ketqua_bai7.txt
bash 06_ung_pho.sh trang-thai
bash 08_kiem_dinh.sh; echo "ma thoat: $?"       # kiểm định hồi quy ASVS -> ketqua_kiemdinh.txt
```

Diễn tập (xem điều kiện chờ trong `bash 05_tan_cong.sh` không tham số):

```bash
bash 05_tan_cong.sh do-mat-khau                 # R1
bash 06_ung_pho.sh canh-bao 5
bash 06_ung_pho.sh tra-cuu <request_id>
bash 06_ung_pho.sh loc nguoi_dung=1
bash 05_tan_cong.sh token-bi-lo
bash 06_ung_pho.sh ngan-chan 1 "ly do"          # khoa + thu hoi; hoac thu-hoi / khoa rieng
bash 05_tan_cong.sh dung-lai-token              # 401 + R5
bash 06_ung_pho.sh thu-bang-chung "ma vu viec"  # manifest.tsv, SHA256SUMS, phieu_bang_chung.txt
bash 06_ung_pho.sh kiem-chuoi
bash 06_ung_pho.sh mo-khoa 1 "da xu ly"
OUT=ketqua_phahuy.txt bash 04_kiemthu.sh --pha-huy   # K13: CAT RONG nhat ky API (chi tren lab kiem thu)
bash 07_go_lab.sh                               # giữ bang_chung/ và PKI;  xoa-pki: xóa cả PKI, bí mật
```

## Ghi chú

- `03_khoi_dong.sh` không xóa nhật ký, bản lưu khi khởi động lại; thêm `--xoa-du-lieu` để bắt đầu từ đầu.
- `04_kiemthu.sh` trả mã 0 (tất cả đạt), 1 (có KHONG DAT), 2 (có LOI – không thu được bằng chứng hợp lệ, không kết luận).
  Chạy lại liên tiếp được: mỗi kiểm thử tự tạo tài khoản giả hoặc chờ hết giảm lặp của lần trước.
  K2 tìm giá trị đánh dấu trong mọi nhật ký nhưng chỉ in số lần gặp.
- `08_kiem_dinh.sh` ghi định danh phiên bản (commit nếu có, mã image) và phạm vi của từng mục; "DAT (tren mau)" không có
  nghĩa đạt toàn bộ yêu cầu ASVS. Mục 13.3.1 đọc bí mật trong `secrets/` để tìm trong image nhưng chỉ in số lượng.
- `bang_chung/ung_pho.log` ghi mọi lệnh ngăn chặn/thu bằng chứng (thời gian, người thực hiện, mã tài khoản, lý do), không ghi email.
- `SHA256SUMS` nằm cùng thư mục bằng chứng: ghi giá trị `sha256(SHA256SUMS)` mà lệnh in ra vào nơi khác.
- Trong lab mọi yêu cầu từ `tools` có cùng IP (gateway của mạng Docker), nên quy tắc gom theo IP gom chung tất cả.
- Giới hạn: giám sát nằm cùng máy ảo (ASVS 16.4.3 không đạt), không xoay vòng nhật ký, cảnh báo chỉ ghi tệp,
  không thu nhật ký `db`/`cache`, chưa có đăng xuất và đặt lại mật khẩu.
- `bang_chung/`, `.token_bi_lo`, `secrets/`, `pki/out/`, `ketqua_*.txt` không đưa lên Git.
- RAM khi không tải (ví dụ minh họa trên máy người soạn): web 8, api 79, db 21, cache 4, giamsat 10 MB.
