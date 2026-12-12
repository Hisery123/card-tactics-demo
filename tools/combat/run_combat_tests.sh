#!/usr/bin/env bash
# Runs every headless combat test. Exit code 0 only if all of them pass.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
status=0
for test in test_class_cards test_enemy_skills test_rules test_duels; do
  log="$(mktemp)"
  timeout 1800 godot --headless --path . --script "res://tools/combat/${test}.gd" >"$log" 2>&1
  code=$?
  grep -E " vs |FAIL|SCRIPT ERROR|Parse Error|TESTS checks=" "$log" || true
  summary="$(grep -E "TESTS checks=" "$log" || true)"
  if [ "$code" -ne 0 ] || [ -z "$summary" ] || grep -q "SCRIPT ERROR\|Parse Error" "$log"; then
    echo "[FAIL] ${test} (exit ${code})"
    status=1
  else
    echo "[PASS] ${test}"
  fi
  rm -f "$log"
done
exit $status
