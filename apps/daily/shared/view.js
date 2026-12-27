// Turns entries into what the pages show, and the settings file into entries. Pure functions.

import { isDate, inOrder, ORDER_STEP } from "./rules.js";

export const SETTINGS_FORMAT = "inktop-daily-settings";
export const SETTINGS_VERSION = 1;
export const WIDGETS = ["leetcode", "exercise", "calendar", "expenses", "notes"];
export const CHOICES = { "week-start": ["monday", "sunday"], theme: ["phone", "light", "dark"] };
export const NAME_LIMIT = 60;

const isText = (v, limit) => typeof v === "string" && v.trim() !== "" && v.length <= limit;
const isFlag = (v) => typeof v === "boolean";

const READABLE = {
  note: (id, c) => isText(c.text, Infinity) && isFlag(c.done) && isFlag(c.archived) && Number.isSafeInteger(c.order),
  exercise: (id, c) => isDate(id) && isFlag(c.done),
  "exercise-reset": (id) => isDate(id),
  event: (id, c) => typeof c.name === "string" && typeof c.type === "string" && isDate(c.date) && ["never", "month", "year"].includes(c.repeat),
  "event-type": (id, c, symbols) =>
    isText(c.name, Infinity) && Object.hasOwn(symbols, c.symbol) && isFlag(c.hideOnLock) && Number.isSafeInteger(c.order),
  widget: (id, c) => isFlag(c.use),
  setting: (id, c) => !Object.hasOwn(CHOICES, id) || CHOICES[id].includes(c.value),
  layout: () => true,
};

// The example settings as entries of time 0: any real change, also one from a backup, is later and wins.
export function defaultEntries(example) {
  const entry = (kind, id, content) => ({ kind, id, time: 0, content });
  return [
    ...example.eventTypes.map(({ id, name, symbol, hideOnLock }, i) =>
      entry("event-type", id, { name, symbol, hideOnLock, order: (i + 1) * ORDER_STEP })),
    ...WIDGETS.map((w) => entry("widget", w, { use: example.widgets[w] })),
    entry("setting", "week-start", { value: example.weekStart }),
    entry("setting", "theme", { value: example.theme }),
  ];
}

// `entries` already holds the defaults. Entries of a kind we know but cannot use are counted, never dropped.
export function makeView(entries, symbols) {
  const view = { notes: [], archive: [], done: [], resets: [], events: [], types: [], widgets: {}, settings: {}, layouts: {}, unreadable: 0 };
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
    if (e.kind === "widget") view.widgets[e.id] = item.use;
    if (e.kind === "setting") view.settings[e.id] = item.value;
    if (e.kind === "layout") view.layouts[e.id] = e.content;
  }
  view.notes = inOrder(view.notes);
  view.archive = inOrder(view.archive);
  view.types = inOrder(view.types);
  return view;
}

export function exportSettings(view) {
  return {
    format: SETTINGS_FORMAT,
    version: SETTINGS_VERSION,
    weekStart: view.settings["week-start"],
    theme: view.settings.theme,
    widgets: Object.fromEntries(WIDGETS.map((w) => [w, view.widgets[w] === true])),
    eventTypes: view.types.map(({ id, name, symbol, hideOnLock }) => ({ id, name, symbol, hideOnLock })),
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
  if ("widgets" in s) {
    if (!s.widgets || typeof s.widgets !== "object" || Array.isArray(s.widgets)) return { problem: "widgets must be a list of names with true or false" };
    for (const [name, use] of Object.entries(s.widgets)) {
      if (!WIDGETS.includes(name)) return { problem: `there is no widget "${name.slice(0, 40)}"` };
      if (!isFlag(use)) return { problem: `widget ${name} must be true or false` };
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
      if ("hideOnLock" in t && !isFlag(t.hideOnLock)) return { problem: `${where}: hideOnLock must be true or false` };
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
  for (const [id, use] of Object.entries(settings.widgets ?? {})) {
    if (view.widgets[id] !== use) changes.push({ kind: "widget", id, content: { use } });
  }
  let order = Math.max(0, ...view.types.map((t) => t.order));
  for (const t of settings.eventTypes ?? []) {
    const old = view.types.find((o) => o.id === t.id);
    // A type from someone's own file is hidden unless the file says otherwise, like one made in the app.
    const next = { name: t.name.trim(), symbol: t.symbol, hideOnLock: t.hideOnLock ?? old?.hideOnLock ?? true };
    if (old && old.name === next.name && old.symbol === next.symbol && old.hideOnLock === next.hideOnLock) continue;
    changes.push({ kind: "event-type", id: t.id, content: { ...next, order: old ? old.order : (order += ORDER_STEP) } });
  }
  return changes;
}
