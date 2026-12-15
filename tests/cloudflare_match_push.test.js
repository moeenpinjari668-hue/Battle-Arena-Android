import test from "node:test";
import assert from "node:assert/strict";
import {
  buildFcmMessage,
  deriveJoinedRecipients,
} from "../cloudflare-worker/src/match_push.js";

test("joined recipients are derived only from this match entry rows and deduplicated", () => {
  const entries = [
    { data: { matchId: "MATCH-A", userId: "player-1" } },
    { data: { matchId: "MATCH-A", userId: "player-1" } },
    { data: { matchId: "MATCH-A", userId: "player-2" } },
    { data: { matchId: "MATCH-B", userId: "player-3" } },
    { data: { matchId: "MATCH-A", userId: "" } },
    { data: {} },
    null,
  ];
  assert.deepEqual(deriveJoinedRecipients(entries, "MATCH-A"), ["player-1", "player-2"]);
});

test("FCM notification includes the published room credentials in its visible text only", () => {
  const payload = buildFcmMessage("fcm-device-token", "MATCH-A", "Full Map Solo || Skin Off || Horse Ban ❌", "1020202", "000");
  const serialized = JSON.stringify(payload);
  assert.equal(payload.message.notification.title, "🚀 Your Match Room Details Available 🔥");
  assert.equal(payload.message.notification.body.split("\n\n")[0], "Full Map Solo || Skin Off || Horse Ban ❌");
  assert.match(payload.message.notification.body, /Room ID : 1020202/);
  assert.match(payload.message.notification.body, /Pass : 000/);
  assert.doesNotMatch(payload.message.notification.body, /MATCH #/);
  assert.equal(payload.message.data.type, "MATCH_ROOM_READY");
  assert.equal(payload.message.data.matchId, "MATCH-A");
  assert.doesNotMatch(JSON.stringify(payload.message.data), /1020202|000|password|roomId|roomPassword/i);
  assert.equal(typeof payload.message.data.matchId, "string");
  assert.ok(serialized.includes("1020202"));
  assert.ok(serialized.includes("000"));
});

test("FCM payload requires no client-supplied recipient list", () => {
  const payload = buildFcmMessage("fcm-device-token", "MATCH-A", "Battle Arena Match", "1020202", "000");
  assert.equal("userIds" in payload.message.data, false);
  assert.equal("recipients" in payload.message.data, false);
});

test("FCM notification builder rejects missing room credentials", () => {
  assert.throws(() => buildFcmMessage("fcm-device-token", "MATCH-A", "Battle Arena Match", "", "000"), /roomId/);
  assert.throws(() => buildFcmMessage("fcm-device-token", "MATCH-A", "Battle Arena Match", "1020202", ""), /roomPassword/);
});
