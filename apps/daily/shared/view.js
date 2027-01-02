// Turns entries into what the pages show, and the settings file into entries. Pure functions.

import { isDate, inOrder, ORDER_STEP } from "./rules.js";

export const SETTINGS_FORMAT = "inktop-daily-settings";
export const SETTINGS_VERSION = 1;
export const WIDGETS = ["leetcode", "exercise", "reading", "calendar", "expenses", "notes", "weather"];
// Not on the lock screen unless someone wants it.
const NOT_ON_LOCK = ["expenses", "weather"];
export const CHOICES = { "week-start": ["monday", "sunday"], theme: ["phone", "light", "dark"] };
export const NAME_LIMIT = 60;
// The public name on LeetCode.
export const isUserName = (v) => typeof v === "string" && /^[A-Za-z0-9_-]{1,60}$/.test(v);

const isText = (v, limit) => typeof v === "string" && v.trim() !== "" && v.length <= limit;
const isFlag = (v) => typeof v === "boolean";

const READABLE = {
  note: (id, c) => isText(c.text, Infinity) && isFlag(c.done) && isFlag(c.archived) && Number.isSafeInteger(c.order),
  exercise: (id, c) => isDate(id) && isFlag(c.done),
  "exercise-reset": (id) => isDate(id),
  event: (id, c) => typeof c.name === "string" && typeof c.type === "string" && isDate(c.date) && ["never", "month", "year"].includes(c.repeat),
  "event-type": (id, c, symbols) => isText(c.name, Infinity) && Object.hasOwn(symbols, c.symbol) && Number.isSafeInteger(c.order),
  widget: (id, c) => isFlag(c.use),
  setting: (id, c) => (id === "leetcode-user" ? isUserName(c.value) : !Object.hasOwn(CHOICES, id) || CHOICES[id].includes(c.value)),
  layout: () => true,
};

// The example settings as entries of time 0: any real change, also one from a backup, is later and wins.
export function defaultEntries(example) {
  const entry = (kind, id, content) => ({ kind, id, time: 0, content });
  return [
    ...example.eventTypes.map(({ id, name, symbol }, i) => entry("event-type", id, { name, symbol, order: (i + 1) * ORDER_STEP })),
    ...WIDGETS.map((w) => entry("widget", w, { use: example.widgets[w], lock: example.lockScreen[w] })),
    entry("setting", "week-start", { value: example.weekStart }),
    entry("setting", "theme", { value: example.theme }),
  ];
}

// `entries` already holds the defaults. Entries of a kind we know but cannot use are counted, never dropped.
export function makeView(entries, symbols) {
  const view = { notes: [], archive: [], done: [], resets: [], events: [], types: [], widgets: {}, locks: {}, settings: {}, layouts: {}, unreadable: 0 };
  for (const e of entries) {
    if (e.deleted || !Object.hasOwn(READABLE, e.kind)) continue;
    if (!READABLE[e.kind](e.id, e.content, symbols)) {
      view.unreadable++;
      continue;
    }
    const item = { ...e.content, id: e.id };
    if (e.kind === "note") (item.archived ? view.archive : view.notes).push(item);
    if (e.kind === "exercise" && item.done) view.done.push(e.id);
    if (e.kind === "exercise-reset") view.resets.push(e.id);
    if (e.kind === "event") view.events.push(item);
    if (e.kind === "event-type") view.types.push(item);
    if (e.kind === "widget") {
      view.widgets[e.id] = item.use;
      view.locks[e.id] = isFlag(item.lock) ? item.lock : !NOT_ON_LOCK.includes(e.id);
    }
    if (e.kind === "setting") view.settings[e.id] = item.value;
    if (e.kind === "layout") view.layouts[e.id] = e.content;
  }
  view.notes = inOrder(view.notes);
  view.archive = inOrder(view.archive);
  view.types = inOrder(view.types);
  return view;
}

