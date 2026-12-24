#!/usr/bin/env bash
# Runs every test: the room play-through, the powers and their forms, the cover art test against the
# mock SteamGridDB server, and the Synvy test against the mock Synvy server. Usage (from the project folder):
#   GODOT=/path/to/godot tests/run_tests.sh
set -euo pipefail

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

echo "== powers test (every power, the monsters)"
"$GODOT" --headless --fixed-fps 60 --path . --script res://tests/powers_test.gd 2>&1 | tee /tmp/grl_powers.log
if grep -q "SCRIPT ERROR" /tmp/grl_powers.log; then echo "Script errors in the powers test"; exit 1; fi
if ! grep -q "POWERS TEST PASSED" /tmp/grl_powers.log; then exit 1; fi

echo "== forms test (every form, the waves)"
"$GODOT" --headless --fixed-fps 60 --path . --script res://tests/forms_test.gd 2>&1 | tee /tmp/grl_forms.log
if grep -q "SCRIPT ERROR" /tmp/grl_forms.log; then echo "Script errors in the forms test"; exit 1; fi
if ! grep -q "FORMS TEST PASSED" /tmp/grl_forms.log; then exit 1; fi

echo "== effects test (how the powers look)"
"$GODOT" --headless --fixed-fps 60 --path . --script res://tests/effects_test.gd 2>&1 | tee /tmp/grl_effects.log
if grep -q "SCRIPT ERROR" /tmp/grl_effects.log; then echo "Script errors in the effects test"; exit 1; fi
if ! grep -q "EFFECTS TEST PASSED" /tmp/grl_effects.log; then exit 1; fi

echo "== moves test (how your body casts)"
"$GODOT" --headless --fixed-fps 60 --path . --script res://tests/moves_test.gd 2>&1 | tee /tmp/grl_moves.log
if grep -q "SCRIPT ERROR" /tmp/grl_moves.log; then echo "Script errors in the moves test"; exit 1; fi
if ! grep -q "MOVES TEST PASSED" /tmp/grl_moves.log; then exit 1; fi

echo "== big moves test (T, every power)"
for PART in 1 2 3 4; do  # side by side
  PART=$PART "$GODOT" --headless --fixed-fps 60 --path . --script res://tests/big_moves_test.gd >"/tmp/grl_big$PART.log" 2>&1 &
done
wait
cat /tmp/grl_big[1-4].log
for PART in 1 2 3 4; do
  if grep -q "SCRIPT ERROR" "/tmp/grl_big$PART.log"; then echo "Script errors in the big moves test"; exit 1; fi
  if ! grep -q "BIG MOVES TEST PASSED" "/tmp/grl_big$PART.log"; then exit 1; fi
done

echo "== powers dial test"
timeout 120 "$GODOT" --headless --fixed-fps 60 --path . --script res://tests/dial_test.gd 2>&1 | tee /tmp/grl_dial.log
if grep -q "SCRIPT ERROR" /tmp/grl_dial.log; then echo "Script errors in the dial test"; exit 1; fi
if ! grep -q "DIAL TEST PASSED" /tmp/grl_dial.log; then exit 1; fi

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
