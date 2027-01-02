import { h, ic, monthTitle, dayMonth, shortDate, longDate, count, newId } from "./dom.js";
import { calendar as drawMonth, choices, symbol, symbolNames } from "./draw.js";
import { addDays, addMonths, daysOf, eventsOfMonth, isDate, isMonth, monthOf, orderAtEnd } from "../shared/rules.js";
import { NAME_LIMIT } from "../shared/view.js";

const FIRST = "1900-01";
const LAST = "2199-12";
const FIRST_DAY = FIRST + "-01";
const LAST_DAY = LAST + "-31";
const REPEATS = { never: "Never", month: "Monthly", year: "Yearly" };
const LONGEST = { month: [28, "month"], year: [365, "year"] };
const typeOf = (app, event) => app.view.types.find((t) => t.id === event.type);
const nameOf = (app, event) => event.name || (typeOf(app, event)?.name ?? "Event");
const clean = (text) => text.replace(/\s+/g, " ").trim().toWellFormed();
const inRange = (date) => isDate(date) && date >= FIRST_DAY && date <= LAST_DAY;
const from = (date, days) => addDays(date, days - 1);

const between = (date, end) =>
  end === date ? shortDate(date) : monthOf(end) === monthOf(date) ? `${Number(date.slice(8))}–${shortDate(end)}` : `${shortDate(date)} – ${shortDate(end)}`;

// `place` is a month or a day, or nothing for the present month.
export function calendar(app, place) {
  const { view, today } = app;
  const chosen = isDate(place) ? place : null;
  const month = chosen ? monthOf(chosen) : isMonth(place) ? place : monthOf(today);
  if (month < FIRST || month > LAST) return null;
  const show = (to) => app.replace("calendar/" + to);
  const arrow = (label, name, by) => {
    const to = addMonths(month, by);
    return h("button", { type: "button", class: "reach", "aria-label": label, "data-focus": name, disabled: to < FIRST || to > LAST, onclick: () => show(to) }, ic(name));
  };
  const events = eventsOfMonth(view.events, view.types, month).filter((e) => !chosen || (e.date <= chosen && chosen <= e.end));
  const row = ({ date, end, event }) => {
    const type = typeOf(app, event);
    const days = daysOf(event);
    const details = [event.name && type?.name, { month: "every month", year: "every year" }[event.repeat], days > 1 && `${days} days`].filter(Boolean).join(", ");
    return app.link("event/edit/" + encodeURIComponent(event.id), { class: "rw", "data-focus": `event-${event.id}-${date}` },
      symbol(type?.symbol ?? "dot-empty", " es"),
      h("div", { class: "g" }, h("b", { dir: "auto" }, nameOf(app, event)), details && h("p", {}, details[0].toUpperCase() + details.slice(1))),
      h("em", {}, between(date, end)));
  };
  return {
    title: "Calendar",
    actions: app.link("event/new/" + (chosen ?? (month === monthOf(today) ? today : month + "-01")), { class: "reach", "aria-label": "Add event", "data-focus": "add" }, ic("plus")),
    body: [
      h("div", { class: "mt" }, arrow("Month before", "back", -1), h("h3", { "aria-live": "polite" }, monthTitle(month)), arrow("Next month", "forward", 1)),
      h("div", { class: "card" }, drawMonth({ view, month, today, chosen, onDay: (date) => show(date === chosen ? month : date) })),
      h("div", { class: "sh" }, h("span", {}, chosen ? dayMonth(chosen) : "Events this month"), app.link("types", { class: "link reach", "data-focus": "types" }, "Event types")),
      events.length ? h("div", { class: "card ls" }, events.map(row)) : h("p", { class: "hp2" }, chosen ? "Nothing on this day" : "Nothing this month"),
    ],
  };
}

// The phone's own date field, unseen, over one that is drawn like the design.
function dateField(id, shown, onchange) {
  const text = h("span", {});
  const input = h("input", {
    id, type: "date", min: FIRST_DAY, max: LAST_DAY, onchange,
    // With a mouse only the small sign of the browser's own field would open it.
    onclick: () => { if (matchMedia("(pointer: fine)").matches) try { input.showPicker(); } catch { /* It can still be typed. */ } },
  });
  const element = h("div", { class: "fld" }, text, ic("date"), input);
  const draw = () => {
    const [value, words, faint] = shown();
    if (input.value !== value) input.value = value;
    text.textContent = words;
    element.classList.toggle("mu", Boolean(faint));
  };
  return { element, input, draw };
}

