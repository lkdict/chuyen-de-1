# Phiếu kết quả Bài 7 – Giám sát, phát hiện, ứng phó sự cố và kiểm định

Họ tên: ............................  Lớp: ..........  Nhóm: ......

> Ghi kết quả chạy THẬT trên máy ảo của mình, nộp kèm `ketqua_truoc.txt`, `ketqua_bai7.txt`, `ketqua_kiemdinh.txt`,
> `manifest.tsv` và giá trị `sha256(SHA256SUMS)` của lần thu bằng chứng. KHÔNG dán token, mật khẩu, nội dung `secrets/`;
> không nộp nhật ký. Request ID, `tai_khoan_bam`, mã người dùng của lab thì được ghi.
> Mọi ví dụ trong phiếu là **ví dụ minh họa**.

## A. Kiểm thử K1–K14 (1,5 điểm)

Trạng thái: `DAT` / `KHONG DAT` / `LOI` (không kết luận) / `BO QUA`. Mã thoát: 0 tất cả đạt, 1 có KHONG DAT, 2 có LOI.

| Mã | Kiểm thử | Trước (Bài 6) | Sau (Bài 7) |
|---|---|---|---|
| K1 | Đúng sự kiện của yêu cầu (theo request ID), đúng giá trị từng trường | | |
| K2 | 4 giá trị đánh dấu trong nhật ký (sau khi kiểm tra mọi nguồn đọc được) | | |
| K3 | Request ID có ở Nginx và API | | |
| K4 | Chèn nhật ký (2 đầu vào mẫu): dòng hỏng / sự kiện giả | | |
| K5 | 6 lần sai vào tài khoản giả → R1 đúng tài khoản | | |
| K6 | 6 yêu cầu đơn không được phép → R3 cho người dùng 1 | | |
| K7 | Đơn thử: quản trị hủy (200), giao đơn đã hủy (409); có vết ai/đơn/trước/sau | | |
| K8 | Luồng K10: 0 cảnh báo (sau khi xử lý xong) / healthy | | |
| K9 | Chuỗi khớp NEO / bản lưu còn sự kiện K1 | | |
| K10 | Kiểm thử khói chức năng 5/5 | | |
| K11 | Thu hồi phiên: quyền, 2 token, tài khoản khác, token mới, sau khởi động lại cache, R5 | | |
| K12 | Logic quy tắc trên sự kiện giả lập | | |
| K13 | (`--pha-huy`) cắt nhật ký API → R0 / bản lưu còn | | |
| K14 | Khởi động lại giám sát: dòng lưu mới / bản sao K1 / cảnh báo mới | | |
| | **Mã thoát** | | |

Vì sao K2 đạt ở bản trước? ....................................................
Vì sao K8 đạt không có nghĩa tỉ lệ báo động nhầm bằng 0? ....................................................

## B. Một yêu cầu qua hai thành phần (1,5 điểm)

Request ID: `....................`

| Trường | Nginx | API |
|---|---|---|
| thời gian | | |
| ip | | |
| đường dẫn / mẫu route | | |
| trạng thái / kết quả / lý do | | |
| người dùng / tài khoản | | |

Trường nào cố ý không ghi (ở bên nào) và vì sao: ....................
Request ID và IP không chứng minh được điều gì: ....................

## C. Nhật ký diễn tập (2,5 điểm)

| # | Thời điểm cảnh báo (UTC) | Quy tắc | Đối tượng (`nhom_theo=gia_tri`) | Có thành công nào? (căn cứ) | Giả thuyết (≥ 2) | Hành động |
|---|---|---|---|---|---|---|
| 1 | | | | | | |
| 2 | | | | | | |
| 3 | | | | | | |
| 4 | | | | | | |

Ví dụ minh họa: `13:04:34Z | R1 NGHI_DO_MAT_KHAU | tai_khoan_bam=tk_80f5… | không – không có authn_login_success sau chuỗi sai |
dò mật khẩu / khách quên mật khẩu | theo dõi; khóa tạm của Bài 5 đang có hiệu lực`.

Một báo động nhầm hoặc bỏ sót có thể xảy ra với bộ quy tắc, và cách chỉnh: ....................

## D. Báo cáo sự cố token bị lộ (2,5 điểm)

1. Dòng thời gian (UTC), mỗi mốc có nguồn: phát hiện – phân tích – quyết định – ngăn chặn – thu bằng chứng:
   ....................
2. Dữ kiện (kèm request ID): ....................
3. Suy luận; giả thuyết được giữ / bị loại và căn cứ: ....................
4. Giả định và giới hạn (nguồn thiếu, phần chuỗi sau neo…): ....................
5. Dữ liệu bị truy cập – chọn MỘT: [ ] có bằng chứng truy cập trái phép  [ ] không phát hiện trong phạm vi nhật ký (nêu phạm vi)
   [ ] chưa đủ dữ liệu để kết luận. Căn cứ: ....................
6. Thứ tự ngăn chặn / thu bằng chứng đã chọn và lý do; dòng tương ứng trong `bang_chung/ung_pho.log`: ....................
7. Bằng chứng: mã gói, tình trạng (`DAY_DU` / `MOT_PHAN`), `sha256(SHA256SUMS)` và nơi đã ghi giá trị đó: ....................
8. Nguyên nhân gốc (hoặc "chưa xác định" – ghi rõ đâu là giả định của kịch bản) và khôi phục: ....................
9. Ít nhất hai cải tiến cụ thể (quy tắc, trường nhật ký, chức năng): ....................
10. Thời gian từ cảnh báo đầu tiên tới khi ngăn chặn: ......... phút

## E. Kiểm định ASVS 5.0.0 (2 điểm)

Đối tượng kiểm định (thời điểm, commit hoặc "bản nguồn cục bộ", mã image – lấy từ `ketqua_kiemdinh.txt`): ....................

Trạng thái: Đạt trên mẫu / Đáp ứng theo rà soát thiết kế / Đạt một phần / Không đạt / Chưa đủ bằng chứng / Chưa kiểm tra / Không áp dụng.
`DAT (tren mau)` của script không có nghĩa đạt toàn bộ yêu cầu ASVS; `LOI` không phải "không phát hiện".
Loại bằng chứng: trực tiếp (bản hiện tại) / hồi quy / kế thừa / lịch sử.

| Mã | Yêu cầu (diễn giải) | Bằng chứng, loại | Phạm vi đã thử | Trạng thái | Rủi ro còn lại |
|---|---|---|---|---|---|
| 16.2.1 | | | | | |
| 16.2.5 | | | | | |
| 16.3.1 | | | | | |
| 16.4.2 | | | | | |
| 16.4.3 | | | | | |
| (tự chọn ngoài V16) | | | | | |
| NV-whk (nghiệp vụ, không phải ASVS) | Webhook gửi lại / sai thứ tự | | | | |

Cập nhật T7 (Bài 1): trạng thái, điều kiện có hiệu lực, phần còn lại: ....................
