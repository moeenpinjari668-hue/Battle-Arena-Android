const PROJECT_ID = 'moeen-3fe9f';

function base64url(input) {
  return btoa(String.fromCharCode(...new Uint8Array(input)))
    .replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

function decodeBase64url(input) {
  const s = input.replace(/-/g, '+').replace(/_/g, '/');
  return Uint8Array.from(atob(s + '='.repeat((4 - s.length % 4) % 4)), c => c.charCodeAt(0));
}

function decodeJsonPart(part) {
  return JSON.parse(new TextDecoder().decode(decodeBase64url(part)));
}

let keyCache;
let accessCache;

async function firebasePublicKeys() {
  if (keyCache && keyCache.expires > Date.now()) return keyCache.keys;

  const response = await fetch(
    'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'
  );
  if (!response.ok) throw new Error('Firebase public keys unavailable.');

  const data = await response.json();
  keyCache = { keys: data.keys, expires: Date.now() + 300000 };
  return data.keys;
}

export async function verifyFirebaseToken(token) {
  if (typeof token !== 'string') throw new Error('Authentication required.');

  const parts = token.split('.');
  if (parts.length !== 3) throw new Error('Invalid Firebase token.');

  const header = decodeJsonPart(parts[0]);
  const claims = decodeJsonPart(parts[1]);

  if (header.alg !== 'RS256' || !header.kid) throw new Error('Invalid token algorithm.');

  const keys = await firebasePublicKeys();
  const jwk = keys.find(k => k.kid === header.kid);
  if (!jwk) throw new Error('Unknown Firebase signing key.');

  const publicKey = await crypto.subtle.importKey(
    'jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']
  );

  const valid = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    publicKey,
    decodeBase64url(parts[2]),
    new TextEncoder().encode(`${parts[0]}.${parts[1]}`)
  );

  const now = Math.floor(Date.now() / 1000);

  if (!valid ||
      claims.aud !== PROJECT_ID ||
      claims.iss !== `https://securetoken.google.com/${PROJECT_ID}` ||
      typeof claims.sub !== 'string' || !claims.sub ||
      claims.exp <= now || claims.iat > now ||
      claims.auth_time > now) {
    throw new Error('Firebase authentication failed.');
  }

  return {
    uid: claims.sub,
    admin: claims.admin === true,
    claims
  };
}

export async function serviceAccessToken(env) {
  if (accessCache && accessCache.expires > Date.now() + 60000) {
    return accessCache.token;
  }

  const account = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT);
  const now = Math.floor(Date.now() / 1000);
  const header = base64url(new TextEncoder().encode(JSON.stringify({ alg: 'RS256', typ: 'JWT' })));
  const payload = base64url(new TextEncoder().encode(JSON.stringify({
    iss: account.client_email,
    scope: 'https://www.googleapis.com/auth/datastore',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600
  })));

  const pem = account.private_key
    .replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\s/g, '');

  const privateKey = await crypto.subtle.importKey(
    'pkcs8',
    Uint8Array.from(atob(pem), c => c.charCodeAt(0)),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign']
  );

  const unsigned = `${header}.${payload}`;
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5', privateKey, new TextEncoder().encode(unsigned)
  );

  const assertion = `${unsigned}.${base64url(signature)}`;
  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion
    })
  });

  if (!response.ok) throw new Error('Firebase service authentication failed.');

  const result = await response.json();
  accessCache = { token: result.access_token, expires: Date.now() + result.expires_in * 1000 };
  return accessCache.token;
}

export async function firestoreRequest(env, path, options = {}) {
  const token = await serviceAccessToken(env);
  const base = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const url = path.startsWith(':') ? `${base}${path}` : `${base}/${path}`;

  const response = await fetch(url, {
    ...options,
    headers: {
      authorization: `Bearer ${token}`,
      'content-type': 'application/json',
      ...(options.headers || {})
    }
  });

  const body = await response.text();
  if (!response.ok) {
    throw new Error(`Firestore request failed (${response.status}): ${body.slice(0, 500)}`);
  }

  return body ? JSON.parse(body) : null;
}
