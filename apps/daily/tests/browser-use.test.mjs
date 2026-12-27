// Using the app as a person would: by tapping and typing.
import test, { after, before } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { launch } from "./chrome.mjs";
import { sampleBackup, sampleEntries } from "./sample.mjs";
import { makeSite, serve } from "./site.mjs";
import { readFile } from "../shared/data.js";

let browser, site, temp;
before(async () => {
  const { files } = makeSite();
  site = await serve(() => files);
  browser = await launch();
  temp = mkdtempSync(join(tmpdir(), "daily-use-"));
  writeFileSync(join(temp, "sample.txt"), sampleBackup());
});
after(async () => {
  await browser?.close();
  site?.server.close();
  rmSync(temp, { recursive: true });
});

const fresh = async (options) => {
  const context = await browser.context();
  const page = await context.page({ url: site.url, ...options });
  return { context, page };
};
const restore = async (page, file = "sample.txt") => {
  await page.go("settings");
  await page.file("#restore-file", join(temp, file));
  await page.see("In the file");
  await page.tap("Restore");
  await page.see("Restored.");
};
const addNote = async (page, text) => {
  await page.tap("Add");
  await page.type("#text", text);
  await page.tap("Save");
  await page.until(() => location.hash === "#/notes" && Boolean(document.querySelector(".notes")));
};
const noteTexts = (page) => page.run(() => [...document.querySelectorAll(".notes .text")].map((e) => e.textContent));
const kept = (page) => page.run(() => new Promise((resolve) => {
  indexedDB.open("inktop-daily-data").onsuccess = (e) => {
    e.target.result.transaction("entries").objectStore("entries").getAll().onsuccess = (r) => {
      e.target.result.close();
      resolve(r.target.result);
    };
  };
}));
const saved = async (folder) => {
  for (let i = 0; i < 200; i++) {
    const done = readdirSync(folder).filter((f) => !f.endsWith(".crdownload"));
    if (done.length && readFileSync(join(folder, done[0])).length) return { name: done[0], text: readFileSync(join(folder, done[0]), "utf8") };
    await new Promise((r) => setTimeout(r, 25));
  }
  throw new Error("nothing was downloaded");
};

test("notes: add, done, edit, archive, put back, delete", async () => {
  const { context, page } = await fresh();
  await page.tap(".tile.notes");
  await addNote(page, "First");
  await addNote(page, "Second");
  assert.deepEqual(await noteTexts(page), ["First", "Second"]);
  await page.tap("Change: First");
  await page.tap("Done");
  await page.until(() => document.querySelector(".note.done s")?.textContent === "First");
  assert.deepEqual(await noteTexts(page), ["First", "Second"], "a done note keeps its place");
  await page.tap("Change: Second");
  await page.tap("Edit");
  await page.type("#text", "Second, longer");
  await page.tap("Save");
  await page.see("Second, longer");
  await page.tap("Back");
  await page.until(() => Boolean(document.querySelector(".home")));
  assert.deepEqual(await page.run(() => [...document.querySelectorAll(".short-notes li")].map((e) => e.textContent)), ["Second, longer"], "the home shows open notes only");
  await page.tap(".tile.notes");
  await page.tap("Change: First");
  await page.tap("Not done");
  await page.until(() => !document.querySelector(".note.done"));
  await page.tap("Change: First");
  await page.tap("Archive");
  await page.until(() => document.querySelectorAll(".note").length === 1);
  await page.tap("Archive");
  await page.tap("Put back: First");
  await page.see("The archive is empty");
  await page.tap("Back");
  assert.deepEqual(await noteTexts(page), ["First", "Second, longer"], "it comes back to its old place");
  await page.tap("Change: First");
  await page.tap("Delete");
  await page.tap("Cancel");
  assert.equal((await noteTexts(page)).length, 2);
  await page.tap("Change: First");
  await page.tap("Delete");
  await page.see("Delete this note?");
  await page.tap("Delete");
  await page.until(() => document.querySelectorAll(".note").length === 1);
  const marks = (await kept(page)).filter((e) => e.deleted);
  assert.equal(marks.length, 1);
  assert.ok(!("content" in marks[0]), "the text of a deleted note is gone");
  assert.deepEqual(page.errors, []);
  await context.close();
});

