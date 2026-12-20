import { FirestoreRest } from "./firestore_rest.js";
import { serviceToken } from "./profile.js";

export const PROTECTED_OPERATION_PATHS = [
  "/v1/joinMatch", "/v1/submitDeposit", "/v1/submitWithdrawal",
  "/v1/adminReviewDeposit", "/v1/adminReviewWithdrawal", "/v1/getMatchSecret",
  "/v1/adminGetMatchSecret", "/v1/adminSaveMatchSecrets", "/v1/adminCancelMatch",
  "/v1/adminSettleMatch", "/v1/adminSetUserBlocked", "/v1/adminAdjustWallet",
  "/v1/adminSavePaymentMethod", "/v1/adminDeactivatePaymentMethod",
  "/v1/adminPublishAnnouncement", "/v1/adminNotifyMatchPlayers", "/v1/markNotificationRead",
  "/v1/adminBackfillLeaderboard", "/v1/adminBackfillPrizeAnalytics", "/v1/adminBackfillMatchSchedules",
  "/v1/adminCreateMatch", "/v1/adminUpdateMatch", "/v1/adminCloneMatch",
  "/v1/adminSoftDeleteMatch", "/v1/adminSetMatchLive", "/v1/getReferralStats", "/v1/adminNotifyUsers",
];

const now = () => new Date();
const stamp = () => now();

export function formatResultTimeIndia(value) {
  const date = value instanceof Date ? value : new Date(value);
  if (!Number.isFinite(date.getTime())) throw new TypeError("Invalid result timestamp.");
  return new Intl.DateTimeFormat("en-IN", {
    timeZone: "Asia/Kolkata",
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hour12: true,
  }).format(date).replace(/,/, " •").toUpperCase();
}
const hash = async (value) => {
  const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(String(value)));
  return [...new Uint8Array(bytes)].map((v) => v.toString(16).padStart(2, "0")).join("");
};
function fail(status, message) { const error = new Error(message); error.status = status; throw error; }
function text(value, field, max = 120, optional = false) {
  if (optional && (value === undefined || value === null || value === "")) return "";
  if (typeof value !== "string" || !value.trim() || value.trim().length > max) fail(400, "Invalid " + field + ".");
  return value.trim();
}
function opId(value) {
  const id = text(value, "operationId", 100);
  if (!/^[A-Za-z0-9_-]+$/.test(id)) fail(400, "Invalid operationId.");
  return id;
}
function amount(value, field = "amount") {
  const n = Number(value);
  if (!Number.isFinite(n) || n < 0 || n > 10000000) fail(400, "Invalid " + field + ".");
  return Math.round(n * 100) / 100;
}
function admin(claims) { if (claims.admin !== true) fail(403, "Admin permission required."); }
function player(claims) { if (claims.admin === true) fail(403, "Admin accounts cannot perform player transactions."); }
function active(user) {
  if (!user || user.isBlocked === true || user.role === "admin" || user.isAdmin === true) fail(403, "This account cannot perform player transactions.");
}
function totals(user) {
  return amount(user.depositBalance || 0) + amount(user.winningBalance || 0) + amount(user.systemBalance || 0);
}
function debit(user, fee) {
  let remaining = fee;
  let system = amount(user.systemBalance || 0), deposit = amount(user.depositBalance || 0), winning = amount(user.winningBalance || 0);
  if (system + deposit + winning < fee) fail(412, "Insufficient wallet balance.");
  const fromSystem = Math.min(system, remaining); system -= fromSystem; remaining -= fromSystem;
  const fromDeposit = Math.min(deposit, remaining); deposit -= fromDeposit; remaining -= fromDeposit;
  const fromWinning = Math.min(winning, remaining); winning -= fromWinning; remaining -= fromWinning;
  return { system, deposit, winning, breakdown: { system: fromSystem, deposit: fromDeposit, winning: fromWinning } };
}
function windowState(old, limit, label) {
  const current = Date.now();
  let times = Array.isArray(old?.timestampsMs) ? old.timestampsMs.filter((n) => Number.isFinite(n) && n > current - 86400000) : [];
  if (!Array.isArray(old?.timestampsMs)) {
    const legacyStart = old?.windowStart instanceof Date ? old.windowStart.getTime() : Number(old?.windowStart?.seconds || 0) * 1000;
    if (legacyStart > current - 86400000) times = Array.from({ length: Math.min(limit, Math.max(0, Number(old.count || 0))) }, () => legacyStart);
  }
  if (times.length >= limit) fail(429, "Maximum " + limit + " " + label + " requests per rolling 24-hour window.");
  times.push(current);
  return { timestampsMs: times, count: times.length, updatedAt: stamp() };
}
function queryEq(field, value, limit = 300) {
  return {
    where: { fieldFilter: { field: { fieldPath: field }, op: "EQUAL", value: typeof value === "number" ? { integerValue: String(value) } : { stringValue: value } } },
    limit,
  };
}
function docData(snap) { return snap?.exists ? snap.data : null; }
function makeDb(env) {
  if (env.FIRESTORE_EMULATOR_HOST) {
    return new FirestoreRest({
      projectId: env.FIREBASE_PROJECT_ID,
      getAccessToken: async () => "owner",
      apiBase: "http://" + env.FIRESTORE_EMULATOR_HOST + "/v1",
    });
  }
  return new FirestoreRest({ projectId: env.FIREBASE_PROJECT_ID, getAccessToken: () => serviceToken(env) });
}
async function transaction(db, callback) {
  const tx = await db.beginTransaction();
  try {
    const result = await callback(tx);
    const commit = result.writes.length ? await db.commit(result.writes, tx) : (await db.rollback(tx), null);
    return { result, commit };
  } catch (error) {
    await db.rollback(tx).catch(() => {});
    throw error;
  }
}
function create(db, c, id, data) { return db.createWrite(c, id, data); }
function update(db, c, id, data) { return db.updateWrite(c, id, data, { merge: true }); }
function setMerge(db, c, id, data) { return db.setWrite(c, id, data); }

async function joinMatch(db, uid, claims, input) {
  player(claims);
  const matchId = text(input.matchId, "matchId"), ign = text(input.ign, "IGN", 80), gameUid = text(input.gameUid, "game UID", 40);
  const slot = Number(input.slot), position = text(input.position || "SLOT " + input.slot, "position", 40), operation = opId(input.operationId);
  if (!Number.isInteger(slot) || slot < 1 || slot > 100) fail(400, "Invalid slot.");
  const userId = uid, slotId = matchId + "__slot_" + slot, userEntryId = matchId + "__user_" + uid;
  const legacyQuery = queryEq("matchId", matchId, 300);
  await transaction(db, async (tx) => {
    const op = await db.get("wallet_operations", operation, tx);
    const userSnap = await db.get("users", userId, tx);
    const matchSnap = await db.get("matches", matchId, tx);
    const slotSnap = await db.get("match_entries", slotId, tx);
    const userEntry = await db.get("match_entries", userEntryId, tx);
    const legacy = await db.query("match_entries", legacyQuery, tx);
    if (op.exists) return { writes: [] };
    const user = docData(userSnap), match = docData(matchSnap);
    if (!user || !match) fail(404, "Player profile or match not found.");
    active(user);
    if (String(match.status || "").toUpperCase() !== "UPCOMING" || match.isDeleted === true) fail(412, "Match is closed for joining.");
    const scheduled = match.scheduledAt instanceof Date ? match.scheduledAt.getTime() : Date.parse(match.scheduledAt || "");
    if (!Number.isFinite(scheduled) || scheduled <= Date.now()) fail(412, "Match schedule is missing or has already started.");
    const capacity = Number(match.totalSlots || 0), fee = amount(match.entryFee || 0, "entryFee");
    if (!Number.isInteger(capacity) || capacity < 1 || slot > capacity) fail(400, "Slot is outside match capacity.");
    if (slotSnap.exists || userEntry.exists) fail(409, "Slot or player already joined.");
    const oldUsers = new Set(legacy.map((d) => d.data.userId).filter(Boolean));
    const oldSlots = new Set(legacy.map((d) => Number(d.data.slot)).filter(Number.isInteger));
    if (oldUsers.has(uid)) fail(409, "You have already joined this match.");
    if (oldSlots.has(slot)) fail(409, "This slot is already occupied.");
    const filled = Math.max(Number(match.filledSlots || 0), oldSlots.size);
    if (filled >= capacity) fail(412, "All match slots are full.");
    const d = debit(user, fee), entry = {
      matchId, userId: uid, userEmail: user.email || "", ign, gameUid, slot, position, joinedAt: stamp(),
      result: "PENDING", kills: 0, rank: 0, prizeWon: 0, walletDebit: d.breakdown, operationId: operation,
    };
    const playerKey = await hash(matchId + "|" + uid), rosterId = matchId + "__" + playerKey;
    const writes = [
      update(db, "users", uid, { depositBalance: d.deposit, winningBalance: d.winning, systemBalance: d.system, totalBalance: d.deposit + d.winning + d.system, totalMatches: Number(user.totalMatches || 0) + 1, joinedMatches: [...new Set([...(Array.isArray(user.joinedMatches) ? user.joinedMatches : []), matchId])] }),
      create(db, "match_entries", slotId, entry), create(db, "match_entries", userEntryId, entry),
      create(db, "passbook", operation, { userId: uid, type: "MATCH_ENTRY", amount: fee, title: "Entry Fee: " + (match.title || matchId), operationId: operation, createdAt: stamp() }),
      create(db, "match_roster", rosterId, { matchId, playerKey, displayName: String(user.username || user.name || "Player").slice(0, 80), ign, slot, position, result: "PENDING", kills: 0, rank: 0, prizeWon: 0 }),
      update(db, "matches", matchId, { filledSlots: filled + 1 }),
      create(db, "wallet_operations", operation, { userId: uid, type: "MATCH_JOIN", status: "COMPLETED", amount: fee, result: { ok: true, matchId, slot }, createdAt: stamp() }),
    ];
    const remainingBefore = Math.max(0, capacity - filled);
    const remainingNow = Math.max(0, capacity - filled - 1);
    const thresholds = capacity === 48 ? [40, 25, 12, 5, 2, 1]
      : capacity === 20 ? [15, 10, 5, 2, 1]
      : capacity === 10 ? [7, 5, 3, 2, 1]
      : capacity === 4 ? [2, 1]
      : capacity === 2 ? [1] : [];
    for (const threshold of thresholds) {
      if (remainingBefore > threshold && remainingNow <= threshold) {
        const noticeId = "MATCH-SLOTS-" + matchId + "-" + threshold;
        const [notice, job] = await Promise.all([
          db.get("notifications", noticeId, tx), db.get("push_notifications", noticeId, tx),
        ]);
        const body = "Only " + remainingNow + " slot(s) left in " + String(match.title || matchId) + ". Join before registration closes!";
        if (!notice.exists) writes.push(create(db, "notifications", noticeId, {
          userId: "ALL", title: "⚠️ SLOTS RUNNING OUT", desc: body, cat: "MATCH",
          color: "cyan", matchId, read: false, createdAt: stamp(),
        }));
        if (!job.exists) writes.push(create(db, "push_notifications", noticeId, {
          title: "⚠️ SLOTS RUNNING OUT", body, target: "ALL", userIds: [],
          matchId, status: "PENDING", createdAt: stamp(), sourceEventId: noticeId,
        }));
      }
    }
    return { writes };
  });
  return { ok: true, matchId, slot };
}


async function adminSavePaymentMethod(db, claims, input) {
  admin(claims);
  const id = text(input.id || ("pm_" + crypto.randomUUID().replace(/-/g, "")), "payment method id", 80);
  const name = text(input.name, "payment method name", 60);
  const upiId = text(input.upiId, "UPI ID", 120).toLowerCase();
  if (!/^[a-z0-9._-]{2,80}@[a-z0-9.-]{2,40}$/.test(upiId)) fail(400, "Invalid UPI ID.");
  if (typeof input.active !== "boolean" || typeof input.isPrimary !== "boolean") fail(400, "Invalid payment method state.");
  const bankName = text(input.bankName || "", "bank name", 80, true);
  const accountName = text(input.accountName || "", "account name", 80, true);
  const accountNumber = text(input.accountNumber || "", "account number", 40, true);
  const ifsc = text(input.ifsc || "", "IFSC", 20, true).toUpperCase();
  await transaction(db, async (tx) => {
    const current = await db.get("deposit_payment_methods", id, tx);
    const all = await db.query("deposit_payment_methods", { limit: 100 }, tx);
    const writes = [];
    if (input.isPrimary && input.active) {
      for (const row of all) {
        if (row.id !== id && row.data.isPrimary === true) {
          writes.push(update(db, "deposit_payment_methods", row.id, { isPrimary: false, updatedAt: stamp(), updatedBy: claims.sub }));
        }
      }
    }
    const payload = { id, name, type: "UPI", upiId, bankName, accountName, accountNumber, ifsc,
      active: input.active, isPrimary: input.active && input.isPrimary,
      createdAt: current.exists ? (current.data.createdAt || stamp()) : stamp(),
      updatedAt: stamp(), updatedBy: claims.sub };
    writes.push(current.exists ? update(db, "deposit_payment_methods", id, payload) : create(db, "deposit_payment_methods", id, payload));
    return { writes };
  });
  return { ok: true, id };
}

async function adminDeactivatePaymentMethod(db, claims, input) {
  admin(claims);
  const id = text(input.id, "payment method id", 80);
  await transaction(db, async (tx) => {
    const current = await db.get("deposit_payment_methods", id, tx);
    if (!current.exists) fail(404, "Payment method not found.");
    return { writes: [update(db, "deposit_payment_methods", id, { active: false, isPrimary: false, updatedAt: stamp(), updatedBy: claims.sub })] };
  });
  return { ok: true, id };
}

