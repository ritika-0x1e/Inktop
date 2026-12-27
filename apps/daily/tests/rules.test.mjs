import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import * as rules from "../shared/rules.js";

const cases = JSON.parse(readFileSync(new URL("../shared/samples/rules.json", import.meta.url), "utf8"));
for (const c of cases) test(c.what, () => assert.deepEqual(rules[c.call](...c.in), c.out));

test("calendar arithmetic agrees with a real calendar for 400 years", () => {
  let date = "1900-01-01";
  for (let ms = Date.UTC(1900, 0, 1); ms < Date.UTC(2300, 0, 1); ms += 86400000) {
    const real = new Date(ms);
    assert.equal(date, real.toISOString().slice(0, 10));
    assert.equal(rules.weekday(date), (real.getUTCDay() + 6) % 7);
    date = rules.addDays(date, 1);
  }
});

test("days that do not exist are refused", () => {
  for (const d of ["2026-02-29", "2026-13-01", "2026-00-10", "2026-04-31", "2026-1-1", "", null, 20261227, "0000-01-01"]) assert.equal(rules.isDate(d), false, String(d));
  for (const d of ["2028-02-29", "2000-02-29", "2026-12-31"]) assert.equal(rules.isDate(d), true, d);
});

test("the day comes from the wall clock, over midnight, time zones and summer time", () => {
  const before = process.env.TZ;
  const day = (zone, iso) => {
    process.env.TZ = zone;
    return rules.localDate(new Date(iso));
  };
  try {
    assert.equal(day("Asia/Kolkata", "2026-12-27T18:29:59Z"), "2026-12-27");
    assert.equal(day("Asia/Kolkata", "2026-12-27T18:30:00Z"), "2026-12-28");
    assert.equal(day("Pacific/Kiritimati", "2026-12-27T10:00:00Z"), "2026-12-28");
    assert.equal(day("Pacific/Pago_Pago", "2026-12-27T10:59:59Z"), "2026-12-26");
    // The clocks change on 29 March and 25 October 2026 in Berlin: 23 and 25 hours, still one day each.
    assert.equal(day("Europe/Berlin", "2026-03-28T22:59:59Z"), "2026-03-28");
    assert.equal(day("Europe/Berlin", "2026-03-28T23:00:00Z"), "2026-03-29");
    assert.equal(day("Europe/Berlin", "2026-03-29T22:00:00Z"), "2026-03-30");
    assert.equal(day("Europe/Berlin", "2026-10-25T22:59:59Z"), "2026-10-25");
    assert.equal(day("Europe/Berlin", "2026-10-25T23:00:00Z"), "2026-10-26");
    for (const zone of ["Europe/Berlin", "America/New_York", "Asia/Kolkata", "Pacific/Apia"]) {
      process.env.TZ = zone;
      assert.equal(rules.streak(["2026-03-28", "2026-03-29", "2026-03-30"], [], "2026-03-30"), 3);
      assert.equal(rules.streak(["2026-10-24", "2026-10-25", "2026-10-26"], [], "2026-10-26"), 3);
    }
  } finally {
    if (before === undefined) delete process.env.TZ;
    else process.env.TZ = before;
  }
});

test("moving notes about always gives the order asked for", () => {
  let list = ["a", "b", "c", "d", "e"].map((id, i) => ({ id, order: (i + 1) * rules.ORDER_STEP }));
  let ids = list.map((n) => n.id);
  let seed = 3;
  const random = (n) => (seed = (seed * 48271) % 2147483647) % n;
  for (let i = 0; i < 3000; i++) {
    const id = ids[random(5)];
    const to = random(5);
    const changes = rules.moveInOrder(list, id, to);
    list = list.map((n) => ({ ...n, ...changes.find((c) => c.id === n.id) }));
    ids = ids.filter((x) => x !== id).toSpliced(to, 0, id);
    assert.deepEqual(rules.inOrder(list).map((n) => n.id), ids);
  }
});
