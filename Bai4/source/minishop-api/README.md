# Bài 4 – MiniShop bản "API": xác thực, phân quyền, webhook

Lab của Bài 4 học phần *Chuyên đề 1 – An ninh mạng*. Chỉ chạy trong máy ảo lab.

API có hai bản, chọn bằng biến `API_APP`:

| Bản | Tệp | Mô tả |
|---|---|---|
| trước | `api/app_v1.py` | Cố ý có lỗi API1, API2, API3, API5, API10 (OWASP API Security Top 10 – 2023), đánh dấu `[APIx]` |
| sau | `api/app.py` | Sửa từng lỗi tại đúng chỗ đánh dấu |

Giữ HTTPS và mTLS của Bài 3; bỏ phần ACME cho gọn.

## Các bước

```bash
bash 01_tao_pki.sh            # CA, chứng thư máy chủ/đối tác, khóa ký JWT (ES256)
bash 02_khoi_dong.sh v1       # bản "trước"
OUT=ketqua_truoc.txt bash 03_kiemthu.sh
bash 02_khoi_dong.sh          # bản "sau"
bash 03_kiemthu.sh            # ghi ketqua_bai4.txt
bash 04_thu_hoi.sh vanchuyenb # (tùy chọn) thu hồi chứng thư đối tác như Bài 3
bash 05_go_lab.sh xoa-pki
```

Tài khoản lab (dữ liệu giả định): `a@example.test / MatKhauA-2026`, `b@example.test / MatKhauB-2026`,
`c@example.test / MatKhauC-2026`, `admin@example.test / QuanTri-2026`.

Trong máy `tools` có lệnh `jwt_tool` (`decode`, `none`, `forge`, `webhook`) để tạo token giả và chữ ký webhook.

## Lưu ý an toàn

- Mật khẩu, bí mật webhook, khóa trong `pki/out/` chỉ là giá trị lab; `pki/out/` đã nằm trong `.gitignore`.
- Không dùng `app_v1.py` làm mẫu; không thử các kỹ thuật này với API thật khi chưa được phép bằng văn bản.
