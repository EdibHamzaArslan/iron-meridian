#!/bin/bash
# Runs rules, combat and N AI-vs-AI matches per map (default 12) in parallel. Usage: tests/run.sh [N]
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
timeout 60 godot --headless --path . --import >"$out/import" 2>&1
{ echo rules; echo combat; for ((i=0;i<${1:-12};i++)); do echo "match=$i"; echo "match=$i=bridges"; done; } |
  xargs -P $(( $(nproc) * 3 / 4 )) -I{} sh -c 'timeout 200 godot --headless --path . -s tests/run_tests.gd -- {} >"$1/{}.log" 2>&1; echo "exit $?" >>"$1/{}.log"' _ "$out"
echo "checks ok: $(cat "$out"/*.log | grep -c '^ok')"
cat "$out"/*.log | grep -E '^(FAIL|RESULT)|earn credits'
echo "--- script errors:"; cat "$out"/import "$out"/*.log | grep -E 'ERROR' | sort | uniq -c | sort -rn | head
if grep -qE '^exit [1-9]' "$out"/*.log || grep -qE 'SCRIPT ERROR|Parse Error' "$out"/import "$out"/*.log; then echo "SUITE FAILED"; exit 1; fi
echo "SUITE PASSED"
