#!/usr/bin/env bash
# Go MiniShop va xoa du lieu lab.
set -euo pipefail
cd "$(dirname "$0")"
docker compose --profile tools down -v --remove-orphans
