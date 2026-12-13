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
