#!/usr/bin/env bash
# Smoke test: is the service up and doing its main job?
# Usage: ./scripts/smoke_test.sh http://localhost:8000
set -euo pipefail

BASE_URL="${1:-http://localhost:8000}"

echo "Waiting for $BASE_URL/health ..."
for i in $(seq 1 30); do
  if curl -fs "$BASE_URL/health" > /dev/null; then
    echo "Health OK"
    break
  fi
  if [ "$i" -eq 30 ]; then
    echo "FAIL: service never became healthy"
    exit 1
  fi
  sleep 2
done

echo "Posting a test call ..."
RESPONSE=$(curl -fs -X POST "$BASE_URL/calls" \
  -H "Content-Type: application/json" \
  -d '{"caller":"smoke-test","transcript":"My service is broken and I want a refund. Please call me back."}')
echo "$RESPONSE"

echo "$RESPONSE" | grep -q '"sentiment":"negative"' || { echo "FAIL: unexpected sentiment"; exit 1; }
echo "PASS"
