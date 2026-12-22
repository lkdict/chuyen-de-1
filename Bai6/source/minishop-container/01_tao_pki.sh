#!/usr/bin/env bash
# Tao CA noi bo, chung thu may chu, CA doi tac, chung thu client va khoa ky JWT (trong may tools).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p pki/out
docker compose --profile tools build tools
docker compose run --rm -T tools /pki/tao_pki.sh
