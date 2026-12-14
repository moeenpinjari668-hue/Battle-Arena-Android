'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { uniqueJoinedUserIds, selectJoinedUserIds, buildJoinedMatchPush } = require('../functions/match_push');

test('joined recipient derivation deduplicates actual match entries and ignores empty ids', () => {
  assert.deepEqual(
    uniqueJoinedUserIds([
      { userId: 'player-a' },
      { userId: 'player-b' },
      { userId: 'player-a' },
      { userId: '' },
      {},
      { userId: ' player-c ' },
    ]),
    ['player-a', 'player-b', 'player-c'],
  );
});

test('push payload is generic and contains no room credentials', () => {
  const payload = buildJoinedMatchPush('match-123');
  assert.equal(payload.notification.title, 'MATCH ROOM DETAILS READY');
  assert.match(payload.notification.body, /Open Battle Arena/);
  assert.deepEqual(payload.data, { type: 'MATCH_ROOM_READY', matchId: 'match-123' });
  const serialized = JSON.stringify(payload).toLowerCase();
  assert.equal(serialized.includes('roomid'), false);
  assert.equal(serialized.includes('roompassword'), false);
  assert.equal(serialized.includes('password'), false);
});

test('push payload rejects a missing match id', () => {
  assert.throws(() => buildJoinedMatchPush(' '), /matchId/);
});

test('recipient selection intersects requested users with this match joined entries', () => {
  const entries = [{ userId: 'joined-a' }, { userId: 'joined-b' }, { userId: 'joined-a' }];
  assert.deepEqual(selectJoinedUserIds(entries, ['joined-a', 'not-joined', 'from-another-match']), ['joined-a']);
});
