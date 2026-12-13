// The drive kept in this browser (IndexedDB): only what differs from the drive Nova 68 comes
// with (hd.zip), so a newer NovaOS still comes through. A record for each: { path, kind, data,
// time }, kind "file" (its bytes and time), "dir" (a folder made; the path ends in /) or "gone"
// (something of HD's deleted). Nothing of it leaves the browser.

const NAME = 'nova68', STORE = 'hd';
let db = null;
let queue = [];
let report = () => { };

const done = r => new Promise((resolve, reject) => {
  r.onsuccess = () => resolve(r.result);
  r.onerror = () => reject(r.error);
});

/** Opens the drive's store; the records, in the order to put them back: the gone, the folders, the files. */
export async function openDrive(onError) {
  report = onError;
  try {
    const opening = indexedDB.open(NAME, 1);
    opening.onupgradeneeded = () => opening.result.createObjectStore(STORE, { keyPath: 'path' });
    db = await done(opening);
    const records = await done(db.transaction(STORE).objectStore(STORE).getAll());
    const rank = { gone: 0, dir: 1, file: 2 };
    return records.sort((a, b) => rank[a.kind] - rank[b.kind] || (a.path < b.path ? -1 : a.path > b.path ? 1 : 0));
  } catch (e) {
    db = null;
    report(`What you change on the drive is not kept in this browser: ${e?.message ?? e}`);
    return [];
  }
}

// Called from C#: all of a keeping comes in one go, and goes in one transaction
export function keep(path, kind, view, time) {
  queue.push({ path, kind, data: kind === 'file' ? view.slice() : null, time });
  if (queue.length === 1) queueMicrotask(flush);
}

export function forget(path) {
  queue.push({ path, forget: true });
  if (queue.length === 1) queueMicrotask(flush);
}

function flush() {
  const ops = queue;
  queue = [];
  if (!db) return;
  try {
    const tx = db.transaction(STORE, 'readwrite');
    const store = tx.objectStore(STORE);
    for (const op of ops) op.forget ? store.delete(op.path) : store.put(op);
    tx.onabort = () => report(`The drive could not be kept in this browser: ${tx.error?.message ?? 'no room'}`);
  } catch (e) {
    report(`The drive could not be kept in this browser: ${e?.message ?? e}`);
  }
}

/** Forgets all of it: the drive is the one Nova 68 comes with again, at the next start. */
export async function clearDrive() {
  queue = [];
  const store = db;
  db = null;                                          // nothing kept after this
  if (store) await done(store.transaction(STORE, 'readwrite').objectStore(STORE).clear());
}
