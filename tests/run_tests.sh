#!/usr/bin/env bash
# Runs every test: the play-through by area, the planets, the powers and their forms, the cover art test against the
# mock SteamGridDB server, and the Synvy test against the mock Synvy server. Usage (from the project folder):
#   GODOT=/path/to/godot tests/run_tests.sh
# Name tests to run only those: tests/run_tests.sh smoke_room pets big_moves:1
# QUIET=1 prints only the results, and the errors if something fails; everything else goes to a log.
set -euo pipefail

if [ -n "${QUIET:-}" ]; then
  log="${TMPDIR:-/tmp}/grl_all.log"
  status=0
  QUIET="" bash "$0" "$@" >"$log" 2>&1 &
  trap 'echo "Stopped before the end (tests still running end by themselves)"; kill $! 2>/dev/null || true' TERM
  wait $! || status=$?
  grep -E 'PASSED|passed$' "$log" || true
  if [ "$status" != 0 ]; then
    echo "-- errors"
    grep -E -A1 '^FAIL|SCRIPT ERROR|SHADER ERROR|rrors in the|test failed' "$log" | awk '$0 != "--" && !seen[$0]++' | head -30 || true
  fi
  echo "Exit $status. Full log: $log"
  exit "$status"
fi

GODOT="${GODOT:-godot}"
PORT="${MOCK_PORT:-8765}"
SYNVY_PORT="${MOCK_SYNVY_PORT:-8766}"
cd "$(dirname "$0")/.."

"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

# These don't need real time, so they run side by side, up to four at once. A script error inside a
# check stops that check early without failing it, so any script error at all fails the run.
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
    if grep -qE "SCRIPT ERROR|SHADER ERROR" "/tmp/grl_$entry.log"; then echo "Script or shader errors in the $entry test"; exit 1; fi
    if ! grep -q "$(echo "$name" | tr 'a-z_' 'A-Z ') TEST PASSED" "/tmp/grl_$entry.log"; then echo "The $entry test failed"; exit 1; fi
  done
}

if [ $# -gt 0 ]; then  # only the tests named
  while [ $# -gt 0 ]; do side_by_side "${@:1:4}"; shift $(($# < 4 ? $# : 4)); done
  echo "== the chosen tests passed"
  exit 0
fi

side_by_side smoke_room smoke_world smoke_moves smoke_town  # a play-through, by area
side_by_side smoke_home planets powers forms  # building, Windows, saving; the planets; every power and form
side_by_side effects care  # how the powers look; old saves, crash reports, aim assist
side_by_side big_moves:1 big_moves:2 big_moves:3 big_moves:4  # T, every power
side_by_side moves dial pets keys  # how your body casts; the powers dial; the pets; changing the keys
side_by_side dungeon company polish realism  # the Guild, the Crystal Mine and back; riding pets, and Synvy with you; the extra polish, on and off; the realistic look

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
