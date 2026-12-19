import test from "node:test";
import assert from "node:assert/strict";
import { formatResultTimeIndia } from "../src/operations.js";

test("result timestamp is displayed in a simple India Standard Time format", () => {
  assert.equal(
    formatResultTimeIndia("2026-12-15T07:45:46.478Z"),
    "15 DEC 2026 • 01:15 PM",
  );
});

test("invalid result timestamps are rejected instead of displaying raw code", () => {
  assert.throws(() => formatResultTimeIndia("not-a-date"), /Invalid result timestamp/);
});
