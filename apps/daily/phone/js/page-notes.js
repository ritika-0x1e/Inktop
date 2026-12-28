// Notes: a page that is written on directly. One field for each note, always the same one for showing and writing.

import { h, ic, newId, weekdayName, dayMonth } from "./dom.js";
import * as store from "./store.js";
import { moveInOrder, orderAtEnd, weekday } from "../shared/rules.js";
import { stamp } from "../shared/data.js";

const PAUSE = 500;
const BREAKS = ["insertLineBreak", "insertParagraph"];

// What could not be saved when the page was left. It is shown again, and tried again, at the next opening of the page.
const unsaved = new Map();

const sound = (text) => text.replace(/\r\n?/g, "\n").toWellFormed();
const isBlank = (text) => text.trim() === "";

export function notes(app) {
  let rows = [];
  let used = null;
  let bar = null;
  let timer = 0;
  let alive = true;
  const deletes = new Set();
  const orders = new Map();

  const list = h("ul", {});
  const date = h("div", { class: "pd" });
  const paper = h("div", { class: "paper", onclick: tapped, onpointerdown: (e) => bar && !bar.element.contains(e.target) && !bar.row.pen.contains(e.target) && closeBar() },
    date, list, h("div", { class: "curl" }));

  // --- Rows. The last one is always "New note"; it becomes a note with its first character.
  function makeRow({ id = null, text = "", saved = null, done = false, order = 0 } = {}) {
    const row = { id, saved, done, order, sent: null };
    row.field = h("textarea", { rows: 1, dir: "auto", spellcheck: "true", value: text });
    row.copy = h("div", { class: "copy", dir: "auto", "aria-hidden": "true" });
    row.pen = h("button", { type: "button", class: "pen reach", "aria-expanded": "false", onclick: (e) => openBar(row, e.detail === 0) }, ic("pencil"));
    row.grip = h("button", { type: "button", class: "gr reach", onpointerdown: (e) => startDrag(row, e), onmousedown: (e) => e.preventDefault(), onkeydown: (e) => stepBy(row, e) }, ic("drag"));
    row.element = h("li", {}, h("div", { class: "mg" }, h("span", { class: "bu" }), row.pen), h("div", { class: "tx" }, row.copy, row.field), row.grip);
    row.element.addEventListener("focusin", () => use(row));
    row.element.addEventListener("focusout", (e) => !row.element.contains(e.relatedTarget) && setTimeout(() => left(row)));
    row.field.addEventListener("beforeinput", (e) => before(row, e));
    row.field.addEventListener("input", (e) => typed(row, e));
    row.field.addEventListener("compositionend", () => setTimeout(() => lateBreak(row)));
    row.field.addEventListener("keydown", (e) => {
      if (e.key === "Backspace" && !e.isComposing && atStart(row)) backspace(row, e);
    });
    show(row);
    return row;
  }

  const real = () => rows.filter((r) => r.id !== null);
  const last = () => rows.at(-1);
  const value = (row) => sound(row.field.value);
  const isDirty = (row) => row.id !== null && !isBlank(value(row)) && value(row) !== row.saved;

  function show(row) {
    const text = row.field.value;
    // A field shows an empty line after a last line break; the copy needs a character there to be as high.
    row.copy.textContent = text === "" || text.endsWith("\n") ? text + "\u200b" : text;
    const blank = isBlank(text);
    row.element.classList.toggle("blank", blank);
    row.element.classList.toggle("dn", row.done && !blank);
    row.field.placeholder = row.id === null && row === last() ? "New note" : "";
    const start = text.trim().slice(0, 80);
    row.field.setAttribute("aria-label", blank ? "New note" : row.done ? "Note, done" : "Note");
    row.pen.setAttribute("aria-label", "Change: " + start);
    row.grip.setAttribute("aria-label", `Move: ${start}. Drag, or use the up and down arrows`);
  }

  function setText(row, text) {
    row.field.value = text;
    show(row);
  }

  function insert(row, at) {
    rows.splice(at, 0, row);
    if (at + 1 < rows.length) rows[at + 1].element.before(row.element);
    else list.append(row.element);
    show(row);
  }

  function remove(row) {
    if (used === row) use(null);
    rows = rows.filter((r) => r !== row);
    row.element.remove();
    // `sent`: its first saving may still be on the way.
    if (row.id !== null && (row.saved !== null || row.sent !== null)) deletes.add(row.id);
  }

  // Gives a row its id and its place in the order.
  function becomeNote(row) {
    const others = real();
    const place = rows.slice(0, rows.indexOf(row)).filter((r) => r.id !== null).length;
    row.id = newId();
    row.order = orderAtEnd(others);
    for (const { id, order } of place < others.length ? moveInOrder([...others, row], row.id, place) : []) setOrder(id, order);
    if (row === last()) insert(makeRow(), rows.length);
    show(row);
  }

  function setOrder(id, order) {
    const row = rows.find((r) => r.id === id);
    row.order = order;
    if (row.saved !== null || row.sent !== null) orders.set(id, order);
  }

  // --- The note in use has the drag lines, and the pencil in place of its dot.
  function use(row) {
    if (used === row) return;
    const old = used;
    used = row;
    old?.element.classList.remove("wr");
    row?.element.classList.add("wr");
    if (bar && bar.row !== row) closeBar();
    if (!old) return;
    if (isBlank(old.field.value) && old !== last() && rows.includes(old)) remove(old);
    save();
  }

  // Another window or a button without focus is not leaving; neither is an open bar, a question or a drag.
  function left(row) {
    if (!alive || used !== row || row.element.contains(document.activeElement) || bar?.row === row || app.holding || document.querySelector("dialog[open]")) return;
    use(null);
  }

  function write(row, at) {
    row.field.focus({ preventScroll: true });
    row.field.setSelectionRange(at, at);
    keepInSight(row);
  }

  // The line with the cursor stays above the phone's keyboard and below the top bar.
  function keepInSight(row) {
    const node = row.copy.firstChild;
    const range = document.createRange();
    range.setStart(node, Math.min(row.field.selectionEnd, node.length));
    const line = range.getBoundingClientRect();
    const middle = line.height ? line.top + line.height / 2 : row.element.getBoundingClientRect().bottom - 16;
    const seen = window.visualViewport;
    const top = (seen?.offsetTop ?? 0) + document.querySelector(".tb").getBoundingClientRect().height;
    const bottom = (seen?.offsetTop ?? 0) + (seen?.height ?? innerHeight);
    if (middle + 24 > bottom) scrollBy(0, middle + 24 - bottom);
    else if (middle - 24 < top) scrollBy(0, middle - 24 - top);
  }

  function tapped(e) {
    if (e.target.closest("button, textarea, .pd, .pop")) return;
    const row = rows.find((r) => r.element.contains(e.target)) ?? last();
    write(row, row.field.value.length);
  }

  // --- Writing. Phones often send no key, only what is about to change, so that is what counts.
  const atStart = (row) => row.field.selectionStart === 0 && row.field.selectionEnd === 0;

  function before(row, e) {
    if (e.isComposing) return;
    if (BREAKS.includes(e.inputType) || (e.inputType === "insertText" && e.data === "\n")) {
      if (!e.cancelable) return;
      e.preventDefault();
      split(row, row.field.selectionStart, row.field.selectionEnd);
    } else if (e.inputType === "deleteContentBackward" && atStart(row)) backspace(row, e);
  }

  function typed(row, e) {
    if (row.id === null && !isBlank(row.field.value)) becomeNote(row);
    show(row);
    if (BREAKS.includes(e.inputType)) {
      row.broken = true;
      if (!e.isComposing) lateBreak(row);
    }
    keepInSight(row);
    clearTimeout(timer);
    timer = setTimeout(save, PAUSE);
  }

  // A line break that could not be stopped, because the keyboard was still composing a word.
  function lateBreak(row) {
    const at = row.field.selectionStart;
    if (!row.broken) return;
    row.broken = false;
    if (row.field.value[at - 1] === "\n") split(row, at - 1, at);
  }

  function split(row, from, to) {
    const text = row.field.value;
    const [first, rest] = [text.slice(0, from), text.slice(to)];
    const at = rows.indexOf(row);
    if (isBlank(text)) return;
    if (isBlank(first)) {
      // At the start: an empty line above, to write on. The note itself stays as it is.
      setText(row, rest);
      const above = makeRow();
      insert(above, at);
      return write(above, 0);
    }
    setText(row, first);
    let next = rows[at + 1];
    if (!isBlank(rest) || next !== last()) {
      next = makeRow({ text: rest, done: row.done && !isBlank(rest) });
      insert(next, at + 1);
      if (!isBlank(rest)) becomeNote(next);
    }
    write(next, 0);
  }

  function backspace(row, e) {
    const at = rows.indexOf(row);
    const above = rows[at - 1];
    const text = row.field.value;
    if (isBlank(text)) {
      if (text !== "") return;
      e.preventDefault();
      if (above) write(above, above.field.value.length);
      else if (row !== last()) write(rows[at + 1], 0);
      if (rows.includes(row) && row !== last()) remove(row);
      return void save();
    }
    e.preventDefault();
    if (!above) return;
    const seam = above.field.value.length;
    setText(above, above.field.value + text);
    // First the cursor, then the row: so the phone's keyboard stays open.
    write(above, seam);
    remove(row);
    save();
  }

  // --- Saving: everything that waits, in one go, all or nothing.
  function waitingChanges() {
    const dirty = rows.filter(isDirty);
    return [
      ...dirty.map((row) => {
        const text = value(row);
        const { id, done, order } = row;
        return { kind: "note", id, text, row, update: (c) => ({ ...(c ?? { done, archived: false }), ...(c && !orders.has(id) ? {} : { order }), text }) };
      }),
      ...[...orders].filter(([id]) => !dirty.some((r) => r.id === id) && !deletes.has(id)).map(([id, order]) => ({ kind: "note", id, update: (c) => c && { ...c, order } })),
      ...[...deletes].map((id) => ({ kind: "note", id, deleted: true })),
    ];
  }

  async function save() {
    clearTimeout(timer);
    const changes = waitingChanges();
    if (!changes.length) return true;
    const moved = [...orders];
    const gone = [...deletes];
    for (const c of changes) if (c.row) c.row.sent = c.text;
    const kept = await app.change(changes.map(({ kind, id, update, deleted }) => ({ kind, id, update, deleted })));
    if (!kept) {
      if (!alive) for (const c of changes) if (c.row) unsaved.set(c.id, { text: c.text, done: c.row.done, order: c.row.order });
      return false;
    }
    for (const c of changes) if (c.row) c.row.saved = c.text;
    for (const [id, order] of moved) if (orders.get(id) === order) orders.delete(id);
    for (const id of gone) deletes.delete(id);
    update();
    return true;
  }

  // Takes in what is stored now. The note being written keeps its text and its cursor.
  function update() {
    if (!alive) return;
    const stored = new Map(app.view.notes.map((n) => [n.id, n]));
    date.textContent = `${weekdayName(weekday(app.today))}, ${dayMonth(app.today)}`;
    for (const row of real()) {
      const note = stored.get(row.id);
      if (!note) {
        if (row !== used && !isDirty(row) && row.saved !== null) {
          rows = rows.filter((r) => r !== row);
          row.element.remove();
        }
        continue;
      }
      row.done = note.done;
      if (!orders.has(row.id)) row.order = note.order;
      if (note.text === row.sent) row.saved = note.text;
      if (row !== used && !isDirty(row) && note.text !== row.field.value) {
        row.saved = note.text;
        row.field.value = note.text;
      }
      show(row);
    }
    for (const note of stored.values()) {
      if (deletes.has(note.id) || rows.some((r) => r.id === note.id)) continue;
      insert(makeRow({ id: note.id, text: note.text, saved: note.text, done: note.done, order: note.order }), rows.length - 1);
    }
    arrange();
  }

  // Puts the rows into their order. An empty line being written on stays below the note it is under.
  function arrange() {
    const wanted = real().sort((a, b) => a.order - b.order || (a.id < b.id ? -1 : 1));
    for (const row of rows.slice(0, -1).filter((r) => r.id === null)) {
      const above = rows.slice(0, rows.indexOf(row)).findLast((r) => r.id !== null);
      wanted.splice(above ? wanted.indexOf(above) + 1 : 0, 0, row);
    }
    wanted.push(last());
    if (wanted.every((r, i) => list.children[i] === r.element) && list.children.length === wanted.length) return void (rows = wanted);
    rows = wanted;
    // The row with the cursor is not moved, the others go around it: a field that is taken out loses its cursor.
    const still = Math.max(0, rows.findIndex((r) => r.element.contains(document.activeElement)));
    rows.slice(0, still).forEach((r) => rows[still].element.before(r.element));
    rows.slice(still + 1).forEach((r) => list.append(r.element));
  }

  // --- Pencil
  function closeBar() {
    if (!bar) return;
    const { row, element } = bar;
    bar = null;
    element.remove();
    row.pen.setAttribute("aria-expanded", "false");
    left(row);
  }

  function openBar(row, byKey) {
    if (bar) return closeBar();
    const button = (label, act) => h("button", { type: "button", class: "reach", onclick: act }, label);
    const element = h("div", { class: "pop", role: "group", "aria-label": "Change this note" },
      button(row.done ? "Not done" : "Done", async () => {
        const done = !row.done;
        leaveRow();
        await save();
        await app.change([{ kind: "note", id: row.id, update: (c) => c && { ...c, done } }]);
      }),
      button("Archive", async () => {
        leaveRow();
        if (await save() && await app.change([{ kind: "note", id: row.id, update: (c) => c && { ...c, archived: true } }])) app.say("Moved to the archive");
      }),
      button("Delete", () => {
        askDelete(app, value(row), async () => {
          leaveRow();
          remove(row);
          await save();
        }, () => {
          closeBar();
          left(row);
        });
        bar = null;
        element.remove();
        row.pen.setAttribute("aria-expanded", "false");
      }));
    const leaveRow = () => {
      closeBar();
      use(null);
      document.activeElement?.blur();
    };
    bar = { row, element };
    row.pen.setAttribute("aria-expanded", "true");
    row.element.append(element);
    use(row);
    if (byKey) element.querySelector("button").focus({ preventScroll: true });
    else row.pen.focus({ preventScroll: true });
    save();
    placeBar(element);
  }

  // --- Order
  async function move(row, to) {
    for (const { id, order } of moveInOrder(real(), row.id, to)) setOrder(id, order);
    arrange();
    if (await save()) app.whisper(`Now number ${real().indexOf(row) + 1} of ${real().length}`);
  }

  function stepBy(row, e) {
    const step = { ArrowUp: -1, ArrowDown: 1 }[e.key];
    if (!step) return;
    e.preventDefault();
    const to = real().indexOf(row) + step;
    if (to >= 0 && to < real().length) move(row, to).then(() => row.grip.focus({ preventScroll: true }));
  }

  function startDrag(row, e) {
    if (e.button) return;
    e.preventDefault();
    closeBar();
    use(row);
    drag(app, list, row.element, e, (to) => {
      if (to === null) arrange();
      else move(row, to);
      app.catchUp();
      if (!row.element.contains(document.activeElement)) row.grip.focus({ preventScroll: true });
    });
  }

  rows = [makeRow()];
  list.append(rows[0].element);
  update();
  for (const [id, { text, done, order }] of unsaved) {
    const row = rows.find((r) => r.id === id);
    if (row) setText(row, text);
    else {
      insert(makeRow({ id, text, done, order }), rows.length - 1);
      arrange();
    }
  }
  if (unsaved.size) setTimeout(save);
  unsaved.clear();
  show(last());

  return {
    title: "Notes",
    drawn: true,
    main: "np",
    actions: app.link("notes/archive", { class: "reach", "aria-label": "Archived notes", "data-focus": "archive" }, ic("archive")),
    body: [h("div", { class: "stack" }), paper],
    update,
    leave() {
      if (used && isBlank(used.field.value) && used !== last()) remove(used);
      alive = false;
      save();
    },
    hide() {
      const seen = (id) => app.state.entries.find((e) => e.kind === "note" && e.id === id)?.time;
      store.putAside(rows.filter(isDirty).map((r) => ({
        kind: "note", id: r.id, time: stamp(Date.now(), seen(r.id)), content: { ...keptContent(app, r.id), text: value(r), done: r.done, order: r.order },
      })));
      save();
    },
    shown() {
      const escape = (e) => {
        if (!alive) return document.removeEventListener("keydown", escape);
        if (e.key !== "Escape" || !bar || document.querySelector("dialog[open]")) return;
        const { row } = bar;
        row.pen.focus({ preventScroll: true });
        closeBar();
      };
      document.addEventListener("keydown", escape);
    },
  };
}

