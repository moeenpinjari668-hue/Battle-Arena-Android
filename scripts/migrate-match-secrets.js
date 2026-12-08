#!/usr/bin/env node
'use strict';
// DRY RUN by default. Copy first, verify, and only strip legacy fields with both flags.
// --apply writes match_secrets; --strip-legacy additionally removes roomId/roomPassword from matches.
const fs = require('node:fs');
const path = require('node:path');
const admin = require('firebase-admin');
async function main() {
  const apply = process.argv.includes('--apply');
  const stripLegacy = process.argv.includes('--strip-legacy');
  if (stripLegacy && !apply) throw new Error('--strip-legacy requires --apply.');
  const key = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!key || !fs.existsSync(path.resolve(key))) throw new Error('Set GOOGLE_APPLICATION_CREDENTIALS to a private service-account JSON file.');
  admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(key))) });
  const db = admin.firestore();
  const matches = await db.collection('matches').get();
  let copied = 0, skipped = 0, conflicts = 0, stripped = 0;
  for (const doc of matches.docs) {
    const data = doc.data();
    const roomId = String(data.roomId || '').trim();
    const roomPassword = String(data.roomPassword || '').trim();
    if (!roomId || !roomPassword || roomId === 'TBD' || roomPassword === 'TBD') { skipped++; continue; }
    const ref = db.collection('match_secrets').doc(doc.id);
    const existing = await ref.get();
    if (existing.exists && (existing.get('roomId') !== roomId || existing.get('roomPassword') !== roomPassword)) {
      conflicts++; console.error(`CONFLICT ${doc.id}: secret doc differs; left untouched.`); continue;
    }
    if (!existing.exists) {
      copied++;
      console.log(`${apply ? 'COPY' : 'DRY-RUN COPY'} ${doc.id}`);
      if (apply) await ref.create({ matchId: doc.id, roomId, roomPassword, migratedAt: admin.firestore.FieldValue.serverTimestamp(), migrationVersion: 1 });
    }
    if (apply && stripLegacy) {
      const verify = await ref.get();
      if (!verify.exists || verify.get('roomId') !== roomId || verify.get('roomPassword') !== roomPassword) throw new Error(`Verification failed for ${doc.id}; legacy fields retained.`);
      await doc.ref.update({ roomId: admin.firestore.FieldValue.delete(), roomPassword: admin.firestore.FieldValue.delete() });
      stripped++;
    }
  }
  console.log(JSON.stringify({ mode: apply ? 'APPLY' : 'DRY_RUN', matches: matches.size, copied, skipped, conflicts, stripped }, null, 2));
  if (conflicts) process.exitCode = 2;
}
main().catch((error) => { console.error(error.message); process.exit(1); });
