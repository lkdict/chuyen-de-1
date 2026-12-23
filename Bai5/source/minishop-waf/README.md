# Bài 5 – MiniShop bản "WAF": chống lạm dụng, giới hạn tần suất, WAF

Lab của Bài 5 học phần *Chuyên đề 1 – An ninh mạng*. Chỉ chạy trong máy ảo lab.

Thêm so với Bài 4:

- `waf`: ModSecurity v3 + OWASP CRS v4 (image `owasp/modsecurity-crs:nginx-alpine`, ghim digest), đứng giữa Nginx và API.
- `web/nginx.conf`: giới hạn tần suất theo IP (`limit_req`), số kết nối (`limit_conn`), trả 429.
- `api/app.py`: tìm kiếm sản phẩm (`?q=`), tạm khóa tài khoản khi đủ 5 lần đăng nhập sai trong cửa sổ cố định 15 phút tính từ lần sai đầu tiên (khóa kéo dài tới hết cửa sổ, không đủ 15 phút từ lần sai thứ 5).
- `web/nginx-bai4.conf` + `LOGIN_LOCKOUT=off`: dựng lại bản Bài 4 để đo "trước".

## Các bước

```bash
bash 01_tao_pki.sh
bash 02_khoi_dong.sh truoc        # bản Bài 4
OUT=ketqua_truoc.txt bash 03_kiemthu.sh
bash 02_khoi_dong.sh phat-hien    # WAF chỉ ghi log (DetectionOnly)
bash 04_xem_log_waf.sh            # yêu cầu nào bị đánh dấu, luật CRS nào
bash 02_khoi_dong.sh              # WAF chặn (On)
bash 03_kiemthu.sh                # ghi ketqua_bai5.txt
bash 05_go_lab.sh xoa-pki
```

WAF và giới hạn tần suất dùng thêm khoảng 60 MB RAM; image WAF khoảng 160 MB.

## Lưu ý an toàn

- Kiểm thử tải (K7) và dò mật khẩu (K5, K6) chỉ chạy vào máy ảo của mình. Gửi lưu lượng như vậy vào hệ thống
  người khác là tấn công từ chối dịch vụ / dò mật khẩu, kể cả khi "chỉ thử".
- Mẫu tấn công trong kiểm thử (SQLi, XSS, duyệt thư mục) chỉ để kích hoạt luật WAF; API của MiniShop
  dùng truy vấn tham số hóa nên không bị khai thác bởi các mẫu này.
