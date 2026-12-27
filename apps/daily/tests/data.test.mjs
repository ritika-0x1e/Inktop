import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import * as data from "../shared/data.js";

const sample = (name) => readFileSync(new URL(`../shared/samples/merge/${name}`, import.meta.url), "utf8");
const head = '{"format":"inktop-daily","version":1,"writer":"phone"}\n';
const note = (id, time, text) => ({ kind: "note", id, time, content: { text } });
const gone = (id, time) => ({ kind: "note", id, time, deleted: true });

test("the sample files merge to the expected file, whichever is read first", () => {
  const a = data.readFile(sample("phone.txt"));
  const b = data.readFile(sample("kindle.txt"));
  for (const merged of [data.mergeFiles(a, b), data.mergeFiles(b, a)]) {
    assert.equal(data.writeFile({ writer: "merged", ...merged }), sample("expected.txt"));
  }
});

test("merging: any order and any grouping gives the same", () => {
  let seed = 7;
  const random = (n) => (seed = (seed * 48271) % 2147483647) % n;
  const file = () => Array.from({ length: 12 }, () =>
    random(4) ? note("n" + random(5), random(4), "text " + random(3)) : gone("n" + random(5), random(4)));
  for (let i = 0; i < 300; i++) {
    const [a, b, c] = [file(), file(), file()];
    const all = data.mergeEntries(a, b, c);
    assert.deepEqual(data.mergeEntries(c, b, a), all);
    assert.deepEqual(data.mergeEntries(data.mergeEntries(b, c), a), all);
    assert.deepEqual(data.mergeEntries(all, all), all);
  }
});

test("a deleted entry does not come back from an older file", () => {
  assert.deepEqual(data.mergeEntries([gone("a", 5)], [note("a", 4, "old")]), [gone("a", 5)]);
  assert.deepEqual(data.mergeEntries([gone("a", 5)], [note("a", 6, "new")]), [note("a", 6, "new")]);
});

test("a new change is later than the newest one seen, also with a wrong clock", () => {
  assert.equal(data.stamp(100, undefined), 100);
  assert.equal(data.stamp(100, 50), 100);
  assert.equal(data.stamp(100, 100), 101);
  assert.equal(data.stamp(100, 9000), 9001);
});

test("a newer version is not touched, another file is not ours", () => {
  assert.equal(data.readFile('{"format":"inktop-daily","version":2}\n{"kind":"note"}').status, "newer");
  for (const text of ["", "hello", "[]", "null", '{"format":"other","version":1}', '{"format":"inktop-daily"}']) {
    const file = data.readFile(text);
    assert.equal(file.status, "unknown", text);
    assert.deepEqual(file.entries, []);
  }
});

test("damaged lines are kept word for word and reported", () => {
  const bad = [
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
    '{"kind":"note","id":"a","time":1,"content":' + '{"a":'.repeat(5000) + "1" + "}".repeat(5000) + "}",
  ];
  const file = data.readFile(head + bad.join("\n") + "\n" + JSON.stringify(note("good", 1, "x")));
  assert.deepEqual(file.entries, [note("good", 1, "x")]);
  assert.deepEqual(new Set(file.damaged), new Set(bad));
  const again = data.readFile(data.writeFile({ writer: "phone", ...file }));
  assert.deepEqual([again.entries, again.damaged], [file.entries, file.damaged]);
});

test("odd but sound files: BOM, Windows line ends, empty lines, unknown fields, special names", () => {
  const extra = '{"kind":"note","id":"__proto__","time":1,"content":{"text":"x","__proto__":{"a":1}},"later":[]}';
  const file = data.readFile("\uFEFF" + head.trim() + "\r\n\r\n" + extra + "\r\n");
  assert.equal(file.damaged.length, 0);
  assert.equal(data.writeFile({ writer: "phone", entries: file.entries }), head + extra + "\n");
});

test("texts are ordered by their UTF-8 bytes", () => {
  assert.ok(data.compareText("\uFF61", "\u{1F600}") < 0);
  assert.ok(data.compareText("a", "ab") < 0);
  assert.equal(data.compareText("é", "é"), 0);
  assert.equal(data.canonical({ b: [1, { d: null, c: "é\n" }], a: true }), '{"a":true,"b":[1,{"c":"é\\n","d":null}]}');
});
