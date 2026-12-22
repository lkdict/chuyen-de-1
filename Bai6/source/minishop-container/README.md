# Bài 6 – MiniShop bản "container gia cố": quản lý bí mật, gia cố image và container

Lab của Bài 6 học phần *Chuyên đề 1 – An ninh mạng*. Chỉ chạy trong máy ảo lab.

Logic ứng dụng giữ nguyên như Bài 5. Bài này chỉ đổi **cách triển khai**:

- `02_tao_bimat.sh`: sinh bí mật ngẫu nhiên vào `secrets/` (không đưa lên Git). Mỗi bí mật là một tệp, được gắn vào
  `/run/secrets/<tên>` của **đúng** dịch vụ cần nó. `lab.env` chỉ còn cấu hình không bí mật.
- `api/common.py`: đọc bí mật từ tệp (`DATABASE_URL_FILE`...), không còn đọc từ biến môi trường.
- `api/Dockerfile`: image gốc ghim theo digest, chạy bằng người dùng không đặc quyền (uid 10001).
- `docker-compose.yml`: mọi container có `read_only`, `cap_drop: [ALL]`, `no-new-privileges`, giới hạn bộ nhớ
  và số tiến trình, kiểm tra sức khỏe. PostgreSQL đọc mật khẩu qua `POSTGRES_PASSWORD_FILE`, Redis đọc từ tệp cấu hình.
- `docker-compose.truoc.yml` + `api/Dockerfile.bai5` + `lab.bai5.env`: cách triển khai Bài 4–5, để đo "trước".
- Bỏ WAF của Bài 5 cho lab gọn (cách làm không đổi).

## Các bước

```bash
bash 01_tao_pki.sh
bash 03_khoi_dong.sh truoc            # cách triển khai Bài 4-5
OUT=ketqua_truoc.txt bash 04_kiemthu.sh
bash 02_tao_bimat.sh                  # sinh bí mật vào secrets/
bash 03_khoi_dong.sh                  # bản gia cố
bash 04_kiemthu.sh                    # ghi ketqua_bai6.txt
bash 05_quet_image.sh                 # (tùy chọn, cần Internet) Trivy: lỗ hổng + SBOM
bash 06_go_lab.sh xoa-pki             # gỡ lab, xóa khóa và bí mật
```

Bản gia cố dùng khoảng 130 MB RAM cho bốn container (đã đặt trần: web 64 MB, api 256 MB, db 256 MB, cache 64 MB).
Bước Trivy tải image `aquasec/trivy` và cơ sở dữ liệu lỗ hổng (vài trăm MB lần đầu, lưu ở volume `trivy-cache`;
xóa bằng `docker volume rm trivy-cache`).

## Lưu ý

- `secrets/` có quyền thư mục 700. Các tệp bên trong để 644 vì container chạy bằng người dùng khác (uid 10001, 70, 999)
  phải đọc được. Compose (không Swarm) gắn tệp bí mật bằng bind mount: tệp trong container giữ nguyên chủ sở hữu
  và quyền của tệp trên máy ảo, nên quyền phải đặt đúng ngay trên máy ảo.
- Không dán nội dung `secrets/`, `pki/out/` vào phiếu kết quả hay đưa lên Git.
- Trivy đọc image từ tệp `.tar` (`docker save`), không gắn `/var/run/docker.sock` vào container: ai điều khiển được
  socket Docker là có quyền root trên máy ảo.
- Kết quả quét lỗ hổng thay đổi theo ngày, vì cơ sở dữ liệu lỗ hổng được cập nhật liên tục.
