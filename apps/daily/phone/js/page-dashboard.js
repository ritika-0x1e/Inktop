// The editor of the Kindle's dashboard. The boxes stand where they will be on the Kindle, in small; each is one element
// for as long as the page is open, because a new one under the finger would lose it.

import { h, ic, dayMonth, monthName, weekdayName } from "./dom.js";
import { calendar, openNotes, streakOf } from "./draw.js";
import { monthOf, weekday } from "../shared/rules.js";
import { boxOf, bringBack, checkLayout, layoutInUse, moveWidget, resizeWidget, startLayout, turnOff } from "../shared/layout.js";

const HOLD = 300;
const SLIP = 10;
// The drawn screen is 296 px wide inside its frame.
const WIDTH = 296;
let chosen = null;
let dark = null;

// What stands in a box. Nothing here is invented: what is not known yet says so.
function inside(name, { view, today }) {
  const title = (text) => h("b", {}, text);
  if (name === "leetcode") return [title("LeetCode"), h("s", {}, "–")];
  if (name === "exercise") return [title("Exercise"), h("s", {}, streakOf(view, today))];
  if (name === "reading") return [title("Currently reading"), h("p", {}, "Comes from the Kindle")];
  if (name === "expenses") return [title("Expenses"), h("p", {}, "Not connected")];
  if (name === "calendar") return [title(monthName(today)), calendar({ view, month: monthOf(today), today })];
  const notes = openNotes(view);
  return [title("Notes"), notes.length ? h("ul", {}, notes.map((n) => h("li", { dir: "auto" }, n.text))) : h("p", {}, "No open notes")];
}

