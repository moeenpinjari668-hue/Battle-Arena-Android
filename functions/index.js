'use strict';

const crypto = require('node:crypto');
const { validateAmount, calculateWalletDebit, validateWalletDebitBreakdown, normalizeUtr, hashUtr, rateWindowState } = require('./domain');
const admin = require('firebase-admin');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { onDocumentWritten, onDocumentCreated } = require('firebase-functions/v2/firestore');

admin.initializeApp();
const db = admin.firestore();
const FV = admin.firestore.FieldValue;
const TS = admin.firestore.Timestamp;
const REGION = 'asia-south1';

function requireAuth(request) {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in.');
  return request.auth.uid;
}
function requireAdmin(request) {
  const uid = requireAuth(request);
  if (request.auth.token.admin !== true) throw new HttpsError('permission-denied', 'Admin permission required.');
  return uid;
}
function text(value, field, max = 120, optional = false) {
  if (optional && (value === undefined || value === null || value === '')) return '';
  if (typeof value !== 'string' || !value.trim() || value.trim().length > max) {
    throw new HttpsError('invalid-argument', `Invalid ${field}.`);
  }
  return value.trim();
}
function opId(value) {
  const id = text(value, 'operationId', 100);
  if (!/^[A-Za-z0-9_-]+$/.test(id)) throw new HttpsError('invalid-argument', 'Invalid operationId.');
  return id;
}
function amount(value, field = 'amount') {
  try { return validateAmount(value, field); } catch (e) { throw new HttpsError('invalid-argument', e.message); }
}
function serverTime() { return FV.serverTimestamp(); }
function hash(value) { return crypto.createHash('sha256').update(String(value)).digest('hex'); }
function activePlayer(user) {
  if (!user || user.isBlocked === true || user.role === 'admin') {
    throw new HttpsError('permission-denied', 'This account cannot perform player transactions.');
  }
}
function walletTotals(user) {
  return amount(user.depositBalance || 0, 'depositBalance')
    + amount(user.winningBalance || 0, 'winningBalance')
    + amount(user.systemBalance || 0, 'systemBalance');
}
function debitWallet(user, fee) {
  try { return calculateWalletDebit(user, fee); } catch (e) { throw new HttpsError('failed-precondition', e.message); }
}

function safeSlug(value) {
  return String(value || 'PLAYER').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 16) || 'PLAYER';
}
function rateWindow(snapshot, limit, label) {
  const now = Date.now();
  const old = snapshot.exists ? snapshot.data() : {};
  const legacyStart = old.windowStart && typeof old.windowStart.toMillis === 'function' ? old.windowStart.toMillis() : 0;
  const priorState = Array.isArray(old.timestampsMs)
    ? { timestampsMs: old.timestampsMs }
    : { windowStartMs: legacyStart, count: old.count || 0 };
  try {
    const state = rateWindowState(priorState, now, limit);
    return { timestampsMs: state.timestampsMs, count: state.count, updatedAt: serverTime() };
  } catch (_) {
    throw new HttpsError('resource-exhausted', `Maximum ${limit} ${label} requests per rolling 24-hour window.`);
  }
}

// Creates a private player profile and unique referral-code index. Referral bonus,
// passbook and notification are part of the same transaction and can only be granted once.

function pushJobRef(id) {
  return db.collection('push_notifications').doc(String(id).replace(/[^A-Za-z0-9_-]/g, '_').slice(0, 180));
}
function allNotificationRef(id) {
  return db.collection('notifications').doc(String(id).replace(/[^A-Za-z0-9_-]/g, '_').slice(0, 180));
}
async function queueGlobalNotice(id, title, body, matchId = '') {
  const safeId = String(id).replace(/[^A-Za-z0-9_-]/g, '_').slice(0, 180);
  await db.runTransaction(async (tx) => {
    const noticeRef = allNotificationRef(safeId);
    const jobRef = pushJobRef(safeId);
    const [noticeSnap, jobSnap] = await Promise.all([tx.get(noticeRef), tx.get(jobRef)]);
    if (!noticeSnap.exists) tx.create(noticeRef, {
      userId: 'ALL', title, desc: body, cat: 'MATCH', color: 'cyan',
      matchId: matchId || null, read: false, createdAt: serverTime(),
    });
    if (!jobSnap.exists) tx.create(jobRef, {
      title, body, target: 'ALL', userIds: [], matchId: matchId || null,
      status: 'PENDING', createdAt: serverTime(), sourceEventId: safeId,
    });
  });
}
async function queuePrivateNotice(id, userId, title, body, matchId = '') {
  const safeId = String(id).replace(/[^A-Za-z0-9_-]/g, '_').slice(0, 180);
  await db.runTransaction(async (tx) => {
    const noticeRef = allNotificationRef(safeId);
    const jobRef = pushJobRef(safeId);
    const [noticeSnap, jobSnap] = await Promise.all([tx.get(noticeRef), tx.get(jobRef)]);
    if (!noticeSnap.exists) tx.create(noticeRef, {
      userId, title, desc: body, cat: 'MATCH', color: 'gold',
      matchId: matchId || null, read: false, createdAt: serverTime(),
    });
    if (!jobSnap.exists) tx.create(jobRef, {
      title, body, target: 'USERS', userIds: [userId], matchId: matchId || null,
      status: 'PENDING', createdAt: serverTime(), sourceEventId: safeId,
    });
  });
}
async function queuePrivatePush(id, userId, title, body, matchId = '') {
  const jobRef = pushJobRef(id);
  await db.runTransaction(async (tx) => {
    const existing = await tx.get(jobRef);
    if (existing.exists) return;
    tx.create(jobRef, {
      title, body, target: 'USERS', userIds: [userId], matchId: matchId || null,
      status: 'PENDING', createdAt: serverTime(), sourceEventId: String(id),
    });
  });
}
function parseLegacyMatchSchedule(matchTime, createdAt) {
  const value = String(matchTime || '').trim();
  const time = /(\d{1,2})[:.](\d{2})\s*([ap]m)?/i.exec(value);
  if (!time) return null;
  let hour = Number(time[1]);
  const minute = Number(time[2]);
  const period = String(time[3] || '').toUpperCase();
  if (period === 'PM' && hour !== 12) hour += 12;
  if (period === 'AM' && hour === 12) hour = 0;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;

  const explicit = /(20\d{2})[-/](\d{1,2})[-/](\d{1,2})/.exec(value);
  let year, month, day;
  if (explicit) {
    year = Number(explicit[1]); month = Number(explicit[2]); day = Number(explicit[3]);
  } else {
    const base = createdAt && typeof createdAt.toDate === 'function' ? createdAt.toDate() : new Date();
    const parts = new Intl.DateTimeFormat('en-CA', {
      timeZone: 'Asia/Kolkata', year: 'numeric', month: '2-digit', day: '2-digit',
    }).formatToParts(base);
    const part = (type) => Number(parts.find((p) => p.type === type)?.value || 0);
    year = part('year'); month = part('month'); day = part('day');
    const lower = value.toLowerCase();
    let daysToAdd = lower.includes('tomorrow') ? 1 : 0;
    if (!lower.includes('today') && !lower.includes('tonight') && !lower.includes('tomorrow')) {
      const weekdays = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];
      const target = weekdays.findIndex((name) => lower.includes(name));
      if (target >= 0) {
        const baseWeekday = new Date(Date.UTC(year, month - 1, day)).getUTCDay();
        daysToAdd = (target - baseWeekday + 7) % 7;
        if (daysToAdd === 0) {
          const baseDate = new Date(Date.UTC(year, month - 1, day, hour, minute));
          const baseTime = createdAt && typeof createdAt.toMillis === 'function' ? createdAt.toMillis() : Date.now();
          if (baseDate.getTime() - 330 * 60000 < baseTime) daysToAdd = 7;
        }
      }
    }
    const next = new Date(Date.UTC(year, month - 1, day + daysToAdd));
    year = next.getUTCFullYear(); month = next.getUTCMonth() + 1; day = next.getUTCDate();
  }
  if (!year || month < 1 || month > 12 || day < 1 || day > 31) return null;
  // Convert India wall-clock time to UTC milliseconds.
  return TS.fromMillis(Date.UTC(year, month - 1, day, hour, minute) - 330 * 60000);
}