async function getReferralStats(db, uid, claims) {
  player(claims);
  const rows = await db.query("referral_claims", queryEq("referrerUid", uid, 500));
  const indiaNow = Date.now() + 330 * 60000;
  const todayStart = Math.floor(indiaNow / 86400000) * 86400000 - 330 * 60000;
  let todayReferrals = 0, coinsEarned = 0, pendingReferrals = 0;
  for (const row of rows) {
    const createdAt = validDate(row.data.createdAt);
    if (createdAt && createdAt.getTime() >= todayStart) todayReferrals++;
    const status = String(row.data.status || "").toUpperCase();
    const bonus = amount(row.data.bonus || 0, "referral bonus");
    if (status === "REWARDED" && bonus > 0) coinsEarned += bonus;
    if (status === "PENDING") pendingReferrals++;
  }
  return { ok: true, totalReferrals: rows.length, todayReferrals, coinsEarned, pendingReferrals, truncated: rows.length === 500 };
}

async function submitDeposit(db, uid, claims, input) {
  player(claims);
  const operation = opId(input.operationId), value = amount(input.amount), rawUtr = text(input.utr, "UTR", 80), utr = rawUtr.toUpperCase();
  const screenshotBase64 = text(input.screenshotBase64, "screenshot", 800000), screenshotName = text(input.screenshotName || "Payment_Proof.jpg", "screenshotName", 100);
  const requestedMethodId = input.paymentMethodId == null || input.paymentMethodId === "" ? "legacy_default" : text(input.paymentMethodId, "paymentMethodId", 80);
  let paymentMethod;
  if (requestedMethodId === "legacy_default") {
    // Old APK compatibility: never trust a client-supplied payee for legacy requests.
    paymentMethod = { id: "legacy_default", name: "Legacy UPI", type: "UPI", upiId: "9763151620@ybl", bankName: "", accountName: "", accountNumber: "", ifsc: "" };
  } else {
    const methodSnap = await db.get("deposit_payment_methods", requestedMethodId);
    if (!methodSnap.exists || methodSnap.data.active !== true) fail(412, "Selected payment method is no longer available. Please refresh and try again.");
    const m = methodSnap.data;
    paymentMethod = { id: requestedMethodId, name: String(m.name || "UPI").slice(0, 60), type: "UPI",
      upiId: text(m.upiId, "configured UPI ID", 120).toLowerCase(), bankName: String(m.bankName || ""),
      accountName: String(m.accountName || ""), accountNumber: String(m.accountNumber || ""), ifsc: String(m.ifsc || "") };
  }
  if (value < 11 || value > 1000 || utr.length < 10 || !/^[A-Z0-9-]+$/.test(utr)) fail(400, "Deposit amount or UTR is invalid.");
  const utrHash = await hash(utr);
  await transaction(db, async (tx) => {
    const userSnap = await db.get("users", uid, tx);
    const opSnap = await db.get("wallet_operations", operation, tx);
    const utrSnap = await db.get("utr_claims", utrHash, tx);
    const legacyRequests = await db.query("deposit_requests", queryEq("utr", utr, 500), tx);
    const legacyDeposits = await db.query("deposits", queryEq("utr", utr, 500), tx);
    const legacyRequestsLower = await db.query("deposit_requests", queryEq("utr", utr.toLowerCase(), 500), tx);
    const legacyDepositsLower = await db.query("deposits", queryEq("utr", utr.toLowerCase(), 500), tx);
    const legacyRequestsExact = await db.query("deposit_requests", queryEq("utr", rawUtr, 500), tx);
    const legacyDepositsExact = await db.query("deposits", queryEq("utr", rawUtr, 500), tx);
    const limitSnap = await db.get("deposit_rate_limits", uid, tx);
    if (opSnap.exists) return { writes: [] };
    const user = docData(userSnap); if (!user) fail(412, "Player profile is missing."); active(user);
    if (utrSnap.exists || legacyRequests.length || legacyDeposits.length || legacyRequestsLower.length || legacyDepositsLower.length || legacyRequestsExact.length || legacyDepositsExact.length) fail(409, "This UTR has already been used.");
    const limit = windowState(docData(limitSnap), 8, "deposit");
    const payload = { userId: uid, userName: user.name || "Warrior", userPhone: user.phone || "", userEmail: user.email || "", amount: value, utr, screenshotBase64, hasScreenshot: true, screenshotName, paymentMethodId: paymentMethod.id, paymentMethodSnapshot: paymentMethod, status: "PENDING", timestamp: stamp(), createdAt: stamp(), operationId: operation };
    return { writes: [
      create(db, "deposit_requests", operation, payload),
      create(db, "deposits", operation, { userId: uid, userEmail: user.email || "", amount: value, utr, paymentMethodId: paymentMethod.id, paymentMethodSnapshot: paymentMethod, status: "PENDING", createdAt: stamp(), operationId: operation }),
      create(db, "utr_claims", utrHash, { userId: uid, requestId: operation, createdAt: stamp() }),
      setMerge(db, "deposit_rate_limits", uid, limit),
      create(db, "wallet_operations", operation, { userId: uid, type: "DEPOSIT_REQUEST", status: "PENDING", amount: value, createdAt: stamp() }),
    ] };
  });
  return { ok: true, requestId: operation };
}

async function submitWithdrawal(db, uid, claims, input) {
  player(claims);
  const operation = opId(input.operationId), value = amount(input.amount), upiId = text(input.upiId, "UPI ID", 120);
  if (value < 11 || value > 1000) fail(400, "Withdrawal amount must be between 11 and 1,000.");
  const fingerprint = await hash(uid + "|WITHDRAWAL|" + value + "|" + upiId.toUpperCase() + "|" + Math.floor(Date.now() / 120000));
  let requestId = operation;
  await transaction(db, async (tx) => {
    const userSnap = await db.get("users", uid, tx);
    const opSnap = await db.get("wallet_operations", operation, tx);
    const limitSnap = await db.get("withdrawal_rate_limits", uid, tx);
    const dedupSnap = await db.get("operation_dedup", fingerprint, tx);
    if (dedupSnap.exists) { requestId = dedupSnap.data.requestId || operation; return { writes: [] }; }
    if (opSnap.exists) return { writes: [] };
    const user = docData(userSnap); if (!user) fail(412, "Player profile is missing."); active(user);
    const limit = windowState(docData(limitSnap), 5, "withdrawal"), winning = amount(user.winningBalance || 0);
    if (winning < value) fail(412, "Insufficient winning balance.");
    return { writes: [
      update(db, "users", uid, { winningBalance: winning - value, totalBalance: totals(user) - value }),
      create(db, "withdrawals", operation, { userId: uid, userEmail: user.email || "", amount: value, upiId, status: "PENDING", createdAt: stamp(), operationId: operation }),
      create(db, "passbook", operation, { userId: uid, type: "WITHDRAWAL_REQUEST", amount: value, title: "Payout Request to " + upiId, operationId: operation, createdAt: stamp() }),
      setMerge(db, "withdrawal_rate_limits", uid, limit),
      create(db, "wallet_operations", operation, { userId: uid, type: "WITHDRAWAL_REQUEST", status: "PENDING", amount: value, createdAt: stamp() }),
      create(db, "operation_dedup", fingerprint, { userId: uid, requestId: operation, createdAt: stamp(), expireAt: new Date(Date.now() + 86400000) }),
    ] };
  });
  return { ok: true, requestId };
}

async function adminReviewDeposit(db, claims, input) {
  admin(claims);
  const id = text(input.requestId, "requestId"), decision = text(input.decision, "decision", 20).toUpperCase(), reason = String(input.reason || "").trim().slice(0, 500);
  if (!["APPROVE", "REJECT"].includes(decision)) fail(400, "Invalid deposit decision.");
  await transaction(db, async (tx) => {
    const reqSnap = await db.get("deposit_requests", id, tx);
    const opSnap = await db.get("wallet_operations", "DEP-REVIEW-" + id, tx);
    const mirrorSnap = await db.get("deposits", id, tx);
    if (!reqSnap.exists) fail(404, "Deposit request not found.");
    if (opSnap.exists) return { writes: [] };
    const req = reqSnap.data; if (String(req.status || "").toUpperCase() !== "PENDING") fail(412, "Deposit is no longer pending.");
    const legacyPassbook = await db.get("passbook", "DEP-" + id, tx);
    if (decision === "APPROVE" && legacyPassbook.exists) fail(412, "Legacy deposit passbook exists without a review marker; reconcile this record before approval.");
    const userSnap = await db.get("users", req.userId, tx); if (!userSnap.exists) fail(404, "Player profile not found.");
    const writes = [];
    if (decision === "APPROVE") {
      const user = userSnap.data, value = amount(req.amount);
      writes.push(update(db, "users", req.userId, { depositBalance: amount(user.depositBalance || 0) + value, totalBalance: totals(user) + value }));
      writes.push(create(db, "passbook", "DEP-" + id, { userId: req.userId, type: "DEPOSIT", amount: value, title: "Deposit Approved", operationId: "DEP-" + id, createdAt: stamp() }));
      writes.push(create(db, "notifications", "DEP-" + id, { userId: req.userId, title: "Deposit Approved", desc: value + " Coins have been added to your wallet.", cat: "WALLET", createdAt: stamp() }));
    }
    if (decision === "REJECT") writes.push(create(db, "notifications", "DEP-REJECT-" + id, {
      userId: req.userId, title: "Deposit Rejected",
      desc: "Your deposit request for " + amount(req.amount) + " Coins was rejected. " + reason,
      cat: "WALLET", createdAt: stamp(),
    }));
    writes.push(create(db, "push_notifications", "DEP-PUSH-" + id, {
      userIds: [req.userId], target: "USERS",
      title: decision === "APPROVE" ? "Deposit Approved" : "Deposit Rejected",
      body: decision === "APPROVE"
        ? amount(req.amount) + " Coins have been added to your wallet."
        : "Your deposit request for " + amount(req.amount) + " Coins was rejected. " + reason,
      matchId: null, status: "PENDING", createdAt: stamp(), sourceEventId: "DEP-PUSH-" + id,
    }));
    const status = decision === "APPROVE" ? "APPROVED" : "REJECTED";
    writes.push(update(db, "deposit_requests", id, { status, reviewedAt: stamp(), reviewReason: reason, rejectReason: decision === "REJECT" ? reason : "" }));
    const mirrorPatch = { status, reviewedAt: stamp(), reviewReason: reason, rejectReason: decision === "REJECT" ? reason : "" };
    writes.push(mirrorSnap.exists ? update(db, "deposits", id, mirrorPatch) : create(db, "deposits", id, { userId: req.userId, amount: req.amount, utr: req.utr || "", ...mirrorPatch }));
    writes.push(create(db, "wallet_operations", "DEP-REVIEW-" + id, { userId: req.userId, type: "DEPOSIT_" + decision, amount: req.amount, createdAt: stamp() }));
    return { writes };
  });
  return { ok: true };
}

async function adminReviewWithdrawal(db, claims, input) {
  admin(claims);
  const id = text(input.requestId, "requestId"), decision = text(input.decision, "decision", 20).toUpperCase(), reason = String(input.reason || "").trim().slice(0, 500);
  if (!["APPROVE", "REJECT"].includes(decision)) fail(400, "Invalid withdrawal decision.");
  await transaction(db, async (tx) => {
    const reqSnap = await db.get("withdrawals", id, tx);
    const opSnap = await db.get("wallet_operations", "WDR-REVIEW-" + id, tx);
    if (!reqSnap.exists) fail(404, "Withdrawal request not found.");
    if (opSnap.exists) return { writes: [] };
    const req = reqSnap.data; if (String(req.status || "").toUpperCase() !== "PENDING") fail(412, "Withdrawal is no longer pending.");
    const legacyRefund = await db.get("passbook", "WDR-REFUND-" + id, tx);
    if (decision === "REJECT" && legacyRefund.exists) fail(412, "Legacy withdrawal refund passbook exists without a review marker; reconcile this record before rejection.");
    const userSnap = await db.get("users", req.userId, tx); if (!userSnap.exists) fail(404, "Player profile not found.");
    const value = amount(req.amount), writes = [];
    if (decision === "REJECT") {
      const user = userSnap.data;
      writes.push(update(db, "users", req.userId, { winningBalance: amount(user.winningBalance || 0) + value, totalBalance: totals(user) + value }));
      writes.push(create(db, "passbook", "WDR-REFUND-" + id, { userId: req.userId, type: "WITHDRAWAL_REFUND", amount: value, title: "Withdrawal Rejected - Refund", operationId: "WDR-REFUND-" + id, createdAt: stamp() }));
    }
    writes.push(update(db, "withdrawals", id, { status: decision === "APPROVE" ? "COMPLETED" : "REJECTED", reviewedAt: stamp(), reviewReason: reason, rejectReason: decision === "REJECT" ? reason : "" }));
    writes.push(create(db, "notifications", "WDR-" + id, { userId: req.userId, title: decision === "APPROVE" ? "Withdrawal Approved" : "Withdrawal Rejected", desc: decision === "APPROVE" ? "Your withdrawal of " + value + " Coins has been processed." : "Your withdrawal was rejected and " + value + " Coins refunded. " + reason, cat: "WALLET", createdAt: stamp() }));
    writes.push(create(db, "push_notifications", "WDR-PUSH-" + id, {
      userIds: [req.userId], target: "USERS",
      title: decision === "APPROVE" ? "Withdrawal Approved" : "Withdrawal Rejected",
      body: decision === "APPROVE"
        ? "Your withdrawal of " + value + " Coins has been processed."
        : "Your withdrawal was rejected and " + value + " Coins refunded. " + reason,
      matchId: null, status: "PENDING", createdAt: stamp(), sourceEventId: "WDR-PUSH-" + id,
    }));
    writes.push(create(db, "wallet_operations", "WDR-REVIEW-" + id, { userId: req.userId, type: "WITHDRAWAL_" + decision, amount: value, createdAt: stamp() }));
    return { writes };
  });
  return { ok: true };
}