test("notes: an empty one is not saved, Cancel keeps nothing", async () => {
  const { context, page } = await fresh();
  await page.go("notes");
  await page.tap("Add");
  await page.type("#text", "   ");
  await page.tap("Save");
  await page.see("Write something first.");
  await page.type("#text", "Not this one");
  await page.tap("Cancel");
  await page.see("Nothing here yet");
  await context.close();
});

test("notes: the bar opens under the note, and above it on the last visible line", async () => {
  const { context, page } = await fresh({ height: 420 });
  await restore(page);
  await page.go("notes");
  const where = () => page.run(() => {
    const bar = document.querySelector(".note-bar").getBoundingClientRect();
    const row = document.querySelector(".note-bar").parentElement.getBoundingClientRect();
    return { under: bar.top >= row.bottom, above: bar.bottom <= row.top, covered: bar.bottom > document.querySelector(".bottom-bar").getBoundingClientRect().top };
  });
  await page.run(() => scrollTo(0, 200));
  await page.tap("Change: Return the ladder");
  assert.deepEqual(await where(), { under: true, above: false, covered: false });
  await page.run(() => {
    const row = document.querySelector('[data-id="n5"]').getBoundingClientRect();
    scrollBy(0, row.bottom - document.querySelector(".bottom-bar").getBoundingClientRect().top + 4);
    document.querySelector('[data-id="n5"] .margin').click();
  });
  assert.deepEqual(await where(), { under: false, above: true, covered: false });
  await page.tap(".sheet h1");
  assert.equal(await page.run(() => document.querySelector(".note-bar")), null, "a tap elsewhere closes it");
  await context.close();
});

test("notes: order by dragging and by keyboard, and it stays", async () => {
  const { context, page } = await fresh();
  await page.go("notes");
  for (const text of ["A", "B", "C", "D"]) await addNote(page, text);
  const line = await page.run(() => document.querySelector(".note").offsetHeight);
  await page.drag(".note:nth-child(1) .grip", 0, line * 2.3);
  await page.until(() => document.querySelector(".notes").innerText.replace(/\s+/g, "") === "BCAD");
  await page.drag(".note:nth-child(4) .grip", 0, -line * 4);
  await page.until(() => document.querySelector(".notes").innerText.replace(/\s+/g, "") === "DBCA");
  await page.run(() => document.querySelector(".note:nth-child(2) .grip").focus());
  await page.key("ArrowDown");
  await page.until(() => document.querySelector(".notes").innerText.replace(/\s+/g, "") === "DCBA");
  assert.equal(await page.run(() => document.activeElement.closest(".note")?.innerText.trim()), "B", "the focus goes with the note");
  await page.key("ArrowDown");
  await page.until(() => document.querySelector(".notes").innerText.replace(/\s+/g, "") === "DCAB");
  await page.open(site.url + "?again#/notes");
  assert.deepEqual(await noteTexts(page), ["D", "C", "A", "B"]);
  assert.deepEqual(page.errors, []);
  await context.close();
});

test("text that looks like HTML stays text, everywhere", async () => {
  const { context, page } = await fresh();
  const nasty = '<img src=x onerror="window.hit=1"><script>window.hit=1</script>&amp;';
  const entries = sampleEntries();
  entries.push({ kind: "event-type", id: '"><b>/#?%', time: 5, content: { name: nasty, symbol: "star", hideOnLock: false, order: 1 } });
  entries.push({ kind: "event", id: "<i>/#?%", time: 5, content: { name: nasty, type: '"><b>/#?%', date: "2026-12-27", repeat: "never" } });
  entries.push({ kind: "note", id: "<u>/#?%", time: 5, content: { text: nasty, done: false, archived: false, order: 1 } });
  entries.push({ kind: "note", id: "in-archive", time: 5, content: { text: nasty, done: false, archived: true, order: 1 } });
  writeFileSync(join(temp, "nasty.txt"), sampleBackup(entries, [nasty]));
  await restore(page, "nasty.txt");
  for (const route of ["", "notes", "notes/archive", "calendar", "types", "event/new/2026-12-27", "dashboard", "settings"]) {
    await page.go(route);
    assert.deepEqual(await page.run(() => [window.hit ?? 0, document.querySelectorAll("img, #app script, #app u, #app i:not(.guides i)").length]), [0, 0], route);
  }
  await page.go("notes");
  assert.equal((await noteTexts(page))[0], nasty);
  await page.tap("Change: <img");
  await page.tap("Edit");
  assert.equal(await page.until(() => document.querySelector("#text")?.value), nasty, "ids with odd characters can be opened");
  await page.go("calendar/2026-12-27");
  await page.tap(".event");
  assert.equal(await page.until(() => document.querySelector("#name")?.value), nasty);
  assert.deepEqual(page.errors, []);
  await context.close();
});

