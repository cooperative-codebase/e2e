#!/usr/bin/env bash
set -euo pipefail

ROOT="${GITHUB_WORKSPACE:-$(pwd)}"
cd "${ROOT}"

for dir in se-frontend se-backend se-integration-tests; do
  if [[ ! -d "${dir}" ]]; then
    echo "::error title=pack-partner-repos::Missing ${dir}/" >&2
    exit 1
  fi
done

tar \
  --exclude='se-frontend/node_modules' \
  --exclude='se-backend/.venv' \
  -czf e2e-partner-repos.tar.gz \
  se-frontend se-backend se-integration-tests

echo "Packed e2e-partner-repos.tar.gz ($(du -h e2e-partner-repos.tar.gz | awk '{ print $1 }'))"