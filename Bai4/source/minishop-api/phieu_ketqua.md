# Phiếu kết quả Bài 4 – Bảo mật API

Họ tên: ............................  Lớp: ..........  Nhóm: ......

> Ghi kết quả chạy THẬT trên máy ảo của mình. Không dán token đầy đủ, khóa riêng hay bí mật vào phiếu
> (rút gọn token dạng `eyJhbGci...` là đủ).

## A. Kiểm thử K1–K10 (2 điểm)

| Mã | Kiểm thử | Trước (`app_v1`) | Sau (`app`) |
|---|---|---|---|
| K1 | Token `alg=none` bị từ chối | | |
| K2 | Token ký bằng khóa lạ bị từ chối | | |
| K3 | A không đọc được đơn của B | | |
| K4 | Không tự nâng vai trò qua PATCH | | |
| K5 | `/api/me` không trả `password_hash` | | |
| K6 | Khách hàng không gọi được API quản trị | | |
| K7 | Đối tác chỉ thấy đơn của mình | | |
| K8 | Webhook không chữ ký bị từ chối | | |
| K9 | Webhook phát lại bị từ chối | | |
| K10 | Chức năng hợp lệ vẫn chạy | | |

## B. Khai thác bằng tay ở bản "trước" (3 điểm)

| Bước | Lệnh (rút gọn) | Phản hồi (rút gọn) | Mục OWASP API | Giải thích |
|---|---|---|---|---|
| 3 – token | | | | |
| 4 – đơn hàng | | | | |
| 4 – đối tác | | | | |
| 5 – hồ sơ, vai trò | | | | |
| 5 – quản trị | | | | |
| 6 – webhook | | | | |

## C. Chỗ sửa trong mã (2,5 điểm)

| Lỗi | Tệp:dòng sửa | Vì sao sửa ở đó (không phải ở giao diện / chỉ ở Nginx) |
|---|---|---|
| API2 | | |
| API1 (khách hàng) | | |
| API1 (đối tác) | | |
| API3 | | |
| API5 | | |
| API10 | | |

## D. Lặp lại bước 3–6 với bản "sau" (1,5 điểm)

Ghi mã trả về của từng lệnh và giải thích vì sao là 401, 403, 404 hay 400.

## E. Cập nhật bảng mối đe dọa (1 điểm)

| Mã | Trạng thái sau Bài 4 | Bằng chứng (K nào) |
|---|---|---|
| T3 | | |
| T4 | | |
| T5 | | |

Một rủi ro còn lại sau Bài 4 và bài nào sẽ xử lý: ...................................

---

*Ví dụ minh họa (số liệu giả định, không phải kết quả của bạn):* K3 trước = 200, sau = 404;
K7 trước = "lẫn sang", sau = "chỉ của mình".