async function cancelPendingPushJob(id) {
  const ref = pushJobRef(id);
  const noticeRef = allNotificationRef(id);
  await db.runTransaction(async (tx) => {
    const [snap, noticeSnap] = await Promise.all([tx.get(ref), tx.get(noticeRef)]);
    if (snap.exists && snap.data().status === 'PENDING') {
      tx.update(ref, { status: 'CANCELLED', cancelledAt: serverTime() });
      if (noticeSnap.exists) tx.delete(noticeRef);
    }
  });
}
async function participantIds(matchId) {
  const snap = await db.collection('match_entries').where('matchId', '==', matchId).limit(300).get();
  return [...new Set(snap.docs.map((doc) => doc.data().userId).filter(Boolean))];
}
async function deliverPushJob(event) {
  const snap = event.data;
  if (!snap) return;
  const ref = snap.ref;
  let job;
  await db.runTransaction(async (tx) => {
    const fresh = await tx.get(ref);
    if (!fresh.exists || fresh.data().status !== 'PENDING') return;
    job = fresh.data();
    tx.update(ref, { status: 'PROCESSING', processingAt: serverTime(), attempts: Number(job.attempts || 0) + 1 });
  });
  if (!job) return;

  try {
    let userDocs = [];
    if (job.target === 'ALL') {
      const users = await db.collection('users').where('fcmToken', '!=', '').get();
      userDocs = users.docs;
    } else {
      let ids = [...new Set(Array.isArray(job.userIds) ? job.userIds.filter((v) => typeof v === 'string' && v) : [])];
      if (typeof job.matchId === 'string' && job.matchId.trim()) {
        const joined = new Set(await participantIds(job.matchId));
        ids = ids.filter((uid) => joined.has(uid));
      }
      for (let i = 0; i < ids.length; i += 100) {
        const refs = ids.slice(i, i + 100).map((uid) => db.collection('users').doc(uid));
        if (refs.length) userDocs.push(...await db.getAll(...refs));
      }
    }
    const tokenOwners = new Map();
    for (const userDoc of userDocs) {
      if (!userDoc.exists) continue;
      const token = String(userDoc.data().fcmToken || '').trim();
      if (token) tokenOwners.set(token, userDoc.ref);
    }
    const tokens = [...tokenOwners.keys()];
    if (!tokens.length) {
      await ref.update({ status: 'NO_TOKENS', sentAt: serverTime(), sentCount: 0 });
      return;
    }

    let sentCount = 0;
    let failureCount = 0;
    const invalidRefs = [];
    for (let i = 0; i < tokens.length; i += 500) {
      const chunk = tokens.slice(i, i + 500);
      const result = await admin.messaging().sendEachForMulticast({
        tokens: chunk,
        notification: { title: String(job.title || 'Battle Arena'), body: String(job.body || '') },
        data: { matchId: String(job.matchId || ''), type: 'BATTLE_ARENA' },
        android: { priority: 'high', notification: { channelId: 'high_importance_channel' } },
      });
      result.responses.forEach((response, index) => {
        if (response.success) sentCount += 1;
        else {
          failureCount += 1;
          const code = response.error?.code || '';
          if (code.includes('registration-token-not-registered') || code.includes('invalid-registration-token')) {
            const owner = tokenOwners.get(chunk[index]);
            if (owner) invalidRefs.push(owner);
          }
        }
      });
    }
    await Promise.all(invalidRefs.map((owner) => owner.update({
      fcmToken: FV.delete(), fcmTokenUpdatedAt: serverTime(),
    }).catch(() => {})));
    await ref.update({
      status: failureCount === 0 ? 'SENT' : 'PARTIAL',
      sentCount, failureCount, sentAt: serverTime(),
    });
  } catch (error) {
    // Do not auto-retry an ambiguous FCM send: it may have reached some
    // devices before the network failed, and retrying could duplicate alerts.
    await ref.update({
      status: 'FAILED',
      error: String(error?.message || error).slice(0, 500),
      failedAt: serverTime(),
    }).catch(() => {});
    throw error;
  }
}

exports.dispatchPushNotification = onDocumentCreated({
  document: 'push_notifications/{jobId}', region: REGION, retry: true,
}, deliverPushJob);

exports.onMatchCreated = onDocumentCreated({
  document: 'matches/{matchId}', region: REGION, retry: true,
}, async (event) => {
  const match = event.data?.data();
  if (!match || String(match.status || '').toUpperCase() !== 'UPCOMING') return;
  const id = event.params.matchId;
  const title = String(match.title || 'New Match');
  const body = `⚔️ ${title}\n🎮 ${match.mode || 'Tournament Match'}\n🗺️ ${match.map || 'Map TBA'}\n🆔 MATCH #${id}\n\n💀 REGISTRATION IS NOW OPEN!\n\n⚡ Join now and secure your slot before registration closes.\n\n🦅 BATTLE ARENA — ENTER THE BATTLE!`;
  await queueGlobalNotice(`MATCH-NEW-${id}`, '🔥 NEW MATCH AVAILABLE!', body, id);
  const scheduled = match.scheduledAt?.toMillis?.();
  if (scheduled) {
    const mode = String(match.mode || '').toLowerCase();
    const titleLower = title.toLowerCase();
    const capacity = Number(match.totalSlots || 0);
    const leadMinutes = mode.includes('bermuda') || titleLower.includes('bermuda') || capacity === 20 || capacity === 48 ? 10 : 5;
    if (scheduled - Date.now() <= leadMinutes * 60000) {
      await queueGlobalNotice(`MATCH-START-${id}-${scheduled}`, '⏳ MATCH STARTING SOON!',
        `${title} starts soon. Mode: ${match.mode || 'Tournament Match'} • Map: ${match.map || 'TBA'}. Open Battle Arena and get ready!`, id);
    }
  }
});

exports.onMatchUpdated = onDocumentWritten({
  document: 'matches/{matchId}', region: REGION, retry: true,
}, async (event) => {
  if (!event.data?.before?.exists || !event.data?.after?.exists) return;
  const before = event.data.before.data();
  const after = event.data.after.data();
  const id = event.params.matchId;
  const oldStatus = String(before.status || '').toUpperCase();
  const newStatus = String(after.status || '').toUpperCase();

  if (newStatus === 'CANCELLED' && oldStatus !== 'CANCELLED') {
    const cancelledSchedule = before.scheduledAt?.toMillis?.()
      || parseLegacyMatchSchedule(before.matchTime, before.createdAt)?.toMillis?.() || 0;
    if (cancelledSchedule) await cancelPendingPushJob(`MATCH-START-${id}-${cancelledSchedule}`);
    await queueGlobalNotice(`MATCH-CANCELLED-${id}`, '❌ MATCH CANCELLED',
      `Match ${after.title || id} has been cancelled. Joined players will receive their refund details privately.`, id);
    const ids = await participantIds(id);
    for (const uid of ids) {
      await queuePrivatePush(`MATCH-CANCELLED-PUSH-${id}-${uid}`, uid, '❌ MATCH CANCELLED — REFUND UPDATE',
        `Match ${after.title || id} was cancelled. Check your wallet history for the entry fee refund.`, id);
    }
    return;
  }

  const oldSchedule = before.scheduledAt?.toMillis?.()
    || parseLegacyMatchSchedule(before.matchTime, before.createdAt)?.toMillis?.() || 0;
  const newSchedule = after.scheduledAt?.toMillis?.()
    || parseLegacyMatchSchedule(after.matchTime, after.createdAt)?.toMillis?.() || 0;
  if (oldStatus === 'UPCOMING' && newStatus !== 'UPCOMING' && oldSchedule) {
    await cancelPendingPushJob(`MATCH-START-${id}-${oldSchedule}`);
  }
  if (oldSchedule && newSchedule && oldSchedule !== newSchedule && newStatus === 'UPCOMING') {
    await cancelPendingPushJob(`MATCH-START-${id}-${oldSchedule}`);
    const when = new Date(newSchedule).toLocaleString('en-IN', { timeZone: 'Asia/Kolkata' });
    await queueGlobalNotice(`MATCH-RESCHEDULED-${id}-${newSchedule}`, '📢 MATCH RESCHEDULED',
      `${after.title || id} has a new match time: ${when}. Please check the app for details.`, id);
    const joinedIds = await participantIds(id);
    for (const uid of joinedIds) {
      await queuePrivatePush(`MATCH-RESCHEDULED-PUSH-${id}-${newSchedule}-${uid}`, uid,
        '📢 YOUR MATCH HAS BEEN RESCHEDULED',
        `${after.title || id} has a new match time: ${when}. Please check Battle Arena for the updated schedule.`, id);
    }
    const mode = String(after.mode || '').toLowerCase();
    const title = String(after.title || '').toLowerCase();
    const capacity = Number(after.totalSlots || 0);
    const leadMinutes = mode.includes('bermuda') || title.includes('bermuda') || capacity === 20 || capacity === 48 ? 10 : 5;
    if (newSchedule - Date.now() <= leadMinutes * 60000) {
      await queueGlobalNotice(`MATCH-START-${id}-${newSchedule}`, '⏳ MATCH STARTING SOON!',
        `${after.title || id} starts soon. Mode: ${after.mode || 'Tournament Match'} • Map: ${after.map || 'TBA'}. Open Battle Arena and get ready!`, id);
    }
  }

  if (newStatus !== 'UPCOMING' || oldStatus === 'CANCELLED' || newStatus === 'CANCELLED') return;
  const capacity = Number(after.totalSlots || 0);
  const oldFilled = Number(before.filledSlots || 0);
  const newFilled = Number(after.filledSlots || 0);
  if (newFilled <= oldFilled || capacity <= 0) return;
  const remainingBefore = Math.max(0, capacity - oldFilled);
  const remainingNow = Math.max(0, capacity - newFilled);
  let thresholds = [];
  if (capacity === 48) thresholds = [40, 25, 12, 5, 2, 1];
  else if (capacity === 20) thresholds = [15, 10, 5, 2, 1];
  else if (capacity === 10) thresholds = [7, 5, 3, 2, 1];
  else if (capacity === 2) thresholds = [1];
  for (const threshold of thresholds) {
    if (remainingBefore > threshold && remainingNow <= threshold) {
      await queueGlobalNotice(`MATCH-SLOTS-${id}-${threshold}`, '⚠️ SLOTS RUNNING OUT',
        `Only ${remainingNow} slot(s) left in ${after.title || id}. Join before registration closes!`, id);
    }
  }
});

