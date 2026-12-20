const fs = require("node:fs");
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldPath } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");

const PROJECT_ID = "moeen-3fe9f";
const COLLECTIONS = [
  "matches", "match_entries", "match_roster", "leaderboard",
  "passbook", "deposit_requests", "deposits", "withdrawals",
  "referral_claims", "referral_codes", "notifications",
  "push_notifications", "wallet_operations", "match_secrets",
];

async function count(query) {
  const snapshot = await query.count().get();
  return Number(snapshot.data().count || 0);
}

async function snapshot() {
  const app = initializeApp({ credential: applicationDefault(), projectId: PROJECT_ID });
  const db = getFirestore(app);
  const counts = {};
  await Promise.all(COLLECTIONS.map(async (name) => {
    counts[name] = await count(db.collection(name));
  }));

  // Scan users in bounded pages instead of using a multi-field aggregate query.
  // This avoids requiring a new composite index solely for the audit.
  const walletTotals = { depositBalance: 0, winningBalance: 0, systemBalance: 0, totalBalance: 0 };
  let userCount = 0, adminRoleCount = 0, adminFlagCount = 0, walletMismatchCount = 0;
  let walletMismatchNet = 0, walletMismatchAbsTotal = 0, cursor = null;
  const adminProfileUids = new Set();
  while (true) {
    let query = db.collection("users").orderBy(FieldPath.documentId()).limit(1000);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    if (page.empty) break;
    for (const doc of page.docs) {
      const user = doc.data();
      userCount++;
      if (user.role === "admin") adminRoleCount++;
      if (user.isAdmin === true) adminFlagCount++;
      if (user.role === "admin" || user.isAdmin === true) adminProfileUids.add(doc.id);
      const componentTotal = Number(user.depositBalance || 0) + Number(user.winningBalance || 0) + Number(user.systemBalance || 0);
      const storedTotal = Number(user.totalBalance || 0);
      const walletDelta = storedTotal - componentTotal;
      if (Math.abs(walletDelta) > 0.01) {
        walletMismatchCount++;
        walletMismatchNet += walletDelta;
        walletMismatchAbsTotal += Math.abs(walletDelta);
      }
      for (const field of Object.keys(walletTotals)) {
        const value = Number(user[field] || 0);
        if (Number.isFinite(value)) walletTotals[field] += value;
      }
    }
    cursor = page.docs[page.docs.length - 1];
    if (page.size < 1000) break;
  }
  counts.users = userCount;

  const [pendingDeposits, pendingWithdrawals] = await Promise.all([
    count(db.collection("deposit_requests").where("status", "==", "PENDING")),
    count(db.collection("withdrawals").where("status", "==", "PENDING")),
  ]);

  // Custom claims are the actual Worker admin authorization source. Audit them
  // when the service account has Firebase Authentication read permission.
  let authAdminClaimCount = null;
  let authAdminClaimAudit = "unavailable";
  let adminProfileWithoutClaimCount = null;
  let authClaimWithoutProfileCount = null;
  try {
    let pageToken;
    authAdminClaimCount = 0;
    const authAdminUids = new Set();
    do {
      const page = await getAuth(app).listUsers(1000, pageToken);
      for (const user of page.users) {
        if (user.customClaims?.admin === true) {
          authAdminClaimCount++;
          authAdminUids.add(user.uid);
        }
      }
      pageToken = page.pageToken;
    } while (pageToken);
    adminProfileWithoutClaimCount = [...adminProfileUids].filter((uid) => !authAdminUids.has(uid)).length;
    authClaimWithoutProfileCount = [...authAdminUids].filter((uid) => !adminProfileUids.has(uid)).length;
    authAdminClaimAudit = "available";
  } catch (error) {
    console.log("Auth custom-claim audit unavailable: " + String(error?.code || error?.message || error).slice(0, 180));
    authAdminClaimCount = null;
    adminProfileWithoutClaimCount = null;
    authClaimWithoutProfileCount = null;
  }

  await app.delete();
  return {
    projectId: PROJECT_ID,
    capturedAt: new Date().toISOString(),
    counts,
    walletTotals,
    walletMismatchCount,
    walletMismatchNet,
    walletMismatchAbsTotal,
    adminRoleCount,
    adminFlagCount,
    authAdminClaimCount,
    authAdminClaimAudit,
    adminProfileWithoutClaimCount,
    authClaimWithoutProfileCount,
    pendingDepositCount: pendingDeposits,
    pendingWithdrawalCount: pendingWithdrawals,
  };
}

