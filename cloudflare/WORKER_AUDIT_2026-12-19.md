# Cloudflare Worker Compatibility Audit — 2026-12-19

## Executive result

The Cloudflare Worker implementation exists in GitHub and a deployment workflow successfully deployed it on 2026-12-16. It is **not yet a complete replacement** for the Firebase callable and Firestore-trigger backend used by the current `main` branch APK. Do not merge the old Cloudflare feature branch wholesale or point the current production APK at it.

## Refs inspected

- Current `main`: `dcd86db99cd6913079774992bdf5234e67a18afd` (2026-12-19).
- Cloudflare implementation: `cloudflare-match-push` at `890fa3b302113f05db61cf22bd9c7b5a9f88117a` (2026-12-16).
- `cloudflare-match-push` is 93 commits ahead and 13 commits behind `main`; the refs diverged from `c88dea3ea798199a07b5ec96f0dec43964448e23`. It contains app/UI, asset, rules, and build changes in addition to Worker code. A wholesale merge risks discarding or reverting changes added to `main` on 2026-12-19.
- `migrate/cloudflare-free-backend` is based on current `main` and contains this audit/planning work only.

## Deployment evidence

GitHub Actions run **#46** (run ID `49721785367`) for commit `890fa3b302113f05db61cf22bd9c7b5a9f88117a` completed successfully on 2026-12-16. Its steps passed:
- Worker syntax checks and unit tests.
- Firestore Emulator tests for the protected Worker operations.
- Wrangler deployment.
- Live `/health` smoke test and unauthenticated `/v1/ensureProfile` HTTP 401 check.

This proves that the workflow deployed the Worker and those smoke tests passed at that time. It does **not** prove that every app operation is implemented, that FCM delivery was live-tested, or that the currently deployed Worker has not changed since then. Note that this Worker’s `GET /health` currently calls the result-time backfill routine; it is not a read-only liveness check and can perform a one-time Firestore migration write. Separate health/liveness from migration execution before relying on external uptime probes.

Worker URL in the deployment workflow:
`https://battle-arena-backend.moeenpinjari668.workers.dev`


## Current-main workflow status (2026-12-19)

- Current `main` APK build run `50466208383` completed successfully.
- Current `main` Firebase production deployment run `50466208380` failed. The previously observed failure is the Google Cloud API/billing prerequisite for Artifact Registry/Cloud Build; do not enable billing or retry Firebase Functions deployment on the Spark-only plan.
- The successful Cloudflare Worker deployment run is a different commit/branch and does not switch the current-main APK from Firebase Callable Functions to Cloudflare.

## Current main-branch callable contract

The current `main/functions/index.js` exports 21 callable functions:

`ensureProfile`, `joinMatch`, `submitDeposit`, `submitWithdrawal`, `adminSavePaymentMethod`, `adminDeactivatePaymentMethod`, `adminPublishAnnouncement`, `adminNotifyMatchPlayers`, `adminReviewDeposit`, `adminReviewWithdrawal`, `getMatchSecret`, `adminGetMatchSecret`, `adminSaveMatchSecrets`, `adminCancelMatch`, `adminBackfillLeaderboard`, `adminBackfillPrizeAnalytics`, `markNotificationRead`, `adminBackfillMatchSchedules`, `adminSettleMatch`, `adminSetUserBlocked`, `adminAdjustWallet`.

The current `main/lib/secure_backend.dart` still imports `cloud_functions` and calls Firebase Callable Functions in `asia-south1`. It has **not** been switched to the Cloudflare Worker.

## Worker API coverage on cloudflare-match-push

The Worker has:
- `GET /health`
- `GET /v1/me`
- `POST /v1/recordInstallAttribution`
- `POST /v1/ensureProfile`
- 14 protected operations: `joinMatch`, `submitDeposit`, `submitWithdrawal`, `adminReviewDeposit`, `adminReviewWithdrawal`, `getMatchSecret`, `adminGetMatchSecret`, `adminSaveMatchSecrets`, `adminCancelMatch`, `adminSettleMatch`, `adminSetUserBlocked`, `adminAdjustWallet`, `adminSavePaymentMethod`, `adminDeactivatePaymentMethod`.

Six current-main callable functions are absent from the Worker operation dispatcher:
- `adminPublishAnnouncement`
- `adminNotifyMatchPlayers`
- `adminBackfillLeaderboard`
- `adminBackfillPrizeAnalytics`
- `markNotificationRead`
- `adminBackfillMatchSchedules`

The Cloudflare-branch `lib/secure_backend.dart` also does not expose those six wrappers. Its app code is older than current `main`, so it is not a safe replacement for current `main/lib/secure_backend.dart`.

## Firestore trigger parity

Current `main/functions/index.js` has five Firestore-triggered behaviors:
- `dispatchPushNotification`
- `onMatchCreated`
- `onMatchUpdated`
- `onMatchSecretsWritten`
- `onUserProjectionWrite`

The Worker includes a Cloudflare Queue consumer for room-ready match push, and a scheduled result-time backfill. These do not provide full parity for generic push jobs, new-match notices, cancellation/reschedule/low-slot notices, and user projection updates. The room-ready queue path is only a partial replacement for `onMatchSecretsWritten`.

## Security/behavior issue requiring a decision

The Worker implementation's `buildFcmMessage()` currently places the room ID and password in the visible FCM notification body. The README says room credentials are not included in FCM notifications, and earlier code history included a change to remove room credentials from local notifications. The current implementation and documentation conflict. Putting credentials in push notifications exposes them on lock screens and notification previews. Safer default: send a generic notification only and let the authenticated `/v1/getMatchSecret` endpoint release credentials after checking membership and the time window. Do not silently change this behavior without confirming the desired product rule.

## Configuration and free-tier constraints

- `wrangler.toml` sets `FIREBASE_PROJECT_ID = "moeen-3fe9f"` and binds the `battle-arena-match-push` queue.
- The deployment workflow expects the existing Cloudflare secret `FIREBASE_SERVICE_ACCOUNT`; the secret value is not visible from repository access and must never be committed.
- The Worker service account needs Firestore permissions; FCM also requires the Firebase Messaging API and corresponding permission. The successful health smoke test is not proof of FCM send authorization.
- Cloudflare Workers Free currently documents 100,000 requests/day, 10 ms CPU per HTTP request, and 50 external subrequests per invocation. Queues have their own Free-plan limits and 24-hour message retention. This is not unlimited capacity.
- Do not enable Firebase billing or attempt Firebase Functions deployment on Spark.

## Required next steps before production cutover

1. Start from current `main`, not the diverged `cloudflare-match-push` branch. Port only reviewed Worker/backend changes while preserving all 2026-12-19 app, UI, asset, rules, and workflow updates.
2. Add the six missing callable equivalents with behavior parity and tests.
3. Replace all five trigger behaviors with durable, idempotent Queue/Cron processing and test retry/lease semantics. Do not treat a queue enqueue as proof of FCM delivery.
4. Resolve the room-credential push decision; default to generic push plus authenticated secret retrieval.
5. Update the current-main `SecureBackend` client only after every route is implemented and contract-tested. Preserve all current method signatures and app behavior.
6. Run Worker unit tests, Firestore Emulator integration tests, Firestore Rules tests, Flutter analysis, and signed APK build.
7. Verify Cloudflare secrets, queue and dead-letter queue configuration, FCM authorization, and production smoke tests with a dedicated test account.
8. Only then open/review a PR and schedule a controlled production cutover. Do not deploy this audit branch.

## Actions taken

This audit is documentation only. No Worker deployment, Firebase Rules deployment, production Firestore write, APK release, or production branch merge was performed.
