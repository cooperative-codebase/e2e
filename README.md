# Cooperative Codebase — offloaded CI (GitHub Actions)

This public repository runs selected workloads on GitHub-hosted runners. Application
source and bot credentials stay on Forgejo; repositories are cloned at workflow runtime
through GitHub secrets. Workflow logs intentionally avoid echoing Renovate or test output;
public status is summarized in `run-log.md` and `renovate-run-log.md`.

## Scope

**CI workflows only** (GitHub Actions): Playwright E2E, Renovate maintain/land helpers, and related automation. **Application source** lives on **Forgejo** (`se-frontend`, `se-backend`, etc.). You do **not** need all marketplace repos cloned to change a workflow in this repo.

## Issues

- **GitHub:** [cooperative-codebase/e2e issues](https://github.com/cooperative-codebase/e2e/issues)
- **Security:** [SECURITY.md](SECURITY.md) (email for sensitive reports)
- **Application bugs:** file in the relevant Forgejo repository, not here.

## Architecture

- Marketplace system map on Forgejo: [MARKETPLACE_SYSTEM.md](https://forgejo.cooperativecodebase.com/cooperative-codebase/se-backend/src/branch/main/docs/marketplace/MARKETPLACE_SYSTEM.md)
- Frontend E2E specs: [se-frontend `e2e/`](https://forgejo.cooperativecodebase.com/cooperative-codebase/se-frontend/src/branch/main/e2e/)

## Open source

| Resource | |
|----------|--|
| [Contributing](CONTRIBUTING.md) | Contribution process |
| [Code of conduct](CODE_OF_CONDUCT.md) | Community expectations |
| [Security](SECURITY.md) | Private vulnerability reports |
| [License](LICENSE) | AGPL-3.0-only |
| [Trademarks](TRADEMARK.md) | Brand policy |

## Playwright E2E (`e2e-nightly.yml`)

The Playwright job uses `ubuntu-24.04` so `actions/setup-python` can install the
exact version in `se-backend/.python-version`. Python 3.13.5 has an Ubuntu 24.04
build, but no Ubuntu 26.04 build. Before upgrading the runner image, check that
the backend's pinned Python version is available for it in the
[setup-python version manifest](https://github.com/actions/python-versions/blob/main/versions-manifest.json).

Nightly and merge-triggered Playwright E2E for `se-frontend` run as a **matrix** of
`playwright-stack-prep` clones Forgejo partners once, installs deps, warms `actions/cache`,
and uploads a source-only partner tarball. Shard and invite-rate jobs download that artifact
(skipping re-clone) and restore the same cache key. Then `playwright-e2e`
shards (`SE_E2E_SHARD_TOTAL`, default **4**; file lists in
`se-frontend/scripts/e2e-nightly-shard-manifest.mjs`) plus a parallel
`playwright-invite-rate-limit` job (`e2e/invite-rate/`, production invite limit). PR subset stays a
single job. See `se-frontend/docs/testing/E2E_PLAYWRIGHT_IMPLEMENTATION_DECISIONS.md` § Parallel CI shards and § SQLite + threaded runserver.

The test stack enables
guest checkout with `SE_E2E_GUEST_CHECKOUT=1` before public rollout. This does not change
production or Early Access flags. Guest confirmation/recovery cases are independent, CI
fails on missing guest/Stripe configuration, and a test that passes only on retry still
fails the run (`failOnFlakyTests`).

After the full enabled nightly suite, a fresh guest-disabled build verifies the signed-out
checkout gate. Both runs must pass.

For a manual dispatch, the selected E2E workflow branch is also requested from
`se-frontend`, `se-backend`, and `se-integration-tests`. Each repository falls back
independently to `main` when that branch does not exist. Scheduled and merge-triggered runs
use `main` unless an explicit override is supplied.

E2E requires `DEMO_SEED_PASSWORD`, `STRIPE_TEST_WEBHOOK_SECRET`, Forgejo clone, Stripe,
and May First artifact secrets. See Forgejo `infrastructure/forgejo/ORG_ACTIONS_SECRETS.md`.

**PR subset (`run_kind: pr-subset`):** Forgejo PR dispatches pass the PR `head_ref` on all three
branch inputs plus `source_pull_number` for per-PR GitHub Actions concurrency (parallel PR gates;
re-push on the same PR cancels only that PR's in-flight run). `e2e-nightly.yml` resolves the
polyrepo feature branch (first non-`main` among inputs) and clones each Forgejo repo on that
branch when it exists, else `main`. Runs `npm run test:e2e:pr-gate` (fixed browse/auth/auth-redirects/checkout specs plus any `e2e/**/*.spec.ts` files changed on the PR, passed as `pr_touched_e2e_specs`). Posts final commit status `e2e-playwright` on the PR head via Forgejo
API when the job finishes (skipped when the run was cancelled as superseded; does not append
`run-log.md`).

Failed runs rely on **GitHub Actions notifications** (watch the `e2e` repo). Failure
Playwright traces still copy to the May First artifact path on job failure (see workflow
`Copy failure artifacts` steps).

## Renovate batch land (`renovate-land.yml`)

Polls open **renovate-bot** PRs on Forgejo, merges when CI is green (same scripts as
`infrastructure` on May First formerly). Safety cron **45 2,8,14,20 UTC**; re-dispatches
via GitHub API when CI is pending. **`RENOVATE_TOKEN`** (merge + API). Blocked land / dispatch failures email via Proton SMTP
(`RENOVATE_LAND_SMTP_USER`, `RENOVATE_LAND_SMTP_PASSWORD` on GitHub — see Forgejo `ORG_ACTIONS_SECRETS.md`).

## Renovate maintain (`renovate-maintain.yml`)

Dependency maintenance for the four marketplace repositories using Renovate OSS config from
Forgejo `infrastructure` (`renovate/self-hosted-*.cjs`). Scheduled at **01:30, 07:30, 13:30,
19:30 UTC** (`updates` mode). Manual dispatch defaults to **preview**.

Uses `ubuntu-24.04` (same as E2E) so Renovate is not subject to May First **~1 GB** forever-job limits
(site **391805** OOM). Clones `infrastructure` with **`RENOVATE_TOKEN`** (same Forgejo
**renovate-bot** PAT as the updater). Optional: `RENOVATE_GITHUB_COM_TOKEN` for github.com
release metadata.

## License

[GNU Affero General Public License v3.0](LICENSE) (`AGPL-3.0-only`). Copyright (c) 2026 Cooperative Codebase, LLC.