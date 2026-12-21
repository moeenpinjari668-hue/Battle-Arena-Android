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
const workerOperations = read('cloudflare-worker/src/operations.js');
const workerIndex = read('cloudflare-worker/src/index.js');

test('every Flutter backend wrapper has a matching Cloudflare Worker route', () => {
  const clientNames = new Set([...secure.matchAll(/_call\('([^']+)'/g)].map((m) => m[1]));
  const routeBlock = workerOperations.match(/PROTECTED_OPERATION_PATHS\s*=\s*\[([\s\S]*?)\];/);
  assert.ok(routeBlock, 'Worker protected route registry must exist');
  const serverNames = new Set([...routeBlock[1].matchAll(/"\/v1\/([^"]+)"/g)].map((m) => m[1]));
  assert.match(workerIndex, /url\.pathname === "\/v1\/ensureProfile"/);
  serverNames.add('ensureProfile');
  assert.deepEqual([...clientNames].filter((name) => !serverNames.has(name)), []);
  for (const name of clientNames) {
    if (name === 'ensureProfile') continue;
    assert.match(workerOperations, new RegExp('case "/v1/' + name + '":'));
  }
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

test('player Firestore reads follow the migration security rules', () => {
  assert.match(main, /collection\('match_roster'\)\.where\('matchId', isEqualTo: widget\.match\.id\)/);
  assert.match(main, /where\('createdAt', isGreaterThanOrEqualTo: _accountCreatedAt\)/);
  assert.match(main, /_loadAccountCreatedAt\(user\.uid\)/);
});

test('Cloudflare push dispatcher quarantines ambiguous sends and only resumes safe READY pages', () => {
  const dispatcher = read('cloudflare-worker/src/push_dispatch.js');
  assert.match(dispatcher, /status === "PROCESSING"/);
  assert.match(dispatcher, /status: "FAILED_REVIEW"/);
  assert.match(dispatcher, /delivery may be partial/);
  assert.match(dispatcher, /job\.pageState === "READY"/);
  assert.doesNotMatch(dispatcher, /status === "FAILED_REVIEW"[\s\S]{0,300}status: "PENDING"/);
});

test('admin result search scans all results and leaderboard supports kills and coin earnings', () => {
  assert.match(main, /onSubmitted:\s*\(_\)\s*=>\s*_loadAllForFilters\(\)/);
  assert.match(main, /_buildFilterPill\('MOST KILLS'/);
  assert.match(main, /_buildFilterPill\('TOP EARNERS'/);
  assert.doesNotMatch(main, /orderBy\('totalWonCoins',\s*descending:\s*true\)/);
});


test('Duo BR and Clash Squad 2v2 use four slots and grouped slot rendering', () => {
  assert.ok(main.includes("Duo BR Full Map Tournament") && main.includes("totalSlots: 4"));
  assert.match(main, /_defaultSlotsForMode/);
  assert.match(main, /_usesTwoGroupSlotLayout/);
  assert.match(main, /GROUP A/);
  assert.match(main, /GROUP B/);
  assert.match(main, /_usesTwoGroupSlotLayout\(widget\.match\) && widget\.match\.totalSlots == 4/);
  assert.match(main, /slotNum <= 2 \? 'GROUP A' : 'GROUP B'/);
  assert.match(secure, /required int totalSlots/);
  assert.match(secure, /'totalSlots': totalSlots/);
});

test('all eight admin match modes receive their own default map and correct notification details', () => {
  for (const [mode, map] of [
    ['Solo Survival Bermuda', 'Bermuda Full Map'],
    ['Duo BR Full Map Tournament', 'Bermuda Full Map'],
    ['Lone Wolf 10₹ Tournament', 'Iron Cage'],
    ['CS 1v1 OneTap Tournament', 'CS Bermuda'],
    ['Clash Squad 1v1 Tournament', 'CS Iron Cage'],
    ['LW Headshot Tournament', 'Iron Cage'],
    ['Clash Squad 2v2 Tournament', 'CS Bermuda'],
    ['Free Match', 'Bermuda Full Map'],
  ]) {
    assert.ok(main.includes("_defaultMapForMode"));
    assert.ok(main.includes(map), 'Missing default map ' + map + ' for ' + mode);
  }
  assert.match(main, /if \(val != null\) _createMapCtrl\.text = _defaultMapForMode\(val\)/);
  assert.match(main, /map: _createMapCtrl\.text\.trim\(\)\.isEmpty \? _defaultMapForMode\(_selectedCreateMode!\)/);
  assert.match(functions, /REGISTRATION IS NOW OPEN!/);
  assert.match(functions, /🎮 \$\{match\.mode/);
  assert.match(functions, /🗺️ \$\{match\.map/);
  assert.doesNotMatch(functions, /const body = `🔥 NEW MATCH AVAILABLE!/);
  assert.match(workerOperations, /REGISTRATION IS NOW OPEN!/);
  assert.match(workerOperations, /🎮 " \+ payload\.mode/);
  assert.match(workerOperations, /🗺️ " \+ payload\.map/);
});

test('LW Headshot resulted matches exclude CS 1v1 OneTap even when banners are shared', () => {
  assert.match(main, /final isCsOneTap = matchMode\.contains\('cs1v1'\)/);
  assert.match(main, /if \(selected == _normalizeModeKey\('LW Headshot Tournament'\)\) \{[\s\S]*?if \(isCsOneTap\) return false;/);
  assert.match(main, /matchMode == 'lwheadshot'/);
  assert.doesNotMatch(main, /if \(match\.banner == mode\.banner/);
  assert.doesNotMatch(main, /'LW Headshot Tournament': \['lwheadshot', 'headshot'\]/);
});

test('admin leaderboard backfill continues across every worker page', () => {
  assert.ok(main.includes("result['hasMore'] != true"));
  assert.ok(main.includes('for (var page = 0; page < 25; page++)'));
  assert.match(read('cloudflare-worker/src/operations.js'), /leaderboard_backfill_v2/);
});


test('public match roster never exposes player UID or game UID in settlement writes', () => {
  const worker = read('cloudflare-worker/src/operations.js');
  const rosterWrites = worker.split('setMerge(db, "match_roster"').slice(1).map((part) => part.slice(0, part.indexOf('}));') + 4));
  assert.ok(rosterWrites.length >= 2, 'Both settlement and legacy repair roster writes must be checked.');
  for (const write of rosterWrites) {
    assert.ok(!write.includes('userId:'), 'Public roster must not contain userId.');
    assert.ok(!write.includes('gameUid:'), 'Public roster must not contain gameUid.');
  }
});


test('four-slot Duo BR and Clash Squad matches queue low-slot notifications', () => {
  const worker = read('cloudflare-worker/src/operations.js');
  assert.match(worker, /capacity === 4 \? \[2, 1\]/);
});


test('referral UI never displays or shares a fabricated fallback code', () => {
  assert.doesNotMatch(main, /String referralCode = 'ARENA2026'/);
  assert.match(main, /final hasReferralCode = referralCode\.isNotEmpty/);
  assert.match(main, /onPressed: hasReferralCode \?/);
});

test('legacy profile ensureProfile repairs missing referral-code mappings idempotently', () => {
  const profile = read('cloudflare-worker/src/profile.js');
  assert.match(profile, /stored\.myReferralCode/);
  assert.match(profile, /db\.createWrite\("referral_codes", repairedCode/);
  assert.match(profile, /referralCodeRepaired/);
  assert.match(profile, /candidateSnap\.data\.uid === uid/);
});


test('Worker enforces exactly four slots for Duo BR and Clash Squad 2v2 at match creation', () => {
  const worker = read('cloudflare-worker/src/operations.js');
  assert.match(worker, /function requiresFourGroupedSlots/);
  assert.match(worker, /groupedMode \? 4 : 48/);
  assert.match(worker, /groupedMode && totalSlots !== 4/);
});


test('admin referral bonus totals exclude pending and rejected claims', () => {
  assert.ok(main.includes("claims.where((d)=>(d['status']??'').toString().toUpperCase()=='REWARDED')"));
});


test('deposit screenshot gallery export detects and accepts common image formats', () => {
  assert.match(main, /imageBytes\.length >= 8/);
  assert.match(main, /imageBytes\.length >= 12/);
  const native = read('android/app/src/main/kotlin/com/battlearena/app/MainActivity.kt');
  for (const mime of ['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif', 'image/avif']) {
    assert.ok(native.includes(mime));
  }
});


test('Battle Arena release version is 1.0.6 and the release workflow uses the same tag', () => {
  assert.match(read('pubspec.yaml'), /^version: 1\.0\.6\+12$/m);
  const workflow = read('.github/workflows/build-apk.yml');
  assert.match(workflow, /Battle Arena v1\.0\.6 APK/);
  assert.match(workflow, /tag_name: v1\.0\.6/);
  assert.match(workflow, /name: Battle Arena v1\.0\.6/);
});

test('referral statistics always retain all three metric cards and allow authenticated admin reads', () => {
  assert.match(main, /_buildReferralMetric\('TOTAL REFERRALS'/);
  assert.match(main, /_buildReferralMetric\("TODAY'S REFERRALS"/);
  assert.match(main, /_buildReferralMetric\('COINS EARNED'/);
  assert.doesNotMatch(main, /if \(stats\.hasError\) \{[\s\S]{0,220}Referral statistics are temporarily unavailable/);
  const statsBlock = workerOperations.slice(workerOperations.indexOf('async function getReferralStats'), workerOperations.indexOf('async function submitDeposit'));
  assert.match(statsBlock, /claims\?\.sub !== uid/);
  assert.doesNotMatch(statsBlock, /player\(claims\)/);
});

test('latest successful match IGN and Game UID are prefilled per signed-in account and remain editable', () => {
  assert.match(main, /battle_arena_last_ign_\$\{user\.uid\}/);
  assert.match(main, /battle_arena_last_game_uid_\$\{user\.uid\}/);
  assert.match(main, /TextEditingController\(text: prefs\.getString\(ignKey\)/);
  assert.match(main, /TextEditingController\(text: prefs\.getString\(uidKey\)/);
  assert.match(main, /await prefs\.setString\(ignKey, ign\)/);
  assert.match(main, /await prefs\.setString\(uidKey, uidVal\)/);
});
