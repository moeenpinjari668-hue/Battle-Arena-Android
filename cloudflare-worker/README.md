# Battle Arena Cloudflare Worker

This is the first-stage backend foundation. It does not yet implement wallet, deposits, withdrawals, match joining, refunds, referral processing, or Firestore writes.

## Routes
- `GET /health`: liveness check.
- `GET /v1/me`: verifies a Firebase Authentication ID token and returns its UID plus the verified `admin` custom claim.

## Configuration
The Firebase project ID is configured in `wrangler.toml`. No service-account key is needed for token verification.

## Deployment
Deployment is intentionally not automated yet. The GitHub workflow currently performs syntax/config validation only. Add deployment only after the remaining backend operations and security tests are implemented.
