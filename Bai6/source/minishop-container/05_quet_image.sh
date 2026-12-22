#!/usr/bin/env bash
# Quet lo hong va tao SBOM cho image API bang Trivy (chay tren may ao, can Internet lan dau
# de tai co so du lieu lo hong).
# Trivy doc image tu tep .tar (docker save) thay vi gan /var/run/docker.sock vao container:
# voi Docker daemon chay root (mac dinh), ai dieu khien duoc socket la co quyen root tren may ao.
# Cong cu quet cung thuoc chuoi cung ung: image Trivy duoc ghim theo digest nhu moi image khac.
# Ket qua chi dung cho MOT lan quet: ghi kem digest image, phien ban Trivy, ngay cap nhat CSDL lo hong.
#   bash 05_quet_image.sh            quet image API cua ban dang chay
#   bash 05_quet_image.sh tai-csdl   chi tai image Trivy + CSDL lo hong (chuan bi truoc buoi hoc)
set -euo pipefail
cd "$(dirname "$0")"
TRIVY=aquasec/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36
if [ "${1:-}" = "tai-csdl" ]; then
  docker run --rm -v trivy-cache:/root/.cache "$TRIVY" image --download-db-only --quiet
  echo "Da tai CSDL lo hong vao volume trivy-cache."; exit 0
fi
F=$(cat .che_do 2>/dev/null || echo docker-compose.yml)
IMG=$(docker compose -f "$F" images api --format json | sed -n 's/.*"Repository":"\([^"]*\)".*"Tag":"\([^"]*\)".*/\1:\2/p' | head -1)
[ -n "$IMG" ] || { echo "Khong tim thay image api: dung lab truoc."; exit 1; }
T() { docker run --rm -v trivy-cache:/root/.cache -v "$PWD/ketqua_quet:/q" "$TRIVY" "$@"; }
mkdir -p ketqua_quet
docker save "$IMG" -o ketqua_quet/api.tar
T image --input /q/api.tar --scanners vuln --severity HIGH,CRITICAL --format json --output /q/lo_hong.json --quiet
T convert --format table /q/lo_hong.json > ketqua_quet/lo_hong.txt
T image --input /q/api.tar --skip-db-update --format cyclonedx --output /q/sbom.cdx.json --quiet
rm -f ketqua_quet/api.tar

# Thong tin de tai lap / doi chieu lan quet
{
  echo "Ngay quet (UTC): $(date -u +%Y-%m-%dT%H:%MZ)"
  echo "Image: $IMG  id=$(docker image inspect -f '{{.Id}}' "$IMG" | cut -c1-19)  kien truc=$(docker image inspect -f '{{.Os}}/{{.Architecture}}' "$IMG")"
  echo "Trivy: $TRIVY"
  T version | awk '/^Version:/ && !v {print "  Phien ban Trivy: " $2; v=1} /UpdatedAt:/ && !u {sub(/^ */,""); print "  CSDL lo hong " $0; u=1}'
  echo "Loc: --scanners vuln --severity HIGH,CRITICAL"
  python3 - ketqua_quet/lo_hong.json <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
for r in d.get("Results", []):
    v = r.get("Vulnerabilities") or []
    ids = {x["VulnerabilityID"] for x in v}
    print(f"  {r.get('Class')}/{r.get('Type')} ({r.get('Target')}): {len(v)} dong phat hien, {len(ids)} ma CVE/GHSA khac nhau")
allv = [x for r in d.get("Results", []) for x in (r.get("Vulnerabilities") or [])]
print(f"  Tong: {len(allv)} dong phat hien, {len({x['VulnerabilityID'] for x in allv})} ma khac nhau, "
      f"{len({x['PkgName'] for x in allv})} goi bi anh huong")
PY
} | tee ketqua_quet/thong_tin_quet.txt
echo "Da ghi ketqua_quet/{lo_hong.txt,lo_hong.json,sbom.cdx.json,thong_tin_quet.txt}"
