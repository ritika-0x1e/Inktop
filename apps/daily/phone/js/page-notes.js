import { h, icon, newId } from "./dom.js";
import { moveInOrder, orderAtEnd } from "../shared/rules.js";

const clean = (text) => text.replace(/\r\n?/g, "\n").trim().toWellFormed();

export function notes(app) {
  const { notes: list } = app.view;
  const set = (id, change) => app.change([{ kind: "note", id, update: (c) => c && { ...c, ...change } }]);

  let bar = null;
  const closeBar = (focus) => {
    if (!bar) return;
    const { margin, element } = bar;
    bar = null;
    element.remove();
    margin.setAttribute("aria-expanded", "false");
    if (focus) margin.focus();
  };

  const openBar = (note, row, margin) => {
    const again = bar?.margin === margin;
    closeBar();
    if (again) return;
    const button = (label, act) => h("button", { type: "button", onclick: () => { closeBar(true); act(); } }, label);
    const element = h("div", { class: "note-bar", role: "group", "aria-label": "Change this note" },
      button(note.done ? "Not done" : "Done", () => set(note.id, { done: !note.done })),
      button("Edit", () => app.go("notes/edit/" + encodeURIComponent(note.id))),
      button("Archive", async () => (await set(note.id, { archived: true })) && app.say("Moved to the archive.")),
      button("Delete", () => askDelete(app, note)));
    row.append(element);
    bar = { margin, element };
    margin.setAttribute("aria-expanded", "true");
    // Under the note, or above it when the bottom bar would cover it.
    const bottom = document.querySelector(".bottom-bar").getBoundingClientRect().top;
    if (element.getBoundingClientRect().bottom > bottom - 2) element.classList.add("above");
    element.scrollIntoView({ block: "nearest" });
    element.querySelector("button").focus({ preventScroll: true });
  };

  const move = async (id, to) => {
    const changes = moveInOrder(app.view.notes, id, to);
    if (!changes.length) return app.render();
    await app.change(changes.map((c) => ({ kind: "note", id: c.id, update: (n) => n && { ...n, order: c.order } })));
    app.whisper(`Now number ${app.view.notes.findIndex((n) => n.id === id) + 1} of ${app.view.notes.length}`);
  };

  const row = (note, i) => {
    const element = h("li", { class: "note" + (note.done ? " done" : ""), "data-id": note.id });
    const margin = h("button", {
      type: "button", class: "margin", "data-focus": "note-" + note.id, "aria-expanded": "false",
      "aria-label": "Change: " + note.text, onclick: () => openBar(note, element, margin),
    }, icon("pencil"));
    const grip = h("button", {
      type: "button", class: "grip", "data-focus": "grip-" + note.id, "aria-label": `Move: ${note.text}. Drag, or use the up and down arrows`,
      onpointerdown: (e) => { closeBar(); drag(app, element, e, (to) => move(note.id, to)); },
      onkeydown: (e) => {
        const step = { ArrowUp: -1, ArrowDown: 1 }[e.key];
        if (!step) return;
        e.preventDefault();
        if (i + step >= 0 && i + step < list.length) move(note.id, i + step);
      },
    }, icon("grip"));
    element.append(margin, h("span", { class: "dot", "aria-hidden": "true" }),
      h(note.done ? "s" : "span", { class: "text", dir: "auto" }, note.text), grip);
    return element;
  };

  return {
    title: "Notes",
    lined: true,
    body: [
      h("ul", { class: "notes" }, list.map(row)),
      !list.length && h("p", { class: "note-empty" }, "Nothing here yet. Add your first note."),
    ],
    actions: [app.barLink("notes/archive", "Archive"), app.barLink("notes/new", "Add")],
    onpointerdown: (e) => bar && !bar.element.contains(e.target) && !bar.margin.contains(e.target) && closeBar(),
    onkeydown: (e) => e.key === "Escape" && closeBar(true),
  };
}

