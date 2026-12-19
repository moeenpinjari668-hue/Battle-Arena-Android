import test from "node:test";
import assert from "node:assert/strict";
import { PROTECTED_OPERATION_PATHS, dispatchProtectedOperation } from "../src/operations.js";

const adminPaths = new Set([
  "/v1/adminSavePaymentMethod",
  "/v1/adminDeactivatePaymentMethod",
  "/v1/adminReviewDeposit",
  "/v1/adminReviewWithdrawal",
  "/v1/adminGetMatchSecret",
  "/v1/adminSaveMatchSecrets",
  "/v1/adminCancelMatch",
  "/v1/adminSettleMatch",
  "/v1/adminSetUserBlocked",
  "/v1/adminAdjustWallet",
  "/v1/adminPublishAnnouncement",
  "/v1/adminNotifyMatchPlayers",
  "/v1/adminNotifyUsers",
  "/v1/adminBackfillLeaderboard",
  "/v1/adminBackfillPrizeAnalytics",
  "/v1/adminBackfillMatchSchedules",
  "/v1/adminCreateMatch", "/v1/adminUpdateMatch", "/v1/adminCloneMatch",
  "/v1/adminSoftDeleteMatch", "/v1/adminSetMatchLive",
]);
const playerPaths = new Set([
  "/v1/joinMatch",
  "/v1/submitDeposit",
  "/v1/submitWithdrawal",
  "/v1/getMatchSecret",
  "/v1/getReferralStats",
]);

function forbiddenDb() {
  const noRead = async () => { throw new Error("Firestore must not be reached before authorization."); };
  return {
    beginTransaction: noRead, get: noRead, query: noRead, commit: noRead,
    rollback: noRead, createWrite: noRead, updateWrite: noRead, setWrite: noRead,
  };
}

test("all twenty-seven protected backend operations are explicitly registered", () => {
  assert.equal(PROTECTED_OPERATION_PATHS.length, 27);
  assert.deepEqual(new Set(PROTECTED_OPERATION_PATHS), new Set([
    "/v1/joinMatch", "/v1/submitDeposit", "/v1/submitWithdrawal",
    "/v1/adminReviewDeposit", "/v1/adminReviewWithdrawal", "/v1/getMatchSecret",
    "/v1/adminGetMatchSecret", "/v1/adminSaveMatchSecrets", "/v1/adminCancelMatch",
    "/v1/adminSettleMatch", "/v1/adminSetUserBlocked", "/v1/adminAdjustWallet",
    "/v1/adminSavePaymentMethod", "/v1/adminDeactivatePaymentMethod",
    "/v1/adminPublishAnnouncement", "/v1/adminNotifyMatchPlayers", "/v1/markNotificationRead",
    "/v1/adminBackfillLeaderboard", "/v1/adminBackfillPrizeAnalytics", "/v1/adminBackfillMatchSchedules",
    "/v1/adminCreateMatch", "/v1/adminUpdateMatch", "/v1/adminCloneMatch",
    "/v1/adminSoftDeleteMatch", "/v1/adminSetMatchLive", "/v1/getReferralStats", "/v1/adminNotifyUsers",
  ]));
});

test("every admin operation rejects a token without the Firebase admin custom claim", async () => {
  for (const path of adminPaths) {
    await assert.rejects(
      dispatchProtectedOperation({ FIRESTORE_CLIENT: forbiddenDb() }, path, { sub: "player-uid" }, {}),
      (error) => error.status === 403 && /Admin permission required/.test(error.message),
      path,
    );
  }
});

test("every player-only operation rejects an Admin token before Firestore access", async () => {
  for (const path of playerPaths) {
    await assert.rejects(
      dispatchProtectedOperation({ FIRESTORE_CLIENT: forbiddenDb() }, path, { sub: "admin-uid", admin: true }, {}),
      (error) => error.status === 403,
      path,
    );
  }
});

test("unknown protected operation is rejected without calling Firestore", async () => {
  await assert.rejects(
    dispatchProtectedOperation({ FIRESTORE_CLIENT: forbiddenDb() }, "/v1/not-a-real-operation", { sub: "test-user" }, {}),
    (error) => error.status === 404 && /Unknown backend operation/.test(error.message),
  );
});
