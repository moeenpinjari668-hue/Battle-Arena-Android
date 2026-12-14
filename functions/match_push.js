'use strict';

function uniqueJoinedUserIds(entries) {
  const ids = new Set();
  for (const entry of entries || []) {
    const uid = String(entry?.userId || '').trim();
    if (uid) ids.add(uid);
  }
  return [...ids];
}

function selectJoinedUserIds(entries, requestedIds) {
  const requested = new Set((Array.isArray(requestedIds) ? requestedIds : []).map((uid) => String(uid).trim()).filter(Boolean));
  return uniqueJoinedUserIds(entries).filter((uid) => requested.has(uid));
}

function buildJoinedMatchPush(matchId) {
  if (typeof matchId !== 'string' || !matchId.trim()) {
    throw new TypeError('A valid matchId is required.');
  }
  return {
    notification: {
      title: 'MATCH ROOM DETAILS READY',
      body: 'Your match room details are available. Open Battle Arena to view them.'
    },
    data: {
      type: 'MATCH_ROOM_READY',
      matchId: matchId.trim()
    },
    android: {
      priority: 'high',
      notification: {
        channelId: 'high_importance_channel',
        sound: 'default'
      }
    }
  };
}

module.exports = { uniqueJoinedUserIds, selectJoinedUserIds, buildJoinedMatchPush };
