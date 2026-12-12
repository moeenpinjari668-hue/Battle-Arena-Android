#!/usr/bin/env node
'use strict';
// DRY RUN by default. Builds safe leaderboard/match_roster projections, moves
// legacy room credentials into private match_secrets, then removes public copies.
// No wallet, passbook, or private match_entries document is changed or deleted.
const fs = require('node:fs');
const path = require('node:path');
const admin = require('firebase-admin');
const crypto = require('node:crypto');
const hash = (value) => crypto.createHash('sha256').update(String(value)).digest('hex');
async function main() {
  const apply = process.argv.includes('--apply');
  const key = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!key || !fs.existsSync(path.resolve(key))) throw new Error('Set GOOGLE_APPLICATION_CREDENTIALS to a private service-account JSON file.');
  admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(key))) });
  const db = admin.firestore();
  const [users, entries, matches] = await Promise.all([db.collection('users').get(), db.collection('match_entries').get(), db.collection('matches').get()]);
  let leaderboardCreated = 0, rosterCreated = 0, publicSecretsRemoved = 0;
  let privateSecretsCreated = 0, existingPrivateSecretsPreserved = 0;
  let joinedMatchesUpdated = 0, skipped = 0;
  const matchIdsByUser = new Map();
  for (const entry of entries.docs) {
    const row = entry.data();
    if (!row.userId || !row.matchId) continue;
    if (!matchIdsByUser.has(row.userId)) matchIdsByUser.set(row.userId, new Set());
    matchIdsByUser.get(row.userId).add(String(row.matchId));
  }
  for (const doc of users.docs) {
    const current = Array.isArray(doc.data().joinedMatches) ? doc.data().joinedMatches.map(String) : [];
    const merged = [...new Set([...current, ...(matchIdsByUser.get(doc.id) || [])])];
    if (merged.length !== current.length) {
      joinedMatchesUpdated++;
      if (apply) await doc.ref.update({ joinedMatches: merged });
    }
  }
  for (const doc of matches.docs) {
    const data = doc.data();
    const hasLegacySecret = Object.prototype.hasOwnProperty.call(data, 'roomId')
      || Object.prototype.hasOwnProperty.call(data, 'roomPassword');
    if (!hasLegacySecret) continue;
    publicSecretsRemoved++;
    const secretRef = db.collection('match_secrets').doc(doc.id);
    if (apply) {
      await db.runTransaction(async (tx) => {
        const secretSnap = await tx.get(secretRef);
        // An already-private secret is canonical and must never be overwritten
        // by a possibly stale public copy during migration.
        if (!secretSnap.exists) {
          tx.create(secretRef, {
            matchId: doc.id,
            roomId: String(data.roomId || ''),
            roomPassword: String(data.roomPassword || ''),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            updatedBy: 'migration'
          });
        }
        tx.update(doc.ref, {
          roomId: admin.firestore.FieldValue.delete(),
          roomPassword: admin.firestore.FieldValue.delete()
        });
      });
      const after = await secretRef.get();
      if (after.exists && after.data().updatedBy === 'migration') privateSecretsCreated++;
      else existingPrivateSecretsPreserved++;
    } else {
      const existing = await secretRef.get();
      if (existing.exists) existingPrivateSecretsPreserved++;
      else privateSecretsCreated++;
    }
  }
  for (const doc of users.docs) {
    const u = doc.data();
    if (u.role === 'admin' || u.isAdmin === true || u.isBlocked === true) continue;
    const ref = db.collection('leaderboard').doc(hash(doc.id)); const old = await ref.get();
    if (old.exists) continue;
    leaderboardCreated++;
    if (apply) await ref.create({ displayName: String(u.username || u.name || 'Player').slice(0, 80), totalKills: Number(u.totalKills || 0), totalWonCoins: Number(u.totalWonCoins || 0), updatedAt: admin.firestore.FieldValue.serverTimestamp() });
  }
  const selected = new Map();
  for (const doc of entries.docs) {
    const row = doc.data();
    if (!row.matchId || !row.userId) { skipped++; continue; }
    const keyId = `${row.matchId}__${hash(`${row.matchId}|${row.userId}`)}`;
    if (!selected.has(keyId)) selected.set(keyId, row);
    else {
      const old = selected.get(keyId);
      const oldSlot = Number(old.slot || 0), newSlot = Number(row.slot || 0);
      if (newSlot && (!oldSlot || newSlot < oldSlot)) selected.set(keyId, row);
    }
  }
  for (const [id, row] of selected) {
    const ref = db.collection('match_roster').doc(id); const old = await ref.get();
    if (old.exists) continue;
    rosterCreated++;
    const user = users.docs.find((u) => u.id === row.userId)?.data() || {};
    const safe = {
      matchId: row.matchId, playerKey: hash(`${row.matchId}|${row.userId}`),
      displayName: String(user.username || user.name || 'Player').slice(0, 80),
      ign: String(row.ign || 'Player').slice(0, 80), slot: Number(row.slot || 0),
      position: String(row.position || ''), result: String(row.result || 'PENDING'),
      kills: Number(row.kills || 0), rank: Number(row.rank || 0), prizeWon: Number(row.prizeWon || 0)
    };
    if (apply) await ref.create(safe);
  }
  console.log(JSON.stringify({
    mode: apply ? 'APPLY' : 'DRY_RUN', users: users.size, legacyEntries: entries.size,
    matches: matches.size, leaderboardCreated, rosterCreated, publicSecretsRemoved,
    privateSecretsCreated, existingPrivateSecretsPreserved, joinedMatchesUpdated, skipped
  }, null, 2));
}
main().catch((error) => { console.error(error.message); process.exit(1); });
