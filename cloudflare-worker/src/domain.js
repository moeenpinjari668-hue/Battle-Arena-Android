export function validateAmount(value, field = 'amount') {
  const n = Number(value);
  if (!Number.isFinite(n) || n < 0 || n > 10000000) {
    throw new Error(`Invalid ${field}.`);
  }
  return Math.round(n * 100) / 100;
}

export function calculateWalletDebit(user, fee) {
  let remaining = validateAmount(fee, 'entryFee');
  let system = validateAmount(user.systemBalance || 0, 'systemBalance');
  let deposit = validateAmount(user.depositBalance || 0, 'depositBalance');
  let winning = validateAmount(user.winningBalance || 0, 'winningBalance');

  if (system + deposit + winning < remaining) {
    throw new Error('Insufficient wallet balance.');
  }

  const fromSystem = Math.min(system, remaining);
  system -= fromSystem;
  remaining -= fromSystem;

  const fromDeposit = Math.min(deposit, remaining);
  deposit -= fromDeposit;
  remaining -= fromDeposit;

  const fromWinning = Math.min(winning, remaining);
  winning -= fromWinning;

  return {
    system, deposit, winning,
    breakdown: {
      system: fromSystem,
      deposit: fromDeposit,
      winning: fromWinning
    }
  };
}

export function validateWalletDebitBreakdown(value) {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new Error('Missing wallet debit breakdown.');
  }

  const system = validateAmount(value.system, 'walletDebit.system');
  const deposit = validateAmount(value.deposit, 'walletDebit.deposit');
  const winning = validateAmount(value.winning, 'walletDebit.winning');

  return {
    system, deposit, winning,
    total: Math.round((system + deposit + winning) * 100) / 100
  };
}

export function normalizeUtr(value) {
  const utr = String(value || '').trim().toUpperCase();
  if (utr.length < 10 || utr.length > 80 || !/^[A-Z0-9-]+$/.test(utr)) {
    throw new Error('Invalid UTR.');
  }
  return utr;
}

export async function sha256(value) {
  const bytes = new TextEncoder().encode(String(value));
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return [...new Uint8Array(digest)]
    .map(b => b.toString(16).padStart(2, '0')).join('');
}

export async function hashUtr(value) {
  return sha256(normalizeUtr(value));
}

export function rateWindowState(old = {}, nowMs, limit) {
  let timestamps = Array.isArray(old.timestampsMs)
    ? old.timestampsMs.filter(v => Number.isFinite(v) && v > nowMs - 86400000)
    : [];

  if (!Array.isArray(old.timestampsMs) && old.windowStartMs > nowMs - 86400000) {
    const legacyCount = Math.max(0, Math.min(limit, Number(old.count || 0)));
    timestamps = Array.from({ length: legacyCount }, () => old.windowStartMs);
  }

  if (timestamps.length >= limit) {
    throw new Error('Rate limit reached.');
  }

  timestamps.push(nowMs);
  return { timestampsMs: timestamps, count: timestamps.length };
}

export function requireText(value, field, max = 120, optional = false) {
  if (optional && (value === undefined || value === null || value === '')) return '';
  if (typeof value !== 'string' || !value.trim() || value.trim().length > max) {
    throw new Error(`Invalid ${field}.`);
  }
  return value.trim();
}

export function requireOperationId(value) {
  const id = requireText(value, 'operationId', 100);
  if (!/^[A-Za-z0-9_-]+$/.test(id)) throw new Error('Invalid operationId.');
  return id;
}

export function requireActivePlayer(user) {
  if (!user || user.isBlocked === true || user.role === 'admin') {
    throw new Error('This account cannot perform player transactions.');
  }
}
