// Offline, updates, and storage that does not work.
import test, { after, before } from "node:test";
import assert from "node:assert/strict";
import { launch } from "./chrome.mjs";
import { makeSite, serve } from "./site.mjs";

const one = makeSite();
// Another version: the stylesheet, a script and the page's title bar differ.
const two = makeSite((files) => {
  files.set("app.css", Buffer.concat([files.get("app.css"), Buffer.from("\n:root { --version-two: 1; }\n")]));
  files.set("js/theme.js", Buffer.concat([files.get("js/theme.js"), Buffer.from("\nwindow.versionTwo = true;\n")]));
});

let browser;
before(async () => (browser = await launch()));
after(() => browser?.close());

const start = async (options = {}) => {
  let files = one.files;
  const site = await serve(() => files);
  const context = await browser.context();
  const page = await context.page({ url: site.url, ...options });
  return { site, context, page, publish: (next) => (files = next), end: async () => { await context.close(); site.server.close(); } };
};
const installed = (page) => page.until(async () => Boolean((await navigator.serviceWorker.getRegistration())?.active));
const version = (page) => page.run(() => [document.querySelector('meta[name="daily-version"]').content,
  getComputedStyle(document.documentElement).getPropertyValue("--version-two").trim() === "1", window.versionTwo === true]);
const caches = (page) => page.run(async () => (await caches.keys()).sort());

test("offline: opens from the start page and from any page, and keeps new notes", async () => {
  const t = await start();
  await installed(t.page);
  await t.page.close();
  t.publish(null);
  t.site.server.closeAllConnections();
  await new Promise((r) => t.site.server.close(r));
  const page = await t.context.page({ url: t.site.url });
  await page.see("Sunday");
  await page.open(t.site.url + "?x#/notes");
  await page.tap("Add");
  await page.type("#text", "Written offline");
  await page.tap("Save");
  await page.see("Written offline");
  assert.equal(await page.run(() => document.fonts.check('16px "Inter Daily"')), true, "the font is there too");
  await t.context.close();
});

test("an update changes over in one go at the next opening, never half", async () => {
  const t = await start();
  await installed(t.page);
  await t.page.close();
  let page = await t.context.page({ url: t.site.url });
  await page.go("notes/new");
  await page.type("#text", "From the old version");
  await page.tap("Save");
  await page.see("From the old version");
  // Someone else's cache on the same address must stay.
  await page.run(async () => { await caches.open("another-app"); });
  t.publish(two.files);
  await page.run(async () => { await (await navigator.serviceWorker.getRegistration()).update(); });
  await page.until(async () => Boolean((await navigator.serviceWorker.getRegistration()).waiting));
  await page.go("settings");
  await page.see("A new version is loaded");
  await page.call("Page.reload");
  await page.ready();
  assert.deepEqual(await version(page), [one.version, false, false], "a reload with the app open stays old as a whole");
  await page.close();
  page = await t.context.page({ url: t.site.url + "#/notes" });
  assert.deepEqual(await version(page), [two.version, true, true], "the next opening is new as a whole");
  await page.see("From the old version");
  await page.until(async (v) => (await caches.keys()).sort().join() === "another-app,inktop-daily-files-" + v, two.version);
  assert.deepEqual(page.errors, []);
  await t.end();
});

test("a new version that arrives only in part is not taken", async () => {
  const t = await start();
  await installed(t.page);
  await t.page.close();
  // The server already has the new list, but still an old file: as it can be while a site is being published.
  t.publish(new Map([...two.files, ["app.css", one.files.get("app.css")]]));
  let page = await t.context.page({ url: t.site.url });
  await page.run(async () => {
    const registration = await navigator.serviceWorker.getRegistration();
    await registration.update().catch(() => {});
    for (let i = 0; i < 100 && registration.installing; i++) await new Promise((r) => setTimeout(r, 20));
  });
  assert.equal(await page.run(async () => (await navigator.serviceWorker.getRegistration()).waiting), null);
  await page.close();
  page = await t.context.page({ url: t.site.url });
  assert.deepEqual(await version(page), [one.version, false, false]);
  assert.deepEqual(await caches(page), ["inktop-daily-files-" + one.version]);
  await t.end();
});

test("everything stored has our name in front", async () => {
  const t = await start();
  await installed(t.page);
  await t.page.go("settings");
  await t.page.tap("Dark");
  await t.page.until(() => localStorage.length > 0);
  const names = await t.page.run(async () => [
    ...Object.keys(localStorage), ...Object.keys(sessionStorage), ...(await indexedDB.databases()).map((d) => d.name), ...(await caches.keys()),
  ]);
  assert.ok(names.length >= 3);
  assert.deepEqual(names.filter((n) => !n.startsWith("inktop-daily-")), []);
  await t.end();
});

test("storage full: it says so, what was typed stays, and saving works once there is room", async () => {
  const t = await start({ before: [[() => {
    const put = IDBObjectStore.prototype.put;
    IDBObjectStore.prototype.put = function (...args) {
      if (window.full) throw new DOMException("no room", "QuotaExceededError");
      return put.apply(this, args);
    };
  }]] });
  const { page } = t;
  await page.go("notes/new");
  await page.type("#text", "Do not lose this");
  await page.run(() => { window.full = true; });
  await page.tap("Save");
  await page.see("storage is full");
  assert.equal(await page.run(() => document.querySelector("#text").value), "Do not lose this");
  await page.run(() => { window.full = false; });
  await page.tap("Save");
  await page.until(() => document.querySelectorAll(".note").length === 1);
  assert.ok(!(await page.text()).includes("storage is full"));
  await page.run(() => { window.full = true; });
  await page.go("exercise");
  await page.tap("Done today");
  await page.see("storage is full");
  assert.equal(await page.run(() => document.querySelector(".main").getAttribute("aria-pressed")), "false");
  await page.go("settings");
  await page.tap("Notes");
  await page.see("storage is full");
  assert.equal(await page.until(() => document.querySelector('[data-focus="use-notes"]')?.checked), true, "the switch goes back");
  await t.end();
});

test("storage blocked: the app opens, says so, and keeps the form", async () => {
  const t = await start({ before: [[() => {
    IDBFactory.prototype.open = () => { throw new DOMException("no", "SecurityError"); };
    Object.defineProperty(window, "localStorage", { get() { throw new DOMException("no", "SecurityError"); } });
  }]] });
  await t.page.see("does not let Daily keep anything");
  await t.page.go("notes/new");
  await t.page.type("#text", "Still here");
  await t.page.tap("Save");
  await t.page.see("does not let Daily keep anything");
  assert.equal(await t.page.run(() => document.querySelector("#text").value), "Still here");
  assert.deepEqual(t.page.errors, []);
  await t.end();
});

test("data of a newer version is left alone", async () => {
  const t = await start({ before: [[() => {
    if (location.search === "?newer") return;
    window.makeNewer = () => new Promise((resolve) => {
      const request = indexedDB.open("inktop-daily-data", 2);
      request.onsuccess = () => { request.result.close(); resolve(); };
    });
  }]] });
  await t.page.run(() => window.makeNewer());
  await t.page.open(t.site.url + "?newer");
  await t.page.see("from a newer version of Daily");
  assert.equal(await t.page.run(() => document.querySelectorAll("a, button").length), 0);
  assert.equal(await t.page.run(async () => (await indexedDB.databases()).find((d) => d.name === "inktop-daily-data").version), 2);
  await t.end();
});
