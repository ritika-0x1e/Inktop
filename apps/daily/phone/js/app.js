// Starts Daily: loads the data, shows the page of the address, and keeps both in step.

import { h, ic } from "./dom.js";
import { useSymbols } from "./draw.js";
import * as store from "./store.js";
import { home } from "./page-home.js";
import { notes, archive } from "./page-notes.js";
import { exercise } from "./page-exercise.js";
import { calendar, eventForm, types, typeForm } from "./page-calendar.js";
import { settings, look, weekStart, widgets, leetcode, backup } from "./page-settings.js";
import { dashboard } from "./page-dashboard.js";
import { mergeEntries } from "../shared/data.js";
import { localDate } from "../shared/rules.js";
import { defaultEntries, makeView } from "../shared/view.js";

const PAGES = [
  ["notes/archive", archive],
  ["notes", notes],
  ["exercise", exercise],
  ["calendar/", calendar],
  ["calendar", (app) => calendar(app)],
  ["event/new/", (app, date) => eventForm(app, null, date)],
  ["event/edit/", (app, id) => eventForm(app, id)],
  ["types/new", (app) => typeForm(app)],
  ["types/edit/", (app, id) => typeForm(app, id)],
  ["types", types],
  ["settings", settings],
  ["dashboard", dashboard],
  ["leetcode", leetcode],
  ["look", look],
  ["week-start", weekStart],
  ["widgets", widgets],
  ["backup", backup],
  ["", home],
];

const PROBLEMS = {
  full: "Could not be saved: this phone's storage is full. Nothing on this page was lost. Free some space and try again.",
  blocked: "This browser does not let Daily keep anything. Private windows and blocked site data cause this.",
  newer: "The data here is from a newer version of Daily. It is left as it is. Close Daily and open it again to get that version.",
  failed: "Could not be saved. Nothing on this page was lost. Try again.",
};

