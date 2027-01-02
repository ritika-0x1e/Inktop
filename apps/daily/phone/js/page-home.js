import { h, ic, dayMonth, weekdayName } from "./dom.js";
import { calendar, leetcodeSays, monthHead, openNotes, streakOf } from "./draw.js";
import { lastDays, monthOf, weekday } from "../shared/rules.js";

const NOTES_SHOWN = 3;

export function home(app) {
  const { view, today } = app;
  const card = (name, to, ...inside) => view.widgets[name] && app.link(to, { class: "card", "data-focus": "card-" + name }, inside);
  const missing = (text) => h("p", { class: "nc" }, text);
  const done = new Set(view.done);
  const notes = openNotes(view).slice(0, NOTES_SHOWN);
  const month = monthOf(today);
  const small = [
    card("leetcode", "leetcode", h("h4", {}, "LeetCode"), missing(leetcodeSays(view))),
    card("exercise", "exercise", h("h4", {}, "Exercise"), h("div", { class: "n" }, streakOf(view, today), h("span", {}, "day streak")),
      h("div", { class: "wk", "aria-hidden": "true" }, lastDays(today, 7).map((d) => h("i", { class: done.has(d) ? "dd" : null })))),
  ].filter(Boolean);
  const cards = [
    small.length > 0 && h("div", { class: "two" }, small),
    card("calendar", "calendar", monthHead(month), calendar({ view, month, today })),
    // Expenses need Google Drive, and Connect is there.
    card("expenses", "settings", h("h4", {}, "Expenses"), missing("Not connected")),
    card("notes", "notes", h("div", { class: "ch" }, h("h3", {}, "Notes")),
      notes.length ? h("ul", { class: "bl" }, notes.map((n) => h("li", { dir: "auto" }, n.text))) : missing("No open notes")),
  ].filter(Boolean);
  return {
    title: "Daily", home: true, main: "pg home",
    body: [
      h("header", { class: "date" }, h("h1", { tabindex: -1 }, weekdayName(weekday(today))), h("p", {}, dayMonth(today))),
      cards.length ? cards : h("p", { class: "hp2" }, "Every widget is off. Turn them on in Sync and settings."),
    ],
    bar: h("nav", { class: "sy2", "aria-label": "Daily" }, ic("sync"), h("span", {}, "On this phone only"), h("span", { class: "g" }),
      app.link("settings", { class: "reach", "data-focus": "settings" }, h("b", {}, "Sync and settings"), ic("forward"))),
  };
}
