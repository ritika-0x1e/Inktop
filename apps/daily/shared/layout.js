// The dashboard's layout. `rules` is always layout.json. Every function returns a new layout, or null when there is no room.
// A layout is { items: [{ widget, x, y, w, h }], off: [widget], weather }, in columns and rows of the grid.

const widthsOf = (rules, widget) => Object.keys(rules.widgets[widget].heights).map(Number).sort((a, b) => a - b);
const heightsOf = (rules, item) => rules.widgets[item.widget].heights[item.w];
const nearest = (list, wanted) => list.reduce((a, b) => (Math.abs(b - wanted) < Math.abs(a - wanted) ? b : a));
const sideBySide = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w;
const overlap = (a, b) => sideBySide(a, b) && a.y < b.y + b.h && b.y < a.y + a.h;
const reading = (a, b) => a.y - b.y || a.x - b.x;
const copy = (layout) => structuredClone(layout);

export const startLayout = (rules) => copy(rules.start);

// null when the layout is sound, otherwise what is wrong with it.
export function checkLayout(layout, rules) {
  if (!layout || !Array.isArray(layout.items) || !Array.isArray(layout.off) || typeof layout.weather !== "boolean") return "not a layout";
  const seen = new Set();
  for (const name of [...layout.items.map((i) => i?.widget), ...layout.off]) {
    if (typeof name !== "string" || !Object.hasOwn(rules.widgets, name)) return "unknown widget";
    if (seen.has(name)) return "a widget twice";
    seen.add(name);
  }
  for (const i of layout.items) {
    if (![i.x, i.y, i.w, i.h].every(Number.isSafeInteger)) return "not a whole number";
    if (!widthsOf(rules, i.widget).includes(i.w)) return "a width that is not allowed";
    if (rules.widgets[i.widget].fills ? i.h < heightsOf(rules, i)[0] : !heightsOf(rules, i).includes(i.h)) return "a height that is not allowed";
    if (i.x < 0 || i.y < 0 || i.x + i.w > rules.columns || i.y + i.h > rules.rows) return "outside the screen";
  }
  for (const a of layout.items) for (const b of layout.items) if (a !== b && overlap(a, b)) return "two widgets overlap";
  return null;
}

// Puts the items down one after the other, each as high as it can go: nothing overlaps, no empty row stays.
function stack(items) {
  const placed = [];
  for (const item of items) {
    const y = Math.max(0, ...placed.filter((p) => sideBySide(p, item)).map((p) => p.y + p.h));
    placed.push({ ...item, y });
  }
  return placed;
}

const bottom = (items) => Math.max(0, ...items.map((i) => i.y + i.h));

// Stacks, then gives the notes the height that is left.
function settle(layout, ordered, rules) {
  const sized = (h) => stack(ordered.map((i) => (rules.widgets[i.widget].fills ? { ...i, h } : i)));
  for (let h = rules.rows; h >= 3; h--) {
    const items = sized(h);
    if (bottom(items) <= rules.rows) return { ...copy(layout), items: items.sort(reading) };
    if (!ordered.some((i) => rules.widgets[i.widget].fills)) return null;
  }
  return null;
}

// Moves a widget; one that is in the way moves down.
export function moveWidget(layout, widget, x, y, rules) {
  const item = layout.items.find((i) => i.widget === widget);
  if (!item) return null;
  const moved = { ...item, x: Math.max(0, Math.min(x, rules.columns - item.w)), y: Math.max(0, y) };
  const others = layout.items.filter((i) => i !== item).sort(reading);
  const at = others.findIndex((o) => moved.y < o.y + o.h / 2);
  others.splice(at < 0 ? others.length : at, 0, moved);
  return settle(layout, others, rules);
}

// Takes the nearest size the widget has.
export function resizeWidget(layout, widget, w, h, rules) {
  const item = layout.items.find((i) => i.widget === widget);
  if (!item) return null;
  const next = { ...item, w: nearest(widthsOf(rules, widget), w) };
  next.x = Math.min(item.x, rules.columns - next.w);
  if (!rules.widgets[widget].fills) next.h = nearest(heightsOf(rules, next), h);
  const items = [...layout.items].sort(reading).map((i) => (i.widget === widget ? next : i));
  return settle(layout, items, rules);
}

