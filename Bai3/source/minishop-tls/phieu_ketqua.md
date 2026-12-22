# Phiếu kết quả – Bài 3: TLS và quản lý chứng thư cho MiniShop

Họ tên: ............................  Lớp: ..........  Nhóm: ......  Ngày: ............

> Ghi kết quả đo **trên máy ảo lab của chính bạn**. Ví dụ trong giáo trình chỉ là minh họa.
> Không dán khóa riêng (`*.key`) vào phiếu.

## A. Kiểm thử chấp nhận trước/sau (dán kết quả `03_kiemthu.sh`)

| Mã | Kiểm thử | Trước (Bài 2) | Sau (Bài 3) | Chỉ thị cấu hình tạo ra kết quả "sau" |
|---|---|---|---|---|
| K1 | HTTP chuyển hướng sang HTTPS | | | |
| K2 | Bắt tay TLS 1.3 | | | |
| K3 | TLS 1.1 bị từ chối | | | |
| K4 | Bộ mã CBC ECDHE-ECDSA-AES128-SHA bị từ chối (chỉ bộ mã này) | | | |
| K5 | Chuỗi chứng thư + tên miền hợp lệ | | | |
| K6 | Chứng thư còn hạn trên 30 ngày | | | |
| K7 | HSTS | | | |
| K8 | API đối tác không chứng thư → 403 | | | |
| K9 | API đối tác có chứng thư → 200 | | | |
| K10 | Chức năng qua HTTPS | | | |

## B. Chứng thư máy chủ

1. Kết quả `openssl x509 -noout -subject -issuer -dates -ext subjectAltName` cho chứng thư CA nội bộ:
2. Vì sao trình duyệt trên máy thật báo "không tin cậy" và cách xử lý đúng trong doanh nghiệp:

## C. mTLS và thu hồi

| Chứng thư client | Trước thu hồi (mã HTTP) | Sau thu hồi `vanchuyenb` | Giải thích |
|---|---|---|---|
| giaohangnhanh | | | |
| vanchuyenb | | | |
| giamao (tự ký) | | | |

Trích đoạn CRL sau thu hồi (`openssl crl -noout -text`):

## D. ACME

1. Nhật ký `05_acme.sh` (các dòng thử thách HTTP-01 và nhận chứng thư):
2. Bên cấp (issuer) trước và sau ACME:
3. Lần gia hạn: ngày hết hạn cũ/mới; dịch vụ có bị gián đoạn không, bằng chứng:

## E. Pinning

1. Giá trị pin (SHA-256 của khóa công khai) trước ACME:
2. Kết quả `curl --pinnedpubkey` trước và sau ACME. Giải thích, và đề xuất chiến lược pin cho app MiniShop.

## F. Cập nhật bảng mối đe dọa

| ID | Trạng thái sau Bài 3 | Bằng chứng (mã kiểm thử) |
|---|---|---|
| T3 | | |
| T8 | | |
