import { h, icon, monthTitle, dayMonth, shortDate, newId } from "./dom.js";
import { calendar as drawMonth, symbol, symbolNames } from "./draw.js";
import { addMonths, eventsOfMonth, isDate, isMonth, monthOf, orderAtEnd } from "../shared/rules.js";
import { NAME_LIMIT } from "../shared/view.js";

const FIRST = "1900-01";
const LAST = "2199-12";
const REPEATS = { never: "Never", month: "Every month", year: "Every year" };
const typeOf = (app, event) => app.view.types.find((t) => t.id === event.type);
const nameOf = (app, event) => event.name || (typeOf(app, event)?.name ?? "Event");
const clean = (text) => text.replace(/\s+/g, " ").trim().toWellFormed();

// `place` is a month or a day, or nothing for the present month.
export function calendar(app, place) {
  const { view, today } = app;
  const chosen = isDate(place) ? place : null;
  const month = chosen ? monthOf(chosen) : isMonth(place) ? place : monthOf(today);
  if (month < FIRST || month > LAST) return null;
  const show = (to) => app.replace("calendar/" + to);
  const arrow = (label, name, by) => {
    const to = addMonths(month, by);
    return h("button", { type: "button", class: "arrow", "aria-label": label, "data-focus": name, disabled: to < FIRST || to > LAST, onclick: () => show(to) }, icon(name));
  };
  const events = eventsOfMonth(view.events, view.types, month).filter((e) => !chosen || e.date === chosen);
  const row = ({ date, event }) => {
    const type = typeOf(app, event);
    const details = [event.name && type?.name, event.repeat !== "never" && REPEATS[event.repeat].toLowerCase()].filter(Boolean).join(", ");
    return h("li", {}, app.link("event/edit/" + encodeURIComponent(event.id), { class: "event", "data-focus": "event-" + event.id },
      symbol(type?.symbol ?? "dot-empty"),
      h("span", { class: "grow" }, h("span", { dir: "auto" }, nameOf(app, event)), details && h("small", {}, details)),
      h("span", { class: "when" }, shortDate(date))));
  };
  return {
    title: "Calendar",
    body: [
      h("div", { class: "month-head" },
        arrow("Month before", "left", -1),
        h("h2", { "aria-live": "polite" }, monthTitle(month)),
        arrow("Next month", "right", 1)),
      drawMonth({ view, month, today, chosen, onDay: (date) => show(date === chosen ? month : date) }),
      month !== monthOf(today) && h("button", { type: "button", class: "small", onclick: () => show(monthOf(today)) }, "Back to this month"),
      h("h2", {}, chosen ? dayMonth(chosen) : "Events"),
      events.length ? h("ul", { class: "rows" }, events.map(row)) : h("p", { class: "hint" }, chosen ? "Nothing on this day." : "Nothing this month."),
      chosen && h("button", { type: "button", class: "small", onclick: () => show(month) }, "Show the whole month"),
    ],
    actions: [
      app.barLink("types", "Types"),
      app.barLink("event/new/" + (chosen ?? (month === monthOf(today) ? today : month + "-01")), "Add event"),
    ],
  };
}

export function eventForm(app, id, date) {
  const { view } = app;
  const event = id && view.events.find((e) => e.id === id);
  if (id && !event) return null;
  const key = id ?? newId();
  if (!view.types.length) {
    return { title: "Add event", parent: "calendar", body: [h("p", { class: "hint" }, "Every event has a type. Make a type first."), app.link("types/new", { class: "main" }, "New type")] };
  }
  const chosenType = typeOf(app, event ?? { type: view.types[0].id });
  const name = h("input", { id: "name", type: "text", maxlength: NAME_LIMIT, dir: "auto", autocomplete: "off", value: event?.name ?? "" });
  const day = h("input", { id: "date", type: "date", min: FIRST + "-01", max: LAST + "-31", required: true, value: event?.date ?? (isDate(date) ? date : app.today) });
  const types = choices("type", view.types.map((t) => ({ value: t.id, label: [symbol(t.symbol), h("span", { dir: "auto" }, t.name)] })), chosenType?.id);
  const repeat = choices("repeat", Object.entries(REPEATS).map(([value, label]) => ({ value, label })), event?.repeat ?? "never");
  const hint = h("p", { class: "hint", "aria-live": "polite" });
  const explain = () => {
    const d = Number(day.value.slice(8));
    const feb = day.value.slice(5) === "02-29";
    hint.textContent = repeat.value() === "month" && d > 28 ? "In shorter months it falls on the last day."
      : repeat.value() === "year" && feb ? "In other years it falls on 28 February." : "";
  };
  explain();
  const save = () => {
    if (!isDate(day.value) || monthOf(day.value) < FIRST || monthOf(day.value) > LAST) return app.formProblem(day, "Choose a date between 1900 and 2199.");
    if (!types.value()) return app.formProblem(types.element.querySelector("input"), "Choose a type.");
    const content = { name: clean(name.value), type: types.value(), date: day.value, repeat: repeat.value() };
    return app.change([event ? { kind: "event", id: key, update: (c) => ({ ...c, ...content }) } : { kind: "event", id: key, content }]);
  };
  const remove = () => app.ask({
    title: "Delete this event?",
    text: nameOf(app, event) + (event.repeat === "never" ? "" : ". It is deleted from every month and year."),
    yes: "Delete",
  }, async () => (await app.change([{ kind: "event", id: key, deleted: true }])) && app.back());
  return app.form({
    title: event ? "Edit event" : "Add event", parent: "calendar", first: event ? null : name, save,
    body: [
      h("label", { for: "name" }, "Name, if it needs one"), name,
      h("fieldset", {}, h("legend", {}, "Type"), types.element),
      h("label", { for: "date" }, "Date"), day,
      h("fieldset", { onchange: explain }, h("legend", {}, "Repeat"), repeat.element), hint,
      event && h("button", { type: "button", class: "plain", onclick: remove }, "Delete event"),
    ],
    oninput: explain,
  });
}

