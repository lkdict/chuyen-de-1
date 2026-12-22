#!/usr/bin/env bash
# Dung va khoi dong MiniShop ban "TLS" (Bai 3). Can chay 01_tao_pki.sh truoc.
set -euo pipefail
cd "$(dirname "$0")"
[ -f pki/out/server/fullchain.pem ] || { echo "Chua co chung thu: chay bash 01_tao_pki.sh truoc."; exit 1; }
mkdir -p acme/webroot
docker compose up -d --build web api db cache
sleep 5
docker compose ps --format "table {{.Service}}\t{{.State}}\t{{.Ports}}"
