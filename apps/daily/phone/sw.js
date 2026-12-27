// Keeps one complete version of the app for use offline.
// A new version is loaded as a whole beside the old one and checked file by file. It takes over when no page of the old
// one is open any more, so at the next opening. Old and new files never mix.
// tests/site.mjs fills in the two lines below when it puts the site together.
const VERSION = "dev";
const FILES = {};

const PREFIX = "inktop-daily-files-";
const CACHE = PREFIX + VERSION;
const urlOf = (path) => new URL(path, self.registration.scope).href;
const wanted = new Map(Object.entries(FILES).map(([path, hash]) => [urlOf(path), hash]));

async function load(url) {
  const answer = await fetch(url, { cache: "no-store" });
  if (!answer.ok) throw new Error(`${url}: ${answer.status}`);
  const body = await answer.arrayBuffer();
  const digest = await crypto.subtle.digest("SHA-256", body);
  const hash = [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
  if (hash !== wanted.get(url)) throw new Error(`${url} is of another version`);
  return new Response(body, { headers: { "Content-Type": answer.headers.get("Content-Type") ?? "" } });
}

self.addEventListener("install", (event) => {
  event.waitUntil((async () => {
    const files = await Promise.all([...wanted.keys()].map(async (url) => [url, await load(url)]));
    const cache = await caches.open(CACHE);
    try {
      await Promise.all(files.map(([url, answer]) => cache.put(url, answer)));
    } catch (error) {
      await caches.delete(CACHE);
      throw error;
    }
  })());
});

self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    // Only our own names: other apps on the same address have caches too.
    const old = (await caches.keys()).filter((name) => name.startsWith(PREFIX) && name !== CACHE);
    await Promise.all(old.map((name) => caches.delete(name)));
  })());
});

self.addEventListener("fetch", (event) => {
  const { request } = event;
  if (request.method !== "GET") return;
  const url = new URL(request.url);
  let key = url.origin + url.pathname;
  if (key === urlOf("./")) key = urlOf("index.html");
  if (!wanted.has(key)) return;
  event.respondWith((async () => {
    const kept = await (await caches.open(CACHE)).match(key);
    return kept ?? load(key);
  })());
});
