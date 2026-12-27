import json
import unittest

from common import BrowserCase, shared

HEAD = '{"format":"inktop-daily","version":1,"writer":"phone"}\n'


def note(id, time, text):
    return {"kind": "note", "id": id, "time": time, "content": {"text": text}}


def gone(id, time):
    return {"kind": "note", "id": id, "time": time, "deleted": True}


class Data(BrowserCase):
    def sample(self, name):
        return shared("samples/merge/" + name)

    def read(self, text):
        return self.js("(text) => M.data.readFile(text)", text)

    def merge(self, *lists):
        return self.js("(...lists) => M.data.mergeEntries(...lists)", *lists)

    def test_samples(self):
        """the sample files merge to the expected file, whichever is read first"""
        a, b = self.sample("phone.txt"), self.sample("kindle.txt")
        for first, second in [(a, b), (b, a)]:
            merged = self.js("""(a, b) => M.data.writeFile({ writer: "merged", ...M.data.mergeFiles(M.data.readFile(a), M.data.readFile(b)) })""", first, second)
            self.equal(merged, self.sample("expected.txt"))

    def test_any_order(self):
        """merging: any order and any grouping gives the same"""
        seed = 7

        def random(n):
            nonlocal seed
            seed = seed * 48271 % 2147483647
            return seed % n

        def file():
            return [note(f"n{random(5)}", random(4), f"text {random(3)}") if random(4) else gone(f"n{random(5)}", random(4)) for _ in range(12)]

        results = self.js("""(cases) => cases.map(([a, b, c]) => {
          const { mergeEntries } = M.data;
          const all = mergeEntries(a, b, c);
          return [all, mergeEntries(c, b, a), mergeEntries(mergeEntries(b, c), a), mergeEntries(all, all)];
        })""", [[file(), file(), file()] for _ in range(300)])
        self.equal(len(results), 300)
        for all, backwards, grouped, twice in results:
            self.equal(backwards, all)
            self.equal(grouped, all)
            self.equal(twice, all)

    def test_deleted(self):
        """a deleted entry does not come back from an older file"""
        self.equal(self.merge([gone("a", 5)], [note("a", 4, "old")]), [gone("a", 5)])
        self.equal(self.merge([gone("a", 5)], [note("a", 6, "new")]), [note("a", 6, "new")])

    def test_stamp(self):
        """a new change is later than the newest one seen, also with a wrong clock"""
        self.equal(self.js("() => M.data.stamp(100, undefined)"), 100)
        self.equal(self.js("() => M.data.stamp(100, 50)"), 100)
        self.equal(self.js("() => M.data.stamp(100, 100)"), 101)
        self.equal(self.js("() => M.data.stamp(100, 9000)"), 9001)

    def test_other_files(self):
        """a newer version is not touched, another file is not ours"""
        self.equal(self.read('{"format":"inktop-daily","version":2}\n{"kind":"note"}')["status"], "newer")
        for text in ["", "hello", "[]", "null", '{"format":"other","version":1}', '{"format":"inktop-daily"}']:
            file = self.read(text)
            self.equal(file["status"], "unknown", text)
            self.equal(file["entries"], [])

    def test_damaged(self):
        """damaged lines are kept word for word and reported"""
        bad = [
            "{", "null", "[]", "7",
            '{"kind":"note","id":"a","time":1}',
            '{"kind":"note","id":"","time":1,"content":{}}',
            '{"kind":"note","id":"a","time":-1,"content":{}}',
            '{"kind":"note","id":"a","time":"1","content":{}}',
            '{"kind":"note","id":"a","time":1,"content":{"n":0.5}}',
            '{"kind":"note","id":"a","time":1,"content":{"t":"\\ud83d"}}',
            '{"kind":"note","id":"a","time":1,"content":[]}',
            '{"kind":"note","id":"a","time":1,"deleted":false}',
            '{"kind":"note","id":"a","time":1,"deleted":true,"content":{}}',
            '{"kind":"note","id":"a","time":1,"content":' + '{"a":' * 5000 + "1" + "}" * 5000 + "}",
        ]
        file, again = self.js("""(text) => {
          const file = M.data.readFile(text);
          return [file, M.data.readFile(M.data.writeFile({ writer: "phone", ...file }))];
        }""", HEAD + "\n".join(bad) + "\n" + json.dumps(note("good", 1, "x")))
        self.equal(file["entries"], [note("good", 1, "x")])
        self.equal(sorted(set(file["damaged"])), sorted(bad))
        self.equal([again["entries"], again["damaged"]], [file["entries"], file["damaged"]])

    def test_odd_files(self):
        """odd but sound files: BOM, Windows line ends, empty lines, unknown fields, special names"""
        extra = '{"kind":"note","id":"__proto__","time":1,"content":{"text":"x","__proto__":{"a":1}},"later":[]}'
        damaged, written = self.js("""(text) => {
          const file = M.data.readFile(text);
          return [file.damaged.length, M.data.writeFile({ writer: "phone", entries: file.entries })];
        }""", "\ufeff" + HEAD.strip() + "\r\n\r\n" + extra + "\r\n")
        self.equal(damaged, 0)
        self.equal(written, HEAD + extra + "\n")

    def test_order_of_texts(self):
        """texts are ordered by their UTF-8 bytes"""
        compare = lambda a, b: self.js("(a, b) => M.data.compareText(a, b)", a, b)
        self.assertLess(compare("\uff61", "\U0001f600"), 0)
        self.assertLess(compare("a", "ab"), 0)
        self.equal(compare("é", "é"), 0)
        self.equal(self.js("(v) => M.data.canonical(v)", {"b": [1, {"d": None, "c": "é\n"}], "a": True}), '{"a":true,"b":[1,{"c":"é\\n","d":null}]}')


if __name__ == "__main__":
    unittest.main()
