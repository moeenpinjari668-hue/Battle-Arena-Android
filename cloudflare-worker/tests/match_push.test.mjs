import test from "node:test";
import assert from "node:assert/strict";
import { buildFcmMessage, deriveJoinedRecipients } from "../src/match_push.js";
import worker from "../src/index.js";

test("room-ready push never exposes room credentials in notification or data", () => {
  const payload = buildFcmMessage("fcm-token", "match-42", "Bermuda Squad");
  const serialized = JSON.stringify(payload);
  assert.equal(serialized.includes("ROOM-SECRET"), false);
  assert.equal(serialized.includes("PASS-SECRET"), false);
  assert.equal(payload.message.data.matchId, "match-42");
  assert.match(payload.message.notification.body, /Open Battle Arena to view them securely/);
});

test("room-ready recipients are deduplicated and scoped to the requested match", () => {
  const entries = [
    { data: { matchId: "m1", userId: "u1" } },
    { data: { matchId: "m1", userId: "u1" } },
    { data: { matchId: "m1", userId: "u2" } },
    { data: { matchId: "m2", userId: "u3" } },
    { data: { matchId: "m1", userId: "" } },
  ];
  assert.deepEqual(deriveJoinedRecipients(entries, "m1"), ["u1", "u2"]);
});

test("Worker exposes the configured Cloudflare Queue consumer entrypoint", async () => {
  assert.equal(typeof worker.queue, "function");
  await worker.queue({ messages: [] }, {});
});
