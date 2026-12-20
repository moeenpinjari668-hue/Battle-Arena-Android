import { createPlayerProfile } from "./profile.js";
import { dispatchProtectedOperation } from "./operations.js";
import { runScheduledBackendMaintenance } from "./scheduler.js";
import { consumeMatchPushQueue } from "./match_push.js";
import { recordInstallAttribution } from "./attribution.js";
import { FirestoreRest } from "./firestore_rest.js";
import { serviceToken } from "./profile.js";
const FIREBASE_JWKS_URL = "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

let cachedKeys = null;
let keysExpiry = 0;

function json(data, status = 200, extra = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store", ...extra },
  });
}

async function getSigningKeys() {
  if (cachedKeys && Date.now() < keysExpiry) return cachedKeys;
  const response = await fetch(FIREBASE_JWKS_URL);
  if (!response.ok) throw new Error("Unable to retrieve Firebase signing keys.");
  const body = await response.json();
  const cacheControl = response.headers.get("cache-control") || "";
  const maxAge = Number((cacheControl.match(/max-age=(\d+)/) || [])[1] || 300);
  cachedKeys = body.keys || [];
  keysExpiry = Date.now() + Math.max(60, maxAge) * 1000;
  return cachedKeys;
}

function decodeBase64Url(value) {
  const padded = value.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - value.length % 4) % 4);
  const binary = atob(padded);
  return Uint8Array.from(binary, (char) => char.charCodeAt(0));
}

function decodeJsonPart(value) {
  return JSON.parse(new TextDecoder().decode(decodeBase64Url(value)));
}

async function verifyFirebaseIdToken(token, projectId) {
  const parts = token.split(".");
  if (parts.length !== 3) throw new Error("Malformed bearer token.");

  const header = decodeJsonPart(parts[0]);
  const claims = decodeJsonPart(parts[1]);
  if (header.alg !== "RS256" || typeof header.kid !== "string") throw new Error("Unsupported token signature.");

  const keys = await getSigningKeys();
  const jwk = keys.find((key) => key.kid === header.kid && key.kty === "RSA");
  if (!jwk) throw new Error("Unknown Firebase signing key.");

  const publicKey = await crypto.subtle.importKey(
    "jwk",
    jwk,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["verify"],
  );
  const signedBytes = new TextEncoder().encode(parts[0] + "." + parts[1]);
  const valid = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    publicKey,
    decodeBase64Url(parts[2]),
    signedBytes,
  );
  if (!valid) throw new Error("Invalid Firebase token signature.");

  const now = Math.floor(Date.now() / 1000);
  if (claims.aud !== projectId) throw new Error("Token audience mismatch.");
  if (claims.iss !== `https://securetoken.google.com/${projectId}`) throw new Error("Token issuer mismatch.");
  if (typeof claims.sub !== "string" || !claims.sub || claims.sub.length > 128) throw new Error("Invalid token subject.");
  if (!Number.isFinite(claims.exp) || claims.exp <= now) throw new Error("Firebase token expired.");
  if (!Number.isFinite(claims.iat) || claims.iat > now + 60) throw new Error("Invalid token issue time.");
  if (!Number.isFinite(claims.auth_time) || claims.auth_time > now + 60) throw new Error("Invalid authentication time.");

  return claims;
}

