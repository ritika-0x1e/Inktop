// Every page at phone size, light and dark: nothing sticks out, everything can be tapped and read, no errors, no other site.
import test, { after, before } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { launch } from "./chrome.mjs";
import { sampleBackup } from "./sample.mjs";
import { makeSite, serve } from "./site.mjs";

const PAGES = ["", "notes", "notes/archive", "notes/new", "notes/edit/n1", "exercise", "calendar", "calendar/2027-05", "calendar/2026-12-04",
  "event/new/2026-12-31", "event/edit/e2", "types", "types/new", "types/edit/market", "settings", "dashboard", "leetcode", "expenses"];

let browser, site, temp;
before(async () => {
  const { files } = makeSite();
  site = await serve(() => files);
  browser = await launch();
  temp = mkdtempSync(join(tmpdir(), "daily-pages-"));
  writeFileSync(join(temp, "b.txt"), sampleBackup());
});
after(async () => {
  await browser?.close();
  site?.server.close();
  rmSync(temp, { recursive: true });
});

function look() {
  const wrong = [];
  const say = (e, what) => wrong.push(`${what}: ${e.outerHTML.slice(0, 120)}`);
  if (document.documentElement.scrollWidth > innerWidth) wrong.push("the page is wider than the screen");
  const seen = (e) => e.getClientRects().length && !e.closest(".only-heard, .kindle");
  for (const e of document.querySelectorAll("a, button, textarea, input, label.plain, label.switch-row")) {
    if (!seen(e) || e.matches(".file, .switch-row input")) continue;
    const b = e.getBoundingClientRect();
    // The widgets in the preview are as small as the picture; the ones that are chosen get handles of full size.
    if ((b.width < 43.9 || b.height < 43.9) && !e.matches(".area")) say(e, `only ${b.width.toFixed(1)} x ${b.height.toFixed(1)}`);
    if (b.left < -0.5 || b.right > innerWidth + 0.5) say(e, "sticks out");
    if (!e.closest("label") && !(e.getAttribute("aria-label") || e.innerText || document.querySelector(`label[for="${e.id}"]`))) say(e, "has no name");
  }
  const light = (c) => {
    const [r, g, b] = c.match(/[\d.]+/g).map((v) => ((v /= 255) <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  };
  const walk = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  while (walk.nextNode()) {
    const e = walk.currentNode.parentElement;
    if (!walk.currentNode.data.trim() || !seen(e) || e.closest("noscript")) continue;
    const style = getComputedStyle(e);
    if (parseFloat(style.fontSize) < 10) say(e, "text of " + style.fontSize);
    // Behind text without a panel are the stripes; they are the harder case.
    let back = getComputedStyle(document.documentElement).getPropertyValue("--stripes");
    back = `rgb(${[1, 3, 5].map((i) => parseInt(back.trim().slice(i, i + 2), 16)).join()})`;
    for (let p = e; p; p = p.parentElement) {
      const c = getComputedStyle(p).backgroundColor;
      if (p !== document.body && !/^rgba\(.*, 0\)$/.test(c)) { back = c; break; }
    }
    const [a, b] = [light(style.color), light(back)].sort((x, y) => y - x);
    if ((a + 0.05) / (b + 0.05) < 4.5) say(e, `contrast ${((a + 0.05) / (b + 0.05)).toFixed(1)}`);
    const c = style.color.match(/\d+/g);
    if (new Set(c.slice(0, 3)).size > 1) say(e, "not a grey");
  }
  return wrong;
}

for (const width of [360, 412]) for (const dark of [false, true]) {
  test(`every page at ${width}, ${dark ? "dark" : "light"}`, async () => {
    const context = await browser.context();
    const page = await context.page({ url: site.url, width, dark });
    for (const route of ["", "notes", "calendar", "settings", "dashboard"]) {
      await page.go(route);
      assert.deepEqual(await page.run(look), [], `empty ${route}`);
    }
    await page.go("settings");
    await page.file("#restore-file", join(temp, "b.txt"));
    await page.see("In the file");
    await page.tap("Restore");
    await page.see("Restored.");
    for (const route of PAGES) {
      await page.go(route);
      assert.equal(await page.run(() => document.documentElement.className), dark ? "dark" : "light");
      assert.deepEqual(await page.run(look), [], route);
    }
    await page.go("notes");
    await page.tap("Change: Call the electrician");
    assert.deepEqual(await page.run(look), [], "note bar");
    assert.deepEqual(page.errors, []);
    assert.deepEqual(page.requests.filter((r) => !r.startsWith(site.url) && !/^(blob|data):/.test(r)), []);
    await context.close();
  });
}

test("with a much larger text size in the phone nothing sticks out", async () => {
  const context = await browser.context();
  const page = await context.page({ url: site.url, before: [[() => document.addEventListener("DOMContentLoaded", () => {
    const sheet = new CSSStyleSheet();
    sheet.replaceSync(":root { font-size: calc(150% + (var(--wide) - 384px) / 24) }");
    document.adoptedStyleSheets = [sheet];
  })]] });
  await page.go("settings");
  await page.file("#restore-file", join(temp, "b.txt"));
  await page.see("In the file");
  await page.tap("Restore");
  await page.see("Restored.");
  for (const route of PAGES) {
    await page.go(route);
    assert.deepEqual(await page.run(look), [], route);
  }
  await page.go("notes");
  await page.tap("Change: Return the ladder");
  assert.deepEqual(await page.run(look), [], "note bar");
  await context.close();
});
