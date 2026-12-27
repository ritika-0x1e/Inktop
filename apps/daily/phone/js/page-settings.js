import { h, icon, count, shortDate } from "./dom.js";
import { choices } from "./page-calendar.js";
import { readFile, writeFile, keyOf } from "../shared/data.js";
import { isDate } from "../shared/rules.js";
import { compare } from "./store.js";
import { exportSettings, makeView, readSettings, settingsChanges, WIDGETS } from "../shared/view.js";

const NAMES = { leetcode: "LeetCode", exercise: "Exercise", calendar: "Calendar", expenses: "Expenses", notes: "Notes" };
const BIGGEST = 30 * 1024 * 1024;

export function settings(app) {
  const { view, state } = app;
  const set = (id, value) => app.change([{ kind: "setting", id, content: { value } }]);
  const pick = (id, options) => {
    const group = choices(id, Object.entries(options).map(([value, label]) => ({ value, label })), view.settings[id], "row");
    group.element.addEventListener("change", () => set(id, group.value()));
    group.element.querySelectorAll("input").forEach((i) => i.setAttribute("data-focus", id + i.value));
    return group.element;
  };
  const widget = (name) => {
    const box = h("input", { type: "checkbox", role: "switch", checked: view.widgets[name], "data-focus": "use-" + name });
    box.addEventListener("change", async () => {
      if (!(await app.change([{ kind: "widget", id: name, content: { use: box.checked } }]))) box.checked = !box.checked;
    });
    const off = { leetcode: "Not connected yet", expenses: "Not connected yet" }[name];
    return h("label", { class: "switch-row" }, h("span", { class: "grow" }, NAMES[name], off && h("small", {}, off)), box);
  };
  const file = (label, id, read) => {
    const input = h("input", { type: "file", id, class: "file", onchange: async () => {
      const [chosen] = input.files;
      input.value = "";
      if (!chosen) return;
      if (chosen.size > BIGGEST) return app.problem("This file is too large to be from Daily.");
      let text;
      try {
        text = await chosen.text();
      } catch {
        return app.problem("The file could not be read.");
      }
      read(text);
    } });
    return h("label", { class: "plain", for: id }, input, h("span", {}, label));
  };

  const backUp = () => {
    save(`inktop-daily-backup-${app.today}.txt`, writeFile({ writer: "backup", time: Date.now(), ...state }));
    app.say("The backup is in your downloads.");
  };
  const exportFile = () => {
    save("inktop-daily-settings.json", JSON.stringify(exportSettings(view), null, 2) + "\n");
    app.say("The settings are in your downloads.");
  };
  const importFile = (text) => {
    const { settings: found, problem } = readSettings(text, app.symbols);
    if (problem) {
      return app.problem({
        unknown: "This is not a settings file of Daily. Nothing was changed.",
        newer: "This file is from a newer version of Daily. Nothing was changed.",
      }[problem] ?? `Nothing was changed: ${problem}.`);
    }
    const changes = settingsChanges(found, view);
    if (!changes.length) return app.say("These settings are already in use.");
    const lines = changes.map((c) =>
      c.kind === "widget" ? `${NAMES[c.id]}: ${c.content.use ? "on" : "off"}`
        : c.kind === "event-type" ? `Event type ${c.content.name}`
          : c.id === "theme" ? `Look: ${{ phone: "as the phone", light: "light", dark: "dark" }[c.content.value]}`
            : `Week starts on ${c.content.value === "sunday" ? "Sunday" : "Monday"}`);
    app.ask({ title: "Use these settings?", text: "Event types that are not in the file stay.", extra: h("ul", { class: "what" }, lines.map((l) => h("li", {}, l))), yes: "Use" },
      async () => (await app.change(changes)) && app.say("Settings imported."));
  };
  const restore = (text) => {
    const found = readFile(text);
    if (found.status === "newer") return app.problem("This backup is from a newer version of Daily. Nothing was changed.");
    if (found.status !== "ok") return app.problem("This is not a backup of Daily. Nothing was changed.");
    askRestore(app, found);
  };

  return {
    title: "Settings",
    parent: "",
    body: [
      h("h2", {}, "Look"), pick("theme", { phone: "As the phone", light: "Light", dark: "Dark" }),
      h("h2", {}, "Week starts on"), pick("week-start", { monday: "Monday", sunday: "Sunday" }),
      h("h2", {}, "Widgets"), h("div", { class: "rows" }, WIDGETS.map(widget)),
      h("h2", {}, "More"),
      h("div", { class: "rows" },
        app.link("types", { class: "event", "data-focus": "types" }, h("span", { class: "grow" }, "Event types"), icon("right")),
        app.link("dashboard", { class: "event", "data-focus": "dashboard" }, h("span", { class: "grow" }, "Edit dashboard", h("small", {}, "How it will look on a Kindle")), icon("right"))),
      h("h2", {}, "Your data"),
      h("p", { class: "hint" }, "Everything is on this phone only. Clearing the browser's data, or removing the app, deletes it. Back up now and then."),
      state.damaged.length > 0 && h("p", { class: "note-box" }, `${count(state.damaged.length, "line")} could not be read. Kept, and part of every backup.`),
      view.unreadable > 0 && h("p", { class: "note-box" }, `${count(view.unreadable, "entry", "entries")} cannot be shown. Kept, and part of every backup.`),
      h("button", { type: "button", class: "main", onclick: backUp }, "Back up"),
      file("Restore", "restore-file", restore),
      h("button", { type: "button", class: "plain", onclick: exportFile }, "Export settings"),
      file("Import settings", "import-file", importFile),
      h("h2", {}, "About"),
      h("p", { class: "hint" }, `Daily, part of Inktop. Version ${document.querySelector('meta[name="daily-version"]').content}.`),
      app.updateReady && h("p", { class: "note-box" }, "A new version is loaded. Close Daily completely and open it again to use it."),
      h("div", { class: "rows" }, Object.entries({ about: "About Daily", privacy: "Privacy", terms: "Terms" }).map(([name, label]) =>
        h("a", { class: "event", href: name + ".html", "data-focus": name }, h("span", { class: "grow" }, label), icon("right")))),
      h("a", { class: "text-link", href: "fonts/Inter-LICENSE.txt" }, "Licence of the Inter font"),
    ],
  };
}

