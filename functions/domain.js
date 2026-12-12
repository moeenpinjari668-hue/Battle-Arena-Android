'use strict';

const crypto = require('node:crypto');

function validateAmount(value, field = 'amount') {
  const n = Number(value);
  if (!Number.isFinite(n) || n < 0 || n > 10000000) throw new TypeError(`Invalid ${field}.`);
  return Math.round(n * 100) / 100;
}

function calculateWalletDebit(user, fee) {
  let remaining = validateAmount(fee, 'entryFee');
  let system = validateAmount(user.systemBalance || 0, 'systemBalance');
  let deposit = validateAmount(user.depositBalance || 0, 'depositBalance');
  let winning = validateAmount(user.winningBalance || 0, 'winningBalance');
  if (system + deposit + winning < remaining) throw new RangeError('Insufficient wallet balance.');
  const fromSystem = Math.min(system, remaining); system -= fromSystem; remaining -= fromSystem;
  const fromDeposit = Math.min(deposit, remaining); deposit -= fromDeposit; remaining -= fromDeposit;
  const fromWinning = Math.min(winning, remaining); winning -= fromWinning; remaining -= fromWinning;
  return { system, deposit, winning, breakdown: { system: fromSystem, deposit: fromDeposit, winning: fromWinning } };
}

function validateWalletDebitBreakdown(value) {
  if (!value || typeof value !== 'object' || Array.isArray(value)) throw new TypeError('Missing wallet debit breakdown.');
  const system = validateAmount(value.system, 'walletDebit.system');
  const deposit = validateAmount(value.deposit, 'walletDebit.deposit');
  const winning = validateAmount(value.winning, 'walletDebit.winning');
  return { system, deposit, winning, total: Math.round((system + deposit + winning) * 100) / 100 };
}

// Firestore limits each transaction to 500 writes. A settlement writes one user
// profile, every legacy/current entry row, one public roster projection, and up
// to two reward records per participant, plus the match and settlement marker.
function settlementWriteCount(entriesByUid, results) {
  let writes = 2; // match update + settlement marker
  for (const [uid, docs] of entriesByUid) {
    const result = results.get(uid);
    if (!result) throw new TypeError(`Missing result for ${uid}.`);
    writes += 3 + docs.length; // user, roster, and all entry documents
    if (Number(result.prize) > 0) writes += 2; // passbook + notification
  }
  return writes;
}

function normalizeUtr(value) {
  const utr = String(value || '').trim().toUpperCase();
  if (utr.length < 10 || utr.length > 80 || !/^[A-Z0-9-]+$/.test(utr)) throw new TypeError('Invalid UTR.');
  return utr;
}

function hashUtr(value) {
  return crypto.createHash('sha256').update(normalizeUtr(value)).digest('hex');
}

function rateWindowState(old = {}, nowMs, limit) {
  let timestamps = Array.isArray(old.timestampsMs)
    ? old.timestampsMs.filter((value) => Number.isFinite(value) && value > nowMs - 86400000)
    : [];
  // Preserve the older fixed-window counter conservatively during rollout.
  if (!Array.isArray(old.timestampsMs) && old.windowStartMs > nowMs - 86400000) {
    const legacyCount = Math.max(0, Math.min(limit, Number(old.count || 0)));
    timestamps = Array.from({ length: legacyCount }, () => old.windowStartMs);
  }
  if (timestamps.length >= limit) throw new RangeError('Rate limit reached.');
  timestamps.push(nowMs);
  return { timestampsMs: timestamps, count: timestamps.length };
}

module.exports = { validateAmount, calculateWalletDebit, validateWalletDebitBreakdown, settlementWriteCount, normalizeUtr, hashUtr, rateWindowState };
