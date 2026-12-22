#!/usr/bin/env bash
# Go MiniShop (ca Adminer, tools) va xoa du lieu lab.
set -euo pipefail
cd "$(dirname "$0")"
docker compose --profile admin --profile tools down -v --remove-orphans
