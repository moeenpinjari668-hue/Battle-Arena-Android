'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { before, after, beforeEach, test } = require('node:test');
const assert = require('node:assert/strict');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, setDoc, updateDoc, collection, getDocs, query, where, limit,
  Timestamp,
} = require('firebase/firestore');

const projectId = 'demo-battle-arena-rules';
let env;
const now = Date.now();
const createdAt = Timestamp.fromMillis(now - 60_000);

before(async () => {
  env = await initializeTestEnvironment({
    projectId,
    firestore: { rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8') },
  });
});

after(async () => { await env.cleanup(); });

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'users/alice'), { uid: 'alice', name: 'Alice', username: 'ALICE', phone: '1234567890', role: 'player', isAdmin: false, isBlocked: false, createdAt, depositBalance: 20, winningBalance: 5, systemBalance: 0, totalBalance: 25 });
    await setDoc(doc(db, 'users/bob'), { uid: 'bob', name: 'Bob', username: 'BOB', phone: '1234567891', role: 'player', isAdmin: false, isBlocked: false, createdAt, depositBalance: 10, winningBalance: 0, systemBalance: 0, totalBalance: 10 });
    await setDoc(doc(db, 'matches/m1'), { title: 'Match 1', status: 'UPCOMING', scheduledAt: Timestamp.fromMillis(now) });
    await setDoc(doc(db, 'match_entries/m1__user_alice'), { matchId: 'm1', userId: 'alice', slot: 1 });
    await setDoc(doc(db, 'match_entries/m1__slot_1'), { matchId: 'm1', userId: 'alice', slot: 1 });
    await setDoc(doc(db, 'match_entries/m1__slot_2'), { matchId: 'm1', userId: 'bob', slot: 2 });
    await setDoc(doc(db, 'match_roster/m1__key-alice'), { matchId: 'm1', playerKey: 'key-alice', displayName: 'Alice', ign: 'AliceFF', slot: 1, result: 'PENDING', kills: 0, rank: 0, prizeWon: 0 });
    await setDoc(doc(db, 'leaderboard/hashed-alice'), { displayName: 'Alice', totalKills: 10, totalWonCoins: 50 });
    await setDoc(doc(db, 'trusted_leaderboard/hashed-alice'), { userId: 'alice', displayName: 'Alice', totalKills: 8, totalWonCoins: 40, totalWins: 2 });
    await setDoc(doc(db, 'trusted_leaderboard_settlements/m1-alice'), { matchId: 'm1', userId: 'alice', status: 'BACKFILLED' });
    await setDoc(doc(db, 'match_secrets/m1'), { matchId: 'm1', roomId: '123456', roomPassword: 'secret' });
    await setDoc(doc(db, 'notifications/old-global'), { userId: 'ALL', title: 'Old', createdAt: Timestamp.fromMillis(now - 120_000) });
    await setDoc(doc(db, 'notifications/new-global'), { userId: 'ALL', title: 'New', createdAt: Timestamp.fromMillis(now - 1_000) });
    await setDoc(doc(db, 'notifications/alice-private'), { userId: 'alice', title: 'Private', createdAt: Timestamp.fromMillis(now - 120_000) });
    await setDoc(doc(db, 'passbook/p-alice'), { userId: 'alice', amount: 5 });
    await setDoc(doc(db, 'passbook/p-bob'), { userId: 'bob', amount: 5 });
    await setDoc(doc(db, 'deposit_requests/d-alice'), { userId: 'alice', amount: 20, status: 'PENDING' });
    await setDoc(doc(db, 'referral_claims/alice-claim'), { referrerUid: 'alice', referredUid: 'bob', bonus: 5, code: 'ALICE-123', createdAt });
  });
});

test('owner can read own profile but another player cannot; users list is admin-only', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  const bob = env.authenticatedContext('bob').firestore();
  const admin = env.authenticatedContext('root', { admin: true }).firestore();
  await assertSucceeds(getDoc(doc(alice, 'users/alice')));
  await assertFails(getDoc(doc(alice, 'users/bob')));
  await assertFails(getDocs(collection(alice, 'users')));
  await assertSucceeds(getDocs(collection(admin, 'users')));
});

test('players cannot create profiles or change wallet, role, stats, or block fields', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  await assertFails(setDoc(doc(alice, 'users/new-player'), { uid: 'new-player', role: 'player' }));
  await assertFails(updateDoc(doc(alice, 'users/alice'), { winningBalance: 9999 }));
  await assertFails(updateDoc(doc(alice, 'users/alice'), { role: 'admin', isAdmin: true }));
  await assertFails(updateDoc(doc(alice, 'users/alice'), { totalKills: 999 }));
  await assertFails(updateDoc(doc(alice, 'users/alice'), { phone: '9999999999' }));
  await assertFails(setDoc(doc(alice, 'match_entries/forged'), { matchId: 'm1', userId: 'alice', slot: 2 }));
  await assertFails(updateDoc(doc(alice, 'matches/m1'), { status: 'RESULTED' }));
  await assertSucceeds(updateDoc(doc(alice, 'users/alice'), { name: 'Alice Updated' }));
});

