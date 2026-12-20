import test from "node:test";
import { createHash } from "node:crypto";
import assert from "node:assert/strict";
import { FirestoreRest } from "../src/firestore_rest.js";
import { dispatchProtectedOperation, backfillRelativeResultTimes } from "../src/operations.js";
import { createPlayerProfile } from "../src/profile.js";
import { recordInstallAttribution } from "../src/attribution.js";
import { processMatchStartJobs, processRoomReady } from "../src/scheduler.js";

const host = process.env.FIRESTORE_EMULATOR_HOST;
const projectId = process.env.FIREBASE_PROJECT_ID || "demo-battle-arena-worker";

test("all twelve Cloudflare operations preserve wallet, match, secret, and trusted-result invariants", { skip: !host, timeout: 120_000 }, async () => {
  const db = new FirestoreRest({
    projectId,
    getAccessToken: async () => "owner",
    apiBase: "http://" + host + "/v1",
  });
  const env = { FIREBASE_PROJECT_ID: projectId, FIRESTORE_EMULATOR_HOST: host };
  const playerClaims = { sub: "player-1", admin: false };
  const adminClaims = { sub: "admin-1", admin: true };
  const seed = async (collection, id, data) => db.commit([db.createWrite(collection, id, data)]);
  const read = async (collection, id) => db.get(collection, id);
  const now = Date.now();

  await seed("users", "player-1", {
    uid: "player-1", name: "Player One", username: "PLAYER ONE", email: "p1@example.test",
    phone: "9999999999", role: "player", isAdmin: false, isBlocked: false,
    systemBalance: 10, depositBalance: 100, winningBalance: 50, totalBalance: 160,
    totalMatches: 0, totalKills: 0, totalWins: 0, totalWonCoins: 0, joinedMatches: [],
  });
  console.log("Worker emulator checkpoint: seeded player-1");
  await seed("users", "player-2", {
    uid: "player-2", name: "Player Two", username: "PLAYER TWO", email: "p2@example.test",
    phone: "9999999998", role: "player", isAdmin: false, isBlocked: false,
    systemBalance: 0, depositBalance: 20, winningBalance: 0, totalBalance: 20,
    totalMatches: 0, totalKills: 0, totalWins: 0, totalWonCoins: 0, joinedMatches: [],
  });
  console.log("Worker emulator checkpoint: seeded player-2");
  await seed("referral_codes", "PLAYER2-REF", { uid: "player-2" });
  const installId = "a1b2c3d4e5f60718293a4b5c6d7e8f90";
  await recordInstallAttribution(env, { installId, referralCode: "PLAYER2-REF", source: "play_install_referrer", installBeginTimestampSeconds: Math.floor(now / 1000) });
  await recordInstallAttribution(env, { installId, referralCode: "PLAYER2-REF", source: "play_install_referrer", installBeginTimestampSeconds: Math.floor(now / 1000) });
  for (let i = 0; i < 28; i++) {
    const extraId = (i + 1).toString(16).padStart(32, "0");
    await recordInstallAttribution(env, { installId: extraId, referralCode: "", source: "unknown", installBeginTimestampSeconds: 0 });
  }
  await assert.rejects(
    recordInstallAttribution(env, { installId: "ffffffffffffffffffffffffffffffff", source: "unknown" }),
    (error) => error.status === 429,
  );
  const installHashBytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(installId));
  const installIdHash = [...new Uint8Array(installHashBytes)].map((v) => v.toString(16).padStart(2, "0")).join("");
  assert.equal((await read("attribution_events", "install_" + installIdHash)).data.eventType, "INSTALL");
  assert.equal((await read("attribution_events", "first_open_" + installIdHash)).data.eventType, "FIRST_OPEN");
  console.log("Worker emulator checkpoint: seeded referral code");
  const registration = await createPlayerProfile(env, "player-3", { sub: "player-3", email: "p3@example.test" }, {
    name: "New Player", phone: "9999999997", referralCode: "", installId,
  });
  assert.equal(registration.created, true);
  assert.equal(registration.referralApplied, true);
  assert.equal((await read("users", "player-3")).data.totalBalance, 0);
  assert.equal((await read("users", "player-2")).data.winningBalance, 5);
  assert.equal((await read("referral_claims", "player-3")).data.referrerUid, "player-2");
  assert.equal((await read("referral_claims", "player-3")).data.status, "REWARDED");
  assert.equal((await read("referral_claims", "player-3")).data.bonus, 5);
  assert.equal((await read("passbook", "REF-player-3")).data.amount, 5);
  assert.equal((await read("notifications", "REF-player-3")).data.cat, "WALLET");
  assert.equal((await read("push_notifications", "REF-JOIN-PUSH-player-3")).exists, false);
  assert.equal((await read("push_notifications", "REF-PUSH-player-3")).data.status, "PENDING");
  assert.equal((await read("attribution_events", "registration_player-3")).data.eventType, "SUCCESSFUL_REGISTRATION");
  assert.equal((await read("attribution_events", "registration_player-3")).data.referrerUid, "player-2");
  const registrationRetry = await createPlayerProfile(env, "player-3", { sub: "player-3", email: "p3@example.test" }, { name: "New Player", phone: "9999999997", referralCode: "PLAYER2-REF" });
  assert.equal(registrationRetry.created, false);
  assert.equal((await read("users", "player-2")).data.winningBalance, 5);
  await seed("referral_claims", "player-4", { referredUid: "player-4", referrerUid: "player-2", code: "PLAYER2-REF", bonus: 5, status: "REWARDED" });
  await seed("passbook", "REF-player-4", { userId: "player-2", type: "REFERRAL_BONUS", amount: 5 });
  const legacyReferral = await createPlayerProfile(env, "player-4", { sub: "player-4", email: "p4@example.test" }, { name: "Legacy Player", phone: "9999999996", referralCode: "PLAYER2-REF" });
  assert.equal(legacyReferral.created, true);
  assert.equal(legacyReferral.referralApplied, false);
  assert.equal((await read("users", "player-2")).data.winningBalance, 5);
  const referralStats = await dispatchProtectedOperation(env, "/v1/getReferralStats", { sub: "player-2" }, {});
  assert.equal(referralStats.totalReferrals, 2);
  assert.equal(referralStats.todayReferrals, 1);
  assert.equal(referralStats.coinsEarned, 10);
  await seed("referral_claims", "player-5", {
    referredUid: "player-5", referrerUid: "player-2", code: "PLAYER2-REF",
    bonus: 5, status: "PENDING", createdAt: new Date(),
  });
  const referralStatsWithPending = await dispatchProtectedOperation(env, "/v1/getReferralStats", { sub: "player-2" }, {});
  assert.equal(referralStatsWithPending.totalReferrals, 3);
  assert.equal(referralStatsWithPending.pendingReferrals, 1);
  assert.equal(referralStatsWithPending.coinsEarned, 10);
  console.log("Worker emulator checkpoint: registration/referral passed");
  await seed("matches", "m-join", {
    title: "Join Test", status: "UPCOMING", scheduledAt: new Date(now + 3600000),
    totalSlots: 4, entryFee: 20, filledSlots: 0, isDeleted: false,
  });

  const joined = await dispatchProtectedOperation(env, "/v1/joinMatch", playerClaims, {
    matchId: "m-join", ign: "P1", gameUid: "123456", slot: 1, position: "SLOT 1", operationId: "JOIN_TEST_1",
  });
  assert.deepEqual(joined, { ok: true, matchId: "m-join", slot: 1 });
  const afterJoin = (await read("users", "player-1")).data;
  assert.equal(afterJoin.systemBalance, 0);
  assert.equal(afterJoin.depositBalance, 90);
  assert.equal(afterJoin.totalBalance, 140);
  assert.deepEqual(afterJoin.joinedMatches, ["m-join"]);
  await assert.rejects(
    dispatchProtectedOperation(env, "/v1/joinMatch", playerClaims, {
      matchId: "m-join", ign: "P1", gameUid: "123456", slot: 1, position: "SLOT 1", operationId: "JOIN_TEST_DUP",
    }),
    (error) => error.status === 409,
  );

  await dispatchProtectedOperation(env, "/v1/submitDeposit", playerClaims, {
    amount: 100, utr: "UTRTEST12345", screenshotBase64: "aGVsbG8=", screenshotName: "proof.jpg", operationId: "DEP_TEST_1",
  });
  assert.equal((await read("deposit_requests", "DEP_TEST_1")).data.status, "PENDING");
  assert.equal((await read("deposit_requests", "DEP_TEST_1")).data.paymentMethodId, "legacy_default");
  assert.equal((await read("deposit_requests", "DEP_TEST_1")).data.paymentMethodSnapshot.upiId, "9763151620@ybl");
  await dispatchProtectedOperation(env, "/v1/adminSavePaymentMethod", adminClaims, { id: "pm-disable", name: "Disable UPI", upiId: "9763151620-3@axl", active: true, isPrimary: false });
  const deactivated = await dispatchProtectedOperation(env, "/v1/adminDeactivatePaymentMethod", adminClaims, { id: "pm-disable" });
  assert.deepEqual(deactivated, { ok: true, id: "pm-disable" });
  assert.equal((await read("deposit_payment_methods", "pm-disable")).data.active, false);
  await dispatchProtectedOperation(env, "/v1/adminSavePaymentMethod", adminClaims, { id: "pm-new", name: "New UPI", upiId: "9763151620-2@axl", active: true, isPrimary: true });
  await dispatchProtectedOperation(env, "/v1/submitDeposit", playerClaims, { amount: 111, utr: "UTRNEW123456", screenshotBase64: "aGVsbG8=", screenshotName: "proof.jpg", paymentMethodId: "pm-new", operationId: "DEP_TEST_NEW" });
  assert.equal((await read("deposit_requests", "DEP_TEST_NEW")).data.paymentMethodSnapshot.upiId, "9763151620-2@axl");
  await seed("deposit_requests", "LEGACY_DEP_1", { userId: "player-1", amount: 50, utr: "LEGACYUTR1234", status: "REJECTED" });
  await seed("deposit_requests", "LEGACY_DEP_MIXED", { userId: "player-1", amount: 50, utr: "MiXeDUTR12345", status: "REJECTED" });
  await assert.rejects(dispatchProtectedOperation(env, "/v1/submitDeposit", playerClaims, { amount: 50, utr: "MiXeDUTR12345", screenshotBase64: "aGVsbG8=", screenshotName: "proof.jpg", operationId: "DEP_LEGACY_MIXED_DUP" }), (error) => error.status === 409);
  await seed("withdrawals", "LEGACY_WDR_1", { userId: "player-1", amount: 12, upiId: "legacy@upi", status: "pending" });
  await seed("passbook", "WDR-REFUND-LEGACY_WDR_1", { userId: "player-1", type: "WITHDRAWAL_REFUND", amount: 12 });
  await assert.rejects(
    dispatchProtectedOperation(env, "/v1/adminReviewWithdrawal", adminClaims, { requestId: "LEGACY_WDR_1", decision: "REJECT" }),
    (error) => error.status === 412,
  );
  assert.equal((await read("users", "player-1")).data.winningBalance, 50);
  await seed("deposit_requests", "LEGACY_DEP_PENDING", { userId: "player-1", amount: 25, utr: "LEGACYPENDING1", status: "pending" });
  await seed("passbook", "DEP-LEGACY_DEP_PENDING", { userId: "player-1", type: "DEPOSIT", amount: 25 });
  await assert.rejects(dispatchProtectedOperation(env, "/v1/adminReviewDeposit", adminClaims, { requestId: "LEGACY_DEP_PENDING", decision: "APPROVE" }), (error) => error.status === 412);
  assert.equal((await read("users", "player-1")).data.depositBalance, 90);
  await assert.rejects(dispatchProtectedOperation(env, "/v1/submitDeposit", playerClaims, { amount: 50, utr: "LEGACYUTR1234", screenshotBase64: "aGVsbG8=", screenshotName: "proof.jpg", operationId: "DEP_LEGACY_DUP" }), (error) => error.status === 409);
  await assert.rejects(
    dispatchProtectedOperation(env, "/v1/submitDeposit", playerClaims, {
      amount: 100, utr: "UTRTEST12345", screenshotBase64: "aGVsbG8=", screenshotName: "proof.jpg", operationId: "DEP_TEST_DUP",
    }),
    (error) => error.status === 409,
  );

  await dispatchProtectedOperation(env, "/v1/submitWithdrawal", playerClaims, {
    amount: 15, upiId: "player@upi", operationId: "WDR_TEST_1",
  });
  assert.equal((await read("users", "player-1")).data.winningBalance, 35);
  await dispatchProtectedOperation(env, "/v1/adminReviewWithdrawal", adminClaims, {
    requestId: "WDR_TEST_1", decision: "REJECT", reason: "Test refund",
  });
  assert.equal((await read("users", "player-1")).data.winningBalance, 50);
  assert.equal((await read("push_notifications", "WDR-PUSH-WDR_TEST_1")).data.status, "PENDING");
  await dispatchProtectedOperation(env, "/v1/adminReviewWithdrawal", adminClaims, { requestId: "WDR_TEST_1", decision: "REJECT" });
  assert.equal((await read("users", "player-1")).data.winningBalance, 50);

  await dispatchProtectedOperation(env, "/v1/adminReviewDeposit", adminClaims, {
    requestId: "DEP_TEST_1", decision: "APPROVE", reason: "Test approval",
  });
  assert.equal((await read("users", "player-1")).data.depositBalance, 190);
  assert.equal((await read("deposits", "DEP_TEST_1")).data.status, "APPROVED");
  assert.equal((await read("push_notifications", "DEP-PUSH-DEP_TEST_1")).data.status, "PENDING");
  await dispatchProtectedOperation(env, "/v1/adminReviewDeposit", adminClaims, { requestId: "DEP_TEST_1", decision: "APPROVE" });
  assert.equal((await read("users", "player-1")).data.depositBalance, 190);

  await seed("matches", "m-secret", {
    title: "Secret Test", status: "UPCOMING", scheduledAt: new Date(now + 60000), isDeleted: false,
  });
  await seed("match_entries", "m-secret__user_player-1", { matchId: "m-secret", userId: "player-1", slot: 1 });
  await seed("match_secrets", "m-secret", { matchId: "m-secret", roomId: "ROOM-1", roomPassword: "PASS-1" });
  const secret = await dispatchProtectedOperation(env, "/v1/getMatchSecret", playerClaims, { matchId: "m-secret" });
  assert.deepEqual(secret, { roomId: "ROOM-1", roomPassword: "PASS-1" });
  const adminSecret = await dispatchProtectedOperation(env, "/v1/adminGetMatchSecret", adminClaims, { matchId: "m-secret" });
  assert.equal(adminSecret.configured, true);
  await dispatchProtectedOperation(env, "/v1/adminSaveMatchSecrets", adminClaims, {
    matchId: "m-secret", roomId: "ROOM-2", roomPassword: "PASS-2",
  });
  assert.equal((await read("match_secrets", "m-secret")).data.roomId, "ROOM-2");
  assert.equal((await read("room_ready_jobs", "m-secret")).data.status, "PENDING");
  assert.equal((await read("room_ready_jobs", "m-secret")).data.scheduledAt.getTime(), now + 60000);
  const dueRoomJobs = await db.query("room_ready_jobs", {
    where: { compositeFilter: { op: "AND", filters: [
      { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PENDING" } } },
      { fieldFilter: { field: { fieldPath: "scheduledAt" }, op: "LESS_THAN_OR_EQUAL", value: { timestampValue: new Date(now + 5 * 60000).toISOString() } } },
    ] } },
    orderBy: [{ field: { fieldPath: "scheduledAt" }, direction: "ASCENDING" }],
    limit: 10,
  });
  assert.ok(dueRoomJobs.some((row) => row.id === "m-secret"));
  // Keep the room-secret fixture from being consumed by the dedicated room-ready test.
  await db.commit([db.updateWrite("room_ready_jobs", "m-secret", {
    status: "CANCELLED", cancelledAt: new Date(),
  }, { merge: true })]);
  await seed("matches", "m-cancel", { title: "Cancel Test", status: "UPCOMING", totalSlots: 2 });
  const debit = { system: 0, deposit: 5, winning: 0 };
  await seed("match_entries", "m-cancel__slot_1", { matchId: "m-cancel", userId: "player-2", slot: 1, walletDebit: debit });
  await seed("match_entries", "m-cancel__user_player-2", { matchId: "m-cancel", userId: "player-2", slot: 1, walletDebit: debit });
  await dispatchProtectedOperation(env, "/v1/adminCancelMatch", adminClaims, { matchId: "m-cancel", reason: "Test cancellation" });
  assert.equal((await read("users", "player-2")).data.depositBalance, 25);
  assert.equal((await read("push_notifications", "MATCH-CANCELLED-PUSH-m-cancel-player-2")).data.status, "PENDING");
  assert.deepEqual((await read("push_notifications", "MATCH-CANCELLED-PUSH-m-cancel-player-2")).data.userIds, ["player-2"]);
  assert.equal((await read("push_notifications", "MATCH-CANCELLED-m-cancel")).data.status, "PENDING");
  const repeatCancel = await dispatchProtectedOperation(env, "/v1/adminCancelMatch", adminClaims, { matchId: "m-cancel", reason: "Retry" });
  assert.equal(repeatCancel.alreadyCancelled, true);
  assert.equal((await read("users", "player-2")).data.depositBalance, 25);


  // One-time migration repairs legacy relative Resulted labels using real timestamps.
  await seed("matches", "m-legacy-free", {
    title: "Free Match", status: "RESULTED", resultTime: "Today, 06:30 PM",
    matchTime: "Today, 04:00 PM", scheduledAt: new Date("2026-12-13T12:30:00.000Z"),
  });
  await seed("result_settlements", "m-legacy-free", {
    matchId: "m-legacy-free", status: "SETTLED", settledAt: new Date("2026-12-13T13:00:00.000Z"),
  });
  await seed("matches", "m-legacy-no-marker", {
    title: "CS 1v1 OneTap", status: "RESULTED", resultTime: "Today, 08:00 PM", matchTime: "Today, 04:00 PM",
    scheduledAt: new Date("2026-12-15T14:30:00.000Z"),
  });
  const migrationResult = await backfillRelativeResultTimes(db);
  assert.equal(migrationResult.updated, 2);
  assert.equal((await read("matches", "m-legacy-free")).data.matchTime, "13 DEC 2026 • 06:00 PM");
  assert.equal((await read("matches", "m-legacy-free")).data.resultTime, "13 DEC 2026 • 06:30 PM");
  assert.equal((await read("matches", "m-legacy-no-marker")).data.matchTime, "15 DEC 2026 • 08:00 PM");
  assert.equal((await read("matches", "m-legacy-no-marker")).data.resultTime, "15 DEC 2026 • 08:00 PM");
  const migrationRetry = await backfillRelativeResultTimes(db);
  assert.equal(migrationRetry.alreadyCompleted, true);
  assert.equal(migrationRetry.updated, 0);

  await seed("matches", "m-settle", {
    title: "Settlement Test", status: "UPCOMING", matchTime: "Today, 05:30 PM",
    scheduledAt: new Date("2026-12-15T12:00:00.000Z"),
  });
  await seed("match_entries", "m-settle__slot_1", { matchId: "m-settle", userId: "player-1", ign: "P1", gameUid: "111111", slot: 1, position: "SLOT 1", kills: 0, prizeWon: 0, result: "PENDING" });
  await seed("match_entries", "m-settle__user_player-1", { matchId: "m-settle", userId: "player-1", ign: "P1", gameUid: "111111", slot: 1, position: "SLOT 1", kills: 0, prizeWon: 0, result: "PENDING" });
  await seed("match_entries", "m-settle__slot_2", { matchId: "m-settle", userId: "player-2", ign: "P2", gameUid: "222222", slot: 2, position: "SLOT 2", kills: 0, prizeWon: 0, result: "PENDING" });
  await seed("match_entries", "m-settle__user_player-2", { matchId: "m-settle", userId: "player-2", ign: "P2", gameUid: "222222", slot: 2, position: "SLOT 2", kills: 0, prizeWon: 0, result: "PENDING" });
  await seed("match_entries", "m-settle__slot_3", { matchId: "m-settle", userId: "player-3", ign: "P3", gameUid: "333333", slot: 3, position: "SLOT 3", kills: 0, prizeWon: 0, result: "PENDING" });
  await seed("match_entries", "m-settle__user_player-3", { matchId: "m-settle", userId: "player-3", ign: "P3", gameUid: "333333", slot: 3, position: "SLOT 3", kills: 0, prizeWon: 0, result: "PENDING" });
  const settlementInput = { matchId: "m-settle", resultNote: "Test result", results: [{ userId: "player-1", kills: 5, rank: 1, prize: 10 }, { userId: "player-2", kills: 2, rank: 2, prize: 5 }, { userId: "player-3", kills: 1, rank: 3, prize: 0 }] };
  await dispatchProtectedOperation(env, "/v1/adminSettleMatch", adminClaims, settlementInput);
  assert.equal((await read("result_settlements", "m-settle")).data.status, "SETTLED");
  assert.equal((await read("matches", "m-settle")).data.status, "RESULTED");
  assert.equal((await read("matches", "m-settle")).data.matchTime, "15 DEC 2026 • 05:30 PM");
  assert.deepEqual((await read("users", "player-2")).data.joinedMatches, ["m-settle"]);
  assert.deepEqual((await read("users", "player-1")).data.joinedMatches, ["m-join", "m-settle"]);
  assert.equal((await read("users", "player-1")).data.winningBalance, 60);
  assert.equal((await read("users", "player-2")).data.winningBalance, 10);
  assert.equal((await read("referral_claims", "player-3")).data.status, "REWARDED");
  assert.equal((await read("referral_claims", "player-3")).data.bonus, 5);
  assert.equal((await read("referral_claims", "player-3")).data.rewardMatchId, undefined);
  assert.equal((await read("passbook", "REF-player-3")).data.amount, 5);
  assert.equal((await read("passbook", "REF-player-3")).data.type, "REFERRAL_BONUS");
  assert.equal((await read("notifications", "REF-player-3")).data.cat, "WALLET");
  assert.equal((await read("push_notifications", "REF-PUSH-player-3")).data.status, "PENDING");
  assert.equal((await read("push_notifications", "RESULT-PUSH-m-settle-player-1")).data.status, "PENDING");
  assert.equal((await read("push_notifications", "RESULT-PUSH-m-settle-player-2")).data.status, "PENDING");
  assert.equal((await read("push_notifications", "RESULT-PUSH-m-settle-player-3")).data.status, "PENDING");
  assert.equal((await read("notifications", "RESULT-m-settle-player-3")).data.cat, "RESULT");
  const rosterRows = await db.query("match_roster", { where: { fieldFilter: { field: { fieldPath: "matchId" }, op: "EQUAL", value: { stringValue: "m-settle" } } }, limit: 10 });
  const firstPlace = rosterRows.find((row) => row.data.displayName === "PLAYER ONE");
  const secondPlace = rosterRows.find((row) => row.data.displayName === "PLAYER TWO");
  assert.equal(firstPlace.data.result, "WIN");
  assert.equal(secondPlace.data.result, "LOSS");
  assert.equal(secondPlace.data.prizeWon, 5);
  assert.equal((await read("passbook", "WIN-m-settle-player-2")).data.amount, 5);
  assert.equal(rosterRows.length, 3);
  assert.ok(rosterRows.every((row) => row.data.userId === undefined && row.data.gameUid === undefined));
  const boardRows = await db.query("trusted_leaderboard", { limit: 10 });
  assert.equal(boardRows.length, 3);
  const playerOneBoard = boardRows.find((row) => row.data.userId === "player-1");
  assert.equal(playerOneBoard.data.totalKills, 5);
  assert.equal(playerOneBoard.data.totalWonCoins, 10);
  // Simulate a legacy RESULTED match whose players are missing from joinedMatches.
  await db.commit([db.updateWrite("users", "player-2", { joinedMatches: [] }, { merge: true })]);
  await dispatchProtectedOperation(env, "/v1/adminSettleMatch", adminClaims, { ...settlementInput, results: [] });
  assert.deepEqual((await read("users", "player-2")).data.joinedMatches, ["m-settle"]);
  const repairedRoster = await db.query("match_roster", { where: { fieldFilter: {
    field: { fieldPath: "matchId" }, op: "EQUAL", value: { stringValue: "m-settle" },
  } }, limit: 10 });
  const repairedPlayerTwo = repairedRoster.find((row) => row.data.displayName === "PLAYER TWO");
  assert.ok(repairedPlayerTwo);
  assert.equal(repairedPlayerTwo.data.userId, undefined);
  assert.equal(repairedPlayerTwo.data.gameUid, undefined);
  assert.equal(repairedPlayerTwo.data.result, "LOSS");
  assert.equal(repairedPlayerTwo.data.prizeWon, 5);
  const boardAgain = await db.query("trusted_leaderboard", { limit: 10 });
  assert.equal(boardAgain.find((row) => row.data.userId === "player-1").data.totalKills, 5);
  assert.equal(boardAgain.find((row) => row.data.userId === "player-1").data.totalWonCoins, 10);
  assert.equal((await read("users", "player-1")).data.winningBalance, 60);

  await dispatchProtectedOperation(env, "/v1/adminSetUserBlocked", adminClaims, {
    userId: "player-2", blocked: true, reason: "Test block",
  });
  assert.equal((await read("users", "player-2")).data.isBlocked, true);
  await dispatchProtectedOperation(env, "/v1/adminAdjustWallet", adminClaims, {
    userId: "player-2", bucket: "systemBalance", delta: 5, reason: "Test credit", operationId: "ADJ_TEST_1",
  });
  assert.equal((await read("users", "player-2")).data.systemBalance, 5);

  // Admin backfills: leaderboard projection, prize analytics and legacy schedules.
  const leaderboardBackfill = await dispatchProtectedOperation(env, "/v1/adminBackfillLeaderboard", adminClaims, {});
  assert.equal(leaderboardBackfill.ok, true);
  assert.ok(leaderboardBackfill.scanned >= 3);
  assert.equal(leaderboardBackfill.completed, true);
  assert.equal((await read("settings", "leaderboard_backfill_v3")).data.status, "COMPLETED");
  const legacyBoard = await db.query("leaderboard", { limit: 20 });
  assert.ok(legacyBoard.some((row) => row.data.displayName === "PLAYER ONE"));
  assert.ok(!legacyBoard.some((row) => row.data.displayName === "PLAYER TWO"));
  // Each settled participant has mirrored slot/user match_entries documents.
  // Backfill must count one result per match+user, not double the statistics.
  assert.equal((await read("users", "player-1")).data.totalKills, 5);
  assert.equal((await read("users", "player-1")).data.totalWonCoins, 10);

  await seed("settings", "battle_arena_analytics", { totalPrizeDistributed: 2 });
  await seed("passbook", "BACKFILL_WIN_1", { userId: "player-1", type: "MATCH_WON", amount: 12, createdAt: new Date(now - 86400000) });
  await seed("passbook", "BACKFILL_WIN_2", { userId: "player-2", type: "MATCH_WON", amount: 8, createdAt: new Date(now - 43200000) });
  const prizeBackfill = await dispatchProtectedOperation(env, "/v1/adminBackfillPrizeAnalytics", adminClaims, {});
  assert.equal(prizeBackfill.ok, true);
  // Includes the 15 coins from the earlier settlement plus the 20 seeded legacy coins, less the 2 already tracked.
  assert.equal(prizeBackfill.legacyPrizeDistributed, 33);
  assert.equal((await read("settings", "prize_analytics_backfill_v1")).data.status, "COMPLETED");
  const prizeRetry = await dispatchProtectedOperation(env, "/v1/adminBackfillPrizeAnalytics", adminClaims, {});
  assert.equal(prizeRetry.alreadyCompleted, true);

  await seed("matches", "m-schedule-backfill", {
    status: "RESULTED", matchTime: "Today, 10:00 AM", createdAt: new Date(now - 3600000),
  });
  await seed("matches", "m-schedule-upcoming", {
    status: "UPCOMING", matchTime: "Tomorrow, 09:00 PM", createdAt: new Date(now - 3600000),
  });
  const scheduleBackfill = await dispatchProtectedOperation(env, "/v1/adminBackfillMatchSchedules", adminClaims, {});
  assert.equal(scheduleBackfill.ok, true);
  assert.ok((await read("matches", "m-schedule-backfill")).data.scheduledAt instanceof Date);
  assert.ok((await read("matches", "m-schedule-upcoming")).data.scheduledAt instanceof Date);
  assert.equal((await read("match_start_jobs", "m-schedule-upcoming")).data.status, "PENDING");
  const scheduleRetry = await dispatchProtectedOperation(env, "/v1/adminBackfillMatchSchedules", adminClaims, {});
  assert.equal(scheduleRetry.alreadyCompleted, true);

  // Backfill also creates the start outbox for the earlier m-secret fixture.
  // Retire that unrelated job only after backfill, so the scheduler assertions
  // below exercise their own due and notice fixtures deterministically.
  const secretStartJob = await read("match_start_jobs", "m-secret");
  assert.equal(secretStartJob.exists, true);
  await db.commit([db.updateWrite("match_start_jobs", "m-secret", {
    status: "CANCELLED", cancelledAt: new Date(),
  }, { merge: true })]);

  const targeted = await dispatchProtectedOperation(env, "/v1/adminNotifyUsers", adminClaims, {
    userIds: ["player-1", "player-2", "player-3"], title: "Targeted test", body: "Selected recipients only.",
    operationId: "USER_NOTICE_TEST",
  });
  assert.equal(targeted.recipientCount, 2);
  assert.equal(targeted.skippedCount, 1);
  assert.equal((await read("notifications", "ADMIN-USER-USER_NOTICE_TEST-player-1")).data.userId, "player-1");
  assert.equal((await read("notifications", "ADMIN-USER-USER_NOTICE_TEST-player-3")).data.userId, "player-3");
  assert.equal((await read("notifications", "ADMIN-USER-USER_NOTICE_TEST-player-2")).exists, false);
  const targetedPush = await read("push_notifications", "ADMIN-USER-PUSH-USER_NOTICE_TEST");
  assert.equal(targetedPush.data.status, "PENDING");
  assert.deepEqual(targetedPush.data.userIds, ["player-1", "player-3"]);

  // Admin match mutations are authenticated Worker operations and create the
  // public match notice in the same commit as the match document.
  const newSchedule = new Date(Date.now() + 2 * 3600000);
  await dispatchProtectedOperation(env, "/v1/adminCreateMatch", adminClaims, {
    matchId: "m-admin-create", title: "Admin Create", mode: "SOLO", map: "Bermuda",
    matchTime: "Today, 08:00 PM", scheduledAt: newSchedule, entryFee: 20,
    prizePool: 100, perKill: 10, totalSlots: 20, banner: "assets/banner_01.png",
  });
  assert.equal((await read("matches", "m-admin-create")).data.status, "UPCOMING");
  assert.equal((await read("match_start_jobs", "m-admin-create")).data.status, "PENDING");
  assert.equal((await read("match_start_jobs", "m-admin-create")).data.scheduledAt.getTime(), newSchedule.getTime());
  assert.equal((await read("match_start_jobs", "m-admin-create")).data.notifyAt.getTime(), newSchedule.getTime() - 10 * 60000);
  assert.equal((await read("notifications", "MATCH-NEW-m-admin-create")).data.matchId, "m-admin-create");
  assert.equal((await read("push_notifications", "MATCH-NEW-m-admin-create")).data.status, "PENDING");
  const preEditMatch = (await read("matches", "m-admin-create")).data;
  await db.commit([db.updateWrite("matches", "m-admin-create", { roomId: "legacy-secret", roomPassword: "legacy-password" }, { merge: true })]);
  await seed("match_secrets", "m-admin-create", {
    matchId: "m-admin-create", roomId: "ROOM-OLD", roomPassword: "PASS-OLD",
  });
  await seed("room_ready_jobs", "m-admin-create", {
    status: "PENDING", scheduledAt: newSchedule, notifiedUserIds: ["player-1"],
  });
  await seed("match_entries", "m-admin-create__slot_1", {
    matchId: "m-admin-create", userId: "player-1", slot: 1,
  });
  await dispatchProtectedOperation(env, "/v1/adminUpdateMatch", adminClaims, {
    matchId: "m-admin-create", title: "Admin Create Updated", map: "Kalahari",
    matchTime: "Today, 09:00 PM", scheduledAt: new Date(Date.now() + 3 * 3600000),
    entryFee: 25, prizePool: 120, perKill: 12,
  });
  assert.equal((await read("matches", "m-admin-create")).data.title, "Admin Create Updated");
  assert.equal((await read("matches", "m-admin-create")).data.totalSlots, 20);
  assert.equal((await read("match_start_jobs", "m-admin-create")).data.scheduledAt.getTime(),
    (await read("matches", "m-admin-create")).data.scheduledAt.getTime());
  assert.equal((await read("matches", "m-admin-create")).data.roomId, null);
  assert.equal((await read("matches", "m-admin-create")).data.roomPassword, null);
  assert.equal((await read("match_secrets", "m-admin-create")).data.roomPassword, "PASS-OLD");
  assert.equal((await read("room_ready_jobs", "m-admin-create")).data.scheduledAt.getTime(),
    (await read("matches", "m-admin-create")).data.scheduledAt.getTime());
  assert.deepEqual((await read("room_ready_jobs", "m-admin-create")).data.notifiedUserIds, []);
  const rescheduledJobs = await db.query("push_notifications", {
    where: { fieldFilter: { field: { fieldPath: "matchId" }, op: "EQUAL", value: { stringValue: "m-admin-create" } } },
    limit: 20,
  });
  assert.ok(rescheduledJobs.some((row) => row.data.title === "📢 YOUR MATCH HAS BEEN RESCHEDULED"));
  const editedSchedule = (await read("matches", "m-admin-create")).data.scheduledAt.getTime();
  const privateRescheduleId = "MATCH-RESCHEDULED-PUSH-m-admin-create-" + editedSchedule + "-player-1";
  assert.equal((await read("push_notifications", privateRescheduleId)).exists, true);
  await dispatchProtectedOperation(env, "/v1/adminUpdateMatch", adminClaims, {
    matchId: "m-admin-create", title: "Admin Create Updated", map: "Kalahari",
    matchTime: "Today, 10:00 PM", scheduledAt: new Date(Date.now() + 4 * 3600000),
    entryFee: 25, prizePool: 120, perKill: 12, clearRoomSecrets: true,
  });
  assert.equal((await read("match_secrets", "m-admin-create")).exists, false);
  assert.equal((await read("room_ready_jobs", "m-admin-create")).data.status, "CANCELLED");
  await dispatchProtectedOperation(env, "/v1/adminCloneMatch", adminClaims, {
    sourceMatchId: "m-admin-create", newMatchId: "m-admin-clone",
  });
  assert.equal((await read("matches", "m-admin-clone")).data.status, "UPCOMING");
  assert.equal((await read("matches", "m-admin-clone")).data.filledSlots, 0);
  assert.equal((await read("matches", "m-admin-clone")).data.scheduledAt.getTime(),
    (await read("matches", "m-admin-create")).data.scheduledAt.getTime());
  assert.equal((await read("match_start_jobs", "m-admin-clone")).data.status, "PENDING");
  assert.equal((await read("push_notifications", "MATCH-NEW-m-admin-clone")).exists, true);
  await dispatchProtectedOperation(env, "/v1/adminSetMatchLive", adminClaims, { matchId: "m-admin-create" });
  assert.equal((await read("matches", "m-admin-create")).data.status, "ONGOING");
  assert.equal((await read("match_start_jobs", "m-admin-create")).data.status, "CANCELLED");
  await dispatchProtectedOperation(env, "/v1/adminSoftDeleteMatch", adminClaims, { matchId: "m-admin-clone" });
  assert.equal((await read("matches", "m-admin-clone")).data.isDeleted, true);
  await assert.rejects(
    dispatchProtectedOperation(env, "/v1/adminSetMatchLive", playerClaims, { matchId: "m-admin-clone" }),
    (error) => error.status === 403,
  );

  await seed("matches", "m-low-slots", {
    title: "Low Slots", status: "UPCOMING", scheduledAt: new Date(Date.now() + 3600000),
    totalSlots: 2, entryFee: 0, filledSlots: 0, isDeleted: false,
  });
  await dispatchProtectedOperation(env, "/v1/joinMatch", playerClaims, {
    matchId: "m-low-slots", ign: "P1", gameUid: "123456", slot: 1,
    position: "SLOT 1", operationId: "JOIN_LOW_SLOTS_1",
  });
  assert.equal((await read("push_notifications", "MATCH-SLOTS-m-low-slots-1")).data.status, "PENDING");

  const soonSchedule = new Date(Date.now() + 4 * 60000);
  await dispatchProtectedOperation(env, "/v1/adminCreateMatch", adminClaims, {
    matchId: "m-admin-soon", title: "Soon Match", mode: "SOLO", map: "Bermuda",
    matchTime: "Today, 07:00 PM", scheduledAt: soonSchedule,
    entryFee: 20, prizePool: 100, perKill: 10, totalSlots: 10,
    banner: "assets/banner_01.png",
  });
  assert.equal((await read("match_start_jobs", "m-admin-soon")).data.status, "PENDING");
  assert.equal((await read("match_start_jobs", "m-admin-soon")).data.notifyAt.getTime(), soonSchedule.getTime() - 5 * 60000);
  assert.equal((await read("push_notifications", "MATCH-START-m-admin-soon-" + soonSchedule.getTime())).exists, false);

  await db.commit([db.updateWrite("match_start_jobs", "m-admin-soon", { status: "CANCELLED" }, { merge: true })]);
  const startNoticeSchedule = new Date(Date.now() + 4 * 60000);
  await seed("matches", "m-start-notice-test", {
    title: "Start Notice Test", mode: "SOLO", map: "Bermuda", status: "UPCOMING",
    totalSlots: 10, scheduledAt: startNoticeSchedule, isDeleted: false,
  });
  await seed("match_start_jobs", "m-start-notice-test", {
    matchId: "m-start-notice-test", status: "PENDING", scheduledAt: startNoticeSchedule,
    notifyAt: new Date(Date.now() - 1000),
  });
  const dueSchedule = new Date(Date.now() - 60000);
  await seed("matches", "m-start-due-test", {
    title: "Start Due Test", status: "UPCOMING", scheduledAt: dueSchedule,
    totalSlots: 10, isDeleted: false,
  });
  await seed("match_start_jobs", "m-start-due-test", {
    matchId: "m-start-due-test", status: "PENDING", scheduledAt: dueSchedule,
    notifyAt: new Date(Date.now() - 6 * 60000),
  });
  const firstStartPass = await processMatchStartJobs(db, Date.now());
  const secondStartPass = await processMatchStartJobs(db, Date.now());
  const dueResult = firstStartPass.started ? firstStartPass : secondStartPass;
  const startResult = firstStartPass.notices ? firstStartPass : secondStartPass;
  assert.equal(dueResult.started, 1);
  assert.equal((await read("matches", "m-start-due-test")).data.status, "ONGOING");
  assert.equal(startResult.notices, 1);
  const persistedStartSchedule = (await read("matches", "m-start-notice-test")).data.scheduledAt;
  const startNoticeId = "MATCH-START-m-start-notice-test-" + persistedStartSchedule.getTime();
  assert.equal((await read("notifications", startNoticeId)).exists, true);
  assert.equal((await read("push_notifications", startNoticeId)).data.status, "PENDING");
  assert.equal((await read("match_start_jobs", "m-start-notice-test")).data.status, "PENDING");
  assert.equal((await read("match_start_jobs", "m-start-notice-test")).data.notifyAt.getTime(), persistedStartSchedule.getTime());
  const noticeAtStart = await processMatchStartJobs(db, persistedStartSchedule.getTime() + 1000);
  assert.equal(noticeAtStart.started, 1);
  assert.equal((await read("matches", "m-start-notice-test")).data.status, "ONGOING");
  assert.equal((await read("match_start_jobs", "m-start-notice-test")).data.status, "COMPLETED");
  assert.equal((await read("notifications", startNoticeId)).exists, true);
  assert.equal((await read("push_notifications", startNoticeId)).data.status, "PENDING");

  const roomSchedule = new Date(Date.now() + 2 * 60000);
  await seed("matches", "m-room-ready-test", {
    title: "Room Ready Test", status: "UPCOMING", scheduledAt: roomSchedule,
    totalSlots: 10, isDeleted: false,
  });
  await seed("match_entries", "m-room-ready-test__p1", { matchId: "m-room-ready-test", userId: "player-1" });
  await seed("match_entries", "m-room-ready-test__p2", { matchId: "m-room-ready-test", userId: "player-2" });
  await seed("room_ready_jobs", "m-room-ready-test", {
    status: "PENDING", scheduledAt: roomSchedule, notifiedUserIds: [],
  });
  const roomResult = await processRoomReady(db, Date.now());
  assert.equal(roomResult.completed, 1);
  assert.equal((await read("notifications", "ROOM-READY-m-room-ready-test-player-1")).exists, true);
  assert.equal((await read("push_notifications", "ROOM-READY-m-room-ready-test-player-1")).data.userIds[0], "player-1");
  assert.equal((await read("push_notifications", "ROOM-READY-m-room-ready-test-player-2")).exists, true);

  await seed("match_entries", "m-room-ready-test__p3", { matchId: "m-room-ready-test", userId: "player-3" });
  await db.commit([db.updateWrite("room_ready_jobs", "m-room-ready-test", { status: "PENDING" }, { merge: true })]);
  await processRoomReady(db, Date.now());
  assert.equal((await read("notifications", "ROOM-READY-m-room-ready-test-player-3")).exists, true);
  assert.equal((await read("push_notifications", "ROOM-READY-m-room-ready-test-player-3")).exists, true);
  assert.equal((await read("room_ready_jobs", "m-room-ready-test")).data.notifiedUserIds.length, 3);
});