exports.onMatchSecretsWritten = onDocumentWritten({
  document: 'match_secrets/{matchId}', region: REGION, retry: true,
}, async (event) => {
  if (!event.data?.after?.exists) return;
  const id = event.params.matchId;
  const matchSnap = await db.collection('matches').doc(id).get();
  const scheduled = matchSnap.data()?.scheduledAt?.toMillis?.();
  // Admin may configure credentials early; notify only when the app's
  // five-minute room-access window has opened.
  if (!scheduled || scheduled - Date.now() > 5 * 60000) return;
  const ids = await participantIds(id);
  for (const uid of ids) {
    await queuePrivateNotice(`ROOM-READY-${id}-${uid}`, uid, '🔐 ROOM DETAILS RELEASED',
      `Room details for ${id} are available. Open Battle Arena to view them securely.`, id);
  }
});

exports.ensureProfile = onCall({ region: REGION }, async (request) => {
  const uid = requireAuth(request);
  const authUser = await admin.auth().getUser(uid);
  const name = text(request.data?.name || authUser.displayName || authUser.email?.split('@')[0] || 'WARRIOR', 'name', 80);
  const phone = typeof request.data?.phone === 'string' ? request.data.phone.trim().slice(0, 24) : 'Not Provided';
  const requestedReferral = typeof request.data?.referralCode === 'string' ? request.data.referralCode.trim().toUpperCase() : '';
  const referralCode = /^[A-Z0-9-]{3,40}$/.test(requestedReferral) ? requestedReferral : '';
  const phoneDigits = phone.replace(/\D/g, '');
  const phoneIsValid = phone === 'Not Provided' || (phoneDigits.length >= 10 && phoneDigits.length <= 15);
  const profileRef = db.collection('users').doc(uid);
  let result = { created: false, referralApplied: false };
  await db.runTransaction(async (tx) => {
    const existing = await tx.get(profileRef);
    if (existing.exists) {
      const patch = {};
      if (authUser.customClaims?.admin === true && (existing.data().role !== 'admin' || existing.data().isAdmin !== true)) { patch.role = 'admin'; patch.isAdmin = true; }
      if (!existing.data().createdAt && authUser.metadata?.creationTime) patch.createdAt = TS.fromDate(new Date(authUser.metadata.creationTime));
      if (Object.keys(patch).length) tx.update(profileRef, patch);
      return;
    }
    if (!phoneIsValid) throw new HttpsError('invalid-argument', 'Mobile number is invalid.');
    const ownCode = `${safeSlug(name)}-${uid.slice(0, 6).toUpperCase()}`;
    const ownCodeRef = db.collection('referral_codes').doc(ownCode);
    const codeSnap = referralCode && referralCode !== ownCode ? await tx.get(db.collection('referral_codes').doc(referralCode)) : null;
    let referrerSnap = null;
    let referrerRef = null;
    let referralClaimRef = null;
    if (codeSnap?.exists && codeSnap.data().uid && codeSnap.data().uid !== uid) {
      referrerRef = db.collection('users').doc(codeSnap.data().uid);
      referrerSnap = await tx.get(referrerRef);
      referralClaimRef = db.collection('referral_claims').doc(uid);
    }
    const ownCodeSnap = await tx.get(ownCodeRef);
    if (ownCodeSnap.exists && ownCodeSnap.data().uid !== uid) throw new HttpsError('already-exists', 'Referral code collision. Retry registration.');
    const phoneRef = phoneIsValid && phone && phone !== 'Not Provided'
      ? db.collection('phone_claims').doc(hash(phoneDigits))
      : null;
    const phoneSnap = phoneRef ? await tx.get(phoneRef) : null;
    if (phoneSnap?.exists && phoneSnap.data().uid !== uid) throw new HttpsError('already-exists', 'This mobile number is already registered.');
    tx.create(profileRef, {
      uid, name, username: name.toUpperCase(), email: authUser.email || '', phone,
      myReferralCode: ownCode, depositBalance: 0, winningBalance: 0, totalWonCoins: 0,
      totalDeposited: 0, totalWithdrawn: 0,
      systemBalance: 0, totalBalance: 0, totalMatches: 0, totalMatchesPlayed: 0, totalWins: 0, totalKills: 0,
      joinedMatches: [], role: authUser.customClaims?.admin === true ? 'admin' : 'player', isAdmin: authUser.customClaims?.admin === true, isBlocked: false,
      hasSeenTutorial: false, lastBonusDate: '', createdAt: serverTime()
    });
    tx.create(ownCodeRef, { uid, createdAt: serverTime() });
    if (phoneRef && !phoneSnap.exists) tx.create(phoneRef, { uid, createdAt: serverTime() });
    if (referrerSnap?.exists && referrerSnap.data().isBlocked !== true && referrerSnap.data().role !== 'admin' && referrerSnap.data().isAdmin !== true && referralClaimRef) {
      const referrer = referrerSnap.data();
      tx.update(referrerRef, {
        winningBalance: amount(referrer.winningBalance || 0) + 5,
        totalBalance: walletTotals(referrer) + 5
      });
      tx.create(referralClaimRef, { referredUid: uid, referrerUid: referrerRef.id, code: referralCode, bonus: 5, createdAt: serverTime() });
      tx.create(db.collection('passbook').doc(`REF-${uid}`), {
        userId: referrerRef.id, type: 'REFERRAL_BONUS', amount: 5,
        title: `Referral Bonus from ${name}`, operationId: `REF-${uid}`, createdAt: serverTime()
      });
      tx.create(db.collection('notifications').doc(`REF-${uid}`), {
        userId: referrerRef.id, title: 'Referral Bonus! 🎁',
        desc: `You earned 5 Coins because ${name} joined using your code.`, cat: 'WALLET', createdAt: serverTime()
      });
      result.referralApplied = true;
    }
    result.created = true;
  });
  return { ok: true, ...result };
});

exports.joinMatch = onCall({ region: REGION }, async (request) => {
  const uid = requireAuth(request);
  if (request.auth.token.admin === true) throw new HttpsError('permission-denied', 'Admin accounts cannot join as players.');
  const matchId = text(request.data?.matchId, 'matchId', 120);
  const ign = text(request.data?.ign, 'IGN', 80);
  const gameUid = text(request.data?.gameUid, 'game UID', 40);
  const position = text(request.data?.position || `SLOT ${request.data?.slot}`, 'position', 40);
  const slot = Number(request.data?.slot);
  const operation = opId(request.data?.operationId);
  if (!Number.isInteger(slot) || slot < 1 || slot > 100) throw new HttpsError('invalid-argument', 'Invalid slot.');
  const userRef = db.collection('users').doc(uid);
  const matchRef = db.collection('matches').doc(matchId);
  const opRef = db.collection('wallet_operations').doc(operation);
  const slotRef = db.collection('match_entries').doc(`${matchId}__slot_${slot}`);
  const userEntryRef = db.collection('match_entries').doc(`${matchId}__user_${uid}`);
  const passRef = db.collection('passbook').doc(operation);
  const playerKey = hash(`${matchId}|${uid}`);
  const rosterRef = db.collection('match_roster').doc(`${matchId}__${playerKey}`);
  await db.runTransaction(async (tx) => {
    const [opSnap, userSnap, matchSnap, slotSnap, userEntrySnap, legacySnap] = await Promise.all([
      tx.get(opRef), tx.get(userRef), tx.get(matchRef), tx.get(slotRef), tx.get(userEntryRef),
      tx.get(db.collection('match_entries').where('matchId', '==', matchId).limit(300))
    ]);
    if (opSnap.exists) return;
    if (!userSnap.exists || !matchSnap.exists) throw new HttpsError('not-found', 'Player profile or match not found.');
    const user = userSnap.data(); activePlayer(user);
    const match = matchSnap.data();
    if (String(match.status || '').toUpperCase() !== 'UPCOMING' || match.isDeleted === true) throw new HttpsError('failed-precondition', 'Match is closed for joining.');
    if (!(match.scheduledAt instanceof TS) || match.scheduledAt.toMillis() <= Date.now()) throw new HttpsError('failed-precondition', 'Match schedule is missing or has already started.');
    const capacity = Number(match.totalSlots || 0);
    const fee = amount(match.entryFee || 0, 'entryFee');
    if (!Number.isInteger(capacity) || capacity < 1 || slot > capacity) throw new HttpsError('invalid-argument', 'Slot is outside match capacity.');
    if (slotSnap.exists || userEntrySnap.exists) throw new HttpsError('already-exists', 'Slot or player already joined.');
    const legacyUsers = new Set(); const legacySlots = new Set();
    for (const d of legacySnap.docs) {
      const row = d.data();
      if (row.userId) legacyUsers.add(row.userId);
      if (Number.isInteger(Number(row.slot))) legacySlots.add(Number(row.slot));
    }
    if (legacyUsers.has(uid)) throw new HttpsError('already-exists', 'You have already joined this match.');
    if (legacySlots.has(slot)) throw new HttpsError('already-exists', 'This slot is already occupied.');
    const filled = Math.max(Number(match.filledSlots || 0), legacySlots.size);
    if (filled >= capacity) throw new HttpsError('failed-precondition', 'All match slots are full.');
    const debit = debitWallet(user, fee);
    const entry = {
      matchId, userId: uid, userEmail: user.email || '', ign, gameUid, slot,
      position, joinedAt: serverTime(), result: 'PENDING', kills: 0,
      rank: 0, prizeWon: 0, walletDebit: debit.breakdown, operationId: operation
    };
    tx.update(userRef, {
      depositBalance: debit.deposit, winningBalance: debit.winning, systemBalance: debit.system,
      totalBalance: debit.deposit + debit.winning + debit.system,
      totalMatches: Number(user.totalMatches || 0) + 1,
      joinedMatches: FV.arrayUnion(matchId)
    });
    tx.create(slotRef, entry);
    tx.create(userEntryRef, entry);
    tx.create(passRef, { userId: uid, type: 'MATCH_ENTRY', amount: fee, title: `Entry Fee: ${match.title || matchId}`, operationId: operation, createdAt: serverTime() });
    tx.create(rosterRef, { matchId, playerKey, displayName: String(user.username || user.name || 'Player').slice(0, 80), ign, slot, position, result: 'PENDING', kills: 0, rank: 0, prizeWon: 0 });
    tx.update(matchRef, { filledSlots: filled + 1 });
    tx.create(opRef, { userId: uid, type: 'MATCH_JOIN', status: 'COMPLETED', amount: fee, result: { ok: true, matchId, slot }, createdAt: serverTime() });
  });
  return { ok: true, matchId, slot };
});