test('Admin claim can read private users but client writes to isBlocked remain denied', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  const admin = env.authenticatedContext('root', { admin: true }).firestore();
  await assertFails(updateDoc(doc(alice, 'users/bob'), { isBlocked: true }));
  await assertFails(updateDoc(doc(admin, 'users/bob'), { isBlocked: true }));
});

test('players can only read their own match entry and passbook rows', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  await assertSucceeds(getDoc(doc(alice, 'match_entries/m1__user_alice')));
  await assertFails(getDoc(doc(alice, 'match_entries/m1__slot_2')));
  await assertSucceeds(getDocs(query(collection(alice, 'match_entries'), where('matchId', '==', 'm1'), where('userId', '==', 'alice'), limit(1))));
  await assertSucceeds(getDoc(doc(alice, 'passbook/p-alice')));
  await assertFails(getDoc(doc(alice, 'passbook/p-bob')));
});

test('public-safe roster is readable while private room secrets are admin-only', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  const admin = env.authenticatedContext('root', { admin: true }).firestore();
  const roster = await assertSucceeds(getDocs(query(collection(alice, 'match_roster'), where('matchId', '==', 'm1'))));
  assert.equal(roster.docs[0].data().userId, undefined);
  await assertSucceeds(getDocs(collection(alice, 'leaderboard')));
  await assertFails(getDoc(doc(alice, 'match_secrets/m1')));
  await assertSucceeds(getDoc(doc(admin, 'match_secrets/m1')));
});


test('trusted leaderboard is readable to signed-in players but client writes are denied', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  const admin = env.authenticatedContext('root', { admin: true }).firestore();
  await assertSucceeds(getDoc(doc(alice, 'trusted_leaderboard/hashed-alice')));
  await assertSucceeds(getDocs(collection(alice, 'trusted_leaderboard')));
  await assertFails(setDoc(doc(alice, 'trusted_leaderboard/forged'), { userId: 'alice', totalKills: 999999 }));
  await assertFails(getDoc(doc(alice, 'trusted_leaderboard_settlements/m1-alice')));
  await assertSucceeds(getDoc(doc(admin, 'trusted_leaderboard_settlements/m1-alice')));
});

test('signed-in player can query own and global notifications using the app query', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  const appQuery = query(collection(alice, 'notifications'), where('userId', 'in', ['alice', 'ALL']));
  const result = await assertSucceeds(getDocs(appQuery));
  assert.deepEqual(result.docs.map((d) => d.id).sort(), ['alice-private', 'new-global', 'old-global']);
  const bob = env.authenticatedContext('bob').firestore();
  await assertSucceeds(getDocs(query(collection(bob, 'notifications'), where('userId', 'in', ['bob', 'ALL']))));
});

test('deposit request client writes are denied; own request reads are allowed', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  await assertSucceeds(getDoc(doc(alice, 'deposit_requests/d-alice')));
  await assertFails(setDoc(doc(alice, 'deposit_requests/forged'), { userId: 'alice', amount: 1000, status: 'PENDING' }));
  await assertFails(setDoc(doc(alice, 'wallet_operations/forged'), { userId: 'alice', type: 'CREDIT', amount: 1000 }));
  await assertFails(setDoc(doc(alice, 'operation_dedup/forged'), { userId: 'alice' }));
});

test('support ticket create requires the authenticated owner', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  await assertSucceeds(setDoc(doc(alice, 'support_tickets/t-alice'), { userId: 'alice', status: 'Submitted', subject: 'Help', description: 'Need help' }));
  await assertFails(setDoc(doc(alice, 'support_tickets/t-forged'), { userId: 'bob', status: 'Submitted', subject: 'Help', description: 'Forged' }));
});

test('referral attribution is visible only to the referrer, referred user, and admins', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  const bob = env.authenticatedContext('bob').firestore();
  const mallory = env.authenticatedContext('mallory').firestore();
  const admin = env.authenticatedContext('root', { admin: true }).firestore();
  await assertSucceeds(getDoc(doc(alice, 'referral_claims/alice-claim')));
  await assertSucceeds(getDoc(doc(bob, 'referral_claims/alice-claim')));
  await assertFails(getDoc(doc(mallory, 'referral_claims/alice-claim')));
  await assertSucceeds(getDoc(doc(admin, 'referral_claims/alice-claim')));
  await assertFails(setDoc(doc(alice, 'referral_claims/forged'), { referrerUid: 'alice', referredUid: 'mallory', bonus: 999 }));
});
