# MiniShop – bản "TLS" (Bài 3)

MiniShop sau khi thêm HTTPS: CA nội bộ, chứng thư máy chủ 90 ngày, cấu hình TLS theo hồ sơ
Intermediate của TLSRef, HSTS, mTLS cho API đối tác giao vận (có thu hồi bằng CRL), và cấp/gia hạn
chứng thư tự động bằng ACME với máy chủ ACME thử nghiệm Pebble. Giữ nguyên các lớp bảo vệ của Bài 2.

> Chỉ chạy trong máy ảo lab. Khóa riêng, CA và chứng thư sinh ra trong `pki/out/` chỉ dùng cho lab,
> không đưa lên Git (`.gitignore` đã loại). Pebble **không** dùng cho môi trường thật.

## Thay đổi so với Bài 2

| Hạng mục | Bài 2 | Bài 3 |
|---|---|---|
| Cổng công bố | 80 | 80 (chuyển hướng + ACME), 443 (HTTPS) |
| Giao thức | HTTP | TLS 1.2/1.3, chỉ bộ mã ECDHE + AEAD, HSTS 2 năm |
| Chứng thư | – | CA nội bộ (ECDSA P-256, 90 ngày) hoặc ACME (Pebble) |
| API đối tác | khóa dùng chung | khóa + chứng thư client do CA đối tác cấp (mTLS), thu hồi bằng CRL |
| Adminer | qua đường hầm SSH | bỏ khỏi bản này (dùng lại cách của Bài 2 khi cần) |

## Chạy

```bash
bash 01_tao_pki.sh                 # tạo CA nội bộ, chứng thư máy chủ, CA đối tác, chứng thư client
bash 02_khoi_dong.sh               # dựng MiniShop bản Bài 3
bash 03_kiemthu.sh                 # kiểm thử chấp nhận K1–K10 -> ketqua_bai3.txt
bash 04_thu_hoi.sh vanchuyenb      # thu hồi chứng thư client của một đối tác
bash 05_acme.sh                    # cấp chứng thư bằng ACME (Pebble), cài vào Nginx không dừng dịch vụ
bash 05_acme.sh gia-han            # gia hạn (ép gia hạn ngay để quan sát)
bash 06_go_lab.sh                  # gỡ lab; thêm "xoa-pki" để xóa cả khóa và chứng thư
```

Máy khảo sát `tools` dùng tên miền `shop.minishop.lab` nối tới máy ảo (`--connect-to ...:vm:443`),
nên không cần sửa DNS hay tệp hosts.
