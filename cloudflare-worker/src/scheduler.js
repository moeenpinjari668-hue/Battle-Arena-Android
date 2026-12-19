import { FirestoreRest } from "./firestore_rest.js";
import { serviceToken } from "./profile.js";
import { dispatchPendingPushJobs } from "./push_dispatch.js";
import { dispatchProtectedOperation, runScheduledResultTimeBackfill } from "./operations.js";

function dbFor(env) {
  return new FirestoreRest({ projectId: env.FIREBASE_PROJECT_ID, getAccessToken: () => serviceToken(env) });
}
function ref(db, collection, id) {
  return "projects/" + db.projectId + "/databases/(default)/documents/" + collection + "/" + id;
}
function dateValue(value) {
  if (value instanceof Date && Number.isFinite(value.getTime())) return value;
  if (typeof value === "string" || typeof value === "number") {
    const date = new Date(value);
    if (Number.isFinite(date.getTime())) return date;
  }
  return null;
}
function leadMinutes(match) {
  const mode = String(match.mode || "").toLowerCase();
  const title = String(match.title || "").toLowerCase();
  const capacity = Number(match.totalSlots || 0);
  return mode.includes("bermuda") || title.includes("bermuda") || capacity === 20 || capacity === 48 ? 10 : 5;
}
async function createStartNotice(db, id, match, scheduledMs) {
  const noticeId = "MATCH-START-" + id + "-" + scheduledMs;
  const title = "⏳ MATCH STARTING SOON!";
  const body = String(match.title || id) + " starts soon. Map: " + String(match.map || "TBA") + ". Open Battle Arena and get ready!";
  const [notice, job] = await Promise.all([
    db.get("notifications", noticeId), db.get("push_notifications", noticeId),
  ]);
  const writes = [];
  if (!notice.exists) writes.push(db.createWrite("notifications", noticeId, {
    userId: "ALL", title, desc: body, cat: "MATCH", read: false, createdAt: new Date(),
  }));
  if (!job.exists) writes.push(db.createWrite("push_notifications", noticeId, {
    target: "ALL", userIds: [], title, body, matchId: id, status: "PENDING",
    createdAt: new Date(), sourceEventId: noticeId,
  }));
  else if (job.data.status === "CANCELLED") writes.push(db.updateWrite("push_notifications", noticeId, {
    target: "ALL", userIds: [], title, body, matchId: id, status: "PENDING",
    createdAt: new Date(), sourceEventId: noticeId, cancelledAt: null,
  }, { merge: true }));
  if (writes.length) await db.commit(writes);
}
async function cancelStartNotice(db, id, scheduledMs) {
  if (!scheduledMs) return;
  const noticeId = "MATCH-START-" + id + "-" + scheduledMs;
  const tx = await db.beginTransaction();
  try {
    const job = await db.get("push_notifications", noticeId, tx);
    const notice = await db.get("notifications", noticeId, tx);
    const writes = [];
    if (job.exists && job.data.status === "PENDING") {
      writes.push(db.updateWrite("push_notifications", noticeId, { status: "CANCELLED", cancelledAt: new Date() }, { merge: true }));
      if (notice.exists) writes.push(db.deleteWrite("notifications", noticeId));
    }
    if (writes.length) await db.commit(writes, tx);
    else await db.rollback(tx);
  } catch (error) {
    await db.rollback(tx).catch(() => {});
    throw error;
  }
}
async function processMatchStartJobs(db, now) {
  const page = await db.query("match_start_jobs", {
    where: { compositeFilter: { op: "AND", filters: [
      { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PENDING" } } },
      { fieldFilter: { field: { fieldPath: "scheduledAt" }, op: "LESS_THAN_OR_EQUAL", value: { timestampValue: new Date(now + 10 * 60000).toISOString() } } },
    ] } },
    orderBy: [{ field: { fieldPath: "scheduledAt" }, direction: "ASCENDING" }],
    limit: 1,
  });
  if (!page.length) return { scanned: 0, started: 0, notices: 0 };
  const row = page[0], tx = await db.beginTransaction();
  try {
    const [match, currentJob] = await Promise.all([
      db.get("matches", row.id, tx), db.get("match_start_jobs", row.id, tx),
    ]);
    if (!currentJob.exists || currentJob.data.status !== "PENDING") {
      await db.rollback(tx);
      return { scanned: 1, started: 0, notices: 0, skipped: true };
    }
    const status = String(match.data?.status || "").toUpperCase();
    const scheduled = match.exists ? dateValue(match.data.scheduledAt) : null;
    const queuedSchedule = dateValue(currentJob.data.scheduledAt);
    if (!match.exists || match.data.isDeleted === true || status !== "UPCOMING" || !scheduled || !queuedSchedule) {
      await db.commit([db.updateWrite("match_start_jobs", row.id, {
        status: "CANCELLED", cancelledAt: new Date(), skipReason: !match.exists ? "match-missing" : "not-upcoming",
      }, { merge: true })], tx);
      return { scanned: 1, started: 0, notices: 0, skipped: true };
    }
    if (scheduled.getTime() !== queuedSchedule.getTime()) {
      await db.commit([db.updateWrite("match_start_jobs", row.id, {
        scheduledAt: scheduled, updatedAt: new Date(),
      }, { merge: true })], tx);
      return { scanned: 1, started: 0, notices: 0, resynced: true };
    }
    const startId = "MATCH-START-" + row.id + "-" + scheduled.getTime();
    const [push, notice] = await Promise.all([
      db.get("push_notifications", startId, tx), db.get("notifications", startId, tx),
    ]);
    const writes = [];
    if (scheduled.getTime() <= now) {
      writes.push(
        db.updateWrite("matches", row.id, {
          status: "ONGOING", updatedAt: new Date(), statusUpdatedBy: "cloudflare-cron",
        }, { merge: true }),
        db.updateWrite("match_start_jobs", row.id, {
          status: "COMPLETED", completedAt: new Date(),
        }, { merge: true }),
      );
      if (push.exists && push.data.status === "PENDING") {
        writes.push(db.updateWrite("push_notifications", startId, { status: "CANCELLED", cancelledAt: new Date() }, { merge: true }));
        if (notice.exists) writes.push(db.deleteWrite("notifications", startId));
      }
      await db.commit(writes, tx);
      return { scanned: 1, started: 1, notices: 0 };
    }
    const lead = leadMinutes(match.data);
    if (scheduled.getTime() - now > lead * 60000) {
      await db.rollback(tx);
      return { scanned: 1, started: 0, notices: 0, waiting: true };
    }
    const title = "⏳ MATCH STARTING SOON!";
    const body = String(match.data.title || row.id) + " starts soon. Map: " + String(match.data.map || "TBA") + ". Open Battle Arena and get ready!";
    if (!notice.exists) writes.push(db.createWrite("notifications", startId, {
      userId: "ALL", title, desc: body, cat: "MATCH", color: "cyan",
      matchId: row.id, read: false, createdAt: new Date(),
    }));
    if (!push.exists) writes.push(db.createWrite("push_notifications", startId, {
      title, body, target: "ALL", userIds: [], matchId: row.id,
      status: "PENDING", createdAt: new Date(), sourceEventId: startId,
    }));
    else if (push.data.status === "CANCELLED") writes.push(db.updateWrite("push_notifications", startId, {
      title, body, target: "ALL", userIds: [], matchId: row.id,
      status: "PENDING", createdAt: new Date(), sourceEventId: startId, cancelledAt: null,
    }, { merge: true }));
    writes.push(db.updateWrite("match_start_jobs", row.id, {
      status: "COMPLETED", completedAt: new Date(),
    }, { merge: true }));
    await db.commit(writes, tx);
    return { scanned: 1, started: 0, notices: 1 };
  } catch (error) {
    await db.rollback(tx).catch(() => {});
    throw error;
  }
}

async function processRoomReady(db, now) {
  const page = await db.query("room_ready_jobs", {
    where: { compositeFilter: { op: "AND", filters: [
      { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PENDING" } } },
      { fieldFilter: { field: { fieldPath: "scheduledAt" }, op: "LESS_THAN_OR_EQUAL", value: { timestampValue: new Date(now + 5 * 60000).toISOString() } } },
    ] } },
    orderBy: [{ field: { fieldPath: "scheduledAt" }, direction: "ASCENDING" }],
    limit: 1,
  });
  if (!page.length) return { scanned: 0, queued: 0 };
  const job = page[0];
  const match = await db.get("matches", job.id);
  const jobSchedule = dateValue(job.data.scheduledAt);
  const currentSchedule = match.exists ? dateValue(match.data.scheduledAt) : null;
  if (!match.exists || String(match.data.status || "").toUpperCase() === "CANCELLED" ||
      !jobSchedule || !currentSchedule || jobSchedule.getTime() !== currentSchedule.getTime()) {
    await db.commit([db.updateWrite("room_ready_jobs", job.id, {
      status: "COMPLETED", completedAt: new Date(), skipped: true,
      skipReason: !match.exists ? "match-missing" : !currentSchedule ? "schedule-missing" :
        jobSchedule && currentSchedule && jobSchedule.getTime() !== currentSchedule.getTime() ? "schedule-changed" : "match-cancelled",
    }, { merge: true })]);
    return { scanned: 1, queued: 0, skipped: true };
  }
  const entries = await db.query("match_entries", {
    where: { fieldFilter: { field: { fieldPath: "matchId" }, op: "EQUAL", value: { stringValue: job.id } } },
    limit: 300,
  });
  const ids = [...new Set(entries.map((row) => row.data.userId)
    .filter((uid) => typeof uid === "string" && uid))].sort();
  const offset = Math.max(0, Number(job.data.notificationOffset || 0));
  const batchIds = ids.slice(offset, offset + 100);
  const noticeIds = batchIds.map((uid) => "ROOM-READY-" + job.id + "-" + uid);
  const existing = await db.batchGet("notifications", noticeIds);
  const existingIds = new Set(existing.filter((doc) => doc.exists).map((doc) => doc.id));
  const title = "🔐 ROOM DETAILS RELEASED";
  const body = "Room details for " + job.id + " are available. Open Battle Arena to view them securely.";
  const writes = [];
  for (let i = 0; i < batchIds.length; i++) {
    const uid = batchIds[i], noticeId = noticeIds[i];
    if (!existingIds.has(noticeId)) writes.push(db.createWrite("notifications", noticeId, {
      userId: uid, title, desc: body, cat: "MATCH", color: "gold",
      matchId: job.id, read: false, createdAt: new Date(),
    }));
  }
  const nextOffset = offset + batchIds.length;
  const done = nextOffset >= ids.length;
  let queued = 0;
  if (done && ids.length) {
    const pushId = "ROOM-READY-PUSH-" + job.id;
    const push = await db.get("push_notifications", pushId);
    const pushData = {
      title, body, target: "USERS", userIds: ids, matchId: job.id,
      status: "PENDING", createdAt: new Date(), sourceEventId: pushId,
    };
    if (!push.exists) writes.push(db.createWrite("push_notifications", pushId, pushData));
    else if (push.data.status === "CANCELLED") writes.push(db.updateWrite("push_notifications", pushId, {
      ...pushData, cancelledAt: null,
    }, { merge: true }));
    queued = 1;
  }
  writes.push(db.updateWrite("room_ready_jobs", job.id, {
    notificationOffset: nextOffset,
    status: done ? "COMPLETED" : "PENDING",
    ...(done ? { completedAt: new Date(), recipientCount: ids.length } : {}),
    updatedAt: new Date(),
  }, { merge: true }));
  await db.commit(writes);
  return { scanned: 1, queued, notificationsCreated: writes.length - 1, done, recipientCount: ids.length };
}

export async function runScheduledBackendMaintenance(env) {
  if (!env.FIREBASE_PROJECT_ID || !env.FIREBASE_SERVICE_ACCOUNT) {
    throw new Error("Scheduled backend maintenance skipped: Worker Firebase configuration is missing.");
  }
  const db = dbFor(env), now = Date.now();
  const result = await runScheduledResultTimeBackfill(env).catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  const scheduleBackfill = await dispatchProtectedOperation(
    env, "/v1/adminBackfillMatchSchedules", { sub: "cloudflare-cron", admin: true }, {},
  ).catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  const matches = await processMatchStartJobs(db, now)
    .catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  const roomReady = await processRoomReady(db, now)
    .catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  const pushes = await dispatchPendingPushJobs(env, 20)
    .catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  return { resultTimeBackfill: result, scheduleBackfill, matches, roomReady, pushes };
}
