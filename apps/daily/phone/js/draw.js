// Drawings used on more than one page.

import { h, svg, monthTitle, dayMonth, weekdayName, count } from "./dom.js";
import { monthGrid, monthOf, marksOfMonth, streak, weekday } from "../shared/rules.js";

let shapes;
export const useSymbols = (file) => (shapes = file);
export const symbolNames = () => Object.entries(shapes.symbols).map(([id, s]) => ({ id, name: s.name }));

export function symbol(id, more = "") {
  const shape = shapes.symbols[id];
  return svg("svg", { class: "sy" + more, viewBox: `0 0 ${shapes.box} ${shapes.box}`, "aria-hidden": "true" },
    svg("path", shape.solid
      ? { d: shape.path, fill: "currentColor" }
      : { d: shape.path, fill: "none", stroke: "currentColor", "stroke-width": shapes.emptyLine }));
}

// The month with its marks. With `onDay` every day of it is a button; the days of the months beside it never are.
export function calendar({ view, month, today, chosen, onDay }) {
  const weekStart = view.settings["week-start"];
  const marks = marksOfMonth(view.events, view.types, month);
  const weeks = monthGrid(month, weekStart);
  const names = Array.from({ length: 7 }, (_, i) => weekdayName((i + (weekStart === "sunday" ? 6 : 0)) % 7));
  const cell = (date) => {
    const digits = Number(date.slice(8));
    if (monthOf(date) !== month) return h("span", { class: "dy o", "aria-hidden": "true" }, digits);
    const symbols = marks[date] ?? [];
    const inside = [digits, h("u", {}, symbols.map((s) => symbol(s)))];
    const props = { class: "dy" + (weekday(date) > 4 ? " we" : "") + (date === today ? " t" : "") + (date === chosen ? " c" : "") };
    if (!onDay) return h("span", props, inside);
    return h("button", {
      ...props, type: "button", "data-focus": "day-" + date, onclick: () => onDay(date),
      "aria-pressed": date === chosen ? "true" : "false", "aria-current": date === today ? "date" : null,
      "aria-label": dayMonth(date) + (symbols.length ? ", " + count(symbols.length, "mark") : ""),
    }, inside);
  };
  return h("div", { class: "cal" + (weeks.length > 5 ? " six" : "") }, names.map((n) => h("i", { "aria-hidden": "true" }, n.slice(0, 3))), weeks.flat().map(cell));
}

export const streakOf = (view, today) => streak(view.done, view.resets, today);
export const openNotes = (view) => view.notes.filter((n) => !n.done);
// What LeetCode can say as long as nothing is asked from it.
export const leetcodeSays = (view) => (view.settings["leetcode-user"] ? "Not checked yet" : "Add your user name");
export const monthHead = (month) => h("div", { class: "ch" }, h("h3", {}, monthTitle(month)));

// A group of radio buttons drawn as boxes: "cps" chips, "seg" one row of joined boxes, "sg" symbols.
export function choices(name, list, chosen, look = "cps") {
  const element = h("div", { class: look, role: "radiogroup" }, list.map(({ value, label, hidden }) =>
    h("label", { class: look === "cps" ? "cp" : null },
      h("input", { class: "pick", type: "radio", name, value, checked: value === chosen, "aria-label": hidden, "data-focus": name + value }), label)));
  return { element, value: () => element.querySelector("input:checked")?.value };
}
