"""Runs inside a page: what sticks out, is too small to tap or too faint to read."""

LOOK = r"""function look() {
  const wrong = [];
  const say = (e, what) => wrong.push(`${what}: ${e.outerHTML.slice(0, 120)}`);
  if (document.documentElement.scrollWidth > innerWidth) wrong.push("the page is wider than the screen");
  // Pages after the approved design: its sizes and greys count. compare.py measures those, test_browser_pencil.py what a finger reaches.
  const drawn = Boolean(document.querySelector(".tb"));
  const seen = (e) => e.getClientRects().length && !e.closest(".only-heard, .kindle") && getComputedStyle(e).visibility === "visible";
  for (const e of document.querySelectorAll("a, button, textarea, input, label.plain, label.switch-row")) {
    if (!seen(e) || e.matches(".file, .switch-row input")) continue;
    const b = e.getBoundingClientRect();
    // The widgets in the preview are as small as the picture; the ones that are chosen get handles of full size.
    if (!drawn && (b.width < 43.9 || b.height < 43.9) && !e.matches(".area")) say(e, `only ${b.width.toFixed(1)} x ${b.height.toFixed(1)}`);
    if (b.left < -0.5 || b.right > innerWidth + 0.5) say(e, "sticks out");
    if (!e.closest("label") && !(e.getAttribute("aria-label") || e.innerText || document.querySelector(`label[for="${e.id}"]`))) say(e, "has no name");
  }
  const light = (c) => {
    const [r, g, b] = c.match(/[\d.]+/g).map((v) => ((v /= 255) <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  };
  const walk = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  while (walk.nextNode()) {
    const e = walk.currentNode.parentElement;
    if (!walk.currentNode.data.trim() || !seen(e) || e.closest("noscript")) continue;
    const style = getComputedStyle(e);
    if (parseFloat(style.fontSize) < 10) say(e, "text of " + style.fontSize);
    // Behind text without a panel are the stripes; they are the harder case.
    let back = getComputedStyle(document.documentElement).getPropertyValue(drawn ? "--st" : "--stripes");
    back = `rgb(${[1, 3, 5].map((i) => parseInt(back.trim().slice(i, i + 2), 16)).join()})`;
    for (let p = e; p; p = p.parentElement) {
      const c = getComputedStyle(p).backgroundColor;
      if (p !== document.body && !/^rgba\(.*, 0\)$/.test(c)) { back = c; break; }
    }
    const [a, b] = [light(style.color), light(back)].sort((x, y) => y - x);
    if (!drawn && (a + 0.05) / (b + 0.05) < 4.5) say(e, `contrast ${((a + 0.05) / (b + 0.05)).toFixed(1)}`);
    const c = style.color.match(/\d+/g);
    if (new Set(c.slice(0, 3)).size > 1) say(e, "not a grey");
  }
  return wrong;
}"""