test("exercise: today, another day, reset, and no day of the future", async () => {
  const { context, page } = await fresh();
  await page.tap(".tile.exercise");
  assert.equal(await page.run(() => document.querySelectorAll(".square").length), 30);
  assert.equal(await page.run(() => [...document.querySelectorAll(".square")].at(-1).getAttribute("aria-label")), "27 December, today", "the last day is today");
  const streak = () => page.run(() => document.querySelector(".big-number b").textContent);
  await page.tap("26 December");
  await page.tap("25 December");
  await page.until(() => document.querySelector(".big-number b").textContent === "2");
  await page.tap("Done today");
  await page.until(() => document.querySelector(".big-number b").textContent === "3");
  await page.see("3 of 27");
  await page.tap("Reset streak");
  await page.tap("Cancel");
  assert.equal(await streak(), "3");
  await page.tap("Reset streak");
  await page.see("it will say 1");
  await page.tap("Reset");
  await page.until(() => document.querySelector(".big-number b").textContent === "1");
  assert.equal(await page.run(() => document.querySelectorAll(".square.on").length), 3, "the history stays");
  await page.tap("Done today");
  await page.until(() => document.querySelector(".big-number b").textContent === "0");
  assert.deepEqual(page.errors, []);
  await context.close();
});

test("midnight: the page turns to the new day, and a late tap marks nothing", async () => {
  const { context, page } = await fresh({ now: "2026-12-31T23:59:50" });
  await page.go("exercise");
  await page.tap("Done today");
  await page.until(() => document.querySelector(".big-number b").textContent === "1");
  await page.run(() => window.setClock("2027-01-01T00:00:05"));
  await page.tap("Done today");
  await page.see("A new day has begun");
  await page.until(() => document.querySelector(".square.now").getAttribute("aria-label") === "1 January, today");
  assert.equal(await page.run(() => document.querySelector(".big-number b").textContent), "1", "yesterday still counts");
  assert.deepEqual((await kept(page)).map((e) => [e.id, e.content.done]), [["2026-12-31", true]]);
  await page.go("");
  await page.run(() => { window.setClock("2027-01-02T08:00:00"); document.dispatchEvent(new Event("visibilitychange")); });
  await page.see("Saturday");
  await context.close();
});

test("midnight: a form that is open keeps what was typed", async () => {
  const { context, page } = await fresh({ now: "2026-12-31T23:59:50" });
  await page.go("notes/new");
  await page.type("#text", "Half a thought");
  await page.run(() => { window.setClock("2027-01-01T00:00:05"); document.dispatchEvent(new Event("visibilitychange")); });
  assert.equal(await page.run(() => document.querySelector("#text").value), "Half a thought");
  await context.close();
});

test("calendar: add, repeat, edit, delete, change month, week start", async () => {
  const { context, page } = await fresh();
  await page.tap(".tile.calendar");
  await page.tap("31 December");
  await page.tap("Add event");
  await page.type("#name", "Rent");
  await page.tap("Bill due");
  await page.tap("Every month");
  await page.see("In shorter months it falls on the last day.");
  assert.equal(await page.run(() => document.querySelector("#date").value), "2026-12-31", "the chosen day is filled in");
  await page.tap("Save");
  await page.until(() => location.hash === "#/calendar/2026-12-31" && Boolean(document.querySelector(".event")));
  await page.tap("Next month");
  await page.tap("Next month");
  await page.see("28 Feb");
  await page.tap("Back to this month");
  await page.tap(".event");
  await page.type("#name", "Rent, new");
  await page.tap("Every year");
  await page.set("#date", "2028-02-29");
  await page.see("In other years it falls on 28 February.");
  await page.tap("Save");
  await page.see("Nothing this month.");
  await page.go("calendar/2029-02");
  await page.see("28 Feb");
  await page.see("Rent, new");
  await page.tap(".event");
  await page.tap("Delete event");
  await page.see("every month and year");
  await page.tap("Delete");
  await page.see("Nothing this month.");
  await page.go("settings");
  await page.tap("Sunday");
  await page.go("calendar");
  assert.equal(await page.run(() => document.querySelector(".names span").textContent), "Sun");
  assert.deepEqual(page.errors, []);
  await context.close();
});