async function getMatchSecret(db, uid, claims, input) {
  player(claims);
  const matchId = text(input.matchId, "matchId");
  const userSnap = await db.get("users", uid);
  const matchSnap = await db.get("matches", matchId);
  const entrySnap = await db.get("match_entries", matchId + "__user_" + uid);
  const legacy = await db.query("match_entries", { where: { compositeFilter: { op: "AND", filters: [
    { fieldFilter: { field: { fieldPath: "matchId" }, op: "EQUAL", value: { stringValue: matchId } } },
    { fieldFilter: { field: { fieldPath: "userId" }, op: "EQUAL", value: { stringValue: uid } } },
  ] } }, limit: 1 });
  const secretSnap = await db.get("match_secrets", matchId);
  if (!userSnap.exists) fail(412, "Player profile is missing."); active(userSnap.data);
  if (!matchSnap.exists || !((entrySnap.exists && entrySnap.data.userId === uid) || legacy.length)) fail(403, "You have not joined this match.");
  const match = matchSnap.data, status = String(match.status || "").toUpperCase();
  if (!["UPCOMING", "ONGOING"].includes(status) || match.isDeleted === true) fail(412, "Room details are not available for this match.");
  const start = Date.parse(match.scheduledAt || "");
  if (!Number.isFinite(start)) fail(412, "Match schedule is not configured.");
  if (Date.now() < start - 300000 || Date.now() > start + 300000) fail(403, "Room details are available only from 5 minutes before until 5 minutes after match start.");
  if (!secretSnap.exists) fail(404, "Room details have not been published yet.");
  return { roomId: secretSnap.data.roomId, roomPassword: secretSnap.data.roomPassword };
}

async function adminGetMatchSecret(db, claims, input) {
  admin(claims); const id = text(input.matchId, "matchId");
  const match = await db.get("matches", id);
  const secret = await db.get("match_secrets", id);
  if (!match.exists) fail(404, "Match not found.");
  return secret.exists ? { roomId: String(secret.data.roomId || ""), roomPassword: String(secret.data.roomPassword || ""), configured: true } : { roomId: "", roomPassword: "", configured: false };
}

async function adminSaveMatchSecrets(db, claims, input) {
  admin(claims); const id = text(input.matchId, "matchId"), roomId = text(input.roomId, "roomId", 100), roomPassword = text(input.roomPassword, "roomPassword", 100);
  await transaction(db, async (tx) => {
    const match = await db.get("matches", id, tx); if (!match.exists) fail(404, "Match not found.");
    const secret = await db.get("match_secrets", id, tx);
    const roomJob = await db.get("room_ready_jobs", id, tx);
    const scheduledAt = validDate(match.data.scheduledAt)
      || parseLegacyMatchSchedule(match.data.matchTime, match.data.createdAt);
    const writes = [
      secret.exists
        ? update(db, "match_secrets", id, { matchId: id, roomId, roomPassword, updatedAt: stamp(), updatedBy: claims.sub })
        : create(db, "match_secrets", id, { matchId: id, roomId, roomPassword, updatedAt: stamp(), updatedBy: claims.sub }),
      setMerge(db, "room_ready_jobs", id, {
        matchId: id, status: "PENDING", scheduledAt, attempts: 0,
        createdAt: roomJob.data?.createdAt || stamp(), updatedAt: stamp(),
      }),
    ];
    if (!validDate(match.data.scheduledAt) && scheduledAt) {
      writes.push(update(db, "matches", id, { scheduledAt, scheduleBackfilledAt: stamp() }));
    }
    return { writes };
  });
  return { ok: true };
}

async function adminSetUserBlocked(db, claims, input) {
  admin(claims); const uid = text(input.userId, "userId", 128);
  if (typeof input.blocked !== "boolean") fail(400, "blocked must be a boolean.");
  const reason = String(input.reason || "").trim().slice(0, 300);
  if (input.blocked && !reason) fail(400, "A block reason is required.");
  await transaction(db, async (tx) => {
    const user = await db.get("users", uid, tx); if (!user.exists) fail(404, "Player not found.");
    if (user.data.role === "admin" || user.data.isAdmin === true) fail(412, "Admin accounts cannot be blocked from the player panel.");
    const boardId = await hash(uid);
    const writes = [update(db, "users", uid, input.blocked
      ? { isBlocked: true, blockReason: reason, blockedAt: stamp(), blockedBy: claims.sub }
      : { isBlocked: false, blockReason: "", blockedAt: null, blockedBy: "" })];
    if (input.blocked) {
      const board = await db.get("leaderboard", boardId, tx);
      if (board.exists) writes.push(db.deleteWrite("leaderboard", boardId));
    } else {
      writes.push(setMerge(db, "leaderboard", boardId, {
        displayName: String(user.data.username || user.data.name || "Player").slice(0, 80),
        totalKills: Number(user.data.totalKills || 0),
        totalWonCoins: Number(user.data.totalWonCoins || 0),
        updatedAt: stamp(),
      }));
    }
    return { writes };
  });
  return { ok: true };
}

async function adminAdjustWallet(db, claims, input) {
  admin(claims);
  const uid = text(input.userId, "userId", 128), bucket = text(input.bucket, "bucket", 30), delta = Number(input.delta), reason = text(input.reason, "reason", 200), operation = opId(input.operationId);
  if (!["depositBalance", "winningBalance", "systemBalance"].includes(bucket) || !Number.isFinite(delta) || delta === 0 || Math.abs(delta) > 100000) fail(400, "Invalid wallet adjustment.");
  const fingerprint = await hash(claims.sub + "|ADMIN_ADJUST|" + uid + "|" + bucket + "|" + delta + "|" + reason + "|" + Math.floor(Date.now() / 120000));
  await transaction(db, async (tx) => {
    const user = await db.get("users", uid, tx);
    const op = await db.get("wallet_operations", operation, tx);
    const dedup = await db.get("operation_dedup", fingerprint, tx);
    if (op.exists || dedup.exists) return { writes: [] };
    if (!user.exists) fail(404, "Player not found.");
    const next = amount(user.data[bucket] || 0) + delta; if (next < 0) fail(412, "Adjustment would make wallet balance negative.");
    return { writes: [
      update(db, "users", uid, { [bucket]: next, totalBalance: totals(user.data) + delta }),
      create(db, "passbook", operation, { userId: uid, type: delta > 0 ? "ADMIN_CREDIT" : "ADMIN_DEBIT", amount: Math.abs(delta), delta, title: reason, operationId: operation, createdAt: stamp() }),
      create(db, "wallet_operations", operation, { userId: uid, type: "ADMIN_ADJUSTMENT", status: "COMPLETED", amount: delta, bucket, reason, actorUid: claims.sub, createdAt: stamp() }),
      create(db, "operation_dedup", fingerprint, { userId: uid, operationId: operation, createdAt: stamp(), expireAt: new Date(Date.now() + 86400000) }),
    ] };
  });
  return { ok: true };
}

async function adminCancelMatch(db, claims, input) {
  admin(claims); const matchId = text(input.matchId, "matchId"), reason = text(input.reason, "reason", 500);
  let alreadyCancelled = false, matchBefore = null;
  await transaction(db, async (tx) => {
    const match = await db.get("matches", matchId, tx); if (!match.exists) fail(404, "Match not found.");
    matchBefore = match.data;
    const status = String(match.data.status || "").toUpperCase();
    if (status === "CANCELLED") { alreadyCancelled = true; return { writes: [] }; }
    if (status === "RESULTED") fail(412, "A resulted match cannot be cancelled.");
    const writes = [];
    if (status !== "CANCELLING") writes.push(update(db, "matches", matchId, {
      status: "CANCELLING", cancelReason: reason, cancellationStartedAt: stamp(),
    }));
    const scheduled = validDate(match.data.scheduledAt)?.getTime()
      || parseLegacyMatchSchedule(match.data.matchTime, match.data.createdAt)?.getTime() || 0;
    const startJob = await db.get("match_start_jobs", matchId, tx);
    if (startJob.exists && startJob.data.status === "PENDING") {
      writes.push(update(db, "match_start_jobs", matchId, { status: "CANCELLED", cancelledAt: stamp() }));
    }
    if (scheduled) {
      const startId = "MATCH-START-" + matchId + "-" + scheduled;
      const [job, notice] = await Promise.all([
        db.get("push_notifications", startId, tx), db.get("notifications", startId, tx),
      ]);
      if (job.exists && job.data.status === "PENDING") {
        writes.push(update(db, "push_notifications", startId, { status: "CANCELLED", cancelledAt: stamp() }));
        if (notice.exists) writes.push(db.deleteWrite("notifications", startId));
      }
    }
    return { writes };
  });
  if (alreadyCancelled) {
    const cancelledSchedule = validDate(matchBefore?.scheduledAt)?.getTime()
      || parseLegacyMatchSchedule(matchBefore?.matchTime, matchBefore?.createdAt)?.getTime() || 0;
    await cancelPendingStartNotice(db, matchId, cancelledSchedule);
    const priorEntries = await db.query("match_entries", queryEq("matchId", matchId, 300));
    const priorIds = [...new Set(priorEntries.map((row) => row.data.userId).filter(Boolean))];
    await queuePrivateMatchPush(db, "MATCH-CANCELLED-PUSH-" + matchId, priorIds,
      "❌ MATCH CANCELLED — REFUND UPDATE",
      "Match " + String(matchBefore?.title || matchId) + " was cancelled. Check your wallet history for the entry fee refund.", matchId);
    await queueGlobalMatchNotice(db, "MATCH-CANCELLED-" + matchId, "❌ MATCH CANCELLED",
      "Match " + String(matchBefore?.title || matchId) + " has been cancelled. Joined players will receive their refund details privately.", matchId);
    return { ok: true, refundedParticipants: 0, alreadyCancelled: true };
  }
  const entries = await db.query("match_entries", queryEq("matchId", matchId, 300));
  if (entries.length >= 300) fail(412, "Match has 300 or more entry documents; paginated reconciliation is required before cancellation.");
  const byUid = new Map();
  for (const row of entries) {
    const d = row.data, w = d.walletDebit;
    if (!d.userId || !w || !Number.isFinite(Number(w.system)) || !Number.isFinite(Number(w.deposit)) || !Number.isFinite(Number(w.winning))) fail(412, "A legacy match entry lacks a valid walletDebit breakdown; reconcile before cancellation.");
    const debitRecord = { system: amount(w.system), deposit: amount(w.deposit), winning: amount(w.winning) };
    const old = byUid.get(d.userId);
    if (old && (old.system !== debitRecord.system || old.deposit !== debitRecord.deposit || old.winning !== debitRecord.winning)) fail(412, "Conflicting duplicate debit records; reconcile before cancellation.");
    byUid.set(d.userId, debitRecord);
  }
  const refundUids = [...byUid.keys()];
  for (let offset = 0; offset < refundUids.length; offset += 100) {
    const chunk = refundUids.slice(offset, offset + 100);
    let committed = false;
    for (let attempt = 0; attempt < 3 && !committed; attempt++) {
      const refundIds = chunk.map((uid) => matchId + "-" + uid);
      const [users, refunds] = await Promise.all([
        db.batchGet("users", chunk),
        db.batchGet("refund_operations", refundIds),
      ]);
      const userById = new Map(users.filter((row) => row.exists).map((row) => [row.id, row]));
      const refundById = new Set(refunds.filter((row) => row.exists).map((row) => row.id));
      const writes = [];
      for (const uid of chunk) {
        if (refundById.has(matchId + "-" + uid)) continue;
        const user = userById.get(uid);
        if (!user) fail(404, "Player not found: " + uid);
        const d = byUid.get(uid), total = d.system + d.deposit + d.winning, u = user.data;
        writes.push(
          db.updateWrite("users", uid, {
            systemBalance: amount(u.systemBalance || 0) + d.system,
            depositBalance: amount(u.depositBalance || 0) + d.deposit,
            winningBalance: amount(u.winningBalance || 0) + d.winning,
            totalBalance: totals(u) + total,
          }, { merge: true, updateTime: user.updateTime }),
          create(db, "refund_operations", matchId + "-" + uid, { matchId, userId: uid, amount: total, createdAt: stamp() }),
          create(db, "passbook", "CANCEL-" + matchId + "-" + uid, {
            userId: uid, type: "MATCH_CANCELLED", amount: total,
            title: "Match Cancelled - Entry Fee Refunded", reason,
            operationId: "CANCEL-" + matchId + "-" + uid, createdAt: stamp(),
          }),
          create(db, "notifications", "CANCEL-" + matchId + "-" + uid, {
            userId: uid, title: "Match Cancelled",
            desc: "Match " + matchId + " cancelled. " + total + " Coins refunded.",
            createdAt: stamp(),
          }),
        );
      }
      if (!writes.length) { committed = true; break; }
      try {
        await db.commit(writes);
        committed = true;
      } catch (error) {
        if (![400, 409].includes(error.status) || attempt === 2) throw error;
      }
    }
    if (!committed) fail(503, "Refund batch could not be committed; retry cancellation safely.");
  }
  await transaction(db, async (tx) => {
    const match = await db.get("matches", matchId, tx); if (!match.exists) fail(404, "Match not found.");
    if (String(match.data.status || "").toUpperCase() === "CANCELLED") return { writes: [] };
    if (String(match.data.status || "").toUpperCase() !== "CANCELLING") fail(412, "Match cancellation state changed unexpectedly.");
    return { writes: [update(db, "matches", matchId, { status: "CANCELLED", cancelReason: reason, cancelledAt: stamp() })] };
  });
  const cancelledSchedule = validDate(matchBefore?.scheduledAt)?.getTime()
    || parseLegacyMatchSchedule(matchBefore?.matchTime, matchBefore?.createdAt)?.getTime() || 0;
  await cancelPendingStartNotice(db, matchId, cancelledSchedule);
  await queuePrivateMatchPush(db, "MATCH-CANCELLED-PUSH-" + matchId, [...byUid.keys()],
    "❌ MATCH CANCELLED — REFUND UPDATE",
    "Match " + String(matchBefore?.title || matchId) + " was cancelled. Check your wallet history for the entry fee refund.", matchId);
  const globalId = "MATCH-CANCELLED-" + matchId;
  await queueGlobalMatchNotice(db, globalId, "❌ MATCH CANCELLED",
    "Match " + String(matchBefore?.title || matchId) + " has been cancelled. Joined players will receive their refund details privately.", matchId);
  return { ok: true, refundedParticipants: byUid.size };
}