async function main() {
  const [mode, first, second] = process.argv.slice(2);
  if (mode === "snapshot" && first) {
    const data = await snapshot();
    fs.writeFileSync(first, JSON.stringify(data, null, 2) + "\n", { mode: 0o600 });
    console.log("Read-only Firestore snapshot captured for " + PROJECT_ID + ".");
    console.log(JSON.stringify({ counts: data.counts, walletTotals: data.walletTotals,
      adminRoleCount: data.adminRoleCount, adminFlagCount: data.adminFlagCount,
      pendingDepositCount: data.pendingDepositCount, pendingWithdrawalCount: data.pendingWithdrawalCount,
      authAdminClaimCount: data.authAdminClaimCount, authAdminClaimAudit: data.authAdminClaimAudit,
      adminProfileWithoutClaimCount: data.adminProfileWithoutClaimCount,
      authClaimWithoutProfileCount: data.authClaimWithoutProfileCount,
      walletMismatchCount: data.walletMismatchCount, walletMismatchNet: data.walletMismatchNet,
      walletMismatchAbsTotal: data.walletMismatchAbsTotal }, null, 2));
    return;
  }
  if (mode === "compare" && first && second) {
    const before = JSON.parse(fs.readFileSync(first, "utf8"));
    const after = JSON.parse(fs.readFileSync(second, "utf8"));
    delete before.capturedAt;
    delete after.capturedAt;
    const keys = [...new Set([...Object.keys(before.counts), ...Object.keys(after.counts)])];
    const changes = keys.filter((key) => before.counts[key] !== after.counts[key])
      .map((key) => ({ collection: key, before: before.counts[key], after: after.counts[key] }));
    const changed = JSON.stringify(before.walletTotals) !== JSON.stringify(after.walletTotals) ||
      before.adminRoleCount !== after.adminRoleCount ||
      before.adminFlagCount !== after.adminFlagCount ||
      before.pendingDepositCount !== after.pendingDepositCount ||
      before.pendingWithdrawalCount !== after.pendingWithdrawalCount ||
      before.authAdminClaimAudit !== after.authAdminClaimAudit ||
      before.walletMismatchCount !== after.walletMismatchCount ||
      before.walletMismatchNet !== after.walletMismatchNet ||
      before.walletMismatchAbsTotal !== after.walletMismatchAbsTotal ||
      (before.authAdminClaimAudit === "available" && (
        before.authAdminClaimCount !== after.authAdminClaimCount ||
        before.adminProfileWithoutClaimCount !== after.adminProfileWithoutClaimCount ||
        before.authClaimWithoutProfileCount !== after.authClaimWithoutProfileCount
      ));
    if (!changes.length && !changed) {
      console.log("PASS: tracked production counts, wallet totals, admin document flags and pending-payment counts were unchanged during the deployment window.");
      if (before.authAdminClaimAudit !== "available") console.log("NOTICE: Firebase Auth admin custom claims could not be read by this service account and were not verified.");
    } else {
      console.log("REVIEW REQUIRED: tracked production values changed during the deployment window. This may be legitimate concurrent activity; reconcile against business records before asserting preservation.");
      if (changes.length) console.log("Collection count changes: " + JSON.stringify(changes));
      if (changed) console.log("Wallet totals, wallet consistency, admin or pending-payment aggregates changed.");
    }
    return;
  }
  throw new Error("Usage: snapshot <output.json> | compare <before.json> <after.json>");
}

main().catch((error) => {
  console.error("Production preservation audit failed:", String(error?.message || error));
  process.exitCode = 1;
});