exports.submitDeposit = onCall({ region: REGION, maxInstances: 10 }, async (request) => {
  const uid = requireAuth(request);
  if (request.auth.token.admin === true) throw new HttpsError('permission-denied', 'Admin accounts cannot submit player deposits.');
  const operation = opId(request.data?.operationId);
  const value = amount(request.data?.amount);
  let utr;
  try { utr = normalizeUtr(request.data?.utr); } catch (e) { throw new HttpsError('invalid-argument', e.message); }
  const screenshotBase64 = text(request.data?.screenshotBase64, 'screenshot', 800000);
  const screenshotName = text(request.data?.screenshotName || 'Payment_Proof.jpg', 'screenshotName', 100);
  if (value < 11 || value > 1000 || utr.length < 10 || !/^[A-Z0-9-]+$/.test(utr)) throw new HttpsError('invalid-argument', 'Deposit amount or UTR is invalid.');
  const requestedMethodId = request.data?.paymentMethodId == null || request.data.paymentMethodId === ''
    ? 'legacy_default' : text(request.data.paymentMethodId, 'paymentMethodId', 80);
  const paymentMethodRef = requestedMethodId === 'legacy_default'
    ? null : db.collection('deposit_payment_methods').doc(requestedMethodId);
  const userRef = db.collection('users').doc(uid);
  const requestRef = db.collection('deposit_requests').doc(operation);
  const mirrorRef = db.collection('deposits').doc(operation);
  const opRef = db.collection('wallet_operations').doc(operation);
  const utrRef = db.collection('utr_claims').doc(hashUtr(utr));
  const limitRef = db.collection('deposit_rate_limits').doc(uid);
  await db.runTransaction(async (tx) => {
    const [userSnap, opSnap, utrSnap, limitSnap, methodSnap] = await Promise.all([
      tx.get(userRef), tx.get(opRef), tx.get(utrRef), tx.get(limitRef),
      paymentMethodRef ? tx.get(paymentMethodRef) : Promise.resolve(null),
    ]);
    if (opSnap.exists) return;
    if (!userSnap.exists) throw new HttpsError('failed-precondition', 'Player profile is missing.');
    activePlayer(userSnap.data());
    if (utrSnap.exists) throw new HttpsError('already-exists', 'This UTR has already been used.');
    const limit = rateWindow(limitSnap, 8, 'deposit');
    const user = userSnap.data();
    let paymentMethod;
    if (requestedMethodId === 'legacy_default') {
      // Keep old APK compatibility; never trust a client-supplied payee for legacy requests.
      paymentMethod = { id: 'legacy_default', name: 'Legacy UPI', type: 'UPI', upiId: '9763151620@ybl' };
    } else {
      if (!methodSnap?.exists || methodSnap.data().active !== true) {
        throw new HttpsError('failed-precondition', 'Selected payment method is no longer available. Refresh and try again.');
      }
      const method = methodSnap.data();
      paymentMethod = {
        id: requestedMethodId, name: String(method.name || 'UPI').slice(0, 60), type: 'UPI',
        upiId: text(method.upiId, 'configured UPI ID', 120).toLowerCase(),
        bankName: String(method.bankName || ''), accountName: String(method.accountName || ''),
        accountNumber: String(method.accountNumber || ''), ifsc: String(method.ifsc || ''),
      };
    }
    const payload = { userId: uid, userName: user.name || 'Warrior', userPhone: user.phone || '', userEmail: user.email || '', amount: value, utr, screenshotBase64, hasScreenshot: true, screenshotName, paymentMethodId: paymentMethod.id, paymentMethodSnapshot: paymentMethod, status: 'PENDING', timestamp: serverTime(), createdAt: serverTime(), operationId: operation };
    tx.create(requestRef, payload);
    tx.create(mirrorRef, { userId: uid, userEmail: user.email || '', amount: value, utr, paymentMethodId: paymentMethod.id, paymentMethodSnapshot: paymentMethod, status: 'PENDING', createdAt: serverTime(), operationId: operation });
    tx.create(utrRef, { userId: uid, requestId: operation, createdAt: serverTime() });
    tx.set(limitRef, limit);
    tx.create(opRef, { userId: uid, type: 'DEPOSIT_REQUEST', status: 'PENDING', amount: value, createdAt: serverTime() });
  });
  return { ok: true, requestId: operation };
});

exports.submitWithdrawal = onCall({ region: REGION }, async (request) => {
  const uid = requireAuth(request);
  if (request.auth.token.admin === true) throw new HttpsError('permission-denied', 'Admin accounts cannot submit player withdrawals.');
  const operation = opId(request.data?.operationId);
  const value = amount(request.data?.amount);
  const upiId = text(request.data?.upiId, 'UPI ID', 120);
  if (value < 11 || value > 1000) throw new HttpsError('invalid-argument', 'Withdrawal amount must be between 11 and 1,000.');
  const userRef = db.collection('users').doc(uid);
  const requestRef = db.collection('withdrawals').doc(operation);
  const passRef = db.collection('passbook').doc(operation);
  const opRef = db.collection('wallet_operations').doc(operation);
  const limitRef = db.collection('withdrawal_rate_limits').doc(uid);
  const fingerprint = hash(`${uid}|WITHDRAWAL|${value}|${upiId.toUpperCase()}|${Math.floor(Date.now() / 120000)}`);
  const dedupRef = db.collection('operation_dedup').doc(fingerprint);
  let resolvedRequestId = operation;
  await db.runTransaction(async (tx) => {
    const [userSnap, opSnap, limitSnap, dedupSnap] = await Promise.all([tx.get(userRef), tx.get(opRef), tx.get(limitRef), tx.get(dedupRef)]);
    if (dedupSnap.exists) { resolvedRequestId = dedupSnap.data().requestId || operation; return; }
    if (opSnap.exists) return;
    if (!userSnap.exists) throw new HttpsError('failed-precondition', 'Player profile is missing.');
    const user = userSnap.data(); activePlayer(user);
    const limit = rateWindow(limitSnap, 5, 'withdrawal');
    const winning = amount(user.winningBalance || 0, 'winningBalance');
    if (winning < value) throw new HttpsError('failed-precondition', 'Insufficient winning balance.');
    tx.update(userRef, { winningBalance: winning - value, totalBalance: walletTotals(user) - value });
    tx.create(requestRef, { userId: uid, userEmail: user.email || '', amount: value, upiId, status: 'PENDING', createdAt: serverTime(), operationId: operation });
    tx.create(passRef, { userId: uid, type: 'WITHDRAWAL_REQUEST', amount: value, title: `Payout Request to ${upiId}`, operationId: operation, createdAt: serverTime() });
    tx.set(limitRef, limit);
    tx.create(opRef, { userId: uid, type: 'WITHDRAWAL_REQUEST', status: 'PENDING', amount: value, createdAt: serverTime() });
    tx.create(dedupRef, { userId: uid, requestId: operation, createdAt: serverTime(), expireAt: TS.fromMillis(Date.now() + 86400000) });
  });
  return { ok: true, requestId: resolvedRequestId };
});

