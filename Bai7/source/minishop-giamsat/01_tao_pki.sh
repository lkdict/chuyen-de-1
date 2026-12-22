#!/usr/bin/env bash
# Tao CA noi bo, chung thu may chu, CA doi tac, chung thu client va khoa ky JWT.
# Chay trong dich vu "pki" (khong mang, duy nhat duoc gan ca thu muc pki/ co khoa rieng CA).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p pki/out
docker compose --profile pki build pki
docker compose --profile pki run --rm -T pki /pki/tao_pki.sh
