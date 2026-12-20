const fs = require("node:fs");
const crypto = require("node:crypto");
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldPath } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");

const PROJECT_ID = "moeen-3fe9f";
const CONFIGURED_ADMIN_EMAIL = "adminpanel95841620@gmail.com";
const uidHash = (uid) => crypto.createHash("sha256").update(String(uid)).digest("hex").slice(0, 12);
const COLLECTIONS = [
  "matches", "match_entries", "match_roster", "leaderboard",
  "passbook", "deposit_requests", "deposits", "withdrawals",
  "referral_claims", "referral_codes", "notifications",
  "push_notifications", "wallet_operations", "match_secrets", "match_start_jobs", "room_ready_jobs",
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

  const [matchSnapshot, entrySnapshot, leaderboardSnapshot] = await Promise.all([
    db.collection("matches").get(),
    db.collection("match_entries").get(),
    db.collection("leaderboard").get(),
  ]);
  const entriesByMatch = new Map();
  for (const entry of entrySnapshot.docs) {
    const matchId = String(entry.get("matchId") || "");
    if (!matchId) continue;
    if (!entriesByMatch.has(matchId)) entriesByMatch.set(matchId, []);
    entriesByMatch.get(matchId).push(entry.data());
  }
  const normalizeMode = (value) => String(value || "").toLowerCase().replace(/[^a-z0-9]/g, "");
  const allMatchCapacity = matchSnapshot.docs.map((doc) => {
    const match = doc.data();
    const entries = entriesByMatch.get(doc.id) || [];
    const slots = [...new Set(entries.map((row) => Number(row.slot))
      .filter((slot) => Number.isInteger(slot) && slot > 0))].sort((a, b) => a - b);
    return {
      matchId: doc.id,
      title: String(match.title || ""),
      mode: String(match.mode || ""),
      status: String(match.status || ""),
      totalSlots: Number(match.totalSlots || 0),
      filledSlots: Number(match.filledSlots || 0),
      entryCount: entries.length,
      uniqueOccupiedSlots: slots.length,
      highestOccupiedSlot: slots.length ? slots[slots.length - 1] : 0,
      filledSlotsMatchesUniqueSlots: Number(match.filledSlots || 0) === slots.length,
      capacityValid: Number(match.totalSlots || 0) === 4 &&
        Number(match.filledSlots || 0) === slots.length && slots.length <= 4 &&
        (!slots.length || slots[slots.length - 1] <= 4),
    };
  }).sort((a, b) => a.matchId.localeCompare(b.matchId));
  const groupedMatchCapacity = allMatchCapacity.filter((match) => {
    const mode = normalizeMode(match.mode), title = normalizeMode(match.title);
    return [mode, title].some((key) =>
      (key.includes("duobr") && key.includes("fullmap")) ||
      (key.includes("clashsquad") && key.includes("2v2"))
    );
  });
  const leaderboardStats = {
    count: leaderboardSnapshot.size,
    withTotalKills: leaderboardSnapshot.docs.filter((doc) => Object.prototype.hasOwnProperty.call(doc.data(), "totalKills")).length,
    nonzeroTotalKills: leaderboardSnapshot.docs.filter((doc) => Number(doc.get("totalKills") || 0) > 0).length,
    totalKillsSum: leaderboardSnapshot.docs.reduce((sum, doc) => sum + Number(doc.get("totalKills") || 0), 0),
    maxTotalKills: leaderboardSnapshot.docs.reduce((max, doc) => Math.max(max, Number(doc.get("totalKills") || 0)), 0),
    withTotalWonCoins: leaderboardSnapshot.docs.filter((doc) => Object.prototype.hasOwnProperty.call(doc.data(), "totalWonCoins")).length,
    nonzeroTotalWonCoins: leaderboardSnapshot.docs.filter((doc) => Number(doc.get("totalWonCoins") || 0) > 0).length,
    totalWonCoinsSum: leaderboardSnapshot.docs.reduce((sum, doc) => sum + Number(doc.get("totalWonCoins") || 0), 0),
    maxTotalWonCoins: leaderboardSnapshot.docs.reduce((max, doc) => Math.max(max, Number(doc.get("totalWonCoins") || 0)), 0),
  };
  const matchEntryStats = {
    count: entrySnapshot.size,
    withKills: entrySnapshot.docs.filter((doc) => Object.prototype.hasOwnProperty.call(doc.data(), "kills")).length,
    nonzeroKills: entrySnapshot.docs.filter((doc) => Number(doc.get("kills") || 0) > 0).length,
    totalKills: entrySnapshot.docs.reduce((sum, doc) => sum + Number(doc.get("kills") || 0), 0),
  };

  // Scan users in bounded pages instead of using a multi-field aggregate query.
  // This avoids requiring a new composite index solely for the audit.
  const walletTotals = { depositBalance: 0, winningBalance: 0, systemBalance: 0, totalBalance: 0 };
  let userCount = 0, adminRoleCount = 0, adminFlagCount = 0, walletMismatchCount = 0;
  let referralCodeProfileCount = 0, referralCodeMissingCount = 0;
  let usersWithTotalKillsField = 0, usersWithTotalWonCoinsField = 0;
  let usersWithNonzeroTotalKills = 0, usersWithNonzeroTotalWonCoins = 0;
  const walletMismatchUsers = [];
  const walletMismatchUidByHash = new Map();
  const adminProfileUidHashes = [];
  let configuredAdminProfileFound = false;
  let configuredAdminProfileFlag = false;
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
      if (String(user.email || "").toLowerCase() === CONFIGURED_ADMIN_EMAIL) {
        configuredAdminProfileFound = true;
        configuredAdminProfileFlag = user.role === "admin" || user.isAdmin === true;
      }
      if (user.role === "admin") adminRoleCount++;
      if (user.isAdmin === true) adminFlagCount++;
      if (user.role === "admin" || user.isAdmin === true) {
        adminProfileUids.add(doc.id);
        adminProfileUidHashes.push(uidHash(doc.id));
      }
      if (String(user.myReferralCode || "").trim()) referralCodeProfileCount++;
      else referralCodeMissingCount++;
      const componentTotal = Number(user.depositBalance || 0) + Number(user.winningBalance || 0) + Number(user.systemBalance || 0);
      const storedTotal = Number(user.totalBalance || 0);
      const walletDelta = storedTotal - componentTotal;
      if (Math.abs(walletDelta) > 0.01) {
        walletMismatchCount++;
        walletMismatchNet += walletDelta;
        walletMismatchAbsTotal += Math.abs(walletDelta);
        const mismatchHash = uidHash(doc.id);
        walletMismatchUidByHash.set(mismatchHash, doc.id);
        walletMismatchUsers.push({
          uidHash: mismatchHash,
          depositBalance: Number(user.depositBalance || 0),
          winningBalance: Number(user.winningBalance || 0),
          systemBalance: Number(user.systemBalance || 0),
          totalBalance: storedTotal,
          delta: walletDelta,
        });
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

  const [passbookSnapshot, walletOperationSnapshot] = await Promise.all([
    db.collection("passbook").get(),
    db.collection("wallet_operations").get(),
  ]);
  const aggregateByType = (snapshot) => {
    const totals = {};
    for (const doc of snapshot.docs) {
      const data = doc.data();
      const type = String(data.type || "UNKNOWN");
      if (!totals[type]) totals[type] = { count: 0, amountTotal: 0 };
      totals[type].count++;
      const value = Number(data.amount ?? data.delta ?? 0);
      if (Number.isFinite(value)) totals[type].amountTotal += value;
    }
    return totals;
  };
  const passbookTypeTotals = aggregateByType(passbookSnapshot);
  const walletOperationTypeTotals = aggregateByType(walletOperationSnapshot);
  const passbookMatchWonRows = passbookSnapshot.docs.filter((doc) => String(doc.get("type") || "") === "MATCH_WON");
  const passbookMatchWonStats = {
    count: passbookMatchWonRows.length,
    amountTotal: passbookMatchWonRows.reduce((sum, doc) => sum + Number(doc.get("amount") || 0), 0),
    uniqueUsers: new Set(passbookMatchWonRows.map((doc) => String(doc.get("userId") || "")).filter(Boolean)).size,
  };
  const walletMismatchLedger = walletMismatchUsers.map((mismatch) => {
    const uid = walletMismatchUidByHash.get(mismatch.uidHash);
    const summarize = (docs) => {
      const byType = {};
      for (const doc of docs) {
        const data = doc.data();
        if (String(data.userId || data.uid || "") !== uid) continue;
        const type = String(data.type || "UNKNOWN");
        if (!byType[type]) byType[type] = { count: 0, amountTotal: 0 };
        byType[type].count++;
        const value = Number(data.amount ?? data.delta ?? 0);
        if (Number.isFinite(value)) byType[type].amountTotal += value;
      }
      return byType;
    };
    const passbookByType = summarize(passbookSnapshot.docs);
    const walletOperationsByType = summarize(walletOperationSnapshot.docs);
    return {
      uidHash: mismatch.uidHash,
      passbookEntryCount: Object.values(passbookByType).reduce((sum, item) => sum + item.count, 0),
      passbookByType,
      walletOperationCount: Object.values(walletOperationsByType).reduce((sum, item) => sum + item.count, 0),
      walletOperationsByType,
    };
  });

  // Custom claims are the actual Worker admin authorization source. Audit them
  // when the service account has Firebase Authentication read permission.
  let authAdminClaimCount = null;
  let authAdminClaimAudit = "unavailable";
  let adminProfileWithoutClaimCount = null;
  let authClaimWithoutProfileCount = null;
  let adminProfileWithoutClaimUidHashes = [];
  let authClaimWithoutProfileUidHashes = [];
  let authAdminUidHashes = [];
  let configuredAdminAuthUserFound = false;
  let configuredAdminAuthHasClaim = false;
  try {
    let pageToken;
    authAdminClaimCount = 0;
    const authAdminUids = new Set();
    do {
      const page = await getAuth(app).listUsers(1000, pageToken);
      for (const user of page.users) {
        if (String(user.email || "").toLowerCase() === CONFIGURED_ADMIN_EMAIL) {
          configuredAdminAuthUserFound = true;
          configuredAdminAuthHasClaim = user.customClaims?.admin === true;
        }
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
    authAdminUidHashes = [...authAdminUids].map(uidHash);
    adminProfileWithoutClaimUidHashes = [...adminProfileUids].filter((uid) => !authAdminUids.has(uid)).map(uidHash);
    authClaimWithoutProfileUidHashes = [...authAdminUids].filter((uid) => !adminProfileUids.has(uid)).map(uidHash);
  } catch (error) {
    console.log("Auth custom-claim audit unavailable: " + String(error?.code || error?.message || error).slice(0, 180));
    authAdminClaimCount = null;
    adminProfileWithoutClaimCount = null;
    authClaimWithoutProfileCount = null;
    adminProfileWithoutClaimUidHashes = [];
    authClaimWithoutProfileUidHashes = [];
    authAdminUidHashes = [];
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
    walletMismatchUsers,
    referralCodeProfileCount,
    referralCodeMissingCount,
    usersWithTotalKillsField,
    usersWithTotalWonCoinsField,
    usersWithNonzeroTotalKills,
    usersWithNonzeroTotalWonCoins,
    passbookTypeTotals,
    walletOperationTypeTotals,
    groupedMatchCapacity,
    allMatchCapacity,
    leaderboardStats,
    matchEntryStats,
    passbookMatchWonStats,
    walletMismatchLedger,
    adminProfileUidHashes,
    authAdminUidHashes,
    configuredAdminIdentityAudit: {
      profileFound: configuredAdminProfileFound,
      profileHasAdminFlag: configuredAdminProfileFlag,
      authUserFound: configuredAdminAuthUserFound,
      authHasAdminClaim: configuredAdminAuthHasClaim,
    },
    adminProfileWithoutClaimUidHashes,
    authClaimWithoutProfileUidHashes,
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
      walletMismatchAbsTotal: data.walletMismatchAbsTotal,
      walletMismatchUsers: data.walletMismatchUsers,
      referralCodeProfileCount: data.referralCodeProfileCount,
      referralCodeMissingCount: data.referralCodeMissingCount,
      usersWithTotalKillsField: data.usersWithTotalKillsField,
      usersWithTotalWonCoinsField: data.usersWithTotalWonCoinsField,
      usersWithNonzeroTotalKills: data.usersWithNonzeroTotalKills,
      usersWithNonzeroTotalWonCoins: data.usersWithNonzeroTotalWonCoins,
      passbookTypeTotals: data.passbookTypeTotals,
      walletOperationTypeTotals: data.walletOperationTypeTotals,
      groupedMatchCapacity: data.groupedMatchCapacity,
      allMatchCapacity: data.allMatchCapacity,
      leaderboardStats: data.leaderboardStats,
      matchEntryStats: data.matchEntryStats,
      passbookMatchWonStats: data.passbookMatchWonStats,
      walletMismatchLedger: data.walletMismatchLedger,
      adminProfileUidHashes: data.adminProfileUidHashes,
      authAdminUidHashes: data.authAdminUidHashes,
      configuredAdminIdentityAudit: data.configuredAdminIdentityAudit,
      adminProfileWithoutClaimUidHashes: data.adminProfileWithoutClaimUidHashes,
      authClaimWithoutProfileUidHashes: data.authClaimWithoutProfileUidHashes }, null, 2));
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
      JSON.stringify(before.walletMismatchUsers || []) !== JSON.stringify(after.walletMismatchUsers || []) ||
      before.referralCodeProfileCount !== after.referralCodeProfileCount ||
      before.referralCodeMissingCount !== after.referralCodeMissingCount ||
      before.usersWithTotalKillsField !== after.usersWithTotalKillsField ||
      before.usersWithTotalWonCoinsField !== after.usersWithTotalWonCoinsField ||
      JSON.stringify(before.configuredAdminIdentityAudit || {}) !== JSON.stringify(after.configuredAdminIdentityAudit || {}) ||
      JSON.stringify(before.groupedMatchCapacity || []) !== JSON.stringify(after.groupedMatchCapacity || []) ||
      JSON.stringify(before.allMatchCapacity || []) !== JSON.stringify(after.allMatchCapacity || []) ||
      JSON.stringify(before.walletMismatchLedger || []) !== JSON.stringify(after.walletMismatchLedger || []) ||
      (before.authAdminClaimAudit === "available" && (
        before.authAdminClaimCount !== after.authAdminClaimCount ||
        before.adminProfileWithoutClaimCount !== after.adminProfileWithoutClaimCount ||
        before.authClaimWithoutProfileCount !== after.authClaimWithoutProfileCount
      ));
    if (!changes.length && !changed) {
      console.log("PASS: tracked production counts, wallet totals, admin flags, grouped match capacities and pending-payment counts were unchanged during the deployment window.");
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