exports.adminSavePaymentMethod = onCall({ region: REGION }, async (request) => {
  const adminUid = requireAdmin(request);
  const requestedId = String(request.data?.id || '').trim();
  const id = requestedId || `pm_${crypto.randomBytes(10).toString('hex')}`;
  if (!/^[A-Za-z0-9_-]{1,80}$/.test(id)) throw new HttpsError('invalid-argument', 'Invalid payment method ID.');
  const name = text(request.data?.name, 'payment method name', 60);
  const upiId = text(request.data?.upiId, 'UPI ID', 120).toLowerCase();
  if (!/^[a-z0-9._-]{2,80}@[a-z0-9.-]{2,40}$/.test(upiId)) throw new HttpsError('invalid-argument', 'Invalid UPI ID.');
  const active = request.data?.active;
  const isPrimary = request.data?.isPrimary;
  if (typeof active !== 'boolean' || typeof isPrimary !== 'boolean') {
    throw new HttpsError('invalid-argument', 'Payment method active and primary flags are required.');
  }
  const optionalText = (value, field, max) => value == null || value === '' ? '' : text(value, field, max);
  const payload = {
    id, name, type: 'UPI', upiId,
    bankName: optionalText(request.data?.bankName, 'bank name', 80),
    accountName: optionalText(request.data?.accountName, 'account name', 80),
    accountNumber: optionalText(request.data?.accountNumber, 'account number', 40),
    ifsc: optionalText(request.data?.ifsc, 'IFSC', 20).toUpperCase(),
    active, isPrimary: active && isPrimary, updatedAt: serverTime(), updatedBy: adminUid,
  };
  const collection = db.collection('deposit_payment_methods');
  const ref = collection.doc(id);
  await db.runTransaction(async (tx) => {
    const [current, all] = await Promise.all([tx.get(ref), tx.get(collection)]);
    if (payload.isPrimary) {
      for (const doc of all.docs) {
        if (doc.id !== id && doc.data().isPrimary === true) {
          tx.update(doc.ref, { isPrimary: false, updatedAt: serverTime(), updatedBy: adminUid });
        }
      }
    }
    tx.set(ref, {
      ...payload,
      createdAt: current.exists ? (current.data().createdAt || serverTime()) : serverTime(),
    }, { merge: true });
  });
  return { ok: true, id };
});

exports.adminDeactivatePaymentMethod = onCall({ region: REGION }, async (request) => {
  const adminUid = requireAdmin(request);
  const id = text(request.data?.id, 'payment method ID', 80);
  const ref = db.collection('deposit_payment_methods').doc(id);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError('not-found', 'Payment method not found.');
    tx.update(ref, { active: false, isPrimary: false, updatedAt: serverTime(), updatedBy: adminUid });
  });
  return { ok: true };
});

exports.adminPublishAnnouncement = onCall({ region: REGION }, async (request) => {
  const adminUid = requireAdmin(request);
  const title = text(request.data?.title, 'title', 70);
  const body = text(request.data?.body, 'body', 500);
  const operationId = opId(request.data?.operationId);
  const id = `ANNOUNCEMENT-${operationId}`;
  const noticeRef = allNotificationRef(id);
  const jobRef = pushJobRef(id);
  await db.runTransaction(async (tx) => {
    const [noticeSnap, jobSnap] = await Promise.all([tx.get(noticeRef), tx.get(jobRef)]);
    if (!noticeSnap.exists) tx.create(noticeRef, {
      userId: 'ALL', title, desc: body, cat: 'SYSTEM', color: 'cyan',
      read: false, createdAt: serverTime(), createdBy: adminUid,
    });
    if (!jobSnap.exists) tx.create(jobRef, {
      title, body, target: 'ALL', userIds: [], matchId: null,
      status: 'PENDING', createdAt: serverTime(), createdBy: adminUid,
      sourceEventId: id, category: 'SYSTEM',
    });
  });
  return { ok: true, announcementId: id };
});

exports.adminNotifyMatchPlayers = onCall({ region: REGION }, async (request) => {
  const adminUid = requireAdmin(request);
  const matchId = text(request.data?.matchId, 'matchId', 120);
  const title = text(request.data?.title, 'title', 70);
  const body = text(request.data?.body, 'body', 500);
  const operationId = opId(request.data?.operationId);
  const matchRef = db.collection('matches').doc(matchId);
  const entriesQuery = db.collection('match_entries').where('matchId', '==', matchId).limit(201);
  let recipientCount = 0;
  await db.runTransaction(async (tx) => {
    const [matchSnap, entriesSnap] = await Promise.all([tx.get(matchRef), tx.get(entriesQuery)]);
    if (!matchSnap.exists) throw new HttpsError('not-found', 'Match not found.');
    if (String(matchSnap.data().status || '').toUpperCase() === 'CANCELLED') {
      throw new HttpsError('failed-precondition', 'Cannot notify players of a cancelled match.');
    }
    const matchTitle = String(matchSnap.data().title || matchId);
    const completeBody = `${body}\n\nMatch: ${matchTitle}\nOpen the match details in Battle Arena to view room details when unlocked.`;
    const userIds = [...new Set(entriesSnap.docs.map((doc) => doc.data().userId).filter((uid) => typeof uid === 'string' && uid))];
    if (!userIds.length) throw new HttpsError('failed-precondition', 'No joined players were found for this match.');
    if (userIds.length > 200) throw new HttpsError('resource-exhausted', 'This match has too many recipients for one announcement.');
    recipientCount = userIds.length;
    const refs = userIds.map((uid) => {
      const id = `ADMIN-MATCH-${operationId}-${uid}`;
      return {
        uid, id,
        noticeRef: allNotificationRef(id),
        jobRef: pushJobRef(id),
      };
    });
    const existing = await Promise.all(refs.flatMap((item) => [tx.get(item.noticeRef), tx.get(item.jobRef)]));
    for (let index = 0; index < refs.length; index += 1) {
      const item = refs[index];
      if (!existing[index * 2].exists) tx.create(item.noticeRef, {
        userId: item.uid, title, desc: completeBody, cat: 'MATCH', color: 'gold',
        matchId, read: false, createdAt: serverTime(), createdBy: adminUid,
      });
      if (!existing[index * 2 + 1].exists) tx.create(item.jobRef, {
        title, body: completeBody, target: 'USERS', userIds: [item.uid], matchId,
        status: 'PENDING', createdAt: serverTime(), createdBy: adminUid,
        sourceEventId: item.id,
      });
    }
  });
  return { ok: true, recipientCount };
});

exports.adminReviewDeposit = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const requestId = text(request.data?.requestId, 'requestId', 120);
  const decision = text(request.data?.decision, 'decision', 20).toUpperCase();
  const reason = String(request.data?.reason || '').trim().slice(0, 500);
  if (!['APPROVE', 'REJECT'].includes(decision)) throw new HttpsError('invalid-argument', 'Invalid deposit decision.');
  const reqRef = db.collection('deposit_requests').doc(requestId);
  const mirrorRef = db.collection('deposits').doc(requestId);
  const opRef = db.collection('wallet_operations').doc(`DEP-REVIEW-${requestId}`);
  await db.runTransaction(async (tx) => {
    const [reqSnap, opSnap] = await Promise.all([tx.get(reqRef), tx.get(opRef)]);
    if (!reqSnap.exists) throw new HttpsError('not-found', 'Deposit request not found.');
    if (opSnap.exists) return;
    const req = reqSnap.data();
    if (req.status !== 'PENDING') throw new HttpsError('failed-precondition', 'Deposit is no longer pending.');
    const userRef = db.collection('users').doc(req.userId);
    const userSnap = await tx.get(userRef);
    if (!userSnap.exists) throw new HttpsError('not-found', 'Player profile not found.');
    const value = amount(req.amount);
    let depositTitle;
    let depositBody;
    if (decision === 'APPROVE') {
      const user = userSnap.data();
      tx.update(userRef, {
        depositBalance: amount(user.depositBalance || 0) + value,
        totalBalance: walletTotals(user) + value,
        totalDeposited: amount(user.totalDeposited || 0) + value,
      });
      tx.create(db.collection('passbook').doc(`DEP-${requestId}`), { userId: req.userId, type: 'DEPOSIT', amount: value, title: 'Deposit Approved', operationId: `DEP-${requestId}`, createdAt: serverTime() });
      depositTitle = 'Deposit Approved';
      depositBody = `${value} Coins have been added to your Battle Arena wallet.`;
    } else {
      depositTitle = 'Deposit Rejected';
      depositBody = reason
        ? `Your deposit of ${value} Coins was rejected. Reason: ${reason}`
        : `Your deposit of ${value} Coins was rejected. Please contact support if you need help.`;
    }
    tx.create(db.collection('notifications').doc(`DEP-${requestId}`), { userId: req.userId, title: depositTitle, desc: depositBody, cat: 'WALLET', createdAt: serverTime() });
    tx.create(pushJobRef(`DEP-${requestId}`), { userIds: [req.userId], target: 'USERS', title: depositTitle, body: depositBody, status: 'PENDING', createdAt: serverTime() });
    const status = decision === 'APPROVE' ? 'APPROVED' : 'REJECTED';
    tx.update(reqRef, { status, reviewedAt: serverTime(), reviewReason: reason, rejectReason: decision === 'REJECT' ? reason : '' });
    tx.set(mirrorRef, { status, reviewedAt: serverTime(), reviewReason: reason, rejectReason: decision === 'REJECT' ? reason : '' }, { merge: true });
    tx.create(opRef, { userId: req.userId, type: `DEPOSIT_${decision}`, amount: req.amount, createdAt: serverTime() });
  });
  return { ok: true };
});

