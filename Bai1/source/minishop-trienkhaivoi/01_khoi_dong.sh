#!/usr/bin/env bash
# Dung va khoi dong MiniShop ban "trien khai voi" (Bai 1).
set -euo pipefail
cd "$(dirname "$0")"
docker compose --profile tools build
docker compose up -d
sleep 5
docker compose ps --format "table {{.Service}}\t{{.State}}\t{{.Ports}}"
