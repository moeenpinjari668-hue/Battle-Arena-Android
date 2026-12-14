import { FirestoreRest } from "./firestore_rest.js";
import { serviceToken } from "./profile.js";
const sha256 = async (value) => { const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(String(value))); return [...new Uint8Array(bytes)].map((v) => v.toString(16).padStart(2, "0")).join(""); };
const stamp = () => new Date();
function makeDb(env) {
  if (env.FIRESTORE_EMULATOR_HOST) return new FirestoreRest({ projectId: env.FIREBASE_PROJECT_ID, getAccessToken: async () => "owner", apiBase: "http://" + env.FIRESTORE_EMULATOR_HOST + "/v1" });
  return new FirestoreRest({ projectId: env.FIREBASE_PROJECT_ID, getAccessToken: () => serviceToken(env) });
}
export async function recordInstallAttribution(env, input, clientIp = 'unknown') {
  const installId = typeof input?.installId === "string" ? input.installId.toLowerCase() : "";
  if (!/^[a-f0-9]{32,64}$/.test(installId)) { const error = new Error("Invalid installation identifier."); error.status = 400; throw error; }
  const rawCode = typeof input?.referralCode === "string" ? input.referralCode.trim().toUpperCase() : "";
  const referralCode = /^[A-Z0-9-]{3,40}$/.test(rawCode) ? rawCode : "";
  const source = ["play_install_referrer", "manual", "unknown"].includes(input?.source) ? input.source : "unknown";
  const rawTime = Number(input?.installBeginTimestampSeconds || 0);
  const installBeginTimestampSeconds = Number.isSafeInteger(rawTime) && rawTime > 0 && rawTime <= Math.floor(Date.now() / 1000) + 86400 ? rawTime : 0;
  const installIdHash = await sha256(installId), ipHash = await sha256(clientIp || "unknown"), db = makeDb(env), tx = await db.beginTransaction();
  try {
    const rateSnap = await db.get("attribution_rate_limits", ipHash, tx);
    const recent = Array.isArray(rateSnap.data?.timestampsMs) ? rateSnap.data.timestampsMs.filter((v) => Number.isFinite(v) && v > Date.now() - 86400000) : [];
    if (recent.length >= 30) { const error = new Error("Attribution rate limit reached."); error.status = 429; throw error; }
    recent.push(Date.now());
    const rateWrite = rateSnap.exists ? db.updateWrite("attribution_rate_limits", ipHash, { timestampsMs: recent, updatedAt: stamp() }, { merge: true }) : db.createWrite("attribution_rate_limits", ipHash, { timestampsMs: recent, updatedAt: stamp() });
    const attribution = await db.get("install_attributions", installIdHash, tx);
    const installIdEvent = "install_" + installIdHash, firstOpenId = "first_open_" + installIdHash;
    const installEvent = await db.get("attribution_events", installIdEvent, tx);
    const firstOpenEvent = await db.get("attribution_events", firstOpenId, tx);
    const now = stamp(), storedCode = attribution.exists && attribution.data.referralCode ? attribution.data.referralCode : referralCode;
    const writes = [rateWrite];
    if (!attribution.exists) writes.push(db.createWrite("install_attributions", installIdHash, { installIdHash, referralCode: storedCode, source, installBeginTimestampSeconds, firstSeenAt: now, firstOpenedAt: now }));
    else if (!attribution.data.referralCode && referralCode) writes.push(db.updateWrite("install_attributions", installIdHash, { referralCode, source, installBeginTimestampSeconds }, { merge: true }));
    if (!installEvent.exists) writes.push(db.createWrite("attribution_events", installIdEvent, { eventType: "INSTALL", installIdHash, referralCode: storedCode, source, installBeginTimestampSeconds, createdAt: now }));
    if (!firstOpenEvent.exists) writes.push(db.createWrite("attribution_events", firstOpenId, { eventType: "FIRST_OPEN", installIdHash, referralCode: storedCode, source, createdAt: now }));
    if (writes.length) await db.commit(writes, tx); else await db.rollback(tx);
    return { ok: true, installIdHash, recorded: writes.length > 0 };
  } catch (error) { await db.rollback(tx).catch(() => {}); throw error; }
}