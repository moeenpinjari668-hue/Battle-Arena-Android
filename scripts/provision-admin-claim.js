#!/usr/bin/env node
'use strict';
// One-time local provisioning. No credentials are stored in the repository.
// Usage: GOOGLE_APPLICATION_CREDENTIALS=/secure/service-account.json node scripts/provision-admin-claim.js <AUTH_UID>
const fs = require('node:fs');
const path = require('node:path');
const admin = require('firebase-admin');
const crypto = require('node:crypto');

async function main() {
  const uid = process.argv[2];
  if (!uid) throw new Error('Usage: node scripts/provision-admin-claim.js <AUTH_UID> [--revoke]');
  const credentialPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!credentialPath || !fs.existsSync(path.resolve(credentialPath))) throw new Error('Set GOOGLE_APPLICATION_CREDENTIALS to a private service-account JSON file.');
  const revoke = process.argv.includes('--revoke');
  admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(credentialPath))) });
  const user = await admin.auth().getUser(uid);
  const claims = { ...(user.customClaims || {}) };
  if (revoke) delete claims.admin; else claims.admin = true;
  await admin.auth().setCustomUserClaims(uid, claims);
  const profile = admin.firestore().collection('users').doc(uid);
  const snap = await profile.get();
  if (snap.exists) {
    await profile.set({ role: revoke ? 'player' : 'admin', isAdmin: !revoke }, { merge: true });
  }
  if (!revoke) await admin.firestore().collection('leaderboard').doc(crypto.createHash('sha256').update(uid).digest('hex')).delete();
  console.log(JSON.stringify({ uid, email: user.email || null, admin: !revoke, profileUpdated: snap.exists, nextStep: 'Force-refresh the ID token or sign out and sign in again.' }, null, 2));
}
main().catch((error) => { console.error(error.message); process.exit(1); });