test("admin match capacity updates allow four-group slots but never cut off occupied slots", { skip: !host, timeout: 120_000 }, async () => {
  const db = new FirestoreRest({
    projectId,
    getAccessToken: async () => "owner",
    apiBase: "http://" + host + "/v1",
  });
  const env = { FIREBASE_PROJECT_ID: projectId, FIRESTORE_EMULATOR_HOST: host };
  const adminClaims = { sub: "admin-capacity", admin: true };
  const now = Date.now();
  await db.commit([
    db.createWrite("matches", "m-capacity", {
      title: "Duo BR Full Map Tournament", mode: "DUO BR FULL MAP TOURNAMENT",
      status: "UPCOMING", scheduledAt: new Date(now + 3600000),
      matchTime: "Test schedule", totalSlots: 48, filledSlots: 2,
      entryFee: 30, prizePool: 1000, perKill: 25,
    }),
    db.createWrite("match_entries", "m-capacity__slot_4", {
      matchId: "m-capacity", userId: "player-capacity", slot: 4,
    }),
  ]);
  await assert.rejects(
    dispatchProtectedOperation(env, "/v1/adminUpdateMatch", adminClaims, {
      matchId: "m-capacity", title: "Duo BR Full Map Tournament", map: "Bermuda Full Map",
      matchTime: "Test schedule", scheduledAt: new Date(now + 3600000).toISOString(),
      entryFee: 30, prizePool: 1000, perKill: 25, totalSlots: 3,
    }),
    (error) => error.status === 412,
  );
  assert.equal((await db.get("matches", "m-capacity")).data.totalSlots, 48);
  const updated = await dispatchProtectedOperation(env, "/v1/adminUpdateMatch", adminClaims, {
    matchId: "m-capacity", title: "Duo BR Full Map Tournament", map: "Bermuda Full Map",
    matchTime: "Test schedule", scheduledAt: new Date(now + 3600000).toISOString(),
    entryFee: 30, prizePool: 1000, perKill: 25, totalSlots: 4,
  });
  assert.equal(updated.ok, true);
  assert.equal((await db.get("matches", "m-capacity")).data.totalSlots, 4);
  await assert.rejects(
    dispatchProtectedOperation(env, "/v1/adminUpdateMatch", adminClaims, {
      matchId: "m-capacity", title: "Duo BR Full Map Tournament", map: "Bermuda Full Map",
      matchTime: "Test schedule", scheduledAt: new Date(now + 3600000).toISOString(),
      entryFee: 30, prizePool: 1000, perKill: 25, totalSlots: 6,
    }),
    (error) => error.status === 400 && /exactly four slots/.test(error.message),
  );
  assert.equal((await db.get("matches", "m-capacity")).data.totalSlots, 4);
});


