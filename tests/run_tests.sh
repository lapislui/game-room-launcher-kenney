#!/usr/bin/env bash
# Runs every test: the room play-through, the planets, the powers and their forms, the cover art test against the
# mock SteamGridDB server, and the Synvy test against the mock Synvy server. Usage (from the project folder):
#   GODOT=/path/to/godot tests/run_tests.sh
# QUIET=1 prints only the results, and the errors if something fails; everything else goes to a log.
set -euo pipefail

if [ -n "${QUIET:-}" ]; then
  log="${TMPDIR:-/tmp}/grl_all.log"
  status=0
  QUIET="" bash "$0" >"$log" 2>&1 || status=$?
  grep -E '^== |PASSED' "$log" || true
  if [ "$status" != 0 ]; then
    echo "-- errors"
    grep -nE -A3 '^FAIL|SCRIPT ERROR|Parse Error|rrors in the|test failed' "$log" | head -60 || true
    echo "-- last lines"
    tail -n 15 "$log"
  fi
  echo "Exit $status. Full log: $log"
  exit "$status"
fi

GODOT="${GODOT:-godot}"
PORT="${MOCK_PORT:-8765}"
SYNVY_PORT="${MOCK_SYNVY_PORT:-8766}"
cd "$(dirname "$0")/.."

"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

echo "== smoke test (room play-through, library, scanner)"
"$GODOT" --headless --path . --script res://tests/smoke_test.gd 2>&1 | tee /tmp/grl_smoke.log
# A script error inside a check stops that check early without failing it, so
# any script error at all fails the run.
if grep -q "SCRIPT ERROR" /tmp/grl_smoke.log; then echo "Script errors in the smoke test"; exit 1; fi
if ! grep -q "SMOKE TEST PASSED" /tmp/grl_smoke.log; then exit 1; fi

# These don't need real time, so they run side by side, up to four at once.
# Each entry is a test, or test:PART.
side_by_side() {
  local entry name
  for entry in "$@"; do
    name="${entry%%:*}"
    PART="${entry#*:}" timeout 400 "$GODOT" --headless --fixed-fps 60 --path . --script "res://tests/${name}_test.gd" >"/tmp/grl_$entry.log" 2>&1 &
  done
  wait
  for entry in "$@"; do
    name="${entry%%:*}"
    echo "== $entry test"
    cat "/tmp/grl_$entry.log"
    if grep -q "SCRIPT ERROR" "/tmp/grl_$entry.log"; then echo "Script errors in the $entry test"; exit 1; fi
    if ! grep -q "$(echo "$name" | tr 'a-z_' 'A-Z ') TEST PASSED" "/tmp/grl_$entry.log"; then echo "The $entry test failed"; exit 1; fi
  done
}

side_by_side planets powers forms effects  # the two planets; every power, form and look
side_by_side big_moves:1 big_moves:2 big_moves:3 big_moves:4  # T, every power
side_by_side moves dial pets keys  # how your body casts; the powers dial; the pets; changing the keys
side_by_side dungeon company  # the Guild, the Crystal Mine and back; riding pets, and Synvy with you

echo "== cover art test (real HTTP against tests/mock_sgdb.py)"
python3 tests/mock_sgdb.py "$PORT" >/dev/null 2>&1 &
MOCK_PID=$!
python3 tests/mock_synvy.py "$SYNVY_PORT" >/dev/null 2>&1 &
SYNVY_PID=$!
trap 'kill $MOCK_PID $SYNVY_PID 2>/dev/null || true' EXIT
sleep 1
MOCK_SGDB="http://127.0.0.1:$PORT/api/v2" "$GODOT" --headless --path . --script res://tests/cover_art_test.gd

echo "== Synvy test (real HTTP against tests/mock_synvy.py)"
MOCK_SYNVY="http://127.0.0.1:$SYNVY_PORT" "$GODOT" --headless --path . --script res://tests/synvy_test.gd

echo "== all tests passed"
