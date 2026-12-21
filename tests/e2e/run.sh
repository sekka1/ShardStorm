#!/usr/bin/env bash
# End-to-end test: launches the real game in LÖVE.
#   1. --selftest: computer pilots play all 15 levels (every enemy kind and all
#      3 bosses), then the shield, pickup, respawn-at-this-level and restart
#      rules are checked. Exits non-zero if any check fails.
#   2. --shots: plays scripted scenes and saves a screenshot of each.
#
# Needs LÖVE 11.5 on PATH. With no display (CI), it uses xvfb-run.
# Screenshots are copied to $E2E_SHOTS_DIR (default: tests/e2e/screenshots).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SHOTS_DIR="${E2E_SHOTS_DIR:-$ROOT/tests/e2e/screenshots}"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

# No sound card needed.
export SDL_AUDIODRIVER=dummy
export ALSOFT_DRIVERS=null

SAVE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/love/shardstorm"
rm -rf "$SAVE_DIR/shots"

wrap=()
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null; then
  wrap=(xvfb-run -a -s "-screen 0 1920x1080x24")
fi

set +e
timeout 900 "${wrap[@]}" love "$ROOT/game" --selftest >"$LOG" 2>&1
status=$?
set -e

grep -E '^(PASS|FAIL|SELFTEST)' "$LOG" || true
if [ "$status" -ne 0 ] || ! grep -qE '^SELFTEST: [0-9]+ checks, 0 failures' "$LOG"; then
  echo "E2E: self-test failed (exit code $status). Full game output:" >&2
  cat "$LOG" >&2
  exit 1
fi

set +e
timeout 900 "${wrap[@]}" love "$ROOT/game" --shots >"$LOG" 2>&1
status=$?
set -e
if [ "$status" -ne 0 ]; then
  echo "E2E: screenshot run failed (exit code $status):" >&2
  cat "$LOG" >&2
  exit 1
fi

mkdir -p "$SHOTS_DIR"
shots=("$SAVE_DIR"/shots/*.png)
if [ ! -e "${shots[0]}" ]; then
  echo "E2E: the game saved no screenshots" >&2
  exit 1
fi
cp "${shots[@]}" "$SHOTS_DIR"/
echo "E2E: passed. ${#shots[@]} screenshots in $SHOTS_DIR"