// The widest way to put these widgets side by side, in this order, or null.
function shareRow(row, rules) {
  let best = null;
  const total = (list) => list.reduce((sum, i) => sum + i.w, 0);
  const next = (done) => {
    if (total(done) > rules.columns) return;
    if (done.length === row.length) {
      if (!best || total(done) > total(best)) best = done;
      return;
    }
    const item = row[done.length];
    for (const w of widthsOf(rules, item.widget)) next([...done, { ...item, w }]);
  };
  next([]);
  if (!best) return null;
  let x = 0;
  return best.map((i) => {
    const h = rules.widgets[i.widget].fills ? i.h : nearest(heightsOf(rules, i), i.h);
    const placed = { ...i, x, h };
    x += i.w;
    return placed;
  });
}

// Turns a widget off. The others in its row widen, and an empty row closes up.
export function turnOff(layout, widget, rules) {
  const gone = layout.items.find((i) => i.widget === widget);
  if (!gone) return copy(layout);
  const rest = layout.items.filter((i) => i !== gone);
  const row = rest.filter((i) => i.y === gone.y).sort(reading);
  const inTheWay = rest.some((i) => i.y < gone.y && i.y + i.h > gone.y);
  const wider = row.length && !inTheWay ? shareRow(row, rules) : null;
  const items = wider ? rest.map((i) => wider.find((r) => r.widget === i.widget) ?? i) : rest;
  const next = { ...copy(layout), off: [...layout.off, widget] };
  return settle(next, [...items].sort(reading), rules) ?? settle(next, [...rest].sort(reading), rules);
}

// Brings a widget back, beside its neighbours of the start layout when they still stand together, else in a row of its own.
export function bringBack(layout, widget, rules) {
  if (layout.items.some((i) => i.widget === widget)) return copy(layout);
  const next = { ...copy(layout), off: layout.off.filter((w) => w !== widget) };
  const start = rules.start.items.find((i) => i.widget === widget);
  const startX = (i) => rules.start.items.find((s) => s.widget === i.widget).x;
  const mates = rules.start.items.filter((i) => i.y === start.y && i.widget !== widget).map((i) => i.widget);
  for (const mate of layout.items.filter((i) => mates.includes(i.widget)).sort(reading)) {
    const row = layout.items.filter((i) => i.y === mate.y);
    if (layout.items.some((i) => i.y < mate.y && i.y + i.h > mate.y)) continue;
    const at = row.sort(reading).findIndex((i) => startX(i) > start.x);
    const wanted = [...row];
    wanted.splice(at < 0 ? row.length : at, 0, { ...start, y: mate.y });
    const shared = shareRow(wanted, rules);
    if (!shared) continue;
    const others = layout.items.filter((i) => !row.includes(i));
    const done = settle(next, [...others, ...shared].sort(reading), rules);
    if (done) return done;
  }
  const ordered = [...layout.items].sort(reading);
  let at = ordered.findIndex((i) => i.y >= start.y);
  if (at < 0) at = ordered.length;
  const heights = rules.widgets[widget].fills ? [start.h] : heightsOf(rules, start).filter((h) => h <= start.h).reverse();
  for (const h of heights) {
    const done = settle(next, ordered.toSpliced(at, 0, { ...start, x: 0, h }), rules);
    if (done) return done;
  }
  return null;
}

// The layout with only the widgets in use. One that was never placed gets a place; without room it counts as off.
export function layoutInUse(layout, used, rules) {
  let now = copy(layout);
  for (const { widget } of layout.items) if (!used.includes(widget)) now = turnOff(now, widget, rules);
  for (const widget of used) {
    if (now.items.some((i) => i.widget === widget) || layout.off.includes(widget)) continue;
    now = bringBack(now, widget, rules) ?? { ...now, off: [...now.off.filter((w) => w !== widget), widget] };
  }
  return { ...now, off: now.off.filter((w) => used.includes(w)) };
}

// Place of an item on the screen, in the pixels of layout.json.
export function boxOf(item, rules) {
  const column = (rules.screen.width - 2 * rules.sideMargin - (rules.columns - 1) * rules.columnGap) / rules.columns;
  const px = column + rules.columnGap;
  const py = rules.rowHeight + rules.rowGap;
  return {
    left: rules.sideMargin + item.x * px,
    top: rules.top + item.y * py,
    width: item.w * px - rules.columnGap,
    height: item.h * py - rules.rowGap,
  };
}