const keptContent = (app, id) => {
  const entry = app.state.entries.find((e) => e.kind === "note" && e.id === id);
  return entry?.content ?? { archived: false };
};

// Under the note, or above it when it would not be seen there.
function placeBar(element) {
  const seen = window.visualViewport;
  const bottom = (seen?.offsetTop ?? 0) + (seen?.height ?? innerHeight);
  if (element.getBoundingClientRect().bottom > bottom - 4) element.classList.add("above");
}

const askDelete = (app, text, act, cancelled) =>
  app.ask({ title: "Delete this note?", text, quote: true, yes: "Delete", cancelled }, act);

// Drags a row. The others step aside; the row itself stays where it is in the page, so the finger keeps hold of it.
// `done` gets the new place, or null when nothing changed. The last row, "New note", stays the last.
function drag(app, list, row, start, done) {
  const grip = start.currentTarget;
  const place = () => [...list.children].indexOf(row);
  const from = place();
  const end = list.lastElementChild;
  let y = start.clientY;
  let frame = 0;
  grip.setPointerCapture(start.pointerId);

  const middle = (e) => {
    const box = e.getBoundingClientRect();
    return box.top + box.height / 2;
  };
  const settle = () => {
    for (let prev = row.previousElementSibling; prev && y < middle(prev); prev = row.previousElementSibling) row.after(prev);
    for (let next = row.nextElementSibling; next && next !== end && y > middle(next); next = row.nextElementSibling) row.before(next);
  };
  const scroll = () => {
    const top = document.querySelector(".tb").getBoundingClientRect().bottom + 24;
    const bottom = (window.visualViewport?.height ?? innerHeight) - 40;
    const speed = y < top ? y - top : y > bottom ? y - bottom : 0;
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
    app.holding = false;
    done(keep && place() !== from ? place() : null);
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
  let bar = null;
  const closeBar = () => {
    bar?.element.remove();
    bar?.dots.setAttribute("aria-expanded", "false");
    bar = null;
  };
  const back = async (note) => {
    if (await app.change([{ kind: "note", id: note.id, update: (c) => c && { ...c, archived: false } }])) app.say("Put back");
  };
  const row = (note) => {
    const element = h("div", { class: "rw" + (note.done ? " dn2" : "") });
    const dots = h("button", {
      type: "button", class: "dots reach", "aria-expanded": "false", "aria-label": "More: " + note.text.slice(0, 80), "data-focus": "dots-" + note.id,
      onclick: (e) => {
        const again = bar?.dots === dots;
        closeBar();
        if (again) return;
        const button = h("button", { type: "button", class: "reach", onclick: () => {
          closeBar();
          askDelete(app, note.text, () => app.change([{ kind: "note", id: note.id, deleted: true }]));
        } }, "Delete");
        bar = { dots, element: h("div", { class: "pop right", role: "group", "aria-label": "Change this note" }, button) };
        element.append(bar.element);
        dots.setAttribute("aria-expanded", "true");
        placeBar(bar.element);
        if (e.detail === 0) button.focus({ preventScroll: true });
      },
    }, ic("dots"));
    element.append(h("span", { class: "bu" }),
      h("div", { class: "g" }, h("span", { class: "nb", dir: "auto" }, note.text)),
      h("button", { type: "button", class: "link reach", "aria-label": "Put back: " + note.text.slice(0, 80), "data-focus": "back-" + note.id, onclick: () => back(note) }, "Put back"),
      dots);
    return element;
  };
  return {
    title: "Archived notes",
    parent: "notes",
    drawn: true,
    main: "pg",
    body: h("div", {
      class: "whole", onpointerdown: (e) => bar && !bar.element.contains(e.target) && !bar.dots.contains(e.target) && closeBar(),
      onkeydown: (e) => {
        if (e.key !== "Escape" || !bar) return;
        bar.dots.focus();
        closeBar();
      },
    }, list.length ? h("div", { class: "card ls" }, list.map(row)) : h("p", {}, "Nothing archived")),
  };
}
