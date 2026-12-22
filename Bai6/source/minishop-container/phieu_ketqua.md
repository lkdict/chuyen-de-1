# Phiếu kết quả Bài 6 – Triển khai container an toàn, quản lý bí mật

Họ tên: ............................  Lớp: ..........  Nhóm: ......

> Ghi kết quả chạy THẬT trên máy ảo của mình; KHÔNG dán mật khẩu, khóa, nội dung `secrets/` hay `pki/out/`.

## A. Kiểm thử K1–K10 (2 điểm)

| Mã | Kiểm thử | Trước (Bài 4–5) | Sau (Bài 6) |
|---|---|---|---|
| K1 | API chạy bằng người dùng không phải root | | |
| K2 | Biến môi trường không chứa bí mật (api, db, cache) | | |
| K3 | Hệ thống tệp gốc của API chỉ đọc | | |
| K4 | API không giữ capability nào | | |
| K5 | `no-new-privileges` bật | | |
| K6 | Giới hạn bộ nhớ và số tiến trình | | |
| K7 | Redis không biết mật khẩu CSDL | | |
| K8 | Kiểm tra sức khỏe (healthy) | | |
| K9 | Tệp cấu hình không chứa bí mật | | |
| K10 | Chức năng chính (5 yêu cầu) | | |

## B. Bí mật nằm ở đâu? (2 điểm)

Với mỗi cách triển khai, liệt kê những nơi đọc được mật khẩu CSDL (gợi ý: `docker inspect`, `/proc/1/environ`,
tệp `.env`, lịch sử Git, container khác):

| Nơi | Trước | Sau |
|---|---|---|
| | | |

Giải thích: vì sao chuyển bí mật sang tệp vẫn chưa bảo vệ được bí mật trước kẻ đã chiếm được tiến trình API?

## C. Mô phỏng container bị chiếm (2 điểm)

Dùng `docker compose exec api sh` để giả định kẻ tấn công đã chạy được lệnh trong API. Ghi kết quả ở cả hai bản:

| Hành động | Trước | Sau |
|---|---|---|
| `id` | | |
| Ghi tệp vào `/app` | | |
| `grep Cap /proc/1/status` | | |
| Đọc biến môi trường có `PASSWORD` | | |

## D. Chuỗi cung ứng image (2,5 điểm)

- Số lỗ hổng HIGH/CRITICAL Trivy báo cho image API (gói hệ điều hành / thư viện Python):
- Ghim image theo digest giúp gì, và **không** giúp gì?
- Đề xuất quy trình cập nhật image định kỳ cho MiniShop (ai, khi nào, kiểm tra gì trước khi đưa lên):

## E. Cập nhật bảng mối đe dọa (1,5 điểm)

| Mã | Trạng thái sau Bài 6 | Bằng chứng |
|---|---|---|
| T2 | | |

Một rủi ro container mà lab này chưa xử lý và cần làm ở đâu: ....................

---

*Ví dụ minh họa (số liệu giả định):* trước 1/10 (chỉ K10 đạt), sau 10/10; Trivy báo khoảng 150 lỗ hổng HIGH/CRITICAL
ở gói hệ điều hành của một image gốc đã cũ hai năm.
