const fs = require("node:fs");
const path = require("node:path");
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldPath } = require("firebase-admin/firestore");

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
  let userCount = 0, adminRoleCount = 0, adminFlagCount = 0, cursor = null;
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
  await app.delete();
  return {
    projectId: PROJECT_ID,
    capturedAt: new Date().toISOString(),
    counts,
    walletTotals,
    adminRoleCount,
    adminFlagCount,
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
      pendingDepositCount: data.pendingDepositCount, pendingWithdrawalCount: data.pendingWithdrawalCount }, null, 2));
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
      before.pendingWithdrawalCount !== after.pendingWithdrawalCount;
    if (!changes.length && !changed) {
      console.log("PASS: tracked production counts, wallet aggregates, admin counts and pending-payment counts were unchanged during the deployment window.");
    } else {
      console.log("REVIEW REQUIRED: tracked production values changed during the deployment window. This may be legitimate concurrent activity; reconcile against business records before asserting preservation.");
      if (changes.length) console.log("Collection count changes: " + JSON.stringify(changes));
      if (changed) console.log("Wallet totals and/or admin or pending-payment aggregates changed.");
    }
    return;
  }
  throw new Error("Usage: snapshot <output.json> | compare <before.json> <after.json>");
}

main().catch((error) => {
  console.error("Production preservation audit failed:", String(error?.message || error));
  process.exitCode = 1;
});
