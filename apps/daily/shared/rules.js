// The rules of Daily. Dates are calendar days written "2026-12-27", months "2026-12"; nothing here knows a time zone.

export const ORDER_STEP = 1048576;
const ORDER_LIMIT = 2 ** 50;
const DAYS = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

const pad = (n, width) => String(n).padStart(width, "0");
const leap = (y) => (y % 4 === 0 && y % 100 !== 0) || y % 400 === 0;
export const makeDate = (y, m, d) => `${pad(y, 4)}-${pad(m, 2)}-${pad(d, 2)}`;
export const monthOf = (date) => date.slice(0, 7);
export const dayOf = (date) => Number(date.slice(8, 10));

export function daysInMonth(month) {
  const [y, m] = month.split("-").map(Number);
  return m === 2 && leap(y) ? 29 : DAYS[m - 1];
}

export function isMonth(text) {
  return typeof text === "string" && /^\d{4}-(0[1-9]|1[0-2])$/.test(text) && text >= "0001";
}

export function isDate(text) {
  if (typeof text !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(text) || !isMonth(text.slice(0, 7))) return false;
  const d = dayOf(text);
  return d >= 1 && d <= daysInMonth(monthOf(text));
}

// The calendar day that a clock on the wall shows at this moment.
export const localDate = (moment) => makeDate(moment.getFullYear(), moment.getMonth() + 1, moment.getDate());

// Days since 1 March of the year 0, counted without any clock.
function dayNumber(date) {
  let [y, m] = date.split("-").map(Number);
  if (m <= 2) y -= 1;
  const mp = (m + 9) % 12;
  return 365 * y + Math.floor(y / 4) - Math.floor(y / 100) + Math.floor(y / 400) + Math.floor((153 * mp + 2) / 5) + dayOf(date) - 1;
}

function fromDayNumber(n) {
  let y = Math.floor((10000 * n + 14780) / 3652425);
  const start = (year) => 365 * year + Math.floor(year / 4) - Math.floor(year / 100) + Math.floor(year / 400);
  if (n < start(y)) y -= 1;
  const rest = n - start(y);
  const mp = Math.floor((5 * rest + 2) / 153);
  const m = ((mp + 2) % 12) + 1;
  return makeDate(m <= 2 ? y + 1 : y, m, rest - Math.floor((153 * mp + 2) / 5) + 1);
}

export const addDays = (date, n) => fromDayNumber(dayNumber(date) + n);
// 0 is Monday, 6 is Sunday.
export const weekday = (date) => (dayNumber(date) + 2) % 7;

export function addMonths(month, n) {
  const [y, m] = month.split("-").map(Number);
  const total = y * 12 + m - 1 + n;
  return `${pad(Math.floor(total / 12), 4)}-${pad((total % 12) + 1, 2)}`;
}

// Weeks of a month, with null for the places before the first and after the last day.
export function monthGrid(month, weekStart = "monday") {
  const lead = (weekday(month + "-01") + (weekStart === "sunday" ? 1 : 0)) % 7;
  const cells = Array(lead).fill(null);
  for (let d = 1; d <= daysInMonth(month); d++) cells.push(`${month}-${pad(d, 2)}`);
  while (cells.length % 7) cells.push(null);
  return Array.from({ length: cells.length / 7 }, (_, i) => cells.slice(i * 7, i * 7 + 7));
}

// --- Exercise: `done` and `resets` are lists of dates.

// Days in a row. Today only breaks the streak when it is over. A reset starts the count again from its day.
export function streak(done, resets, today) {
  const days = new Set(done);
  const from = resets.filter((d) => d <= today).sort().pop() ?? "";
  let count = 0;
  for (let d = days.has(today) ? today : addDays(today, -1); days.has(d) && d >= from; d = addDays(d, -1)) count++;
  return count;
}

export function bestStreak(done, resets, today) {
  const starts = new Set(resets);
  let best = 0;
  let run = 0;
  let last = null;
  for (const d of [...new Set(done)].filter((d) => d <= today).sort()) {
    run = last !== null && addDays(last, 1) === d && !starts.has(d) ? run + 1 : 1;
    best = Math.max(best, run);
    last = d;
  }
  return best;
}

export function monthCount(done, today) {
  const first = monthOf(today) + "-01";
  return { done: new Set(done.filter((d) => d >= first && d <= today)).size, of: dayOf(today) };
}

export const lastDays = (today, n) => Array.from({ length: n }, (_, i) => addDays(today, i - n + 1));

// --- Events: { id, name, type, date, repeat }, repeat is "never", "month" or "year".

// The day in this month on which the event falls, or null. It never falls on a day before its first one.
export function eventInMonth(event, month) {
  const first = monthOf(event.date);
  if (month < first) return null;
  if (event.repeat === "never" && month !== first) return null;
  if (event.repeat === "year" && month.slice(5) !== first.slice(5)) return null;
  return `${month}-${pad(Math.min(dayOf(event.date), daysInMonth(month)), 2)}`;
}

// All events of a month as { date, event }, in the order of the list below the calendar.
export function eventsOfMonth(events, types, month) {
  const rank = new Map(types.map((t, i) => [t.id, i]));
  const order = (e) => rank.get(e.type) ?? types.length;
  return events
    .map((event) => ({ date: eventInMonth(event, month), event }))
    .filter((x) => x.date)
    .sort((a, b) => less(a.date, b.date) || order(a.event) - order(b.event) || less(a.event.id, b.event.id));
}

const less = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

// Marks for each day: one for each type, three at most. On the lock screen hidden types leave nothing behind.
export function marksOfMonth(events, types, month, { lockScreen = false } = {}) {
  const byId = new Map(types.map((t) => [t.id, t]));
  const marks = {};
  const seen = new Set();
  for (const { date, event } of eventsOfMonth(events, types, month)) {
    const type = byId.get(event.type);
    // An event whose type is gone could be of a hidden one, so the lock screen leaves it out.
    if (lockScreen && (!type || type.hideOnLock)) continue;
    const key = date + "\n" + (type ? type.id : "");
    if (seen.has(key)) continue;
    seen.add(key);
    const list = (marks[date] ??= []);
    if (list.length < 3) list.push(type ? type.symbol : "dot-empty");
  }
  return marks;
}

// --- Order of notes and event types: a whole number each, smaller comes first; the id decides between equal ones.

export const inOrder = (list) => [...list].sort((a, b) => a.order - b.order || less(a.id, b.id));

export function orderAtEnd(list) {
  return list.length ? Math.max(...list.map((n) => n.order)) + ORDER_STEP : ORDER_STEP;
}

// What has to change so that the note stands at place `to` (0 is first). Usually only the note itself.
export function moveInOrder(list, id, to) {
  const sorted = inOrder(list);
  const from = sorted.findIndex((n) => n.id === id);
  if (from < 0) return [];
  const [note] = sorted.splice(from, 1);
  const place = Math.max(0, Math.min(to, sorted.length));
  if (place === from) return [];
  sorted.splice(place, 0, note);
  const before = sorted[place - 1]?.order;
  const after = sorted[place + 1]?.order;
  let order;
  if (before === undefined) order = after - ORDER_STEP;
  else if (after === undefined) order = before + ORDER_STEP;
  else order = Math.floor((before + after) / 2);
  const fits = (before === undefined || order > before) && (after === undefined || order < after) && Math.abs(order) < ORDER_LIMIT;
  if (fits) return [{ id, order }];
  return sorted
    .map((n, i) => ({ id: n.id, old: n.order, order: (i + 1) * ORDER_STEP }))
    .filter((n) => n.old !== n.order)
    .map(({ id, order }) => ({ id, order }));
}
