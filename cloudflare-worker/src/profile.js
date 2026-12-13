const TOKEN_URL = "https://oauth2.googleapis.com/token";
const FIRESTORE_SCOPE = "https://www.googleapis.com/auth/datastore";
let cachedAccessToken = null;
let cachedAccessTokenExpiry = 0;

function b64url(bytes) {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}
function pemBytes(pem) {
  const body = pem.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const binary = atob(body);
  return Uint8Array.from(binary, c => c.charCodeAt(0));
}
function encodeFields(value) {
  const fields = {};
  for (const [key, item] of Object.entries(value)) {
    if (item === null || item === undefined) continue;
    if (typeof item === "string") fields[key] = { stringValue: item };
    else if (typeof item === "boolean") fields[key] = { booleanValue: item };
    else if (typeof item === "number" && Number.isFinite(item)) fields[key] = { integerValue: String(item) };
    else if (Array.isArray(item)) fields[key] = { arrayValue: { values: item.map(v => ({ stringValue: String(v) })) } };
  }
  return fields;
}
export async function serviceToken(env) {
  if (cachedAccessToken && Date.now() < cachedAccessTokenExpiry - 60000) return cachedAccessToken;
  const account = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT || "{}");
  if (!account.client_email || !account.private_key) throw new Error("Firebase service account secret is not configured.");
  const now = Math.floor(Date.now() / 1000);
  const header = b64url(new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const claim = b64url(new TextEncoder().encode(JSON.stringify({
    iss: account.client_email, scope: FIRESTORE_SCOPE, aud: TOKEN_URL, iat: now, exp: now + 3600,
  })));
  const unsigned = header + "." + claim;
  const key = await crypto.subtle.importKey(
    "pkcs8", pemBytes(account.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned));
  const assertion = unsigned + "." + b64url(new Uint8Array(signature));
  const response = await fetch(TOKEN_URL, {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion,
    }),
  });
  if (!response.ok) throw new Error("Google service authorization failed.");
  const tokenPayload = await response.json();
  cachedAccessToken = tokenPayload.access_token;
  cachedAccessTokenExpiry = Date.now() + Number(tokenPayload.expires_in || 3600) * 1000;
  return cachedAccessToken;
}
async function firestoreCommit(env, writes) {
  const token = await serviceToken(env);
  const url = `https://firestore.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/databases/(default)/documents:commit`;
  const response = await fetch(url, {
    method: "POST",
    headers: { authorization: `Bearer ${token}`, "content-type": "application/json" },
    body: JSON.stringify({ writes }),
  });
  const body = await response.json().catch(() => ({}));
  if (!response.ok) {
    if (response.status === 409 || response.status === 400) throw new Error("PROFILE_CONFLICT");
    throw new Error("Firestore profile creation failed.");
  }
  return body;
}
export async function createPlayerProfile(env, uid, claims, input) {
  const name = String(input?.name || claims.name || claims.email?.split("@")[0] || "WARRIOR").trim().slice(0, 80);
  const phone = String(input?.phone || "Not Provided").trim().slice(0, 24);
  if (!name) throw new Error("NAME_REQUIRED");
  const digits = phone.replace(/\D/g, "");
  if (phone !== "Not Provided" && (digits.length < 10 || digits.length > 15)) throw new Error("PHONE_INVALID");
  const code = (name.toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 16) || "PLAYER") + "-" + uid.slice(0, 6).toUpperCase();
  const hashBytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(digits));
  const phoneHash = [...new Uint8Array(hashBytes)].map(v => v.toString(16).padStart(2, "0")).join("");
  const base = `projects/${env.FIREBASE_PROJECT_ID}/databases/(default)/documents`;
  const profile = {
    uid, name, username: name.toUpperCase(), email: claims.email || "", phone,
    myReferralCode: code, depositBalance: 0, winningBalance: 0, totalWonCoins: 0,
    systemBalance: 0, totalBalance: 0, totalMatches: 0, totalWins: 0, totalKills: 0,
    joinedMatches: [], role: claims.admin === true ? "admin" : "player", isAdmin: claims.admin === true, isBlocked: false,
    hasSeenTutorial: false, lastBonusDate: "",
  };
  const profileFields = encodeFields(profile);
  profileFields.createdAt = { timestampValue: new Date().toISOString() };
  const writes = [{
    update: { name: `${base}/users/${uid}`, fields: profileFields },
    currentDocument: { exists: false },
  }, {
    update: { name: `${base}/referral_codes/${code}`, fields: encodeFields({ uid }) },
    currentDocument: { exists: false },
  }];
  if (phone !== "Not Provided") writes.push({
    update: { name: `${base}/phone_claims/${phoneHash}`, fields: encodeFields({ uid }) },
    currentDocument: { exists: false },
  });
  try {
    await firestoreCommit(env, writes);
    return { ok: true, created: true, referralApplied: false };
  } catch (error) {
    if (error.message === "PROFILE_CONFLICT") {
      // Idempotent retry: existing profile means registration already completed.
      const token = await serviceToken(env);
      const response = await fetch(`https://firestore.googleapis.com/v1/${base}/users/${uid}`, {
        headers: { authorization: `Bearer ${token}` },
      });
      if (response.ok) return { ok: true, created: false, referralApplied: false };
      if (phone !== "Not Provided") throw new Error("PHONE_ALREADY_REGISTERED");
      throw new Error("REFERRAL_CODE_COLLISION");
    }
    throw error;
  }
}
