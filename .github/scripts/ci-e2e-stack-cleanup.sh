#!/usr/bin/env bash
# Best-effort, idempotent E2E stack cleanup on May First CI host 385721.
# Frees Django E2E port 8021 and Vite preview port 4173; kills site-user Playwright
# browsers (chrome-headless-shell and ~/.cache/ms-playwright processes).
# Safe to run pre- and post-Playwright; always exits 0.
set -uo pipefail

E2E_BACKEND_PORT="${SE_E2E_BACKEND_PORT:-8021}"
E2E_PREVIEW_PORT="${SE_E2E_PREVIEW_PORT:-4173}"
PLAYWRIGHT_CACHE="${HOME}/.cache/ms-playwright"

kill_port() {
  local port=$1
  local pids=""

  if command -v lsof >/dev/null 2>&1; then
    pids="$(lsof -ti "tcp:${port}" -sTCP:LISTEN 2>/dev/null || true)"
  elif command -v fuser >/dev/null 2>&1; then
    pids="$(fuser -n tcp "${port}" 2>/dev/null | tr -s ' ' '\n' | grep -E '^[0-9]+$' || true)"
  fi

  if [ -z "$pids" ]; then
    return 0
  fi

  echo "Freeing port ${port}: sending SIGTERM to PID(s) ${pids}" >&2
  # shellcheck disable=SC2086
  kill -TERM $pids 2>/dev/null || true
  sleep 1
  # shellcheck disable=SC2086
  kill -KILL $pids 2>/dev/null || true
}

kill_pids_matching() {
  local label=$1
  local pattern=$2
  local pids=""

  if ! command -v pgrep >/dev/null 2>&1; then
    return 0
  fi

  pids="$(pgrep -f "$pattern" 2>/dev/null || true)"
  if [ -z "$pids" ]; then
    return 0
  fi

  echo "Killing ${label}: sending SIGTERM to PID(s) ${pids}" >&2
  # shellcheck disable=SC2086
  kill -TERM $pids 2>/dev/null || true
  sleep 1
  # shellcheck disable=SC2086
  kill -KILL $pids 2>/dev/null || true
}

echo "E2E stack cleanup (ports ${E2E_BACKEND_PORT}/${E2E_PREVIEW_PORT})" >&2

kill_port "$E2E_BACKEND_PORT"
kill_port "$E2E_PREVIEW_PORT"

# Playwright Chromium on CI uses chrome-headless-shell, not a blind pkill chrome.
kill_pids_matching "chrome-headless-shell" "chrome-headless-shell"

if [ -d "$PLAYWRIGHT_CACHE" ]; then
  kill_pids_matching "ms-playwright cache processes" "${PLAYWRIGHT_CACHE}"
fi

echo "E2E stack cleanup complete" >&2
exit 0
