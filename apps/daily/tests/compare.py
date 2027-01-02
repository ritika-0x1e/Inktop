"""Measures the app against the approved design:  python3 compare.py FOLDER [SCREEN ...]
A screen is a number of design/look.html, such as 02; without one, every screen that is built.

Both sides are drawn by the same Chrome at 372 x 780 and 2x. For each screen, light and dark, FOLDER gets
  NAME.png              the design and the app, side by side
  NAME-difference.png   where the two differ (white: the same, black: different)
  NAME.txt              every text line and every painted box and icon, with place and look in both; what differs is marked
and summary.txt has all differences in one list.

A difference is more than 2 px in place or size, or anything at all in font, size, weight, colour, border or corners.
Two things of the drawing are not the app's and are taken out: the frame's round corners and shadow.
"""

import base64
import json
import re
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import chrome
from common import DAILY, site
from design_sample import ALL, ARCHIVED, NOTES

WIDTH, HEIGHT = 372, 780
LIMIT = 2
JOBS = 4
LOOK_FILE = DAILY / "design" / "look.html"

STYLES = [
    "color", "font-size", "font-weight", "font-style", "text-decoration-line", "text-decoration-color", "text-underline-offset", "opacity", "visibility",
    "background-color", "background-image", "background-size", "background-position", "background-repeat", "box-shadow", "fill", "stroke", "stroke-width",
    *(f"border-{side}-{what}" for side in ("top", "right", "bottom", "left") for what in ("width", "style", "color")),
    *(f"border-{corner}-radius" for corner in ("top-left", "top-right", "bottom-right", "bottom-left")),
    "clip-path",
]
CLEAR = re.compile(r"transparent|rgba\(.*, 0\)")

# Shows one screen of the design alone, at the top left corner.
ALONE = """(id) => {
  // The app tells the phone its width in the same way; without it Chrome would draw the page 980 px wide.
  const meta = document.createElement("meta");
  meta.name = "viewport";
  meta.content = "width=device-width, initial-scale=1";
  document.head.append(meta);
  const frame = document.getElementById(id);
  document.body.style.cssText = "padding:0;width:372px;background:none";
  document.querySelector(".wrap").style.display = "block";
  for (const s of document.querySelectorAll("section")) if (!s.contains(frame)) s.style.display = "none";
  for (const l of document.querySelectorAll(".lab")) l.style.display = "none";
  frame.style.borderRadius = "0";
  frame.style.boxShadow = "none";
}"""

# The lines of text inside a field, which a snapshot of the page leaves out.
FIELD_LINES = """function () {
  const lines = [];
  const walk = document.createTreeWalker(this, NodeFilter.SHOW_TEXT);
  while (walk.nextNode()) {
    const node = walk.currentNode;
    for (let i = 0; i < node.data.length; i++) {
      const range = document.createRange();
      range.setStart(node, i);
      range.setEnd(node, i + 1);
      const b = range.getBoundingClientRect();
      if (!b.height) continue;
      const last = lines.at(-1);
      if (last && Math.abs(last.y - b.top) < 2) { last.text += node.data[i]; if (node.data[i].trim()) last.right = b.right; }
      else lines.push({ text: node.data[i], x: b.left, y: b.top, right: b.right, bottom: b.bottom });
    }
  }
  const s = getComputedStyle(this);
  return JSON.stringify({ lines, hidden: s.visibility !== "visible" || s.display === "none", style: Object.fromEntries(NAMES.map((n) => [n, s.getPropertyValue(n)])) });
}""".replace("NAMES", str(STYLES))