exports.adminReviewWithdrawal = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const requestId = text(request.data?.requestId, 'requestId', 120);
  const decision = text(request.data?.decision, 'decision', 20).toUpperCase();
  const reason = String(request.data?.reason || '').trim().slice(0, 500);
  const transactionReference = String(request.data?.transactionReference || '').trim().slice(0, 120);
  if (!['APPROVE', 'REJECT'].includes(decision)) throw new HttpsError('invalid-argument', 'Invalid withdrawal decision.');
  if (decision === 'APPROVE' && !transactionReference) throw new HttpsError('invalid-argument', 'Payout transaction reference is required.');
  const reqRef = db.collection('withdrawals').doc(requestId);
  const opRef = db.collection('wallet_operations').doc(`WDR-REVIEW-${requestId}`);
  await db.runTransaction(async (tx) => {
    const [reqSnap, opSnap] = await Promise.all([tx.get(reqRef), tx.get(opRef)]);
    if (!reqSnap.exists) throw new HttpsError('not-found', 'Withdrawal request not found.');
    if (opSnap.exists) return;
    const req = reqSnap.data();
    if (req.status !== 'PENDING') throw new HttpsError('failed-precondition', 'Withdrawal is no longer pending.');
    const userRef = db.collection('users').doc(req.userId);
    const userSnap = await tx.get(userRef);
    if (!userSnap.exists) throw new HttpsError('not-found', 'Player profile not found.');
    const value = amount(req.amount);
    const user = userSnap.data();
    if (decision === 'REJECT') {
      tx.update(userRef, { winningBalance: amount(user.winningBalance || 0) + value, totalBalance: walletTotals(user) + value });
      tx.create(db.collection('passbook').doc(`WDR-REFUND-${requestId}`), { userId: req.userId, type: 'WITHDRAWAL_REFUND', amount: value, title: 'Withdrawal Rejected - Refund', operationId: `WDR-REFUND-${requestId}`, createdAt: serverTime() });
    } else {
      tx.update(userRef, { totalWithdrawn: amount(user.totalWithdrawn || 0) + value });
    }
    tx.update(reqRef, {
      status: decision === 'APPROVE' ? 'COMPLETED' : 'REJECTED',
      reviewedAt: serverTime(),
      reviewReason: reason,
      rejectReason: decision === 'REJECT' ? reason : '',
      transactionReference: decision === 'APPROVE' ? transactionReference : '',
    });
    const withdrawalTitle = decision === 'APPROVE' ? 'Withdrawal Completed 💸' : 'Withdrawal Rejected';
    const withdrawalBody = decision === 'APPROVE' ? `Your withdrawal of ${value} Coins has been processed.` : `Your withdrawal was rejected and ${value} Coins refunded. ${reason}`;
    tx.create(db.collection('notifications').doc(`WDR-${requestId}`), { userId: req.userId, title: withdrawalTitle, desc: withdrawalBody, cat: 'WALLET', createdAt: serverTime() });
    tx.create(pushJobRef(`WDR-${requestId}`), { userIds: [req.userId], target: 'USERS', title: withdrawalTitle, body: withdrawalBody, status: 'PENDING', createdAt: serverTime() });
    tx.create(opRef, { userId: req.userId, type: `WITHDRAWAL_${decision}`, amount: value, createdAt: serverTime() });
  });
  return { ok: true };
});

exports.getMatchSecret = onCall({ region: REGION }, async (request) => {
  const uid = requireAuth(request);
  const matchId = text(request.data?.matchId, 'matchId', 120);
  if (request.auth.token.admin === true) throw new HttpsError('permission-denied', 'Admin accounts do not join player matches.');
  const userSnap = await db.collection('users').doc(uid).get();
  if (!userSnap.exists) throw new HttpsError('failed-precondition', 'Player profile is missing.');
  activePlayer(userSnap.data());
  const [matchSnap, entrySnap, legacyEntries, secretSnap] = await Promise.all([
    db.collection('matches').doc(matchId).get(),
    db.collection('match_entries').doc(`${matchId}__user_${uid}`).get(),
    db.collection('match_entries').where('matchId', '==', matchId).where('userId', '==', uid).limit(1).get(),
    db.collection('match_secrets').doc(matchId).get()
  ]);
  const hasEntry = (entrySnap.exists && entrySnap.data().userId === uid) || !legacyEntries.empty;
  if (!matchSnap.exists || !hasEntry) throw new HttpsError('permission-denied', 'You have not joined this match.');
  const match = matchSnap.data();
  if (!['UPCOMING', 'ONGOING'].includes(String(match.status || '').toUpperCase()) || match.isDeleted === true) throw new HttpsError('failed-precondition', 'Room details are not available for this match.');
  if (!(match.scheduledAt instanceof TS)) throw new HttpsError('failed-precondition', 'Match schedule is not configured.');
  const now = Date.now(); const start = match.scheduledAt.toMillis();
  if (now < start - 5 * 60 * 1000 || now > start + 5 * 60 * 1000) throw new HttpsError('permission-denied', 'Room details are available only from 5 minutes before until 5 minutes after match start.');
  if (!secretSnap.exists) throw new HttpsError('not-found', 'Room details have not been published yet.');
  return { roomId: secretSnap.data().roomId, roomPassword: secretSnap.data().roomPassword };
});

exports.adminGetMatchSecret = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const matchId = text(request.data?.matchId, 'matchId', 120);
  const matchSnap = await db.collection('matches').doc(matchId).get();
  if (!matchSnap.exists) throw new HttpsError('not-found', 'Match not found.');
  const secretSnap = await db.collection('match_secrets').doc(matchId).get();
  if (!secretSnap.exists) return { roomId: '', roomPassword: '', configured: false };
  return {
    roomId: String(secretSnap.data().roomId || ''),
    roomPassword: String(secretSnap.data().roomPassword || ''),
    configured: true,
  };
});

exports.adminSaveMatchSecrets = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const matchId = text(request.data?.matchId, 'matchId', 120);
  const roomId = text(request.data?.roomId, 'roomId', 100);
  const roomPassword = text(request.data?.roomPassword, 'roomPassword', 100);
  const matchRef = db.collection('matches').doc(matchId);
  const secretRef = db.collection('match_secrets').doc(matchId);
  await db.runTransaction(async (tx) => {
    const matchSnap = await tx.get(matchRef);
    if (!matchSnap.exists) throw new HttpsError('not-found', 'Match not found.');
    tx.set(secretRef, { matchId, roomId, roomPassword, updatedAt: serverTime(), updatedBy: request.auth.uid }, { merge: true });
  });
  return { ok: true };
});

exports.adminCancelMatch = onCall({ region: REGION, timeoutSeconds: 540 }, async (request) => {
  requireAdmin(request);
  const matchId = text(request.data?.matchId, 'matchId', 120);
  const reason = text(request.data?.reason, 'reason', 500);
  const matchRef = db.collection('matches').doc(matchId);

  // First close the match. joinMatch reads and updates this same document in its
  // transaction, so a concurrent join either commits before this transition and
  // is included below, or observes CANCELLING and is rejected.
  let alreadyCancelled = false;
  await db.runTransaction(async (tx) => {
    const matchSnap = await tx.get(matchRef);
    if (!matchSnap.exists) throw new HttpsError('not-found', 'Match not found.');
    const status = String(matchSnap.data().status || '').toUpperCase();
    if (status === 'CANCELLED') { alreadyCancelled = true; return; }
    if (status === 'RESULTED') throw new HttpsError('failed-precondition', 'A resulted match cannot be cancelled.');
    if (status !== 'CANCELLING') {
      tx.update(matchRef, {
        status: 'CANCELLING',
        cancelReason: reason,
        cancellationStartedAt: serverTime(),
      });
    }
  });
  if (alreadyCancelled) return { ok: true, refundedParticipants: 0, alreadyCancelled: true };

  const entries = [];
  let cursor = null;
  const pageSize = 300;
  while (true) {
    let query = db.collection('match_entries')
      .where('matchId', '==', matchId)
      .orderBy(admin.firestore.FieldPath.documentId())
      .limit(pageSize);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    entries.push(...page.docs);
    if (page.size < pageSize) break;
    cursor = page.docs[page.docs.length - 1];
  }

  // Validate the entire participant set before issuing any refunds. A legacy
  // entry without an auditable debit blocks cancellation rather than guessing.
  const participants = new Map();
  for (const doc of entries) {
    const row = doc.data();
    if (!row.userId) throw new HttpsError('failed-precondition', `Entry ${doc.id} has no userId; reconcile this match before cancellation.`);
    let debit;
    try { debit = validateWalletDebitBreakdown(row.walletDebit); }
    catch (_) { throw new HttpsError('failed-precondition', `Legacy entry ${doc.id} has no valid walletDebit breakdown. Reconcile this match before cancellation.`); }
    if (!participants.has(row.userId)) participants.set(row.userId, { entryId: doc.id, debit });
    else {
      // Multiple entries for one player must not cause multiple refunds.
      const prior = participants.get(row.userId).debit;
      if (prior.total !== debit.total || prior.system !== debit.system || prior.deposit !== debit.deposit || prior.winning !== debit.winning) {
        throw new HttpsError('failed-precondition', `Player ${row.userId} has conflicting entry debit records; reconcile before cancellation.`);
      }
    }
  }

  // Refund each participant in its own idempotent transaction. This avoids the
  // 500-write transaction ceiling and permits safe retries after partial work.
  for (const [uid, participant] of participants) {
    const userRef = db.collection('users').doc(uid);
    const refundRef = db.collection('refund_operations').doc(`${matchId}-${uid}`);
    const passbookRef = db.collection('passbook').doc(`CANCEL-${matchId}-${uid}`);
    const notificationRef = db.collection('notifications').doc(`CANCEL-${matchId}-${uid}`);
    await db.runTransaction(async (tx) => {
      const [userSnap, refundSnap] = await Promise.all([tx.get(userRef), tx.get(refundRef)]);
      if (refundSnap.exists) return;
      if (!userSnap.exists) throw new HttpsError('not-found', `Player ${uid} not found.`);
      const user = userSnap.data();
      const d = participant.debit;
      const system = amount(user.systemBalance || 0, 'systemBalance') + d.system;
      const deposit = amount(user.depositBalance || 0, 'depositBalance') + d.deposit;
      const winning = amount(user.winningBalance || 0, 'winningBalance') + d.winning;
      const value = d.total;
      tx.update(userRef, {
        systemBalance: system,
        depositBalance: deposit,
        winningBalance: winning,
        totalBalance: system + deposit + winning,
      });
      tx.create(refundRef, { matchId, userId: uid, amount: value, sourceEntryId: participant.entryId, createdAt: serverTime() });
      tx.create(passbookRef, {
        userId: uid, type: 'MATCH_CANCELLED', amount: value,
        title: 'Match Cancelled - Entry Fee Refunded', reason,
        operationId: `CANCEL-${matchId}-${uid}`, createdAt: serverTime(),
      });
      tx.create(notificationRef, {
        userId: uid, title: 'Match Cancelled',
        desc: `Match ${matchId} cancelled. ${value} Coins refunded.`, createdAt: serverTime(),
      });
    });
  }

  await db.runTransaction(async (tx) => {
    const matchSnap = await tx.get(matchRef);
    if (!matchSnap.exists) throw new HttpsError('not-found', 'Match not found.');
    if (String(matchSnap.data().status || '').toUpperCase() === 'CANCELLED') return;
    if (String(matchSnap.data().status || '').toUpperCase() !== 'CANCELLING') {
      throw new HttpsError('failed-precondition', 'Match cancellation state changed unexpectedly.');
    }
    tx.update(matchRef, { status: 'CANCELLED', cancelReason: reason, cancelledAt: serverTime() });
  });
  return { ok: true, refundedParticipants: participants.size };
});

