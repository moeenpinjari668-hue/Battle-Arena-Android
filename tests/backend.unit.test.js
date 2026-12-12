'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { validateAmount, calculateWalletDebit, validateWalletDebitBreakdown, settlementWriteCount, normalizeUtr, hashUtr, rateWindowState } = require('../functions/domain');

test('wallet debit preserves system -> deposit -> winning priority and exact bucket breakdown', () => {
  const result = calculateWalletDebit({ systemBalance: 4, depositBalance: 5, winningBalance: 10 }, 12);
  assert.deepEqual(result.breakdown, { system: 4, deposit: 5, winning: 3 });
  assert.equal(result.system, 0);
  assert.equal(result.deposit, 0);
  assert.equal(result.winning, 7);
});

test('wallet debit refuses insufficient funds without producing a partial debit', () => {
  assert.throws(() => calculateWalletDebit({ systemBalance: 1, depositBalance: 2, winningBalance: 3 }, 7), /Insufficient/);
});

test('amount validation rejects NaN, negative, and excessive values', () => {
  assert.equal(validateAmount('11.239'), 11.24);
  assert.throws(() => validateAmount('NaN'));
  assert.throws(() => validateAmount(-1));
  assert.throws(() => validateAmount(10000001));
});

test('UTR normalization is case-insensitive and hashes normalized value', () => {
  assert.equal(normalizeUtr('  abcd123456  '), 'ABCD123456');
  assert.equal(hashUtr('abcd123456'), hashUtr(' ABCD123456 '));
  assert.throws(() => normalizeUtr('short'));
  assert.throws(() => normalizeUtr('UTR#12345678'));
});

test('rolling 24-hour rate limit retains recent timestamps and expires old timestamps', () => {
  const now = 200000000;
  const recent = { timestampsMs: [now - 1000, now - 2000, now - 3000, now - 4000] };
  const next = rateWindowState(recent, now, 5);
  assert.equal(next.count, 5);
  assert.throws(() => rateWindowState(next, now + 1, 5), /Rate limit/);
  const expired = rateWindowState({ timestampsMs: [now - 86400001] }, now, 5);
  assert.deepEqual(expired.timestampsMs, [now]);
});

test('domain helpers do not expose raw UTR in claim identifier', () => {
  const digest = hashUtr('ABCD123456789');
  assert.match(digest, /^[a-f0-9]{64}$/);
  assert.equal(digest.includes('ABCD'), false);
});

test('wallet debit breakdown accepts only non-negative valid bucket amounts', () => {
  assert.deepEqual(validateWalletDebitBreakdown({ system: 1, deposit: 2.5, winning: 0 }), { system: 1, deposit: 2.5, winning: 0, total: 3.5 });
  assert.throws(() => validateWalletDebitBreakdown({ system: -1, deposit: 2, winning: 0 }));
  assert.throws(() => validateWalletDebitBreakdown({ system: 1, deposit: 'bad', winning: 0 }));
  assert.throws(() => validateWalletDebitBreakdown({ system: 1, deposit: 2 }));
});

test('settlement write budget counts legacy duplicate entry documents and reward writes', () => {
  const entries = new Map([
    ['alice', [{}, {}]],
    ['bob', [{}]],
  ]);
  const results = new Map([
    ['alice', { prize: 50 }],
    ['bob', { prize: 0 }],
  ]);
  // 2 global + (3 + 2 + 2) for Alice + (3 + 1) for Bob.
  assert.equal(settlementWriteCount(entries, results), 13);
});

test('settlement write budget rejects incomplete result maps', () => {
  assert.throws(() => settlementWriteCount(new Map([['alice', [{}]]]), new Map()), /Missing result/);
});
