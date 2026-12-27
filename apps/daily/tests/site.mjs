// Puts together what is published: the phone app, and from shared/ only what it needs. Nothing is translated or packed;
// only the version and the list of files with their checksums are filled in.
//   node site.mjs build FOLDER    writes the site there
//   node site.mjs serve [PORT]    shows it on this computer, under /Inktop/

import { createHash } from "node:crypto";
import { createServer } from "node:http";
import { existsSync, mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, extname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const daily = join(dirname(fileURLToPath(import.meta.url)), "..");
const SHARED = ["data.js", "rules.js", "layout.js", "view.js", "config.example.json", "symbols.json", "layout.json"];
const PHONE = /^(index\.html|app\.css|sw\.js|manifest\.webmanifest|js\/[a-z-]+\.js|icons\/[a-z0-9-]+\.png|fonts\/(Inter-(Regular|Bold)\.woff2|Inter-LICENSE\.txt))$/;
const TYPES = {
  ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".css": "text/css; charset=utf-8", ".json": "application/json",
  ".webmanifest": "application/manifest+json", ".png": "image/png", ".woff2": "font/woff2", ".txt": "text/plain; charset=utf-8",
};

const sha = (data) => createHash("sha256").update(data).digest("hex");
const filesIn = (folder) => readdirSync(folder, { recursive: true }).map((f) => join(folder, f)).filter((f) => statSync(f).isFile());
const compare = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

function fill(files, name, from, to) {
  const text = files.get(name).toString();
  if (text.split(from).length !== 2) throw new Error(`${name} must hold this exactly once: ${from}`);
  files.set(name, Buffer.from(text.replace(from, () => to)));
}

// Name and bytes of every published file. `edit` lets the tests make another version.
export function makeSite(edit = () => {}) {
  const files = new Map();
  for (const file of filesIn(join(daily, "phone"))) {
    const name = relative(join(daily, "phone"), file).replaceAll("\\", "/");
    if (!PHONE.test(name)) throw new Error(`phone/${name} is not on the list of files to publish`);
    files.set(name, readFileSync(file));
  }
  for (const name of SHARED) files.set("shared/" + name, readFileSync(join(daily, "shared", name)));
  edit(files);
  const names = [...files.keys()].sort(compare);
  const version = sha(names.map((n) => n + sha(files.get(n))).join("\n")).slice(0, 10);
  fill(files, "index.html", 'name="daily-version" content="dev"', `name="daily-version" content="${version}"`);
  const list = Object.fromEntries(names.filter((n) => n !== "sw.js").map((n) => [n, sha(files.get(n))]));
  fill(files, "sw.js", 'const VERSION = "dev";', `const VERSION = "${version}";`);
  fill(files, "sw.js", "const FILES = {};", `const FILES = ${JSON.stringify(list, null, 2)};`);
  return { version, files };
}

// `site()` is asked at every request, so a test can publish another version meanwhile.
export function serve(site, port = 0, prefix = "/Inktop/") {
  const server = createServer((request, answer) => {
    const path = new URL(request.url, "http://x").pathname;
    const files = site();
    const name = path.startsWith(prefix) ? path.slice(prefix.length) || "index.html" : null;
    const body = files?.get(name);
    if (!body) return answer.writeHead(files ? 404 : 503).end();
    answer.writeHead(200, { "Content-Type": TYPES[extname(name)], "Cache-Control": "max-age=600" }).end(body);
  });
  return new Promise((resolve) => server.listen(port, "127.0.0.1", () => resolve({ server, url: `http://127.0.0.1:${server.address().port}${prefix}` })));
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [, , what, where] = process.argv;
  if (what === "build" && where) {
    if (existsSync(where) && readdirSync(where).length) throw new Error(`${where} is not empty`);
    const { version, files } = makeSite();
    for (const [name, body] of files) {
      mkdirSync(dirname(join(where, name)), { recursive: true });
      writeFileSync(join(where, name), body);
    }
    console.log(`Version ${version}: ${files.size} files in ${where}`);
  } else if (what === "serve") {
    const { url } = await serve(() => makeSite().files, Number(where ?? 8321));
    console.log(`Daily is at ${url}`);
  } else {
    console.log("node site.mjs build FOLDER | node site.mjs serve [PORT]");
    process.exitCode = 1;
  }
}