export function exportSettings(view) {
  const user = view.settings["leetcode-user"];
  return {
    format: SETTINGS_FORMAT,
    version: SETTINGS_VERSION,
    weekStart: view.settings["week-start"],
    theme: view.settings.theme,
    widgets: Object.fromEntries(WIDGETS.map((w) => [w, view.widgets[w] === true])),
    lockScreen: Object.fromEntries(WIDGETS.map((w) => [w, view.locks[w] === true])),
    ...(user && { leetcodeUser: user }),
    eventTypes: view.types.map(({ id, name, symbol }) => ({ id, name, symbol })),
  };
}

// { settings } or { problem: "unknown" | "newer" | text }. Every part may be missing, none may be wrong.
export function readSettings(text, symbols) {
  let s;
  try {
    s = JSON.parse(text);
  } catch {
    return { problem: "unknown" };
  }
  if (!s || s.format !== SETTINGS_FORMAT || !Number.isSafeInteger(s.version) || s.version < 1) return { problem: "unknown" };
  if (s.version > SETTINGS_VERSION) return { problem: "newer" };
  if ("weekStart" in s && !CHOICES["week-start"].includes(s.weekStart)) return { problem: "weekStart must be monday or sunday" };
  if ("theme" in s && !CHOICES.theme.includes(s.theme)) return { problem: "theme must be phone, light or dark" };
  if ("leetcodeUser" in s && !isUserName(s.leetcodeUser)) return { problem: "leetcodeUser may have letters, digits, _ and -" };
  for (const part of ["widgets", "lockScreen"]) {
    if (!(part in s)) continue;
    if (!s[part] || typeof s[part] !== "object" || Array.isArray(s[part])) return { problem: `${part} must be a list of names with true or false` };
    for (const [name, on] of Object.entries(s[part])) {
      if (!WIDGETS.includes(name)) return { problem: `there is no widget "${name.slice(0, 40)}"` };
      if (!isFlag(on)) return { problem: `${part}: ${name} must be true or false` };
    }
  }
  if ("eventTypes" in s) {
    if (!Array.isArray(s.eventTypes)) return { problem: "eventTypes must be a list" };
    const ids = new Set();
    for (const [i, t] of s.eventTypes.entries()) {
      const where = `event type ${i + 1}`;
      if (!t || !isText(t.name, NAME_LIMIT) || !t.name.isWellFormed()) return { problem: `${where} needs a name of at most ${NAME_LIMIT} characters` };
      if (!isText(t.id, 100) || !t.id.isWellFormed() || ids.has(t.id)) return { problem: `${where} needs an id of its own` };
      if (!Object.hasOwn(symbols, t.symbol)) return { problem: `${where} has a symbol Daily does not know` };
      ids.add(t.id);
    }
  }
  return { settings: s };
}

// The changes an import makes, only where something differs. Types that are not in the file stay.
export function settingsChanges(settings, view) {
  const changes = [];
  const set = (id, value) => {
    if (value !== undefined && view.settings[id] !== value) changes.push({ kind: "setting", id, content: { value } });
  };
  set("week-start", settings.weekStart);
  set("theme", settings.theme);
  set("leetcode-user", settings.leetcodeUser);
  for (const id of WIDGETS) {
    const old = { use: view.widgets[id], lock: view.locks[id] };
    const next = { use: settings.widgets?.[id] ?? old.use, lock: settings.lockScreen?.[id] ?? old.lock };
    if (next.use !== old.use || next.lock !== old.lock) changes.push({ kind: "widget", id, content: next });
  }
  let order = Math.max(0, ...view.types.map((t) => t.order));
  for (const t of settings.eventTypes ?? []) {
    const old = view.types.find((o) => o.id === t.id);
    const next = { name: t.name.trim(), symbol: t.symbol };
    if (old && old.name === next.name && old.symbol === next.symbol) continue;
    changes.push({ kind: "event-type", id: t.id, content: { ...next, order: old ? old.order : (order += ORDER_STEP) } });
  }
  return changes;
}
