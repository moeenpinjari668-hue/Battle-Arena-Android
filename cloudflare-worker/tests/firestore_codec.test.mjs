import test from "node:test";
import assert from "node:assert/strict";
import { encodeValue, encodeFields, decodeValue, decodeFields, documentPath, fieldTransform } from "../src/firestore_codec.js";

test("encodes and decodes primitive Firestore values without changing numeric types", () => {
  const source = { text: "arena", active: true, count: 7, ratio: 1.25, empty: null };
  const roundTrip = decodeFields(encodeFields(source));
  assert.deepEqual(roundTrip, source);
});

test("encodes nested maps, arrays, dates, and omits undefined fields", () => {
  const source = {
    nested: { label: "player", flags: [true, false, null] },
    createdAt: new Date("2026-12-13T00:00:00.000Z"),
    omitted: undefined,
  };
  const encoded = encodeFields(source);
  assert.equal("omitted" in encoded, false);
  const decoded = decodeFields(encoded);
  assert.deepEqual(decoded.nested, source.nested);
  assert.equal(decoded.createdAt.toISOString(), source.createdAt.toISOString());
});

test("rejects non-finite numbers and non-document data", () => {
  assert.throws(() => encodeValue(Number.NaN), /finite/);
  assert.throws(() => encodeFields([]), /object/);
});

test("builds only single-document paths and validates field transforms", () => {
  assert.equal(
    documentPath("moeen-3fe9f", "users", "player_1"),
    "projects/moeen-3fe9f/databases/(default)/documents/users/player_1",
  );
  assert.throws(() => documentPath("project", "users/private", "id"), /collection/);
  assert.deepEqual(fieldTransform("joinedMatches", { appendMissingElements: { values: [] } }), {
    fieldPath: "joinedMatches", appendMissingElements: { values: [] },
  });
  assert.throws(() => fieldTransform("wallet.balance", {}), /field path/);
});

import { FirestoreRest } from "../src/firestore_rest.js";

test("Firestore REST client uses bearer auth and Firestore transaction endpoints", async () => {
  const calls = [];
  const fakeFetch = async (url, options = {}) => {
    calls.push({ url: String(url), options });
    if (String(url).includes(":beginTransaction")) {
      return new Response(JSON.stringify({ transaction: "tx-token" }), { status: 200 });
    }
    if (String(url).includes(":batchGet")) {
      return new Response(JSON.stringify([{
        found: {
          name: "projects/moeen-3fe9f/databases/(default)/documents/users/player_1",
          fields: { wallet: { integerValue: "15" } },
        },
      }]), { status: 200 });
    }
    return new Response(JSON.stringify({}), { status: 200 });
  };
  const db = new FirestoreRest({
    projectId: "moeen-3fe9f",
    getAccessToken: async () => "test-access-token",
    fetchImpl: fakeFetch,
  });
  const tx = await db.beginTransaction();
  const player = await db.get("users", "player_1", tx);
  assert.equal(tx, "tx-token");
  assert.equal(player.exists, true);
  assert.equal(player.data.wallet, 15);
  assert.match(calls[0].url, /documents:beginTransaction$/);
  assert.equal(calls[0].options.headers.authorization, "Bearer test-access-token");
  assert.match(calls[1].url, /documents:batchGet$/);
  assert.equal(JSON.parse(calls[1].options.body).transaction, "tx-token");
});

test("Firestore REST write builders enforce create-only and update-only preconditions", () => {
  const db = new FirestoreRest({ projectId: "moeen-3fe9f", getAccessToken: async () => "token" });
  assert.deepEqual(db.createWrite("users", "u1", { balance: 0 }).currentDocument, { exists: false });
  const merge = db.updateWrite("users", "u1", { balance: 5 }, { merge: true });
  assert.deepEqual(merge.currentDocument, { exists: true });
  assert.deepEqual(merge.updateMask, { fieldPaths: ["balance"] });
  assert.equal(db.deleteWrite("users", "u1").currentDocument.exists, true);
});