async function adminSettleMatch(db, claims, input) {
  admin(claims); const matchId = text(input.matchId, "matchId"), note = String(input.resultNote || "").trim().slice(0, 500);
  if (!Array.isArray(input.results) || input.results.length > 100) fail(400, "Invalid results payload.");
  const results = new Map();
  for (const row of input.results) {
    const uid = text(row.userId, "result userId", 128), kills = Number(row.kills), rank = Number(row.rank), prize = amount(row.prize, "prize");
    if (!Number.isInteger(kills) || kills < 0 || kills > 1000 || !Number.isInteger(rank) || rank < 0 || rank > 1000 || results.has(uid)) fail(400, "Invalid or duplicate player result.");
    results.set(uid, { kills, rank, prize });
  }
  let matchScheduleMs = 0;
  await transaction(db, async (tx) => {
    const match = await db.get("matches", matchId, tx);
    const settled = await db.get("result_settlements", matchId, tx);
    const entries = await db.query("match_entries", queryEq("matchId", matchId, 300), tx);
    if (!match.exists) fail(404, "Match not found.");
    if (settled.exists) {
      // Safe legacy repair: never credit wallets or rewrite passbook on an already-settled match.
      // Rebuild the result projection inputs exclusively from the persisted match entries.
      const groupedLegacy = new Map();
      for (const entry of entries) {
        const uid = entry.data.userId;
        if (!uid) continue;
        if (!groupedLegacy.has(uid)) groupedLegacy.set(uid, []);
        groupedLegacy.get(uid).push(entry);
      }
      const repairWrites = [];
      results.clear();
      const repairUsers = await db.batchGet("users", [...groupedLegacy.keys()], tx);
      const repairUserById = new Map(repairUsers.filter((row) => row.exists).map((row) => [row.id, row]));
      for (const [uid, docs] of groupedLegacy) {
        const row = docs[0].data;
        const kills = Number(row.kills), rank = Number(row.rank), prize = amount(row.prizeWon || 0, "stored prize");
        if (!Number.isInteger(kills) || kills < 0 || !Number.isInteger(rank) || rank < 0 ||
            docs.some((doc) => Number(doc.data.kills) !== kills || Number(doc.data.rank) !== rank || amount(doc.data.prizeWon || 0) !== prize)) {
          fail(412, "Stored result rows are incomplete or inconsistent; manual reconciliation is required.");
        }
        results.set(uid, { kills, rank, prize });
        const userSnap = repairUserById.get(uid);
        if (!userSnap) fail(404, "Player not found: " + uid);
        const u = userSnap.data, playerKey = await hash(matchId + "|" + uid);
        const rosterId = matchId + "__" + playerKey;
        repairWrites.push(update(db, "users", uid, {
          joinedMatches: [...new Set([...(Array.isArray(u.joinedMatches) ? u.joinedMatches : []), matchId])],
        }));
        repairWrites.push(setMerge(db, "match_roster", rosterId, {
          matchId, playerKey,
          displayName: String(u.username || u.name || "Player").slice(0, 80),
          ign: String(row.ign || "Player").slice(0, 80),
          slot: Number(row.slot || 0), position: String(row.position || ""),
          kills, prizeWon: prize, result: rank === 1 ? "WIN" : "LOSS", rank,
        }));
      }
      return { writes: repairWrites };
    }
    matchScheduleMs = validDate(match.data.scheduledAt)?.getTime()
      || parseLegacyMatchSchedule(match.data.matchTime, match.data.createdAt)?.getTime() || 0;
    const status = String(match.data.status || "").toUpperCase();
    if (status === "RESULTED") fail(412, "Legacy RESULTED match without settlement marker; reconcile before retrying.");
    if (["CANCELLED", "CANCELLING"].includes(status)) fail(412, "Cancelled or cancelling match cannot be settled.");
    const grouped = new Map();
    for (const entry of entries) { const uid = entry.data.userId; if (!uid) continue; if (!grouped.has(uid)) grouped.set(uid, []); grouped.get(uid).push(entry); }
    if (entries.length >= 300) fail(412, "Match has 300 or more entry documents; reconcile before settlement.");
    if (grouped.size > 80 || grouped.size !== results.size) fail(400, "Provide exactly one result for every joined player (maximum 80).");
    for (const uid of grouped.keys()) if (!results.has(uid)) fail(400, "Missing result for " + uid + ".");
    const writes = [];
    const participantIds = [...grouped.keys()];
    const claimDocs = await db.batchGet("referral_claims", participantIds, tx);
    const claimById = new Map(claimDocs.filter((row) => row.exists).map((row) => [row.id, row]));
    const referralUids = [...new Set(participantIds.map((uid) => String(claimById.get(uid)?.data.referrerUid || ""))
      .filter((uid) => uid && !participantIds.includes(uid)))];
    const allUserIds = [...new Set([...participantIds, ...referralUids])];
    const userDocs = await db.batchGet("users", allUserIds, tx);
    const userById = new Map(userDocs.filter((row) => row.exists).map((row) => [row.id, row]));
    const referralCredits = new Map();
    const pendingReferralRewards = [];
    for (const uid of participantIds) {
      const claim = claimById.get(uid);
      if (!claim || claim.data.status !== "PENDING" || !claim.data.referrerUid || claim.data.referrerUid === uid) continue;
      const referrerUid = String(claim.data.referrerUid);
      const referrer = userById.get(referrerUid);
      if (!referrer || referrer.data.isBlocked === true || referrer.data.role === "admin" || referrer.data.isAdmin === true) continue;
      referralCredits.set(referrerUid, (referralCredits.get(referrerUid) || 0) + 5);
      pendingReferralRewards.push({ referredUid: uid, referrerUid, claim });
    }
    const participantUsers = new Map();
    for (const uid of participantIds) {
      const user = userById.get(uid);
      if (!user) fail(404, "Player not found: " + uid);
      participantUsers.set(uid, user.data);
    }
    for (const [uid, docs] of grouped) {
      const u = participantUsers.get(uid), r = results.get(uid), playerKey = await hash(matchId + "|" + uid);
      const rosterId = matchId + "__" + playerKey, won = r.rank === 1, hasPrize = r.prize > 0;
      const joinedMatches = [...new Set([...(Array.isArray(u.joinedMatches) ? u.joinedMatches : []), matchId])];
      const referralBonus = referralCredits.get(uid) || 0;
      const nextKills = Number(u.totalKills || 0) + r.kills;
      const nextWonCoins = amount(u.totalWonCoins ?? u.winningBalance ?? 0) + r.prize;
      writes.push(update(db, "users", uid, { winningBalance: amount(u.winningBalance || 0) + r.prize + referralBonus, totalBalance: totals(u) + r.prize + referralBonus, totalWonCoins: nextWonCoins, totalKills: nextKills, totalWins: Number(u.totalWins || 0) + (won ? 1 : 0), joinedMatches }));
      const publicBoardId = await hash(uid);
      if (u.isBlocked !== true && u.role !== "admin" && u.isAdmin !== true) {
        writes.push(setMerge(db, "leaderboard", publicBoardId, {
          displayName: String(u.username || u.name || "Player").slice(0, 80),
          totalKills: nextKills, totalWonCoins: nextWonCoins, updatedAt: stamp(),
        }));
      } else {
        writes.push(db.deleteWrite("leaderboard", publicBoardId));
      }
      for (const entry of docs) writes.push(update(db, "match_entries", entry.id, { kills: r.kills, prizeWon: r.prize, result: won ? "WIN" : "LOSS", rank: r.rank, resultPublishedAt: stamp() }));
      writes.push(setMerge(db, "match_roster", rosterId, { matchId, playerKey, displayName: String(u.username || u.name || "Player").slice(0, 80), ign: String(docs[0].data.ign || "Player").slice(0, 80), slot: Number(docs[0].data.slot || 0), position: String(docs[0].data.position || ""), kills: r.kills, prizeWon: r.prize, result: won ? "WIN" : "LOSS", rank: r.rank }));
      // Trusted projection is written only by this server-side settlement path.
      if (hasPrize) {
        writes.push(create(db, "passbook", "WIN-" + matchId + "-" + uid, { userId: uid, type: "MATCH_WON", amount: r.prize, title: "Prize Won: " + (match.data.title || matchId), operationId: "WIN-" + matchId + "-" + uid, createdAt: stamp() }));
      }
      writes.push(create(db, "notifications", "RESULT-" + matchId + "-" + uid, {
        userId: uid, title: "Match Result Published!",
        desc: "Your result for " + (match.data.title || matchId) + " is ready. Rank: " + r.rank + ", Kills: " + r.kills + ", Prize: " + r.prize + " Coins.",
        cat: "RESULT", color: hasPrize ? "green" : "cyan", createdAt: stamp(),
      }));
      writes.push(create(db, "push_notifications", "RESULT-PUSH-" + matchId + "-" + uid, {
        userIds: [uid], target: "USERS", title: "🏆 MATCH RESULT PUBLISHED",
        body: "Your match result, rank, kills and prize details are now available in Battle Arena.",
        matchId, status: "PENDING", createdAt: stamp(), sourceEventId: "RESULT-PUSH-" + matchId + "-" + uid,
      }));
    }
    for (const reward of pendingReferralRewards) {
      const claim = reward.claim.data;
      writes.push(update(db, "referral_claims", reward.referredUid, {
        status: "REWARDED", bonus: 5, rewardMatchId: matchId, rewardedAt: stamp(),
      }));
      writes.push(create(db, "passbook", "REF-" + reward.referredUid, {
        userId: reward.referrerUid, type: "REFERRAL_BONUS", amount: 5,
        title: "Referral Bonus from " + String(claim.referredName || reward.referredUid),
        operationId: "REF-" + reward.referredUid, matchId, createdAt: stamp(),
      }));
      writes.push(create(db, "notifications", "REF-REWARD-" + reward.referredUid, {
        userId: reward.referrerUid, title: "Referral Reward!",
        desc: "You earned 5 Coins because " + String(claim.referredName || reward.referredUid) + " completed their first match.",
        cat: "WALLET", createdAt: stamp(),
      }));
      writes.push(create(db, "push_notifications", "REF-PUSH-" + reward.referredUid, {
        userIds: [reward.referrerUid], target: "USERS", title: "🎁 REFERRAL REWARD",
        body: "You earned 5 Coins because your referred player completed their first match.",
        matchId, status: "PENDING", createdAt: stamp(), sourceEventId: "REF-PUSH-" + reward.referredUid,
      }));
    }
    for (const [referrerUid, credit] of referralCredits) {
      if (grouped.has(referrerUid)) continue;
      const referrer = userById.get(referrerUid);
      if (!referrer) continue;
      const u = referrer.data;
      writes.push(update(db, "users", referrerUid, {
        winningBalance: amount(u.winningBalance || 0) + credit,
        totalBalance: totals(u) + credit,
      }));
    }
    const resultAt = stamp();
    const resultTimeDisplay = formatResultTimeIndia(resultAt);
    const scheduledAt = validDate(match.data.scheduledAt);
    const matchTimeDisplay = scheduledAt ? formatResultTimeIndia(scheduledAt) : match.data.matchTime;
    const startJob = await db.get("match_start_jobs", matchId, tx);
    if (startJob.exists && startJob.data.status === "PENDING") {
      writes.push(update(db, "match_start_jobs", matchId, { status: "CANCELLED", cancelledAt: stamp() }));
    }
    if (matchScheduleMs) {
      const startId = "MATCH-START-" + matchId + "-" + matchScheduleMs;
      const [startJob, startNotice] = await Promise.all([
        db.get("push_notifications", startId, tx), db.get("notifications", startId, tx),
      ]);
      if (startJob.exists && startJob.data.status === "PENDING") {
        writes.push(update(db, "push_notifications", startId, { status: "CANCELLED", cancelledAt: stamp() }));
        if (startNotice.exists) writes.push(db.deleteWrite("notifications", startId));
      }
    }
    writes.push(update(db, "matches", matchId, {
      status: "RESULTED",
      ...(typeof matchTimeDisplay === "string" && matchTimeDisplay ? { matchTime: matchTimeDisplay } : {}),
      resultTime: resultTimeDisplay, resultNote: note, updatedAt: resultAt,
    }));
    writes.push(create(db, "result_settlements", matchId, { matchId, status: "SETTLED", resultCount: results.size, settledAt: stamp(), settledBy: claims.sub }));
    return { writes };
  });
  await cancelPendingStartNotice(db, matchId, matchScheduleMs);
  // Trusted analytics projection is applied in bounded, idempotent batches.
  const settlement = await db.get("result_settlements", matchId);
  let projectionPending = false;
  try {
  if (settlement.exists && settlement.data.status === "SETTLED") {
    const resultRows = [...results.entries()];
    for (let offset = 0; offset < resultRows.length; offset += 40) {
      const chunk = resultRows.slice(offset, offset + 40);
      let projected = false;
      for (let attempt = 0; attempt < 3 && !projected; attempt++) {
        const uids = chunk.map(([uid]) => uid);
        const [leaderboardIds, markerIds] = await Promise.all([
          Promise.all(uids.map((uid) => hash(uid))),
          Promise.resolve(uids.map((uid) => matchId + "-" + uid)),
        ]);
        const [markers, users, boards] = await Promise.all([
          db.batchGet("trusted_leaderboard_settlements", markerIds),
          db.batchGet("users", uids),
          db.batchGet("trusted_leaderboard", leaderboardIds),
        ]);
        const markerSet = new Set(markers.filter((row) => row.exists).map((row) => row.id));
        const userById = new Map(users.filter((row) => row.exists).map((row) => [row.id, row]));
        const boardById = new Map(boards.filter((row) => row.exists).map((row) => [row.id, row]));
        const writes = [];
        for (let i = 0; i < chunk.length; i++) {
          const [uid, result] = chunk[i], markerId = markerIds[i], leaderboardId = leaderboardIds[i];
          if (markerSet.has(markerId)) continue;
          const user = userById.get(uid);
          if (!user) fail(404, "Player not found: " + uid);
          const prior = boardById.get(leaderboardId);
          const won = result.rank === 1, u = user.data;
          const projection = {
            userId: uid, displayName: String(u.username || u.name || "Player").slice(0, 80),
            totalKills: Number(prior?.data.totalKills || 0) + result.kills,
            totalWonCoins: amount(prior?.data.totalWonCoins || 0) + result.prize,
            totalWins: Number(prior?.data.totalWins || 0) + (won ? 1 : 0),
            updatedAt: stamp(),
          };
          writes.push(prior
            ? db.updateWrite("trusted_leaderboard", leaderboardId, projection, { merge: true, updateTime: prior.updateTime })
            : create(db, "trusted_leaderboard", leaderboardId, projection));
          writes.push(create(db, "trusted_leaderboard_settlements", markerId, {
            matchId, userId: uid, status: "PROJECTED", projectedAt: stamp(),
          }));
        }
        if (!writes.length) { projected = true; break; }
        try {
          await db.commit(writes);
          projected = true;
        } catch (error) {
          if (![400, 409].includes(error.status) || attempt === 2) {
            projectionPending = true;
            projected = true;
            console.error("[adminSettleMatch] trusted projection pending", {
              matchId, message: String(error?.message || error).slice(0, 300),
            });
          }
        }
      }
      if (!projected) projectionPending = true;
    }
  }
  } catch (error) {
    projectionPending = true;
    console.error("[adminSettleMatch] trusted projection pending", {
      matchId, message: String(error?.message || error).slice(0, 300),
    });
  }
  return { ok: true, projectionPending };
}


