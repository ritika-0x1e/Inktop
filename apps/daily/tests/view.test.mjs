import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import * as v from "../shared/view.js";
import { mergeEntries, isEntry } from "../shared/data.js";

const json = (name) => JSON.parse(readFileSync(new URL(`../shared/${name}`, import.meta.url), "utf8"));
const example = json("config.example.json");
const { symbols } = json("symbols.json");
const defaults = v.defaultEntries(example);
const empty = v.makeView(defaults, symbols);

test("the example settings are neutral, sound, and what a new user starts with", () => {
  assert.deepEqual(example.eventTypes.map((t) => t.name), ["Birthday", "Bill due", "Holiday", "Appointment"]);
  assert.ok(defaults.every(isEntry));
  assert.deepEqual(v.exportSettings(empty), example);
  assert.deepEqual(v.settingsChanges(v.readSettings(JSON.stringify(example), symbols).settings, empty), []);
  assert.deepEqual(Object.keys(symbols), ["dot", "dot-empty", "triangle", "triangle-empty", "square", "square-empty", "diamond", "diamond-empty", "plus", "star"]);
});

test("a deleted neutral type stays deleted, defaults never win", () => {
  const view = v.makeView(mergeEntries(defaults, [{ kind: "event-type", id: "holiday", time: 1, deleted: true }]), symbols);
  assert.deepEqual(view.types.map((t) => t.id), ["birthday", "bill-due", "appointment"]);
});

test("entries that cannot be used are counted, not shown, and do no harm", () => {
  const entry = (kind, id, content) => ({ kind, id, time: 1, content });
  const view = v.makeView([
    ...defaults,
    entry("note", "a", { text: 5, done: false, archived: false, order: 1 }),
    entry("event", "b", { name: "x", type: "birthday", date: "2026-02-30", repeat: "never" }),
    entry("event-type", "c", { name: "x", symbol: "constructor", hideOnLock: true, order: 1 }),
    entry("exercise", "yesterday", { done: true }),
    entry("setting", "theme", { value: "pink" }),
    entry("constructor", "d", {}),
    entry("from-later", "e", {}),
  ], symbols);
  assert.equal(view.unreadable, 5);
  assert.equal(view.settings.theme, "phone");
  assert.equal(view.types.length, 4);
});

test("settings: import what is right, refuse what is wrong", () => {
  const read = (extra) => v.readSettings(JSON.stringify({ format: "inktop-daily-settings", version: 1, ...extra }), symbols);
  assert.equal(v.readSettings("{", symbols).problem, "unknown");
  assert.equal(v.readSettings("null", symbols).problem, "unknown");
  assert.equal(read({ version: 2 }).problem, "newer");
  for (const bad of [
    { weekStart: "friday" }, { theme: 1 }, { widgets: [] }, { widgets: { games: true } }, { widgets: { notes: "yes" } }, { eventTypes: {} },
    { eventTypes: [null] }, { eventTypes: [{ id: "a", name: " ", symbol: "dot" }] }, { eventTypes: [{ id: "a", name: "A", symbol: "heart" }] },
    { eventTypes: [{ id: "a", name: "A", symbol: "dot" }, { id: "a", name: "B", symbol: "dot" }] }, { eventTypes: [{ id: "a", name: "x".repeat(61), symbol: "dot" }] },
  ]) assert.ok(read(bad).problem, JSON.stringify(bad));
  const { settings } = read({ widgets: { leetcode: true }, eventTypes: [{ id: "class", name: "Class", symbol: "star" }, { id: "holiday", name: "Day off", symbol: "diamond", hideOnLock: false }] });
  assert.deepEqual(v.settingsChanges(settings, empty).map((c) => [c.kind, c.id, c.content.name ?? c.content.use, c.content.hideOnLock]), [
    ["widget", "leetcode", true, undefined], ["event-type", "class", "Class", true], ["event-type", "holiday", "Day off", false],
  ]);
});