test("existing profiles receive a safe referral code repair without overwriting another owner", { skip: !host, timeout: 30_000 }, async () => {
  const db = new FirestoreRest({
    projectId,
    getAccessToken: async () => "owner",
    apiBase: "http://" + host + "/v1",
  });
  const env = { FIREBASE_PROJECT_ID: projectId, FIRESTORE_EMULATOR_HOST: host };
  await db.commit([
    db.createWrite("users", "legacy-no-code", {
      uid: "legacy-no-code", name: "Legacy Player", username: "LEGACY PLAYER",
      role: "player", isAdmin: false, isBlocked: false,
    }),
    db.createWrite("users", "legacy-unmapped", {
      uid: "legacy-unmapped", name: "Old Code Player", username: "OLD CODE PLAYER",
      myReferralCode: "OLD-CODE", role: "player", isAdmin: false, isBlocked: false,
    }),
    db.createWrite("users", "legacy-conflict", {
      uid: "legacy-conflict", name: "Conflict User", username: "CONFLICT USER",
      myReferralCode: "TAKEN-CODE", role: "player", isAdmin: false, isBlocked: false,
    }),
    db.createWrite("referral_codes", "TAKEN-CODE", { uid: "another-player" }),
  ]);

  const first = await createPlayerProfile(env, "legacy-no-code", { sub: "legacy-no-code" }, {
    name: "Legacy Player", phone: "Not Provided",
  });
  assert.equal(first.created, false);
  assert.match(first.referralCode, /^LEGACYPLAYER-[A-Z0-9]+$/);
  assert.equal((await db.get("users", "legacy-no-code")).data.myReferralCode, first.referralCode);
  assert.equal((await db.get("referral_codes", first.referralCode)).data.uid, "legacy-no-code");

  const retry = await createPlayerProfile(env, "legacy-no-code", { sub: "legacy-no-code" }, {
    name: "Legacy Player", phone: "Not Provided",
  });
  assert.equal(retry.referralCode, first.referralCode);

  const unmapped = await createPlayerProfile(env, "legacy-unmapped", { sub: "legacy-unmapped" }, {
    name: "Old Code Player", phone: "Not Provided",
  });
  assert.equal(unmapped.referralCode, "OLD-CODE");
  assert.equal((await db.get("referral_codes", "OLD-CODE")).data.uid, "legacy-unmapped");

  const conflict = await createPlayerProfile(env, "legacy-conflict", { sub: "legacy-conflict" }, {
    name: "Conflict User", phone: "Not Provided",
  });
  assert.notEqual(conflict.referralCode, "TAKEN-CODE");
  assert.equal((await db.get("referral_codes", "TAKEN-CODE")).data.uid, "another-player");
  assert.equal((await db.get("referral_codes", conflict.referralCode)).data.uid, "legacy-conflict");
});


