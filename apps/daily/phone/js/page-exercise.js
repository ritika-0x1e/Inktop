import { h, count, dayMonth, monthName } from "./dom.js";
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
    body: [
      h("p", { class: "big-number" }, h("b", {}, n), h("span", {}, n === 1 ? "day in a row" : "days in a row")),
      h("button", { type: "button", class: "main" + (isDone ? " on" : ""), "aria-pressed": String(isDone), "data-focus": "today", onclick: () => mark(today) },
        isDone ? "Done today ✓" : "Done today"),
      h("h2", {}, "Last 30 days"),
      h("div", { class: "days" }, lastDays(today, 30).map((date, i) =>
        h("button", {
          type: "button", class: "square" + (done.has(date) ? " on" : "") + (date === today ? " now" : ""), "data-focus": "day-" + date,
          "aria-pressed": String(done.has(date)), "aria-label": dayMonth(date) + (date === today ? ", today" : ""), onclick: () => mark(date),
        }, (i === 0 || date.endsWith("-01")) && h("small", {}, monthName(date).slice(0, 3)), Number(date.slice(8))))),
      h("p", { class: "hint" }, "Tap a day to change it. Filled days are done."),
      h("div", { class: "cards" },
        h("div", { class: "card" }, h("p", {}, "Best streak"), h("b", {}, count(bestStreak(view.done, view.resets, today), "day"))),
        h("div", { class: "card" }, h("p", {}, "This month"), h("b", {}, `${month.done} of ${month.of}`))),
    ],
    actions: [app.barButton("Reset streak", reset)],
  };
}
