# Battle Arena — Test Results

Run date: 2026-12-07 (local build environment)

## Executed

| Check | Result | Actual outcome |
|---|---|---|
| `npm run test:unit` | **PASS** | 6 tests passed, 0 failed |
| `npm run lint:backend` | **PASS** | `node --check functions/index.js` and `functions/domain.js` passed |
| `node --check scripts/*.js` | **PASS** | All 7 script files passed syntax checks |
| Test JavaScript syntax | **PASS** | Both test files passed `node --check` |
| JSON parsing | **PASS** | `firebase.json`, `firestore.indexes.json`, root/function `package.json`, `.firebaserc` parsed |
| YAML parsing | **PASS** | `pubspec.yaml` parsed |
| Dart delimiter scan | **PASS (limited static check)** | Parentheses/brackets/braces balanced; this is not a Dart compiler/analyzer test |
| Flutter callable name cross-check | **PASS (static check)** | All 12 callable names referenced by `secure_backend.dart` exist as callable exports in `functions/index.js` |
| Client write guard scan | **PASS (static check)** | No wallet field writes or public match-document room-secret reads detected in `main.dart` |

### Node unit test cases

1. Wallet debit order is system → deposit → winning, with exact bucket breakdown.
2. Insufficient funds are rejected.
3. Amount validation rejects invalid/negative/excessive values.
4. UTR normalization and case-insensitive hashing.
5. Rolling 24-hour request-window behavior.
6. UTR hash does not reveal the raw UTR.

## Not tested

| Check | Status | Reason |
|---|---|---|
| `npm run test:rules` / Firestore Emulator | **NOT TESTED** | Attempted; command stopped before emulator startup because `firebase` CLI is not installed (`firebase: not found`) |
| `tests/firestore.rules.test.js` assertions | **NOT TESTED** | Emulator did not start; no PASS/FAIL assertions were executed |
| `flutter analyze` | **NOT TESTED** | Flutter SDK is not installed (`flutter: not found`) |
| `flutter test` | **NOT TESTED** | Flutter SDK is not installed |
| Android APK build | **NOT TESTED** | Flutter/Dart SDK unavailable |
| Firebase Functions Emulator / callable integration | **NOT TESTED** | Firebase CLI and installed Firebase runtime dependencies unavailable |
| Production Firebase Rules/Functions behavior | **NOT TESTED** | No deployment or production connection was performed |

`npm run test:rules` was attempted and returned exit code 127 because the Firebase CLI executable was missing. This is an environment/tooling block, not a test assertion failure. Do not treat the Emulator test file as passing until it is run successfully.

## Production safety

- No Firebase deployment.
- No Auth custom claims changed.
- No production migration script executed.
- No production wallet, passbook, match, notification, user, or other Firestore document modified or deleted.

## Independent review fixes (2026-12-07)

After inspecting the delivered ZIP, the cancellation/refund flow was changed:

- Cancellation now moves the match to `CANCELLING` first, preventing new joins through the existing `joinMatch` status check.
- Match entries are read in pages instead of silently stopping at 300 documents.
- Every participant's wallet debit breakdown is validated as present, numeric, and non-negative before refunds begin.
- Refunds run in one idempotent transaction per participant, avoiding the 500-write ceiling and allowing a failed cancellation to be retried safely.
- The match is marked `CANCELLED` only after all participant refund transactions complete.
- Result settlement now rejects matches in `CANCELLING` state.
- Added a unit test for valid and invalid wallet debit breakdowns.

Additional verification after these changes:

| Check | Result |
|---|---|
| `node --check functions/index.js` | PASS |
| `node --check functions/domain.js` | PASS |
| `node --check tests/backend.unit.test.js` | PASS |
| `node --check tests/firestore.rules.test.js` | PASS (syntax only; not emulator execution) |
| `node --check scripts/*.js` | PASS |
| `cd functions && npm test` | PASS — 7 tests, 0 failed |

Important: Firestore Emulator tests, Flutter Analyze, Flutter tests, Android APK build, and Firebase Functions Emulator integration remain NOT TESTED because the required Firebase CLI / Flutter SDK are not available in this environment. This update has not been deployed to Firebase and no production data was changed.


## Independent review run (2026-12-07)

- `npm run test:unit`: **PASS — 11 tests, 0 failed** (7 backend helper tests + 4 Flutter/backend contract tests).
- `node --check` for Functions, domain helpers, migration scripts, and JS tests: **PASS**.
- JSON/YAML parsing: **PASS**.
- Dart delimiter scan: **PASS (limited static scan only; not a Dart compiler)**.
- Callable wrapper/export parity: **PASS — 13 callables**.
- Static scan: no direct Flutter wallet/stat map writes and no new public room credential writes detected.
- Firestore Emulator, Flutter Analyze, Flutter tests, Android build, and Functions Emulator integration: **NOT TESTED**. Firebase CLI / rules testing dependencies and Flutter/Dart SDK were not available; dependency installation timed out.
- No production Firebase deployment or production data mutation was performed.

See `FINAL_REVIEW_REPORT.md` for scope and rollout blockers.
