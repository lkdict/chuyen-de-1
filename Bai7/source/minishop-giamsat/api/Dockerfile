# Dockerfile API MiniShop - Bai 7 (nhu Bai 6, them nhatky.py va thu muc nhat ky).
# Ghim image goc theo digest: cung mot noi dung moi lan build, khong bi "latest" am tham thay doi.
FROM python:3.12.8-slim@sha256:2199a62885a12290dc9c5be3ca0681d367576ab7bf037da120e564723292a2f0

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app
COPY --chmod=644 requirements.txt .
RUN pip install -r requirements.txt

# Nguoi dung khong dac quyen, khong co shell dang nhap, khong so huu ma nguon.
RUN useradd --system --uid 10001 --no-create-home --shell /usr/sbin/nologin app \
 && mkdir -p /var/log/minishop && chown 10001:10001 /var/log/minishop
# /var/log/minishop: volume nhat ky su kien (he thong tep goc chi doc); chi thu muc nay ghi duoc.
# --chmod: khong phu thuoc quyen tep tren may build (vd. repo tren o Windows qua WSL hien 777).
# Ma nguon thuoc root, 644: uid 10001 doc duoc, khong sua duoc - ke ca khi he thong tep goc ghi duoc.
COPY --chmod=644 common.py nhatky.py app.py ./

USER 10001
EXPOSE 5000
# --worker-tmp-dir /tmp: he thong tep goc chi doc, /tmp la tmpfs (docker-compose.yml).
CMD ["gunicorn", "-w", "2", "-b", "0.0.0.0:5000", "--worker-tmp-dir", "/tmp", "app:app"]
