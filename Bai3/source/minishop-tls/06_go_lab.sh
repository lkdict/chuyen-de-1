#!/usr/bin/env bash
# Go MiniShop Bai 3 (ca Pebble). Them "xoa-pki" de xoa ca khoa va chung thu da tao.
set -euo pipefail
cd "$(dirname "$0")"
docker compose --profile acme --profile tools down -v --remove-orphans
if [ "${1:-}" = "xoa-pki" ]; then
  docker run --rm -v "$PWD:/w" alpine:3 rm -rf /w/pki/out /w/acme/.lego /w/acme/webroot /w/acme/pebble.minica.pem
  echo "Da xoa PKI va du lieu ACME."
fi