exports.adminBackfillLeaderboard = onCall({ region: REGION, timeoutSeconds: 540 }, async (request) => {
  requireAdmin(request);
  let cursor = null;
  let scanned = 0;
  let written = 0;
  let removed = 0;
  for (let pageNumber = 0; pageNumber < 25; pageNumber += 1) {
    let query = db.collection('users').orderBy('__name__').limit(400);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    if (page.empty) break;
    const batch = db.batch();
    for (const doc of page.docs) {
      scanned += 1;
      const user = doc.data();
      const projectionRef = db.collection('leaderboard').doc(hash(doc.id));
      if (user.isAdmin === true || user.role === 'admin' || user.isBlocked === true) {
        batch.delete(projectionRef);
        removed += 1;
      } else {
        batch.set(projectionRef, {
          displayName: String(user.username || user.name || 'Player').slice(0, 80),
          totalKills: Number(user.totalKills || 0),
          totalWonCoins: Number(user.totalWonCoins || 0),
          updatedAt: serverTime(),
        });
        written += 1;
      }
    }
    await batch.commit();
    cursor = page.docs[page.docs.length - 1];
    if (page.size < 400) break;
  }
  return { ok: true, scanned, written, removed };
});

exports.adminBackfillPrizeAnalytics = onCall({ region: REGION, timeoutSeconds: 540 }, async (request) => {
  requireAdmin(request);
  const markerRef = db.collection('settings').doc('prize_analytics_backfill_v1');
  const analyticsRef = db.collection('settings').doc('battle_arena_analytics');
  const lock = await db.runTransaction(async (tx) => {
    const [markerSnap, analyticsSnap] = await Promise.all([tx.get(markerRef), tx.get(analyticsRef)]);
    const marker = markerSnap.data() || {};
    if (marker.status === 'COMPLETED') return { skip: true, completed: true };
    if (marker.status === 'RUNNING' && marker.startedAt?.toMillis?.() > Date.now() - 10 * 60000) {
      return { skip: true, running: true };
    }
    const startedAt = TS.now();
    const baseTracked = amount(analyticsSnap.data()?.totalPrizeDistributed || 0);
    tx.set(markerRef, { status: 'RUNNING', startedAt, baseTracked }, { merge: true });
    return { skip: false, startedAt, baseTracked };
  });
  if (lock.skip) return { ok: true, alreadyCompleted: !!lock.completed, alreadyRunning: !!lock.running };

  let cursor = null;
  let scanned = 0;
  let historicalTotal = 0;
  try {
    for (let pageNumber = 0; pageNumber < 50; pageNumber += 1) {
      let query = db.collection('passbook')
        .where('type', '==', 'MATCH_WON')
        .where('createdAt', '<', lock.startedAt)
        .orderBy('createdAt', 'asc')
        .limit(400);
      if (cursor) query = query.startAfter(cursor);
      const page = await query.get();
      if (page.empty) break;
      for (const doc of page.docs) {
        scanned += 1;
        historicalTotal += amount(doc.data().amount || 0);
      }
      cursor = page.docs[page.docs.length - 1];
      if (page.size < 400) break;
    }
    const legacyPrizeDistributed = Math.max(0, historicalTotal - Number(lock.baseTracked || 0));
    await analyticsRef.set({
      legacyPrizeDistributed,
      legacyPrizeBackfilledAt: serverTime(),
    }, { merge: true });
    await markerRef.set({
      status: 'COMPLETED', scanned, historicalTotal, legacyPrizeDistributed,
      completedAt: serverTime(),
    }, { merge: true });
    return { ok: true, scanned, legacyPrizeDistributed };
  } catch (error) {
    await markerRef.set({ status: 'FAILED', error: String(error?.message || error).slice(0, 500) }, { merge: true }).catch(() => {});
    throw error;
  }
});

exports.markNotificationRead = onCall({ region: REGION }, async (request) => {
  const uid = requireAuth(request);
  const notificationId = text(request.data?.notificationId, 'notificationId', 180);
  const [profileSnap, notificationSnap] = await Promise.all([
    db.collection('users').doc(uid).get(),
    db.collection('notifications').doc(notificationId).get(),
  ]);
  if (!profileSnap.exists || !notificationSnap.exists) throw new HttpsError('not-found', 'Notification not found.');
  const notification = notificationSnap.data();
  if (notification.userId !== uid && notification.userId !== 'ALL') {
    throw new HttpsError('permission-denied', 'This notification does not belong to your account.');
  }
  if (notification.userId === 'ALL') {
    const createdAt = notification.createdAt;
    const joinedAt = profileSnap.data().createdAt;
    if (!createdAt || !joinedAt || createdAt.toMillis() < joinedAt.toMillis()) {
      throw new HttpsError('permission-denied', 'This announcement is not available to your account.');
    }
  }
  const readRef = db.collection('notification_reads').doc(hash(`${uid}|${notificationId}`));
  await readRef.set({ userId: uid, notificationId, readAt: serverTime() }, { merge: true });
  return { ok: true };
});

exports.adminBackfillMatchSchedules = onCall({ region: REGION, timeoutSeconds: 540 }, async (request) => {
  requireAdmin(request);
  const markerRef = db.collection('settings').doc('match_schedule_backfill_v1');
  const marker = await markerRef.get();
  if (marker.exists && marker.data().completed === true) return { ok: true, updated: 0, alreadyCompleted: true };

  let cursor = null;
  let scanned = 0;
  let updated = 0;
  for (let pageNumber = 0; pageNumber < 25; pageNumber += 1) {
    let query = db.collection('matches').where('status', 'in', ['RESULTED', 'CANCELLED']).limit(400);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    if (page.empty) break;
    const batch = db.batch();
    let pageUpdates = 0;
    for (const doc of page.docs) {
      scanned += 1;
      const data = doc.data();
      if (data.scheduledAt && typeof data.scheduledAt.toMillis === 'function') continue;
      const schedule = parseLegacyMatchSchedule(data.matchTime, data.createdAt) || data.createdAt || data.resultPublishedAt;
      if (schedule && typeof schedule.toMillis === 'function') {
        batch.update(doc.ref, { scheduledAt: schedule, scheduleBackfilledAt: serverTime() });
        pageUpdates += 1;
      }
    }
    if (pageUpdates > 0) await batch.commit();
    updated += pageUpdates;
    cursor = page.docs[page.docs.length - 1];
    if (page.size < 400) break;
  }
  await markerRef.set({ completed: true, scanned, updated, completedAt: serverTime() }, { merge: true });
  return { ok: true, scanned, updated };
});

