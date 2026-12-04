#!/usr/bin/env node
/**
 * Guardrails for e2e-nightly.yml: prod invite limit only on invite-rate job; e2e uses manifest shards.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const WORKFLOW = path.join(ROOT, '.github/workflows/e2e-nightly.yml');

const errors = [];
const text = fs.readFileSync(WORKFLOW, 'utf8');

const jobs = text.split(/^  playwright-/m);
const e2eJob =
  jobs.find((chunk) => chunk.startsWith('e2e:')) ?? '';
const inviteRateJob =
  jobs.find((chunk) => chunk.startsWith('invite-rate-limit:')) ?? '';
const prJob =
  jobs.find((chunk) => chunk.startsWith('pr-subset:')) ?? '';

function assertNoProdInviteLimit(jobText, label) {
  if (/ORG_INVITE_EMAIL_RATE_LIMIT_MAX:\s*["']10["']/.test(jobText)) {
    errors.push(
      `${label}: must not set ORG_INVITE_EMAIL_RATE_LIMIT_MAX=10 — production limit is playwright-invite-rate-limit only.`
    );
  }
}

function assertManifestShardRun(jobText, label) {
  if (!/test:e2e:shard/.test(jobText)) {
    errors.push(
      `${label}: must run npm run test:e2e:shard (explicit manifest — not Playwright hash --shard).`
    );
  }
  if (/--shard=/.test(jobText)) {
    errors.push(
      `${label}: do not use Playwright --shard= in CI; rebalance via se-frontend/scripts/e2e-nightly-shard-manifest.mjs.`
    );
  }
}

assertNoProdInviteLimit(e2eJob, 'playwright-e2e');
assertNoProdInviteLimit(prJob, 'playwright-pr-subset');
assertManifestShardRun(e2eJob, 'playwright-e2e');

if (!/SE_E2E_INVITE_RATE_JOB:\s*["']1["']/.test(inviteRateJob)) {
  errors.push(
    'playwright-invite-rate-limit: must set SE_E2E_INVITE_RATE_JOB=1 so specs do not run on e2e shards.'
  );
}
if (!/ORG_INVITE_EMAIL_RATE_LIMIT_MAX:\s*["']10["']/.test(inviteRateJob)) {
  errors.push(
    'playwright-invite-rate-limit: must set ORG_INVITE_EMAIL_RATE_LIMIT_MAX=10.'
  );
}
if (!/test:e2e:invite-rate/.test(inviteRateJob)) {
  errors.push('playwright-invite-rate-limit: must run npm run test:e2e:invite-rate.');
}

if (!/SE_E2E_SHARD_TOTAL/.test(text)) {
  errors.push('workflow env must define SE_E2E_SHARD_TOTAL.');
}

if (/^\s*name:.*\$\{\{\s*env\./m.test(text)) {
  errors.push(
    'job name: must not use ${{ env.* }} — GitHub rejects env in job names; hardcode shard count next to matrix.shard.'
  );
}

if (errors.length === 0) {
  console.log('e2e-lint-nightly-workflow: OK');
  process.exit(0);
}

console.error('e2e-lint-nightly-workflow: FAILED\n');
for (const line of errors) console.error(`  - ${line}`);
process.exit(1);