test("event types: an own one starts hidden, one in use asks about its events", async () => {
  const { context, page } = await fresh();
  await restore(page);
  await page.go("calendar");
  await page.tap("Types");
  await page.tap("New type");
  assert.equal(await page.until(() => document.querySelector("[role=switch]")?.checked), true);
  await page.type("#name", "Class");
  await page.tap(".choice input[aria-label='Empty diamond']");
  await page.tap("Save");
  await page.see("Class");
  await page.tap("Holiday");
  await page.tap("Delete type");
  await page.see("2 events use this type");
  await page.tap("Delete type");
  await page.see("Choose one first.");
  await page.tap("Class");
  await page.tap("Delete type");
  await page.until(() => location.hash === "#/types" && !document.body.innerText.includes("Holiday"));
  let all = await kept(page);
  const own = all.find((e) => e.content?.name === "Class").id;
  assert.deepEqual(all.filter((e) => ["e3", "e4"].includes(e.id)).map((e) => e.content.type), [own, own]);
  await page.tap("Class");
  await page.tap("Delete type");
  await page.tap("Delete them too");
  await page.tap("Delete type");
  await page.until(() => location.hash === "#/types" && !document.body.innerText.includes("Class"));
  all = await kept(page);
  assert.deepEqual(all.filter((e) => ["e3", "e4"].includes(e.id)).map((e) => e.deleted), [true, true]);
  assert.deepEqual(page.errors, []);
  await context.close();
});

test("the browser's own back button, and Back after a reload", async () => {
  const { context, page } = await fresh();
  const at = (hash) => page.until((h) => location.hash.replace("#/", "") === h && true, hash);
  await page.tap(".tile.calendar");
  await page.tap("Types");
  await page.tap("Birthday");
  await page.run(() => history.back());
  await at("types");
  await page.see("Event types");
  await page.run(() => history.back());
  await at("calendar");
  await page.tap("Next month");
  await page.tap("Next month");
  await page.run(() => history.back());
  await page.until(() => Boolean(document.querySelector(".home")), "months are not steps back");
  await page.tap(".tile.notes");
  await page.tap("Archive");
  await page.call("Page.reload");
  await page.ready();
  await page.tap("Back");
  await at("notes");
  await page.open(site.url + "?direct#/types/new");
  await page.tap("Cancel");
  await at("types");
  await page.go("notes");
  await addNote(page, "To delete");
  await page.tap("Change: To delete");
  await page.tap("Delete");
  await page.see("Delete this note?");
  await page.run(() => history.back());
  await page.until(() => !document.querySelector("dialog"), "a question goes away with its page");
  for (const odd of ["nothing/here", "notes/edit/none", "calendar/9999-99", "types/edit/%E0%A4%A"]) {
    await page.run((r) => { location.hash = "#/" + r; }, odd);
    await page.until(() => Boolean(document.querySelector("main")));
  }
  assert.deepEqual(page.errors, []);
  await context.close();
});

test("widgets and look: off means off the home, the choice is there at the next opening", async () => {
  const { context, page } = await fresh();
  const tiles = () => page.run(() => [...document.querySelectorAll(".tile")].map((t) => t.classList[1]));
  assert.deepEqual(await tiles(), ["exercise", "calendar", "notes"]);
  await page.go("settings");
  await page.tap("LeetCode");
  await page.tap("Expenses");
  await page.tap("Exercise");
  await page.tap("Dark");
  await page.until(() => document.documentElement.className === "dark");
  await page.go("");
  assert.deepEqual(await tiles(), ["leetcode", "calendar", "expenses", "notes"]);
  await page.see("Not connected yet");
  await page.tap(".tile.leetcode");
  await page.see("What is missing");
  await page.call("Page.reload");
  await page.ready();
  assert.equal(await page.run(() => document.documentElement.className), "dark");
  await context.close();
});

