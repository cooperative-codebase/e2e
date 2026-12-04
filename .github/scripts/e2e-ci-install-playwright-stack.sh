#!/usr/bin/env bash
set -euo pipefail
npm ci --prefix se-frontend --no-audit --no-fund
python3 -m pip install --user -r se-backend/requirements.txt
(
  cd se-backend
  poetry install --no-interaction
)
(
  cd se-frontend
  npx playwright install --with-deps chromium
)