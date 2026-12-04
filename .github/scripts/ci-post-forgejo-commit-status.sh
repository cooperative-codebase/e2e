#!/usr/bin/env bash
# Post one Forgejo commit status with curl retries on transient API limits (429, 5xx).
#
# Usage:
#   ci-post-forgejo-commit-status.sh <repo> <sha> <state> <context> <description> [target_url]
#
#   repo — GITHUB_REPOSITORY form (cooperative-codebase/se-frontend) or short name (se-frontend)
#   state — pending | success | failure | error
#
# Env (optional):
#   FORGEJO_E2E_TOKEN or CROSS_REPO_TOKEN or FORGEJO_STATUS_TOKEN — API token (required)
#   FORGEJO_API — default https://forgejo.cooperativecodebase.com/api/v1
#   FORGEJO_COMMIT_STATUS_RETRIES — default 8
#   FORGEJO_COMMIT_STATUS_RETRY_DELAY_SEC — default 15
#   FORGEJO_COMMIT_STATUS_RETRY_MAX_TIME_SEC — default 240
#
# Forgejo/nginx may return HTTP 429 under burst; --retry-all-errors retries 429.
# Intermediate curl: (22) lines in CI logs during backoff are expected.
set -euo pipefail

repo="${1:-${FORGEJO_COMMIT_STATUS_REPO:-${GITHUB_REPOSITORY:-}}}"
sha="${2:-${FORGEJO_COMMIT_STATUS_SHA:-}}"
state="${3:-${FORGEJO_COMMIT_STATUS_STATE:-}}"
context="${4:-${FORGEJO_COMMIT_STATUS_CONTEXT:-}}"
description="${5:-${FORGEJO_COMMIT_STATUS_DESCRIPTION:-}}"
target_url="${6:-${FORGEJO_COMMIT_STATUS_TARGET_URL:-}}"

: "${repo:?repo required (arg or FORGEJO_COMMIT_STATUS_REPO / GITHUB_REPOSITORY)}"
: "${sha:?sha required}"
: "${state:?state required}"
: "${context:?context required}"
: "${description:?description required}"

token="${FORGEJO_STATUS_TOKEN:-${CROSS_REPO_TOKEN:-${FORGEJO_E2E_TOKEN:-}}}"
: "${token:?FORGEJO_E2E_TOKEN, CROSS_REPO_TOKEN, or FORGEJO_STATUS_TOKEN is required}"

FORGEJO_API="${FORGEJO_API:-https://forgejo.cooperativecodebase.com/api/v1}"

if [[ "${repo}" != */* ]]; then
  repo="cooperative-codebase/${repo}"
fi

if ! [[ "${sha}" =~ ^[0-9a-fA-F]{40}$ ]]; then
  echo "::error title=Forgejo status::Invalid commit sha: ${sha}" >&2
  exit 1
fi

CURL_RETRIES="${FORGEJO_COMMIT_STATUS_RETRIES:-8}"
CURL_RETRY_DELAY="${FORGEJO_COMMIT_STATUS_RETRY_DELAY_SEC:-15}"
CURL_RETRY_MAX_TIME="${FORGEJO_COMMIT_STATUS_RETRY_MAX_TIME_SEC:-240}"

payload="$(
  if [ -n "${target_url}" ]; then
    jq -nc \
      --arg state "${state}" \
      --arg target_url "${target_url}" \
      --arg description "${description}" \
      --arg context "${context}" \
      '{state: $state, target_url: $target_url, description: $description, context: $context}'
  else
    jq -nc \
      --arg state "${state}" \
      --arg description "${description}" \
      --arg context "${context}" \
      '{state: $state, description: $description, context: $context}'
  fi
)"

echo "Posting Forgejo commit status ${context}=${state} on ${repo}@${sha}"

curl -fsS \
  --retry "${CURL_RETRIES}" \
  --retry-all-errors \
  --retry-delay "${CURL_RETRY_DELAY}" \
  --retry-max-time "${CURL_RETRY_MAX_TIME}" \
  -X POST \
  "${FORGEJO_API}/repos/${repo}/statuses/${sha}" \
  -H "Authorization: token ${token}" \
  -H "Content-Type: application/json" \
  -d "${payload}"