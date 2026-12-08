#!/usr/bin/env node
'use strict';
// DRY RUN by default. Preserves existing codes; reports collisions without overwriting.
const fs = require('node:fs');
const path = require('node:path');
const admin = require('firebase-admin');
async function main() {
  const apply = process.argv.includes('--apply');
  const key = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!key || !fs.existsSync(path.resolve(key))) throw new Error('Set GOOGLE_APPLICATION_CREDENTIALS to a private service-account JSON file.');
  admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(key))) });
  const db = admin.firestore(); const users = await db.collection('users').get();
  let created = 0, existing = 0, conflicts = 0;
  for (const userDoc of users.docs) {
    const code = String(userDoc.get('myReferralCode') || '').trim().toUpperCase();
    if (!code) continue;
    const ref = db.collection('referral_codes').doc(code); const snap = await ref.get();
    if (snap.exists) { if (snap.get('uid') === userDoc.id) existing++; else { conflicts++; console.error(`CONFLICT ${code}: already belongs to ${snap.get('uid')}`); } continue; }
    created++; console.log(`${apply ? 'CREATE' : 'DRY-RUN CREATE'} ${code} -> ${userDoc.id}`);
    if (apply) await ref.create({ uid: userDoc.id, migratedAt: admin.firestore.FieldValue.serverTimestamp() });
  }
  console.log(JSON.stringify({ mode: apply ? 'APPLY' : 'DRY_RUN', users: users.size, created, existing, conflicts }, null, 2));
  if (conflicts) process.exitCode = 2;
}
main().catch((error) => { console.error(error.message); process.exit(1); });
