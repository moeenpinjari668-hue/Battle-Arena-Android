#!/usr/bin/env node
'use strict';
// DRY RUN by default. Builds hashed phone uniqueness claims; conflicts are reported, never overwritten.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const admin = require('firebase-admin');
async function main() {
  const apply = process.argv.includes('--apply');
  const key = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!key || !fs.existsSync(path.resolve(key))) throw new Error('Set GOOGLE_APPLICATION_CREDENTIALS to a private service-account JSON file.');
  admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(key))) });
  const db = admin.firestore(); const users = await db.collection('users').get();
  const seen = new Map(); let created = 0, existing = 0, conflicts = 0, skipped = 0;
  for (const doc of users.docs) {
    const phone = String(doc.get('phone') || '').replace(/\D/g, '');
    if (phone.length < 10) { skipped++; continue; }
    const digest = crypto.createHash('sha256').update(phone).digest('hex');
    if (seen.has(digest) && seen.get(digest) !== doc.id) { conflicts++; console.error(`DUPLICATE PHONE CLAIM: ${seen.get(digest)} and ${doc.id}; left unresolved.`); continue; }
    seen.set(digest, doc.id);
    const ref = db.collection('phone_claims').doc(digest); const snap = await ref.get();
    if (snap.exists) { if (snap.get('uid') === doc.id) existing++; else { conflicts++; console.error(`CLAIM CONFLICT ${doc.id}`); } continue; }
    created++; console.log(`${apply ? 'CREATE' : 'DRY-RUN CREATE'} phone claim for ${doc.id}`);
    if (apply) await ref.create({ uid: doc.id, migratedAt: admin.firestore.FieldValue.serverTimestamp() });
  }
  console.log(JSON.stringify({ mode: apply ? 'APPLY' : 'DRY_RUN', users: users.size, created, existing, conflicts, skipped }, null, 2));
  if (conflicts) process.exitCode = 2;
}
main().catch((error) => { console.error(error.message); process.exit(1); });
