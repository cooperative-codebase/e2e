#!/usr/bin/env bash
set -euo pipefail

: "${MAY_FIRST_HOST:?existing artifact host is required}"
: "${MAY_FIRST_USER:?existing artifact user is required}"
: "${MAY_FIRST_PASSWORD:?existing artifact credential is required}"
: "${MAY_FIRST_ARTIFACT_DIR:?existing artifact directory is required}"

if ! command -v sshpass >/dev/null 2>&1; then
  sudo apt-get update -qq
  sudo apt-get install --yes sshpass
fi

NOTIFICATION_SOAK="${NOTIFICATION_SOAK:-0}"
[[ -f scripts/e2e-notify-failure.sh ]] || {
  echo '::error::Failure notification script is missing.'
  exit 1
}

export SSHPASS="$MAY_FIRST_PASSWORD"
remote_run_dir="${MAY_FIRST_ARTIFACT_DIR%/}/${GITHUB_RUN_ID}"
printf -v remote_command 'GITHUB_REF_NAME=%q GITHUB_SERVER_URL=https://github.com GITHUB_REPOSITORY=cooperative-codebase/e2e GITHUB_RUN_ID=%q GITHUB_SHA=%q ALERT_EMAIL=aaron@cooperativecodebase.com E2E_NOTIFICATION_SOAK=%q SE_E2E_REPORT_DIR=%q bash -s' \
  "$GITHUB_REF_NAME" "$GITHUB_RUN_ID" "$GITHUB_SHA" "$NOTIFICATION_SOAK" "$remote_run_dir"
sshpass -e ssh -o StrictHostKeyChecking=yes "$MAY_FIRST_USER@$MAY_FIRST_HOST" \
  "$remote_command" \
  < scripts/e2e-notify-failure.sh