function save(name, text) {
  const url = URL.createObjectURL(new Blob([text], { type: "application/octet-stream" }));
  const link = h("a", { href: url, download: name });
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 60000);
}

function askRestore(app, found) {
  const inside = makeView(found.entries, app.symbols);
  const has = compare(found.entries, app.state.entries);
  const known = new Set([...app.state.entries, ...app.defaults].map(keyOf));
  const marks = found.entries.filter((e) => e.deleted && known.has(keyOf(e))).length;
  const made = Number.isSafeInteger(found.header.time) ? app.dateOf(found.header.time) : null;
  const lines = [
    count(inside.notes.length + inside.archive.length, "note") + (inside.archive.length ? `, ${inside.archive.length} in the archive` : ""),
    count(inside.done.length, "day") + " of exercise",
    count(inside.events.length, "event"),
    count(inside.types.length, "event type") + " of your own or changed",
    found.damaged.length > 0 && `${count(found.damaged.length, "line")} that cannot be read, kept as they are`,
  ].filter(Boolean);
  const effect = [
    `New here: ${has.added}`,
    `Newer than here: ${has.newer}`,
    `Already the same: ${has.same}`,
    `Changed here since, stays as it is: ${has.older}`,
    marks > 0 && `Entries deleted in the backup: ${marks}`,
  ].filter(Boolean);
  app.ask({
    title: isDate(made) ? `Backup of ${shortDate(made)} ${made.slice(0, 4)}` : "Restore this backup?",
    text: "It is added to what is here. For each entry the newest change counts.",
    extra: h("div", { class: "what" }, h("h3", {}, "In the file"), h("ul", {}, lines.map((l) => h("li", {}, l))), h("h3", {}, "Entries"), h("ul", {}, effect.map((l) => h("li", {}, l)))),
    yes: "Restore",
  }, async () => (await app.mergeIn(found.entries, found.damaged)) && app.say("Restored."));
}

export const leetcode = () => ({
  title: "LeetCode",
  body: [
    h("p", { class: "big-word" }, "Not connected yet"),
    h("p", {}, "This will show the question of the day, your streak and what you solved."),
    h("h2", {}, "What is missing"),
    h("ul", { class: "plain-list" },
      h("li", {}, "The part of Daily that asks LeetCode. It comes in a later version."),
      h("li", {}, "Your LeetCode user name. Never a password.")),
    h("p", { class: "hint" }, "Until then you can turn the widget off in Settings."),
  ],
});

export const expenses = () => ({
  title: "Expenses",
  body: [
    h("p", { class: "big-word" }, "Not connected yet"),
    h("p", {}, "This will show what you spent today and this month."),
    h("h2", {}, "What is missing"),
    h("ul", { class: "plain-list" },
      h("li", {}, "The sign-in to Google Drive. It comes in a later version."),
      h("li", {}, "An expense app that writes its totals to a small file there.")),
    h("p", { class: "hint" }, "Until then you can turn the widget off in Settings."),
  ],
});
