'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..');
const read = (name) => fs.readFileSync(path.join(root, name), 'utf8');
const main = read('lib/main.dart');
const secure = read('lib/secure_backend.dart');
const functions = read('functions/index.js');
const migration = read('scripts/backfill-safe-projections.js');

test('every Flutter callable wrapper has a matching deployed callable export', () => {
  const clientNames = new Set([...secure.matchAll(/_call\('([^']+)'/g)].map((m) => m[1]));
  const serverNames = new Set([...functions.matchAll(/exports\.([A-Za-z0-9_]+)\s*=\s*onCall/g)].map((m) => m[1]));
  assert.deepEqual([...clientNames].filter((name) => !serverNames.has(name)), []);
  assert.ok(serverNames.has('adminGetMatchSecret'));
});

test('Flutter source does not write wallet or protected statistics fields directly', () => {
  const protectedFields = ['depositBalance', 'winningBalance', 'systemBalance', 'totalBalance', 'totalWonCoins', 'totalMatches', 'totalWins', 'totalKills'];
  for (const field of protectedFields) {
    const directMapWrite = new RegExp(`[\\"']${field}[\\"']\\s*:`);
    assert.equal(directMapWrite.test(main), false, `Found direct client map write for ${field}`);
  }
});

test('new match creation and cloning do not write public room credentials', () => {
  assert.equal(main.includes("'roomId': 'TBD'"), false);
  assert.equal(main.includes("'roomPassword': 'TBD'"), false);
  assert.match(main, /adminSaveMatchSecrets/);
  assert.match(main, /SecureBackend\.instance\.adminGetMatchSecret\(match\.id\)/);
  assert.match(secure, /adminGetMatchSecret/);
});

test('player room credential UI uses the joined-match Firestore rule for secrets', () => {
  assert.match(main, /collection\(['"]match_secrets['"]\)\.doc\(widget\.matchId\)\.get\(\)/);
  assert.match(main, /MatchRoomCredentials\(matchId: match\.id/);
  assert.match(secure, /adminGetMatchSecret/);
});

test('profile creation is delegated to the trusted backend', () => {
  assert.match(main, /SecureBackend\.instance\.ensureProfile\(name: rawName/);
  assert.doesNotMatch(main, /collection\(['"]users['"]\)\.doc\(user\.uid\)\.set\(\{/);
});

test('player and admin money-moving actions are routed through trusted backend calls', () => {
  for (const method of [
    'joinMatch', 'submitDeposit', 'submitWithdrawal', 'adminReviewDeposit',
    'adminReviewWithdrawal', 'adminCancelMatch', 'adminSettleMatch', 'adminAdjustWallet'
  ]) {
    assert.equal(main.includes('SecureBackend.instance.' + method + '('), true, method + ' must be called from Flutter UI');
  }
  assert.doesNotMatch(main, /collection\(['"]deposit_requests['"]\)\.add\(/);
  assert.doesNotMatch(main, /collection\(['"]withdrawals['"]\)\.add\(/);
  assert.doesNotMatch(main, /collection\(['"]passbook['"]\)\.add\(/);
  assert.doesNotMatch(main, /collection\(['"]match_entries['"]\)\.add\(/);
});

test('wallet and settlement server endpoints preserve idempotent transaction markers', () => {
  for (const collection of [
    'wallet_operations', 'utr_claims', 'deposit_rate_limits',
    'withdrawal_rate_limits', 'operation_dedup', 'refund_operations',
    'result_settlements'
  ]) {
    assert.equal(functions.includes("collection('" + collection + "')"), true, collection + ' must be part of server transaction design');
  }
  assert.match(functions, /calculateWalletDebit/);
  assert.match(functions, /validateWalletDebitBreakdown/);
});

test('legacy public room secrets are removed only by explicit migration apply', () => {
  assert.match(migration, /const apply = process\.argv\.includes\('--apply'\)/);
  assert.match(migration, /roomId: admin\.firestore\.FieldValue\.delete\(\)/);
  assert.match(migration, /roomPassword: admin\.firestore\.FieldValue\.delete\(\)/);
  assert.match(migration, /collection\(['\"]match_secrets['\"]\)/);
  assert.match(migration, /if \(!secretSnap\.exists\)/);
  assert.match(migration, /tx\.create\(secretRef/);
  assert.doesNotMatch(main, /Room ID: \$\{match\.roomId\}/);
});

test('public slot and result screens use the safe roster projection', () => {
  assert.match(main, /collection\(['"]match_roster['"]\)/);
  assert.match(main, /sha256\.convert\(utf8\.encode/);
  assert.match(main, /e\['playerKey'\] == myPlayerKey/);
});