const RESULT_TIME_MIGRATION_ID = "result_time_backfill_v2";
function isRelativeResultTime(value) {
  return typeof value === "string" && (value.toLowerCase().includes("today") || value.toLowerCase().includes("yesterday"));
}
function validDate(value) {
  if (value instanceof Date && Number.isFinite(value.getTime())) return value;
  if (typeof value === "string" || typeof value === "number") {
    const parsed = new Date(value);
    if (Number.isFinite(parsed.getTime())) return parsed;
  }
  return null;
}

// Repair both date fields used by the existing APK:
// Resulted match cards display matchTime, while My Matches history displays resultTime.
export async function backfillRelativeResultTimes(db) {
  const lock = await transaction(db, async (tx) => {
    const marker = await db.get("system_migrations", RESULT_TIME_MIGRATION_ID, tx);
    const data = marker.data || {};
    if (["COMPLETED", "COMPLETED_WITH_SKIPS"].includes(data.status)) {
      return { writes: [], skip: "completed" };
    }
    const leaseUntil = validDate(data.leaseUntil);
    if (leaseUntil && leaseUntil.getTime() > Date.now()) return { writes: [], skip: "running" };
    return {
      writes: [setMerge(db, "system_migrations", RESULT_TIME_MIGRATION_ID, {
        status: "RUNNING", leaseUntil: new Date(Date.now() + 4 * 60000), updatedAt: stamp(),
      })],
      cursor: data.lastId || null,
      scannedTotal: Number(data.scannedTotal || 0),
      updatedTotal: Number(data.updatedTotal || 0),
      skippedTotal: Number(data.skippedTotal || 0),
    };
  });
  if (lock.result.skip === "completed") return { alreadyCompleted: true, updated: 0, skipped: 0 };
  if (lock.result.skip === "running") return { alreadyRunning: true, updated: 0, skipped: 0 };

  const query = {
    where: { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "RESULTED" } } },
    orderBy: [{ field: { fieldPath: "__name__" }, direction: "ASCENDING" }],
    limit: 200,
  };
  if (lock.result.cursor) {
    query.startAt = { values: [{ referenceValue: docReference(db, "matches", lock.result.cursor) }], before: false };
  }
  const matches = await db.query("matches", query);
  if (!matches.length) {
    await db.commit([setMerge(db, "system_migrations", RESULT_TIME_MIGRATION_ID, {
      status: lock.result.skippedTotal ? "COMPLETED_WITH_SKIPS" : "COMPLETED",
      lastId: "", scannedTotal: lock.result.scannedTotal, updatedTotal: lock.result.updatedTotal,
      skippedTotal: lock.result.skippedTotal, completedAt: stamp(), leaseUntil: null, updatedAt: stamp(),
    })]);
    return { alreadyCompleted: false, scanned: 0, updated: 0, skipped: 0, completed: true };
  }
  const settlements = await db.batchGet("result_settlements", matches.map((row) => row.id));
  const settlementById = new Map(settlements.filter((row) => row.exists).map((row) => [row.id, row.data]));
  const writes = [];
  let updated = 0, skipped = 0;
  for (const candidate of matches) {
    const current = candidate.data;
    const matchTimeRelative = isRelativeResultTime(current.matchTime);
    const resultTimeRelative = isRelativeResultTime(current.resultTime);
    if (!matchTimeRelative && !resultTimeRelative) continue;
    const settlement = settlementById.get(candidate.id);
    const scheduledAt = validDate(current.scheduledAt);
    const settledAt = validDate(settlement?.settledAt);
    const fields = {};
    if (matchTimeRelative) {
      if (scheduledAt) fields.matchTime = formatResultTimeIndia(scheduledAt);
      else skipped++;
    }
    if (resultTimeRelative) {
      const resultDate = settledAt || scheduledAt;
      if (resultDate) fields.resultTime = formatResultTimeIndia(resultDate);
      else skipped++;
    }
    if (!Object.keys(fields).length) continue;
    fields.resultTimeBackfilledAt = stamp();
    if (matchTimeRelative && scheduledAt) fields.matchTimeBackfillSource = "scheduledAt";
    if (resultTimeRelative) fields.resultTimeBackfillSource = settledAt ? "settledAt" : "scheduledAt";
    writes.push(db.updateWrite("matches", candidate.id, fields, {
      merge: true, updateTime: candidate.updateTime,
    }));
    updated++;
  }
  const completed = matches.length < 200;
  const lastId = matches[matches.length - 1].id;
  writes.push(setMerge(db, "system_migrations", RESULT_TIME_MIGRATION_ID, {
    status: completed
      ? (lock.result.skippedTotal + skipped ? "COMPLETED_WITH_SKIPS" : "COMPLETED")
      : "RUNNING",
    lastId: completed ? "" : lastId,
    scannedTotal: lock.result.scannedTotal + matches.length,
    updatedTotal: lock.result.updatedTotal + updated,
    skippedTotal: lock.result.skippedTotal + skipped,
    completedAt: completed ? stamp() : null,
    leaseUntil: null,
    updatedAt: stamp(),
  }));
  await db.commit(writes);
  return { alreadyCompleted: false, scanned: matches.length, updated, skipped, completed };
}
export async function runScheduledResultTimeBackfill(env) {
  if (!env.FIREBASE_PROJECT_ID || !env.FIREBASE_SERVICE_ACCOUNT) {
    throw new Error("Backfill skipped: Worker Firebase configuration is missing.");
  }
  return backfillRelativeResultTimes(makeDb(env));
}


async function adminPublishAnnouncement(db, claims, input) {
  admin(claims);
  const title = text(input.title, "title", 70);
  const body = text(input.body, "body", 500);
  const operation = opId(input.operationId);
  const id = "ANNOUNCEMENT-" + operation;
  const notice = await db.get("notifications", id);
  const job = await db.get("push_notifications", id);
  const writes = [];
  if (!notice.exists) writes.push(create(db, "notifications", id, {
    userId: "ALL", title, desc: body, cat: "SYSTEM", color: "cyan",
    read: false, createdAt: stamp(), createdBy: claims.sub,
  }));
  if (!job.exists) writes.push(create(db, "push_notifications", id, {
    title, body, target: "ALL", userIds: [], matchId: null,
    status: "PENDING", createdAt: stamp(), createdBy: claims.sub,
    sourceEventId: id, category: "SYSTEM",
  }));
  if (writes.length) await db.commit(writes);
  return { ok: true, announcementId: id };
}

async function adminNotifyMatchPlayers(db, claims, input) {
  admin(claims);
  const matchId = text(input.matchId, "matchId", 120);
  const title = text(input.title, "title", 70);
  const body = text(input.body, "body", 500);
  const operation = opId(input.operationId);
  const match = await db.get("matches", matchId);
  if (!match.exists) fail(404, "Match not found.");
  if (String(match.data.status || "").toUpperCase() === "CANCELLED") {
    fail(412, "Cannot notify players of a cancelled match.");
  }
  const entries = await db.query("match_entries", queryEq("matchId", matchId, 201));
  const userIds = [...new Set(entries.map((row) => row.data.userId).filter((uid) => typeof uid === "string" && uid))];
  if (!userIds.length) fail(412, "No joined players were found for this match.");
  if (userIds.length > 200) fail(429, "This match has too many recipients for one announcement.");
  const completeBody = body + "\n\nMatch: " + String(match.data.title || matchId) +
    "\nOpen the match details in Battle Arena to view room details when unlocked.";
  const noticeIds = userIds.map((uid) => "ADMIN-MATCH-" + operation + "-" + uid);
  const existingNotices = await db.batchGet("notifications", noticeIds);
  const existingIds = new Set(existingNotices.filter((row) => row.exists).map((row) => row.id));
  const writes = [];
  for (let i = 0; i < userIds.length; i++) {
    const uid = userIds[i], id = noticeIds[i];
    if (!existingIds.has(id)) writes.push(create(db, "notifications", id, {
      userId: uid, title, desc: completeBody, cat: "MATCH", color: "gold",
      matchId, read: false, createdAt: stamp(), createdBy: claims.sub,
    }));
  }
  const pushId = "ADMIN-MATCH-PUSH-" + operation;
  const existingPush = await db.get("push_notifications", pushId);
  const pushData = {
    title, body: completeBody, target: "USERS", userIds, matchId,
    status: "PENDING", createdAt: stamp(), createdBy: claims.sub, sourceEventId: pushId,
  };
  if (!existingPush.exists) writes.push(create(db, "push_notifications", pushId, pushData));
  else if (existingPush.data.status === "CANCELLED") writes.push(update(db, "push_notifications", pushId, {
    ...pushData, cancelledAt: null,
  }));
  if (writes.length) await db.commit(writes);
  return { ok: true, recipientCount: userIds.length };
}

async function adminNotifyUsers(db, claims, input) {
  admin(claims);
  const title = text(input.title, "title", 70);
  const body = text(input.body, "body", 500);
  const operation = opId(input.operationId);
  if (!Array.isArray(input.userIds) || input.userIds.length < 1 || input.userIds.length > 200) {
    fail(400, "Select between 1 and 200 user IDs.");
  }
  const requested = [...new Set(input.userIds.map((value) => text(value, "userId", 128)))];
  const users = await db.batchGet("users", requested);
  const eligible = users.filter((row) => row.exists && row.data.isBlocked !== true &&
    row.data.role !== "admin" && row.data.isAdmin !== true).map((row) => row.id).sort();
  if (!eligible.length) fail(404, "No eligible player accounts were found.");
  const noticeIds = eligible.map((uid) => "ADMIN-USER-" + operation + "-" + uid);
  const existing = await db.batchGet("notifications", noticeIds);
  const existingIds = new Set(existing.filter((row) => row.exists).map((row) => row.id));
  const writes = [];
  for (let i = 0; i < eligible.length; i++) {
    const uid = eligible[i], id = noticeIds[i];
    if (!existingIds.has(id)) writes.push(create(db, "notifications", id, {
      userId: uid, title, desc: body, cat: "SYSTEM", color: "cyan",
      read: false, createdAt: stamp(), createdBy: claims.sub,
    }));
  }
  const pushId = "ADMIN-USER-PUSH-" + operation;
  const existingPush = await db.get("push_notifications", pushId);
  if (!existingPush.exists) writes.push(create(db, "push_notifications", pushId, {
    title, body, target: "USERS", userIds: eligible, matchId: null,
    status: "PENDING", createdAt: stamp(), createdBy: claims.sub, sourceEventId: pushId,
  }));
  if (writes.length) await db.commit(writes);
  return { ok: true, recipientCount: eligible.length, skippedCount: requested.length - eligible.length };
}

