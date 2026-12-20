# Battle Arena Cloudflare Worker

## Purpose

This Worker is the Firebase Spark-compatible backend for Battle Arena. Flutter calls the Worker with a Firebase Authentication ID token. The Worker verifies the token, checks the Firebase Admin custom claim for privileged operations, and uses a Cloudflare Worker secret to access Firestore REST and Firebase Cloud Messaging HTTP v1.

Firebase Cloud Functions are not required by this architecture. The Worker and its one-minute Cron replace the Firestore-trigger behavior. The existing Cloudflare Queue consumer remains wired for queued room-ready player notifications.

## Implemented API surface

The Worker currently exposes authenticated routes for:

- Player/profile: `/v1/ensureProfile`, `/v1/joinMatch`, `/v1/submitDeposit`, `/v1/submitWithdrawal`, `/v1/getMatchSecret`, `/v1/markNotificationRead`.
- Admin payments and wallet: `/v1/adminSavePaymentMethod`, `/v1/adminDeactivatePaymentMethod`, `/v1/adminReviewDeposit`, `/v1/adminReviewWithdrawal`, `/v1/adminAdjustWallet`.
- Admin match management: `/v1/adminCreateMatch`, `/v1/adminUpdateMatch`, `/v1/adminCloneMatch`, `/v1/adminSoftDeleteMatch`, `/v1/adminSetMatchLive`, `/v1/adminCancelMatch`, `/v1/adminSettleMatch`, `/v1/adminSaveMatchSecrets`, `/v1/adminGetMatchSecret`, `/v1/adminNotifyMatchPlayers`.
- Admin notices and maintenance: `/v1/adminPublishAnnouncement`, `/v1/adminBackfillLeaderboard`, `/v1/adminBackfillPrizeAnalytics`, `/v1/adminBackfillMatchSchedules`.

Admin routes require the verified Firebase custom claim `admin: true`. Player routes reject Admin tokens and blocked profiles where appropriate. Room credentials are never included in push payloads; players retrieve them only through the authenticated `/v1/getMatchSecret` route after membership and schedule-window checks.

## Firestore-trigger replacement

The Worker Cron runs every minute and processes bounded batches, while the configured Queue consumer handles queued room-ready push deliveries:

1. Push jobs use transactional claims and deterministic job IDs to reduce duplicate delivery. Ambiguous transport failures are marked `FAILED_REVIEW` rather than automatically resent.
2. Match creation and rescheduling write durable `match_start_jobs` outbox records. Cron creates start-soon notices when the match enters its configured lead window.
3. Join operations create threshold-based low-slot notices. Cancellation refunds use refund markers and Firestore update-time preconditions.
4. Room-secret updates create `room_ready_jobs`; Cron creates notices when the room-access window opens. The Queue consumer processes room-ready delivery messages with deterministic per-match/player delivery markers. Room ID/password are not placed in push payloads.
5. Profile creation, result settlement and block/unblock operations maintain the public leaderboard projection.

Large notification fan-outs are processed over multiple Cron cycles to stay within bounded per-invocation work. See source and tests for exact limits and state transitions.

## Required Cloudflare configuration

- `FIREBASE_PROJECT_ID` is set in `wrangler.toml` to `moeen-3fe9f`.
- `FIREBASE_SERVICE_ACCOUNT` must be configured as a Cloudflare Worker secret. It must be a service-account JSON document for project `moeen-3fe9f` with Firestore access and Firebase Cloud Messaging HTTP v1 permissions.
- `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID` must be configured as GitHub Actions repository secrets for automated deployment.
- `FIREBASE_SERVICE_ACCOUNT` must also be configured as a GitHub Actions repository secret so the deployment workflow can sync it to the Worker.
- Enable Firebase Cloud Messaging API (HTTP v1) in the associated Google Cloud project.
- Never commit or print service-account JSON or private keys.

## Deployment and cutover status

The deployment workflow is `.github/workflows/deploy-cloudflare-worker.yml`. It validates the GitHub secrets, syncs `FIREBASE_SERVICE_ACCOUNT` to the Worker, deploys with Wrangler, and checks `/ready` for Firestore reachability.

The latest deployment attempt successfully authenticated to Cloudflare and uploaded the Firebase service-account secret, but Worker version creation failed because an existing Queue consumer had no corresponding `queue()` handler. The Worker source now exports that handler and delegates messages to the existing idempotent room-ready delivery processor. The deployment must still pass its live `/ready` check before production cutover.

Firebase production rules/indexes deployment is handled separately by `.github/workflows/deploy-firebase-production.yml`. That workflow deploys Firestore rules and indexes only; it does not deploy Cloud Functions or modify application collections. It must run successfully before claiming production rules/indexes are deployed.

Do not switch production traffic or disable any legacy notification processor until the Worker is deployed, `/ready` reports Firestore reachable, Firebase rules/indexes are deployed, and controlled end-to-end tests confirm that only one notification processor is active. Passing CI alone does not prove live FCM delivery or production data integrity.

## Data preservation and safety

The Worker migration is designed to preserve existing application records. Firestore rules deny client-side deletion for users, matches, match entries, passbook, leaderboard, notifications and push jobs. Match removal is implemented as a soft-delete operation. Wallet, deposit, withdrawal and referral state changes use trusted backend operations and idempotency/refund markers.

These code-level protections do not prove that production data is unchanged or complete. A production preservation check requires read-only reconciliation of existing user counts, wallet balances, payment requests, match history, referrals and admin roles against a pre-deployment snapshot. No production data reset or bulk deletion should be run as part of this deployment.

## Free-tier constraints

This design avoids Firebase Cloud Functions, but uses a configured Cloudflare Queue consumer for room-ready push delivery. It is not unlimited. Cloudflare Worker request/Cron quotas, Firestore quotas and FCM rate limits still apply. Push delivery is intentionally bounded per Cron invocation; large jobs take multiple cycles.

## Validation

The migration workflow checks Flutter `SecureBackend`, JavaScript syntax, Worker unit/contract tests and Firestore Emulator parity/security tests. Passing CI does not prove live FCM delivery, production Worker configuration, deployed Firestore rules/indexes, or production data preservation; those require controlled deployment and read-only reconciliation.
