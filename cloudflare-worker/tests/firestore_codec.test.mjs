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