const root = document.getElementById("app");
const messages = document.getElementById("messages");
const route = () => location.hash.replace(/^#\/?/, "");
let page = null;
let waiting = false;

const app = {
  state: { entries: [], damaged: [] },
  defaults: [],
  view: null,
  today: localDate(new Date()),
  holding: false,
  // The type that was just made, for an event form that waits for it.
  made: null,
  dateOf: (time) => localDate(new Date(time)),

  // --- Going about
  go(to) {
    app.made = null;
    keepPlace();
    history.pushState({ from: route() }, "", "#/" + to);
    render();
    scrollTo(0, 0);
  },
  // Another view of the same page: the month, a day. The page stays where it is.
  replace(to) {
    history.replaceState(history.state, "", "#/" + to);
    render(true);
  },
  back() {
    // Only an entry made by `go` knows where it came from; its neighbour in the history is that page.
    if (typeof history.state?.from === "string") history.back();
    else {
      history.replaceState(null, "", "#/" + (page?.parent ?? ""));
      render();
      scrollTo(0, 0);
    }
  },
  link(to, props, ...children) {
    return h("a", {
      ...props, href: "#/" + to,
      onclick: (e) => {
        if (e.ctrlKey || e.metaKey || e.shiftKey || e.button) return;
        e.preventDefault();
        app.go(to);
      },
    }, children);
  },

  // --- Data
  async change(list) {
    return keep(() => store.change(list, (kind, id) => app.defaults.find((e) => e.kind === kind && e.id === id)));
  },
  mergeIn: (entries, damaged) => keep(() => store.mergeIn(entries, damaged)),

  // True when a new day has begun since the page was drawn; the page is drawn again.
  checkDay() {
    const now = localDate(new Date());
    if (now === app.today) return false;
    app.today = now;
    refresh();
    return true;
  },

  // --- Telling and asking
  say: (text) => message(text, false),
  problem: (text) => message(text, true),
  // Only for screen readers.
  whisper(text) {
    const line = h("p", { class: "only-heard" }, text);
    messages.append(line);
    setTimeout(() => line.remove(), 3000);
  },
  formProblem(field, text) {
    app.problem(text);
    field.focus();
    return false;
  },
  ask({ title, text, quote, extra, yes, check, cancelled }, act) {
    const close = () => {
      dialog.close();
      dialog.remove();
    };
    const cancel = () => {
      close();
      cancelled?.();
      app.catchUp();
    };
    const wrong = h("p", { class: "wrong", role: "alert" });
    const dialog = h("dialog", { class: "dim", "aria-labelledby": "ask-title", oncancel: (e) => { e.preventDefault(); cancel(); } },
      h("div", { class: "dlg" }, h("h3", { id: "ask-title" }, title),
      text && h("p", { class: quote ? "bd quote" : "bd", dir: quote ? "auto" : null }, text),
      extra, wrong,
      h("div", { class: "dialog-buttons" },
        h("button", { type: "button", class: "bt reach", onclick: cancel }, "Cancel"),
        h("button", { type: "button", class: "bt k reach", onclick: () => {
          const problem = check?.();
          if (problem) return wrong.replaceChildren(problem);
          close();
          return act();
        } }, yes))));
    document.body.append(dialog);
    dialog.showModal();
  },

  // A page with fields. It is never drawn again while it is open, so nothing typed is lost.
  form({ title, parent, first, save, body }) {
    let busy = false;
    const submit = async (e) => {
      e?.preventDefault();
      if (busy) return;
      busy = true;
      const saved = await save();
      busy = false;
      if (saved) app.back();
    };
    const id = "form";
    return {
      title, parent, form: true,
      body: h("form", { id, novalidate: true, class: "pg", onsubmit: submit }, body),
      main: "whole",
      actions: h("button", { type: "submit", form: id, class: "bt k reach" }, "Save"),
      shown: () => first?.focus(),
    };
  },

  render: () => render(true),
  catchUp() {
    if (waiting) refresh();
  },
};

async function keep(work) {
  try {
    await work();
    messages.querySelector(".problem")?.remove();
  } catch (error) {
    app.problem(PROBLEMS[error.reason] ?? PROBLEMS.failed);
    redraw();
    return false;
  }
  try {
    await reload();
  } catch (error) {
    app.problem(PROBLEMS[error.reason] ?? PROBLEMS.failed);
  }
  // The dashboard and other pages show the change at once; a form is left by its own Save.
  redraw();
  return true;
}

// A form is left by its own Save. A page with `update` takes in what is new by itself, so that writing goes on undisturbed.
function redraw() {
  if (page?.update) page.update();
  else if (!page?.form) render(true);
}

async function reload() {
  app.state = await store.load();
  app.view = makeView(mergeEntries(app.defaults, app.state.entries), app.symbols);
  window.inktopDailyTheme(app.view.settings.theme);
}

// Draws the open page again when that disturbs nobody.
function refresh() {
  waiting = page?.form || app.holding || document.querySelector("dialog[open]") !== null;
  if (!waiting) redraw();
}

function message(text, problem) {
  const box = h("div", { class: "message" + (problem ? " problem" : ""), role: problem ? "alert" : null }, h("p", {}, text));
  if (problem) box.append(h("button", { type: "button", "aria-label": "Close message", class: "reach", onclick: () => box.remove() }, ic("close")));
  // Long ones stay longer, so that they can be read.
  else setTimeout(() => box.remove(), Math.max(3500, text.length * 80));
  messages.replaceChildren(box);
}

function findPage() {
  const now = route();
  for (const [name, make] of PAGES) {
    if (name.endsWith("/") ? now.startsWith(name) : now === name) {
      try {
        return make(app, decodeURIComponent(now.slice(name.length)));
      } catch (error) {
        if (error instanceof URIError) return null;
        throw error;
      }
    }
  }
  return null;
}

// `same`: the same page once more, so the focus stays where it was.
function render(same = false) {
  waiting = false;
  page?.leave?.();
  const focus = same ? document.activeElement?.dataset?.focus : null;
  document.querySelectorAll("dialog").forEach((d) => d.remove());
  page = findPage();
  if (!page) {
    history.replaceState(history.state, "", "#/");
    page = home(app);
  }
  document.title = page.title === "Daily" ? "Daily" : `${page.title} · Daily`;
  root.replaceChildren(
    page.home ? "" : h("header", { class: "tb" },
      h("button", { type: "button", class: "reach", "aria-label": "Back", "data-focus": "back", onclick: () => app.back() }, ic("back")),
      h("h1", { tabindex: -1 }, page.title), page.actions ?? ""),
    h("main", { class: page.main ?? "pg" }, page.body), page.bar ?? "");
  page.shown?.();
  if (same && focus) [...document.querySelectorAll("[data-focus]")].find((e) => e.dataset.focus === focus)?.focus({ preventScroll: true });
  else if (!same && !page.form) root.querySelector("h1")?.focus({ preventScroll: true });
}

// The place on the page belongs to its entry in the history, so that Back finds it again.
const keepPlace = () => history.replaceState({ ...history.state, place: scrollY }, "");
const takePlace = () => scrollTo(0, history.state?.place ?? 0);

function watchTheDay() {
  const now = new Date();
  const midnight = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
  setTimeout(() => {
    app.checkDay();
    watchTheDay();
  }, Math.min(midnight - now + 500, 3600000));
}

// Once for each version. A version is known by the name of the store that the service worker keeps its files in.
async function tellNewVersion() {
  const TOLD = "inktop-daily-told";
  const own = document.querySelector('meta[name="daily-version"]').content;
  const others = (await caches.keys()).filter((name) => name.startsWith("inktop-daily-files-") && !name.endsWith("-" + own)).sort().join();
  if (!others || localStorage.getItem(TOLD) === others) return;
  localStorage.setItem(TOLD, others);
  app.say("A new version is loaded. Close Daily completely and open it again to use it.");
}

async function watchForUpdates() {
  if (!("serviceWorker" in navigator)) return;
  try {
    const registration = await navigator.serviceWorker.register("sw.js", { updateViaCache: "none" });
    const look = () => registration.waiting && navigator.serviceWorker.controller && tellNewVersion().catch(() => {});
    const follow = (worker) => worker?.addEventListener("statechange", look);
    follow(registration.installing);
    registration.addEventListener("updatefound", () => follow(registration.installing));
    look();
    let last = Date.now();
    document.addEventListener("visibilitychange", () => {
      if (document.visibilityState !== "visible" || Date.now() - last < 3600000) return;
      last = Date.now();
      registration.update().catch(() => {});
    });
  } catch {
    // Without it Daily still works, only not offline.
  }
}

async function start() {
  const json = async (name) => (await fetch(`shared/${name}.json`)).json();
  let example;
  let symbols;
  try {
    [example, symbols, app.rules] = await Promise.all([json("config.example"), json("symbols"), json("layout")]);
  } catch {
    root.replaceChildren(h("main", { class: "pg home" }, h("header", { class: "date" }, h("h1", {}, "Daily")), h("p", { class: "hp2" }, "Daily could not be loaded. Check the connection and open it again.")));
    return;
  }
  useSymbols(symbols);
  app.symbols = symbols.symbols;
  app.defaults = defaultEntries(example);
  app.view = makeView(app.defaults, app.symbols);
  try {
    await store.takeBack().catch(() => {});
    await reload();
  } catch (error) {
    if (error.reason === "newer") {
      root.replaceChildren(h("main", { class: "pg home" }, h("header", { class: "date" }, h("h1", {}, "Daily")), h("p", { class: "hp2" }, PROBLEMS.newer)));
      watchForUpdates();
      return;
    }
    app.problem(PROBLEMS[error.reason === "failed" ? "blocked" : error.reason]);
  }
  history.scrollRestoration = "manual";
  render();
  takePlace();
  addEventListener("popstate", () => {
    render();
    takePlace();
  });
  addEventListener("resize", () => page?.resized?.());
  document.addEventListener("visibilitychange", () => (document.visibilityState === "visible" ? app.checkDay() : page?.hide?.()));
  addEventListener("pagehide", () => {
    page?.hide?.();
    keepPlace();
  });
  store.whenOthersChange(async () => {
    await reload().catch(() => {});
    refresh();
  });
  document.fonts?.ready.then(() => page?.resized?.());
  watchTheDay();
  watchForUpdates();
}

start();
