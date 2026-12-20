import { FirestoreRest } from "./firestore_rest.js";
const TOKEN_URL = "https://oauth2.googleapis.com/token";
const SERVICE_SCOPES = [
  "https://www.googleapis.com/auth/datastore",
  "https://www.googleapis.com/auth/firebase.messaging",
].join(" ");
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
    iss: account.client_email, scope: SERVICE_SCOPES, aud: TOKEN_URL, iat: now, exp: now + 3600,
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
  const requestedReferral = typeof input?.referralCode === "string" ? input.referralCode.trim().toUpperCase() : "";
  if (!name) throw new Error("NAME_REQUIRED");
  const digits = phone.replace(/\D/g, "");
  const phoneValid = phone === "Not Provided" || (digits.length >= 10 && digits.length <= 15);
  if (!phoneValid) throw new Error("PHONE_INVALID");
  const ownCode = (name.toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 16) || "PLAYER") + "-" + uid.slice(0, 6).toUpperCase();
  const phoneHash = [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(digits)))].map((v) => v.toString(16).padStart(2, "0")).join("");
  const db = env.FIRESTORE_EMULATOR_HOST
    ? new FirestoreRest({ projectId: env.FIREBASE_PROJECT_ID, getAccessToken: async () => "owner", apiBase: "http://" + env.FIRESTORE_EMULATOR_HOST + "/v1" })
    : new FirestoreRest({ projectId: env.FIREBASE_PROJECT_ID, getAccessToken: () => serviceToken(env) });
  const tx = await db.beginTransaction();
  try {
    const installId = typeof input?.installId === "string" && /^[a-f0-9]{32,64}$/i.test(input.installId) ? input.installId.toLowerCase() : "";
    const installIdHash = installId ? [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(installId)))].map((v) => v.toString(16).padStart(2, "0")).join("") : "";
    const userHash = [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(uid)))].map((v) => v.toString(16).padStart(2, "0")).join("");
    const installAttributionSnap = installIdHash ? await db.get("install_attributions", installIdHash, tx) : { exists: false, data: null };
    const linkedReferral = installAttributionSnap.exists && typeof installAttributionSnap.data.referralCode === "string" ? installAttributionSnap.data.referralCode.trim().toUpperCase() : "";
    const selectedReferral = linkedReferral || requestedReferral;
    const referralCode = /^[A-Z0-9-]{3,40}$/.test(selectedReferral) ? selectedReferral : "";
    const profileSnap = await db.get("users", uid, tx);
    const ownCodeSnap = await db.get("referral_codes", ownCode, tx);
    const phoneSnap = phone !== "Not Provided" ? await db.get("phone_claims", phoneHash, tx) : { exists: false };
    const referralSnap = referralCode && referralCode !== ownCode ? await db.get("referral_codes", referralCode, tx) : { exists: false };
    const referralClaimSnap = await db.get("referral_claims", uid, tx);
    const legacyReferralPassbook = await db.get("passbook", "REF-" + uid, tx);
    if (profileSnap.exists) {
      const stored = profileSnap.data;
      let repairedCode = String(stored.myReferralCode || "").trim().toUpperCase();
      let codeSnap = repairedCode && /^[A-Z0-9-]{3,40}$/.test(repairedCode)
        ? await db.get("referral_codes", repairedCode, tx)
        : { exists: false, data: null };

      // Preserve an existing valid code. If its mapping is missing, restore it;
      // if another UID owns it, generate a new deterministic code without
      // overwriting the other player's referral mapping.
      if (!repairedCode || !/^[A-Z0-9-]{3,40}$/.test(repairedCode) ||
          (codeSnap.exists && codeSnap.data.uid !== uid)) {
        const legacyName = String(stored.username || stored.name || name)
          .toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 16) || "PLAYER";
        repairedCode = "";
        for (const suffixLength of [6, 12, 20]) {
          const candidate = legacyName + "-" + uid.slice(0, suffixLength).toUpperCase();
          const candidateSnap = candidate === ownCode
            ? ownCodeSnap : await db.get("referral_codes", candidate, tx);
          if (!candidateSnap.exists || candidateSnap.data.uid === uid) {
            repairedCode = candidate;
            codeSnap = candidateSnap;
            break;
          }
        }
      }

      const writes = [];
      if (repairedCode) {
        if (!codeSnap.exists) writes.push(db.createWrite("referral_codes", repairedCode, {
          uid, createdAt: new Date(), repairedAt: new Date(),
        }));
        if (String(stored.myReferralCode || "").trim().toUpperCase() !== repairedCode) {
          writes.push(db.updateWrite("users", uid, { myReferralCode: repairedCode }, { merge: true }));
        }
      }
      if (claims.admin === true && (stored.role !== "admin" || stored.isAdmin !== true)) {
        const board = await db.get("leaderboard", userHash, tx);
        writes.push(db.updateWrite("users", uid, { role: "admin", isAdmin: true }, { merge: true }));
        if (board.exists) writes.push(db.deleteWrite("leaderboard", userHash));
      }
      if (writes.length) await db.commit(writes, tx);
      else await db.rollback(tx);
      return {
        ok: true, created: false, referralApplied: false,
        referralCode: repairedCode,
        referralCodeRepaired: !!repairedCode && String(stored.myReferralCode || "").trim().toUpperCase() !== repairedCode,
      };
    }
    if (ownCodeSnap.exists && ownCodeSnap.data.uid !== uid) throw new Error("REFERRAL_CODE_COLLISION");
    if (phoneSnap.exists && phoneSnap.data.uid !== uid) throw new Error("PHONE_ALREADY_REGISTERED");
    const writes = [
      db.createWrite("users", uid, {
        uid, name, username: name.toUpperCase(), email: claims.email || "", phone, myReferralCode: ownCode,
        depositBalance: 0, winningBalance: 0, totalWonCoins: 0, systemBalance: 0, totalBalance: 0,
        totalMatches: 0, totalWins: 0, totalKills: 0, joinedMatches: [],
        role: claims.admin === true ? "admin" : "player", isAdmin: claims.admin === true, isBlocked: false,
        hasSeenTutorial: false, lastBonusDate: "", createdAt: new Date(),
      }),
    ];
    if (claims.admin !== true) writes.push(db.createWrite("leaderboard", userHash, {
      displayName: name.toUpperCase().slice(0, 80), totalKills: 0, totalWonCoins: 0, updatedAt: new Date(),
    }));
    if (!ownCodeSnap.exists) writes.push(db.createWrite("referral_codes", ownCode, { uid, createdAt: new Date() }));
    if (phone !== "Not Provided" && !phoneSnap.exists) writes.push(db.createWrite("phone_claims", phoneHash, { uid, createdAt: new Date() }));
    let referralApplied = false;
    let appliedReferrerUid = "";
    if (referralSnap.exists && referralSnap.data.uid && referralSnap.data.uid !== uid && !referralClaimSnap.exists && !legacyReferralPassbook.exists) {
      const referrerUid = referralSnap.data.uid;
      const referrerSnap = await db.get("users", referrerUid, tx);
      if (referrerSnap.exists && referrerSnap.data.isBlocked !== true && referrerSnap.data.role !== "admin" && referrerSnap.data.isAdmin !== true) {
        const referrer = referrerSnap.data;
        const winningBalance = Number(referrer.winningBalance || 0);
        const totalBalance = Number(referrer.systemBalance || 0) +
          Number(referrer.depositBalance || 0) + winningBalance;
        writes.push(db.updateWrite("users", referrerUid, {
          winningBalance: winningBalance + 5, totalBalance: totalBalance + 5,
        }, { merge: true }));
        writes.push(db.createWrite("referral_claims", uid, {
          referredUid: uid, referrerUid, code: referralCode, bonus: 5,
          status: "REWARDED", referredName: name, rewardedAt: new Date(), createdAt: new Date(),
        }));
        const referralBonusBody = "You earned 5 Coins because " + name + " joined using your code.";
        writes.push(db.createWrite("passbook", "REF-" + uid, {
          userId: referrerUid, type: "REFERRAL_BONUS", amount: 5,
          title: "Referral Bonus from " + name, operationId: "REF-" + uid, createdAt: new Date(),
        }));
        writes.push(db.createWrite("notifications", "REF-" + uid, {
          userId: referrerUid, title: "Referral Bonus! 🎁",
          desc: referralBonusBody, cat: "WALLET", createdAt: new Date(),
        }));
        writes.push(db.createWrite("push_notifications", "REF-PUSH-" + uid, {
          userIds: [referrerUid], target: "USERS", title: "Referral Bonus! 🎁",
          body: referralBonusBody, matchId: null, status: "PENDING",
          createdAt: new Date(), sourceEventId: "REF-PUSH-" + uid,
        }));
        referralApplied = true;
        appliedReferrerUid = referrerUid;
      }
    }
    const registeredAt = new Date();
    const registrationEventId = "registration_" + uid;
    const registrationEvent = await db.get("attribution_events", registrationEventId, tx);
    if (!registrationEvent.exists) writes.push(db.createWrite("attribution_events", registrationEventId, { eventType: "SUCCESSFUL_REGISTRATION", userId: uid, installIdHash, referralCode, referrerUid: appliedReferrerUid, createdAt: registeredAt }));
    if (installAttributionSnap.exists && !installAttributionSnap.data.registeredUid) writes.push(db.updateWrite("install_attributions", installIdHash, { registeredUid: uid, registeredAt }, { merge: true }));
    await db.commit(writes, tx);
    return { ok: true, created: true, referralApplied };
  } catch (error) {
    await db.rollback(tx).catch(() => {});
    throw error;
  }
}
