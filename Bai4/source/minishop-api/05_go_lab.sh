#!/usr/bin/env bash
# Go MiniShop Bai 4. Them "xoa-pki" de xoa ca khoa va chung thu da tao.
set -euo pipefail
cd "$(dirname "$0")"
docker compose --profile tools down -v --remove-orphans
if [ "${1:-}" = "xoa-pki" ]; then
  docker run --rm -v "$PWD:/w" alpine:3 rm -rf /w/pki/out
  echo "Da xoa PKI va khoa JWT."
fi
