import { h, ic, count, longDate } from "./dom.js";
import { choices, leetcodeSays } from "./draw.js";
import { readFile, writeFile, keyOf } from "../shared/data.js";
import { isDate } from "../shared/rules.js";
import { compare } from "./store.js";
import { exportSettings, isUserName, makeView, NAME_LIMIT, readSettings, settingsChanges, WIDGETS } from "../shared/view.js";

const NAMES = { leetcode: "LeetCode", exercise: "Exercise", reading: "Currently reading", calendar: "Calendar", expenses: "Expenses", notes: "Notes", weather: "Weather" };
const LOOKS = { phone: "As the phone", light: "Light", dark: "Dark" };
const WEEKS = { monday: "Monday", sunday: "Sunday" };
const BIGGEST = 30 * 1024 * 1024;

const words = (title, more) => h("div", { class: "g" }, h("b", {}, title), more && h("p", {}, more));
const state = (text) => h("span", { class: "ok" }, text);
const headed = (text) => h("div", { class: "sh" }, h("span", {}, text));

export function settings(app) {
  const { view } = app;
  // The Kindle alone can show the weather, so it is not counted here.
  const counted = WIDGETS.filter((w) => w !== "weather");
  const row = (to, title, more) => app.link(to, { class: "rw", "data-focus": to }, words(title, more), ic("forward"));
  const user = view.settings["leetcode-user"];
  return {
    title: "Sync and settings",
    actions: h("button", { type: "button", class: "reach", "aria-label": "Sync, needs Google Drive", disabled: true }, ic("sync", " off")),
    body: [
      h("div", { class: "card ls" }, h("div", { class: "rw" }, h("span", { class: "av" }, ic("link")), words("Google Drive", "Not connected. Everything is on this phone only."),
        h("button", { type: "button", class: "bt reach", "data-focus": "connect", onclick: () => app.say("Google Drive comes with the next build.") }, "Connect"))),
      headed("Services"),
      h("div", { class: "card ls tight" },
        h("div", { class: "rw" }, words("Expenses", "Needs Google Drive"), state("Off")),
        h("div", { class: "rw" }, words("LeetCode", user ? leetcodeSays(view) : "No user name yet"),
          app.link("leetcode", { class: "link reach", "data-focus": "leetcode", "aria-label": user ? "Edit the LeetCode user name" : "Add the LeetCode user name" }, user ? "Edit" : "Add")),
        h("div", { class: "rw" }, words("Kindle", "Needs Google Drive"), state("Not paired"))),
      headed("Settings"),
      h("div", { class: "card ls tight" },
        row("widgets", "Widgets", `${counted.filter((w) => view.widgets[w]).length} of ${counted.length} on`),
        row("dashboard", "Arrange the Kindle’s dashboard", "Preview and send"),
        row("types", "Event types", count(view.types.length, "type")),
        row("look", "Look", LOOKS[view.settings.theme]),
        row("week-start", "Week starts on", WEEKS[view.settings["week-start"]]),
        row("backup", "Backup and settings file", "Save or restore a file"),
        h("a", { class: "rw", href: "about.html", "data-focus": "about" }, words("About, privacy, terms"), ic("forward"))),
      h("p", { class: "hp" }, `Version ${document.querySelector('meta[name="daily-version"]').content}`),
    ],
  };
}

// A small page with one row of joined boxes. The choice counts at once.
function onePick(app, title, id, options) {
  const group = choices(id, Object.entries(options).map(([value, label]) => ({ value, label })), app.view.settings[id], "seg");
  group.element.setAttribute("aria-label", title);
  group.element.addEventListener("change", () => app.change([{ kind: "setting", id, content: { value: group.value() } }]));
  return { title, parent: "settings", body: group.element };
}

export const look = (app) => onePick(app, "Look", "theme", LOOKS);
export const weekStart = (app) => onePick(app, "Week starts on", "week-start", WEEKS);

export function widgets(app) {
  const { view } = app;
  const flip = (name, field, on, label) => h("button", {
    type: "button", role: "switch", class: "sc reach", "aria-checked": String(on), "aria-label": label, "data-focus": field + "-" + name,
    onclick: () => app.change([{ kind: "widget", id: name, update: (c) => ({ ...c, [field]: !on }) }]),
  }, h("span", { class: "sw" }));
  return {
    title: "Widgets", parent: "settings",
    body: [
      h("div", { class: "wh", "aria-hidden": "true" }, h("span", {}, "Use it"), h("span", {}, "Lock screen")),
      h("div", { class: "card ls tight" }, WIDGETS.map((name) => h("div", { class: "rw" }, words(NAMES[name]),
        flip(name, "use", view.widgets[name], "Use " + NAMES[name]), flip(name, "lock", view.locks[name], NAMES[name] + " on the lock screen")))),
      h("p", { class: "hp2" }, "Lock screen is what the locked Kindle shows to anyone near it."),
    ],
  };
}

