#!/usr/bin/env bash
set -euo pipefail

ROOT="${GITHUB_WORKSPACE:-$(pwd)}"
FE="${ROOT}/se-frontend"
BE="${ROOT}/se-backend"

need_npm_ci=1
if [[ -d "${FE}/node_modules/@playwright/test" ]] \
  && [[ -d "${FE}/node_modules/vite" ]] \
  && [[ ! "${FE}/package-lock.json" -nt "${FE}/node_modules" ]]; then
  need_npm_ci=0
  echo "::notice title=e2e-ci-install::node_modules cache hit — skipping npm ci"
fi

if [[ "${need_npm_ci}" -eq 1 ]]; then
  echo "e2e-ci-install: npm ci (se-frontend)…"
  npm ci --prefix se-frontend --no-audit --no-fund
fi

need_poetry=1
if [[ -x "${BE}/.venv/bin/python" ]] \
  && "${BE}/.venv/bin/python" -c "import django" >/dev/null 2>&1; then
  need_poetry=0
  echo "::notice title=e2e-ci-install::Poetry .venv cache hit — skipping poetry install"
fi

if [[ "${need_poetry}" -eq 1 ]]; then
  echo "e2e-ci-install: pip requirements (se-backend)…"
  python3 -m pip install --user -r se-backend/requirements.txt
  echo "e2e-ci-install: poetry install (se-backend)…"
  (
    cd se-backend
    poetry config virtualenvs.in-project true --local
    poetry install --no-interaction
  )
fi

if compgen -G "${HOME}/.cache/ms-playwright/chromium-*" >/dev/null 2>&1 \
  && [[ "${E2E_STACK_CACHE_HIT:-}" == "true" ]]; then
  echo "::notice title=Playwright::Stack cache hit + browsers present — skipping install"
else
  echo "e2e-ci-install: Playwright Chromium…"
  (
    cd se-frontend
    if compgen -G "${HOME}/.cache/ms-playwright/chromium-*" >/dev/null 2>&1; then
      echo "::notice title=Playwright::Browser cache present — chromium only (skip apt --with-deps)"
      npx playwright install chromium
    else
      echo "::notice title=Playwright::Cold install — chromium + apt deps (~3–8 min on GitHub)"
      npx playwright install --with-deps chromium
    fi
  )
fi
echo "e2e-ci-install: done"