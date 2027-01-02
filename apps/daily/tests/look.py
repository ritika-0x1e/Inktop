"""Runs inside a page: what sticks out, has no name or is too small to read. Sizes and greys are the design's; compare.py measures them."""

LOOK = r"""function look() {
  const wrong = [];
  const say = (e, what) => wrong.push(`${what}: ${e.outerHTML.slice(0, 120)}`);
  if (document.documentElement.scrollWidth > innerWidth) wrong.push("the page is wider than the screen");
  const seen = (e) => e.getClientRects().length && !e.closest(".only-heard, .ks") && getComputedStyle(e).visibility === "visible";
  for (const e of document.querySelectorAll("a, button, textarea, input, .card, .fld")) {
    if (!seen(e)) continue;
    const b = e.getBoundingClientRect();
    if (b.left < -0.5 || b.right > innerWidth + 0.5) say(e, "sticks out");
    if (!e.matches(".card:not(a), div") && !e.closest("label") && !(e.getAttribute("aria-label") || e.innerText || document.querySelector(`label[for="${e.id}"]`))) say(e, "has no name");
  }
  const walk = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  while (walk.nextNode()) {
    const e = walk.currentNode.parentElement;
    if (!walk.currentNode.data.trim() || !seen(e) || e.closest("noscript")) continue;
    const style = getComputedStyle(e);
    if (parseFloat(style.fontSize) < 10) say(e, "text of " + style.fontSize);
    const c = style.color.match(/\d+/g);
    if (new Set(c.slice(0, 3)).size > 1) say(e, "not a grey");
  }
  return wrong;
}"""
