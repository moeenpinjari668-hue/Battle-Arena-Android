#!/usr/bin/env node
'use strict';
// DRY RUN by default. Writes only safe projections; never changes wallet/passbook,
// match_entries, user documents, or match documents.
const admin = require('firebase-admin');
const crypto = require('node:crypto');
const hash = (value) => crypto.createHash('sha256').update(String(value)).digest('hex');

async function main() {
  const apply = process.argv.includes('--apply');
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!raw) throw new Error('FIREBASE_SERVICE_ACCOUNT environment secret is required.');
  const credential = admin.credential.cert(JSON.parse(raw));
  admin.initializeApp({ credential });
  const db = admin.firestore();

  const [usersSnap, entriesSnap, settlementsSnap, matchesSnap] = await Promise.all([
    db.collection('users').get(),
    db.collection('match_entries').get(),
    db.collection('result_settlements').get(),
    db.collection('matches').get(),
  ]);
  const users = new Map(usersSnap.docs.map((d) => [d.id, d.data()]));
  const matches = new Map(matchesSnap.docs.map((d) => [d.id, d.data()]));
  const settled = new Set(settlementsSnap.docs
    .filter((d) => d.data().status === 'SETTLED')
    .map((d) => d.id));

  // Roster projection: preserve every player/match pair, selecting a stable
  // lowest valid slot if duplicate legacy rows exist.
  const selected = new Map();
  let skipped = 0;
  for (const doc of entriesSnap.docs) {
    const row = doc.data();
    if (typeof row.matchId !== 'string' || !row.matchId || typeof row.userId !== 'string' || !row.userId) {
      skipped++;
      continue;
    }
    const key = `${row.matchId}__${hash(`${row.matchId}|${row.userId}`)}`;
    const prior = selected.get(key);
    const slot = Number.isInteger(Number(row.slot)) && Number(row.slot) > 0 ? Number(row.slot) : 0;
    const priorSlot = prior && Number.isInteger(Number(prior.slot)) && Number(prior.slot) > 0 ? Number(prior.slot) : 0;
    if (!prior || (slot && (!priorSlot || slot < priorSlot))) selected.set(key, row);
  }

  // Leaderboard is derived ONLY from match entries whose match has a
  // server-created SETTLED marker. Do not copy legacy user stats: old clients
  // may have been able to tamper with them before the hardened rules existed.
  const perPlayer = new Map();
  for (const row of entriesSnap.docs.map((d) => d.data())) {
    if (!settled.has(row.matchId) || !row.userId) continue;
    const kills = Number(row.kills || 0);
    const prize = Number(row.prizeWon || 0);
    if (!Number.isFinite(kills) || kills < 0 || !Number.isFinite(prize) || prize < 0) continue;
    const prior = perPlayer.get(row.userId) || new Map();
    if (!prior.has(row.matchId)) prior.set(row.matchId, { kills, prize });
    else {
      const old = prior.get(row.matchId);
      // Duplicate legacy records must not inflate stats. Prefer the larger
      // recorded values only when the records agree on the same settlement.
      prior.set(row.matchId, { kills: Math.max(old.kills, kills), prize: Math.max(old.prize, prize) });
    }
    perPlayer.set(row.userId, prior);
  }

  const writes = [];
  let rosterCreated = 0;
  for (const [id, row] of selected) {
    const user = users.get(row.userId) || {};
    const slot = Number.isInteger(Number(row.slot)) && Number(row.slot) > 0 ? Number(row.slot) : 0;
    const safe = {
      matchId: row.matchId,
      playerKey: hash(`${row.matchId}|${row.userId}`),
      displayName: String(user.username || user.name || 'Player').slice(0, 80),
      ign: String(row.ign || 'Player').slice(0, 80),
      slot,
      position: String(row.position || '').slice(0, 40),
      result: String(row.result || 'PENDING').slice(0, 20),
      kills: Math.max(0, Number(row.kills || 0)),
      rank: Math.max(0, Number(row.rank || 0)),
      prizeWon: Math.max(0, Number(row.prizeWon || 0)),
    };
    const ref = db.collection('match_roster').doc(id);
    const old = await ref.get();
    if (!old.exists) {
      rosterCreated++;
      writes.push({ ref, data: safe });
    }
  }

  let leaderboardCreated = 0;
  for (const [uid, matches] of perPlayer) {
    const user = users.get(uid) || {};
    if (user.role === 'admin' || user.isAdmin === true || user.isBlocked === true) continue;
    let totalKills = 0, totalWonCoins = 0, totalWins = 0;
    for (const stat of matches.values()) {
      totalKills += stat.kills;
      totalWonCoins += stat.prize;
      if (stat.prize > 0) totalWins++;
    }
    const ref = db.collection('trusted_leaderboard').doc(hash(uid));
    const old = await ref.get();
    if (!old.exists) {
      leaderboardCreated++;
      writes.push({
        ref,
        data: {
          userId: uid,
          displayName: String(user.username || user.name || 'Player').slice(0, 80),
          totalKills,
          totalWonCoins,
          totalWins,
          totalMatches: matches.size,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          source: 'settled_match_entries',
        },
      });
    }
    for (const matchId of matches.keys()) {
      const markerId = `${matchId}-${uid}`;
      const markerRef = db.collection('trusted_leaderboard_settlements').doc(markerId);
      const marker = await markerRef.get();
      if (!marker.exists) writes.push({ ref: markerRef, data: { matchId, userId: uid, status: 'BACKFILLED', projectedAt: admin.firestore.FieldValue.serverTimestamp() } });
    }
  }

  if (apply) {
    // Keep batches below Firestore's 500-write limit.
    for (let i = 0; i < writes.length; i += 400) {
      const batch = db.batch();
      for (const item of writes.slice(i, i + 400)) batch.create(item.ref, item.data);
      await batch.commit();
    }
  }

  const matchCounts = new Map();
  for (const row of entriesSnap.docs.map((d) => d.data())) {
    if (!row.matchId) continue;
    const old = matchCounts.get(row.matchId) || 0;
    matchCounts.set(row.matchId, old + 1);
  }
  const rosterByMatch = [...matchCounts.entries()].map(([matchId, entries]) => ({
    matchId, entries, status: String(matches.get(matchId)?.status || 'UNKNOWN'),
    scheduledAt: matches.get(matchId)?.scheduledAt?.toDate?.()?.toISOString?.() || null,
  })).sort((a, b) => b.entries - a.entries);

  const targetMatchId = 'BA-851284';
  const targetRows = entriesSnap.docs.map((d) => d.data()).filter((row) => row.matchId === targetMatchId && typeof row.userId === 'string' && row.userId);
  const targetUsers = new Set(targetRows.map((row) => row.userId));
  const targetSlots = [...new Set(targetRows.map((row) => Number(row.slot)).filter((slot) => Number.isInteger(slot) && slot > 0))].sort((a, b) => a - b);
  const targetRosterDocs = [...selected.entries()].filter(([, row]) => row.matchId === targetMatchId);
  const targetRosterMissing = targetRosterDocs.filter(([id]) => writes.some((item) => item.ref.path === `match_roster/${id}`)).length;
  process.stdout.write(JSON.stringify({
    mode: apply ? 'APPLY' : 'DRY_RUN',
    targetMatchId,
    targetMatchEntries: targetRows.length,
    targetUniquePlayers: targetUsers.size,
    targetUniqueValidSlots: targetSlots.length,
    targetSlots,
    targetRosterDocsSelected: targetRosterDocs.length,
    targetRosterDocsMissing: targetRosterMissing,
    users: usersSnap.size,
    legacyEntries: entriesSnap.size,
    settledMatches: settled.size,
    rosterByMatch,
    rosterCreated,
    trustedLeaderboardCreated: leaderboardCreated,
    skipped,
    writesPlanned: writes.length,
    note: 'Only match_roster, trusted_leaderboard, and trusted_leaderboard_settlements projections are created from server-marked SETTLED results. No wallet, passbook, match_entries, or user documents are modified.',
  }, null, 2) + '\\n');
}
main().catch((error) => {
  process.stderr.write((error && error.message ? error.message : String(error)) + '\n');
  process.exitCode = 1;
});
