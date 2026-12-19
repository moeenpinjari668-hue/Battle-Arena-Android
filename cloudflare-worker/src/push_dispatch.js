import { FirestoreRest } from "./firestore_rest.js";
import { serviceToken } from "./profile.js";

const RECIPIENTS_PER_RUN = 15;
const PROCESSING_LEASE_MS = 45 * 1000;
const REVIEW_AFTER_MS = 5 * 60 * 1000;

function dbFor(env) {
  return new FirestoreRest({
    projectId: env.FIREBASE_PROJECT_ID,
    getAccessToken: () => serviceToken(env),
  });
}
function errorText(error) { return String(error?.message || error).slice(0, 500); }

async function claimJob(db, id) {
  const tx = await db.beginTransaction();
  try {
    const current = await db.get("push_notifications", id, tx);
    if (!current.exists) {
      await db.rollback(tx);
      return null;
    }
    const job = current.data;
    const status = String(job.status || "");
    const processingAt = job.processingAt instanceof Date ? job.processingAt : new Date(job.processingAt || 0);
    const age = Date.now() - processingAt.getTime();
    if (status === "PROCESSING" && job.processor === "cloudflare" && job.pageState === "SENDING" &&
        Number.isFinite(age) && age > REVIEW_AFTER_MS) {
      await db.commit([db.updateWrite("push_notifications", id, {
        status: "FAILED_REVIEW", pageState: "FAILED",
        reviewReason: "A Cloudflare delivery page ended ambiguously. Check provider logs before retrying.",
        reviewAt: new Date(),
      }, { merge: true })], tx);
      return null;
    }
    const canResume = status === "PROCESSING" && job.processor === "cloudflare" &&
      job.pageState === "READY" && Number.isFinite(age) && age >= PROCESSING_LEASE_MS;
    if (status !== "PENDING" && !canResume) {
      await db.rollback(tx);
      return null;
    }
    await db.commit([db.updateWrite("push_notifications", id, {
      status: "PROCESSING", processor: "cloudflare", pageState: "SENDING",
      processingAt: new Date(), attempts: Number(job.attempts || 0) + 1,
    }, { merge: true })], tx);
    return job;
  } catch (error) {
    await db.rollback(tx).catch(() => {});
    if (error.status === 409 || error.status === 412) return null;
    throw error;
  }
}