test("adminCreateMatch enforces exactly four slots for Duo BR and Clash Squad 2v2", { skip: !host, timeout: 30_000 }, async () => {
  const env = { FIREBASE_PROJECT_ID: projectId, FIRESTORE_EMULATOR_HOST: host };
  const db = new FirestoreRest({
    projectId,
    getAccessToken: async () => "owner",
    apiBase: "http://" + host + "/v1",
  });
  const adminClaims = { sub: "admin-slot-test", admin: true };
  const future = new Date(Date.now() + 60 * 60 * 1000);
  const base = {
    title: "Duo BR Full Map Tournament",
    mode: "DUO BR FULL MAP TOURNAMENT",
    map: "Bermuda Full Map",
    matchTime: "Today, 01:00 PM",
    scheduledAt: future,
    entryFee: 0,
    prizePool: 100,
    perKill: 5,
  };
  const created = await dispatchProtectedOperation(env, "/v1/adminCreateMatch", adminClaims, {
    ...base, matchId: "m-duo-default",
  });
  assert.equal(created.ok, true);
  assert.equal((await db.get("matches", "m-duo-default")).data.totalSlots, 4);

  await assert.rejects(
    dispatchProtectedOperation(env, "/v1/adminCreateMatch", adminClaims, {
      ...base, matchId: "m-duo-invalid", totalSlots: 8,
    }),
    (error) => error.status === 400 && /exactly four slots/.test(error.message),
  );
  assert.equal((await db.get("matches", "m-duo-invalid")).exists, false);

  const alias = await dispatchProtectedOperation(env, "/v1/adminCreateMatch", adminClaims, {
    ...base,
    matchId: "m-duo-alias",
    title: "Duo BR Full Map Tournament #Legacy",
    mode: "Duo BR",
  });
  assert.equal(alias.ok, true);
  assert.equal((await db.get("matches", "m-duo-alias")).data.totalSlots, 4);

  const clash = await dispatchProtectedOperation(env, "/v1/adminCreateMatch", adminClaims, {
    ...base,
    matchId: "m-cs2v2-default",
    title: "Clash Squad 2v2 Tournament",
    mode: "CLASH SQUAD 2V2 TOURNAMENT",
    totalSlots: 4,
  });
  assert.equal(clash.ok, true);
  assert.equal((await db.get("matches", "m-cs2v2-default")).data.totalSlots, 4);
});


