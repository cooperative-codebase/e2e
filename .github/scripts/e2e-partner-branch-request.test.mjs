/**
 * Regression: empty partner input must use E2E workflow branch, not another repo's explicit branch.
 * Mirrors partner_branch_request + default_partner_branch in e2e-ci-clone-forgejo-partners.sh.
 */
import assert from 'node:assert/strict';
import { test } from 'node:test';

function partnerBranchRequest(input, defaultPartnerBranch) {
  if (input) return input;
  return defaultPartnerBranch || 'main';
}

test('empty frontend uses E2E branch when backend is explicit', () => {
  assert.equal(
    partnerBranchRequest('', 'feat/e2e-suite-rename-shards'),
    'feat/e2e-suite-rename-shards'
  );
  assert.equal(
    partnerBranchRequest('fix/e2e-invite-rate-limit-reset', 'feat/e2e-suite-rename-shards'),
    'fix/e2e-invite-rate-limit-reset'
  );
});

test('schedule merge pr-subset default is main', () => {
  assert.equal(partnerBranchRequest('', 'main'), 'main');
});

console.log('e2e-partner-branch-request.test.mjs: ok');