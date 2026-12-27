// What would be published: nothing personal, nothing of the tests, and no other site is asked.
import test from "node:test";
import assert from "node:assert/strict";
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { makeSite } from "./site.mjs";

const here = fileURLToPath(new URL(".", import.meta.url));
const daily = join(here, "..");
const { files, version } = makeSite();
const texts = [...files].filter(([name]) => /\.(html|css|js|json|webmanifest)$/.test(name)).map(([name, body]) => [name, body.toString()]);

test("only the app, and the version changes with any file", () => {
  assert.deepEqual([...files.keys()].filter((n) => /config\.json|test|BUILD-LOG|sample|\.md$|\.env/i.test(n)), []);
  assert.ok(files.has("shared/config.example.json") && files.has("fonts/Inter-LICENSE.txt"));
  assert.match(version, /^[0-9a-f]{10}$/);
  assert.equal(makeSite().version, version);
  for (const name of files.keys()) {
    const other = makeSite((f) => f.set(name, Buffer.concat([f.get(name), Buffer.from(" ")])));
    assert.notEqual(other.version, version, name);
  }
});

test("the folder that is built is the same", () => {
  const target = mkdtempSync(join(tmpdir(), "daily-site-"));
  execFileSync(process.execPath, [join(here, "site.mjs"), "build", target]);
  const names = readdirSync(target, { recursive: true, withFileTypes: true }).filter((f) => f.isFile()).map((f) => join(f.parentPath, f.name).slice(target.length + 1));
  assert.deepEqual(names.sort(), [...files.keys()].sort());
  rmSync(target, { recursive: true });
});

test("no other site, no inline script or style, nothing put in as HTML", () => {
  for (const [name, text] of texts) {
    const sites = (text.match(/(https?:)?\/\/[a-z0-9.-]+\.[a-z]{2,}[^\s"'`)]*/gi) ?? []).filter((u) => u !== "http://www.w3.org/2000/svg");
    assert.deepEqual(sites, [], name);
    assert.doesNotMatch(text, /innerHTML|outerHTML|insertAdjacentHTML|document\.write|\beval\(|new Function|DOMParser|srcdoc/, name);
  }
  const html = files.get("index.html").toString();
  assert.match(html, /default-src 'none'; script-src 'self'; style-src 'self'/);
  assert.doesNotMatch(html, /unsafe|<style|\sstyle=|\son[a-z]+=|<script>/);
});

test("nothing personal", () => {
  const example = files.get("shared/config.example.json").toString();
  for (const [name, text] of texts) {
    assert.doesNotMatch(text, /[\w.+-]+@[\w-]+\.[a-z]{2,}/i, name);
    assert.doesNotMatch(text, /\/home\/|\/Users\/|\b(10|192\.168|172\.(1[6-9]|2\d|3[01]))\.\d+\.\d+/, name);
  }
  // Values of a real settings file, if there is one on this computer, must not be in the build.
  const values = (v) => (typeof v === "string" ? [v] : v && typeof v === "object" ? Object.values(v).flatMap(values) : []);
  for (const path of [join(daily, "config.json"), join(daily, "phone", "config.json"), join(daily, "shared", "config.json")].filter(existsSync)) {
    for (const value of values(JSON.parse(readFileSync(path, "utf8")))) {
      if (value.length < 4 || example.includes(`"${value}"`)) continue;
      for (const [name, text] of texts) assert.ok(!text.includes(value), `${name} holds a value of config.json`);
    }
  }
});

test("the service worker's list holds every file with its checksum, and the example's look matches the sizes file", () => {
  const list = JSON.parse(files.get("sw.js").toString().match(/const FILES = (\{[^}]*\});/)[1]);
  assert.deepEqual(Object.keys(list).sort(), [...files.keys()].filter((n) => n !== "sw.js").sort());
  const { greys } = JSON.parse(readFileSync(join(daily, "shared", "sizes.json"), "utf8"));
  const css = files.get("app.css").toString();
  for (const [look, g] of Object.entries(greys)) {
    assert.ok(css.includes(`.${look} { --base: ${g.base}; --stripes: ${g.stripes}; --second: ${g.secondary}; --lines: ${g.lines}; --panel: ${g.panel}; --ink: ${g.ink};`), look);
  }
  for (const [, r, g, b] of css.matchAll(/#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})\b/g)) assert.ok(r === g && g === b, "only greys");
});

test("the workflow starts by hand only", () => {
  const flow = readFileSync(join(daily, "../../.github/workflows/daily-phone.yml"), "utf8");
  const live = flow.split("\n").filter((l) => !/^\s*#/.test(l)).join("\n");
  assert.match(live, /workflow_dispatch:/);
  assert.doesNotMatch(live, /\bpush:|pull_request|schedule:/);
  assert.match(flow, /#.*push:/);
});
