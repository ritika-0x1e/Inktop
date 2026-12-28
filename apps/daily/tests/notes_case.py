"""What the two tests of Notes share. No field's value is ever set by script in them."""

from common import BrowserCase
from compare import app_page
from design_sample import NOTES

ROWS = """() => [...document.querySelectorAll(".paper textarea")].map((f) => f.value)"""
CURSOR = """() => { const f = document.activeElement; return f.tagName === "TEXTAREA" ? [[...document.querySelectorAll(".paper textarea")].indexOf(f), f.selectionStart, f.selectionEnd] : null; }"""
KEPT = """() => new Promise((resolve) => {
  indexedDB.open("inktop-daily-data").onsuccess = (e) => {
    e.target.result.transaction("entries").objectStore("entries").getAll().onsuccess = (r) => {
      e.target.result.close();
      resolve(r.target.result.filter((x) => x.kind === "note" && !x.deleted).map((x) => x.content).sort((a, b) => a.order - b.order).map((c) => [c.text, c.done, c.archived]));
    };
  };
})"""
STORED = f"""async (texts) => JSON.stringify((await ({KEPT})()).filter((n) => !n[2]).map((n) => n[0])) === JSON.stringify(texts)"""
# Where a letter of a note stands on the screen, from the unseen copy that lies under the field.
LETTER = """(row, at) => {
  const f = document.querySelectorAll(".paper textarea")[row];
  const r = document.createRange();
  r.setStart(f.parentElement.querySelector(".copy").firstChild, at);
  const b = r.getBoundingClientRect();
  return [b.left, b.top + b.height / 2];
}"""


def paper(*texts):
    return [{**NOTES[0], "id": f"t{i}", "content": {**NOTES[0]["content"], "text": t, "order": (i + 1) * 1048576}} for i, t in enumerate(texts)]


class NotesCase(BrowserCase):
    def open(self, entries=(), route="notes", **options):
        page = app_page(self.browser, self.url, list(entries), **options)
        page.go(route)
        self.addCleanup(lambda: self.equal(page.errors, []))
        return page

    def rows(self, page, *texts):
        self.equal(page.run(ROWS), [*texts, ""])

    def stored(self, page, *texts):
        page.until(STORED, list(texts))

    def tap_letter(self, page, row, at):
        page.tap_at(*page.run(LETTER, row, at))
