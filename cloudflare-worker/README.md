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

## Protected API routes implemented on the migration branch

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

- Flutter `SecureBackend` still calls Firebase callable Functions on the current `main` branch. It must not be switched until all 21 callable contracts and the five Firestore-trigger behaviors have Cloudflare equivalents and pass compatibility tests.
- The Firestore Rules source adds signed-in read-only access to `trusted_leaderboard`; clients cannot write it. Rules have **not** been deployed.
- The backfill script derives the trusted leaderboard only from entries with server-marked `SETTLED` results and writes idempotency markers.
- The Worker deployment workflow runs syntax checks and Worker tests before deploy.
- Production deployment is intentionally not triggered from the repair branch. Before rollout, run the emulator and Worker integration suite, verify Cloudflare secrets and account permissions, and confirm the production secret collection migration plan.
- The current REST query implementation caps individual match-entry reads at 300 documents. Cancellation, settlement, and admin match-player notifications must be checked for large-match pagination before production cutover.
- The current Flutter analyzer and full signed APK build must pass on the latest commit before this branch can be considered release-ready.

Do not switch production traffic until the compatibility tests cover registration/referrals, Admin review, wallet balance buckets, match slot legacy records, room-secret timing, cancellation refunds, settlement retries, and the trusted leaderboard backfill.


## Event-driven match room notifications (Cloudflare Queues)

- The authenticated `/v1/adminSaveMatchSecrets` request first persists credentials only in `match_secrets/{matchId}`, then publishes a Queue message containing only `matchId`.
- The Queue consumer derives recipients from Firestore `match_entries` for that exact match. Client-supplied recipient lists are never accepted.
- The consumer reads each joined player's `users/{uid}.fcmToken` and sends a generic FCM HTTP v1 notification. Room ID and password are never included in the Queue message, FCM notification, or FCM data payload.
- `match_push_deliveries/{sha256(matchId|uid)}` create-only markers suppress duplicate queue deliveries per player and match. FCM is an external at-least-once service; a process crash after FCM accepts a send but before Firestore records SENT remains an unavoidable narrow duplicate-delivery edge case.
- The existing `/v1/getMatchSecret` endpoint remains the only player credential release path and independently checks joined membership and the five-minute-before/after schedule window.

### One-time Cloudflare setup

From `cloudflare-worker/` after authenticating Wrangler to the existing Cloudflare account:

```bash
npx wrangler queues create battle-arena-match-push
npx wrangler deploy
```

The dead-letter queue is declared in `wrangler.toml` and is created by Cloudflare when the consumer is deployed. The Queue is configured with a one-second batch timeout and a batch size of one to minimize dispatch delay.

### Firebase sender authorization

The existing `FIREBASE_SERVICE_ACCOUNT` Worker secret must have Firestore access plus the Firebase Cloud Messaging API Admin role (`roles/firebasecloudmessaging.admin`) on project `moeen-3fe9f`. Enable the Firebase Cloud Messaging API (HTTP v1) in Google Cloud. Do not put the service-account JSON or private key in the repository. The Worker mints short-lived OAuth tokens with both Datastore and Firebase Messaging scopes.

### Validation

Run from the repository root:

```bash
node --test tests/cloudflare_match_push.test.js
```

A passing unit test does not prove live FCM delivery. Verify joined/non-joined/cross-match devices and duplicate delivery with test accounts after Queue creation and Worker deployment.


## Current parity status (2026-12-19)

- Ported from current `main`: `adminPublishAnnouncement`, `adminNotifyMatchPlayers`, `markNotificationRead`, `adminBackfillLeaderboard`, `adminBackfillPrizeAnalytics`, and `adminBackfillMatchSchedules`.
- The three admin backfills now use bounded pages and server-side admin-claim checks. Their emulator parity tests are still required before production use.
- The current-main Firestore-trigger behaviors (`dispatchPushNotification`, `onMatchCreated`, `onMatchUpdated`, `onMatchSecretsWritten`, and `onUserProjectionWrite`) are not yet fully represented by this Worker. Queue delivery currently covers only match-room push dispatch.
- `SecureBackend` remains unchanged on this branch; no client cutover or production deployment has occurred.
- Room credentials in FCM notification text remain an unresolved security/product decision. The current Worker implementation exposes them in notification previews, while the current main backend uses a generic notification and authenticated secret retrieval. This must be resolved before rollout.
