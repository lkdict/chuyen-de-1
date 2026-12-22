# MiniShop – bản "triển khai vội" (Bài 1)

Website thương mại điện tử mẫu dùng xuyên suốt học phần. Bản này **cố ý chứa lỗi triển khai**
để người học khảo sát bề mặt tấn công. Dữ liệu và khóa trong lab đều là giá trị giả định.

> Chỉ chạy trong máy ảo lab, card mạng Host-only/Internal. Không chạy trên máy chủ thật,
> không mở ra Internet, không quét hệ thống ngoài phạm vi lab.

## Thành phần

| Dịch vụ | Image | Cổng công bố | Vai trò |
|---|---|---|---|
| web | nginx:1.27-alpine | 80 | Cửa hàng web, chuyển `/api/` tới API |
| api | build `./api` (Flask + Gunicorn) | 5000 | REST API cho web, app mobile, đối tác |
| db | postgres:16.4-alpine | 5432 | Khách hàng, đơn hàng |
| cache | redis:7.4-alpine | 6379 | Giỏ hàng, phiên |
| adminer | adminer:4.8.1 | 8080 | Công cụ quản trị DB "để tạm" |
| tools | build `./tools` (Alpine + nmap, curl, redis-cli, psql) | – | Máy khảo sát đứng ở mạng riêng, gọi máy ảo bằng tên `vm` |

RAM đo thực tế khi chạy (WSL2, 22/12/2026): tổng khoảng 130 MB.

## Chạy

```bash
docker compose --profile tools build     # lần đầu, cần Internet (Default Switch/NAT)
docker compose up -d
docker compose ps
docker compose run --rm tools            # vào máy khảo sát
#   nmap -sV -p- --open vm
#   curl -sI http://vm/
exit
docker compose down -v                   # gỡ lab, xóa dữ liệu
```

Biến môi trường tùy chọn: `BIND_ADDR` (mặc định `0.0.0.0`; dùng `127.0.0.1` nếu chỉ thử
trên chính máy ảo), `WEB_PORT`, `API_PORT`, `DB_PORT`, `CACHE_PORT`, `ADMINER_PORT`.
