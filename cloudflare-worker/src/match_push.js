import { FirestoreRest } from "./firestore_rest.js";
import { serviceToken } from "./profile.js";

const NOTIFICATION_TITLE = "🚀 Your Match Room Details Available 🔥";

export function deriveJoinedRecipients(entries, matchId) {
  return [...new Set((Array.isArray(entries) ? entries : [])
    .filter((row) => row?.data?.matchId === matchId)
    .map((row) => row.data.userId)
    .filter((uid) => typeof uid === "string" && uid.length > 0))];
}

function cleanCredential(value, field) {
  if (typeof value !== "string" || !value.trim()) {
    throw new Error("Published match secret is missing " + field + ".");
  }
  const cleaned = value.trim().replace(/[\r\n\u0000-\u001f\u007f]/g, " ").slice(0, 128);
  if (!cleaned) throw new Error("Published match secret is invalid.");
  return cleaned;
}

export function buildFcmMessage(token, matchId, matchTitle, roomId, roomPassword) {
  const safeRoomId = cleanCredential(roomId, "roomId");
  const safePassword = cleanCredential(roomPassword, "roomPassword");
  return {
    message: {
      token,
      notification: {
        title: NOTIFICATION_TITLE,
        body: `${String(matchTitle || "Battle Arena Match").trim().slice(0, 120)} - MATCH #${matchId}\n\nRoom ID : ${safeRoomId}\nPass : ${safePassword}`,
      },
      // Credentials are intentionally only in the visible notification text,
      // never in FCM data fields or queue messages.
      data: { type: "MATCH_ROOM_READY", matchId },
      android: { priority: "high", ttl: "300s" },
    },
  };
}

function dbFor(env) {
  return new FirestoreRest({
    projectId: env.FIREBASE_PROJECT_ID,
    getAccessToken: () => serviceToken(env),
  });
}

function equalQuery(field, value, limit = 300) {
  return {
    where: {
      fieldFilter: {
        field: { fieldPath: field },
        op: "EQUAL",
        value: { stringValue: value },
      },
    },
    limit,
  };
}

async function sendFcm(env, token, matchId, matchTitle, roomId, roomPassword) {
  const accessToken = await serviceToken(env);
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/messages:send`,
    {
      method: "POST",
      headers: {
        authorization: `Bearer ${accessToken}`,
        "content-type": "application/json",
      },
      body: JSON.stringify(buildFcmMessage(token, matchId, matchTitle, roomId, roomPassword)),
    },
  );
  const result = await response.json().catch(() => ({}));
  if (!response.ok) {
    const error = new Error("FCM send failed (" + response.status + ").");
    error.status = response.status;
    error.fcmCode = result?.error?.details?.[0]?.errorCode || result?.error?.status || "";
    throw error;
  }
  return result.name || "";
}

async function deliveryId(matchId, uid) {
  const bytes = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(matchId + "|" + uid),
  );
  return [...new Uint8Array(bytes)].map((v) => v.toString(16).padStart(2, "0")).join("");
}

async function deliverToPlayer(db, env, matchId, matchTitle, uid, roomId, roomPassword) {
  const user = await db.get("users", uid);
  if (!user.exists || user.data.isBlocked === true ||
      user.data.role === "admin" || user.data.isAdmin === true) return "SKIPPED";
  const token = typeof user.data.fcmToken === "string" ? user.data.fcmToken.trim() : "";
  if (!token) return "NO_TOKEN";

  const id = await deliveryId(matchId, uid);
  const marker = await db.get("match_push_deliveries", id);
  if (marker.exists) return "DUPLICATE";

  try {
    await db.commit([
      db.createWrite("match_push_deliveries", id, {
        matchId,
        userId: uid,
        status: "SENDING",
        createdAt: new Date(),
      }),
    ]);
  } catch (error) {
    if (error.status === 409 || error.status === 400) return "DUPLICATE";
    throw error;
  }

  try {
    const fcmMessageName = await sendFcm(env, token, matchId, matchTitle, roomId, roomPassword);
    await db.commit([
      db.updateWrite("match_push_deliveries", id, {
        status: "SENT",
        sentAt: new Date(),
        fcmMessageName,
      }, { merge: true }),
    ]);
    return "SENT";
  } catch (error) {
    await db.commit([db.deleteWrite("match_push_deliveries", id)]).catch(() => {});
    if (error.status === 400 && /UNREGISTERED|INVALID_ARGUMENT/.test(error.fcmCode)) return "INVALID_TOKEN";
    throw error;
  }
}

export async function processMatchPush(env, payload) {
  const matchId = typeof payload?.matchId === "string" ? payload.matchId.trim() : "";
  if (!matchId || matchId.length > 120 || matchId.includes("/")) {
    throw new Error("Invalid match push queue message.");
  }
  const db = dbFor(env);
  const secret = await db.get("match_secrets", matchId);
  if (!secret.exists) throw new Error("Published match secrets were not found.");
  const roomId = cleanCredential(secret.data.roomId, "roomId");
  const roomPassword = cleanCredential(secret.data.roomPassword, "roomPassword");
  const match = await db.get("matches", matchId);
  const matchTitle = match?.exists && typeof match.data.title === "string" && match.data.title.trim()
    ? match.data.title.trim().slice(0, 120)
    : "Battle Arena Match";

  const entries = await db.query("match_entries", equalQuery("matchId", matchId, 300));
  if (entries.length >= 300) {
    throw new Error("Match entry limit reached; notification requires roster pagination.");
  }

  const joinedUids = deriveJoinedRecipients(entries, matchId);
  const results = { matchId, joined: joinedUids.length, sent: 0, duplicate: 0, skipped: 0 };
  for (const uid of joinedUids) {
    const status = await deliverToPlayer(db, env, matchId, matchTitle, uid, roomId, roomPassword);
    if (status === "SENT") results.sent += 1;
    else if (status === "DUPLICATE") results.duplicate += 1;
    else results.skipped += 1;
  }
  return results;
}

export async function consumeMatchPushQueue(batch, env) {
  for (const message of batch.messages) {
    try {
      await processMatchPush(env, message.body);
      message.ack();
    } catch (error) {
      console.error("[match-push] delivery failed", {
        messageId: String(message.id || "").slice(0, 80),
        error: String(error?.message || error).slice(0, 300),
      });
      message.retry();
    }
  }
}
