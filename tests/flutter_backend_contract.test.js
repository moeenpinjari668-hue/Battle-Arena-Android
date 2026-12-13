'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..');
const read = (name) => fs.readFileSync(path.join(root, name), 'utf8');
const main = read('lib/main.dart');
const secure = read('lib/secure_backend.dart');
const operations = read('cloudflare-worker/src/operations.js');

test('every protected Flutter wrapper maps to a Cloudflare Worker operation', () => {
  const clientNames = new Set([...secure.matchAll(/_call\\('([^']+)'/g)].map((m) => m[1]));
  assert.ok([...clientNames].every((name) => operations.includes('/v1/' + name)));
  assert.equal(secure.includes('cloud_functions'), false);
  assert.ok(secure.includes('v1/$name'));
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
  assert.match(main, /final cloneData = Map<String, dynamic>\.from\(d\)/);
  assert.match(main, /cloneData[\s\S]*?remove\('roomId'\)[\s\S]*?remove\('roomPassword'\)/);
});

test('new match creation stores a validated future scheduledAt timestamp', () => {
  assert.match(main, /final parsedSchedule = _parseMatchTime\(matchTimeText\)/);
  assert.match(main, /'scheduledAt': Timestamp\.fromDate\(parsedSchedule\)/);
  assert.match(main, /if \(parsedSchedule == null \|\| !parsedSchedule\.isAfter\(DateTime\.now\(\)\)\)/);
});

test('notifications query and Firestore rule allow signed-in global announcements', () => {
  const rules = read('firestore.rules');
  assert.match(main, /where\('userId', whereIn: \[user\.uid, 'ALL'\]\)/);
  assert.match(rules, /resource\.data\.userId == 'ALL'/);
  assert.doesNotMatch(rules, /resource\.data\.createdAt >= profile\(request\.auth\.uid\)\.createdAt/);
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
  assert.match(main, /collection\(['"]trusted_leaderboard['"]\)/);
  assert.doesNotMatch(main, /collection\(['"]leaderboard['"]\)/);
  assert.match(main, /collection\(['"]match_roster['"]\)/);
  assert.doesNotMatch(main, /collection\(['"]users['"]\)\.where\(['"]isAdmin['"]|collection\(['"]match_entries['"]\)\.where\(['"]matchId['"],\s*isEqualTo:\s*match\.id\)\.snapshots\(\)/);
});
