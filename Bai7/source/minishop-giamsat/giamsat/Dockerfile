# Dich vu giam sat MiniShop (Bai 7): doc nhat ky (chi doc), ap quy tac phat hien, ghi canh bao
# va ban luu nhat ky co chuoi bam. Khong can thu vien ngoai.
FROM python:3.12.8-slim@sha256:2199a62885a12290dc9c5be3ca0681d367576ab7bf037da120e564723292a2f0
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
RUN useradd --system --uid 10002 --no-create-home --shell /usr/sbin/nologin giamsat \
 && mkdir -p /du_lieu && chown 10002:10002 /du_lieu
WORKDIR /app
COPY --chmod=644 phathien.py kiem_chuoi.py kiem_quy_tac.py quy_tac.json ./
USER 10002
CMD ["python", "/app/phathien.py"]
