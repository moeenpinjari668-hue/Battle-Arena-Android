import { FirestoreRest } from "./firestore_rest.js";
import { serviceToken } from "./profile.js";
import { dispatchPendingPushJobs } from "./push_dispatch.js";
import { dispatchProtectedOperation, runScheduledResultTimeBackfill } from "./operations.js";

function dbFor(env) {
  return new FirestoreRest({ projectId: env.FIREBASE_PROJECT_ID, getAccessToken: () => serviceToken(env) });
}
function dateValue(value) {
  if (value instanceof Date && Number.isFinite(value.getTime())) return value;
  if (typeof value === "string" || typeof value === "number") {
    const date = new Date(value);
    if (Number.isFinite(date.getTime())) return date;
  }
  return null;
}
export async function processMatchStartJobs(db, now) {
  const page = await db.query("match_start_jobs", {
    where: { compositeFilter: { op: "AND", filters: [
      { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PENDING" } } },
      { fieldFilter: { field: { fieldPath: "notifyAt" }, op: "LESS_THAN_OR_EQUAL", value: { timestampValue: new Date(now).toISOString() } } },
    ] } },
    orderBy: [{ field: { fieldPath: "notifyAt" }, direction: "ASCENDING" }],
    limit: 20,
  });
  const summary = { scanned: page.length, started: 0, notices: 0, skipped: 0, resynced: 0, failed: 0 };
  for (const row of page) {
    const tx = await db.beginTransaction();
    try {
      const [match, currentJob] = await Promise.all([
        db.get("matches", row.id, tx), db.get("match_start_jobs", row.id, tx),
      ]);
      if (!currentJob.exists || currentJob.data.status !== "PENDING") {
        await db.rollback(tx);
        summary.skipped++;
        continue;
      }
      const status = String(match.data?.status || "").toUpperCase();
      const scheduled = match.exists ? dateValue(match.data.scheduledAt) : null;
      const queuedSchedule = dateValue(currentJob.data.scheduledAt);
      if (!match.exists || match.data.isDeleted === true || status !== "UPCOMING" || !scheduled || !queuedSchedule) {
        await db.commit([db.updateWrite("match_start_jobs", row.id, {
          status: "CANCELLED", cancelledAt: new Date(), skipReason: !match.exists ? "match-missing" : "not-upcoming",
        }, { merge: true })], tx);
        summary.skipped++;
        continue;
      }
      if (scheduled.getTime() !== queuedSchedule.getTime()) {
        const mode = String(match.data.mode || "").toLowerCase();
        const title = String(match.data.title || "").toLowerCase();
        const capacity = Number(match.data.totalSlots || 0);
        const lead = mode.includes("bermuda") || title.includes("bermuda") || capacity === 20 || capacity === 48 ? 10 : 5;
        await db.commit([db.updateWrite("match_start_jobs", row.id, {
          status: "PENDING", scheduledAt: scheduled,
          notifyAt: new Date(scheduled.getTime() - lead * 60000), updatedAt: new Date(),
        }, { merge: true })], tx);
        summary.resynced++;
        continue;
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
        if (push.exists && push.data.status === "PENDING" && !currentJob.data.noticeSentAt) {
          writes.push(db.updateWrite("push_notifications", startId, { status: "CANCELLED", cancelledAt: new Date() }, { merge: true }));
          if (notice.exists) writes.push(db.deleteWrite("notifications", startId));
        }
        await db.commit(writes, tx);
        summary.started++;
        continue;
      }
      const title = "⏳ MATCH STARTING SOON!";
      const body = String(match.data.title || row.id) + " starts soon. Mode: " + String(match.data.mode || "Tournament Match") + " • Map: " + String(match.data.map || "TBA") + ". Open Battle Arena and get ready!";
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
        status: "PENDING", notifyAt: scheduled, noticeSentAt: new Date(), updatedAt: new Date(),
      }, { merge: true }));
      await db.commit(writes, tx);
      summary.notices++;
    } catch (error) {
      await db.rollback(tx).catch(() => {});
      summary.failed++;
      console.error("[match-start-job] failed", row.id, String(error?.message || error).slice(0, 300));
    }
  }
  return summary;
}

