import { FirestoreRest } from "./firestore_rest.js";
import { serviceToken } from "./profile.js";

function dbFor(env) {
  return new FirestoreRest({
    projectId: env.FIREBASE_PROJECT_ID,
    getAccessToken: () => serviceToken(env),
  });
}
function equalQuery(field, value, limit = 300) {
  return { where: { fieldFilter: { field: { fieldPath: field }, op: "EQUAL", value: { stringValue: value } } }, limit };
}
function errorText(error) { return String(error?.message || error).slice(0, 500); }

async function claimJob(db, id) {
  const tx = await db.beginTransaction();
  try {
    const current = await db.get("push_notifications", id, tx);
    if (!current.exists || current.data.status !== "PENDING") {
      await db.rollback(tx);
      return null;
    }
    const job = current.data;
    await db.commit([db.updateWrite("push_notifications", id, {
      status: "PROCESSING", processingAt: new Date(),
      attempts: Number(job.attempts || 0) + 1,
    }, { merge: true })], tx);
    return job;
  } catch (error) {
    await db.rollback(tx).catch(() => {});
    throw error;
  }
}
async function getRecipients(db, job) {
  if (job.target === "ALL") {
    const docs = [];
    let cursor = null;
    for (let pageNo = 0; pageNo < 20; pageNo++) {
      const query = {
        where: { fieldFilter: {
          field: { fieldPath: "fcmToken" }, op: "NOT_EQUAL", value: { stringValue: "" },
        } },
        orderBy: [
          { field: { fieldPath: "fcmToken" }, direction: "ASCENDING" },
          { field: { fieldPath: "__name__" }, direction: "ASCENDING" },
        ],
        limit: 500,
      };
      if (cursor) query.startAt = { values: [
        { stringValue: String(cursor.data.fcmToken || "") },
        { referenceValue: "projects/" + db.projectId + "/databases/(default)/documents/users/" + cursor.id },
      ], before: false };
      const page = await db.query("users", query);
      docs.push(...page);
      if (page.length < 500) break;
      cursor = page[page.length - 1];
    }
    return docs;
  }
  if (job.target !== "USERS") throw new Error("Unsupported push target.");
  let ids = [...new Set((Array.isArray(job.userIds) ? job.userIds : [])
    .filter((uid) => typeof uid === "string" && uid.length > 0))];
  if (typeof job.matchId === "string" && job.matchId.trim()) {
    const entries = await db.query("match_entries", equalQuery("matchId", job.matchId, 1000));
    const joined = new Set(entries.map((row) => row.data.userId).filter(Boolean));
    ids = ids.filter((uid) => joined.has(uid));
  }
  const docs = [];
  for (let i = 0; i < ids.length; i += 100) {
    const page = await Promise.all(ids.slice(i, i + 100).map((uid) => db.get("users", uid)));
    docs.push(...page);
  }
  return docs.filter((doc) => doc.exists);
}
async function sendOne(env, token, job) {
  const accessToken = await serviceToken(env);
  const response = await fetch(
    "https://fcm.googleapis.com/v1/projects/" + env.FIREBASE_PROJECT_ID + "/messages:send",
    {
      method: "POST",
      headers: { authorization: "Bearer " + accessToken, "content-type": "application/json" },
      body: JSON.stringify({ message: {
        token,
        notification: { title: String(job.title || "Battle Arena"), body: String(job.body || "") },
        data: { matchId: String(job.matchId || ""), type: "BATTLE_ARENA" },
        android: { priority: "high", notification: { channelId: "high_importance_channel" } },
      } }),
    },
  );
  const payload = await response.json().catch(() => ({}));
  if (!response.ok) {
    const details = payload?.error?.details || [];
    const error = new Error("FCM request failed (" + response.status + ").");
    error.status = response.status;
    error.fcmCode = details.find((row) => row.errorCode)?.errorCode || payload?.error?.status || "";
    throw error;
  }
  return payload.name || "";
}
async function mapLimit(items, limit, callback) {
  const results = [];
  for (let i = 0; i < items.length; i += limit) {
    results.push(...await Promise.all(items.slice(i, i + limit).map(callback)));
  }
  return results;
}
async function deliver(db, env, id, job) {
  const docs = await getRecipients(db, job);
  const tokenOwners = new Map();
  for (const doc of docs) {
    if (!doc.exists || doc.data.isBlocked === true || doc.data.role === "admin" || doc.data.isAdmin === true) continue;
    const token = String(doc.data.fcmToken || "").trim();
    if (token) tokenOwners.set(token, doc.id);
  }
  const tokens = [...tokenOwners.keys()];
  if (!tokens.length) {
    await db.commit([db.updateWrite("push_notifications", id, {
      status: "NO_TOKENS", sentCount: 0, sentAt: new Date(),
    }, { merge: true })]);
    return { id, status: "NO_TOKENS", sent: 0, failed: 0 };
  }

  let sent = 0, failed = 0;
  const invalidUids = new Set();
  await mapLimit(tokens, 20, async (token) => {
    try { await sendOne(env, token, job); sent++; }
    catch (error) {
      failed++;
      if (error.status === 404 || (error.status === 400 && /UNREGISTERED|INVALID_ARGUMENT/.test(error.fcmCode))) {
        invalidUids.add(tokenOwners.get(token));
      }
    }
  });
  const cleanup = [...invalidUids].map((uid) => db.updateWrite("users", uid, {
    fcmToken: "", fcmTokenUpdatedAt: new Date(),
  }, { merge: true }));
  for (let i = 0; i < cleanup.length; i += 400) await db.commit(cleanup.slice(i, i + 400));
  await db.commit([db.updateWrite("push_notifications", id, {
    status: failed === 0 ? "SENT" : "PARTIAL",
    sentCount: sent, failureCount: failed, sentAt: new Date(),
  }, { merge: true })]);
  return { id, status: failed === 0 ? "SENT" : "PARTIAL", sent, failed };
}

export async function dispatchPendingPushJobs(env, maxJobs = 20) {
  const db = dbFor(env);
  const staleCutoff = new Date(Date.now() - 15 * 60000);
  const stale = await db.query("push_notifications", {
    where: { fieldFilter: {
      field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PROCESSING" },
    } }, limit: 100,
  });
  for (const row of stale) {
    const claimed = row.data.processingAt instanceof Date ? row.data.processingAt : new Date(row.data.processingAt || 0);
    if (Number.isFinite(claimed.getTime()) && claimed <= staleCutoff) {
      await db.commit([db.updateWrite("push_notifications", row.id, {
        status: "FAILED_REVIEW",
        reviewReason: "Processing lease expired; delivery outcome may be partial. Check provider logs before retrying.",
        reviewAt: new Date(),
      }, { merge: true })]);
    }
  }

  const pending = await db.query("push_notifications", {
    where: { fieldFilter: {
      field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PENDING" },
    } }, limit: maxJobs,
  });
  const outcomes = [];
  for (const row of pending) {
    const job = await claimJob(db, row.id);
    if (!job) continue;
    try { outcomes.push(await deliver(db, env, row.id, job)); }
    catch (error) {
      // A send may have reached devices before a transport failure. Preserve
      // the original at-most-once policy and require manual review.
      await db.commit([db.updateWrite("push_notifications", row.id, {
        status: "FAILED", error: errorText(error), failedAt: new Date(),
      }, { merge: true })]).catch(() => {});
      outcomes.push({ id: row.id, status: "FAILED" });
    }
  }
  return { scanned: pending.length, outcomes };
}