def collect(page):
    """Every painted thing on the page: text lines, boxes and icons."""
    page.call("DOM.enable")
    page.call("CSS.enable")
    page.call("DOM.getDocument", {"depth": 0})
    shot = page.call("DOMSnapshot.captureSnapshot", {"computedStyles": STYLES})
    doc, strings = shot["documents"][0], shot["strings"]
    nodes, layout, boxes = doc["nodes"], doc["layout"], doc["textBoxes"]
    parent = nodes["parentIndex"]
    name = [strings[n] for n in nodes["nodeName"]]
    style = {n: {k: strings[v] for k, v in zip(STYLES, layout["styles"][i])} for i, n in enumerate(layout["nodeIndex"]) if layout["styles"][i]}
    attributes = [{strings[a[i]]: strings[a[i + 1]] for i in range(0, len(a), 2)} for a in nodes["attributes"]]
    fonts = {}

    def up(n):
        while n >= 0:
            yield n
            n = parent[n]

    def opacity(n):
        value = 1.0
        for p in up(n):
            value *= float(style.get(p, {}).get("opacity") or 1)
        return round(value, 3)

    def heard_only(n):
        return any("inset(50%" in style.get(p, {}).get("clip-path", "") for p in up(n))

    def decoration(n):
        for p in up(n):
            s = style.get(p, {})
            if s.get("text-decoration-line", "none") != "none":
                return " ".join([s["text-decoration-line"], s["text-decoration-color"], s["text-underline-offset"]])
        return "none"

    def font(backend):
        """The font Chrome really drew with, not the one that was asked for."""
        if backend not in fonts:
            ids = page.call("DOM.pushNodesByBackendIdsToFrontend", {"backendNodeIds": [backend]})["nodeIds"]
            used = page.call("CSS.getPlatformFontsForNode", {"nodeId": ids[0]})["fonts"]
            fonts[backend] = "+".join(sorted({f["familyName"] for f in used})) or "?"
        return fonts[backend]

    def text(value, box, n, s, family):
        return {"kind": "text", "what": value, "box": box, "look": {
            "font": family, "size": s["font-size"], "weight": s["font-weight"], "slant": s["font-style"], "colour": s["color"],
            "decoration": decoration(n), "opacity": opacity(n)}}

    found = []
    for i, n in enumerate(layout["nodeIndex"]):
        s = style.get(n)
        x, y, w, h = layout["bounds"][i]
        if not s or s["visibility"] != "visible" or heard_only(n) or w <= 0 or h <= 0 or not opacity(n):
            continue
        if name[n] == "svg":
            inside = [m for m in range(len(parent)) if n in up(m) and "d" in attributes[m]]
            look = {}
            for m in inside:
                p = style.get(m, {})
                look = {"fill": p.get("fill"), "stroke": p.get("stroke"), "line": p.get("stroke-width") if p.get("stroke") != "none" else "-", "opacity": opacity(n)}
            found.append({"kind": "icon", "what": " ".join(attributes[m]["d"] for m in inside), "box": [x, y, w, h], "look": look})
            continue
        if any(name[p] == "svg" for p in up(parent[n])) or name[n] in ("#document", "#text"):
            continue
        sides = [[s[f"border-{side}-{what}"] for what in ("width", "style", "color")] for side in ("top", "right", "bottom", "left")]
        borders = ["none" if b[1] == "none" or b[0] == "0px" else " ".join(b) for b in sides]
        back = "none" if CLEAR.fullmatch(s["background-color"]) else s["background-color"]
        painted = back != "none" or s["background-image"] != "none" or s["box-shadow"] != "none" or any(b != "none" for b in borders)
        if name[n] == "HTML" or not painted:
            continue
        image = s["background-image"]
        found.append({"kind": "box", "what": name[n].lower(), "class": attributes[n].get("class", ""), "box": [x, y, w, h], "look": {
            "background": back, "image": image,
            "image at": "-" if image == "none" else " / ".join([s["background-position"], s["background-size"], s["background-repeat"]]),
            "border": borders[0] if len(set(borders)) == 1 else " | ".join(borders),
            "corners": " ".join(s[f"border-{c}-radius"] for c in ("top-left", "top-right", "bottom-right", "bottom-left")),
            "shadow": s["box-shadow"], "opacity": opacity(n)}})

    lines = {}
    for i, l in enumerate(boxes["layoutIndex"]):
        n = layout["nodeIndex"][l]
        s, whole = style.get(n), strings[layout["text"][l]]
        value = whole.encode("utf-16-le")[boxes["start"][i] * 2:(boxes["start"][i] + boxes["length"][i]) * 2].decode("utf-16-le", "replace").strip()
        if not value or not s or s["visibility"] != "visible" or heard_only(n) or not opacity(n):
            continue
        x, y, w, h = boxes["bounds"][i]
        key = (n, round(y))
        if key in lines:
            old = lines[key]
            old["what"] += " " + value
            old["box"][2] = x + w - old["box"][0]
        else:
            holder = n if name[n] != "#text" else parent[n]
            lines[key] = text(value, [x, y, w, h], n, s, font(nodes["backendNodeId"][n if name[n] == "#text" else holder]))
    found += lines.values()

    scroll = page.run("() => [scrollX, scrollY]")
    for i, n in enumerate(layout["nodeIndex"]):
        if name[n] not in ("TEXTAREA", "INPUT") or heard_only(n) or style[n]["visibility"] != "visible" or not opacity(n):
            continue
        inside = page.call("DOM.describeNode", {"backendNodeId": nodes["backendNodeId"][n], "depth": -1, "pierce": True})["node"]
        for part in [c for root in inside.get("shadowRoots", []) for c in root.get("children", [])]:
            thing = page.call("DOM.resolveNode", {"backendNodeId": part["backendNodeId"]})["object"]["objectId"]
            answer = page.call("Runtime.callFunctionOn", {"objectId": thing, "functionDeclaration": FIELD_LINES, "returnByValue": True})
            got = json.loads(answer["result"]["value"])
            if got["hidden"]:
                continue
            for line in got["lines"]:
                if line["text"].strip():
                    found.append(text(line["text"].strip(), [line["x"] + scroll[0], line["y"] + scroll[1], line["right"] - line["x"], line["bottom"] - line["y"]],
                                      n, got["style"], font(part["backendNodeId"])))
    for item in found:
        item["box"] = [round(v, 2) for v in item["box"]]
    return sorted(found, key=lambda f: (f["kind"], f["box"][1], f["box"][0]))


