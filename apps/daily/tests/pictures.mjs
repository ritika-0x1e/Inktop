// Pictures of every page at phone size, light and dark:  node pictures.mjs FOLDER
// With "icons" instead of a folder it draws the app's icons again.

import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { launch } from "./chrome.mjs";
import { sampleBackup } from "./sample.mjs";
import { makeSite, serve } from "./site.mjs";

const folder = process.argv[2];
if (!folder) throw new Error("Which folder?");
const browser = await launch();

if (folder === "icons") {
  // Ticking cloth with a sheet on it, and three lines of notes.
  const draw = (sheet) => {
    let stripes = "";
    for (let x = 32; x < 512; x += 64) stripes += `<rect x="${x - 4}" width="8" height="512"/><rect x="${x - 18}" width="3" height="512"/><rect x="${x + 15}" width="3" height="512"/>`;
    const s = sheet / 320;
    const rows = [-80, 0, 80].map((y) => `<circle cx="${256 - 92 * s}" cy="${256 + y * s}" r="${17 * s}"/><rect x="${256 - 50 * s}" y="${256 + y * s - 9 * s}" width="${158 * s}" height="${18 * s}" rx="${9 * s}"/>`).join("");
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" fill="#e6e6e6"/><g fill="#bdbdbd">${stripes}</g>` +
      `<rect x="${256 - sheet / 2}" y="${256 - sheet / 2}" width="${sheet}" height="${sheet}" rx="${40 * s}" fill="#fff" stroke="#000" stroke-width="${14 * s}"/>${rows}</svg>`;
  };
  const target = fileURLToPath(new URL("../phone/icons/", import.meta.url));
  const context = await browser.context();
  for (const [name, size, sheet] of [["icon-192", 192, 360], ["icon-512", 512, 360], ["icon-maskable-512", 512, 270]]) {
    const page = await context.page({});
    await page.call("Emulation.setDeviceMetricsOverride", { width: size, height: size, deviceScaleFactor: 1, mobile: false });
    await page.run((svg) => { document.body.style.margin = 0; document.body.innerHTML = svg; document.body.firstChild.style.display = "block"; }, draw(sheet));
    const { data } = await page.call("Page.captureScreenshot", { format: "png" });
    writeFileSync(join(target, name + ".png"), Buffer.from(data, "base64"));
  }
} else {
  mkdirSync(folder, { recursive: true });
  const temp = mkdtempSync(join(tmpdir(), "daily-pictures-"));
  const backup = join(temp, "backup.txt");
  writeFileSync(backup, sampleBackup());
  const { files } = makeSite();
  const { server, url } = await serve(() => files);
  const PAGES = {
    home: "", notes: "notes", "notes-archive": "notes/archive", "note-edit": "notes/edit/n1", exercise: "exercise", calendar: "calendar",
    "calendar-day": "calendar/2026-12-04", "event-add": "event/new/2026-12-31", "event-edit": "event/edit/e2", "event-types": "types", "type-edit": "types/edit/market",
    settings: "settings", dashboard: "dashboard", leetcode: "leetcode", expenses: "expenses",
  };
  await Promise.all([[360, false], [360, true], [412, false], [412, true]].map(async ([width, dark]) => {
    const context = await browser.context();
    const page = await context.page({ url, width, dark });
    const look = dark ? "dark" : "light";
    const shot = (name, options) => page.shot(join(folder, `${name}-${width}-${look}.png`), options);
    await shot("home-empty");
    await page.go("notes");
    await shot("notes-empty");
    await page.go("settings");
    await page.file("#restore-file", backup);
    await page.see("In the file");
    await shot("restore", { full: false });
    await page.tap("Restore");
    await page.see("Restored.");
    await page.run(() => document.querySelector("#messages").replaceChildren());
    for (const [name, route] of Object.entries(PAGES)) {
      await page.go(route);
      await page.run(() => document.activeElement?.blur());
      await shot(name);
    }
    await page.go("notes");
    await page.tap("Change: Return the ladder");
    await shot("notes-bar", { full: false });
    await page.go("dashboard");
    await page.tap(".area[data-widget=calendar]");
    await shot("dashboard-chosen");
    await page.drag(".area[data-widget=notes]", 0, -160, { hold: 400, look: () => shot("dashboard-moving", { full: false }) });
    await page.go("types/edit/holiday");
    await page.tap("Delete type");
    await shot("type-in-use", { full: false });
    await page.go("settings");
    for (const name of ["LeetCode", "Expenses"]) await page.tap(name);
    await page.go("");
    await shot("home-all-widgets");
    if (page.errors.length) throw new Error(page.errors.join("\n"));
  }));
  server.close();
  rmSync(temp, { recursive: true });
}
await browser.close();
