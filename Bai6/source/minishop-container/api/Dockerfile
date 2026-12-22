# Dockerfile API MiniShop - Bai 6.
# Ghim image goc theo digest: cung mot noi dung moi lan build, khong bi "latest" am tham thay doi.
FROM python:3.12.8-slim@sha256:2199a62885a12290dc9c5be3ca0681d367576ab7bf037da120e564723292a2f0

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt

# Nguoi dung khong dac quyen, khong co shell dang nhap, khong so huu ma nguon.
RUN useradd --system --uid 10001 --no-create-home --shell /usr/sbin/nologin app
COPY common.py app.py ./

USER 10001
EXPOSE 5000
# --worker-tmp-dir /tmp: he thong tep goc chi doc, /tmp la tmpfs (docker-compose.yml).
CMD ["gunicorn", "-w", "2", "-b", "0.0.0.0:5000", "--worker-tmp-dir", "/tmp", "app:app"]
