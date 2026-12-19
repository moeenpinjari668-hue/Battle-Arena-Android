# Battle Arena Cloudflare Free Backend Migration

## Current-state audit

- Firebase project: `moeen-3fe9f`
- Current Flutter secure client: `lib/secure_backend.dart`
- Current secure client uses Firebase Callable Functions in `asia-south1`.
- Existing Cloudflare Worker health endpoint is not yet wired into `SecureBackend`; returning a JSON health response alone does not make it the app backend.
- Keep Firestore and Firebase Authentication on the Spark plan. Do not enable Billing or deploy Firebase Functions.

## Callable function inventory (21)

### Player and wallet
- `ensureProfile`
- `joinMatch`
- `submitDeposit`
- `submitWithdrawal`
- `getMatchSecret`
- `markNotificationRead`

### Admin
- `adminSavePaymentMethod`
- `adminDeactivatePaymentMethod`
- `adminPublishAnnouncement`
- `adminNotifyMatchPlayers`
- `adminReviewDeposit`
- `adminReviewWithdrawal`
- `adminGetMatchSecret`
- `adminSaveMatchSecrets`
- `adminCancelMatch`
- `adminBackfillLeaderboard`
- `adminBackfillPrizeAnalytics`
- `adminBackfillMatchSchedules`
- `adminSettleMatch`
- `adminSetUserBlocked`
- `adminAdjustWallet`

## Firestore-triggered function inventory (5)

- `dispatchPushNotification`: processes `push_notifications` jobs and sends FCM.
- `onMatchCreated`: creates new-match notices and near-start notices.
- `onMatchUpdated`: handles cancellation, rescheduling and low-slot notices.
- `onMatchSecretsWritten`: queues private room-ready notices during the room access window.
- `onUserProjectionWrite`: maintains leaderboard projection documents.

## Migration design

1. Preserve Firebase Authentication and verify Firebase ID tokens in the Worker. Never trust a UID or admin flag supplied in request JSON.
2. Keep Firestore as the system of record. Use Firestore REST API transactions/preconditions for wallet and match mutations; preserve idempotency and transaction boundaries.
3. Keep service-account credentials only in Cloudflare Worker Secrets. Never put a private key in Flutter, Git, build logs, or public configuration.
4. Migrate callable endpoints in small groups, with parity tests for validation, permissions, transaction atomicity and idempotency.
5. Replace Firestore event triggers with a durable queue processor only after defining retry/lease semantics. A Cron poller must claim jobs atomically and must not send duplicate FCM notifications after ambiguous failures.
6. Change `lib/secure_backend.dart` only after the Worker endpoints have passed tests. Keep the current Firebase Functions client unchanged until then.
7. Deploy the Worker and test with a staging/test account before pointing production APK traffic at it.

## Required secrets and configuration (not present in this repository)

- `FIREBASE_PROJECT_ID=moeen-3fe9f`
- `FIREBASE_WEB_API_KEY` (public Firebase project API key; not a server secret)
- `GOOGLE_SERVICE_ACCOUNT_EMAIL`
- `GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY` (Cloudflare Secret only)
- `ALLOWED_ORIGINS` (exact production app/web origins where applicable)

The service account must have only the minimum required Firestore and FCM permissions. Do not use a project Owner key.

## Free-tier constraints and caveats

Cloudflare Workers Free currently has request/CPU limits. Firebase Spark has Firestore quotas and no Cloud Functions deployment. FCM may be used without Firebase Cloud Functions, but the Worker needs authorized server credentials and must stay within the free-tier operational limits. This design is intended to avoid linking a billing account; it is not a promise of unlimited usage or zero risk of quota exhaustion.

## Safety gate

Do not merge this migration branch, disable existing Firebase Functions, or publish a replacement APK until:
- all 21 callable operations have an implemented equivalent or an explicitly approved retirement;
- all 5 event-driven behaviors have an implemented replacement;
- tests cover player/admin authorization, wallet atomicity, duplicate requests, match cancellation/refunds and notification retries;
- a staging smoke test passes against a non-production test account.
