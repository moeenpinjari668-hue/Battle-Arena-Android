import test from "node:test";
import assert from "node:assert/strict";
import { PROTECTED_OPERATION_PATHS, dispatchProtectedOperation } from "../src/operations.js";

test("all twelve protected backend operations are explicitly registered", () => {
  assert.equal(PROTECTED_OPERATION_PATHS.length, 12);
  assert.deepEqual(new Set(PROTECTED_OPERATION_PATHS), new Set([
    "/v1/joinMatch",
    "/v1/submitDeposit",
    "/v1/submitWithdrawal",
    "/v1/adminReviewDeposit",
    "/v1/adminReviewWithdrawal",
    "/v1/getMatchSecret",
    "/v1/adminGetMatchSecret",
    "/v1/adminSaveMatchSecrets",
    "/v1/adminCancelMatch",
    "/v1/adminSettleMatch",
    "/v1/adminSetUserBlocked",
    "/v1/adminAdjustWallet",
  ]));
});

test("unknown protected operation is rejected without calling Firestore", async () => {
  await assert.rejects(
    dispatchProtectedOperation({ FIREBASE_PROJECT_ID: "demo-project" }, "/v1/not-a-real-operation", { sub: "test-user" }, {}),
    (error) => error.status === 404 && /Unknown backend operation/.test(error.message),
  );
});
