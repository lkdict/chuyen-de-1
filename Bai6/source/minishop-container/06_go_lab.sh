#!/usr/bin/env bash
# Go MiniShop Bai 6, XOA ca du lieu CSDL cua lab (volume dbdata).
# Them "xoa-pki" de xoa ca khoa, chung thu va bi mat da tao.
set -euo pipefail
cd "$(dirname "$0")"
for f in docker-compose.yml docker-compose.truoc.yml; do
  docker compose -f "$f" --profile tools --profile pki down -v --remove-orphans >/dev/null 2>&1 || true
done
rm -f .che_do
if [ "${1:-}" = "xoa-pki" ]; then
  docker run --rm -v "$PWD:/w" alpine:3 rm -rf /w/pki/out /w/secrets
  echo "Da xoa PKI, khoa JWT va bi mat."
fi
