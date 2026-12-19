import { FirestoreRest } from "./firestore_rest.js";
import { serviceToken } from "./profile.js";
import { dispatchPendingPushJobs } from "./push_dispatch.js";
import { runScheduledResultTimeBackfill } from "./operations.js";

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
async function processUpcomingMatches(db, now) {
  const saved = await db.get("system_cursors", "match_schedule_cron");
  let cursor = saved.exists && saved.data.lastId && dateValue(saved.data.lastScheduledAt)
    ? { id: saved.data.lastId, data: { scheduledAt: dateValue(saved.data.lastScheduledAt) } } : null;
  let scanned = 0, started = 0, notices = 0, hasMore = false;
  for (let pageNo = 0; pageNo < 10; pageNo++) {
    const query = {
      where: { compositeFilter: { op: "AND", filters: [
        { fieldFilter: { field: { fieldPath: "status" }, op: "IN", value: { arrayValue: { values: [{ stringValue: "UPCOMING" }, { stringValue: "ONGOING" }] } } } },
        { fieldFilter: { field: { fieldPath: "scheduledAt" }, op: "LESS_THAN_OR_EQUAL", value: { timestampValue: new Date(now + 10 * 60000).toISOString() } } },
      ] } },
      orderBy: [
        { field: { fieldPath: "scheduledAt" }, direction: "ASCENDING" },
        { field: { fieldPath: "__name__" }, direction: "ASCENDING" },
      ],
      limit: 200,
    };
    if (cursor) query.startAt = { values: [
      { timestampValue: cursor.data.scheduledAt.toISOString() },
      { referenceValue: ref(db, "matches", cursor.id) },
    ], before: false };
    const page = await db.query("matches", query);
    if (!page.length) break;
    for (const row of page) {
      scanned++;
      const scheduled = dateValue(row.data.scheduledAt);
      if (!scheduled) continue;
      const ms = scheduled.getTime();
      if (ms <= now) {
        const tx = await db.beginTransaction();
        try {
          const current = await db.get("matches", row.id, tx);
          if (current.exists && ["UPCOMING", "ONGOING"].includes(String(current.data.status || "").toUpperCase())) {
            const currentStatus = String(current.data.status || "").toUpperCase();
            const currentSchedule = dateValue(current.data.scheduledAt);
            if (currentSchedule && currentSchedule.getTime() <= now) {
              if (currentStatus === "UPCOMING") {
                await db.commit([db.updateWrite("matches", row.id, {
                  status: "ONGOING", updatedAt: new Date(), statusUpdatedBy: "cloudflare-cron",
                }, { merge: true })], tx);
                started++;
              } else await db.rollback(tx);
              await cancelStartNotice(db, row.id, currentSchedule.getTime());
            } else await db.rollback(tx);
          } else await db.rollback(tx);
        } catch (error) {
          await db.rollback(tx).catch(() => {});
          throw error;
        }
      } else if (String(row.data.status || "").toUpperCase() === "UPCOMING" &&
          ms - now <= leadMinutes(row.data) * 60000) {
        await createStartNotice(db, row.id, row.data, ms);
        notices++;
      }
    }
    cursor = page[page.length - 1];
    if (page.length < 200) { cursor = null; break; }
    if (pageNo === 9) hasMore = true;
  }
  await db.commit([db.setWrite("system_cursors", "match_schedule_cron", cursor && hasMore
    ? { lastId: cursor.id, lastScheduledAt: cursor.data.scheduledAt, updatedAt: new Date() }
    : { lastId: "", lastScheduledAt: null, updatedAt: new Date() })]);
  return { scanned, started, notices, hasMore };
}
async function processRoomReady(db, now) {
  const saved = await db.get("system_cursors", "room_ready_cron");
  let cursor = saved.exists && saved.data.lastId ? saved.data.lastId : null;
  let scanned = 0, queued = 0, hasMore = false;
  for (let pageNo = 0; pageNo < 10; pageNo++) {
    const query = {
      orderBy: [{ field: { fieldPath: "__name__" }, direction: "ASCENDING" }], limit: 200,
    };
    if (cursor) query.startAt = { values: [{ referenceValue: ref(db, "match_secrets", cursor) }], before: false };
    const page = await db.query("match_secrets", query);
    if (!page.length) break;
    for (const secret of page) {
      scanned++;
      const match = await db.get("matches", secret.id);
      const scheduled = match.exists ? dateValue(match.data.scheduledAt) : null;
      if (!scheduled || scheduled.getTime() - now > 5 * 60000) continue;
      const entries = await db.query("match_entries", {
        where: { fieldFilter: { field: { fieldPath: "matchId" }, op: "EQUAL", value: { stringValue: secret.id } } },
        limit: 300,
      });
      const ids = [...new Set(entries.map((row) => row.data.userId).filter((uid) => typeof uid === "string" && uid))];
      for (const uid of ids) {
        const noticeId = "ROOM-READY-" + secret.id + "-" + uid;
        const title = "🔐 ROOM DETAILS RELEASED";
        const body = "Room details for " + secret.id + " are available. Open Battle Arena to view them securely.";
        const tx = await db.beginTransaction();
        try {
          const [notice, job] = await Promise.all([
            db.get("notifications", noticeId, tx),
            db.get("push_notifications", noticeId, tx),
          ]);
          const writes = [];
          if (!notice.exists) writes.push(db.createWrite("notifications", noticeId, {
            userId: uid, title, desc: body, cat: "MATCH", color: "gold",
            matchId: secret.id, read: false, createdAt: new Date(),
          }));
          if (!job.exists) writes.push(db.createWrite("push_notifications", noticeId, {
            title, body, target: "USERS", userIds: [uid], matchId: secret.id,
            status: "PENDING", createdAt: new Date(), sourceEventId: noticeId,
          }));
          if (writes.length) {
            await db.commit(writes, tx);
            queued++;
          } else await db.rollback(tx);
        } catch (error) {
          await db.rollback(tx).catch(() => {});
          if (error.status !== 409 && error.status !== 400) throw error;
        }
      }
    }
    cursor = page[page.length - 1].id;
    if (page.length < 200) { cursor = null; break; }
    if (pageNo === 9) hasMore = true;
  }
  await db.commit([db.setWrite("system_cursors", "room_ready_cron", {
    lastId: cursor && hasMore ? cursor : "", updatedAt: new Date(),
  })]);
  return { scanned, queued, hasMore };
}

export async function runScheduledBackendMaintenance(env) {
  if (!env.FIREBASE_PROJECT_ID || !env.FIREBASE_SERVICE_ACCOUNT) {
    throw new Error("Scheduled backend maintenance skipped: Worker Firebase configuration is missing.");
  }
  const db = dbFor(env), now = Date.now();
  const result = await runScheduledResultTimeBackfill(env).catch((error) => ({ failed: String(error?.message || error).slice(0, 300) }));
  const matches = await processUpcomingMatches(db, now);
  const roomReady = await processRoomReady(db, now);
  const pushes = await dispatchPendingPushJobs(env, 20);
  return { resultTimeBackfill: result, matches, roomReady, pushes };
}
