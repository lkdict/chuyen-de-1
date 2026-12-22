#!/usr/bin/env bash
# Quet lo hong va tao SBOM cho image API bang Trivy (chay tren may ao, can Internet lan dau
# de tai co so du lieu lo hong, khoang vai chuc MB).
# Trivy doc image tu tep .tar (docker save) thay vi gan /var/run/docker.sock vao container:
# gan socket Docker cho mot container la trao cho no quyen root tren may ao.
#   bash 05_quet_image.sh            quet image API cua ban dang chay
set -euo pipefail
cd "$(dirname "$0")"
F=$(cat .che_do 2>/dev/null || echo docker-compose.yml)
IMG=$(docker compose -f "$F" images api --format json | sed -n 's/.*"Repository":"\([^"]*\)".*"Tag":"\([^"]*\)".*/\1:\2/p' | head -1)
[ -n "$IMG" ] || { echo "Khong tim thay image api: dung lab truoc."; exit 1; }
TRIVY=aquasec/trivy:0.77.0
mkdir -p ketqua_quet
docker save "$IMG" -o ketqua_quet/api.tar
docker run --rm -v trivy-cache:/root/.cache -v "$PWD/ketqua_quet:/q" "$TRIVY" image \
  --input /q/api.tar --scanners vuln --severity HIGH,CRITICAL --format table --quiet \
  | tee ketqua_quet/lo_hong.txt | tail -n 25
docker run --rm -v trivy-cache:/root/.cache -v "$PWD/ketqua_quet:/q" "$TRIVY" image \
  --input /q/api.tar --format cyclonedx --output /q/sbom.cdx.json --quiet
rm -f ketqua_quet/api.tar
echo "Da ghi ketqua_quet/lo_hong.txt va ketqua_quet/sbom.cdx.json (image: $IMG)"
