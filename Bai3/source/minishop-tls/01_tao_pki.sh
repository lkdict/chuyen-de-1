#!/usr/bin/env bash
# Tao CA noi bo, chung thu may chu, CA doi tac va chung thu client (trong may tools).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p pki/out acme/webroot
docker compose --profile tools build tools
docker compose run --rm -T tools /pki/tao_pki.sh
