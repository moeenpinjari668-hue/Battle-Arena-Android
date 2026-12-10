import { firestoreRequest } from './firebase.js';

const encode = value => {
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
      return { timestampValue: new Date().toISOString() };
    }
    return {
      mapValue: {
        fields: Object.fromEntries(
          Object.entries(value).map(([k, v]) => [k, encode(v)])
        )
      }
    };
  }
  throw new Error('Unsupported Firestore value.');
};

const decode = value => {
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
};

const decodeFields = fields =>
  Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, decode(v)]));

const fields = data =>
  Object.fromEntries(Object.entries(data).map(([k, v]) => [k, encode(v)]));

const pathFor = (collection, id) =>
  `${collection}/${encodeURIComponent(id)}`;

export async function getDoc(env, collection, id) {
  try {
    const doc = await firestoreRequest(env, pathFor(collection, id));
    return { id, data: decodeFields(doc.fields || {}), exists: true, name: doc.name };
  } catch (error) {
    if (String(error.message).includes('(404)')) {
      return { id, data: null, exists: false };
    }
    throw error;
  }
}

export async function createDoc(env, collection, id, data) {
  const path = `${pathFor(collection, id)}?currentDocument.exists=false`;
  return firestoreRequest(env, path, {
    method: 'PATCH',
    body: JSON.stringify({ fields: fields(data) })
  });
}

export async function setDoc(env, collection, id, data) {
  return firestoreRequest(env, pathFor(collection, id), {
    method: 'PATCH',
    body: JSON.stringify({ fields: fields(data) })
  });
}

export async function updateDoc(env, collection, id, data) {
  const mask = Object.keys(data)
    .map(k => `updateMask.fieldPaths=${encodeURIComponent(k)}`).join('&');
  return firestoreRequest(env, `${pathFor(collection, id)}?${mask}`, {
    method: 'PATCH',
    body: JSON.stringify({ fields: fields(data) })
  });
}

export async function deleteDoc(env, collection, id) {
  return firestoreRequest(env, pathFor(collection, id), { method: 'DELETE' });
}

export async function runQuery(env, collection, filters = [], limit = 100) {
  const structuredQuery = {
    from: [{ collectionId: collection }],
    limit,
    ...(filters.length ? {
      where: {
        compositeFilter: {
          op: 'AND',
          filters: filters.map(f => ({
            fieldFilter: {
              field: { fieldPath: f.field },
              op: f.op || 'EQUAL',
              value: encode(f.value)
            }
          }))
        }
      }
    } : {})
  };

  const result = await firestoreRequest(
    env, ':runQuery',
    { method: 'POST', body: JSON.stringify({ structuredQuery }) }
  );

  return (result || []).filter(x => x.document).map(x => ({
    id: x.document.name.split('/').pop(),
    data: decodeFields(x.document.fields || {}),
    name: x.document.name
  }));
}
