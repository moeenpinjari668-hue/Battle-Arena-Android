import test from "node:test";
import assert from "node:assert/strict";
import { FirestoreRest } from "../src/firestore_rest.js";

test("batchGet decodes found and missing Firestore documents in one request", async () => {
  let calls = 0;
  const client = new FirestoreRest({
    projectId: "demo-battle-arena",
    getAccessToken: async () => "test-token",
    fetchImpl: async (url, options) => {
      calls++;
      assert.equal(url, "https://firestore.googleapis.com/v1/projects/demo-battle-arena/databases/(default)/documents:batchGet");
      assert.equal(options.method, "POST");
      const body = JSON.parse(options.body);
      assert.equal(body.documents.length, 2);
      return new Response(JSON.stringify([
        { found: {
          name: "projects/demo-battle-arena/databases/(default)/documents/users/alice",
          updateTime: "2026-12-19T00:00:00.000Z",
          fields: { fcmToken: { stringValue: "token-a" } },
        } },
        { missing: "projects/demo-battle-arena/databases/(default)/documents/users/bob" },
      ]), { status: 200, headers: { "content-type": "application/json" } });
    },
  });
  const rows = await client.batchGet("users", ["alice", "bob"]);
  assert.equal(calls, 1);
  assert.equal(rows.length, 2);
  assert.equal(rows[0].id, "alice");
  assert.equal(rows[0].exists, true);
  assert.equal(rows[0].data.fcmToken, "token-a");
  assert.equal(rows[1].id, "bob");
  assert.equal(rows[1].exists, false);
});

test("updateWrite can guard wallet updates with a Firestore updateTime precondition", () => {
  const client = new FirestoreRest({
    projectId: "demo-battle-arena",
    getAccessToken: async () => "test-token",
    fetchImpl: async () => new Response("{}", { status: 200 }),
  });
  const updateTime = "2026-12-19T00:00:00.000Z";
  const write = client.updateWrite("users", "alice", { depositBalance: 50 }, {
    merge: true, updateTime,
  });
  assert.equal(write.currentDocument.updateTime, updateTime);
  assert.deepEqual(write.updateMask.fieldPaths, ["depositBalance"]);
});
