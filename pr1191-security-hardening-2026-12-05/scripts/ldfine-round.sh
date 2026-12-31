#!/usr/bin/env bash
set -uo pipefail
LABEL="$1"; ROUND="$2"; OUT="/tmp/lt/results-ldfine/$ROUND-$LABEL"; mkdir -p "$OUT"
export PATH=/tmp/lt:$PATH
cd /home/user/wt-new/tests/load
export FLEANS_CITUS_IMAGE=citusdata/citus:12.1 K6_TARGET_URL=http://localhost:80
for i in fleans-api fleans-worker fleans-external-worker; do docker tag "$i:$LABEL" "$i:loadtest"; done
docker compose down -v --remove-orphans >/dev/null 2>&1
docker compose up -d --wait > "$OUT/up.log" 2>&1 || echo "compose up failed"
docker compose exec -T nginx nginx -s reload >/dev/null 2>&1
EXPECTED_REPLICA_COUNT=2 bash verify-cluster.sh > "$OUT/verify.txt" 2>&1 || echo "verify failed"
k6 run -q scripts/setup.js > "$OUT/setup.k6.txt" 2>&1
K6_PROFILE=constant K6_VUS=20 K6_DURATION=45s k6 run -q scripts/long-diverse.js > "$OUT/prewarm.k6.txt" 2>&1
sleep 10
K6_POLL_INTERVAL_MS=100 K6_POLL_BACKOFF_CAP_MS=100 K6_PROFILE=constant K6_VUS=20 K6_DURATION=3m K6_SUMMARY_PATH="$OUT/long-diverse.summary.json" k6 run scripts/long-diverse.js > "$OUT/long-diverse.k6.txt" 2>&1
docker compose logs --no-color fleans-core fleans-api fleans-worker external-worker 2>/dev/null | gzip -9 > "$OUT/silo-logs.txt.gz"
docker compose down -v >/dev/null 2>&1
echo "== done $ROUND $LABEL $(date +%T)"
