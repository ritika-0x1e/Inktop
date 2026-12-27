// Drawings used on more than one page.

import { h, svg, monthTitle, dayMonth, weekdayName, count } from "./dom.js";
import { monthGrid, monthOf, marksOfMonth, streak } from "../shared/rules.js";

let shapes;
export const useSymbols = (file) => (shapes = file);
export const symbolNames = () => Object.entries(shapes.symbols).map(([id, s]) => ({ id, name: s.name }));

export function symbol(id) {
  const shape = shapes.symbols[id];
  return svg("svg", { class: "symbol", viewBox: `0 0 ${shapes.box} ${shapes.box}`, "aria-hidden": "true" },
    svg("path", shape.solid
      ? { d: shape.path, fill: "currentColor" }
      : { d: shape.path, fill: "none", stroke: "currentColor", "stroke-width": shapes.emptyLine }));
}

// The month with its marks. With `onDay` every day is a button.
export function calendar({ view, month, today, chosen, lockScreen, onDay }) {
  const weekStart = view.settings["week-start"];
  const marks = marksOfMonth(view.events, view.types, month, { lockScreen });
  const names = Array.from({ length: 7 }, (_, i) => weekdayName((i + (weekStart === "sunday" ? 6 : 0)) % 7));
  const cell = (date) => {
    if (!date) return h("span", { class: "day none" });
    const symbols = marks[date] ?? [];
    const inside = [h("span", { class: "digits" }, Number(date.slice(8))), h("span", { class: "marks" }, symbols.map(symbol))];
    const props = { class: "day" + (date === today ? " today" : "") + (date === chosen ? " chosen" : "") };
    if (!onDay) return h("span", props, inside);
    return h("button", {
      ...props, type: "button", "data-focus": "day-" + date, onclick: () => onDay(date),
      "aria-pressed": date === chosen ? "true" : "false", "aria-current": date === today ? "date" : null,
      "aria-label": dayMonth(date) + (symbols.length ? ", " + count(symbols.length, "mark") : ""),
    }, inside);
  };
  return h("div", { class: "calendar" },
    h("div", { class: "week names", "aria-hidden": "true" }, names.map((n) => h("span", {}, n.slice(0, 3)))),
    monthGrid(month, weekStart).map((week) => h("div", { class: "week" }, week.map(cell))));
}

export const streakOf = (view, today) => streak(view.done, view.resets, today);

// What a widget shows, the same on the phone's home and in the Kindle's preview.
export function widgetBody(name, { view, today, lockScreen }) {
  if (name === "exercise") {
    const n = streakOf(view, today);
    return [h("p", { class: "label" }, "Exercise"), h("p", { class: "number" }, h("b", {}, n), h("span", {}, n === 1 ? " day" : " days"))];
  }
  if (name === "calendar") {
    const month = monthOf(today);
    return [h("h2", {}, monthTitle(month)), calendar({ view, month, today, lockScreen })];
  }
  if (name === "leetcode") return [h("p", { class: "label" }, "LeetCode"), h("p", { class: "missing" }, "Not connected yet")];
  if (name === "expenses") return [h("h2", {}, "Expenses"), h("p", { class: "missing" }, "Not connected yet")];
  if (name === "reading") return [h("p", { class: "label" }, "Currently reading"), h("p", { class: "missing" }, "Comes from the Kindle")];
  const open = view.notes.filter((n) => !n.done);
  return [
    h("h2", {}, "Notes"),
    open.length
      ? h("ul", { class: "short-notes" }, open.map((n) => h("li", { dir: "auto" }, h("span", {}, n.text))))
      : h("p", { class: "missing" }, "No open notes"),
  ];
}
