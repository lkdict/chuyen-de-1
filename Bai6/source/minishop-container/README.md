# Bài 6 – MiniShop bản "container gia cố": quản lý bí mật, gia cố image và container

Lab của Bài 6 học phần *Chuyên đề 1 – An ninh mạng*. Chỉ chạy trong máy ảo lab.

Logic ứng dụng giữ nguyên như Bài 5. Bài này chỉ đổi **cách triển khai**:

- `02_tao_bimat.sh`: sinh bí mật ngẫu nhiên vào `secrets/` (không đưa lên Git). Mỗi bí mật là một tệp, được gắn vào
  `/run/secrets/<tên>` của **đúng** dịch vụ cần nó. `lab.env` chỉ còn cấu hình không bí mật.
- `api/common.py`: đọc bí mật từ tệp (`DATABASE_URL_FILE`...), không còn đọc từ biến môi trường.
- `api/Dockerfile`: image gốc ghim theo digest, chạy bằng người dùng không đặc quyền (uid 10001), mã nguồn ép quyền 644.
- `docker-compose.yml`: `web`, `api`, `db`, `cache` dùng chung khối gia cố `x-giaco` (`read_only`, `cap_drop: [ALL]`,
  `no-new-privileges`, giới hạn số tiến trình) cộng giới hạn bộ nhớ riêng; `api`, `db`, `cache` có healthcheck
  (`web` không có). PostgreSQL đọc mật khẩu qua `POSTGRES_PASSWORD_FILE`, Redis đọc từ tệp cấu hình.
- Tách khóa PKI: khóa riêng của CA chỉ gắn cho dịch vụ `pki` (chạy khi tạo PKI, không có mạng). `web` chỉ nhận
  chứng thư và CRL của CA đối tác; máy kiểm thử `tools` chỉ nhận chứng thư Root CA, một cặp chứng thư client và
  bí mật webhook, chạy chỉ đọc, không capability.
- `docker-compose.truoc.yml` + `api/Dockerfile.bai5` + `lab.bai5.env`: mô phỏng cách triển khai Bài 4–5 (bỏ WAF), để đo "trước".

## Chuẩn bị trước buổi học (cần Internet)

```bash
docker compose -f docker-compose.truoc.yml build
docker compose --profile tools --profile pki build
bash 05_quet_image.sh tai-csdl         # tải image Trivy + CSDL lỗ hổng
```

## Các bước

```bash
bash 01_tao_pki.sh
bash 03_khoi_dong.sh truoc             # mô phỏng Bài 4-5
OUT=ketqua_truoc.txt bash 04_kiemthu.sh; echo "ma thoat: $?"
bash 02_tao_bimat.sh                   # sinh bí mật vào secrets/
bash 03_khoi_dong.sh                   # bản gia cố
bash 04_kiemthu.sh; echo "ma thoat: $?"   # ghi ketqua_bai6.txt
bash 05_quet_image.sh                  # Trivy: lỗ hổng + SBOM + thong_tin_quet.txt
bash 06_go_lab.sh xoa-pki              # gỡ lab, xóa khóa, bí mật và volume dữ liệu
```

- `03_khoi_dong.sh` giữ volume dữ liệu `dbdata` qua các lần khởi động. Mật khẩu CSDL chỉ được đặt khi khởi tạo CSDL lần
  đầu, nên sau khi chạy lại `02_tao_bimat.sh` phải dùng `bash 03_khoi_dong.sh --xoa-du-lieu` (xóa và tạo lại CSDL).
  Nếu có dịch vụ không lên, script in `LOI`, phần cuối nhật ký và trả mã khác 0.
- `04_kiemthu.sh` trả mỗi kiểm thử một trong ba trạng thái `DAT` / `KHONG DAT` / `LOI` (không đo được).
  Mã thoát: 0 = tất cả đạt, 1 = có KHONG DAT, 2 = có LOI. Script không in giá trị bí mật nào.

Bản gia cố dùng khoảng 110 MB RAM cho bốn container khi chạy không tải (trần: web 64 MB, api 256 MB, db 256 MB,
cache 64 MB). Bước Trivy dùng image `aquasec/trivy` ghim digest và cơ sở dữ liệu lỗ hổng (vài trăm MB lần đầu, lưu ở
volume `trivy-cache`; xóa bằng `docker volume rm trivy-cache`).

## Lưu ý

- `secrets/` có quyền thư mục 700. Các tệp bên trong để 644 – **thỏa hiệp của lab**, không phải thiết lập chuẩn: container
  chạy bằng người dùng khác nhau (uid 10001, 70, 999) phải đọc được, mà Compose (không Swarm) gắn tệp bí mật bằng
  bind mount, giữ nguyên chủ sở hữu và quyền của tệp trên máy ảo. Hệ thống thật: chủ sở hữu là UID của dịch vụ, quyền 0400,
  hoặc dùng cơ chế đặt `uid`/`mode` cho từng bí mật (Swarm, Kubernetes).
- Repo đặt trên ổ Windows mở qua WSL (DrvFs) hiện mọi tệp quyền 777; Dockerfile ép quyền 644 nên image không phụ thuộc điều này.
- Không dán nội dung `secrets/`, `pki/out/` vào phiếu kết quả hay đưa lên Git.
- Trivy đọc image từ tệp `.tar` (`docker save`), không gắn `/var/run/docker.sock` vào container: với Docker daemon chạy
  bằng root, ai điều khiển được socket Docker là có quyền root trên máy ảo.
- Kết quả quét lỗ hổng chỉ đúng cho một lần quét (ngày quét, phiên bản Trivy, ngày cập nhật CSDL, bộ lọc – ghi trong
  `ketqua_quet/thong_tin_quet.txt`).
