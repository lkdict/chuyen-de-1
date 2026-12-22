#!/usr/bin/env bash
# Thu hoi chung thu client cua mot doi tac, sinh lai CRL va nap lai Nginx.
#   bash 04_thu_hoi.sh vanchuyenb
set -euo pipefail
cd "$(dirname "$0")"
P=${1:?Cach dung: bash 04_thu_hoi.sh <ten_doi_tac>}
docker compose run --rm -T tools -c "
set -e
openssl ca -config /pki/openssl-ca.cnf -revoke /pki/out/clients/$P.pem -crl_reason keyCompromise
openssl ca -config /pki/openssl-ca.cnf -gencrl -out /pki/out/partner-ca/partner-ca.crl
chmod 644 /pki/out/partner-ca/partner-ca.crl
openssl crl -in /pki/out/partner-ca/partner-ca.crl -noout -text | grep -A3 'Revoked Certificates'
"
docker compose exec -T web nginx -s reload
echo "Da thu hoi chung thu '$P' va nap lai Nginx."