test("leaderboard backfill paginates beyond 100 users and completes without an empty extra pass", { skip: !host, timeout: 60_000 }, async () => {
  const isolatedProjectId = projectId + "-leaderboard-pagination";
  const db = new FirestoreRest({
    projectId: isolatedProjectId,
    getAccessToken: async () => "owner",
    apiBase: "http://" + host + "/v1",
  });
  const env = { FIREBASE_PROJECT_ID: isolatedProjectId, FIRESTORE_EMULATOR_HOST: host };
  const adminClaims = { sub: "admin-leaderboard-test", admin: true };
  const writes = [];
  for (let i = 0; i < 205; i++) {
    const id = "backfill-user-" + String(i).padStart(3, "0");
    writes.push(db.createWrite("users", id, {
      uid: id, name: "Backfill Player " + i, username: "BACKFILL " + i,
      role: "player", isAdmin: false, isBlocked: false,
      totalKills: i, totalWonCoins: i * 3,
    }));
  }
  await db.commit(writes);

  const first = await dispatchProtectedOperation(env, "/v1/adminBackfillLeaderboard", adminClaims, {});
  assert.equal(first.scanned, 100);
  assert.equal(first.hasMore, true);
  await db.commit([db.updateWrite("settings", "leaderboard_backfill_v3", {
    leaseUntil: new Date(Date.now() - 1000),
  }, { merge: true })]);

  const second = await dispatchProtectedOperation(env, "/v1/adminBackfillLeaderboard", adminClaims, {});
  assert.equal(second.scanned, 100);
  assert.equal(second.hasMore, true);
  await db.commit([db.updateWrite("settings", "leaderboard_backfill_v3", {
    leaseUntil: new Date(Date.now() - 1000),
  }, { merge: true })]);

  const third = await dispatchProtectedOperation(env, "/v1/adminBackfillLeaderboard", adminClaims, {});
  assert.equal(third.scanned, 5);
  assert.equal(third.completed, true);
  assert.equal(third.hasMore, false);
  const board = await db.query("leaderboard", { limit: 300 });
  assert.equal(board.length, 205);
  const marker = await db.get("settings", "leaderboard_backfill_v3");
  assert.equal(marker.data.status, "COMPLETED");
  assert.equal(marker.data.scannedTotal, 205);
});


