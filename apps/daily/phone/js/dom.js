// Small helpers to build pages. Text always goes in as text, never as HTML.

const SVG = "http://www.w3.org/2000/svg";

function build(node, props, children) {
  for (const [name, value] of Object.entries(props ?? {})) {
    if (value === undefined || value === null || value === false) continue;
    if (name.startsWith("on")) node.addEventListener(name.slice(2), value);
    else if (name === "value" || name === "checked" || name === "disabled") node[name] = value;
    else node.setAttribute(name, value === true ? "" : value);
  }
  node.append(...children.flat(Infinity).filter((c) => c !== null && c !== undefined && c !== false));
  return node;
}

export const h = (tag, props, ...children) => build(document.createElement(tag), props, children);
export const svg = (tag, props, ...children) => build(document.createElementNS(SVG, tag), props, children);

const ICONS = {
  pencil: "M4 20l1-4.5L16.5 4a1.8 1.8 0 0 1 2.6 0l.9.9a1.8 1.8 0 0 1 0 2.6L8.5 19 4 20zM14 6.5l3.5 3.5",
  grip: "M4 7h16M4 12h16M4 17h16",
  left: "M15 4l-8 8 8 8",
  right: "M9 4l8 8-8 8",
  close: "M6 6l12 12M18 6L6 18",
};

export const icon = (name) =>
  svg("svg", { class: "icon", viewBox: "0 0 24 24", "aria-hidden": "true" }, svg("path", { d: ICONS[name] }));

// The icons of the design.
const DRAWN = {
  back: "M15 6l-6 6 6 6",
  archive: "M4 5h16v4H4zM5 9v10h14V9M10 13h4",
  pencil: "M4 20l1-4L16 5l3 3L8 19zM14 7l3 3",
  drag: "M5 7.5h14M5 12h14M5 16.5h14",
  dots: "M12 6h.01M12 12h.01M12 18h.01",
  close: "M6 6l12 12M18 6L6 18",
};

export const ic = (name) =>
  svg("svg", { class: "ic", viewBox: "0 0 24 24", "aria-hidden": "true" }, svg("path", { d: DRAWN[name] }));

const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
const WEEKDAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];

export const monthName = (month) => MONTHS[Number(month.slice(5, 7)) - 1];
export const monthTitle = (month) => `${monthName(month)} ${Number(month.slice(0, 4))}`;
export const dayMonth = (date) => `${Number(date.slice(8))} ${monthName(date)}`;
export const shortDate = (date) => `${Number(date.slice(8))} ${monthName(date).slice(0, 3)}`;
export const weekdayName = (n) => WEEKDAYS[n];
export const count = (n, one, many = one + "s") => `${n} ${n === 1 ? one : many}`;

export function newId() {
  return [...crypto.getRandomValues(new Uint8Array(10))].map((b) => b.toString(16).padStart(2, "0")).join("");
}