async function markNotificationRead(db, uid, input) {
  const notificationId = text(input.notificationId, "notificationId", 180);
  const [profile, notification] = await Promise.all([
    db.get("users", uid), db.get("notifications", notificationId),
  ]);
  if (!profile.exists || !notification.exists) fail(404, "Notification not found.");
  const data = notification.data;
  if (data.userId !== uid && data.userId !== "ALL") {
    fail(403, "This notification does not belong to your account.");
  }
  if (data.userId === "ALL") {
    const createdAt = validDate(data.createdAt);
    const joinedAt = validDate(profile.data.createdAt);
    if (!createdAt || !joinedAt || createdAt.getTime() < joinedAt.getTime()) {
      fail(403, "This announcement is not available to your account.");
    }
  }
  const id = await hash(uid + "|" + notificationId);
  await db.commit([setMerge(db, "notification_reads", id, {
    userId: uid, notificationId, readAt: stamp(),
  })]);
  return { ok: true };
}


function cursorQuery(collection, filters, cursor, limit = 400, orderByName = true) {
  const structured = { where: filters, limit };
  if (orderByName) structured.orderBy = [{ field: { fieldPath: "__name__" }, direction: "ASCENDING" }];
  if (cursor) structured.startAt = { values: [{ referenceValue: cursor }], before: false };
  return structured;
}
function docReference(db, collection, id) {
  return "projects/" + db.projectId + "/databases/(default)/documents/" + collection + "/" + id;
}
async function queryAllRowsByDocumentName(db, collection, filters, pageSize = 400, maxPages = 25) {
  const rows = [];
  let cursor = null;
  for (let pageNumber = 0; pageNumber < maxPages; pageNumber++) {
    const page = await db.query(collection, cursorQuery(
      collection,
      filters,
      cursor ? docReference(db, collection, cursor) : null,
      pageSize,
    ));
    rows.push(...page);
    if (page.length < pageSize) return rows;
    cursor = page[page.length - 1].id;
  }
  fail(503, "Leaderboard source data exceeds the safe backfill scan limit; no partial statistics were written.");
}
function parseLegacyMatchSchedule(matchTime, createdAt) {
  const value = String(matchTime || "").trim();
  const time = /(\d{1,2})[:.](\d{2})\s*([ap]m)?/i.exec(value);
  if (!time) return null;
  let hour = Number(time[1]); const minute = Number(time[2]);
  const period = String(time[3] || "").toUpperCase();
  if (period === "PM" && hour !== 12) hour += 12;
  if (period === "AM" && hour === 12) hour = 0;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  const explicit = /(20\d{2})[-/](\d{1,2})[-/](\d{1,2})/.exec(value);
  let year, month, day;
  if (explicit) {
    year = Number(explicit[1]); month = Number(explicit[2]); day = Number(explicit[3]);
  } else {
    const base = validDate(createdAt) || new Date();
    const parts = new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Kolkata", year: "numeric", month: "2-digit", day: "2-digit" }).formatToParts(base);
    const part = (type) => Number(parts.find((p) => p.type === type)?.value || 0);
    year = part("year"); month = part("month"); day = part("day");
    const lower = value.toLowerCase(); let daysToAdd = lower.includes("tomorrow") ? 1 : 0;
    if (!lower.includes("today") && !lower.includes("tonight") && !lower.includes("tomorrow")) {
      const weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"];
      const target = weekdays.findIndex((name) => lower.includes(name));
      if (target >= 0) {
        const weekday = new Date(Date.UTC(year, month - 1, day)).getUTCDay();
        daysToAdd = (target - weekday + 7) % 7;
        if (daysToAdd === 0) {
          const candidate = Date.UTC(year, month - 1, day, hour, minute) - 330 * 60000;
          if (candidate < base.getTime()) daysToAdd = 7;
        }
      }
    }
    const next = new Date(Date.UTC(year, month - 1, day + daysToAdd));
    year = next.getUTCFullYear(); month = next.getUTCMonth() + 1; day = next.getUTCDate();
  }
  if (!year || month < 1 || month > 12 || day < 1 || day > 31) return null;
  return new Date(Date.UTC(year, month - 1, day, hour, minute) - 330 * 60000);
}
async function adminBackfillLeaderboard(db, claims) {
  admin(claims);
  const markerId = "leaderboard_backfill_v3";
  const lock = await transaction(db, async (tx) => {
    const snapshot = await db.get("settings", markerId, tx);
    const marker = snapshot.data || {};
    if (marker.status === "COMPLETED") return { writes: [], skip: "completed" };
    const leaseUntil = validDate(marker.leaseUntil);
    if (marker.status === "RUNNING" && leaseUntil && leaseUntil.getTime() > Date.now()) {
      return { writes: [], skip: "running" };
    }
    return {
      writes: [setMerge(db, "settings", markerId, {
        status: "RUNNING", startedAt: marker.startedAt || stamp(),
        leaseUntil: new Date(Date.now() + 90 * 1000), updatedAt: stamp(),
      })],
      cursor: marker.lastId || null,
      scannedTotal: Number(marker.scannedTotal || 0),
      writtenTotal: Number(marker.writtenTotal || 0),
      removedTotal: Number(marker.removedTotal || 0),
    };
  });
  if (lock.result.skip === "completed") return { ok: true, scanned: 0, written: 0, removed: 0, alreadyCompleted: true, hasMore: false };
  if (lock.result.skip === "running") return { ok: true, scanned: 0, written: 0, removed: 0, alreadyRunning: true, hasMore: true };

  const [entryRows, winRows] = await Promise.all([
    queryAllRowsByDocumentName(db, "match_entries"),
    queryAllRowsByDocumentName(db, "passbook", queryEq("type", "MATCH_WON", 400).where),
  ]);
  const killsByUser = new Map();
  const prizeByUser = new Map();
  // joinMatch stores a slot row and a user-index row for the same participant.
  // Collapse those mirrors by matchId+userId before aggregating, otherwise
  // every settled match would count the same kills and prize twice.
  const resultByMatchUser = new Map();
  for (const entry of entryRows) {
    const uid = String(entry.data.userId || "");
    const matchId = String(entry.data.matchId || "");
    if (!uid || !matchId) continue;
    const kills = Number(entry.data.kills || 0);
    const prize = Number(entry.data.prizeWon || 0);
    const key = matchId + "|" + uid;
    const previous = resultByMatchUser.get(key) || { uid, kills: 0, prize: 0 };
    resultByMatchUser.set(key, {
      uid,
      kills: Number.isFinite(kills) && kills > previous.kills ? kills : previous.kills,
      prize: Number.isFinite(prize) && prize > previous.prize ? prize : previous.prize,
    });
  }
  for (const result of resultByMatchUser.values()) {
    if (result.kills > 0) killsByUser.set(result.uid, (killsByUser.get(result.uid) || 0) + result.kills);
    if (result.prize > 0) prizeByUser.set(result.uid, (prizeByUser.get(result.uid) || 0) + result.prize);
  }
  const wonByUser = new Map();
  for (const row of winRows) {
    const uid = String(row.data.userId || "");
    const amount = Number(row.data.amount || 0);
    if (!uid || !Number.isFinite(amount) || amount <= 0) continue;
    wonByUser.set(uid, (wonByUser.get(uid) || 0) + amount);
  }
  const statValue = (value) => {
    const number = Number(value || 0);
    return Number.isFinite(number) && number > 0 ? number : 0;
  };

  let cursor = lock.result.cursor || null;
  let scanned = 0, written = 0, removed = 0, pages = 0, completed = false;
  const pageSize = 100;
  for (let pageNumber = 0; pageNumber < 1; pageNumber++) {
    const page = await db.query("users", cursorQuery("users", undefined,
      cursor ? docReference(db, "users", cursor) : null, pageSize + 1));
    if (!page.length) { completed = true; break; }
    const pageRows = page.slice(0, pageSize);
    const writes = [];
    for (const row of pageRows) {
      scanned++;
      const user = row.data, id = await hash(row.id);
      const existing = await db.get("leaderboard", id);
      if (user.isAdmin === true || user.role === "admin" || user.isBlocked === true) {
        if (existing.exists) { writes.push(db.deleteWrite("leaderboard", id)); removed++; }
      } else {
        const totalKills = Math.max(
          statValue(user.totalKills),
          statValue(existing.data?.totalKills),
          statValue(killsByUser.get(row.id)),
        );
        const totalWonCoins = Math.max(
          statValue(user.totalWonCoins),
          statValue(existing.data?.totalWonCoins),
          statValue(wonByUser.get(row.id)),
          statValue(prizeByUser.get(row.id)),
        );
        writes.push(setMerge(db, "leaderboard", id, {
          displayName: String(user.username || user.name || "Player").slice(0, 80),
          totalKills, totalWonCoins, updatedAt: stamp(),
        }));
        if (user.totalKills !== totalKills || user.totalWonCoins !== totalWonCoins) {
          writes.push(db.updateWrite("users", row.id, { totalKills, totalWonCoins }, { merge: true }));
        }
        written++;
      }
    }
    cursor = pageRows[pageRows.length - 1].id;
    pages++;
    writes.push(setMerge(db, "settings", markerId, {
      status: "RUNNING", lastId: cursor,
      scannedTotal: lock.result.scannedTotal + scanned,
      writtenTotal: lock.result.writtenTotal + written,
      removedTotal: lock.result.removedTotal + removed,
      leaseUntil: new Date(Date.now() + 90 * 1000), updatedAt: stamp(),
    }));
    for (let offset = 0; offset < writes.length; offset += 400) await db.commit(writes.slice(offset, offset + 400));
    if (page.length <= pageSize) { completed = true; break; }
  }
  await db.commit([setMerge(db, "settings", markerId, {
    status: completed ? "COMPLETED" : "RUNNING",
    lastId: completed ? "" : cursor,
    scannedTotal: lock.result.scannedTotal + scanned,
    writtenTotal: lock.result.writtenTotal + written,
    removedTotal: lock.result.removedTotal + removed,
    completedAt: completed ? stamp() : null,
    leaseUntil: null, updatedAt: stamp(),
  })]);
  return {
    ok: true, scanned, written, removed, pages, completed,
    hasMore: !completed,
    scannedTotal: lock.result.scannedTotal + scanned,
    writtenTotal: lock.result.writtenTotal + written,
    removedTotal: lock.result.removedTotal + removed,
  };
}

