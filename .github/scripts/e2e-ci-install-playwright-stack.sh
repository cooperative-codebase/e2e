#!/usr/bin/env bash
set -euo pipefail

echo "e2e-ci-install: npm ci (se-frontend)…"
npm ci --prefix se-frontend --no-audit --no-fund

echo "e2e-ci-install: pip requirements (se-backend)…"
python3 -m pip install --user -r se-backend/requirements.txt

echo "e2e-ci-install: poetry install (se-backend)…"
(
  cd se-backend
  poetry config virtualenvs.in-project true --local
  poetry install --no-interaction
)

echo "e2e-ci-install: Playwright Chromium…"
(
  cd se-frontend
  if compgen -G "${HOME}/.cache/ms-playwright/chromium-*" >/dev/null 2>&1; then
    echo "::notice title=Playwright::Browser cache present — chromium only (skip apt --with-deps)"
    npx playwright install chromium
  else
    echo "::notice title=Playwright::Cold install — chromium + apt deps (~3–8 min on GitHub; not stalled)"
    npx playwright install --with-deps chromium
  fi
)
echo "e2e-ci-install: done"