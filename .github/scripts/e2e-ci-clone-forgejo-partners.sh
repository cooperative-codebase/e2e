#!/usr/bin/env bash
# Clone se-frontend, se-backend, se-integration-tests for GitHub E2E jobs.
set -euo pipefail

: "${FORGEJO_E2E_TOKEN:?FORGEJO_E2E_TOKEN is required}"
: "${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}"

cd "${GITHUB_WORKSPACE}"

repo_url() {
  local repo="$1"
  printf 'https://oauth2:%s@forgejo.cooperativecodebase.com/cooperative-codebase/%s.git' \
    "${FORGEJO_E2E_TOKEN}" "${repo}"
}

resolve_branch() {
  local repo="$1" requested="$2" url status
  if [[ -z "${requested}" || "${requested}" == "main" ]]; then
    printf 'main\n'
    return
  fi
  url="$(repo_url "${repo}")"
  set +e
  git -c credential.helper= ls-remote --exit-code --heads \
    "${url}" "refs/heads/${requested}" >/dev/null 2>&1
  status=$?
  set -e
  case "${status}" in
    0) printf '%s\n' "${requested}" ;;
    2)
      echo "::notice title=Partner branch lookup::Branch ${requested} not found on ${repo}; using main." >&2
      printf 'main\n'
      ;;
    *)
      echo "::error title=Partner branch lookup::Could not resolve ${repo}/${requested}; git ls-remote exited ${status}." >&2
      return "${status}"
      ;;
  esac
}

resolve_head_sha() {
  local repo="$1" ref="$2" url sha
  url="$(repo_url "${repo}")"
  sha="$(git -c credential.helper= ls-remote "${url}" "refs/heads/${ref}" | awk 'NR==1 { print $1; exit }')"
  if [[ -z "${sha}" ]]; then
    echo "::error title=Partner branch lookup::No commit for ${repo}/${ref}." >&2
    return 1
  fi
  printf '%s\n' "${sha}"
}

E2E_WORKFLOW_BRANCH="${E2E_WORKFLOW_BRANCH:-}"
RUN_KIND="${RUN_KIND:-}"
FRONTEND_BRANCH_INPUT="${FRONTEND_BRANCH_INPUT:-}"
BACKEND_BRANCH_INPUT="${BACKEND_BRANCH_INPUT:-}"
INTEGRATION_TESTS_BRANCH_INPUT="${INTEGRATION_TESTS_BRANCH_INPUT:-}"

default_partner_branch="${E2E_WORKFLOW_BRANCH}"
if [[ "${GITHUB_EVENT_NAME}" == "schedule" || "${RUN_KIND}" == "merge" || "${RUN_KIND}" == "pr-subset" ]]; then
  default_partner_branch="main"
fi

pick_feature_branch() {
  local candidate
  for candidate in "${INTEGRATION_TESTS_BRANCH_INPUT}" "${FRONTEND_BRANCH_INPUT}" "${BACKEND_BRANCH_INPUT}"; do
    if [[ -n "${candidate}" && "${candidate}" != "main" ]]; then
      printf '%s\n' "${candidate}"
      return
    fi
  done
  printf '\n'
}

feature_branch="$(pick_feature_branch)"
if [[ -z "${feature_branch}" ]]; then
  feature_branch="${default_partner_branch}"
fi

partner_branch_request() {
  local input="$1"
  if [[ -z "${input}" || "${input}" == "main" ]]; then
    printf '%s\n' "${feature_branch}"
  else
    printf '%s\n' "${input}"
  fi
}

requested_frontend="$(partner_branch_request "${FRONTEND_BRANCH_INPUT}")"
requested_backend="$(partner_branch_request "${BACKEND_BRANCH_INPUT}")"
requested_integration="$(partner_branch_request "${INTEGRATION_TESTS_BRANCH_INPUT}")"

echo "Polyrepo feature branch for partner resolve: ${feature_branch}"
frontend_ref="$(resolve_branch se-frontend "${requested_frontend}")"
backend_ref="$(resolve_branch se-backend "${requested_backend}")"
integration_ref="$(resolve_branch se-integration-tests "${requested_integration}")"
frontend_sha="$(resolve_head_sha se-frontend "${frontend_ref}")"
backend_sha="$(resolve_head_sha se-backend "${backend_ref}")"
integration_sha="$(resolve_head_sha se-integration-tests "${integration_ref}")"

echo "Resolved Forgejo partner refs (branch @ commit):"
echo "  se-frontend: ${frontend_ref} @ ${frontend_sha}"
echo "  se-backend: ${backend_ref} @ ${backend_sha}"
echo "  se-integration-tests: ${integration_ref} @ ${integration_sha}"

clone_repo() {
  local repo="$1" ref="$2"
  git -c credential.helper= clone --depth 1 --branch "${ref}" \
    "$(repo_url "${repo}")" \
    "${repo}"
}

clone_repo se-frontend "${frontend_ref}"
clone_repo se-backend "${backend_ref}"
clone_repo se-integration-tests "${integration_ref}"