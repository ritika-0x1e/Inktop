import { h, dayMonth, weekdayName, icon, count } from "./dom.js";
import { widgetBody } from "./draw.js";
import { weekday } from "../shared/rules.js";

const NOTES_SHOWN = 8;

export function home(app) {
  const { view, today } = app;
  const used = (name) => view.widgets[name];
  const tile = (name) => {
    const link = app.link(name, { class: `tile ${name}`, "data-focus": "tile-" + name }, widgetBody(name, { view, today }));
    if (name === "notes") {
      const items = [...link.querySelectorAll("li")];
      items.slice(NOTES_SHOWN).forEach((li) => li.remove());
      if (items.length > NOTES_SHOWN) link.append(h("p", { class: "missing" }, `and ${count(items.length - NOTES_SHOWN, "more note")}`));
    }
    return link;
  };
  const cards = ["leetcode", "exercise"].filter(used);
  return {
    title: "Daily",
    home: true,
    body: [
      h("header", { class: "date" }, h("h1", {}, weekdayName(weekday(today))), h("p", {}, dayMonth(today))),
      cards.length > 0 && h("div", { class: "cards" }, cards.map(tile)),
      ["calendar", "expenses", "notes"].filter(used).map(tile),
      ![...cards, "calendar", "expenses", "notes"].some(used) &&
        h("p", { class: "tile" }, "Every widget is off. Turn them on in Settings."),
      h("footer", { class: "home-foot" },
        h("span", {}, "On this phone only"),
        app.link("settings", { class: "text-link", "data-focus": "settings" }, "Settings", icon("right"))),
    ],
  };
}