async function recipientPage(db, job) {
  if (job.target === "ALL") {
    const query = {
      where: { fieldFilter: {
        field: { fieldPath: "fcmToken" }, op: "NOT_EQUAL", value: { stringValue: "" },
      } },
      orderBy: [
        { field: { fieldPath: "fcmToken" }, direction: "ASCENDING" },
        { field: { fieldPath: "__name__" }, direction: "ASCENDING" },
      ],
      limit: RECIPIENTS_PER_RUN,
    };
    if (job.cursorToken && job.cursorUserId) query.startAt = { values: [
      { stringValue: String(job.cursorToken) },
      { referenceValue: db.path("users", job.cursorUserId) },
    ], before: false };
    const docs = await db.query("users", query);
    const last = docs[docs.length - 1];
    return {
      docs,
      cursorToken: last ? String(last.data.fcmToken || "") : job.cursorToken || "",
      cursorUserId: last ? last.id : job.cursorUserId || "",
      done: docs.length < RECIPIENTS_PER_RUN,
      nextOffset: null,
    };
  }
  if (job.target !== "USERS") throw new Error("Unsupported push target.");
  let ids = [...new Set((Array.isArray(job.userIds) ? job.userIds : [])
    .filter((uid) => typeof uid === "string" && uid.length > 0))];
  const processed = new Set(Array.isArray(job.processedUserIds) ? job.processedUserIds : []);
  const remaining = ids.filter((uid) => !processed.has(uid));
  const pageIds = remaining.slice(0, RECIPIENTS_PER_RUN);
  const docs = pageIds.length ? await db.batchGet("users", pageIds) : [];
  return {
    docs, pageUserIds: pageIds,
    cursorToken: "", cursorUserId: "", nextOffset: null,
    done: pageIds.length >= remaining.length,
  };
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

async function deliverPage(db, env, id, job) {
  const page = await recipientPage(db, job);
  const tokenOwners = new Map();
  for (const doc of page.docs) {
    if (!doc.exists) continue;
    const token = String(doc.data.fcmToken || "").trim();
    if (token) tokenOwners.set(token, doc.id);
  }
  const tokens = [...tokenOwners.keys()];
  let sent = 0, failed = 0;
  const invalidUids = new Set();
  let transportFailure = null;
  await mapLimit(tokens, RECIPIENTS_PER_RUN, async (token) => {
    try { await sendOne(env, token, job); sent++; }
    catch (error) {
      if (!error.status) {
        transportFailure = error;
        return;
      }
      failed++;
      if (error.status === 404 || (error.status === 400 && /UNREGISTERED|INVALID_ARGUMENT/.test(error.fcmCode))) {
        invalidUids.add(tokenOwners.get(token));
      }
    }
  });
  const cleanup = [...invalidUids].map((uid) => db.updateWrite("users", uid, {
    fcmToken: "", fcmTokenUpdatedAt: new Date(),
  }, { merge: true }));
  if (cleanup.length) await db.commit(cleanup);

  const sentTotal = Number(job.sentCount || 0) + sent;
  const failedTotal = Number(job.failureCount || 0) + failed;
  if (transportFailure) {
    await db.commit([db.updateWrite("push_notifications", id, {
      status: "FAILED_REVIEW", pageState: "FAILED", sentCount: sentTotal, failureCount: failedTotal,
      reviewReason: "Transport failure during a recipient batch; delivery may be partial. Check provider logs before retrying.",
      error: errorText(transportFailure), reviewAt: new Date(),
    }, { merge: true })]);
    return { id, status: "FAILED_REVIEW", sent: sentTotal, failed: failedTotal };
  }

  let done = page.done;
  let status = done
    ? (sentTotal + failedTotal === 0 ? "NO_TOKENS" : failedTotal === 0 ? "SENT" : "PARTIAL")
    : "PROCESSING";
  const common = {
    sentCount: sentTotal, failureCount: failedTotal, processingAt: new Date(),
  };
  if (job.target === "USERS") {
    const tx = await db.beginTransaction();
    try {
      const current = await db.get("push_notifications", id, tx);
      if (!current.exists || current.data.status === "FAILED_REVIEW") {
        await db.rollback(tx);
        return { id, status: current.data?.status || "MISSING", sent: sentTotal, failed: failedTotal, done: false };
      }
      const processedUserIds = [...new Set([
        ...(Array.isArray(current.data.processedUserIds) ? current.data.processedUserIds : []),
        ...(page.pageUserIds || []),
      ])];
      const processed = new Set(processedUserIds);
      done = (Array.isArray(current.data.userIds) ? current.data.userIds : [])
        .every((uid) => processed.has(uid));
      status = done
        ? (sentTotal + failedTotal === 0 ? "NO_TOKENS" : failedTotal === 0 ? "SENT" : "PARTIAL")
        : "PROCESSING";
      await db.commit([db.updateWrite("push_notifications", id, {
        ...common, status, processor: "cloudflare", pageState: done ? "DONE" : "READY", processedUserIds,
        ...(done ? { sentAt: new Date() } : {}),
      }, { merge: true })], tx);
    } catch (error) {
      await db.rollback(tx).catch(() => {});
      throw error;
    }
  } else {
    await db.commit([db.updateWrite("push_notifications", id, {
      ...common, status, processor: "cloudflare", pageState: done ? "DONE" : "READY", cursorToken: page.cursorToken, cursorUserId: page.cursorUserId,
      ...(done ? { sentAt: new Date() } : {}),
    }, { merge: true })]);
  }
  return { id, status, sent: sentTotal, failed: failedTotal, done };
}

function isSingleRecipientJob(row) {
  return row?.data?.target === "USERS" && Array.isArray(row.data.userIds) && row.data.userIds.length === 1;
}

async function claimSingleRecipientJobs(db, rows) {
  const ids = rows.map((row) => row.id);
  for (let attempt = 0; attempt < 3; attempt++) {
    const tx = await db.beginTransaction();
    try {
      const docs = await db.batchGet("push_notifications", ids, tx);
      const writes = [], claimed = [];
      for (const doc of docs) {
        if (!doc.exists || doc.data.status !== "PENDING") continue;
        writes.push(db.updateWrite("push_notifications", doc.id, {
          status: "PROCESSING", processor: "cloudflare", pageState: "SENDING",
          processingAt: new Date(), attempts: Number(doc.data.attempts || 0) + 1,
        }, { merge: true }));
        claimed.push(doc);
      }
      if (!writes.length) {
        await db.rollback(tx);
        return [];
      }
      await db.commit(writes, tx);
      return claimed;
    } catch (error) {
      await db.rollback(tx).catch(() => {});
      if (![400, 409, 412].includes(error.status) || attempt === 2) throw error;
    }
  }
  return [];
}

async function deliverSingleRecipientJobs(db, env, rows) {
  const claimed = await claimSingleRecipientJobs(db, rows);
  if (!claimed.length) return { scanned: rows.length, outcomes: [] };
  const uids = [...new Set(claimed.map((job) => job.data.userIds[0]))];
  const users = await db.batchGet("users", uids);
  const userById = new Map(users.filter((row) => row.exists).map((row) => [row.id, row]));
  const invalidUids = new Set();
  const outcomes = await mapLimit(claimed, RECIPIENTS_PER_RUN, async (job) => {
    const uid = job.data.userIds[0], user = userById.get(uid);
    const token = String(user?.data.fcmToken || "").trim();
    if (!token) return { id: job.id, status: "NO_TOKENS", sent: 0, failed: 0 };
    try {
      await sendOne(env, token, job.data);
      return { id: job.id, status: "SENT", sent: 1, failed: 0 };
    } catch (error) {
      if (!error.status) return {
        id: job.id, status: "FAILED_REVIEW", sent: 0, failed: 0, error: errorText(error),
      };
      if (error.status === 404 || (error.status === 400 && /UNREGISTERED|INVALID_ARGUMENT/.test(error.fcmCode))) {
        invalidUids.add(uid);
      }
      return { id: job.id, status: "PARTIAL", sent: 0, failed: 1, error: errorText(error) };
    }
  });
  const writes = [];
  for (const outcome of outcomes) writes.push(db.updateWrite("push_notifications", outcome.id, {
    status: outcome.status, processor: "cloudflare", pageState: "DONE",
    sentCount: outcome.sent, failureCount: outcome.failed,
    ...(outcome.error ? { error: outcome.error } : {}),
    sentAt: new Date(),
  }, { merge: true }));
  for (const uid of invalidUids) writes.push(db.updateWrite("users", uid, {
    fcmToken: "", fcmTokenUpdatedAt: new Date(),
  }, { merge: true }));
  if (writes.length) await db.commit(writes);
  return { scanned: rows.length, outcomes };
}

export async function dispatchPendingPushJobs(env) {
  const db = dbFor(env);
  const reviewCutoff = new Date(Date.now() - REVIEW_AFTER_MS);
  const ambiguous = await db.query("push_notifications", {
    where: { compositeFilter: { op: "AND", filters: [
      { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PROCESSING" } } },
      { fieldFilter: { field: { fieldPath: "processor" }, op: "EQUAL", value: { stringValue: "cloudflare" } } },
      { fieldFilter: { field: { fieldPath: "pageState" }, op: "EQUAL", value: { stringValue: "SENDING" } } },
      { fieldFilter: { field: { fieldPath: "processingAt" }, op: "LESS_THAN_OR_EQUAL", value: { timestampValue: reviewCutoff.toISOString() } } },
    ] } },
    orderBy: [{ field: { fieldPath: "processingAt" }, direction: "ASCENDING" }],
    limit: 1,
  });
  if (ambiguous.length) {
    await claimJob(db, ambiguous[0].id);
    return { scanned: 1, outcomes: [{ id: ambiguous[0].id, status: "FAILED_REVIEW" }] };
  }

  const pending = await db.query("push_notifications", {
    where: { fieldFilter: {
      field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PENDING" },
    } },
    orderBy: [{ field: { fieldPath: "createdAt" }, direction: "ASCENDING" }],
    limit: RECIPIENTS_PER_RUN,
  });
  const pendingSingles = pending.filter(isSingleRecipientJob);
  const readyCutoff = new Date(Date.now() - PROCESSING_LEASE_MS);
  const ready = await db.query("push_notifications", {
    where: { compositeFilter: { op: "AND", filters: [
      { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PROCESSING" } } },
      { fieldFilter: { field: { fieldPath: "processor" }, op: "EQUAL", value: { stringValue: "cloudflare" } } },
      { fieldFilter: { field: { fieldPath: "pageState" }, op: "EQUAL", value: { stringValue: "READY" } } },
      { fieldFilter: { field: { fieldPath: "processingAt" }, op: "LESS_THAN_OR_EQUAL", value: { timestampValue: readyCutoff.toISOString() } } },
    ] } },
    orderBy: [{ field: { fieldPath: "processingAt" }, direction: "ASCENDING" }],
    limit: 1,
  });
  const readyRow = ready[0] || null;
  const pendingTime = pendingSingles.length ? new Date(pendingSingles[0].data.createdAt || 0).getTime() : Infinity;
  const readyTime = readyRow ? new Date(readyRow.data.processingAt || 0).getTime() : Infinity;
  if (pendingSingles.length && pendingTime <= readyTime) {
    try {
      return await deliverSingleRecipientJobs(db, env, pendingSingles);
    } catch (error) {
      // Any jobs already claimed remain SENDING and are quarantined after the
      // ambiguity window; unclaimed legacy jobs remain untouched.
      return { scanned: pendingSingles.length, outcomes: [{ status: "FAILED_REVIEW", error: errorText(error) }] };
    }
  }
  if (readyRow) {
    const job = await claimJob(db, readyRow.id);
    if (!job) return { scanned: 1, outcomes: [] };
    try {
      return { scanned: 1, outcomes: [await deliverPage(db, env, readyRow.id, job)] };
    } catch (error) {
      await db.commit([db.updateWrite("push_notifications", readyRow.id, {
        status: "FAILED_REVIEW", pageState: "FAILED", error: errorText(error),
        reviewReason: "Worker failed while processing a recipient page; check provider logs before retrying.",
        reviewAt: new Date(),
      }, { merge: true })]).catch(() => {});
      return { scanned: 1, outcomes: [{ id: readyRow.id, status: "FAILED_REVIEW" }] };
    }
  }
  if (!pending.length) return { scanned: 0, outcomes: [] };
  if (pendingSingles.length) {
    try {
      return await deliverSingleRecipientJobs(db, env, pendingSingles);
    } catch (error) {
      return { scanned: pendingSingles.length, outcomes: [{ status: "FAILED_REVIEW", error: errorText(error) }] };
    }
  }
  const row = pending[0];
  const job = await claimJob(db, row.id);
  if (!job) return { scanned: 1, outcomes: [] };
  try {
    return { scanned: 1, outcomes: [await deliverPage(db, env, row.id, job)] };
  } catch (error) {
    await db.commit([db.updateWrite("push_notifications", row.id, {
      status: "FAILED_REVIEW", pageState: "FAILED", error: errorText(error),
      reviewReason: "Worker failed while processing a recipient page; check provider logs before retrying.",
      reviewAt: new Date(),
    }, { merge: true })]).catch(() => {});
    return { scanned: 1, outcomes: [{ id: row.id, status: "FAILED_REVIEW" }] };
  }
}
