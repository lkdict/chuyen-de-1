#!/usr/bin/env bash
# Tom tat nhat ky kiem toan (audit log, JSON) cua WAF: moi yeu cau bi danh dau -> URI, ma tra ve,
# cac luat CRS kich hoat. Dung: bash 04_xem_log_waf.sh [so_dong_cuoi]
set -euo pipefail
cd "$(dirname "$0")"
docker compose logs --no-log-prefix waf 2>/dev/null | grep '^{"transaction"' |
docker compose run --rm -T tools -c 'jq -r "select((.transaction.messages // []) | length > 0) |
  .transaction as \$t |
  \"\(\$t.request.method) \(\$t.request.uri) -> \(\$t.response.http_code)  luat: \" +
  ([\$t.messages[]? | .details.ruleId] | unique | join(\",\"))"' | tail -n "${1:-20}"