async function handle(request, env) {
  const url = new URL(request.url);
  if (request.method === "POST" && url.pathname === "/v1/recordInstallAttribution") {
    if (!env.FIREBASE_PROJECT_ID || !env.FIREBASE_SERVICE_ACCOUNT) return json({ error: "Backend configuration missing." }, 500);
    try { const input = await request.json(); return json(await recordInstallAttribution(env, input || {}, request.headers.get("CF-Connecting-IP") || "unknown")); }
    catch (error) { const status = Number.isInteger(error.status) ? error.status : 500; return json({ error: status === 500 ? "Attribution could not be recorded." : error.message }, status); }
  }

  if (request.method === "GET" && url.pathname === "/ready") {
    if (!env.FIREBASE_PROJECT_ID || !env.FIREBASE_SERVICE_ACCOUNT) {
      return json({ ok: false, error: "Backend configuration missing." }, 503);
    }
    try {
      const db = new FirestoreRest({
        projectId: env.FIREBASE_PROJECT_ID,
        getAccessToken: () => serviceToken(env),
      });
      await db.get("system_migrations", "worker_readiness_probe");
      return json({ ok: true, service: "battle-arena-backend", firestore: "reachable" });
    } catch (error) {
      console.error("[ready] Firestore service check failed", String(error?.message || error).slice(0, 300));
      return json({ ok: false, firestore: "unavailable" }, 503);
    }
  }

  if (request.method === "GET" && url.pathname === "/health") {
    // Liveness probes must remain side-effect free. Scheduled migrations run
    // only from the Cron handler, never from an external health-check request.
    return json({ ok: true, service: "battle-arena-backend", stage: "migration-validation" });
  }


  if (request.method === "POST" && url.pathname === "/v1/ensureProfile") {
    if (!env.FIREBASE_PROJECT_ID || !env.FIREBASE_SERVICE_ACCOUNT) return json({ error: "Backend configuration missing." }, 500);
    const authorization = request.headers.get("authorization") || "";
    const match = authorization.match(/^Bearer ([^\s]+)$/i);
    if (!match) return json({ error: "Authentication required." }, 401);
    try {
      const claims = await verifyFirebaseIdToken(match[1], env.FIREBASE_PROJECT_ID);
      const input = await request.json();
      const result = await createPlayerProfile(env, claims.sub, claims, input);
      return json(result);
    } catch (error) {
      if (error.message === "PHONE_INVALID") return json({ error: "Mobile number is invalid." }, 400);
      if (error.message === "PHONE_ALREADY_REGISTERED") return json({ error: "This mobile number is already registered." }, 409);
      if (error.message === "REFERRAL_CODE_COLLISION") return json({ error: "Referral code collision. Please retry registration." }, 409);
      if (error.message === "NAME_REQUIRED") return json({ error: "Name is required." }, 400);
      // Diagnostic only: never log request bodies, auth tokens, or profile data.
      console.error("[ensureProfile] failed", {
        name: error?.name || "Error",
        message: String(error?.message || error).slice(0, 500),
        stack: typeof error?.stack === "string" ? error.stack.slice(0, 4000) : undefined,
      });
      return json({ error: "Registration could not be completed. Please retry." }, 500);
    }
  }

  if (request.method === "POST" && url.pathname.startsWith("/v1/") && url.pathname !== "/v1/ensureProfile") {
    if (!env.FIREBASE_PROJECT_ID || !env.FIREBASE_SERVICE_ACCOUNT) return json({ error: "Backend configuration missing." }, 500);
    const authorization = request.headers.get("authorization") || "";
    const match = authorization.match(/^Bearer (.+)$/i);
    if (!match) return json({ error: "Authentication required." }, 401);
    try {
      const claims = await verifyFirebaseIdToken(match[1], env.FIREBASE_PROJECT_ID);
      let input;
      try { input = await request.json(); } catch (_) { return json({ error: "Invalid JSON request body." }, 400); }
      const safeInput = input || {};
      const result = await dispatchProtectedOperation(env, url.pathname, claims, safeInput);
      return json(result);
    } catch (error) {
      const status = Number.isInteger(error.status) ? error.status : 500;
      return json({ error: status === 500 ? "Backend operation failed. Please retry." : error.message }, status);
    }
  }
  if (request.method === "GET" && url.pathname === "/v1/me") {
    if (!env.FIREBASE_PROJECT_ID) return json({ error: "Server configuration missing." }, 500);
    const authorization = request.headers.get("authorization") || "";
    const match = authorization.match(/^Bearer ([^\s]+)$/i);
    if (!match) return json({ error: "Authentication required." }, 401);
    try {
      const claims = await verifyFirebaseIdToken(match[1], env.FIREBASE_PROJECT_ID);
      return json({
        ok: true,
        uid: claims.sub,
        admin: claims.admin === true,
      });
    } catch (error) {
      return json({ error: "Invalid or expired Firebase session." }, 401);
    }
  }

  return json({ error: "Not found." }, 404);
}

export default {
  async queue(batch, env) {
    await consumeMatchPushQueue(batch, env);
  },
  async scheduled(_controller, env, ctx) {
    ctx.waitUntil(runScheduledBackendMaintenance(env).catch((error) => {
      console.error("[scheduled-maintenance] failed", String(error?.message || error).slice(0, 500));
    }));
  },
  async fetch(request, env) {
    try {
      return await handle(request, env);
    } catch (_) {
      return json({ error: "Internal server error." }, 500);
    }
  },
};
