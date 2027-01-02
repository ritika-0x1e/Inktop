import { h, ic, count, dayMonth } from "./dom.js";
import { streakOf } from "./draw.js";
import { bestStreak, monthCount, lastDays } from "../shared/rules.js";

export function exercise(app) {
  const { view, today } = app;
  const done = new Set(view.done);
  const n = streakOf(view, today);
  const month = monthCount(view.done, today);
  const mark = (date) => {
    // The page may still show yesterday when it is tapped just after midnight.
    if (app.checkDay()) return app.say("A new day has begun. Tap again.");
    return app.change([{ kind: "exercise", id: date, content: { done: !done.has(date) } }]);
  };
  const isDone = done.has(today);
  const reset = () => app.ask({
    title: "Reset the streak?",
    text: `The count starts again from today${isDone ? ", and today is already done, so it will say 1" : ""}. The days you marked and your best streak stay.`,
    yes: "Reset",
  }, () => app.change([{ kind: "exercise-reset", id: app.today, content: {} }]));

  return {
    title: "Exercise",
    actions: h("button", { type: "button", class: "reach", "aria-label": "Reset streak", "data-focus": "reset", onclick: reset }, ic("reset")),
    body: [
      h("div", { class: "card hero" },
        h("div", { class: "n xl" }, n),
        h("div", { class: "g" }, h("h3", {}, n === 1 ? "day in a row" : "days in a row"),
          h("p", {}, `Best ${count(bestStreak(view.done, view.resets, today), "day")} · ${month.done} of ${month.of} this month`)),
        h("button", { type: "button", class: "bt reach" + (isDone ? " k" : ""), "aria-pressed": String(isDone), "data-focus": "today", onclick: () => mark(today) }, "Done today")),
      h("div", { class: "sh" }, h("span", {}, "Last 30 days"), h("i", {}, "Tap a day to change it")),
      h("div", { class: "card" },
        h("div", { class: "eg" }, lastDays(today, 30).map((date) => h("button", {
          type: "button", class: "reach" + (done.has(date) ? " dd" : "") + (date === today ? " t" : ""), "data-focus": "day-" + date,
          "aria-pressed": String(done.has(date)), "aria-label": dayMonth(date) + (date === today ? ", today" : ""), onclick: () => mark(date),
        }, Number(date.slice(8))))),
        h("div", { class: "lgd", "aria-hidden": "true" }, h("i", { class: "dd" }), "Done", h("i", {}), "Not done", h("i", { class: "t" }), "Today")),
    ],
  };
}