test("back up, and restore into an empty app: the same data", async () => {
  const one = await fresh();
  const folder = mkdtempSync(join(temp, "down-"));
  await one.context.downloads(folder);
  writeFileSync(join(temp, "with-damage.txt"), sampleBackup(sampleEntries(), ["a broken line"]));
  await restore(one.page, "with-damage.txt");
  await one.page.see("1 line could not be read");
  await one.page.go("notes");
  await one.page.tap("Change: Call the electrician");
  await one.page.tap("Delete");
  await one.page.see("Delete this note?");
  await one.page.tap("Delete");
  await one.page.until(() => !document.body.innerText.includes("electrician"));
  await one.page.go("settings");
  await one.page.tap("Back up");
  const file = await saved(folder);
  assert.equal(file.name, "inktop-daily-backup-2026-12-27.txt");
  const two = await fresh();
  writeFileSync(join(temp, "from-one.txt"), file.text);
  await two.page.go("settings");
  await two.page.file("#restore-file", join(temp, "from-one.txt"));
  await two.page.see("7 notes, 2 in the archive");
  await two.page.tap("Cancel");
  assert.equal((await kept(two.page)).length, 0, "looking changes nothing");
  await restore(two.page, "from-one.txt");
  assert.deepEqual(await kept(two.page), await kept(one.page));
  // The older backup brings nothing back.
  await two.page.file("#restore-file", join(temp, "with-damage.txt"));
  await two.page.see("Changed here since, stays as it is: 1");
  await two.page.tap("Restore");
  await two.page.go("notes");
  assert.ok(!(await noteTexts(two.page)).includes("Call the electrician"));
  assert.deepEqual([...one.page.errors, ...two.page.errors], []);
  assert.equal(readFile(file.text).damaged[0], "a broken line");
  await one.context.close();
  await two.context.close();
});

test("files that are not ours or too new change nothing", async () => {
  const { context, page } = await fresh();
  await page.go("settings");
  for (const [name, text, input, answer] of [
    ["a.txt", "hello", "#restore-file", "This is not a backup of Daily"],
    ["b.txt", '{"format":"inktop-daily","version":99}\n', "#restore-file", "from a newer version of Daily"],
    ["c.json", "{", "#import-file", "This is not a settings file"],
    ["d.json", '{"format":"inktop-daily-settings","version":99}', "#import-file", "from a newer version of Daily"],
    ["e.json", '{"format":"inktop-daily-settings","version":1,"theme":"pink"}', "#import-file", "theme must be"],
  ]) {
    writeFileSync(join(temp, name), text);
    await page.file(input, join(temp, name));
    await page.see(answer);
  }
  assert.equal((await kept(page)).length, 0);
  await context.close();
});

test("settings: export, change, import again", async () => {
  const { context, page } = await fresh();
  const folder = mkdtempSync(join(temp, "down-"));
  await context.downloads(folder);
  await page.go("settings");
  await page.tap("Export settings");
  const { text } = await saved(folder);
  assert.deepEqual(JSON.parse(text), JSON.parse(readFileSync(new URL("../shared/config.example.json", import.meta.url), "utf8")));
  await page.tap("Sunday");
  writeFileSync(join(temp, "s.json"), text);
  await page.file("#import-file", join(temp, "s.json"));
  await page.see("Week starts on Monday");
  await page.tap("Use");
  await page.until(() => document.querySelector('input[value="monday"]').checked);
  await context.close();
});

test("two open pages: a change in one shows in the other", async () => {
  const { context, page } = await fresh();
  const other = await context.page({ url: site.url + "#/notes" });
  await page.call("Page.bringToFront");
  await page.go("notes");
  await addNote(page, "Seen twice");
  await other.see("Seen twice");
  await other.call("Page.bringToFront");
  await other.go("notes/new");
  await other.type("#text", "Being typed");
  await page.call("Page.bringToFront");
  await addNote(page, "Another");
  await other.call("Page.bringToFront");
  assert.equal(await other.run(() => document.querySelector("#text").value), "Being typed");
  await other.tap("Save");
  await other.until(() => document.querySelectorAll(".note").length === 3);
  await context.close();
});