exports.adminSettleMatch = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const matchId = text(request.data?.matchId, 'matchId', 120);
  const note = String(request.data?.resultNote || '').trim().slice(0, 500);
  if (!Array.isArray(request.data?.results) || request.data.results.length > 100) throw new HttpsError('invalid-argument', 'Invalid results payload.');
  const results = new Map();
  for (const row of request.data.results) {
    const uid = text(row?.userId, 'result userId', 128);
    const kills = Number(row?.kills); const rank = Number(row?.rank); const prize = amount(row?.prize, 'prize');
    if (!Number.isInteger(kills) || kills < 0 || kills > 1000 || !Number.isInteger(rank) || rank < 0 || rank > 1000) throw new HttpsError('invalid-argument', 'Invalid kills/rank.');
    if (results.has(uid)) throw new HttpsError('invalid-argument', 'Duplicate player in results.');
    results.set(uid, { kills, rank, prize });
  }
  const matchRef = db.collection('matches').doc(matchId);
  const settlementRef = db.collection('result_settlements').doc(matchId);
  const analyticsRef = db.collection('settings').doc('battle_arena_analytics');
  const query = db.collection('match_entries').where('matchId', '==', matchId).limit(300);
  await db.runTransaction(async (tx) => {
    const [matchSnap, settledSnap, entriesSnap, analyticsSnap] = await Promise.all([
      tx.get(matchRef), tx.get(settlementRef), tx.get(query), tx.get(analyticsRef),
    ]);
    if (!matchSnap.exists) throw new HttpsError('not-found', 'Match not found.');
    if (settledSnap.exists) return;
    if (String(matchSnap.data().status || '').toUpperCase() === 'RESULTED') throw new HttpsError('failed-precondition', 'This is a legacy RESULTED match without a settlement marker; reconcile before retrying.');
    const matchStatus = String(matchSnap.data().status || '').toUpperCase();
    if (matchStatus === 'CANCELLED' || matchStatus === 'CANCELLING') throw new HttpsError('failed-precondition', 'Cancelled or cancelling match cannot be settled.');
    const entriesByUid = new Map();
    for (const doc of entriesSnap.docs) {
      const uid = doc.data().userId;
      if (!uid) continue;
      if (!entriesByUid.has(uid)) entriesByUid.set(uid, []);
      entriesByUid.get(uid).push(doc);
    }
    if (entriesByUid.size > 80) throw new HttpsError('resource-exhausted', 'This match has too many participants for a single atomic settlement.');
    if (entriesByUid.size !== results.size) throw new HttpsError('invalid-argument', 'Provide exactly one result for every joined player.');
    for (const uid of entriesByUid.keys()) if (!results.has(uid)) throw new HttpsError('invalid-argument', `Missing result for ${uid}.`);
    const userStates = new Map();
    for (const uid of entriesByUid.keys()) {
      const ref = db.collection('users').doc(uid);
      userStates.set(uid, { ref, snap: await tx.get(ref) });
    }
    const title = String(matchSnap.data().title || matchId);
    for (const [uid, docs] of entriesByUid) {
      const row = results.get(uid); const state = userStates.get(uid);
      if (!state.snap.exists) throw new HttpsError('not-found', `Player ${uid} not found.`);
      const user = state.snap.data();
      tx.update(state.ref, {
        winningBalance: amount(user.winningBalance || 0) + row.prize,
        totalBalance: walletTotals(user) + row.prize,
        totalWonCoins: amount(user.totalWonCoins || 0) + row.prize,
        totalKills: Number(user.totalKills || 0) + row.kills,
        totalMatchesPlayed: Number(user.totalMatchesPlayed ?? user.totalMatches ?? 0) + 1,
        totalWins: Number(user.totalWins || 0) + (row.prize > 0 ? 1 : 0)
      });
      for (const doc of docs) tx.update(doc.ref, { kills: row.kills, prizeWon: row.prize, result: row.prize > 0 ? 'WIN' : 'LOSS', rank: row.rank, resultPublishedAt: serverTime() });
      tx.set(db.collection('match_roster').doc(`${matchId}__${hash(`${matchId}|${uid}`)}`), {
        matchId, playerKey: hash(`${matchId}|${uid}`), displayName: String(user.username || user.name || 'Player').slice(0, 80),
        ign: String(docs[0].data().ign || 'Player').slice(0, 80), slot: Number(docs[0].data().slot || 0),
        position: String(docs[0].data().position || ''), kills: row.kills, prizeWon: row.prize,
        result: row.prize > 0 ? 'WIN' : 'LOSS', rank: row.rank
      }, { merge: true });
      if (row.prize > 0) {
        tx.create(db.collection('passbook').doc(`WIN-${matchId}-${uid}`), { userId: uid, type: 'MATCH_WON', amount: row.prize, title: `Prize Won: ${title}`, operationId: `WIN-${matchId}-${uid}`, createdAt: serverTime() });
        const resultTitle = '🏆 CONGRATULATIONS, CHAMPION!';
        const resultBody = `You secured Rank #${row.rank} in ${title}. Prize credited: ${row.prize} Coins. Your victory has been recorded in Battle Arena. 🦅`;
        tx.create(db.collection('notifications').doc(`RESULT-${matchId}-${uid}`), { userId: uid, title: resultTitle, desc: resultBody, cat: 'RESULT', color: 'green', createdAt: serverTime() });
        tx.create(pushJobRef(`RESULT-${matchId}-${uid}`), { userIds: [uid], target: 'USERS', title: resultTitle, body: resultBody, matchId, status: 'PENDING', createdAt: serverTime() });
      }
    }
    tx.update(matchRef, {
      status: 'RESULTED',
      resultTime: new Date().toISOString(),
      resultPublishedAt: serverTime(),
      resultNote: note,
      updatedAt: serverTime(),
    });
    const prizeDistributed = [...results.values()].reduce((sum, row) => sum + row.prize, 0);
    tx.set(analyticsRef, {
      totalPrizeDistributed: amount(analyticsSnap.data()?.totalPrizeDistributed || 0) + prizeDistributed,
      totalSettledMatches: Number(analyticsSnap.data()?.totalSettledMatches || 0) + 1,
      updatedAt: serverTime(),
    }, { merge: true });
    tx.create(settlementRef, { matchId, status: 'SETTLED', resultCount: results.size, settledAt: serverTime(), settledBy: request.auth.uid });
  });
  return { ok: true };
});

exports.adminSetUserBlocked = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const uid = text(request.data?.userId, 'userId', 128);
  const blocked = request.data?.blocked;
  if (typeof blocked !== 'boolean') throw new HttpsError('invalid-argument', 'blocked must be a boolean.');
  const reason = String(request.data?.reason || '').trim().slice(0, 300);
  if (blocked && !reason) throw new HttpsError('invalid-argument', 'A block reason is required.');
  const ref = db.collection('users').doc(uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError('not-found', 'Player not found.');
    if (snap.data().role === 'admin' || snap.data().isAdmin === true) throw new HttpsError('failed-precondition', 'Admin accounts cannot be blocked from the player panel.');
    tx.update(ref, blocked
      ? { isBlocked: true, blockReason: reason, blockedAt: serverTime(), blockedBy: request.auth.uid }
      : { isBlocked: false, blockReason: FV.delete(), blockedAt: FV.delete(), blockedBy: FV.delete() });
  });
  return { ok: true };
});

exports.adminAdjustWallet = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const uid = text(request.data?.userId, 'userId', 128);
  const bucket = text(request.data?.bucket, 'bucket', 30);
  const delta = Number(request.data?.delta);
  const reason = text(request.data?.reason, 'reason', 200);
  if (!['depositBalance', 'winningBalance', 'systemBalance'].includes(bucket) || !Number.isFinite(delta) || delta === 0 || Math.abs(delta) > 100000) {
    throw new HttpsError('invalid-argument', 'Invalid wallet adjustment.');
  }
  const operation = opId(request.data?.operationId);
  const userRef = db.collection('users').doc(uid);
  const opRef = db.collection('wallet_operations').doc(operation);
  const fingerprint = hash(`${request.auth.uid}|ADMIN_ADJUST|${uid}|${bucket}|${delta}|${reason}|${Math.floor(Date.now() / 120000)}`);
  const dedupRef = db.collection('operation_dedup').doc(fingerprint);
  await db.runTransaction(async (tx) => {
    const [userSnap, opSnap, dedupSnap] = await Promise.all([tx.get(userRef), tx.get(opRef), tx.get(dedupRef)]);
    if (dedupSnap.exists || opSnap.exists) return;
    if (!userSnap.exists) throw new HttpsError('not-found', 'Player not found.');
    const user = userSnap.data();
    const next = amount(user[bucket] || 0) + delta;
    if (next < 0) throw new HttpsError('failed-precondition', 'Adjustment would make wallet balance negative.');
    const patch = { [bucket]: next, totalBalance: walletTotals(user) + delta };
    tx.update(userRef, patch);
    tx.create(db.collection('passbook').doc(operation), { userId: uid, type: delta > 0 ? 'ADMIN_CREDIT' : 'ADMIN_DEBIT', amount: Math.abs(delta), delta, title: reason, operationId: operation, createdAt: serverTime() });
    tx.create(opRef, { userId: uid, type: 'ADMIN_ADJUSTMENT', status: 'COMPLETED', amount: delta, bucket, reason, actorUid: request.auth.uid, createdAt: serverTime() });
    tx.create(dedupRef, { userId: uid, operationId: operation, createdAt: serverTime(), expireAt: TS.fromMillis(Date.now() + 86400000) });
  });
  return { ok: true };
});

exports.onUserProjectionWrite = onDocumentWritten({ document: 'users/{uid}', region: REGION }, async (event) => {
  const after = event.data?.after; const uid = event.params.uid;
  const ref = db.collection('leaderboard').doc(hash(uid));
  if (!after || !after.exists) { await ref.delete().catch(() => {}); return; }
  const user = after.data();
  if (user.isAdmin === true || user.role === 'admin' || user.isBlocked === true) { await ref.delete().catch(() => {}); return; }
  await ref.set({ displayName: String(user.username || user.name || 'Player').slice(0, 80), totalKills: Number(user.totalKills || 0), totalWonCoins: Number(user.totalWonCoins || 0), updatedAt: serverTime() });
});