export function dashboard(app) {
  const { rules, view, today } = app;
  const scale = WIDTH / rules.screen.width;
  const used = Object.keys(rules.widgets).filter((w) => view.widgets[w]);
  const draft = view.layouts.draft;
  const damaged = draft !== undefined && checkLayout(draft, rules) !== null;
  let layout = layoutInUse(draft === undefined || damaged ? startLayout(rules) : draft, used, rules);
  const weather = layout.weather && view.widgets.weather;
  const label = (w) => (w === "weather" ? "Weather" : rules.widgets[w].name);
  const isOn = (w) => (w === "weather" ? weather : layout.items.some((i) => i.widget === w));
  const isDark = dark ?? document.documentElement.className === "dark";
  // One box is always chosen: at first the first one that is on.
  if (chosen !== "weather" && !used.includes(chosen)) chosen = layout.items[0]?.widget ?? layout.off[0] ?? "weather";

  const name = h("b", {}, label(chosen));
  const boxes = new Map();
  const place = (element, box) => {
    for (const side of ["left", "top", "width", "height"]) element.style[side] = box[side] * scale + "px";
  };
  const choose = (widget) => {
    if (chosen === widget) return;
    chosen = widget;
    app.render();
  };
  const make = (item) => {
    const now = () => layout.items.find((i) => i.widget === item.widget);
    const box = h("div", {
      role: "button", tabindex: 0, class: "w", "data-widget": item.widget, "data-focus": "box-" + item.widget,
      onkeydown: (e) => keys(e, now()), onclick: () => choose(item.widget),
    }, h("div", { "aria-hidden": "true" }, inside(item.widget, app)), h("span", { class: "corner", "aria-hidden": "true", onpointerdown: (e) => resize(e, now()) }));
    boxes.set(item.widget, box);
    return box;
  };
  const draw = () => {
    for (const i of layout.items) {
      const box = boxes.get(i.widget);
      place(box, boxOf(i, rules));
      box.classList.toggle("sel", i.widget === chosen);
      box.lastChild.hidden = i.widget !== chosen;
      box.setAttribute("aria-pressed", String(i.widget === chosen));
      box.setAttribute("aria-label", `${label(i.widget)}, ${i.w} of ${rules.columns} columns wide. Arrows move it, Shift and arrows resize it, Delete turns it off`);
      if (i.widget === "notes" && box.isConnected) fitNotes(box.firstChild);
    }
  };

  const screen = h("div", { class: "ks " + (isDark ? "dark" : "light") },
    h("h2", {}, weekdayName(weekday(today))), h("p", {}, dayMonth(today)),
    Array.from({ length: rules.columns }, (_, x) => {
      const guide = h("i", { class: "guide" });
      place(guide, boxOf({ x, y: 0, w: 1, h: rules.rows }, rules));
      return guide;
    }),
    layout.items.map(make),
    weather && h("div", {
      role: "button", tabindex: 0, class: "w wx" + (chosen === "weather" ? " sel" : ""), "data-widget": "weather", "data-focus": "box-weather",
      "aria-pressed": String(chosen === "weather"), "aria-label": "Weather", onclick: () => choose("weather"),
      onkeydown: (e) => { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); choose("weather"); } },
    }, h("div", {}, h("b", {}, "Weather"), h("p", {}, "Comes from the Kindle"))),
    h("small", {}, "Not synced yet"));

  const keep = (next) => app.change([{ kind: "layout", id: "draft", content: next }]);
  const change = async (next) => {
    if (!next) return app.say("There is no room for that.");
    await keep(next);
  };
  // What was turned off stays chosen, so that it can be turned on again.
  const switchOne = (widget, on) => {
    chosen = widget;
    if (widget === "weather") {
      const changes = [{ kind: "layout", id: "draft", content: { ...layout, weather: on } }];
      if (on && !view.widgets.weather) changes.push({ kind: "widget", id: "weather", update: (c) => ({ ...c, use: true }) });
      return app.change(changes);
    }
    return change((on ? bringBack : turnOff)(layout, widget, rules));
  };

  const keys = (e, item) => {
    if (e.key === "Enter" || e.key === " ") {
      e.preventDefault();
      choose(item.widget);
      return;
    }
    if (e.key === "Delete" || e.key === "Backspace") {
      e.preventDefault();
      switchOne(item.widget, false);
      return;
    }
    const step = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key];
    if (!step) return;
    e.preventDefault();
    chosen = item.widget;
    const now = JSON.stringify(layout.items);
    // Small steps can lead back to the same place, so go on until something changes.
    for (let n = 1; n <= rules.rows; n++) {
      const next = e.shiftKey
        ? resizeWidget(layout, item.widget, item.w + step[0] * n, item.h + step[1] * n, rules)
        : moveWidget(layout, item.widget, item.x + step[0] * n, item.y + step[1] * n, rules);
      if (next && JSON.stringify(next.items) !== now) {
        change(next);
        return;
      }
    }
  };

  // Follows the finger until it is lifted. `at` gives the layout for a distance in the Kindle's pixels, or null.
  const follow = (start, target, at) => {
    const before = layout;
    let last = before;
    app.holding = true;
    screen.classList.add("moving");
    target.setPointerCapture(start.pointerId);
    const move = (e) => {
      const next = at((e.clientX - start.clientX) / scale, (e.clientY - start.clientY) / scale, before);
      if (!next || JSON.stringify(next) === JSON.stringify(last)) return;
      last = next;
      layout = next;
      draw();
    };
    const end = (kept) => () => {
      target.removeEventListener("pointermove", move);
      target.removeEventListener("pointerup", up);
      target.removeEventListener("pointercancel", cancel);
      screen.classList.remove("moving");
      app.holding = false;
      layout = before;
      if (kept && last !== before) change(last);
      // Also when nothing moved: the box that was held is now the chosen one, and the card below names it.
      else app.render();
    };
    const up = end(true);
    const cancel = end(false);
    target.addEventListener("pointermove", move);
    target.addEventListener("pointerup", up);
    target.addEventListener("pointercancel", cancel);
  };

  const resize = (e, item) => {
    if (e.button) return;
    e.preventDefault();
    e.stopPropagation();
    const box = boxOf(item, rules);
    const one = boxOf({ x: 1, y: 1, w: 1, h: 1 }, rules);
    const zero = boxOf({ x: 0, y: 0, w: 1, h: 1 }, rules);
    const stepX = one.left - zero.left;
    const stepY = one.top - zero.top;
    follow(e, e.currentTarget, (dx, dy, before) =>
      resizeWidget(before, item.widget, (box.width + dx + rules.columnGap) / stepX, (box.height + dy + rules.rowGap) / stepY, rules));
  };

  // Hold to move: a short touch can still scroll the page.
  let held = false;
  screen.addEventListener("pointerdown", (e) => {
    const box = e.target.closest(".w:not(.wx)");
    if (!box || e.button) return;
    const item = layout.items.find((i) => i.widget === box.dataset.widget);
    const stop = () => {
      clearTimeout(timer);
      box.removeEventListener("pointermove", slip);
      for (const name of ["pointerup", "pointercancel"]) box.removeEventListener(name, stop);
    };
    const slip = (m) => Math.hypot(m.clientX - e.clientX, m.clientY - e.clientY) > SLIP && stop();
    const timer = setTimeout(() => {
      stop();
      held = true;
      chosen = item.widget;
      name.textContent = label(chosen);
      navigator.vibrate?.(15);
      const step = boxOf({ x: 1, y: 1, w: 1, h: 1 }, rules);
      const zero = boxOf({ x: 0, y: 0, w: 1, h: 1 }, rules);
      const stepX = step.left - zero.left;
      const stepY = step.top - zero.top;
      draw();
      follow(e, box, (dx, dy, before) =>
        moveWidget(before, item.widget, Math.round(item.x + dx / stepX), Math.round(item.y + dy / stepY), rules));
      for (const name of ["pointerup", "pointercancel"]) box.addEventListener(name, () => setTimeout(() => (held = false)), { once: true });
    }, HOLD);
    box.addEventListener("pointermove", slip);
    for (const name of ["pointerup", "pointercancel"]) box.addEventListener(name, stop);
  });
  screen.addEventListener("touchmove", (e) => held && e.preventDefault(), { passive: false });
  screen.addEventListener("contextmenu", (e) => e.preventDefault());

  const off = [...(weather ? [] : ["weather"]), ...layout.off];
  const on = isOn(chosen);
  return {
    title: "Kindle dashboard", parent: "settings",
    actions: h("button", { type: "button", class: "bt k reach", "data-focus": "send", onclick: () => app.say("Sending comes when a Kindle can be paired.") }, "Send"),
    body: [
      h("div", { class: "kd" }, screen),
      h("div", { class: "card ls tight" }, h("div", { class: "rw" },
        h("div", { class: "g" }, name, h("p", {}, !on ? "Turned off" : chosen === "weather" ? "Always at the top right" : "Drag to move, pull the corner to resize")),
        h("button", { type: "button", class: "link reach", "data-focus": "switch", onclick: () => switchOne(chosen, !on) }, on ? "Turn off" : "Turn on"))),
      off.length > 0 && [
        h("div", { class: "sh" }, h("span", {}, "Turned off")),
        h("div", { class: "cps" }, off.map((w) => h("button", { type: "button", class: "cp", onclick: () => switchOne(w, true) }, "+ " + label(w)))),
      ],
      h("div", { class: "two" },
        h("button", { type: "button", class: "bt reach", "data-focus": "start", onclick: () => app.ask({ title: "Back to the start layout?", text: "Your draft is replaced.", yes: "Start layout" }, () => {
          chosen = null;
          return keep(startLayout(rules));
        }) }, "Start layout"),
        h("button", { type: "button", class: "bt reach", "data-focus": "dark", onclick: () => { dark = !isDark; app.render(); } }, isDark ? "Light preview" : "Dark preview")),
      damaged && h("p", { class: "hp" }, "The saved draft was damaged, so this is the start layout."),
    ],
    shown: draw, resized: draw,
    leave: () => { if (location.hash !== "#/dashboard") chosen = dark = null; },
  };
}

// As many notes as fit into the box.
function fitNotes(box) {
  const items = [...box.querySelectorAll("li")];
  items.forEach((li) => (li.hidden = false));
  for (const li of items.slice(1).reverse()) {
    if (box.scrollHeight <= box.clientHeight) break;
    li.hidden = true;
  }
}
