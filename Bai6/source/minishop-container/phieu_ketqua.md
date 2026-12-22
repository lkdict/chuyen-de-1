# Phiếu kết quả Bài 6 – Triển khai container an toàn, quản lý bí mật

Họ tên: ............................  Lớp: ..........  Nhóm: ......

> Ghi kết quả chạy THẬT trên máy ảo của mình, nộp kèm `ketqua_truoc.txt`, `ketqua_bai6.txt`, `ketqua_quet/thong_tin_quet.txt`.
> KHÔNG dán mật khẩu, khóa, nội dung `secrets/` hay `pki/out/` – chỉ ghi tên biến, tên tệp, số lượng.
> Chấm cách đo và cách giải thích, không chấm việc trùng con số với ví dụ của giáo trình.

## A. Kiểm thử K1–K11 (2 điểm)

Trạng thái: `DAT` / `KHONG DAT` / `LOI` (không đo được). Mã thoát: 0 tất cả đạt, 1 có KHONG DAT, 2 có LOI.

| Mã | Kiểm thử | Trước (mô phỏng Bài 5) | Sau (Bài 6) |
|---|---|---|---|
| K1 | API chạy bằng người dùng không phải root | | |
| K2 | Không phát hiện giá trị bí mật trực tiếp trong các biến thuộc danh mục kiểm tra (web, api, db, cache) | | |
| K3 | Hệ thống tệp gốc của API chỉ đọc (cờ + phép thử ghi) | | |
| K4 | API không giữ capability (`CapEff`/`CapPrm`/`CapBnd`) | | |
| K5 | `no-new-privileges` bật | | |
| K6 | Trần bộ nhớ và số tiến trình đúng thiết kế (4 dịch vụ) | | |
| K7 | Cấu hình `cache` không tham chiếu bí mật CSDL | | |
| K8 | Healthcheck api, db, cache | | |
| K9 | Tệp môi trường không có giá trị bí mật | | |
| K10 | Chức năng: 5 kiểm tra nội dung | | |
| K11 | Khóa CA nhìn thấy trong web / tools | | |
| | **Mã thoát của `04_kiemthu.sh`** | | |

Nếu có `LOI`: nguyên nhân và cách xử lý: ....................

## B. Bí mật nằm ở đâu? (2 điểm)

| Bí mật | Dịch vụ cần | Trước: dịch vụ nhận được | Sau: dịch vụ nhận được |
|---|---|---|---|
| Mật khẩu PostgreSQL | | | |
| Mật khẩu Redis | | | |
| Bí mật webhook | | | |
| Khóa ký JWT | | | |
| Khóa riêng CA đối tác | | | |

- Bản trước có bao nhiêu **biến** thuộc danh mục bí mật, bao nhiêu **giá trị bí mật độc lập**, bao nhiêu **bản sao** (cặp dịch vụ–biến)? Vì sao ba con số khác nhau?
- Bí mật dạng tệp giảm được những đường lộ nào? Vì sao vẫn chưa bảo vệ được bí mật trước kẻ đã chiếm được tiến trình API?

## C. Mô phỏng container bị chiếm (2 điểm)

Giả định kẻ tấn công đã chạy được lệnh trong API (`docker exec minishop-api-1 sh`). Ghi kết quả ở cả hai bản:

| Hành động | Trước | Sau |
|---|---|---|
| `id` | | |
| Tạo tệp mới trong `/app` | | |
| `grep -E "Cap(Eff\|Prm\|Bnd)" /proc/1/status` | | |
| Số biến môi trường thuộc danh mục bí mật | | |
| Các tệp trong `/run/secrets/` (chỉ tên) | | |

Ba điều kẻ tấn công trong API **vẫn** làm được sau gia cố:
1. ....................
2. ....................
3. ....................

## D. Chuỗi cung ứng image (2,5 điểm)

- Điều kiện quét (từ `thong_tin_quet.txt`): ngày quét ........ ; phiên bản Trivy ........ ; CSDL cập nhật ........ ; bộ lọc ........
- Gói hệ điều hành: ...... dòng phát hiện / ...... mã lỗ hổng khác nhau. Thư viện Python: ...... / ...... .
- Vì sao số dòng phát hiện khác số mã lỗ hổng?
- Tra cứu một lỗ hổng (mã, gói, mức độ): nó có ảnh hưởng MiniShop không? Căn cứ gì (phiên bản, bản vá, mã có được gọi)?
- Ghim image theo digest giúp gì, và **không** giúp gì (nguồn gốc, lỗ hổng sẵn có, build tái lập)?
- Đề xuất quy trình cập nhật image định kỳ cho MiniShop (ai, khi nào, kiểm tra gì trước khi đưa lên):

## E. Cập nhật bảng mối đe dọa (1,5 điểm)

| Mã | Trạng thái sau Bài 6 | Bằng chứng |
|---|---|---|
| T2 | | |

Một rủi ro container mà lab này chưa xử lý, biện pháp và nơi xử lý: ....................

---

*Ví dụ minh họa (số liệu giả định):* bản trước 1/11 đạt (chỉ K10), mã thoát 1; bản sau 11/11 đạt, mã thoát 0.
Trivy (lọc HIGH,CRITICAL) báo khoảng 150 dòng phát hiện ở gói hệ điều hành, ứng với khoảng 70 mã lỗ hổng khác nhau,
cho một image gốc đã cũ gần hai năm.
