# Battle Arena Cloudflare Worker

## Purpose

This Worker is the proposed Firebase Spark-compatible backend for Battle Arena. Flutter calls the Worker with a Firebase Authentication ID token. The Worker verifies the token, checks the Firebase Admin custom claim for privileged operations, and uses a Cloudflare Worker secret to access Firestore REST and Firebase Cloud Messaging HTTP v1.

Firebase Cloud Functions are not required by this architecture. The Worker and its five-minute Cron are intended to replace the existing Firestore-trigger behavior without enabling Firebase Blaze.

## Implemented API surface

The Worker currently exposes authenticated routes for:

- Player/profile: `/v1/ensureProfile`, `/v1/joinMatch`, `/v1/submitDeposit`, `/v1/submitWithdrawal`, `/v1/getMatchSecret`, `/v1/markNotificationRead`.
- Admin payments and wallet: `/v1/adminSavePaymentMethod`, `/v1/adminDeactivatePaymentMethod`, `/v1/adminReviewDeposit`, `/v1/adminReviewWithdrawal`, `/v1/adminAdjustWallet`.
- Admin match management: `/v1/adminCreateMatch`, `/v1/adminUpdateMatch`, `/v1/adminCloneMatch`, `/v1/adminSoftDeleteMatch`, `/v1/adminSetMatchLive`, `/v1/adminCancelMatch`, `/v1/adminSettleMatch`, `/v1/adminSaveMatchSecrets`, `/v1/adminGetMatchSecret`, `/v1/adminNotifyMatchPlayers`.
- Admin notices and maintenance: `/v1/adminPublishAnnouncement`, `/v1/adminBackfillLeaderboard`, `/v1/adminBackfillPrizeAnalytics`, `/v1/adminBackfillMatchSchedules`.

Admin routes require the verified Firebase custom claim `admin: true`. Player routes reject Admin tokens and blocked profiles where appropriate. Room credentials are never included in push payloads; players retrieve them only through the authenticated `/v1/getMatchSecret` route after membership and schedule-window checks.

## Firestore-trigger replacement

Cloudflare Workers cannot subscribe directly to Firestore document triggers. The current implementation replaces the five existing trigger behaviors as follows:

1. **Push job dispatch:** the Cron scans pending `push_notifications` jobs, claims them, resolves target users, sends FCM HTTP v1 messages and records SENT/PARTIAL/FAILED states. Ambiguous failures are marked for review rather than automatically resent.
2. **New match:** authenticated create/clone operations write the match, global in-app notification and pending push job together. Imminent start alerts are included in the same commit.
3. **Match updates:** join operations atomically create threshold-based low-slot notices. Reschedule operations cancel the old pending start alert and create global/private notices. Cancellation refunds and their private notices/push jobs are idempotent. Manual or scheduled transitions to ONGOING cancel pending start alerts.
4. **Room secrets:** the Cron scans `match_secrets`; when a match enters its five-minute room-access window, it creates private in-app notices and pending push jobs for joined players. Room ID/password are not placed in those jobs.
5. **User projection:** profile creation, result settlement and block/unblock operations update or remove the public `leaderboard` projection as part of their trusted Worker operations. There is no client-side user deletion operation in this app; if one is introduced, it must also remove the projection.

The Worker Cron runs every five minutes. This is not real-time: notifications and status transitions can be delayed by up to approximately five minutes, plus processing time. The implementation processes up to 2,000 due/soon match records and 2,000 room-ready outbox jobs per Cron run, with persistent cursors so later records are not starved; global push recipient resolution is paginated up to 10,000 user documents per job. Larger datasets require additional durable pagination before claiming full scale parity.

## Firestore security

The migration-branch Firestore Rules permit the app to read its required documents but deny direct client writes to Worker-owned collections such as matches, match secrets, match entries, roster, leaderboard, passbook, notifications and push jobs. This is necessary so Admin UI writes cannot bypass the Worker and omit notification/outbox work.

These Rules have **not** been deployed. The Worker service account accesses Firestore through Google OAuth and bypasses client security rules. Review the Rules and run the emulator security tests before any production cutover.

## Required Cloudflare configuration

- `FIREBASE_PROJECT_ID` is set in `wrangler.toml`.
- Add `FIREBASE_SERVICE_ACCOUNT` as a Cloudflare Worker secret. It must be a service-account JSON document for project `moeen-3fe9f` with Firestore access and the Firebase Cloud Messaging API Admin role (`roles/firebasecloudmessaging.admin`).
- Enable Firebase Cloud Messaging API (HTTP v1) in the associated Google Cloud project.
- Never commit or print the service-account JSON or private key.
- No Cloudflare Queue binding is required. Scheduled Cron is used instead. The Cron interval is one minute and each push job stores a recipient cursor so delivery continues across invocations.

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

This design avoids Firebase Cloud Functions and Cloudflare Queues, but it is not unlimited. Cloudflare Worker request/Cron quotas, Firestore quotas and FCM rate limits still apply. Large global pushes may need to be split into more durable batches. The one-minute Cron interval and bounded recipient batches are deliberate trade-offs for a no-Blaze, no-Queue approach. A large notification fan-out is not instantaneous; for example, 300 recipients are processed over approximately 15 Cron cycles.

## Validation

The migration workflow checks Flutter `SecureBackend`, JavaScript syntax, Worker unit/contract tests and Firestore Emulator parity tests. It also runs Firestore Rules security tests. Passing CI does not prove live FCM delivery or production Worker configuration; those require controlled deployment verification.