async function adminBackfillPrizeAnalytics(db, claims) {
  admin(claims);
  const lockResult = await transaction(db, async (tx) => {
    const [markerSnap, analyticsSnap] = await Promise.all([
      db.get("settings", "prize_analytics_backfill_v1", tx),
      db.get("settings", "battle_arena_analytics", tx),
    ]);
    const marker = markerSnap.data || {};
    if (marker.status === "COMPLETED") return { writes: [], skip: "completed" };
    if (marker.status === "RUNNING" && validDate(marker.startedAt)?.getTime() > Date.now() - 600000) {
      return { writes: [], skip: "running" };
    }
    const startedAt = stamp(), baseTracked = amount(analyticsSnap.data?.totalPrizeDistributed || 0);
    return { writes: [setMerge(db, "settings", "prize_analytics_backfill_v1", { status: "RUNNING", startedAt, baseTracked })], startedAt, baseTracked };
  });
  if (lockResult.result.skip === "completed") return { ok: true, alreadyCompleted: true, alreadyRunning: false };
  if (lockResult.result.skip === "running") return { ok: true, alreadyCompleted: false, alreadyRunning: true };
  const { startedAt, baseTracked } = lockResult.result;
  let cursor = null, scanned = 0, historicalTotal = 0;
  try {
    for (let pageNumber = 0; pageNumber < 50; pageNumber++) {
      const filters = { compositeFilter: { op: "AND", filters: [
        { fieldFilter: { field: { fieldPath: "type" }, op: "EQUAL", value: { stringValue: "MATCH_WON" } } },
        { fieldFilter: { field: { fieldPath: "createdAt" }, op: "LESS_THAN", value: { timestampValue: startedAt.toISOString() } } },
      ] } };
      const query = { where: filters, orderBy: [
        { field: { fieldPath: "createdAt" }, direction: "ASCENDING" },
        { field: { fieldPath: "__name__" }, direction: "ASCENDING" },
      ], limit: 400 };
      if (cursor) query.startAt = { values: [
        { timestampValue: cursor.data.createdAt.toISOString() },
        { referenceValue: docReference(db, "passbook", cursor.id) },
      ], before: false };
      const page = await db.query("passbook", query);
      if (!page.length) break;
      for (const row of page) { scanned++; historicalTotal += amount(row.data.amount || 0); }
      cursor = page[page.length - 1];
      if (page.length < 400) break;
    }
    const legacyPrizeDistributed = Math.max(0, historicalTotal - Number(baseTracked || 0));
    await db.commit([
      setMerge(db, "settings", "battle_arena_analytics", { legacyPrizeDistributed, legacyPrizeBackfilledAt: stamp() }),
      setMerge(db, "settings", "prize_analytics_backfill_v1", { status: "COMPLETED", scanned, historicalTotal, legacyPrizeDistributed, completedAt: stamp() }),
    ]);
    return { ok: true, scanned, legacyPrizeDistributed };
  } catch (error) {
    await db.commit([setMerge(db, "settings", "prize_analytics_backfill_v1", { status: "FAILED", error: String(error?.message || error).slice(0, 500) })]).catch(() => {});
    throw error;
  }
}
async function adminBackfillMatchSchedules(db, claims) {
  admin(claims);
  const migrationId = "match_schedule_backfill_v2";
  const lockResult = await transaction(db, async (tx) => {
    const markerSnap = await db.get("settings", migrationId, tx);
    const markerData = markerSnap.data || {};
    if (markerData.status === "COMPLETED") return { writes: [], skip: "completed" };
    const leaseUntil = validDate(markerData.leaseUntil);
    if (leaseUntil && leaseUntil.getTime() > Date.now()) return { writes: [], skip: "running" };
    return {
      writes: [setMerge(db, "settings", migrationId, {
        status: "RUNNING", leaseUntil: new Date(Date.now() + 4 * 60000), updatedAt: stamp(),
      })],
      cursor: markerData.lastId || null,
      scannedTotal: Number(markerData.scannedTotal || 0),
      updatedTotal: Number(markerData.updatedTotal || 0),
    };
  });
  if (lockResult.result.skip === "completed") return { ok: true, updated: 0, alreadyCompleted: true };
  if (lockResult.result.skip === "running") return { ok: true, updated: 0, alreadyRunning: true };
  let cursor = lockResult.result.cursor || null;
  let scanned = 0, updated = 0, completed = false, hasMore = false;
  for (let pageNumber = 0; pageNumber < 25; pageNumber++) {
    const query = {
      where: { fieldFilter: {
        field: { fieldPath: "status" }, op: "IN",
        value: { arrayValue: { values: [
          { stringValue: "UPCOMING" }, { stringValue: "ONGOING" },
          { stringValue: "RESULTED" }, { stringValue: "CANCELLED" },
        ] } },
      } },
      orderBy: [{ field: { fieldPath: "__name__" }, direction: "ASCENDING" }],
      limit: 400,
    };
    if (cursor) query.startAt = { values: [{ referenceValue: docReference(db, "matches", cursor) }], before: false };
    const page = await db.query("matches", query);
    if (!page.length) { completed = true; break; }
    const upcomingRows = page.filter((row) => String(row.data.status || "").toUpperCase() === "UPCOMING");
    const startJobs = upcomingRows.length
      ? await db.batchGet("match_start_jobs", upcomingRows.map((row) => row.id)) : [];
    const startJobById = new Map(startJobs.map((row) => [row.id, row]));
    const writes = [];
    for (const row of page) {
      scanned++;
      const data = row.data, status = String(data.status || "").toUpperCase();
      let schedule = validDate(data.scheduledAt) || parseLegacyMatchSchedule(data.matchTime, data.createdAt);
      if (!schedule && ["RESULTED", "CANCELLED"].includes(status)) {
        schedule = validDate(data.createdAt) || validDate(data.resultPublishedAt);
      }
      if (schedule && !validDate(data.scheduledAt)) {
        writes.push(db.updateWrite("matches", row.id, { scheduledAt: schedule, scheduleBackfilledAt: stamp() }, { merge: true, updateTime: row.updateTime }));
        updated++;
      }
      if (status === "UPCOMING" && schedule) {
        const startJob = startJobById.get(row.id);
        const notifyAt = new Date(schedule.getTime() - matchLeadMinutes(data) * 60000);
        if (!startJob?.exists) writes.push(create(db, "match_start_jobs", row.id, {
          matchId: row.id, status: "PENDING", scheduledAt: schedule, notifyAt,
          createdAt: stamp(), updatedAt: stamp(),
        }));
        else if (startJob.data.status === "PENDING" &&
            (validDate(startJob.data.scheduledAt)?.getTime() !== schedule.getTime() ||
             validDate(startJob.data.notifyAt)?.getTime() !== notifyAt.getTime())) {
          writes.push(db.updateWrite("match_start_jobs", row.id, { scheduledAt: schedule, notifyAt, updatedAt: stamp() }, { merge: true, updateTime: startJob.updateTime }));
        }
      }
    }
    for (let i = 0; i < writes.length; i += 400) await db.commit(writes.slice(i, i + 400));
    cursor = page[page.length - 1].id;
    if (page.length < 400) { completed = true; break; }
    if (pageNumber === 0) hasMore = true;
  }
  await db.commit([setMerge(db, "settings", migrationId, {
    status: completed ? "COMPLETED" : "RUNNING",
    lastId: completed ? "" : cursor,
    scannedTotal: lockResult.result.scannedTotal + scanned,
    updatedTotal: lockResult.result.updatedTotal + updated,
    scannedThisRun: scanned, updatedThisRun: updated,
    completedAt: completed ? stamp() : null,
    leaseUntil: null,
    updatedAt: stamp(),
  })]);
  return { ok: true, scanned, updated, completed, hasMore };
}