test("scheduler processes multiple due match-start and room-ready jobs in one cron pass", { skip: !host, timeout: 60_000 }, async () => {
  const isolatedProjectId = projectId + "-scheduler-batch";
  const db = new FirestoreRest({
    projectId: isolatedProjectId,
    getAccessToken: async () => "owner",
    apiBase: "http://" + host + "/v1",
  });
  const now = Date.now();
  const scheduledAt = new Date(now + 4 * 60 * 1000);
  const writes = [];
  for (let i = 1; i <= 3; i++) {
    const id = "batch-match-" + i;
    writes.push(
      db.createWrite("matches", id, {
        title: "Batch Match " + i, mode: "DUO BR FULL MAP TOURNAMENT",
        status: "UPCOMING", scheduledAt, totalSlots: 4, filledSlots: 1,
      }),
      db.createWrite("match_start_jobs", id, {
        matchId: id, status: "PENDING", scheduledAt,
        notifyAt: new Date(now - 60_000),
      }),
      db.createWrite("room_ready_jobs", id, {
        matchId: id, status: "PENDING", scheduledAt, notifiedUserIds: [],
      }),
      db.createWrite("match_secrets", id, { roomId: "ROOM-" + i, roomPassword: "PASS-" + i }),
      db.createWrite("match_entries", id + "__player", { matchId: id, userId: "batch-player-" + i, slot: 1 }),
    );
  }
  await db.commit(writes);

  const startSummary = await processMatchStartJobs(db, now);
  assert.equal(startSummary.scanned, 3);
  assert.equal(startSummary.notices, 3);
  for (let i = 1; i <= 3; i++) {
    assert.equal((await db.get("push_notifications", "MATCH-START-batch-match-" + i + "-" + scheduledAt.getTime())).exists, true);
  }

  const roomSummary = await processRoomReady(db, now);
  assert.equal(roomSummary.scanned, 3);
  assert.equal(roomSummary.queued, 3);
  assert.equal(roomSummary.completed, 3);
  for (let i = 1; i <= 3; i++) {
    const id = "batch-match-" + i;
    assert.equal((await db.get("room_ready_jobs", id)).data.status, "COMPLETED");
    assert.equal((await db.get("push_notifications", "ROOM-READY-" + id + "-batch-player-" + i)).exists, true);
  }
});


