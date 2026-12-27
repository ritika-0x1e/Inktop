// The editor of the Kindle's dashboard. The picture is drawn at the Kindle's own size and scaled down; an invisible
// layer above it, in the phone's size, takes the touches.

import { h, icon, dayMonth, weekdayName } from "./dom.js";
import { widgetBody } from "./draw.js";
import { weekday } from "../shared/rules.js";
import { boxOf, bringBack, checkLayout, layoutInUse, moveWidget, resizeWidget, startLayout, turnOff } from "../shared/layout.js";

const HOLD = 300;
const SLIP = 10;
let chosen = null;
let dark = null;

export function dashboard(app) {
  const { rules, view, today } = app;
  const { width, height } = rules.screen;
  const used = Object.keys(rules.widgets).filter((w) => w === "reading" || view.widgets[w]);
  const draft = view.layouts.draft;
  const damaged = draft !== undefined && checkLayout(draft, rules) !== null;
  let layout = layoutInUse(draft === undefined || damaged ? startLayout(rules) : draft, used, rules);
  const label = (w) => rules.widgets[w].name;
  const isDark = dark ?? document.documentElement.className === "dark";
  if (!layout.items.some((i) => i.widget === chosen)) chosen = null;

  const picture = h("div", { class: "kindle", "aria-hidden": "true" });
  const guides = h("div", { class: "guides", "aria-hidden": "true" });
  const touch = h("div", { class: "touch" });
  const stage = h("div", { class: "stage " + (isDark ? "dark" : "light") }, picture, guides, touch);
  let scale = 1;

  const place = (element, box, by = 1) => {
    for (const side of ["left", "top", "width", "height"]) element.style[side] = box[side] * by + "px";
  };

  const drawPicture = () => {
    const panels = layout.items.map((i) => {
      const panel = h("div", { class: "panel " + i.widget }, widgetBody(i.widget, { view, today, lockScreen: true }));
      place(panel, boxOf(i, rules));
      return panel;
    });
    picture.replaceChildren(
      h("div", { class: "k-date" }, h("b", {}, weekdayName(weekday(today))), h("span", {}, dayMonth(today))),
      layout.weather ? h("div", { class: "k-weather" }, "Weather", h("small", {}, "from the Kindle")) : "",
      ...panels,
      h("div", { class: "k-synced" }, "Last synced: not yet"));
    if (stage.isConnected) panels.forEach(fitNotes);
  };

  const draw = () => {
    drawPicture();
    drawTouch();
  };

  const drawTouch = () => {
    const focus = document.activeElement?.dataset?.focus;
    touch.replaceChildren(...layout.items.map((i) => {
      const area = h("button", {
        type: "button", class: "area" + (i.widget === chosen ? " chosen" : ""), "data-widget": i.widget, "data-focus": "area-" + i.widget,
        "aria-pressed": String(i.widget === chosen),
        "aria-label": `${label(i.widget)}, ${i.w} of ${rules.columns} columns wide. Arrows move it, Shift and arrows resize it, Delete turns it off`,
        onkeydown: (e) => keys(e, i),
        onclick: () => { chosen = i.widget; drawTouch(); },
      });
      place(area, boxOf(i, rules), scale);
      return area;
    }));
    const item = layout.items.find((i) => i.widget === chosen);
    if (item) {
      const box = boxOf(item, rules);
      const off = h("button", { type: "button", class: "off", "aria-label": `Turn off ${label(chosen)}`, onclick: () => remove(item.widget) }, h("span", {}, icon("close")));
      const corner = h("span", { class: "corner", "aria-hidden": "true", onpointerdown: (e) => resize(e, item) }, h("span", {}));
      for (const [e, y] of [[off, box.top], [corner, box.top + box.height]]) {
        e.style.left = (box.left + box.width) * scale + "px";
        e.style.top = y * scale + "px";
      }
      touch.append(off, corner);
    }
    if (focus) touch.querySelector(`[data-focus="${focus}"]`)?.focus({ preventScroll: true });
  };

  const keep = (next) => app.change([{ kind: "layout", id: "draft", content: next }]);
  const change = async (next) => {
    if (!next) return app.say("There is no room for that.");
    await keep(next);
  };
  const remove = (widget) => {
    chosen = null;
    return change(turnOff(layout, widget, rules));
  };

  const keys = (e, item) => {
    if (e.key === "Delete" || e.key === "Backspace") {
      e.preventDefault();
      remove(item.widget);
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
    stage.classList.add("moving");
    target.setPointerCapture(start.pointerId);
    const move = (e) => {
      const next = at((e.clientX - start.clientX) / scale, (e.clientY - start.clientY) / scale, before);
      if (!next || JSON.stringify(next) === JSON.stringify(last)) return;
      last = next;
      layout = next;
      drawPicture();
      // The touched elements stay in the page and only change their place: a new one would lose the finger.
      for (const i of next.items) place(touch.querySelector(`[data-widget="${i.widget}"]`), boxOf(i, rules), scale);
    };
    const end = (kept) => () => {
      target.removeEventListener("pointermove", move);
      target.removeEventListener("pointerup", up);
      target.removeEventListener("pointercancel", cancel);
      stage.classList.remove("moving");
      app.holding = false;
      layout = before;
      if (kept && last !== before) change(last);
      else {
        draw();
        app.catchUp();
      }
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
  touch.addEventListener("pointerdown", (e) => {
    const area = e.target.closest(".area");
    if (!area || e.button) return;
    const item = layout.items.find((i) => i.widget === area.dataset.widget);
    const stop = () => {
      clearTimeout(timer);
      area.removeEventListener("pointermove", slip);
      for (const name of ["pointerup", "pointercancel"]) area.removeEventListener(name, stop);
    };
    const slip = (m) => Math.hypot(m.clientX - e.clientX, m.clientY - e.clientY) > SLIP && stop();
    const timer = setTimeout(() => {
      stop();
      held = true;
      chosen = item.widget;
      navigator.vibrate?.(15);
      const step = boxOf({ x: 1, y: 1, w: 1, h: 1 }, rules);
      const zero = boxOf({ x: 0, y: 0, w: 1, h: 1 }, rules);
      const stepX = step.left - zero.left;
      const stepY = step.top - zero.top;
      for (const other of touch.querySelectorAll(".area")) other.classList.toggle("chosen", other === area);
      follow(e, area, (dx, dy, before) =>
        moveWidget(before, item.widget, Math.round(item.x + dx / stepX), Math.round(item.y + dy / stepY), rules));
      for (const name of ["pointerup", "pointercancel"]) area.addEventListener(name, () => setTimeout(() => (held = false)), { once: true });
    }, HOLD);
    area.addEventListener("pointermove", slip);
    for (const name of ["pointerup", "pointercancel"]) area.addEventListener(name, stop);
  });
  touch.addEventListener("touchmove", (e) => held && e.preventDefault(), { passive: false });
  touch.addEventListener("contextmenu", (e) => e.preventDefault());

  const fit = () => {
    scale = stage.clientWidth / width;
    stage.style.height = height * scale + "px";
    picture.style.transform = `scale(${scale})`;
    guides.replaceChildren(...Array.from({ length: rules.columns }, (_, x) => {
      const box = boxOf({ x, y: 0, w: 1, h: rules.rows }, rules);
      const guide = h("i", {});
      place(guide, box, scale);
      return guide;
    }));
    draw();
  };

  const off = layout.off;
  const chip = (text, act) => h("button", { type: "button", class: "small", onclick: act }, "+ " + text);
  const unused = Object.keys(rules.widgets).filter((w) => !used.includes(w)).map(label);
  return {
    title: "Edit dashboard",
    parent: "settings",
    body: [
      damaged && h("p", { class: "note-box" }, "The saved draft was damaged, so this is the start layout."),
      stage,
      h("p", { class: "hint" }, "Tap a widget to choose it. Hold it to move it, drag its corner to resize it. This is a draft, saved on this phone."),
      h("div", { class: "chips" },
        h("button", { type: "button", class: "small", "aria-pressed": String(isDark), "data-focus": "dark", onclick: () => { dark = !isDark; app.render(); } }, isDark ? "Show light" : "Show dark"),
        layout.weather && h("button", { type: "button", class: "small", "data-focus": "weather", onclick: () => change({ ...layout, weather: false }) }, "Weather off")),
      (off.length > 0 || !layout.weather) && [
        h("h2", {}, "Turned off"),
        h("div", { class: "chips" },
          !layout.weather && chip("Weather", () => change({ ...layout, weather: true })),
          off.map((w) => chip(label(w), () => { chosen = w; change(bringBack(layout, w, rules)); }))),
      ],
      unused.length > 0 && h("p", { class: "hint" }, `Off in Settings: ${unused.join(", ")}.`),
      h("button", { type: "button", class: "main", disabled: true, "aria-describedby": "why" }, "Send to Kindle"),
      h("p", { class: "hint", id: "why" }, "Connect a Kindle first"),
    ],
    actions: [app.barButton("Reset", () => app.ask({ title: "Back to the start layout?", text: "Your draft is replaced.", yes: "Reset" }, () => {
      chosen = null;
      return keep(startLayout(rules));
    }))],
    shown: fit,
    resized: fit,
  };
}

// As many notes as fit. When not even the first one does, it ends with "...".
function fitNotes(panel) {
  if (!panel.classList.contains("notes")) return;
  const list = panel.querySelector("ul");
  if (!list) return;
  const room = panel.getBoundingClientRect().bottom - list.getBoundingClientRect().top;
  const by = panel.getBoundingClientRect().height / panel.offsetHeight;
  const space = room / by - 18;
  while (list.children.length > 1 && list.offsetHeight > space) list.lastElementChild.remove();
  if (list.offsetHeight > space) {
    const text = list.firstElementChild.firstElementChild;
    text.classList.add("cut");
    text.style.webkitLineClamp = String(Math.max(1, Math.floor(space / parseFloat(getComputedStyle(text).lineHeight))));
  }
}