function normalizedMode(value) {
  return String(value || "").toLowerCase().replace(/[^a-z0-9]/g, "");
}
function requiresFourGroupedSlots(mode, title) {
  return [normalizedMode(mode), normalizedMode(title)].some((key) =>
    (key.includes("duobr") && key.includes("fullmap")) ||
    (key.includes("clashsquad") && key.includes("2v2"))
  );
}
function matchPayload(input, claims, { requireFuture = true } = {}) {
  const title = text(input.title, "match title", 120);
  const mode = text(input.mode, "game mode", 80);
  const map = text(input.map, "map", 100);
  const matchTime = text(input.matchTime, "match time", 100);
  const scheduledAt = validDate(input.scheduledAt);
  if (!scheduledAt) fail(400, "Invalid match schedule.");
  if (requireFuture && scheduledAt.getTime() <= Date.now()) fail(412, "Match schedule must be in the future.");
  const integer = (value, field, fallback, min = 0, max = 10000000) => {
    const n = value === undefined || value === null ? fallback : Number(value);
    if (!Number.isInteger(n) || n < min || n > max) fail(400, "Invalid " + field + ".");
    return n;
  };
  const groupedMode = requiresFourGroupedSlots(mode, title);
  const totalSlots = integer(input.totalSlots, "total slots", groupedMode ? 4 : 48, 1, 100);
  if (groupedMode && totalSlots !== 4) {
    fail(400, "Duo BR and Clash Squad 2v2 matches must use exactly four slots (two per group).");
  }
  return {
    title, mode, map, matchTime, scheduledAt,
    version: text(input.version || "FF MAX", "version", 40),
    banner: text(input.banner || "assets/banner_01.png", "banner", 200),
    entryFee: integer(input.entryFee, "entry fee", 20),
    prizePool: integer(input.prizePool, "prize pool", 100),
    perKill: integer(input.perKill, "per kill", 10),
    totalSlots,
    updatedAt: stamp(), updatedBy: claims.sub,
  };
}
function matchLeadMinutes(match) {
  const mode = String(match.mode || "").toLowerCase();
  const title = String(match.title || "").toLowerCase();
  const capacity = Number(match.totalSlots || 0);
  return mode.includes("bermuda") || title.includes("bermuda") || capacity === 20 || capacity === 48 ? 10 : 5;
}
async function adminCreateMatch(db, claims, input) {
  admin(claims);
  const id = text(input.matchId, "matchId", 120);
  const existing = await db.get("matches", id);
  if (existing.exists) fail(409, "Match ID already exists.");
  const payload = matchPayload(input, claims);
  const noticeId = "MATCH-NEW-" + id;
  const newBody = "🔥 NEW MATCH AVAILABLE!\n\n⚔️ " + payload.title + "\n🎯 " + payload.mode + " • " + payload.map +
    "\n🆔 MATCH #" + id + "\n\n💀 THE MATCH IS LIVE FOR REGISTRATION!\n\n⚡ Join now and secure your slot before registration closes.\n\n🦅 BATTLE ARENA — ENTER THE BATTLE!";
  const writes = [
    create(db, "matches", id, {
      ...payload, status: "UPCOMING", filledSlots: 0, isDeleted: false, createdAt: stamp(), createdBy: claims.sub,
    }),
    create(db, "notifications", noticeId, {
      userId: "ALL", title: "🔥 NEW MATCH AVAILABLE!", desc: newBody,
      cat: "MATCH", color: "cyan", matchId: id, read: false, createdAt: stamp(),
    }),
    create(db, "push_notifications", noticeId, {
      title: "🔥 NEW MATCH AVAILABLE!", body: newBody,
      target: "ALL", userIds: [], matchId: id, status: "PENDING", createdAt: stamp(), sourceEventId: noticeId,
    }),
    create(db, "match_start_jobs", id, {
      matchId: id, status: "PENDING", scheduledAt: payload.scheduledAt,
      notifyAt: new Date(payload.scheduledAt.getTime() - matchLeadMinutes(payload) * 60000),
      createdAt: stamp(), updatedAt: stamp(),
    }),
  ];
  await db.commit(writes);
  return { ok: true, matchId: id };
}
async function cancelPendingStartNotice(db, matchId, scheduledMs) {
  if (!scheduledMs) return;
  const id = "MATCH-START-" + matchId + "-" + scheduledMs;
  const tx = await db.beginTransaction();
  try {
    const [job, notice, startJob] = await Promise.all([
      db.get("push_notifications", id, tx), db.get("notifications", id, tx),
      db.get("match_start_jobs", matchId, tx),
    ]);
    const writes = [];
    if (job.exists && job.data.status === "PENDING") {
      writes.push(update(db, "push_notifications", id, { status: "CANCELLED", cancelledAt: stamp() }));
      if (notice.exists) writes.push(db.deleteWrite("notifications", id));
    }
    if (startJob.exists && startJob.data.status === "PENDING") {
      writes.push(update(db, "match_start_jobs", matchId, { status: "CANCELLED", cancelledAt: stamp() }));
    }
    if (writes.length) await db.commit(writes, tx);
    else await db.rollback(tx);
  } catch (error) {
    await db.rollback(tx).catch(() => {});
    throw error;
  }
}
async function queueGlobalMatchNotice(db, id, title, body, matchId) {
  const [notice, job] = await Promise.all([
    db.get("notifications", id), db.get("push_notifications", id),
  ]);
  const writes = [];
  if (!notice.exists) writes.push(create(db, "notifications", id, {
    userId: "ALL", title, desc: body, cat: "MATCH", color: "cyan",
    matchId, read: false, createdAt: stamp(),
  }));
  if (!job.exists) writes.push(create(db, "push_notifications", id, {
    title, body, target: "ALL", userIds: [], matchId, status: "PENDING",
    createdAt: stamp(), sourceEventId: id,
  }));
  else if (job.data.status === "CANCELLED") writes.push(update(db, "push_notifications", id, {
    title, body, target: "ALL", userIds: [], matchId, status: "PENDING",
    createdAt: stamp(), sourceEventId: id, cancelledAt: null,
  }));
  if (writes.length) await db.commit(writes);
}
async function queuePrivateMatchPush(db, prefix, userIds, title, body, matchId) {
  const sourceIds = Array.isArray(userIds)
    ? userIds
    : userIds && typeof userIds[Symbol.iterator] === "function" ? [...userIds] : [];
  const ids = [...new Set(sourceIds.filter((uid) => typeof uid === "string" && uid.length > 0))];
  for (let offset = 0; offset < ids.length; offset += 100) {
    const chunk = ids.slice(offset, offset + 100);
    const jobIds = chunk.map((uid) => prefix + "-" + uid);
    const existing = await db.batchGet("push_notifications", jobIds);
    const byId = new Map(existing.filter((row) => row.exists).map((row) => [row.id, row]));
    const writes = [];
    for (let i = 0; i < chunk.length; i++) {
      const uid = chunk[i], id = jobIds[i], current = byId.get(id);
      const jobData = {
        title, body, target: "USERS", userIds: [uid], matchId,
        status: "PENDING", createdAt: stamp(), sourceEventId: id,
      };
      if (!current) writes.push(create(db, "push_notifications", id, jobData));
      else if (current.data.status === "CANCELLED") writes.push(update(db, "push_notifications", id, {
        ...jobData, cancelledAt: null,
      }));
    }
    if (writes.length) await db.commit(writes);
  }
}
async function adminUpdateMatch(db, claims, input) {
  admin(claims);
  const id = text(input.matchId, "matchId", 120);
  const clearRoomSecrets = input.clearRoomSecrets === true;
  const updateResult = await transaction(db, async (tx) => {
    const [matchSnap, entryRows] = await Promise.all([
      db.get("matches", id, tx),
      db.query("match_entries", queryEq("matchId", id, 300), tx),
    ]);
    if (!matchSnap.exists) fail(404, "Match not found.");
    const current = matchSnap.data;
    const requestedSlots = input.totalSlots === undefined || input.totalSlots === null
      ? Number(current.totalSlots ?? 48) : Number(input.totalSlots);
    if (!Number.isInteger(requestedSlots) || requestedSlots < 1 || requestedSlots > 100) {
      fail(400, "Total slots must be an integer between 1 and 100.");
    }
    if (entryRows.length >= 300) fail(412, "This match has too many entry records to safely change capacity.");
    const occupiedSlots = new Set(entryRows.map((row) => Number(row.data.slot)).filter((slot) => Number.isInteger(slot) && slot > 0));
    const highestOccupiedSlot = occupiedSlots.size ? Math.max(...occupiedSlots) : 0;
    const filledSlots = Number(current.filledSlots || 0);
    const capacityChanged = requestedSlots !== Number(current.totalSlots ?? 48);
    if (capacityChanged && String(current.status || "").toUpperCase() !== "UPCOMING") {
      fail(412, "Match capacity can only be changed before the match starts.");
    }
    if (requestedSlots < highestOccupiedSlot || requestedSlots < occupiedSlots.size || requestedSlots < filledSlots) {
      fail(412, "Total slots cannot be lower than the occupied or recorded filled slots.");
    }

    const oldSchedule = validDate(current.scheduledAt)?.getTime()
      || parseLegacyMatchSchedule(current.matchTime, current.createdAt)?.getTime() || 0;
    const payload = matchPayload({ ...input, mode: current.mode || "SOLO", totalSlots: requestedSlots }, claims, {
      requireFuture: String(current.status || "").toUpperCase() === "UPCOMING",
    });
    const leadMinutes = matchLeadMinutes(payload);
    delete payload.mode; // Existing edit form does not change game mode.
    delete payload.version;
    delete payload.banner;
    // Legacy room credentials must not remain in the publicly readable match document.
    payload.roomId = null;
    payload.roomPassword = null;

    const newSchedule = payload.scheduledAt.getTime();
    const upcoming = String(current.status || "").toUpperCase() === "UPCOMING";
    const globalId = "MATCH-RESCHEDULED-" + id + "-" + newSchedule;
    const [secret, roomJob, priorRescheduleNotice] = await Promise.all([
      db.get("match_secrets", id, tx),
      db.get("room_ready_jobs", id, tx),
      db.get("notifications", globalId, tx),
    ]);
    const scheduleChanged = upcoming && oldSchedule !== newSchedule;
    const rescheduled = upcoming && oldSchedule > 0 && (scheduleChanged || priorRescheduleNotice.exists);
    const [startJob, oldJob, oldNotice, globalNotice, globalJob] = await Promise.all([
      scheduleChanged ? db.get("match_start_jobs", id, tx) : Promise.resolve({ exists: false }),
      rescheduled && oldSchedule !== newSchedule
        ? db.get("push_notifications", "MATCH-START-" + id + "-" + oldSchedule, tx)
        : Promise.resolve({ exists: false }),
      rescheduled && oldSchedule !== newSchedule
        ? db.get("notifications", "MATCH-START-" + id + "-" + oldSchedule, tx)
        : Promise.resolve({ exists: false }),
      rescheduled ? db.get("notifications", globalId, tx) : Promise.resolve({ exists: false }),
      rescheduled ? db.get("push_notifications", globalId, tx) : Promise.resolve({ exists: false }),
    ]);

    const writes = [update(db, "matches", id, payload)];
    if (clearRoomSecrets && secret.exists) writes.push(db.deleteWrite("match_secrets", id));
    if (clearRoomSecrets && roomJob.exists && roomJob.data.status !== "CANCELLED") {
      writes.push(update(db, "room_ready_jobs", id, { status: "CANCELLED", cancelledAt: stamp(), updatedAt: stamp() }));
    }
    if (scheduleChanged) {
      const startData = {
        matchId: id, status: "PENDING", scheduledAt: payload.scheduledAt,
        notifyAt: new Date(payload.scheduledAt.getTime() - leadMinutes * 60000),
        updatedAt: stamp(),
      };
      writes.push(startJob.exists ? update(db, "match_start_jobs", id, startData) :
        create(db, "match_start_jobs", id, { ...startData, createdAt: stamp() }));
      if (!clearRoomSecrets && secret.exists) {
        const roomData = {
          matchId: id, status: "PENDING", scheduledAt: payload.scheduledAt,
          notifiedUserIds: [], attempts: 0, updatedAt: stamp(),
        };
        writes.push(roomJob.exists
          ? update(db, "room_ready_jobs", id, roomData)
          : create(db, "room_ready_jobs", id, { ...roomData, createdAt: stamp() }));
      } else if (!clearRoomSecrets && !secret.exists && roomJob.exists && roomJob.data.status !== "CANCELLED") {
        writes.push(update(db, "room_ready_jobs", id, { status: "CANCELLED", cancelledAt: stamp(), updatedAt: stamp() }));
      }
    }
    if (rescheduled) {
      if (oldSchedule !== newSchedule && oldJob.exists && oldJob.data.status === "PENDING") {
        writes.push(update(db, "push_notifications", "MATCH-START-" + id + "-" + oldSchedule, {
          status: "CANCELLED", cancelledAt: stamp(),
        }));
        if (oldNotice.exists) writes.push(db.deleteWrite("notifications", "MATCH-START-" + id + "-" + oldSchedule));
      }
      const when = new Date(newSchedule).toLocaleString("en-IN", { timeZone: "Asia/Kolkata" });
      const globalBody = String(current.title || id) + " has a new match time: " + when + ". Please check the app for details.";
      if (!globalNotice.exists) writes.push(create(db, "notifications", globalId, {
        userId: "ALL", title: "📢 MATCH RESCHEDULED", desc: globalBody,
        cat: "MATCH", color: "cyan", matchId: id, read: false, createdAt: stamp(),
      }));
      if (!globalJob.exists) writes.push(create(db, "push_notifications", globalId, {
        title: "📢 MATCH RESCHEDULED", body: globalBody, target: "ALL",
        userIds: [], matchId: id, status: "PENDING", createdAt: stamp(), sourceEventId: globalId,
      }));
      else if (globalJob.data.status === "CANCELLED") writes.push(update(db, "push_notifications", globalId, {
        title: "📢 MATCH RESCHEDULED", body: globalBody, target: "ALL",
        userIds: [], matchId: id, status: "PENDING", createdAt: stamp(), sourceEventId: globalId, cancelledAt: null,
      }));
    }
    return { writes, current, oldSchedule, newSchedule, rescheduled };
  });

  if (updateResult.result.rescheduled) {
    const entries = await db.query("match_entries", queryEq("matchId", id, 300));
    const joined = [...new Set(entries.map((row) => row.data.userId).filter((uid) => typeof uid === "string" && uid))];
    const when = new Date(updateResult.result.newSchedule).toLocaleString("en-IN", { timeZone: "Asia/Kolkata" });
    const body = String(updateResult.result.current.title || id) + " has a new match time: " + when + ". Please check Battle Arena for the updated schedule.";
    await queuePrivateMatchPush(db, "MATCH-RESCHEDULED-PUSH-" + id + "-" + updateResult.result.newSchedule,
      joined, "📢 YOUR MATCH HAS BEEN RESCHEDULED", body, id);
  }
  return { ok: true, matchId: id };
}
async function adminCloneMatch(db, claims, input) {
  admin(claims);
  const sourceId = text(input.sourceMatchId, "sourceMatchId", 120);
  const newId = text(input.newMatchId, "newMatchId", 120);
  const source = await db.get("matches", sourceId);
  if (!source.exists) fail(404, "Source match not found.");
  if ((await db.get("matches", newId)).exists) fail(409, "New match ID already exists.");
  const data = { ...source.data, status: "UPCOMING", filledSlots: 0, matchTime: "TBD",
    createdAt: stamp(), updatedAt: stamp(), createdBy: claims.sub, isDeleted: false };
  delete data.roomId; delete data.roomPassword; delete data.resultTime; delete data.resultNote;
  const noticeId = "MATCH-NEW-" + newId;
  const body = "🔥 NEW MATCH AVAILABLE!\n\n⚔️ " + String(data.title || "New Match") +
    "\n🎯 " + String(data.mode || "Tournament Match") + " • " + String(data.map || "Map TBA") +
    "\n🆔 MATCH #" + newId + "\n\n💀 THE MATCH IS LIVE FOR REGISTRATION!\n\n⚡ Join now and secure your slot before registration closes.\n\n🦅 BATTLE ARENA — ENTER THE BATTLE!";
  const writes = [
    create(db, "matches", newId, data),
    create(db, "notifications", noticeId, { userId: "ALL", title: "🔥 NEW MATCH AVAILABLE!", desc: body, cat: "MATCH", color: "cyan", matchId: newId, read: false, createdAt: stamp() }),
    create(db, "push_notifications", noticeId, { title: "🔥 NEW MATCH AVAILABLE!", body, target: "ALL", userIds: [], matchId: newId, status: "PENDING", createdAt: stamp(), sourceEventId: noticeId }),
    create(db, "match_start_jobs", newId, {
      matchId: newId, status: "PENDING", scheduledAt: validDate(data.scheduledAt),
      notifyAt: validDate(data.scheduledAt) ? new Date(validDate(data.scheduledAt).getTime() - matchLeadMinutes(data) * 60000) : null,
      createdAt: stamp(), updatedAt: stamp(),
    }),
  ];
  await db.commit(writes);
  return { ok: true, matchId: newId };
}
async function adminSoftDeleteMatch(db, claims, input) {
  admin(claims);
  const id = text(input.matchId, "matchId", 120);
  const current = await db.get("matches", id);
  if (!current.exists) fail(404, "Match not found.");
  await transaction(db, async (tx) => {
    const [match, startJob] = await Promise.all([
      db.get("matches", id, tx), db.get("match_start_jobs", id, tx),
    ]);
    if (!match.exists) fail(404, "Match not found.");
    const writes = [update(db, "matches", id, { isDeleted: true, updatedAt: stamp(), updatedBy: claims.sub })];
    if (startJob.exists && startJob.data.status === "PENDING") {
      writes.push(update(db, "match_start_jobs", id, { status: "CANCELLED", cancelledAt: stamp() }));
    }
    return { writes };
  });
  return { ok: true };
}
async function adminSetMatchLive(db, claims, input) {
  admin(claims);
  const id = text(input.matchId, "matchId", 120);
  let alreadyLive = false;
  await transaction(db, async (tx) => {
    const current = await db.get("matches", id, tx);
    if (!current.exists) fail(404, "Match not found.");
    const status = String(current.data.status || "").toUpperCase();
    if (status !== "UPCOMING" && status !== "ONGOING") fail(412, "Match is not upcoming.");
    alreadyLive = status === "ONGOING";
    const scheduled = validDate(current.data.scheduledAt)?.getTime()
      || parseLegacyMatchSchedule(current.data.matchTime, current.data.createdAt)?.getTime() || 0;
    const writes = [];
    if (status === "UPCOMING") writes.push(update(db, "matches", id, { status: "ONGOING", updatedAt: stamp(), updatedBy: claims.sub }));
    const startJob = await db.get("match_start_jobs", id, tx);
    if (startJob.exists && startJob.data.status === "PENDING") {
      writes.push(update(db, "match_start_jobs", id, { status: "CANCELLED", cancelledAt: stamp() }));
    }
    if (scheduled) {
      const startId = "MATCH-START-" + id + "-" + scheduled;
      const [job, notice] = await Promise.all([
        db.get("push_notifications", startId, tx), db.get("notifications", startId, tx),
      ]);
      if (job.exists && job.data.status === "PENDING") {
        writes.push(update(db, "push_notifications", startId, { status: "CANCELLED", cancelledAt: stamp() }));
        if (notice.exists) writes.push(db.deleteWrite("notifications", startId));
      }
    }
    return { writes };
  });
  return { ok: true, alreadyLive };
}

export async function dispatchProtectedOperation(env, path, claims, input) {
  const db = env.FIRESTORE_CLIENT || makeDb(env), uid = claims.sub;
  switch (path) {
    case "/v1/joinMatch": return joinMatch(db, uid, claims, input);
    case "/v1/submitDeposit": return submitDeposit(db, uid, claims, input);
    case "/v1/submitWithdrawal": return submitWithdrawal(db, uid, claims, input);
    case "/v1/adminReviewDeposit": return adminReviewDeposit(db, claims, input);
    case "/v1/adminReviewWithdrawal": return adminReviewWithdrawal(db, claims, input);
    case "/v1/getMatchSecret": return getMatchSecret(db, uid, claims, input);
    case "/v1/adminGetMatchSecret": return adminGetMatchSecret(db, claims, input);
    case "/v1/adminSaveMatchSecrets": return adminSaveMatchSecrets(db, claims, input);
    case "/v1/adminCancelMatch": return adminCancelMatch(db, claims, input);
    case "/v1/adminSettleMatch": return adminSettleMatch(db, claims, input);
    case "/v1/adminSetUserBlocked": return adminSetUserBlocked(db, claims, input);
    case "/v1/adminAdjustWallet": return adminAdjustWallet(db, claims, input);
    case "/v1/adminSavePaymentMethod": return adminSavePaymentMethod(db, claims, input);
    case "/v1/adminDeactivatePaymentMethod": return adminDeactivatePaymentMethod(db, claims, input);
    case "/v1/adminPublishAnnouncement": return adminPublishAnnouncement(db, claims, input);
    case "/v1/adminNotifyMatchPlayers": return adminNotifyMatchPlayers(db, claims, input);
    case "/v1/markNotificationRead": return markNotificationRead(db, uid, input);
    case "/v1/adminBackfillLeaderboard": return adminBackfillLeaderboard(db, claims);
    case "/v1/adminBackfillPrizeAnalytics": return adminBackfillPrizeAnalytics(db, claims);
    case "/v1/adminBackfillMatchSchedules": return adminBackfillMatchSchedules(db, claims);
    case "/v1/adminCreateMatch": return adminCreateMatch(db, claims, input);
    case "/v1/adminUpdateMatch": return adminUpdateMatch(db, claims, input);
    case "/v1/adminCloneMatch": return adminCloneMatch(db, claims, input);
    case "/v1/adminSoftDeleteMatch": return adminSoftDeleteMatch(db, claims, input);
    case "/v1/adminSetMatchLive": return adminSetMatchLive(db, claims, input);
    case "/v1/getReferralStats": return getReferralStats(db, uid, claims);
    case "/v1/adminNotifyUsers": return adminNotifyUsers(db, claims, input);
    default: fail(404, "Unknown backend operation.");
  }
}