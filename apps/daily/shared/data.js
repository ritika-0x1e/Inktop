// The data format of Daily: reading, writing and merging. Pure functions, no browser and no clock.
// The rules in words, for the Kindle's side, are in README.md.

export const FORMAT = "inktop-daily";
export const VERSION = 1;
export const LATEST_TIME = 8640000000000000;
const DEEPEST = 12;

const encoder = new TextEncoder();

// Order of two texts by their UTF-8 bytes, so that every language sorts them alike.
export function compareText(a, b) {
  if (a === b) return 0;
  const x = encoder.encode(a);
  const y = encoder.encode(b);
  const n = Math.min(x.length, y.length);
  for (let i = 0; i < n; i++) if (x[i] !== y[i]) return x[i] < y[i] ? -1 : 1;
  return x.length === y.length ? 0 : x.length < y.length ? -1 : 1;
}

// JSON with sorted keys and no spaces.
export function canonical(value) {
  if (Array.isArray(value)) return "[" + value.map(canonical).join(",") + "]";
  if (value && typeof value === "object") {
    return "{" + Object.keys(value).sort(compareText).map((k) => JSON.stringify(k) + ":" + canonical(value[k])).join(",") + "}";
  }
  return JSON.stringify(value);
}

const isObject = (v) => v !== null && typeof v === "object" && !Array.isArray(v);
const wellFormed = (s) => !/[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]/.test(s);

// Only what every language reads the same way: whole numbers, proper text, not nested without end.
function plain(value, depth = 0) {
  if (depth > DEEPEST) return false;
  if (typeof value === "string") return wellFormed(value);
  if (typeof value === "number") return Number.isSafeInteger(value);
  if (Array.isArray(value)) return value.every((v) => plain(v, depth + 1));
  if (isObject(value)) return Object.keys(value).every((k) => wellFormed(k) && plain(value[k], depth + 1));
  return value === null || typeof value === "boolean";
}

export function isEntry(e) {
  if (!isObject(e) || !plain(e)) return false;
  if (typeof e.kind !== "string" || !/^[a-z][a-z-]{0,39}$/.test(e.kind)) return false;
  if (typeof e.id !== "string" || e.id === "" || e.id.length > 200) return false;
  if (!Number.isSafeInteger(e.time) || e.time < 0 || e.time > LATEST_TIME) return false;
  if ("deleted" in e) return e.deleted === true && !("content" in e);
  return isObject(e.content);
}

export const keyOf = (e) => e.kind + "\n" + e.id;

// The one of two changes of the same entry that counts. The order of the arguments never matters.
export function newer(a, b) {
  if (a.time !== b.time) return a.time > b.time ? a : b;
  if (!a.deleted !== !b.deleted) return a.deleted ? b : a;
  return compareText(canonical(a), canonical(b)) >= 0 ? a : b;
}

// The time for a new change: later than the newest one seen for that entry, also when the clock is behind.
export function stamp(now, seen) {
  return seen === undefined || now > seen ? now : seen + 1;
}

// status: "ok", "newer" (made by a later version, leave it alone) or "unknown" (not a file of ours).
export function readFile(text) {
  const lines = text.replace(/^\uFEFF/, "").split("\n").map((l) => l.replace(/\r$/, ""));
  let header;
  try {
    header = JSON.parse(lines[0]);
  } catch {
    header = null;
  }
  const none = { entries: [], damaged: [] };
  if (!isObject(header) || header.format !== FORMAT || !Number.isSafeInteger(header.version) || header.version < 1) {
    return { status: "unknown", header: null, ...none };
  }
  if (header.version > VERSION) return { status: "newer", header, ...none };
  const found = new Map();
  const damaged = new Set();
  for (const line of lines.slice(1)) {
    if (line.trim() === "") continue;
    let entry = null;
    try {
      entry = JSON.parse(line);
    } catch {
      // Handled below: a line that is not JSON is a damaged one.
    }
    if (!isEntry(entry)) {
      damaged.add(line);
      continue;
    }
    const old = found.get(keyOf(entry));
    found.set(keyOf(entry), old ? newer(old, entry) : entry);
  }
  return { status: "ok", header, entries: sortEntries(found.values()), damaged: [...damaged].sort(compareText) };
}

export function sortEntries(entries) {
  return [...entries].sort((a, b) => compareText(a.kind, b.kind) || compareText(a.id, b.id));
}

function entryLine(e) {
  const { kind, id, time, ...rest } = e;
  return JSON.stringify({ kind, id, time, ...rest });
}

export function writeFile({ writer, time, entries, damaged = [] }) {
  const header = { format: FORMAT, version: VERSION, writer };
  if (time !== undefined) header.time = time;
  return [JSON.stringify(header), ...sortEntries(entries).map(entryLine), ...damaged].join("\n") + "\n";
}

// Merges any number of lists of entries. Deletes stay as marks.
export function mergeEntries(...lists) {
  const found = new Map();
  for (const list of lists) {
    for (const e of list) {
      const old = found.get(keyOf(e));
      found.set(keyOf(e), old ? newer(old, e) : e);
    }
  }
  return sortEntries(found.values());
}

export function mergeFiles(a, b) {
  return {
    entries: mergeEntries(a.entries, b.entries),
    damaged: [...new Set([...a.damaged, ...b.damaged])].sort(compareText),
  };
}
