# Phiếu kết quả Bài 5 – WAF, chống lạm dụng, DoS

Họ tên: ............................  Lớp: ..........  Nhóm: ......

> Ghi kết quả chạy THẬT trên máy ảo của mình; không dán token, khóa hay mật khẩu thật.

## A. Kiểm thử K1–K10 (2 điểm)

| Mã | Kiểm thử | Trước (Bài 4) | Sau (Bài 5) |
|---|---|---|---|
| K1 | WAF chặn mẫu SQL injection | | |
| K2 | WAF chặn mẫu XSS | | |
| K3 | WAF chặn duyệt thư mục | | |
| K4 | Không chặn nhầm 2 yêu cầu hợp lệ trong bộ thử (tìm kiếm, sửa địa chỉ) | | |
| K5 | Giới hạn đăng nhập theo IP | | |
| K6 | API khóa tạm tài khoản sau 5 lần sai (429 của API, không phải của Nginx) | | |
| K7 | Giới hạn tần suất API (phân bố mã trả về) | | |
| K8 | Nhật ký WAF xác nhận nguyên nhân 403 của K1–K3 | | |
| K9 | Webhook, API đối tác qua được WAF | | |
| K10 | Chức năng chính | | |

## B. Chế độ phát hiện và nhật ký WAF (2 điểm)

| Yêu cầu | Mã trả về (DetectionOnly) | Mã trả về (On) | Luật CRS kích hoạt | Tổng điểm bất thường |
|---|---|---|---|---|
| SQLi | | | | |
| XSS | | | | |
| Duyệt thư mục | | | | |

Giải thích: vì sao API của MiniShop không bị SQLi dù chưa có WAF? Vậy WAF có giá trị gì?

## C. Chặn nhầm và tinh chỉnh (2 điểm)

Mô tả một yêu cầu hợp lệ bị WAF chặn (ví dụ bỏ `ALLOWED_METHODS` khỏi `docker-compose.yml` rồi gọi `PATCH /api/me`):
luật nào, vì sao, và cách tinh chỉnh hẹp nhất.

## D. Giới hạn tần suất và khóa tài khoản (2,5 điểm)

- Phân bố mã trả về K5, K7 và giải thích bằng cơ chế `rate`, `burst` (không cần ra đúng số của người khác):
- Nguồn của các mã 429 ở K7 theo nhật ký Nginx (`req=` / `conn=`):
- Kẻ tấn công dùng 1.000 địa chỉ IP, mỗi IP thử 5 mật khẩu: lớp nào còn chặn được? Lớp nào không?
- Rủi ro của khóa tài khoản đối với khách hàng thật và cách giảm:

## E. Cập nhật bảng mối đe dọa (1,5 điểm)

| Mã | Trạng thái sau Bài 5 | Bằng chứng |
|---|---|---|
| T6 | | |

Một kiểu tấn công từ chối dịch vụ mà lab này không chống được và cần xử lý ở đâu: ....................

---

*Ví dụ minh họa (số liệu giả định):* K7 sau: 21 lần 200, 279 lần 429.