export function leetcode(app) {
  const user = app.view.settings["leetcode-user"];
  const name = h("input", { id: "user", class: "fld", type: "text", maxlength: NAME_LIMIT, autocomplete: "off", autocapitalize: "none", spellcheck: "false", placeholder: "Your LeetCode user name", value: user ?? "" });
  const save = () => {
    const value = name.value.trim();
    if (value === (user ?? "")) return true;
    if (value && !isUserName(value)) return app.formProblem(name, "A user name has only letters, digits, _ and -.");
    return app.change([{ kind: "setting", id: "leetcode-user", ...(value ? { content: { value } } : { deleted: true }) }]);
  };
  return app.form({
    title: "LeetCode account", parent: "settings", save,
    body: [
      h("label", { class: "lb", for: "user" }, "User name"), name,
      h("p", { class: "hp" }, "Only the public user name. Daily never asks for your password."),
      h("div", { class: "card ls" }, h("div", { class: "rw" }, words("Connection", "Not checked yet"), state("Off"))),
    ],
  });
}

export function backup(app) {
  const { view, state: kept } = app;
  const row = (title, more, act) => h("button", { type: "button", class: "rw", "data-focus": title, onclick: act }, words(title, more), ic("forward"));
  const file = (title, more, id, read) => {
    const input = h("input", { type: "file", id, class: "pick", "aria-label": title, "data-focus": id, onchange: async () => {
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
    return h("label", { class: "rw" }, input, words(title, more), ic("forward"));
  };

  const backUp = () => {
    save(`inktop-daily-backup-${app.today}.txt`, writeFile({ writer: "backup", time: Date.now(), ...kept }));
    app.say("The backup is in your downloads.");
  };
  const exportFile = () => {
    save("inktop-daily-settings.json", JSON.stringify(exportSettings(view), null, 2) + "\n");
    app.say(view.settings["leetcode-user"] ? "The settings are in your downloads, with your LeetCode user name." : "The settings are in your downloads.");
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
    const onOff = (on) => (on ? "on" : "off");
    const lines = changes.flatMap(({ kind, id, content: c }) => {
      if (kind === "event-type") return [`Event type ${c.name}`];
      if (kind === "widget") return [c.use !== view.widgets[id] && `${NAMES[id]}: ${onOff(c.use)}`, c.lock !== view.locks[id] && `${NAMES[id]} on the lock screen: ${onOff(c.lock)}`].filter(Boolean);
      return [{ theme: `Look: ${LOOKS[c.value]}`, "week-start": `Week starts on ${WEEKS[c.value]}`, "leetcode-user": `LeetCode user name: ${c.value}` }[id]];
    });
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
    title: "Backup and settings file", parent: "settings",
    body: [
      h("div", { class: "card ls" }, row("Save a backup", "All notes, events and exercise", backUp), file("Restore a backup", "Shows what is in it first", "restore-file", restore)),
      headed("Settings file"),
      h("div", { class: "card ls" }, row("Export settings", "Widgets, look and event types", exportFile), file("Import settings", null, "import-file", importFile)),
      h("p", { class: "hp" }, "Clearing this browser's data deletes everything in Daily that is not in a backup."),
      kept.damaged.length > 0 && h("p", { class: "hp" }, `${count(kept.damaged.length, "line")} could not be read. Kept, and part of every backup.`),
      view.unreadable > 0 && h("p", { class: "hp" }, `${count(view.unreadable, "entry", "entries")} cannot be shown. Kept, and part of every backup.`),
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
    title: isDate(made) ? `Backup of ${longDate(made)}` : "Restore this backup?",
    text: "It is added to what is here. For each entry the newest change counts.",
    extra: h("div", { class: "what" }, h("h4", {}, "In the file"), h("ul", {}, lines.map((l) => h("li", {}, l))), h("h4", {}, "Entries"), h("ul", {}, effect.map((l) => h("li", {}, l)))),
    yes: "Restore",
  }, async () => (await app.mergeIn(found.entries, found.damaged)) && app.say("Restored."));
}
