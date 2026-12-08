#!/usr/bin/env node
'use strict';
// DRY RUN by default. Claims each distinct legacy UTR so it cannot be reused after rollout.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const admin = require('firebase-admin');
function normalize(value) { return String(value || '').trim().toUpperCase(); }
function valid(value) { return value.length >= 10 && value.length <= 80 && /^[A-Z0-9-]+$/.test(value); }
async function main() {
  const apply = process.argv.includes('--apply');
  const key = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!key || !fs.existsSync(path.resolve(key))) throw new Error('Set GOOGLE_APPLICATION_CREDENTIALS to a private service-account JSON file.');
  admin.initializeApp({ credential: admin.credential.cert(require(path.resolve(key))) });
  const db = admin.firestore();
  const [requests, mirrors] = await Promise.all([db.collection('deposit_requests').get(), db.collection('deposits').get()]);
  const allRows = [...requests.docs.map((doc) => ({ doc, source: 'deposit_requests' })), ...mirrors.docs.map((doc) => ({ doc, source: 'deposits' }))];
  const sorted = allRows.sort((a,b) => (a.doc.get('createdAt')?.toMillis?.() || 0) - (b.doc.get('createdAt')?.toMillis?.() || 0));
  const seen = new Map(); let created = 0, existing = 0, duplicates = 0, invalid = 0;
  for (const row of sorted) {
    const doc = row.doc;
    const utr = normalize(doc.get('utr'));
    if (!valid(utr)) { invalid++; continue; }
    const digest = crypto.createHash('sha256').update(utr).digest('hex');
    const userId = String(doc.get('userId') || '');
    const value = Number(doc.get('amount') || 0);
    const createdAtMs = doc.get('createdAt')?.toMillis?.() || 0;
    if (seen.has(digest)) {
      const previous = seen.get(digest);
      const pairedMirror = previous.source !== row.source && previous.userId === userId
        && previous.amount === value && Math.abs(previous.createdAtMs - createdAtMs) <= 5 * 60 * 1000;
      if (pairedMirror) continue; // Legacy app wrote the same request to two collections with separate IDs.
      duplicates++; console.error(`LEGACY DUPLICATE UTR in ${previous.source}/${previous.id} and ${row.source}/${doc.id}; both records preserved.`); continue;
    }
    seen.set(digest, { source: row.source, id: doc.id, userId, amount: value, createdAtMs });
    const ref = db.collection('utr_claims').doc(digest); const claim = await ref.get();
    if (claim.exists) { existing++; continue; }
    created++; console.log(`${apply ? 'CLAIM' : 'DRY-RUN CLAIM'} ${doc.id} [sha256:${digest.slice(0,12)}]`);
    if (apply) await ref.create({ userId: doc.get('userId') || '', requestId: doc.id, sourceCollection: row.source, migratedAt: admin.firestore.FieldValue.serverTimestamp() });
  }
  console.log(JSON.stringify({ mode: apply ? 'APPLY' : 'DRY_RUN', requests: requests.size, mirrors: mirrors.size, scanned: allRows.length, created, existing, duplicates, invalid }, null, 2));
  if (duplicates || invalid) process.exitCode = 2;
}
main().catch((error) => { console.error(error.message); process.exit(1); });