test("leaderboard backfill preserves existing stats and derives missing legacy stats from entries and passbook", { skip: !host, timeout: 60_000 }, async () => {
  const isolatedProjectId = projectId + "-leaderboard-derived-stats";
  const db = new FirestoreRest({
    projectId: isolatedProjectId,
    getAccessToken: async () => "owner",
    apiBase: "http://" + host + "/v1",
  });
  const env = { FIREBASE_PROJECT_ID: isolatedProjectId, FIRESTORE_EMULATOR_HOST: host };
  const adminClaims = { sub: "admin-leaderboard-derived-test", admin: true };
  const hash = (uid) => createHash("sha256").update(uid).digest("hex");
  const existingUid = "legacy-existing-board-user";
  const derivedUid = "legacy-derived-only-user";
  const currentUid = "current-stats-user";
  const writes = [
    db.createWrite("users", existingUid, {
      uid: existingUid, username: "EXISTING BOARD USER", role: "player", isAdmin: false, isBlocked: false,
    }),
    db.createWrite("leaderboard", hash(existingUid), {
      displayName: "EXISTING BOARD USER", totalKills: 12, totalWonCoins: 450,
    }),
    db.createWrite("match_entries", existingUid + "__m1", { userId: existingUid, matchId: "m1", kills: 3, prizeWon: 200 }),
    db.createWrite("match_entries", existingUid + "__m2", { userId: existingUid, matchId: "m2", kills: 4, prizeWon: 300 }),
    db.createWrite("passbook", "existing-win-1", { userId: existingUid, type: "MATCH_WON", amount: 200 }),
    db.createWrite("passbook", "existing-win-2", { userId: existingUid, type: "MATCH_WON", amount: 300 }),

    db.createWrite("users", derivedUid, {
      uid: derivedUid, username: "DERIVED USER", role: "player", isAdmin: false, isBlocked: false,
    }),
    db.createWrite("match_entries", derivedUid + "__m1", { userId: derivedUid, matchId: "m1", kills: 5, prizeWon: 125 }),
    db.createWrite("passbook", "derived-win-1", { userId: derivedUid, type: "MATCH_WON", amount: 125 }),

    db.createWrite("users", currentUid, {
      uid: currentUid, username: "CURRENT USER", role: "player", isAdmin: false, isBlocked: false,
      totalKills: 20, totalWonCoins: 800,
    }),
    db.createWrite("leaderboard", hash(currentUid), {
      displayName: "CURRENT USER", totalKills: 10, totalWonCoins: 500,
    }),
    db.createWrite("match_entries", currentUid + "__m1", { userId: currentUid, matchId: "m1", kills: 6, prizeWon: 300 }),
    db.createWrite("passbook", "current-win-1", { userId: currentUid, type: "MATCH_WON", amount: 300 }),
  ];
  await db.commit(writes);

  const result = await dispatchProtectedOperation(env, "/v1/adminBackfillLeaderboard", adminClaims, {});
  assert.equal(result.completed, true);
  const existingBoard = await db.get("leaderboard", hash(existingUid));
  assert.equal(existingBoard.data.totalKills, 12);
  assert.equal(existingBoard.data.totalWonCoins, 500);
  const existingUser = await db.get("users", existingUid);
  assert.equal(existingUser.data.totalKills, 12);
  assert.equal(existingUser.data.totalWonCoins, 500);

  const derivedBoard = await db.get("leaderboard", hash(derivedUid));
  assert.equal(derivedBoard.data.totalKills, 5);
  assert.equal(derivedBoard.data.totalWonCoins, 125);
  const derivedUser = await db.get("users", derivedUid);
  assert.equal(derivedUser.data.totalKills, 5);
  assert.equal(derivedUser.data.totalWonCoins, 125);

  const currentBoard = await db.get("leaderboard", hash(currentUid));
  assert.equal(currentBoard.data.totalKills, 20);
  assert.equal(currentBoard.data.totalWonCoins, 800);
});

