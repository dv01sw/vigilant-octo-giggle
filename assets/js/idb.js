// Minimal promise wrapper around IndexedDB for the offline live map.
// Two object stores are used: `tracks` (keyPath `id`) and `meta` (keyPath `key`).

const VERSION = 1;

const clone = (value) => JSON.parse(JSON.stringify(value));

const promisify = (request) =>
  new Promise((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });

const done = (transaction) =>
  new Promise((resolve, reject) => {
    transaction.oncomplete = () => resolve();
    transaction.onerror = () => reject(transaction.error);
    transaction.onabort = () =>
      reject(transaction.error || new Error("IndexedDB transaction aborted"));
  });

class IndexedDbBackend {
  constructor(name, factory = globalThis.indexedDB) {
    if (!factory) throw new Error("IndexedDB is not available");
    this.name = name;
    this.factory = factory;
    this.db = null;
  }

  async open() {
    if (this.db) return this.db;
    const request = this.factory.open(this.name, VERSION);
    request.onupgradeneeded = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains("tracks")) {
        db.createObjectStore("tracks", { keyPath: "id" });
      }
      if (!db.objectStoreNames.contains("meta")) {
        db.createObjectStore("meta", { keyPath: "key" });
      }
    };
    this.db = await promisify(request);
    // Let another tab delete or upgrade the database.
    this.db.onversionchange = () => {
      this.db.close();
      this.db = null;
    };
    return this.db;
  }

  async getAll(store) {
    const db = await this.open();
    return promisify(db.transaction(store).objectStore(store).getAll());
  }

  async get(store, key) {
    const db = await this.open();
    return promisify(db.transaction(store).objectStore(store).get(key));
  }

  async put(store, value) {
    const db = await this.open();
    const transaction = db.transaction(store, "readwrite");
    transaction.objectStore(store).put(value);
    return done(transaction);
  }

  async replaceAll(store, values) {
    const db = await this.open();
    const transaction = db.transaction(store, "readwrite");
    const objectStore = transaction.objectStore(store);
    try {
      objectStore.clear();
      values.forEach((value) => objectStore.put(value));
    } catch (error) {
      transaction.abort();
      throw error;
    }
    return done(transaction);
  }

  async delete(store, key) {
    const db = await this.open();
    const transaction = db.transaction(store, "readwrite");
    transaction.objectStore(store).delete(key);
    return done(transaction);
  }

  async clear(store) {
    const db = await this.open();
    const transaction = db.transaction(store, "readwrite");
    transaction.objectStore(store).clear();
    return done(transaction);
  }

  close() {
    this.db?.close();
    this.db = null;
  }
}

export function openDb(name) {
  return new IndexedDbBackend(name);
}

export function deleteDb(name, factory = globalThis.indexedDB) {
  if (!factory) return Promise.resolve();
  return new Promise((resolve, reject) => {
    const request = factory.deleteDatabase(name);
    request.onsuccess = () => resolve();
    request.onerror = () => reject(request.error);
    // Another tab still has it open; it will be removed once that tab closes it.
    request.onblocked = () => resolve();
  });
}

// In-memory backend with the same interface, used by tests.
export class MemoryBackend {
  static databases = new Map();

  constructor(name) {
    this.name = name;
    if (!MemoryBackend.databases.has(name)) {
      MemoryBackend.databases.set(name, { tracks: new Map(), meta: new Map() });
    }
  }

  stores() {
    return MemoryBackend.databases.get(this.name);
  }

  keyOf(store, value) {
    return store === "tracks" ? value.id : value.key;
  }

  async getAll(store) {
    return [...this.stores()[store].values()].map((value) => clone(value));
  }

  async get(store, key) {
    const value = this.stores()[store].get(key);
    return value === undefined ? undefined : clone(value);
  }

  async put(store, value) {
    this.stores()[store].set(this.keyOf(store, value), clone(value));
  }

  async replaceAll(store, values) {
    this.stores()[store] = new Map(
      values.map((value) => [this.keyOf(store, value), clone(value)]),
    );
  }

  async delete(store, key) {
    this.stores()[store].delete(key);
  }

  async clear(store) {
    this.stores()[store].clear();
  }

  close() {}

  static async deleteDb(name) {
    MemoryBackend.databases.delete(name);
  }
}
