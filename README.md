# Chuyên đề 1 – An ninh mạng: Thiết kế và triển khai dịch vụ trực tuyến an toàn (ICTU)

Kho source thực hành của học phần. Dịch vụ mẫu dùng xuyên suốt là **MiniShop** – website
thương mại điện tử bán hàng online của một doanh nghiệp vừa và nhỏ (cửa hàng web, trang quản
trị, app mobile dùng chung REST API, API giao vận cho đối tác). Mỗi bài thêm một lớp bảo vệ.

## Cấu trúc

```
Bai1/source/minishop-trienkhaivoi/   # MiniShop bản "triển khai vội" – khảo sát bề mặt tấn công
Bai2/source/minishop-bien/          # MiniShop bản "biên đã gia cố" – reverse proxy, phân vùng, nftables, SSH
Bai3/source/minishop-tls/           # MiniShop bản "TLS" – CA nội bộ, HTTPS, mTLS đối tác, ACME (Pebble)
Bai4/source/minishop-api/           # MiniShop bản "API" – JWT, phân quyền (OWASP API Top 10), webhook HMAC
Bai5/source/minishop-waf/           # MiniShop bản "WAF" – ModSecurity + OWASP CRS, giới hạn tần suất, khóa tài khoản
Bai6/source/minishop-container/     # MiniShop bản "container gia cố" – bí mật dạng tệp, non-root, chỉ đọc, quét image
Bai7/source/minishop-giamsat/       # MiniShop bản "giám sát" – nhật ký an ninh, phát hiện, ứng phó sự cố, kiểm định ASVS
```

Giáo trình và đề bài (PDF) do người hướng dẫn phát qua kênh của lớp, không lưu trong kho này.

## Môi trường

Máy thật Windows 11 (RAM 8 GB) → 1 máy ảo Ubuntu Server 24.04 (3,5–4 GB RAM) trên Hyper-V
hoặc VirtualBox → Docker + Docker Compose. Cài Docker: `Bai1/source/minishop-trienkhaivoi/00_cai_docker.sh`.

```bash
git clone https://github.com/lkdict/chuyen-de-1.git
cd chuyen-de-1/Bai1/source/minishop-trienkhaivoi
bash 01_khoi_dong.sh
```

> **An toàn và pháp lý.** Các bản MiniShop trong kho này **cố ý chứa lỗi cấu hình** để học.
> Chỉ chạy trong máy ảo, card mạng Host-only/Internal; không triển khai lên máy chủ thật hay
> mở ra Internet. Chỉ khảo sát, kiểm thử máy ảo lab của chính mình hoặc mục tiêu được cấp phép.
> Mọi dữ liệu, mật khẩu, khóa trong kho là **giá trị giả định**, không dùng ở hệ thống thật.
