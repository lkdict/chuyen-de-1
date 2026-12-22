#!/usr/bin/env bash
# Cap chung thu tu dong bang ACME (HTTP-01) voi may chu ACME thu nghiem Pebble.
#   bash 05_acme.sh          cap moi va cai vao Nginx
#   bash 05_acme.sh gia-han  gia han (ep gia han ngay de quan sat)
# Dung lego v5: lenh "run" vua cap moi vua gia han.
set -euo pipefail
cd "$(dirname "$0")"
D=shop.minishop.lab
LEGO="docker compose --profile acme run --rm -T lego run --server https://pebble:14000/dir \
  --email quantri@minishop.lab --accept-tos --domains $D --key-type EC256 \
  --http --http.webroot /var/www/acme --path /acme/.lego"

mkdir -p acme/webroot
docker compose --profile acme up -d pebble
sleep 3
docker compose cp pebble:/test/certs/pebble.minica.pem acme/pebble.minica.pem

if [ "${1:-}" = "gia-han" ]; then
  # Thuc te: chay hang ngay voi --renew-days 30 (chi gia han khi con duoi 30 ngay).
  # Trong lab ep gia han ngay de quan sat.
  $LEGO --renew-force
else
  $LEGO
fi

# Cai chung thu moi vao Nginx (giu ban cu de doi chieu) roi nap lai, khong dung dich vu.
docker compose --profile acme run --rm -T --entrypoint sh -v "$PWD/pki/out:/out" lego -c "
set -e
[ -d /out/server.ca-noibo ] || cp -r /out/server /out/server.ca-noibo
cp /acme/.lego/certificates/$D.crt /out/server/fullchain.pem
cp /acme/.lego/certificates/$D.key /out/server/server.key
chmod 644 /out/server/fullchain.pem /out/server/server.key
"
docker compose exec -T web nginx -s reload
# Lay Root CA cua Pebble (thay doi moi lan Pebble khoi dong) de may tools kiem tra chuoi
docker compose exec -T web wget -q --no-check-certificate -O - https://pebble:15000/roots/0 > pki/out/acme-root.pem
echo "Da cai chung thu ACME:"
openssl x509 -in pki/out/server/fullchain.pem -noout -subject -issuer -dates 2>/dev/null \
  || docker compose run --rm -T tools -c "openssl x509 -in /pki/out/server/fullchain.pem -noout -subject -issuer -dates"
