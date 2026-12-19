const OMIT = Symbol("omit");

export function encodeValue(value) {
  if (value === null) return { nullValue: null };
  if (value instanceof Date) return { timestampValue: value.toISOString() };
  if (typeof value === "string") return { stringValue: value };
  if (typeof value === "boolean") return { booleanValue: value };
  if (typeof value === "number") {
    if (!Number.isFinite(value)) throw new TypeError("Firestore numbers must be finite.");
    return Number.isInteger(value)
      ? { integerValue: String(value) }
      : { doubleValue: value };
  }
  if (Array.isArray(value)) {
    return { arrayValue: { values: value.map((item) => encodeValue(item)) } };
  }
  if (typeof value === "object" && value !== null) {
    return { mapValue: { fields: encodeFields(value) } };
  }
  throw new TypeError("Unsupported Firestore value type.");
}

export function encodeFields(value) {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    throw new TypeError("Firestore document data must be an object.");
  }
  const fields = {};
  for (const [key, item] of Object.entries(value)) {
    if (item === undefined) continue;
    fields[key] = encodeValue(item);
  }
  return fields;
}

export function decodeValue(value = {}) {
  if ("nullValue" in value) return null;
  if ("stringValue" in value) return value.stringValue;
  if ("booleanValue" in value) return value.booleanValue;
  if ("integerValue" in value) return Number(value.integerValue);
  if ("doubleValue" in value) return value.doubleValue;
  if ("timestampValue" in value) return new Date(value.timestampValue);
  if ("bytesValue" in value) return value.bytesValue;
  if ("referenceValue" in value) return value.referenceValue;
  if ("arrayValue" in value) return (value.arrayValue.values || []).map(decodeValue);
  if ("mapValue" in value) return decodeFields(value.mapValue.fields || {});
  if ("geoPointValue" in value) return value.geoPointValue;
  return undefined;
}

export function decodeFields(fields = {}) {
  return Object.fromEntries(Object.entries(fields).map(([key, value]) => [key, decodeValue(value)]));
}

export function documentPath(projectId, collection, documentId) {
  for (const [name, value] of [["projectId", projectId], ["collection", collection], ["documentId", documentId]]) {
    if (typeof value !== "string" || !value || value.includes("/")) {
      throw new TypeError(`Invalid Firestore ${name}.`);
    }
  }
  return `projects/${projectId}/databases/(default)/documents/${collection}/${documentId}`;
}

export function fieldTransform(fieldPath, transform) {
  if (typeof fieldPath !== "string" || !/^[A-Za-z_][A-Za-z0-9_]*$/.test(fieldPath)) {
    throw new TypeError("Invalid Firestore field path.");
  }
  if (!transform || typeof transform !== "object" || Array.isArray(transform)) {
    throw new TypeError("Invalid Firestore field transform.");
  }
  return { fieldPath, ...transform };
}
