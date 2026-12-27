// Invented data for the browser tests and the pictures.

import { writeFile } from "../shared/data.js";
import { addDays, ORDER_STEP } from "../shared/rules.js";

export const TODAY = "2026-12-27";
const T = 1798300000000;

export function sampleEntries() {
  const list = [];
  const add = (kind, id, content) => list.push({ kind, id, time: T + list.length, content });
  const note = (id, text, more = {}) => add("note", id, { text, done: false, archived: false, order: (list.length + 1) * ORDER_STEP, ...more });
  note("n1", "Water the plants on the balcony, and look whether the big pot needs new soil before the frost");
  note("n2", "Return the ladder", { done: true });
  note("n3", "Renew the library card");
  note("n4", "Call the electrician");
  note("n5", "Sharpen the kitchen knives");
  note("n6", "Buy lamp oil", { done: true });
  note("n7", "Mend the garden chair", { archived: true });
  note("n8", "Sort the seed packets", { archived: true, done: true });
  for (let i = 1; i < 40; i++) if (i % 9 !== 5 && i % 11 !== 7) add("exercise", addDays(TODAY, -i), { done: true });
  add("event-type", "market", { name: "Market", symbol: "star", hideOnLock: true, order: 9 * ORDER_STEP });
  add("event", "e1", { name: "Alex", type: "birthday", date: "2020-12-12", repeat: "year" });
  add("event", "e2", { name: "Rent", type: "bill-due", date: "2026-08-31", repeat: "month" });
  add("event", "e3", { name: "Winter break", type: "holiday", date: "2026-12-24", repeat: "never" });
  add("event", "e4", { name: "", type: "holiday", date: "2026-12-25", repeat: "year" });
  add("event", "e5", { name: "Dentist", type: "appointment", date: "2026-12-04", repeat: "never" });
  add("event", "e6", { name: "Water", type: "bill-due", date: "2026-12-04", repeat: "never" });
  add("event", "e7", { name: "", type: "market", date: "2026-12-04", repeat: "never" });
  return list;
}

export const sampleBackup = (entries = sampleEntries(), damaged = []) => writeFile({ writer: "backup", time: T, entries, damaged });
