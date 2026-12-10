# BATTLE ARENA - PROJECT HANDOFF

## User goal
Complete Battle Arena Android app and provide a working release APK.
Target: 3-4 hours if technically feasible; no guarantee.
User has limited time and wants automation through Termux.

## Repository
https://github.com/moeenpinjari668-hue/Battle-Arena-Android
Branch: main
Firebase project: moeen-3fe9f
Firebase region: asia-south1
Package: com.example.moeen.app

## Current status
- Termux automation command `ba` installed.
- `ba check` passed.
- JavaScript syntax checks passed.
- Backend helper tests: 7/7 passed.
- Cloudflare Worker migration started.
- Worker is NOT deployed.
- APK workflow exists: .github/workflows/build-apk.yml
- GitHub Actions previously built an APK successfully.
- Flutter is not installed in Termux.
- Wrangler does not run reliably on Android ARM64.

## Local untracked files
- cloudflare-worker/
- functions/package-lock.json
- lib/main.dart.bak
- lib/secure_backend.dart.pre-migration.bak

Do not delete these files.
Do not commit or push without explicit user approval.

## Backend migration
User approved Firebase Functions -> Cloudflare Worker approach.
Worker URL previously proposed:
https://battle-arena-api.moeenpinjari668.workers.dev
Deployment is not confirmed.

Worker files:
- cloudflare-worker/src/firebase.js
- cloudflare-worker/src/domain.js
- cloudflare-worker/src/store.js
- cloudflare-worker/src/transaction.js
- cloudflare-worker/src/index.js

Important: index.js is still a Hello World placeholder.
Transaction layer needs Firestore query support and arrayUnion.
Timestamp decoding and Firebase Auth user lookup need attention.
Firestore trigger onUserProjectionWrite is not migrated yet.

## Security
GitHub secrets already configured:
FIREBASE_SERVICE_ACCOUNT
KEYSTORE_BASE64
KEYSTORE_PASSWORD
KEY_ALIAS
KEY_PASSWORD
CLOUDFLARE_ACCOUNT_ID
CLOUDFLARE_API_TOKEN

Never ask user to paste secrets into chat.
Do not weaken Firestore rules.
Do not deploy or change live Firebase data/config without approval.

## Latest check
Date: 2026-12-09
Command: ba check
Result:
- JS syntax: passed
- Backend tests: 7 passed, 0 failed

## Next tasks
1. Finish Worker transaction layer: query support, arrayUnion, timestamps.
2. Port all 13 callable backend functions with auth/admin checks.
3. Handle Firestore leaderboard projection trigger equivalent.
4. Update Flutter secure_backend.dart to call Worker with Firebase ID token.
5. Test backend and frontend integration.
6. Build APK through GitHub Actions.
7. Inspect build logs and deliver APK.

## Instructions for next ChatGPT
Continue from this exact state.
Do not ask user to resend functions/index.js; full source was already shared in the previous conversation.
Do not claim the app is complete based only on syntax checks.
Give concise instructions, preferably one Termux command at a time.