const askDelete = (app, note) =>
  app.ask({ title: "Delete this note?", text: note.text, quote: true, yes: "Delete" }, () => app.change([{ kind: "note", id: note.id, deleted: true }]));

// Drags a row. The others step aside; the row itself stays where it is in the page, so the finger keeps hold of it.
function drag(app, row, start, done) {
  if (start.button) return;
  start.preventDefault();
  const grip = start.currentTarget;
  const list = row.parentElement;
  const from = [...list.children].indexOf(row);
  let y = start.clientY;
  let frame = 0;
  grip.setPointerCapture(start.pointerId);
  row.classList.add("held");

  const settle = () => {
    for (let prev = row.previousElementSibling; prev && y < middle(prev); prev = row.previousElementSibling) row.after(prev);
    for (let next = row.nextElementSibling; next && y > middle(next); next = row.nextElementSibling) row.before(next);
  };
  const middle = (e) => {
    const box = e.getBoundingClientRect();
    return box.top + box.height / 2;
  };
  const scroll = () => {
    const end = document.querySelector(".bottom-bar").getBoundingClientRect().top;
    const speed = y < 60 ? y - 60 : y > end - 60 ? y - (end - 60) : 0;
    if (speed) {
      scrollBy(0, Math.max(-14, Math.min(14, speed / 4)));
      settle();
    }
    frame = requestAnimationFrame(scroll);
  };
  const onmove = (e) => {
    y = e.clientY;
    settle();
  };
  const finish = (keep) => () => {
    cancelAnimationFrame(frame);
    grip.removeEventListener("pointermove", onmove);
    grip.removeEventListener("pointerup", up);
    grip.removeEventListener("pointercancel", cancel);
    row.classList.remove("held");
    app.holding = false;
    const to = [...list.children].indexOf(row);
    if (keep && to !== from) done(to);
    else app.render();
  };
  const up = finish(true);
  const cancel = finish(false);
  app.holding = true;
  grip.addEventListener("pointermove", onmove);
  grip.addEventListener("pointerup", up);
  grip.addEventListener("pointercancel", cancel);
  frame = requestAnimationFrame(scroll);
}

export function archive(app) {
  const list = app.view.archive;
  const back = async (note) => {
    const update = (c) => c && { ...c, archived: false };
    if (await app.change([{ kind: "note", id: note.id, update }])) app.say("Put back.");
  };
  return {
    title: "Archive",
    parent: "notes",
    body: list.length
      ? h("ul", { class: "rows" }, list.map((note) =>
        h("li", { class: "archived" + (note.done ? " done" : "") },
          h(note.done ? "s" : "p", { class: "text", dir: "auto" }, note.text),
          h("div", { class: "row-buttons" },
            h("button", { type: "button", class: "small", "aria-label": "Put back: " + note.text, onclick: () => back(note) }, "Put back"),
            h("button", { type: "button", class: "small", "aria-label": "Delete: " + note.text, onclick: () => askDelete(app, note) }, "Delete")))))
      : h("p", { class: "hint" }, "The archive is empty. Archive a note with its pencil."),
  };
}

export function noteForm(app, id) {
  const note = id && app.view.notes.find((n) => n.id === id);
  if (id && !note) return null;
  const key = id ?? newId();
  const { id: _, ...before } = note ?? {};
  const text = h("textarea", { id: "text", rows: 6, maxlength: 5000, dir: "auto", value: note?.text ?? "", required: true });
  const save = () => {
    const value = clean(text.value);
    if (!value) return app.formProblem(text, "Write something first.");
    return app.change([note
      ? { kind: "note", id: key, update: (c) => ({ ...(c ?? before), text: value }) }
      : { kind: "note", id: key, content: { text: value, done: false, archived: false, order: orderAtEnd(app.view.notes) } }]);
  };
  return app.form({ title: note ? "Edit note" : "New note", parent: "notes", first: text, save, body: [h("label", { for: "text" }, "Note"), text] });
}
