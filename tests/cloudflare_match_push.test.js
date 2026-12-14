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

test("FCM payload is generic and contains no room credentials", () => {
  const payload = buildFcmMessage("fcm-device-token", "MATCH-A");
  const serialized = JSON.stringify(payload);
  assert.equal(payload.message.data.type, "MATCH_ROOM_READY");
  assert.equal(payload.message.data.matchId, "MATCH-A");
  assert.match(payload.message.notification.body, /Open Battle Arena/);
  assert.doesNotMatch(serialized, /roomId|roomPassword|password|ROOM-ID|SECRET-VALUE/i);
  assert.equal(typeof payload.message.data.matchId, "string");
});

test("FCM payload requires no client-supplied recipient list", () => {
  const payload = buildFcmMessage("fcm-device-token", "MATCH-A");
  assert.equal("userIds" in payload.message.data, false);
  assert.equal("recipients" in payload.message.data, false);
});
