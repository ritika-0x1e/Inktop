// The phone's data in IndexedDB. Everything goes through `change` and `mergeIn`, each one transaction: all or nothing.

import { VERSION, keyOf, newer, stamp, isEntry } from "../shared/data.js";

const NAME = "inktop-daily-data";
const CHANNEL = "inktop-daily-changes";

export class StoreError extends Error {
  constructor(reason, cause) {
    super(reason, { cause });
    this.reason = reason;
  }
}

const reasonOf = (error) =>
  error?.name === "QuotaExceededError" ? "full" : error?.name === "VersionError" ? "newer" : "failed";

let db = null;
let onOther = () => {};
const channel = "BroadcastChannel" in window ? new BroadcastChannel(CHANNEL) : null;
if (channel) channel.onmessage = () => onOther();

function open() {
  return new Promise((resolve, reject) => {
    let request;
    try {
      request = indexedDB.open(NAME, VERSION);
    } catch (error) {
      reject(new StoreError("blocked", error));
      return;
    }
    request.onupgradeneeded = () => {
      request.result.createObjectStore("entries", { keyPath: ["kind", "id"] });
      request.result.createObjectStore("damaged");
      request.result.createObjectStore("info").put(VERSION, "version");
    };
    request.onerror = () => {
      const reason = reasonOf(request.error);
      reject(new StoreError(reason === "failed" ? "blocked" : reason, request.error));
    };
    request.onsuccess = () => {
      const base = request.result;
      const forget = () => {
        if (db === base) db = null;
      };
      base.onversionchange = () => {
        base.close();
        forget();
      };
      base.onclose = forget;
      resolve(base);
    };
  });
}

// Runs `work` in one transaction and resolves with its result when the browser has really kept it.
async function run(mode, work) {
  db ??= await open();
  return new Promise((resolve, reject) => {
    let result;
    let failure = null;
    let tx;
    const fail = (error) => reject(new StoreError(reasonOf(error), error));
    try {
      tx = db.transaction(["entries", "damaged", "info"], mode, mode === "readwrite" ? { durability: "strict" } : undefined);
    } catch (error) {
      db = null;
      fail(error);
      return;
    }
    tx.oncomplete = () => resolve(result);
    tx.onabort = () => fail(failure ?? tx.error);
    const guard = (step) => (event) => {
      try {
        step(event?.target.result);
      } catch (error) {
        failure = error;
        tx.abort();
      }
    };
    guard(() => (result = work(tx, guard)))();
  });
}

const all = (store, guard, use) => {
  store.getAll().onsuccess = guard(use);
};

// { entries, damaged }, or a StoreError: "blocked", "newer", "full", "failed".
export async function load() {
  const data = await run("readonly", (tx, guard) => {
    const found = {};
    all(tx.objectStore("entries"), guard, (list) => (found.entries = list));
    all(tx.objectStore("damaged"), guard, (list) => (found.damaged = list));
    tx.objectStore("info").get("version").onsuccess = guard((v) => (found.version = v));
    return found;
  });
  if (data.version > VERSION) throw new StoreError("newer");
  return data;
}

// Each change is { kind, id, content }, { kind, id, deleted: true } or { kind, id, update }. `update` gets the
// present content, or null when it is gone, and gives the new one, or null to leave it.
// `known` gives the newest entry seen that is not in the store: the defaults.
export async function change(changes, known) {
  await run("readwrite", (tx, guard) => {
    const store = tx.objectStore("entries");
    for (const { kind, id, content, deleted, update } of changes) {
      store.get([kind, id]).onsuccess = guard((kept) => {
        const old = kept ?? known(kind, id);
        const entry = { kind, id, time: stamp(Date.now(), old?.time) };
        if (deleted) {
          if (!old || old.deleted) return;
          entry.deleted = true;
        } else {
          const next = update ? update(old && !old.deleted ? old.content : null) : content;
          if (!next) return;
          entry.content = next;
        }
        if (!isEntry(entry)) throw new Error("not a sound entry");
        store.put(entry);
      });
    }
  });
  channel?.postMessage("changed");
  askToKeep();
}

// Merges another file in. The newest change of each entry wins; nothing here is thrown away.
export async function mergeIn(entries, damaged) {
  await run("readwrite", (tx, guard) => {
    const store = tx.objectStore("entries");
    for (const entry of entries) {
      store.get([entry.kind, entry.id]).onsuccess = guard((old) => {
        if (!old || newer(old, entry) === entry) store.put(entry);
      });
    }
    for (const line of damaged) tx.objectStore("damaged").put(line, line);
  });
  channel?.postMessage("changed");
  askToKeep();
}

// What is still unsaved when the app is left goes here at once, because the browser may not wait for the database.
// The next opening puts it in like a backup: the newest change of each entry wins, so doing it twice changes nothing.
const LEFT = "inktop-daily-left";

export function putAside(entries) {
  try {
    if (entries.length) localStorage.setItem(LEFT, JSON.stringify([...readAside(), ...entries]));
  } catch {
    // Storage is blocked or full. The ordinary saving is still on its way.
  }
}

function readAside() {
  try {
    const found = JSON.parse(localStorage.getItem(LEFT) ?? "[]");
    return Array.isArray(found) ? found.filter(isEntry) : [];
  } catch {
    return [];
  }
}

export async function takeBack() {
  const entries = readAside();
  if (entries.length) await mergeIn(entries, []);
  try {
    localStorage.removeItem(LEFT);
  } catch {
    // Nothing was put aside then.
  }
}

export const whenOthersChange = (act) => (onOther = act);

// How a file differs from what is here.
export function compare(entries, here) {
  const mine = new Map(here.map((e) => [keyOf(e), e]));
  const result = { added: 0, newer: 0, same: 0, older: 0 };
  for (const e of entries) {
    const old = mine.get(keyOf(e));
    if (!old) result.added++;
    else if (newer(old, e) === e) result.newer++;
    else if (newer(e, old) === e) result.same++;
    else result.older++;
  }
  return result;
}

// Asks the browser once not to clear the data when space runs low.
let asked = false;
function askToKeep() {
  if (asked) return;
  asked = true;
  navigator.storage?.persist?.().catch(() => {});
}