// A group of radio buttons drawn as boxes.
export function choices(name, list, chosen, look = "") {
  const element = h("div", { class: "choices " + look }, list.map(({ value, label, hidden }) =>
    h("label", { class: "choice" }, h("input", { type: "radio", name, value, checked: value === chosen, "aria-label": hidden }), h("span", {}, label))));
  return { element, value: () => element.querySelector("input:checked")?.value };
}

export function types(app) {
  return {
    title: "Event types",
    parent: "calendar",
    body: [
      app.view.types.length
        ? h("ul", { class: "rows" }, app.view.types.map((t) => h("li", {},
          app.link("types/edit/" + encodeURIComponent(t.id), { class: "event", "data-focus": "type-" + t.id }, symbol(t.symbol),
            h("span", { class: "grow" }, h("span", { dir: "auto" }, t.name), t.hideOnLock && h("small", {}, "Hidden on the lock screen")), icon("right")))))
        : h("p", { class: "hint" }, "No types yet."),
    ],
    actions: [app.barLink("types/new", "New type")],
  };
}

export function typeForm(app, id) {
  const { view } = app;
  const type = id && view.types.find((t) => t.id === id);
  if (id && !type) return null;
  const key = id ?? newId();
  const name = h("input", { id: "name", type: "text", maxlength: NAME_LIMIT, dir: "auto", autocomplete: "off", value: type?.name ?? "", required: true });
  const free = symbolNames().find((s) => !view.types.some((t) => t.symbol === s.id)) ?? symbolNames()[0];
  const symbols = choices("symbol", symbolNames().map((s) => ({ value: s.id, label: symbol(s.id), hidden: s.name })), type?.symbol ?? free.id, "symbols");
  const hide = h("input", { type: "checkbox", role: "switch", checked: type ? type.hideOnLock : true });
  const save = () => {
    const value = clean(name.value);
    if (!value) return app.formProblem(name, "Give it a name first.");
    const content = { name: value, symbol: symbols.value(), hideOnLock: hide.checked };
    return app.change([type
      ? { kind: "event-type", id: key, update: (c) => ({ order: type.order, ...c, ...content }) }
      : { kind: "event-type", id: key, content: { ...content, order: orderAtEnd(view.types) } }]);
  };
  return app.form({
    title: type ? "Edit type" : "New type", parent: "types", first: type ? null : name, save,
    body: [
      h("label", { for: "name" }, "Name"), name,
      h("fieldset", {}, h("legend", {}, "Symbol"), symbols.element),
      h("label", { class: "switch-row" }, h("span", { class: "grow" }, "Hide on lock screen", h("small", {}, "It still shows in the app")), hide),
      type && h("button", { type: "button", class: "plain", onclick: () => removeType(app, type) }, "Delete type"),
    ],
  });
}

function removeType(app, type) {
  const inUse = app.view.events.filter((e) => e.type === type.id);
  const gone = { kind: "event-type", id: type.id, deleted: true };
  const finish = async (changes) => (await app.change([...changes, gone])) && app.back();
  if (!inUse.length) return app.ask({ title: "Delete this type?", text: type.name, yes: "Delete" }, () => finish([]));
  const others = app.view.types.filter((t) => t.id !== type.id);
  const fate = choices("fate", [
    ...others.map((t) => ({ value: "to:" + t.id, label: [symbol(t.symbol), h("span", { dir: "auto" }, t.name)] })),
    { value: "delete", label: "Delete them too" },
  ]);
  const one = inUse.length === 1;
  return app.ask({
    title: `Delete "${type.name}"?`,
    text: `${one ? "1 event uses" : inUse.length + " events use"} this type. What should happen to ${one ? "it" : "them"}?`,
    extra: fate.element,
    yes: "Delete type",
    check: () => (fate.value() ? null : "Choose one first."),
  }, () => finish(inUse.map((e) => fate.value() === "delete"
    ? { kind: "event", id: e.id, deleted: true }
    : { kind: "event", id: e.id, update: (c) => c && { ...c, type: fate.value().slice(3) } })));
}
