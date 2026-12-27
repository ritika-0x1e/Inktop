import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import * as lay from "../shared/layout.js";

const json = (name) => JSON.parse(readFileSync(new URL(`../shared/${name}`, import.meta.url), "utf8"));
const rules = json("layout.json");
const all = Object.keys(rules.widgets);
const places = (l) => l.items.map((i) => [i.widget, i.x, i.y, i.w, i.h]);

for (const c of json("samples/layout.json")) {
  test(c.what, () => {
    let l = lay.startLayout(rules);
    for (const [call, ...args] of c.steps) l = lay[call](l, ...args, rules);
    assert.deepEqual(places(l), c.places);
    assert.equal(lay.checkLayout(l, rules), null);
  });
}

test("the widths are those of the design", () => {
  const widths = Object.fromEntries(all.map((w) => [w, Object.keys(rules.widgets[w].heights).map(Number)]));
  assert.deepEqual(widths, { leetcode: [3], exercise: [3], reading: [6, 9, 12], calendar: [8, 12], expenses: [4, 12], notes: [6, 12] });
  assert.equal(rules.columnGap, 18);
  assert.equal(rules.sideMargin, 56);
});

test("a damaged layout is rejected", () => {
  const broken = (change) => {
    const l = lay.startLayout(rules);
    change(l);
    return lay.checkLayout(l, rules);
  };
  assert.equal(broken(() => {}), null);
  for (const bad of [null, {}, [], "x", { items: [], off: [] }, { items: [null], off: [], weather: true }]) assert.ok(lay.checkLayout(bad, rules));
  assert.equal(broken((l) => (l.items[0].widget = "games")), "unknown widget");
  assert.equal(broken((l) => (l.items[0].widget = "constructor")), "unknown widget");
  assert.equal(broken((l) => l.off.push("notes")), "a widget twice");
  assert.equal(broken((l) => (l.items[0].x = 0.5)), "not a whole number");
  assert.equal(broken((l) => (l.items[0].w = 4)), "a width that is not allowed");
  assert.equal(broken((l) => (l.items[0].h = 9)), "a height that is not allowed");
  assert.equal(broken((l) => (l.items[2].x = 7)), "outside the screen");
  assert.equal(broken((l) => (l.items[5].h = 8)), "outside the screen");
  assert.equal(broken((l) => (l.items[1].x = 1)), "two widgets overlap");
});

test("whatever is done to it, the layout stays sound", () => {
  let l = lay.startLayout(rules);
  let seed = 11;
  const random = (n) => (seed = (seed * 48271) % 2147483647) % n;
  let refused = 0;
  for (let i = 0; i < 20000; i++) {
    const w = all[random(all.length)];
    const next = [
      () => lay.moveWidget(l, w, random(12), random(20), rules),
      () => lay.resizeWidget(l, w, 1 + random(12), 1 + random(14), rules),
      () => lay.turnOff(l, w, rules),
      () => lay.bringBack(l, w, rules),
      () => lay.layoutInUse(l, all.filter(() => random(4)), rules),
    ][random(5)]();
    if (!next) refused++;
    else {
      assert.equal(lay.checkLayout(next, rules), null, JSON.stringify(next));
      l = next;
    }
  }
  assert.ok(refused < 15000);
});

test("widgets not in use leave the layout and come back to their place", () => {
  const start = lay.startLayout(rules);
  const some = lay.layoutInUse(start, all.filter((w) => w !== "leetcode" && w !== "expenses"), rules);
  assert.deepEqual(places(some), [["exercise", 0, 0, 3, 3], ["reading", 3, 0, 9, 3], ["calendar", 0, 3, 12, 10], ["notes", 0, 13, 12, 7]]);
  assert.deepEqual(some.off, []);
  assert.deepEqual(places(lay.layoutInUse(some, all, rules)), places(start));
});

test("the columns fall between the thick stripes, and all stays on the screen", () => {
  assert.equal(lay.boxOf({ x: 1, y: 0, w: 3, h: 3 }, rules).left - rules.columnGap / 2, 128.5);
  for (const i of rules.start.items) {
    const b = lay.boxOf(i, rules);
    assert.ok(b.left >= 56 && b.left + b.width <= 1072 - 56 + 0.001 && b.top + b.height < 1360);
  }
});
