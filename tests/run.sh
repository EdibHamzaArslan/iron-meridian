#!/bin/bash
# Usage: tests/run.sh [N]
#   tests/run.sh      rules and combat only, a few seconds. Use this for everyday changes.
#   tests/run.sh 2    also 2 AI-vs-AI matches per map. Use after changing the AI, economy or unit stats.
#   tests/run.sh 12   the full check with win rates, over a minute. Use before a release.
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
timeout 60 godot --headless --path . --import >"$out/import" 2>&1
{ echo rules; echo combat; for ((i=0;i<${1:-0};i++)); do echo "match=$i"; echo "match=$i=bridges"; done; } |
  xargs -P $(( $(nproc) * 3 / 4 )) -I{} sh -c 'timeout 200 godot --headless --path . -s tests/run_tests.gd -- {} >"$1/{}.log" 2>&1; echo "exit $?" >>"$1/{}.log"' _ "$out"
echo "checks ok: $(cat "$out"/*.log | grep -c '^ok')"
cat "$out"/*.log | grep -E '^(FAIL|RESULT)|earn credits'
echo "--- script errors:"; cat "$out"/import "$out"/*.log | grep -E 'ERROR' | sort | uniq -c | sort -rn | head
if grep -qE '^exit [1-9]' "$out"/*.log || grep -qE 'SCRIPT ERROR|Parse Error' "$out"/import "$out"/*.log; then echo "SUITE FAILED, logs in $out"; exit 1; fi
rm -rf "$out"
echo "SUITE PASSED"
