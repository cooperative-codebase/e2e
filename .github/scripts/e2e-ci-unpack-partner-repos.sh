#!/usr/bin/env bash
set -euo pipefail

ROOT="${GITHUB_WORKSPACE:-$(pwd)}"
cd "${ROOT}"

archive="e2e-partner-repos.tar.gz"
if [[ ! -f "${archive}" ]]; then
  echo "::error title=unpack-partner-repos::${archive} not found (download artifact first)" >&2
  exit 1
fi

tar -xzf "${archive}"

for dir in se-frontend se-backend se-integration-tests; do
  if [[ ! -d "${dir}" ]]; then
    echo "::error title=unpack-partner-repos::Archive did not contain ${dir}/" >&2
    exit 1
  fi
done

echo "Unpacked partner repos from ${archive}"