def differences(a, b):
    """What differs between two things that belong together, in words."""
    out = []
    for label, old, new in zip(("x", "y", "width", "height"), a["box"], b["box"]):
        if abs(old - new) > LIMIT:
            out.append(f"{label} {old:g} -> {new:g} ({new - old:+.4g} px)")
    for key in a["look"]:
        if a["look"][key] != b["look"].get(key):
            out.append(f"{key}: {a['look'][key]} -> {b['look'].get(key)}")
    return out


def pair(design, app):
    """Texts belong together by their words, icons by their shape, boxes by their place; the nearest first."""
    choices = []
    for i, a in enumerate(design):
        for j, b in enumerate(app):
            if a["kind"] != b["kind"] or (a["kind"] != "box" and a["what"] != b["what"]):
                continue
            far = sum(abs(p - q) for p, q in zip(a["box"], b["box"]))
            wrong = sum(a["look"][k] != b["look"].get(k) for k in a["look"])
            if a["kind"] != "box" or far + 6 * wrong < 60:
                choices.append((far + 6 * wrong, i, j))
    left, right, pairs = set(range(len(design))), set(range(len(app))), []
    for _, i, j in sorted(choices):
        if i in left and j in right:
            left.remove(i)
            right.remove(j)
            pairs.append((design[i], app[j]))
    pairs.sort(key=lambda p: (p[0]["kind"], p[0]["box"][1], p[0]["box"][0]))
    return pairs, [design[i] for i in sorted(left)], [app[j] for j in sorted(right)]


ICONS = {"M15 6l-6 6 6 6": "back arrow", "M9 6l6 6-6 6": "arrow", "M4 5h16v4H4zM5 9v10h14V9M10 13h4": "archive", "M4 20l1-4L16 5l3 3L8 19zM14 7l3 3": "pencil",
         "M5 7.5h14M5 12h14M5 16.5h14": "drag lines", "M12 6h.01M12 12h.01M12 18h.01": "three dots", "M12 5v14M5 12h14": "plus",
         "M20 11a8 8 0 0 0-14-4.5L4 9M4 4v5h5M4 13a8 8 0 0 0 14 4.5l2-2.5M20 20v-5h-5": "sync", "M4 12a8 8 0 1 0 3-6.2M4 4v5h5": "reset",
         "M4 6h16v15H4zM4 11h16M8 3v5M16 3v5": "date", "M10 14l4-4M8 11l-3 3a3.5 3.5 0 0 0 5 5l3-3M16 13l3-3a3.5 3.5 0 0 0-5-5l-3 3": "link"}


def called(item):
    if item["kind"] == "text":
        return f"text \"{item['what']}\""
    if item["kind"] == "icon":
        return "icon " + ICONS.get(item["what"], item["what"][:30])
    return " ".join(["box", item["what"] + "".join("." + c for c in item["class"].split())])