export async function processRoomReady(db, now) {
  const page = await db.query("room_ready_jobs", {
    where: { compositeFilter: { op: "AND", filters: [
      { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "PENDING" } } },
      { fieldFilter: { field: { fieldPath: "scheduledAt" }, op: "LESS_THAN_OR_EQUAL", value: { timestampValue: new Date(now + 5 * 60000).toISOString() } } },
    ] } },
    orderBy: [{ field: { fieldPath: "scheduledAt" }, direction: "ASCENDING" }],
    limit: 5,
  });
  const summary = { scanned: page.length, queued: 0, notificationsCreated: 0, completed: 0, skipped: 0, failed: 0 };
  for (const job of page) {
    try {
      const match = await db.get("matches", job.id);
      const jobSchedule = dateValue(job.data.scheduledAt);
      const currentSchedule = match.exists ? dateValue(match.data.scheduledAt) : null;
      const matchStatus = String(match.data?.status || "").toUpperCase();
      if (!match.exists || match.data.isDeleted === true ||
          !["UPCOMING", "ONGOING"].includes(matchStatus) ||
          !jobSchedule || !currentSchedule || jobSchedule.getTime() !== currentSchedule.getTime()) {
        await db.commit([db.updateWrite("room_ready_jobs", job.id, {
          status: "COMPLETED", completedAt: new Date(), skipped: true,
          skipReason: !match.exists ? "match-missing" : match.data?.isDeleted === true ? "match-deleted" :
            !["UPCOMING", "ONGOING"].includes(matchStatus) ? "match-not-active" :
            !currentSchedule ? "schedule-missing" : "schedule-changed",
        }, { merge: true })]);
        summary.skipped++;
        continue;
      }
      const entries = await db.query("match_entries", {
        where: { fieldFilter: { field: { fieldPath: "matchId" }, op: "EQUAL", value: { stringValue: job.id } } },
        limit: 300,
      });
      const ids = [...new Set(entries.map((row) => row.data.userId)
        .filter((uid) => typeof uid === "string" && uid))].sort();
      const notified = new Set(Array.isArray(job.data.notifiedUserIds) ? job.data.notifiedUserIds : []);
      const remaining = ids.filter((uid) => !notified.has(uid));
      const batchIds = remaining.slice(0, 100);
      const noticeIds = batchIds.map((uid) => "ROOM-READY-" + job.id + "-" + uid);
      const [existingNotices, existingPushJobs] = await Promise.all([
        db.batchGet("notifications", noticeIds),
        db.batchGet("push_notifications", noticeIds),
      ]);
      const existingNoticeIds = new Set(existingNotices.filter((doc) => doc.exists).map((doc) => doc.id));
      const existingPushById = new Map(existingPushJobs.filter((doc) => doc.exists).map((doc) => [doc.id, doc]));
      const title = "🔐 ROOM DETAILS RELEASED";
      const body = "Room details for " + job.id + " are available. Open Battle Arena to view them securely.";
      const writes = [];
      let queued = 0;
      for (let i = 0; i < batchIds.length; i++) {
        const uid = batchIds[i], noticeId = noticeIds[i];
        if (!existingNoticeIds.has(noticeId)) writes.push(db.createWrite("notifications", noticeId, {
          userId: uid, title, desc: body, cat: "MATCH", color: "gold",
          matchId: job.id, read: false, createdAt: new Date(),
        }));
        const push = existingPushById.get(noticeId);
        const pushData = {
          title, body, target: "USERS", userIds: [uid], matchId: job.id,
          status: "PENDING", createdAt: new Date(), sourceEventId: noticeId,
        };
        if (!push) {
          writes.push(db.createWrite("push_notifications", noticeId, pushData));
          queued++;
        } else if (push.data.status === "CANCELLED") {
          writes.push(db.updateWrite("push_notifications", noticeId, {
            ...pushData, cancelledAt: null,
          }, { merge: true }));
          queued++;
        }
      }
      const notifiedUserIds = [...new Set([...notified, ...batchIds])];
      const done = remaining.length <= batchIds.length;
      writes.push(db.updateWrite("room_ready_jobs", job.id, {
        notifiedUserIds,
        status: done ? "COMPLETED" : "PENDING",
        ...(done ? { completedAt: new Date(), recipientCount: ids.length } : {}),
        updatedAt: new Date(),
      }, { merge: true }));
      await db.commit(writes);
      summary.queued += queued;
      summary.notificationsCreated += writes.length - 1;
      if (done) summary.completed++;
    } catch (error) {
      summary.failed++;
      console.error("[room-ready-job] failed", job.id, String(error?.message || error).slice(0, 300));
    }
  }
  return summary;
}

export async function runScheduledBackendMaintenance(env) {
  if (!env.FIREBASE_PROJECT_ID || !env.FIREBASE_SERVICE_ACCOUNT) {
    throw new Error("Scheduled backend maintenance skipped: Worker Firebase configuration is missing.");
  }
  const db = dbFor(env), now = Date.now();
  const scheduleBackfill = await dispatchProtectedOperation(
    env, "/v1/adminBackfillMatchSchedules", { sub: "cloudflare-cron", admin: true }, {},
  ).catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  const scheduleReady = scheduleBackfill.alreadyCompleted === true;
  const result = scheduleReady
    ? await runScheduledResultTimeBackfill(env).catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }))
    : { deferred: true, reason: "legacy schedule backfill is still running" };
  const leaderboard = await dispatchProtectedOperation(
    env, "/v1/adminBackfillLeaderboard", { sub: "cloudflare-cron", admin: true }, {},
  ).catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  const matches = await processMatchStartJobs(db, now)
    .catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  const roomReady = await processRoomReady(db, now)
    .catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  const pushes = await dispatchPendingPushJobs(env)
    .catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  return { resultTimeBackfill: result, scheduleBackfill, leaderboard, matches, roomReady, pushes };
}
