# Battle Arena Cloudflare Worker

## Purpose

This Worker is the proposed Firebase Spark-compatible backend for Battle Arena. Flutter calls the Worker with a Firebase Authentication ID token. The Worker verifies the token, checks the Firebase Admin custom claim for privileged operations, and uses a Cloudflare Worker secret to access Firestore REST and Firebase Cloud Messaging HTTP v1.

Firebase Cloud Functions are not required by this architecture. The Worker and its one-minute Cron are intended to replace the existing Firestore-trigger behavior without enabling Firebase Blaze.

## Implemented API surface

The Worker currently exposes authenticated routes for:

- Player/profile: `/v1/ensureProfile`, `/v1/joinMatch`, `/v1/submitDeposit`, `/v1/submitWithdrawal`, `/v1/getMatchSecret`, `/v1/markNotificationRead`.
- Admin payments and wallet: `/v1/adminSavePaymentMethod`, `/v1/adminDeactivatePaymentMethod`, `/v1/adminReviewDeposit`, `/v1/adminReviewWithdrawal`, `/v1/adminAdjustWallet`.
- Admin match management: `/v1/adminCreateMatch`, `/v1/adminUpdateMatch`, `/v1/adminCloneMatch`, `/v1/adminSoftDeleteMatch`, `/v1/adminSetMatchLive`, `/v1/adminCancelMatch`, `/v1/adminSettleMatch`, `/v1/adminSaveMatchSecrets`, `/v1/adminGetMatchSecret`, `/v1/adminNotifyMatchPlayers`.
- Admin notices and maintenance: `/v1/adminPublishAnnouncement`, `/v1/adminBackfillLeaderboard`, `/v1/adminBackfillPrizeAnalytics`, `/v1/adminBackfillMatchSchedules`.

Admin routes require the verified Firebase custom claim `admin: true`. Player routes reject Admin tokens and blocked profiles where appropriate. Room credentials are never included in push payloads; players retrieve them only through the authenticated `/v1/getMatchSecret` route after membership and schedule-window checks.

## Firestore-trigger replacement

Cloudflare Workers cannot subscribe directly to Firestore document triggers. The current implementation replaces the five existing trigger behaviors as follows:

1. **Push job dispatch:** the Cron claims up to 15 single-recipient `push_notifications` jobs in one transaction, or one larger job page of up to 15 recipients. A durable recipient cursor continues larger jobs over later Cron cycles. Cancellation, reschedule and room-ready jobs keep the original per-player document IDs so legacy triggers can safely race on the same claim. Ambiguous transport failures are marked `FAILED_REVIEW` rather than automatically resent. The Worker and any still-active legacy Firebase trigger use the same transactional `PENDING → PROCESSING` claim, so only one can claim a job. The Worker resumes only jobs tagged `processor: "cloudflare"`; it never takes over a legacy function's untagged `PROCESSING` job. A Cloudflare page left in the `SENDING` state for more than five minutes is quarantined for review instead of resent.
2. **New match:** authenticated create/clone operations write the match, global in-app notification, pending push job and `match_start_jobs/{matchId}` outbox record together. Reschedules reset the start-job schedule. Cron creates the start-soon notice when the match enters its configured lead window.
3. **Match updates:** join operations atomically create threshold-based low-slot notices. Reschedule operations cancel the old pending start alert and create global/private notices. Cancellation refunds are processed in batches of 100 with refund markers and Firestore update-time preconditions; private notifications are created with deterministic per-player push jobs. Live, cancellation, settlement and soft-delete transitions cancel pending start jobs.
4. **Room secrets:** `/v1/adminSaveMatchSecrets` writes a `room_ready_jobs/{matchId}` outbox record in the same transaction as the secret. Cron creates private in-app notices and matching per-player push jobs in batches of 100 when the match enters its five-minute room-access window. Room ID/password are not placed in those jobs.
5. **User projection:** profile creation, result settlement and block/unblock operations update or remove the public `leaderboard` projection as part of their trusted Worker operations. There is no client-side user deletion operation in this app; if one is introduced, it must also remove the projection.

The Worker Cron runs every minute. Each invocation processes at most one due match-start outbox record, one room-ready batch of up to 100 users, and up to 15 single-recipient push jobs (or one 15-recipient page of a larger job). This bounds work per invocation; large notification fan-outs take multiple Cron cycles.

## Firestore security

The migration-branch Firestore Rules permit the app to read its required documents but deny direct client writes to Worker-owned collections such as matches, match secrets, match entries, roster, leaderboard, passbook, notifications and push jobs. This is necessary so Admin UI writes cannot bypass the Worker and omit notification/outbox work.

These Rules have **not** been deployed. The Worker service account accesses Firestore through Google OAuth and bypasses client security rules. Review the Rules and run the emulator security tests before any production cutover.

## Required Cloudflare configuration

- `FIREBASE_PROJECT_ID` is set in `wrangler.toml`.
- Add `FIREBASE_SERVICE_ACCOUNT` as a Cloudflare Worker secret. It must be a service-account JSON document for project `moeen-3fe9f` with Firestore access and the Firebase Cloud Messaging API Admin role (`roles/firebasecloudmessaging.admin`).
- Enable Firebase Cloud Messaging API (HTTP v1) in the associated Google Cloud project.
- Never commit or print the service-account JSON or private key.
- No Cloudflare Queue binding is required. Scheduled Cron is used instead. The Cron interval is one minute. `match_start_jobs` and `room_ready_jobs` are durable outboxes; push jobs store a recipient cursor so delivery continues across invocations.

## Deployment and cutover status

This is a draft migration branch and draft PR. **The Worker has not been deployed, Firestore Rules have not been deployed, and production Firebase data has not been changed.** The existing deployed Worker endpoint may still be running older code.

The repository does not currently contain an automated Cloudflare deployment workflow. Deployment must be performed from an authenticated Wrangler session after verifying the Worker secret and account quotas:

```bash
cd cloudflare-worker
npx wrangler deploy
```

Before switching production traffic:

1. Deploy and smoke-test the Worker in a controlled window.
2. Confirm `FIREBASE_SERVICE_ACCOUNT` and FCM authorization without exposing the key.
3. Disable the legacy GitHub scheduled workflow `.github/workflows/send-match-notifications.yml` at the same cutover; otherwise it may race the Worker and send duplicate notifications.
4. Deploy Firestore Rules and indexes manually using the workflow-dispatch-only Firebase Rules workflow. It no longer deploys Cloud Functions.
5. Verify match create/edit/clone/delete/live, reschedule, cancellation/refunds, low-slot alerts, room-ready notices, push-job status handling and leaderboard projection with test accounts.
6. Only after backend validation, manually run the signed APK workflow. It creates an artifact only and does not publish a GitHub release.

## Free-tier constraints

This design avoids Firebase Cloud Functions and Cloudflare Queues, but it is not unlimited. Cloudflare Worker request/Cron quotas, Firestore quotas and FCM rate limits still apply. Push delivery is capped at 15 recipients per minute; a 300-recipient job therefore takes approximately 20 Cron cycles. Room-ready notices and per-player push jobs are created in batches of 100, so 300 participants require approximately three cycles to enqueue. Delivery is intentionally not instantaneous in exchange for bounded free-tier work.

## Validation

The migration workflow checks Flutter `SecureBackend`, JavaScript syntax, Worker unit/contract tests and Firestore Emulator parity tests. It also runs Firestore Rules security tests. Passing CI does not prove live FCM delivery or production Worker configuration; those require controlled deployment verification.