def where(item):
    return "x {:g}, y {:g}, {:g} x {:g}".format(*item["box"])


def look(item):
    return "; ".join(f"{k} {v if len(str(v)) < 200 else str(v)[:90] + '... (' + str(len(v)) + ' characters)'}" for k, v in item["look"].items() if v not in ("none", "-", 1.0))


def report(design, app):
    """The whole list, and only the lines that differ."""
    pairs, only_design, only_app = pair(design, app)
    full, wrong = [], []
    for a, b in pairs:
        diff = differences(a, b)
        full += [("DIFFERS  " if diff else "same     ") + called(a), f"           design  {where(a)}; {look(a)}", f"           app     {where(b)}; {look(b)}"]
        full += ["           >>      " + d for d in diff]
        if diff:
            wrong.append(f"{called(a)}: " + "; ".join(diff))
    for items, side in ((only_design, "design"), (only_app, "app")):
        for item in items:
            line = f"only in the {side}: {called(item)}, {where(item)}"
            full += ["DIFFERS  " + line, "           " + look(item)]
            wrong.append(line)
    return full, wrong, len(pairs)


JOIN = """async (a, b) => {
  const load = (d) => new Promise((ok) => { const i = new Image(); i.onload = () => ok(i); i.src = "data:image/png;base64," + d; });
  const [x, y] = [await load(a), await load(b)];
  const w = x.width, h = x.height, gap = 24;
  const canvas = document.createElement("canvas");
  canvas.width = w * 2 + gap;
  canvas.height = h;
  const c = canvas.getContext("2d", { willReadFrequently: true });
  c.fillStyle = "#6a6a6a";
  c.fillRect(0, 0, canvas.width, h);
  c.drawImage(x, 0, 0);
  c.drawImage(y, w + gap, 0);
  const p = c.getImageData(0, 0, w, h), q = c.getImageData(w + gap, 0, w, h), d = c.createImageData(w, h);
  let off = 0;
  for (let i = 0; i < p.data.length; i += 4) {
    const v = Math.max(Math.abs(p.data[i] - q.data[i]), Math.abs(p.data[i + 1] - q.data[i + 1]), Math.abs(p.data[i + 2] - q.data[i + 2]));
    if (v > 24) off++;
    d.data[i] = d.data[i + 1] = d.data[i + 2] = 255 - Math.min(255, v * 3);
    d.data[i + 3] = 255;
  }
  const png = () => canvas.toDataURL("image/png").split(",")[1];
  const both = png();
  canvas.width = w;
  c.putImageData(d, 0, 0);
  return [both, png(), off / (w * h) * 100];
}"""


def design_page(browser, screen, dark=False, change=None):
    """One screen of the design alone. `change` is a function that changes this copy in the page, never the file."""
    page = browser.context().page(width=WIDTH, height=HEIGHT, dark=dark)
    page.call("Page.navigate", {"url": LOOK_FILE.as_uri()})
    page.until("""() => document.readyState === "complete" && document.querySelector(".wrap") && true""")
    page.run(ALONE, f"{screen}-{'dark' if dark else 'light'}")
    if change:
        page.run(change, f"{screen}-{'dark' if dark else 'light'}")
    page.until("""() => document.fonts.status === "loaded" """)
    page.settled()
    return page


def app_page(browser, url, entries, dark=False, width=WIDTH, height=HEIGHT):
    """The app with these entries in its store, put there by its own code."""
    page = browser.context().page(url, width=width, height=height, dark=dark)
    if entries:
        page.run("""async (entries) => { await (await import("./js/store.js")).mergeIn(entries, []); }""".replace('"./js', '"/Inktop/js'), entries)
        page.call("Page.reload")
        page.until("""() => document.readyState === "complete" && document.querySelector("main") && true""")
        page.ready()
    return page


def tap_note(text):
    def act(page):
        at = page.run("""(t) => { const b = [...document.querySelectorAll("textarea")].find((f) => f.value === t).getBoundingClientRect(); return [b.right - 4, b.top + 16]; }""", text)
        page._touch("touchStart", *at)
        page._touch("touchEnd")
        page.until("""(t) => document.activeElement.value === t""", text)
        page.settled()
    return act


pencil = lambda page: page.tap("Change: Call the electrician")
delete = lambda page: page.tap("Delete")

def write(text):
    def act(page):
        page.type("#name", text)
        page.settled()
    return act


