#!/usr/bin/env node
/**
 * Guardrails for e2e-nightly.yml: prod invite limit only on slow job; smoke uses shards.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const WORKFLOW = path.join(ROOT, '.github/workflows/e2e-nightly.yml');

const errors = [];
const text = fs.readFileSync(WORKFLOW, 'utf8');

const smokeBlock = text.split('playwright-slow-invite-rate:')[0] ?? '';
if (
  /ORG_INVITE_EMAIL_RATE_LIMIT_MAX:\s*["']10["']/.test(smokeBlock) &&
  !/playwright-slow-invite-rate/.test(smokeBlock)
) {
  // slow block not split yet — whole file check below
}

const jobs = text.split(/^  playwright-/m);
const smokeJob =
  jobs.find((chunk) => chunk.startsWith('smoke:')) ?? '';
const slowJob =
  jobs.find((chunk) => chunk.startsWith('slow-invite-rate:')) ?? '';
const prJob =
  jobs.find((chunk) => chunk.startsWith('pr-subset:')) ?? '';

function assertNoProdInviteLimit(jobText, label) {
  if (/ORG_INVITE_EMAIL_RATE_LIMIT_MAX:\s*["']10["']/.test(jobText)) {
    errors.push(
      `${label}: must not set ORG_INVITE_EMAIL_RATE_LIMIT_MAX=10 — production limit is playwright-slow-invite-rate only.`
    );
  }
}

function assertShardRun(jobText, label) {
  if (!/test:e2e:smoke/.test(jobText) || !/--shard=/.test(jobText)) {
    errors.push(
      `${label}: nightly smoke must run npm run test:e2e:smoke with --shard=i/N.`
    );
  }
}

assertNoProdInviteLimit(smokeJob, 'playwright-smoke');
assertNoProdInviteLimit(prJob, 'playwright-pr-subset');
assertShardRun(smokeJob, 'playwright-smoke');

if (!/SE_E2E_SLOW_JOB:\s*["']1["']/.test(slowJob)) {
  errors.push(
    'playwright-slow-invite-rate: must set SE_E2E_SLOW_JOB=1 so specs do not run on smoke shards.'
  );
}
if (!/ORG_INVITE_EMAIL_RATE_LIMIT_MAX:\s*["']10["']/.test(slowJob)) {
  errors.push(
    'playwright-slow-invite-rate: must set ORG_INVITE_EMAIL_RATE_LIMIT_MAX=10.'
  );
}
if (!/test:e2e:slow/.test(slowJob)) {
  errors.push('playwright-slow-invite-rate: must run npm run test:e2e:slow.');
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