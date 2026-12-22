# MiniShop – bản "biên đã gia cố" (Bài 2)

MiniShop sau khi thêm lớp bảo vệ ở biên: một lối vào duy nhất qua Nginx, mạng Docker tách
vùng, Redis có mật khẩu, tắt gỡ lỗi, Adminer chỉ vào qua đường hầm SSH, tường lửa máy chủ
nftables và SSH chỉ dùng khóa. Dữ liệu, mật khẩu, khóa trong lab là **giá trị giả định**.

> Chỉ chạy trong máy ảo lab (Host-only/Internal). Không chạy trên máy chủ thật.

## Thay đổi so với Bài 1

| Hạng mục | Bài 1 | Bài 2 |
|---|---|---|
| Cổng công bố | 80, 5000, 5432, 6379, 8080 | chỉ 80 |
| Mạng Docker | 1 mạng chung | `edge`, `app` (internal), `data` (internal), `mgmt` |
| Nginx | `server_tokens on`, `autoindex on` | ẩn phiên bản, chặn file sao lưu/ẩn, chặn `/api/debug/`, chỉ GET/POST cho `/api/`, header bảo mật |
| Redis | không mật khẩu | `requirepass` |
| API | `APP_DEBUG=1` | `APP_DEBUG=0` |
| Adminer | mở ra ngoài | profile `admin`, chỉ `127.0.0.1`, vào qua `ssh -L` |
| Máy chủ | – | nftables (`04_tuonglua.sh`), SSH chỉ khóa (`05_siet_ssh.sh`) |

## Chạy

```bash
bash 01_khoi_dong.sh                 # dựng MiniShop bản Bài 2
bash 02_kiemthu.sh                   # kiểm thử chấp nhận K1–K10 -> ketqua_bai2.txt
docker compose --profile admin up -d adminer   # khi cần quản trị CSDL
bash 04_tuonglua.sh                  # tường lửa máy chủ; hẹn giờ systemd khôi phục trạng thái cũ sau 60 giây nếu không xác nhận
bash 05_siet_ssh.sh                  # chỉ chạy SAU khi đã chép khóa công khai vào máy ảo
bash 03_go_lab.sh                    # gỡ lab
```

Sửa `LAB_NET` trong `firewall/minishop-host.nft` cho đúng dải mạng Host-only trước khi chạy `04_tuonglua.sh`.