test("leaderboard backfill paginates all source rows beyond one Firestore page", { skip: !host, timeout: 90_000 }, async () => {
  const isolatedProjectId = projectId + "-leaderboard-source-pagination";
  const db = new FirestoreRest({
    projectId: isolatedProjectId,
    getAccessToken: async () => "owner",
    apiBase: "http://" + host + "/v1",
  });
  const env = { FIREBASE_PROJECT_ID: isolatedProjectId, FIRESTORE_EMULATOR_HOST: host };
  const adminClaims = { sub: "admin-leaderboard-source-pagination", admin: true };
  const uid = "source-pagination-player";
  await db.commit([db.createWrite("users", uid, {
    uid, username: "SOURCE PAGINATION PLAYER", role: "player", isAdmin: false, isBlocked: false,
  })]);
  for (let start = 0; start < 405; start += 200) {
    const writes = [];
    for (let i = start; i < Math.min(start + 200, 405); i++) {
      writes.push(
        db.createWrite("match_entries", uid + "__match-" + String(i).padStart(3, "0"), {
          userId: uid, matchId: "match-" + i, kills: 1, prizeWon: 1,
        }),
        db.createWrite("passbook", "win-" + String(i).padStart(3, "0"), {
          userId: uid, type: "MATCH_WON", amount: 1,
        }),
      );
    }
    await db.commit(writes);
  }

  const result = await dispatchProtectedOperation(env, "/v1/adminBackfillLeaderboard", adminClaims, {});
  assert.equal(result.completed, true);
  const user = await db.get("users", uid);
  assert.equal(user.data.totalKills, 405);
  assert.equal(user.data.totalWonCoins, 405);
  const board = await db.get("leaderboard", createHash("sha256").update(uid).digest("hex"));
  assert.equal(board.data.totalKills, 405);
  assert.equal(board.data.totalWonCoins, 405);
});
