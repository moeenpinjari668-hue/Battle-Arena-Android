#!/usr/bin/env node
'use strict';
// DRY RUN by default. Restores missing profile createdAt from Firebase Auth metadata.
const fs = require('node:fs');
const path = require('node:path');
const admin = require('firebase-admin');
async function main() {
  const apply = process.argv.includes('--apply');
  const key = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!key || !fs.existsSync(path.resolve(key))) throw new Error('Set GOOGLE_APPLICATION_CREDENTIALS to a private service-account JSON file.');
  admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(key))) });
  const db = admin.firestore(); const users = await db.collection('users').get();
  let missing = 0, updated = 0, noAuthUser = 0;
  for (const doc of users.docs) {
    if (doc.get('createdAt')) continue;
    missing++;
    try {
      const authUser = await admin.auth().getUser(doc.id);
      const created = authUser.metadata?.creationTime;
      if (!created) { noAuthUser++; continue; }
      console.log(`${apply ? 'BACKFILL' : 'DRY-RUN BACKFILL'} createdAt for ${doc.id}`);
      if (apply) await doc.ref.update({ createdAt: admin.firestore.Timestamp.fromDate(new Date(created)) });
      updated++;
    } catch (_) { noAuthUser++; }
  }
  console.log(JSON.stringify({ mode: apply ? 'APPLY' : 'DRY_RUN', users: users.size, missing, updated, noAuthUser }, null, 2));
}
main().catch((error) => { console.error(error.message); process.exit(1); });
