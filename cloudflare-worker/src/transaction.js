import { serviceAccessToken } from './firebase.js';

const DATABASE = 'projects/moeen-3fe9f/databases/(default)';
const DOCUMENTS = `https://firestore.googleapis.com/v1/${DATABASE}/documents`;

export const serverTime = () => ({ __serverTimestamp: true });

export function docRef(collection, id) {
  return {
    name: `${DATABASE}/documents/${collection}/${encodeURIComponent(String(id))}`,
    id: String(id),
    collection
  };
}

async function request(env, endpoint, body) {
  const token = await serviceAccessToken(env);
  const response = await fetch(`${DOCUMENTS}${endpoint}`, {
    method: 'POST',
    headers: {
      authorization: `Bearer ${token}`,
      'content-type': 'application/json'
    },
    body: JSON.stringify(body)
  });

  const text = await response.text();
  if (!response.ok) {
    const error = new Error(`Firestore ${response.status}: ${text.slice(0, 700)}`);
    error.status = response.status;
    throw error;
  }
  return text ? JSON.parse(text) : {};
}

function decode(value) {
  if (!value) return null;
  if ('stringValue' in value) return value.stringValue;
  if ('integerValue' in value) return Number(value.integerValue);
  if ('doubleValue' in value) return value.doubleValue;
  if ('booleanValue' in value) return value.booleanValue;
  if ('timestampValue' in value) return value.timestampValue;
  if ('nullValue' in value) return null;
  if ('arrayValue' in value) return (value.arrayValue.values || []).map(decode);
  if ('mapValue' in value) return decodeFields(value.mapValue.fields || {});
  return null;
}

function decodeFields(fields) {
  return Object.fromEntries(
    Object.entries(fields).map(([key, value]) => [key, decode(value)])
  );
}

function encode(value) {
  if (value === null) return { nullValue: null };
  if (typeof value === 'string') return { stringValue: value };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') {
    return Number.isInteger(value)
      ? { integerValue: String(value) }
      : { doubleValue: value };
  }
  if (Array.isArray(value)) {
    return { arrayValue: { values: value.map(encode) } };
  }
  if (typeof value === 'object') {
    if (value.__serverTimestamp === true) {
      throw new Error('Server timestamp must be encoded as a field transform.');
    }
    return {
      mapValue: {
        fields: Object.fromEntries(
          Object.entries(value).map(([key, item]) => [key, encode(item)])
        )
      }
    };
  }
  throw new Error('Unsupported Firestore value.');
}

function prepareData(data) {
  const fields = {};
  const transforms = [];

  for (const [key, value] of Object.entries(data || {})) {
    if (value && value.__serverTimestamp === true) {
      transforms.push({
        fieldPath: key,
        setToServerValue: 'REQUEST_TIME'
      });
    } else {
      fields[key] = encode(value);
    }
  }
  return { fields, transforms };
}

function writeFor(ref, data, mode, merge = false) {
  const { fields, transforms } = prepareData(data);
  const write = {
    update: { name: ref.name, fields }
  };

  if (mode === 'create') {
    write.currentDocument = { exists: false };
  } else if (mode === 'update') {
    write.currentDocument = { exists: true };
  }

  if (mode === 'update' || merge) {
    const paths = Object.keys(data || {});
    if (paths.length) write.updateMask = { fieldPaths: paths };
  }

  if (transforms.length) write.updateTransforms = transforms;
  return write;
}

async function batchGet(env, names, transaction) {
  const token = await serviceAccessToken(env);
  const response = await fetch(`${DOCUMENTS}:batchGet`, {
    method: 'POST',
    headers: {
      authorization: `Bearer ${token}`,
      'content-type': 'application/json'
    },
    body: JSON.stringify({ documents: names, transaction })
  });

  const text = await response.text();
  if (!response.ok) {
    throw new Error(`Firestore batchGet ${response.status}: ${text.slice(0, 500)}`);
  }

  return text.trim().split('\n').filter(Boolean).map(line => JSON.parse(line));
}

async function commit(env, transaction, writes) {
  return request(env, ':commit', { transaction, writes });
}

async function rollback(env, transaction) {
  try {
    await request(env, ':rollback', { transaction });
  } catch {
    // The transaction may already have expired or been aborted.
  }
}

export async function runFirestoreTransaction(env, callback, maxAttempts = 3) {
  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    const started = await request(env, ':beginTransaction', {
      options: { readWrite: {} }
    });
    const transaction = started.transaction;
    const writes = [];
    let writeStarted = false;

    const tx = {
      async get(ref) {
        if (writeStarted) {
          throw new Error('Firestore transactions require all reads before writes.');
        }
        const result = await batchGet(env, [ref.name], transaction);
        const item = result[0];

        if (!item || item.missing) {
          return { exists: false, id: ref.id, data: null, ref };
        }

        const document = item.found;
        return {
          exists: true,
          id: ref.id,
          data: decodeFields(document.fields || {}),
          name: document.name,
          ref
        };
      },

      create(ref, data) {
        writeStarted = true;
        writes.push(writeFor(ref, data, 'create'));
      },

      update(ref, data) {
        writeStarted = true;
        writes.push(writeFor(ref, data, 'update'));
      },

      set(ref, data, options = {}) {
        writeStarted = true;
        writes.push(writeFor(ref, data, 'set', options.merge === true));
      },

      delete(ref) {
        writeStarted = true;
        writes.push({ delete: ref.name });
      }
    };

    try {
      const result = await callback(tx);
      if (writes.length) await commit(env, transaction, writes);
      else await rollback(env, transaction);
      return result;
    } catch (error) {
      await rollback(env, transaction);
      const retryable =
        error.status === 409 ||
        error.status === 429 ||
        String(error.message).includes('ABORTED');

      if (!retryable || attempt === maxAttempts) throw error;
    }
  }

  throw new Error('Firestore transaction failed after retries.');
}
