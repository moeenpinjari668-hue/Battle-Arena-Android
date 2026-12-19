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

test('every Flutter callable wrapper has a matching deployed callable export', () => {
  const clientNames = new Set([...secure.matchAll(/_call\('([^']+)'/g)].map((m) => m[1]));
  const serverNames = new Set([...functions.matchAll(/exports\.([A-Za-z0-9_]+)\s*=\s*onCall/g)].map((m) => m[1]));
  assert.deepEqual([...clientNames].filter((name) => !serverNames.has(name)), []);
  assert.ok(clientNames.has('adminGetMatchSecret'));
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
  assert.match(main, /adminGetMatchSecret/);
});

test('player room credential UI uses callable result rather than direct match-secret document reads', () => {
  assert.match(main, /SecureBackend\.instance\.getMatchSecret\(currentMatch\.id\)/);
  assert.doesNotMatch(main, /collection\(['"]match_secrets['"]\)/);
});


test('player money and match-entry flows call trusted backend functions', () => {
  assert.match(main, /SecureBackend\.instance\.joinMatch\(/);
  assert.match(main, /SecureBackend\.instance\.submitDeposit\(/);
  assert.match(main, /SecureBackend\.instance\.submitWithdrawal\(/);
  assert.match(main, /SecureBackend\.instance\.adminReviewDeposit\(/);
  assert.match(main, /SecureBackend\.instance\.adminReviewWithdrawal\(/);
  assert.match(main, /SecureBackend\.instance\.adminSettleMatch\(/);
  assert.match(main, /SecureBackend\.instance\.adminAdjustWallet\(/);
});

test('player-facing leaderboard and match history use safe projections', () => {
  assert.match(main, /collection\(['"]leaderboard['"]\)/);
  assert.match(main, /collection\(['"]match_roster['"]\)/);
  assert.doesNotMatch(main, /collection\(['"]users['"]\)\.where\(['"]isAdmin['"]|collection\(['"]match_entries['"]\)\.where\(['"]matchId['"],\s*isEqualTo:\s*match\.id\)\.snapshots\(\)/);
});

test('admin announcements use an authenticated callable and never write push jobs from Flutter', () => {
  assert.match(secure, /_call\('adminPublishAnnouncement'/);
  assert.match(secure, /_call\('adminNotifyMatchPlayers'/);
  assert.match(functions, /exports\.adminPublishAnnouncement\s*=\s*onCall/);
  assert.match(functions, /exports\.adminNotifyMatchPlayers\s*=\s*onCall/);
  assert.match(functions, /const adminUid = requireAdmin\(request\)/);
  assert.match(functions, /category: 'SYSTEM'/);
  assert.match(main, /SecureBackend\.instance\.adminPublishAnnouncement\(/);
  assert.match(main, /SecureBackend\.instance\.adminNotifyMatchPlayers\(/);
  assert.doesNotMatch(main, /collection\(['"]push_notifications['"]\)\.(?:doc|add)\(/);
});

test('stale push claims are flagged for review and are never blindly retried', () => {
  const dispatcher = read('.github/workflows/send-match-notifications.yml');
  assert.match(dispatcher, /where\('status', '==', 'PROCESSING'\)/);
  assert.match(dispatcher, /status: 'FAILED_REVIEW'/);
  assert.match(dispatcher, /delivery outcome may be partial/);
});

test('admin result search scans all results and leaderboard supports kills and coin earnings', () => {
  assert.match(main, /onSubmitted:\s*\(_\)\s*=>\s*_loadAllForFilters\(\)/);
  assert.match(main, /_buildFilterPill\('MOST KILLS'/);
  assert.match(main, /_buildFilterPill\('TOP EARNERS'/);
  assert.doesNotMatch(main, /orderBy\('totalWonCoins',\s*descending:\s*true\)/);
});
