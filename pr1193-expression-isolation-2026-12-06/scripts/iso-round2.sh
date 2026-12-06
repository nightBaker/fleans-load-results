#!/usr/bin/env bash
# iso-round.sh <label> <round>: linear-10 ladder + long-diverse (fine polling) on a fresh stack.
set -uo pipefail
LABEL="$1"; ROUND="$2"; OUT="/tmp/lt/results-iso/$ROUND-$LABEL"; mkdir -p "$OUT"
export PATH=/tmp/lt:$PATH
cd /home/user/wt-new/tests/load
export COMPOSE_FILE=docker-compose.yml:overrides/expr-procs.yml FLEANS_CITUS_IMAGE=citusdata/citus:12.1 K6_TARGET_URL=http://localhost:80
for i in fleans-api fleans-worker fleans-external-worker; do docker tag "$i:$LABEL" "$i:loadtest"; done
docker image inspect fleans-api:loadtest --format '{{.Id}}' > "$OUT/image-ids.txt"
docker compose down -v --remove-orphans >/dev/null 2>&1
docker compose up -d --wait > "$OUT/up.log" 2>&1 || echo "compose up failed"
docker compose exec -T nginx nginx -s reload >/dev/null 2>&1
EXPECTED_REPLICA_COUNT=2 bash verify-cluster.sh > "$OUT/verify.txt" 2>&1 || echo "verify failed"
k6 run -q scripts/setup.js > "$OUT/setup.k6.txt" 2>&1
echo "== $ROUND $LABEL linear-10 $(date +%T)"
OUT="$OUT/linear10" RATES="${LIN:-30 45 60 75 90}" PROCESS=load-linear-10 DURATION=1m WARMUP=20s PREWARM=60s bash scripts/throughput-ceiling.sh > "$OUT/linear10.log" 2>&1
echo "== $ROUND $LABEL long-diverse $(date +%T)"
[ -n "${SKIP_LD:-}" ] || K6_PROFILE=constant K6_VUS=20 K6_DURATION=45s k6 run -q scripts/long-diverse.js > "$OUT/prewarm.k6.txt" 2>&1
sleep 10
[ -n "${SKIP_LD:-}" ] || K6_POLL_INTERVAL_MS=100 K6_POLL_BACKOFF_CAP_MS=100 K6_PROFILE=constant K6_VUS=20 K6_DURATION=3m K6_SUMMARY_PATH="$OUT/long-diverse.summary.json" k6 run scripts/long-diverse.js > "$OUT/long-diverse.k6.txt" 2>&1
docker stats --no-stream --format '{{.Name}} {{.CPUPerc}} {{.MemUsage}}' > "$OUT/docker-stats.txt" 2>&1
for c in $(docker compose ps -q fleans-core); do docker exec "$c" sh -c 'for p in /proc/[0-9]*; do cmd=$(tr "\0" " " < $p/cmdline 2>/dev/null); case "$cmd" in *ExpressionHost*) echo "PID ${p#/proc/}: $cmd"; tr "\0" "\n" < $p/environ | cut -d= -f1 | tr "\n" " "; echo;; esac; done' ; done > "$OUT/expression-hosts.txt" 2>&1
for s in fleans-core fleans-api fleans-worker external-worker; do
  printf '%s %s\n' "$s" "$(docker compose logs --no-color $s 2>/dev/null | grep -cE '\b(fail|crit)\b|Unhandled exception')"; done > "$OUT/error-log-counts.txt"
docker compose logs --no-color fleans-core fleans-api fleans-worker external-worker 2>/dev/null | gzip -9 > "$OUT/silo-logs.txt.gz"
docker compose down -v >/dev/null 2>&1
echo "== done $ROUND $LABEL $(date +%T)"
