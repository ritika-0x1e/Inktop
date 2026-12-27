// The editor of the Kindle's dashboard.
import test, { after, before } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { launch } from "./chrome.mjs";
import { sampleBackup, sampleEntries } from "./sample.mjs";
import { makeSite, serve } from "./site.mjs";

let browser, site, temp;
before(async () => {
  const { files } = makeSite();
  site = await serve(() => files);
  browser = await launch();
  temp = mkdtempSync(join(tmpdir(), "daily-dashboard-"));
});
after(async () => {
  await browser?.close();
  site?.server.close();
  rmSync(temp, { recursive: true });
});

const open = async (entries = sampleEntries(), options = {}) => {
  const context = await browser.context();
  const page = await context.page({ url: site.url, ...options });
  writeFileSync(join(temp, "b.txt"), sampleBackup(entries));
  await page.go("settings");
  await page.file("#restore-file", join(temp, "b.txt"));
  await page.see("In the file");
  await page.tap("Restore");
  await page.see("Restored.");
  await page.go("dashboard");
  return { context, page };
};
// The widgets from top to bottom, with their width in columns.
const widgets = (page) => page.run(() => [...document.querySelectorAll(".area")].map((a) => a.dataset.widget + " " + a.getAttribute("aria-label").match(/, (\d+) of/)[1]).join(", "));
const until = (page, wanted) => page.until((w) => [...document.querySelectorAll(".area")].map((a) => a.dataset.widget + " " + a.getAttribute("aria-label").match(/, (\d+) of/)[1]).join(", ") === w, wanted);
const START = "exercise 3, reading 9, calendar 12, notes 12";

test("the preview has the Kindle's shape, the phone's data and no hidden types", async () => {
  const { context, page } = await open();
  assert.equal(await widgets(page), START);
  const shape = await page.run(() => { const b = document.querySelector(".kindle").getBoundingClientRect(); return b.width / b.height; });
  assert.ok(Math.abs(shape - 1072 / 1448) < 0.001);
  assert.equal(await page.run(() => document.querySelectorAll(".kindle .day .symbol").length), 6, "the star of the hidden type is left out");
  assert.ok(!(await page.run(() => document.querySelector(".kindle").textContent)).includes("Dentist"), "no names of events");
  assert.equal(await page.run(() => document.querySelector(".stage + *") && [...document.querySelectorAll("button")].find((b) => b.innerText === "Send to Kindle").disabled), true);
  await page.see("Connect a Kindle first");
  await context.close();
});

test("hold to move, a short touch only scrolls, and the draft stays", async () => {
  const { context, page } = await open();
  await page.drag(".area[data-widget=notes]", 0, -160);
  assert.equal(await widgets(page), START, "without holding nothing moves");
  await page.run(() => scrollTo(0, 0));
  await page.tap(".area[data-widget=calendar]");
  await page.drag(".area[data-widget=notes]", 0, -160, { hold: 450, look: async () => {
    assert.notEqual(await page.run(() => getComputedStyle(document.querySelector(".guides")).display), "none", "guides only while moving");
    assert.equal(await page.run(() => document.querySelectorAll(".area.chosen").length), 1, "only the moved one has a frame");
  } });
  await until(page, "exercise 3, reading 9, notes 12, calendar 12");
  assert.equal(await page.run(() => getComputedStyle(document.querySelector(".guides")).display), "none");
  await page.call("Page.reload");
  await page.ready();
  await until(page, "exercise 3, reading 9, notes 12, calendar 12");
  await page.tap("Reset");
  await page.tap("Reset");
  await until(page, START);
  assert.deepEqual(page.errors, []);
  await context.close();
});

test("resize by the corner, turn off and bring back", async () => {
  const { context, page } = await open();
  await page.tap(".area[data-widget=calendar]");
  await page.drag(".corner", -110, 0);
  await until(page, "exercise 3, reading 9, calendar 8, notes 12");
  await page.tap(".area[data-widget=exercise]");
  await page.tap("Turn off Exercise");
  await until(page, "reading 12, calendar 8, notes 12");
  await page.tap("+ Exercise");
  await until(page, "exercise 3, reading 9, calendar 8, notes 12");
  await page.tap("Weather off");
  await page.until(() => !document.querySelector(".k-weather"));
  await page.tap("+ Weather");
  await page.until(() => Boolean(document.querySelector(".k-weather")));
  await page.tap("Show dark");
  assert.equal(await page.run(() => document.querySelector(".stage").classList.contains("dark") && document.documentElement.className), "light");
  assert.deepEqual(page.errors, []);
  await context.close();
});

test("the same with a keyboard", async () => {
  const { context, page } = await open();
  const focus = (w) => page.run((n) => document.querySelector(`.area[data-widget=${n}]`).focus(), w);
  await focus("notes");
  await page.key("ArrowUp");
  await until(page, "exercise 3, reading 9, notes 12, calendar 12");
  assert.equal(await page.run(() => document.activeElement.dataset.widget), "notes");
  await focus("calendar");
  await page.key("ArrowLeft", true);
  await until(page, "exercise 3, reading 9, notes 12, calendar 8");
  await focus("exercise");
  await page.key("Delete");
  await until(page, "reading 12, notes 12, calendar 8");
  await context.close();
});

test("widgets switched on in Settings take their place, those off are not there", async () => {
  const { context, page } = await open();
  await page.go("settings");
  await page.tap("LeetCode");
  await page.tap("Expenses");
  await page.go("dashboard");
  assert.equal(await widgets(page), "leetcode 3, exercise 3, reading 6, calendar 8, expenses 4, notes 12");
  await context.close();
});

test("a damaged draft gives the start layout and says so", async () => {
  const bad = { items: [{ widget: "games", x: 0, y: 0, w: 3, h: 3 }], off: [], weather: true };
  const { context, page } = await open([...sampleEntries(), { kind: "layout", id: "draft", time: 5, content: bad }]);
  await page.see("The saved draft was damaged");
  assert.equal(await widgets(page), START);
  await context.close();
});

test("as many notes as fit, and one that is too long ends in dots", async () => {
  const note = (id, text, order) => ({ kind: "note", id, time: 5, content: { text, done: false, archived: false, order } });
  const many = await open(Array.from({ length: 40 }, (_, i) => note("n" + i, "Note number " + i, i)));
  const inside = (page) => page.run(() => {
    const panel = document.querySelector(".panel.notes").getBoundingClientRect();
    const items = [...document.querySelectorAll(".panel.notes li")];
    return { n: items.length, fits: items.at(-1).getBoundingClientRect().bottom <= panel.bottom, cut: Boolean(document.querySelector(".cut")) };
  });
  const a = await inside(many.page);
  assert.ok(a.n > 3 && a.n < 12 && a.fits && !a.cut, JSON.stringify(a));
  await many.context.close();
  const long = await open([note("n", "A very long note about nothing. ".repeat(80), 1), note("m", "Next", 2)]);
  assert.deepEqual(await inside(long.page), { n: 1, fits: true, cut: true });
  await long.context.close();
});
