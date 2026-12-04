#!/usr/bin/env bash
set -euo pipefail

: "${MAY_FIRST_AUTH_URL:?MAY_FIRST_ARTIFACT_AUTH_URL secret is required}"
: "${MAY_FIRST_HOST:?MAY_FIRST_ARTIFACT_HOST secret is required}"
: "${MAY_FIRST_USER:?MAY_FIRST_ARTIFACT_USER secret is required}"
: "${MAY_FIRST_PASSWORD:?MAY_FIRST_ARTIFACT_PASSWORD secret is required}"
: "${MAY_FIRST_ARTIFACT_DIR:?MAY_FIRST_ARTIFACT_DIR secret is required}"

label="${ARTIFACT_LABEL:-playwright}"
artifacts=()
[[ -d se-frontend/test-results ]] && artifacts+=(se-frontend/test-results)
[[ -d se-frontend/e2e-report ]] && artifacts+=(se-frontend/e2e-report)
if [[ "${#artifacts[@]}" -eq 0 ]]; then
  echo "No Playwright failure artifacts were produced."
  exit 0
fi

curl --fail --silent --show-error "$MAY_FIRST_AUTH_URL" \
  -X POST \
  --data-urlencode "user_name=$MAY_FIRST_USER" \
  --data-urlencode "user_pass=$MAY_FIRST_PASSWORD" \
  --data-urlencode 'action=grant'
sudo apt-get update -qq
sudo apt-get install --yes sshpass

export SSHPASS="$MAY_FIRST_PASSWORD"
remote_run_dir="${MAY_FIRST_ARTIFACT_DIR%/}/${GITHUB_RUN_ID}"
sshpass -e ssh -o StrictHostKeyChecking=no "$MAY_FIRST_USER@$MAY_FIRST_HOST" \
  "mkdir -p '$remote_run_dir'"
archive="e2e-playwright-${GITHUB_RUN_ID}-${label}.tar.gz"
tar -czf "$archive" "${artifacts[@]}"
sshpass -e scp -o StrictHostKeyChecking=no "$archive" \
  "$MAY_FIRST_USER@$MAY_FIRST_HOST:$remote_run_dir/$archive"
echo "Failure artifacts copied to May First run directory ${GITHUB_RUN_ID} (${label})."