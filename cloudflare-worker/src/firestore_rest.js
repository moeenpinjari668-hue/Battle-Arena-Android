import { decodeFields, encodeFields, documentPath } from "./firestore_codec.js";

const API = "https://firestore.googleapis.com/v1";

export class FirestoreRestError extends Error {
  constructor(status, message, body = {}) {
    super(message || `Firestore REST request failed (${status}).`);
    this.name = "FirestoreRestError";
    this.status = status;
    this.code = body?.error?.status || "UNKNOWN";
  }
}

export class FirestoreRest {
  constructor({ projectId, getAccessToken, fetchImpl = globalThis.fetch.bind(globalThis), apiBase = API }) {
    if (!projectId || typeof projectId !== "string") throw new TypeError("Firebase project ID is required.");
    if (typeof getAccessToken !== "function") throw new TypeError("Firestore access-token provider is required.");
    this.projectId = projectId;
    this.getAccessToken = getAccessToken;
    this.fetchImpl = fetchImpl;
    this.apiBase = apiBase.replace(/\/$/, "");
    this.documentsRoot = `projects/${projectId}/databases/(default)/documents`;
  }

  path(collection, id) {
    return documentPath(this.projectId, collection, id);
  }

  async request(resource, { method = "GET", body, transaction } = {}) {
    const token = await this.getAccessToken();
    const url = new URL(`${this.apiBase}/${resource}`);
    const response = await this.fetchImpl(url.toString(), {
      method,
      headers: {
        authorization: `Bearer ${token}`,
        ...(body === undefined ? {} : { "content-type": "application/json" }),
      },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(15000),
    });
    const raw = await response.text();
    let payload = {};
    if (raw) {
      try { payload = JSON.parse(raw); }
      catch (_) { payload = raw.split(/\r?\n/).filter(Boolean).map((line) => JSON.parse(line)); }
    }
    if (!response.ok) {
      if (response.status === 404 && method === "GET") return null;
      throw new FirestoreRestError(response.status, payload?.error?.message, payload);
    }
    return payload;
  }

  async beginTransaction() {
    const result = await this.request(`${this.documentsRoot}:beginTransaction`, {
      method: "POST",
      body: { options: { readWrite: {} } },
    });
    if (!result.transaction) throw new Error("Firestore did not return a transaction handle.");
    return result.transaction;
  }

  async get(collection, id, transaction) {
    if (transaction) {
      const batch = await this.request(`${this.documentsRoot}:batchGet`, {
        method: "POST",
        body: { documents: [this.path(collection, id)], transaction },
      });
      const row = Array.isArray(batch) ? batch.find((item) => item.found || item.missing) : batch;
      const document = row?.found;
      return document?.name ? {
        id: document.name.split("/").pop(),
        exists: true,
        data: decodeFields(document.fields || {}),
        updateTime: document.updateTime || null,
      } : { id, exists: false, data: null, updateTime: null };
    }
    const result = await this.request(this.path(collection, id));
    return result?.name ? {
      id: result.name.split("/").pop(),
      exists: true,
      data: decodeFields(result.fields || {}),
      updateTime: result.updateTime || null,
    } : { id, exists: false, data: null, updateTime: null };
  }

  async batchGet(collection, ids, transaction) {
    if (!Array.isArray(ids) || ids.length === 0) return [];
    const result = await this.request(`${this.documentsRoot}:batchGet`, {
      method: "POST",
      body: {
        documents: ids.map((id) => this.path(collection, id)),
        ...(transaction ? { transaction } : {}),
      },
    });
    const rows = Array.isArray(result) ? result : [result];
    return rows.map((row) => {
      const document = row?.found;
      const name = document?.name || row?.missing || "";
      const id = String(name).split("/").pop();
      return document?.name ? {
        id, exists: true, data: decodeFields(document.fields || {}), updateTime: document.updateTime || null,
      } : { id, exists: false, data: null, updateTime: null };
    });
  }

  async query(collection, structuredQuery, transaction) {
    const result = await this.request(`${this.documentsRoot}:runQuery`, {
      method: "POST",
      body: {
        structuredQuery: { from: [{ collectionId: collection }], ...structuredQuery },
        ...(transaction ? { transaction } : {}),
      },
    });
    return (Array.isArray(result) ? result : [])
      .filter((row) => row.document?.name)
      .map((row) => ({
        id: row.document.name.split("/").pop(),
        exists: true,
        data: decodeFields(row.document.fields || {}),
        updateTime: row.document.updateTime || null,
      }));
  }

  async commit(writes, transaction) {
    if (!Array.isArray(writes) || writes.length === 0) throw new TypeError("At least one Firestore write is required.");
    return this.request(`${this.documentsRoot}:commit`, {
      method: "POST",
      body: { writes, ...(transaction ? { transaction } : {}) },
    });
  }

  async rollback(transaction) {
    if (!transaction) return;
    await this.request(`${this.documentsRoot}:rollback`, {
      method: "POST",
      body: { transaction },
    });
  }

  createWrite(collection, id, data) {
    return {
      update: { name: this.path(collection, id), fields: encodeFields(data) },
      currentDocument: { exists: false },
    };
  }

  updateWrite(collection, id, data, { merge = false, updateTime } = {}) {
    const fields = encodeFields(data);
    const write = {
      update: { name: this.path(collection, id), fields },
      currentDocument: updateTime ? { updateTime } : { exists: true },
    };
    if (merge) write.updateMask = { fieldPaths: Object.keys(fields) };
    return write;
  }

  setWrite(collection, id, data) {
    const fields = encodeFields(data);
    return {
      update: { name: this.path(collection, id), fields },
      updateMask: { fieldPaths: Object.keys(fields) },
    };
  }

  deleteWrite(collection, id) {
    return {
      delete: this.path(collection, id),
      currentDocument: { exists: true },
    };
  }
}
