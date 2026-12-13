# Battle Arena Cloudflare Worker

## Implemented in this stage
- `GET /health`: liveness check.
- `GET /v1/me`: verifies a Firebase Authentication ID token and returns its UID plus the verified `admin` custom claim.
- `POST /v1/ensureProfile`: verifies the Firebase ID token, then creates the player's zero-balance profile, unique referral-code index, and optional phone claim using a Firestore REST commit with create-only preconditions. Existing profiles are handled idempotently.

## Required secrets and configuration
- `FIREBASE_PROJECT_ID` is configured in `wrangler.toml`.
- `FIREBASE_SERVICE_ACCOUNT` is uploaded to the Worker as a Cloudflare secret by GitHub Actions. It is never stored in the repository.
- The service account must belong to the Firebase project and have permission to write Firestore documents.

## Deployment and smoke tests
Pushes to `cloudflare-backend` deploy through GitHub Actions. The workflow checks JavaScript syntax, deploys the Worker, then checks `/health` and verifies that unauthenticated registration requests are rejected with HTTP 401.

## Not migrated yet
Wallet operations, deposit/withdrawal processing, match joining, match-secret access, admin actions, settlement/refunds, referral rewards, and leaderboard projection are not yet implemented in this Worker. Existing Flutter calls for those actions still target Firebase callable Functions and will continue to fail on Spark until those operations are migrated. Do not treat this stage as a complete production backend.

## Migration foundation added on the repair branch
- `src/firestore_codec.js` provides typed Firestore REST value encoding/decoding, including nested maps, arrays, timestamps, nulls, and finite numeric values.
- `src/firestore_rest.js` provides authenticated Firestore REST document reads, structured queries, explicit read-write transaction lifecycle calls, and create/update/delete write builders.
- `tests/firestore_codec.test.mjs` exercises serialization, validation, transaction request construction, and write preconditions; the coordinated validation workflow runs these tests.

These are migration building blocks only. They do not yet implement the 12 business operations, do not switch Flutter away from Firebase callable Functions, and have not been deployed to production. The existing production Worker remains unchanged until the complete operation set and integration tests are ready.

## Protected API routes implemented on the repair branch

The Worker now routes the following authenticated POST endpoints through Firebase ID-token verification and the Firestore REST transaction client:

- `/v1/joinMatch`
- `/v1/submitDeposit`
- `/v1/submitWithdrawal`
- `/v1/adminReviewDeposit`
- `/v1/adminReviewWithdrawal`
- `/v1/getMatchSecret`
- `/v1/adminGetMatchSecret`
- `/v1/adminSaveMatchSecrets`
- `/v1/adminCancelMatch`
- `/v1/adminSettleMatch`
- `/v1/adminSetUserBlocked`
- `/v1/adminAdjustWallet`

Admin endpoints require the Firebase Custom Claim `admin: true`. Player endpoints reject Admin tokens and blocked/admin profiles where applicable. The settlement path writes a separate `trusted_leaderboard` projection only after a `result_settlements/{matchId}` marker is committed; per-player projection markers make retries idempotent. The app leaderboard screen reads this trusted collection, not the legacy user-stat projection.

## Rollout safeguards and outstanding verification

- Flutter `SecureBackend` now posts the protected operations to this Worker rather than Firebase callable Functions.
- The Firestore Rules source adds signed-in read-only access to `trusted_leaderboard`; clients cannot write it. Rules have **not** been deployed.
- The backfill script derives the trusted leaderboard only from entries with server-marked `SETTLED` results and writes idempotency markers.
- The Worker deployment workflow runs syntax checks and Worker tests before deploy.
- Production deployment is intentionally not triggered from the repair branch. Before rollout, run the emulator and Worker integration suite, verify Cloudflare secrets and account permissions, and confirm the production secret collection migration plan.
- The current REST query implementation caps individual match-entry reads at 300 documents. Cancellation and settlement explicitly stop rather than partially process a match at or above that cap; paginated processing is still required for larger matches.
- The current Flutter analyzer and full signed APK build must pass on the latest commit before this branch can be considered release-ready.

Do not switch production traffic until the compatibility tests cover registration/referrals, Admin review, wallet balance buckets, match slot legacy records, room-secret timing, cancellation refunds, settlement retries, and the trusted leaderboard backfill.
