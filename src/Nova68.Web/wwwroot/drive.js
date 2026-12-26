// The drive kept in this browser (IndexedDB): only what differs from the drive Nova 68 comes
// with (hd.dat), so a newer NovaOS still comes through. A record for each: { path, kind, data,
// time }, kind "file" (its bytes and time), "dir" (a folder made; the path ends in /) or "gone"
// (something of HD's deleted). Nothing of it leaves the browser.

let NAME = 'nova68';
const STORE = 'hd';
const WAIT = 8000;                  // ms: a browser that does not open it by then keeps nothing
let db = null;
let queue = [];
let failed = new Map();             // path → what could not be written: tried again with the next
let batches = 0;
const newest = new Map();           // path → the last batch it went in
let report = () => { };

const done = r => new Promise((resolve, reject) => {
  r.onsuccess = () => resolve(r.result);
  r.onerror = () => reject(r.error);
});

/**
 * Opens the drive's store (a game exported for the web keeps its own: name); the records, in the order to put
 * them back: the gone, the folders, the files.
 */
export async function openDrive(onError, name = 'nova68') {
  report = onError;
  NAME = name;
  try {
    const opening = indexedDB.open(NAME, 1);
    opening.onupgradeneeded = () => opening.result.createObjectStore(STORE, { keyPath: 'path' });
    let timer;
    const late = new Promise(resolve => timer = setTimeout(resolve, WAIT, null));
    const opened = await Promise.race([done(opening), late]);
    clearTimeout(timer);
    if (!opened) {
      opening.onsuccess = () => opening.result.close();         // if it opens after all: not used
      throw new Error('the browser did not open its store in time');
    }
    db = opened;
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

/** What could not be written, tried again (when the page is hidden or left). */
export function retry() {
  if (failed.size > 0 && queue.length === 0) flush();
}

function flush() {
  const ops = [...failed.values(), ...queue];          // the later for a path last: it wins
  queue = [];
  failed = new Map();
  if (!db || ops.length === 0) return;
  const batch = ++batches;
  for (const op of ops) newest.set(op.path, batch);
  const notWritten = why => {
    // Tried again with the next: each path's last, unless a later batch has written it since
    for (const op of ops) if (newest.get(op.path) === batch) failed.set(op.path, op);
    report(`The drive could not be kept in this browser: ${why}`);
  };
  try {
    const tx = db.transaction(STORE, 'readwrite');
    const store = tx.objectStore(STORE);
    for (const op of ops) op.forget ? store.delete(op.path) : store.put(op);
    tx.onabort = () => notWritten(tx.error?.message ?? 'no room');
    tx.commit?.();                                     // at once: the page may be on its way out
  } catch (e) {
    notWritten(e?.message ?? e);
  }
}

/** Forgets all of it: the drive is the one Nova 68 comes with again, at the next start. */
export async function clearDrive() {
  queue = [];
  failed = new Map();
  const store = db;
  db = null;                                          // nothing kept after this
  if (store) await done(store.transaction(STORE, 'readwrite').objectStore(STORE).clear());
}

// ── Saved states: the machine's state for what runs (one each), in a store of their own ──

const STATES = 'nova68-states';
let states = null;

function openStates() {
  if (!states) {
    const opening = indexedDB.open(STATES, 1);
    opening.onupgradeneeded = () => opening.result.createObjectStore('states', { keyPath: 'name' });
    states = done(opening).catch(e => { states = null; throw e; });
  }
  return states;
}

/** Keeps a state (its bytes) for what runs, in place of the one it had. */
export async function keepState(name, data) {
  const db = await openStates();
  const tx = db.transaction('states', 'readwrite');
  tx.objectStore('states').put({ name, data, time: Date.now() });
  await new Promise((resolve, reject) => { tx.oncomplete = resolve; tx.onerror = tx.onabort = () => reject(tx.error); });
}

/** The state kept for what runs: { name, data, time }, or undefined. */
export async function readState(name) {
  const db = await openStates();
  return done(db.transaction('states').objectStore('states').get(name));
}