tap = lambda what: lambda page: page.tap(what)

# What the drawing shows and the app cannot or need not, taken out of the design's copy.
NO_MARKED_DAY = """(id) => document.getElementById(id).querySelector(".cal .c").classList.remove("c")"""
NO_KEYBOARD = """(id) => document.getElementById(id).querySelector(".kb").remove()"""
EMPTY_BOXES = """(id) => document.getElementById(id).querySelectorAll(".w").forEach((w) => w.replaceChildren())"""
HIDE_INSIDE = lambda page: page.run("""() => document.querySelectorAll(".w > div").forEach((d) => (d.style.visibility = "hidden"))""")

# number: the design's name, what the app holds, the way there, and what is taken out of the design
SCREENS = {
    "02": ("02-notes-writing", NOTES, "notes", [tap_note("Ask about the window")]),
    "03": ("03-notes-pencil", NOTES, "notes", [tap_note("Call the electrician"), pencil]),
    "13": ("13-notes-empty", [], "notes", []),
    "16": ("16-delete-question", NOTES, "notes", [tap_note("Call the electrician"), pencil, delete]),
    "17": ("17-archived-notes", NOTES + ARCHIVED, "notes/archive", []),
    "12": ("12-home-start", ALL, "", []),
    "04": ("04-calendar", ALL, "calendar", [], NO_MARKED_DAY),
    "18": ("18-event-types", ALL, "types", []),
    "19": ("19-new-type", ALL, "types/new", [write("Anniversary"), tap("[value=star]")]),
    "05": ("05-add-event", ALL, "event/new/2026-12-16", [write("Dentist"), tap("[value=appointment]")], NO_KEYBOARD),
    "06": ("06-exercise", ALL, "exercise", []),
    "14": ("14-sync-start", ALL, "settings", []),
    "15": ("15-leetcode-start", ALL, "leetcode", []),
    "20": ("20-widgets", ALL, "widgets", []),
    "22": ("22-backup", ALL, "backup", []),
    "11": ("11-kindle-dashboard", ALL, "dashboard", [tap("[data-widget=expenses]"), HIDE_INSIDE], EMPTY_BOXES),
}


def compare(browser, url, number, dark, folder):
    screen, entries, route, steps, *change = SCREENS[number]
    name = f"{screen}-{'dark' if dark else 'light'}"
    left = design_page(browser, screen, dark, *change)
    right = app_page(browser, url, entries, dark)
    right.go(route)
    for step in steps:
        step(right)
    right.settled()
    full, wrong, same = report(collect(left), collect(right))
    left.call("Page.bringToFront")
    a = left.picture()
    right.call("Page.bringToFront")
    b = right.picture()
    joined, apart, off = left.run(JOIN, *(base64.b64encode(p).decode() for p in (a, b)))
    (folder / f"{name}.png").write_bytes(base64.b64decode(joined))
    (folder / f"{name}-difference.png").write_bytes(base64.b64decode(apart))
    head = f"{name}: {same} pairs, {len(wrong)} differ, {off:.2f} % of the picture's points"
    (folder / f"{name}.txt").write_text("\n".join([head, "", *full]) + "\n", "utf-8")
    if right.errors:
        raise RuntimeError("\n".join(right.errors))
    left.close()
    right.close()
    return [head, *("  " + w for w in wrong)]


def main(args):
    if not args:
        sys.exit("Which folder?")
    folder = Path(args[0])
    folder.mkdir(parents=True, exist_ok=True)
    files = site.make_site()[1]
    server = site.Server(lambda: files).start()
    work = [(number, dark) for number in args[1:] or SCREENS for dark in (False, True)]

    def some(part):
        """A Chrome of its own for each part, so that no page waits for another."""
        browser = chrome.Browser()
        try:
            return [(i, compare(browser, server.url, *what, folder)) for i, what in part]
        finally:
            browser.close()

    try:
        with ThreadPoolExecutor(JOBS) as pool:
            done = sorted(sum(pool.map(some, [list(enumerate(work))[k::JOBS] for k in range(JOBS)]), []))
    finally:
        server.stop()
    summary = [line for _, lines in done for line in [*lines, ""]]
    print("\n".join(summary))
    (folder / "summary.txt").write_text("\n".join(summary), "utf-8")


if __name__ == "__main__":
    main(sys.argv[1:])
