'use strict';

const crypto = require('node:crypto');
const admin = require('firebase-admin');

async function main() {
  const email = String(process.env.ADMIN_EMAIL || '').trim().toLowerCase();
  const serviceAccountJson = process.env.FIREBASE_SERVICE_ACCOUNT;

  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new Error('ADMIN_EMAIL is missing or invalid.');
  }
  if (!serviceAccountJson) {
    throw new Error('FIREBASE_SERVICE_ACCOUNT secret is missing.');
  }

  const serviceAccount = JSON.parse(serviceAccountJson);
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });

  const auth = admin.auth();
  const user = await auth.getUserByEmail(email);
  if (!user.emailVerified) {
    throw new Error('Target Firebase Auth email is not verified. Verify it before granting admin access.');
  }

  // Preserve existing custom claims; add only the admin flag.
  const nextClaims = { ...(user.customClaims || {}), admin: true };
  await auth.setCustomUserClaims(user.uid, nextClaims);

  const verified = await auth.getUser(user.uid);
  if (verified.customClaims?.admin !== true) {
    throw new Error('Admin claim verification failed.');
  }

  // Keep legacy UI profile flags aligned with the authoritative custom claim.
  // Firestore Rules and the Admin gate still rely on the verified token claim.
  const db = admin.firestore();
  const profileRef = db.collection('users').doc(user.uid);
  const profileSnap = await profileRef.get();
  if (profileSnap.exists) {
    await profileRef.set({ role: 'admin', isAdmin: true }, { merge: true });
  }
  const leaderboardId = crypto.createHash('sha256').update(user.uid).digest('hex');
  await db.collection('leaderboard').doc(leaderboardId).delete();

  process.stdout.write(JSON.stringify({
    success: true,
    uid: user.uid,
    email: user.email,
    adminClaim: verified.customClaims.admin,
    profileUpdated: profileSnap.exists,
    leaderboardEntryRemoved: true,
    note: 'The user must refresh the Firebase ID token (sign out/in or force-refresh) before the claim appears in the app.'
  }, null, 2) + '\n');
}

main().catch((error) => {
  process.stderr.write((error && error.message ? error.message : String(error)) + '\n');
  process.exitCode = 1;
});