export function eventForm(app, id, date) {
  const { view } = app;
  const event = id && view.events.find((e) => e.id === id);
  if (id && !event) return null;
  const key = id ?? newId();
  // What was typed before New type was opened from here.
  const kept = history.state?.draft;
  const first = event?.date ?? (inRange(date) ? date : app.today);
  const now = kept ?? { name: event?.name ?? "", type: (event ? typeOf(app, event) : view.types[0])?.id, date: first, days: event ? daysOf(event) : 1, repeat: event?.repeat ?? "never" };
  if (kept && view.types.some((t) => t.id === app.made)) now.type = app.made;
  app.made = null;

  const name = h("input", { id: "name", class: "fld", type: "text", maxlength: NAME_LIMIT, dir: "auto", autocomplete: "off", value: now.name });
  const begin = dateField("date", () => [now.date, longDate(now.date)], () => {
    const value = begin.input.value;
    if (inRange(value)) {
      now.date = value;
      if (from(value, now.days) > LAST_DAY) now.days = 1;
    } else if (value) app.problem("Choose a date between 1900 and 2199.");
    draw();
  });
  const end = dateField("end", () => (now.days > 1 ? [from(now.date, now.days), longDate(from(now.date, now.days))] : ["", "Same day", true]), () => {
    const value = end.input.value;
    if (value && value < now.date) app.problem("The end cannot be before the start.");
    else if (value && !inRange(value)) app.problem("Choose a date between 1900 and 2199.");
    else now.days = value ? daysOf({ date: now.date, end: value, repeat: "never" }) : 1;
    draw();
  });
  const types = choices("type", view.types.map((t) => ({ value: t.id, label: [symbol(t.symbol), h("span", { dir: "auto" }, t.name)] })), now.type);
  const repeat = choices("repeat", Object.entries(REPEATS).map(([value, label]) => ({ value, label })), now.repeat, "seg");
  const hint = h("p", { class: "hp", "aria-live": "polite", hidden: true });
  const draw = () => {
    now.repeat = repeat.value();
    begin.draw();
    end.draw();
    end.input.min = now.date;
    hint.textContent = now.repeat === "month" && Number(now.date.slice(8)) > 28 ? "In shorter months it begins on the last day."
      : now.repeat === "year" && now.date.slice(5) === "02-29" ? "In other years it begins on 28 February." : "";
    hint.hidden = !hint.textContent;
  };
  draw();
  repeat.element.addEventListener("change", draw);
  types.element.append(h("button", { type: "button", class: "cp", onclick: () => {
    history.replaceState({ ...history.state, draft: { ...now, name: name.value, type: types.value() } }, "");
    app.go("types/new");
  } }, "+ New type"));

  const save = () => {
    if (!types.value()) return app.formProblem(types.element.querySelector("input, button"), "Choose a type.");
    const [most, what] = LONGEST[now.repeat] ?? [Infinity];
    if (now.days > most) return app.formProblem(end.input, `An event that repeats every ${what} can have ${most} days at most.`);
    const content = { name: clean(name.value), type: types.value(), date: now.date, repeat: now.repeat, ...(now.days > 1 && { end: from(now.date, now.days) }) };
    return app.change([event ? { kind: "event", id: key, update: ({ end: old, ...c }) => ({ ...c, ...content }) } : { kind: "event", id: key, content }]);
  };
  const remove = () => app.ask({
    title: "Delete this event?",
    text: nameOf(app, event) + (event.repeat === "never" ? "" : ". It is deleted from every month and year."),
    yes: "Delete",
  }, async () => (await app.change([{ kind: "event", id: key, deleted: true }])) && app.back());
  return app.form({
    title: event ? "Edit event" : "Add event", parent: "calendar", first: event || kept ? null : name, save,
    body: [
      h("label", { class: "lb", for: "name" }, "Name"), name,
      h("span", { class: "lb", id: "l-type" }, "Type"), named(types.element, "l-type"),
      h("div", { class: "two" },
        h("div", {}, h("label", { class: "lb", for: "date" }, "From"), begin.element),
        h("div", {}, h("label", { class: "lb", for: "end" }, "To"), end.element)),
      h("span", { class: "lb", id: "l-repeat" }, "Repeat"), named(repeat.element, "l-repeat"), hint,
      event && h("button", { type: "button", class: "bt reach", onclick: remove }, "Delete"),
    ],
  });
}

function named(element, by) {
  element.setAttribute("aria-labelledby", by);
  return element;
}

export function types(app) {
  const { view } = app;
  return {
    title: "Event types", parent: "calendar",
    actions: app.link("types/new", { class: "reach", "aria-label": "New type", "data-focus": "add" }, ic("plus")),
    body: view.types.length
      ? h("div", { class: "card ls tight" }, view.types.map((t) => app.link("types/edit/" + encodeURIComponent(t.id), { class: "rw", "data-focus": "type-" + t.id },
        symbol(t.symbol, " es"), h("div", { class: "g" }, h("b", { dir: "auto" }, t.name)), h("em", {}, count(view.events.filter((e) => e.type === t.id).length, "event")), ic("forward"))))
      : h("p", { class: "hp2" }, "No types yet"),
  };
}

export function typeForm(app, id) {
  const { view } = app;
  const type = id && view.types.find((t) => t.id === id);
  if (id && !type) return null;
  const key = id ?? newId();
  const name = h("input", { id: "name", class: "fld", type: "text", maxlength: NAME_LIMIT, dir: "auto", autocomplete: "off", value: type?.name ?? "", required: true });
  const free = symbolNames().find((s) => !view.types.some((t) => t.symbol === s.id)) ?? symbolNames()[0];
  const symbols = choices("symbol", symbolNames().map((s) => ({ value: s.id, label: symbol(s.id), hidden: s.name })), type?.symbol ?? free.id, "sg");
  const save = async () => {
    const value = clean(name.value);
    if (!value) return app.formProblem(name, "Give it a name first.");
    const content = { name: value, symbol: symbols.value() };
    const saved = await app.change([type
      ? { kind: "event-type", id: key, update: (c) => ({ order: type.order, ...c, ...content }) }
      : { kind: "event-type", id: key, content: { ...content, order: orderAtEnd(view.types) } }]);
    if (saved && !type) app.made = key;
    return saved;
  };
  return app.form({
    title: type ? "Edit type" : "New type", parent: "types", first: type ? null : name, save,
    body: [
      h("label", { class: "lb", for: "name" }, "Name"), name,
      h("span", { class: "lb", id: "l-symbol" }, "Symbol"), named(symbols.element, "l-symbol"),
      type && h("button", { type: "button", class: "bt reach", onclick: () => removeType(app, type) }, "Delete"),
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
    yes: "Delete",
    check: () => (fate.value() ? null : "Choose one first."),
  }, () => finish(inUse.map((e) => fate.value() === "delete"
    ? { kind: "event", id: e.id, deleted: true }
    : { kind: "event", id: e.id, update: (c) => c && { ...c, type: fate.value().slice(3) } })));
}
