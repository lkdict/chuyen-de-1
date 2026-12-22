# Phiếu kết quả – Bài 2: Gia cố biên cho MiniShop

Họ tên: ............................  Lớp: ..........  Nhóm: ......  Ngày: ............

> Ghi kết quả đo **trên máy ảo lab của chính bạn**. Ví dụ trong giáo trình chỉ là minh họa.

## A. Kiểm thử chấp nhận trước/sau (dán kết quả `02_kiemthu.sh`)

> Máy `tools` là container ở mạng Docker riêng trên **chính máy ảo** ("mạng khảo sát mô phỏng Internet");
> kết quả của nó không chứng minh điều gì về truy cập từ Internet thật.

| Mã | Kiểm thử | Trước (Bài 1) | Sau (Bài 2) | Thay đổi cấu hình nào tạo ra kết quả "sau"? |
|---|---|---|---|---|
| K1 | Chỉ một cổng web MiniShop mở (không tính 22) | | | |
| K2 | Không lộ phiên bản | | | |
| K3 | Không liệt kê /backup/ | | | |
| K4 | Không tải được file sao lưu | | | |
| K5 | Endpoint gỡ lỗi bị chặn | | | |
| K6 | API không gọi trực tiếp | | | |
| K7 | DELETE bị từ chối | | | |
| K8 | Chức năng vẫn chạy | | | |
| K9 | Có X-Content-Type-Options | | | |
| K10 | Redis không truy cập từ ngoài | | | |

## B. Ma trận truy cập giữa các vùng (Có/Không, kèm lệnh kiểm chứng)

| Từ \ Tới | web | api | db | cache | Internet |
|---|---|---|---|---|---|
| Internet | | | | | – |
| web | – | | | | |
| api | | – | | | |

Ma trận kiểm chứng (mỗi ô "Không" của bảng trên cần một dòng; một phép thử thất bại chỉ chứng minh **phép thử đó** thất bại):

| Nguồn | Đích | Giao thức / cổng | Chính sách kỳ vọng | Lệnh | Kết quả thực tế (nguyên văn) | Nguyên nhân thất bại (DNS / không có tuyến / bị từ chối / hết giờ) | Giới hạn kết luận |
|---|---|---|---|---|---|---|---|
| web | db | TCP 5432 (theo tên `db`) | Chặn | | | | |
| web | db | TCP 5432 (theo địa chỉ IP của db) | Chặn | | | | |
| api | Internet | DNS | Chặn | | | | |
| api | Internet | TCP 443 theo địa chỉ IP | Chặn | | | | |

## C. Tường lửa máy chủ và Docker

1. Luật nftables đã áp dụng (`sudo nft list table inet minishop_host`):
2. Thí nghiệm: chạy lại MiniShop **Bài 1** khi tường lửa đang bật, quét lại. Cổng 5432 còn mở không? Giải thích, nêu rõ các điều kiện của môi trường lab (Docker Engine Linux, backend iptables, công bố trên 0.0.0.0, không có tường lửa phía trước).

## D. Kênh quản trị

1. Lệnh tạo và chép khóa SSH (ghi rõ CMD hay PowerShell):
2. Kết quả `sshd -T` sau khi siết:
3. Lệnh đường hầm vào Adminer và ảnh chụp trang đăng nhập:

## E. Cập nhật bảng mối đe dọa từ Bài 1

| ID | Trạng thái sau Bài 2 (đã xử lý / giảm / còn nguyên) | Bằng chứng |
|---|---|---|
| | | |
