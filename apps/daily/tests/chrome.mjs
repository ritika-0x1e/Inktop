// Drives a Chrome that is already on the computer, over its DevTools connection. Needs nothing but Node.

import { spawn } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const PLACES = [process.env.CHROME, "/usr/bin/google-chrome", "/usr/bin/chromium", "/usr/bin/chromium-browser", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"];
const pause = (ms) => new Promise((r) => setTimeout(r, ms));
export const NOW = "2026-12-27T12:03:00";

// A clock the test can set. It keeps running from there.
const clock = (iso) => {
  const Real = Date;
  let shift = new Real(iso).getTime() - Real.now();
  window.setClock = (to) => (shift = new Real(to).getTime() - Real.now());
  window.Date = class extends Real {
    constructor(...args) {
      super(...(args.length ? args : [Real.now() + shift]));
    }
    static now() {
      return Real.now() + shift;
    }
  };
};

export async function launch() {
  const program = PLACES.find((p) => p && existsSync(p));
  if (!program) throw new Error("No Chrome found. Set CHROME to its path.");
  const profile = mkdtempSync(join(tmpdir(), "daily-test-"));
  const child = spawn(program, ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${profile}`, "--no-first-run", "--no-default-browser-check",
    "--disable-background-networking", "--disable-component-update", "--disable-sync", "--hide-scrollbars", "about:blank"], { stdio: "ignore" });
  const portFile = join(profile, "DevToolsActivePort");
  for (let i = 0; !existsSync(portFile) || readFileSync(portFile, "utf8").split("\n").length < 2; i++) {
    if (i > 300) throw new Error("Chrome did not start");
    await pause(50);
  }
  const [port, path] = readFileSync(portFile, "utf8").split("\n");
  const socket = new WebSocket(`ws://127.0.0.1:${port}${path}`);
  await new Promise((resolve, reject) => {
    socket.onopen = resolve;
    socket.onerror = reject;
  });
  let last = 0;
  const calls = new Map();
  const listeners = new Map();
  socket.onmessage = ({ data }) => {
    const m = JSON.parse(data);
    if (m.id) {
      const call = calls.get(m.id);
      calls.delete(m.id);
      if (m.error) call.reject(new Error(`${call.method}: ${m.error.message}`));
      else call.resolve(m.result);
    } else listeners.get(m.sessionId)?.(m.method, m.params);
  };
  const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
    calls.set(++last, { resolve, reject, method });
    socket.send(JSON.stringify({ id: last, method, params, sessionId }));
  });

  // Each context is a browser of its own: its own storage and service workers.
  const context = async () => {
    const { browserContextId } = await send("Target.createBrowserContext");
    return {
      page: (options) => openPage(send, listeners, browserContextId, options),
      close: () => send("Target.disposeBrowserContext", { browserContextId }),
      downloads: (downloadPath) => send("Browser.setDownloadBehavior", { behavior: "allow", browserContextId, downloadPath }),
    };
  };
  const close = async () => {
    const gone = new Promise((r) => child.once("exit", r));
    await send("Browser.close").catch(() => {});
    await gone;
    rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 });
  };
  return { context, close };
}

async function openPage(send, listeners, browserContextId, { url, width = 360, height = 780, dark = false, now = NOW, before = [] }) {
  const { targetId } = await send("Target.createTarget", { url: "about:blank", browserContextId });
  const { sessionId } = await send("Target.attachToTarget", { targetId, flatten: true });
  const call = (method, params) => send(method, params, sessionId);
  const page = { errors: [], requests: [], call };
  listeners.set(sessionId, (method, p) => {
    if (method === "Runtime.exceptionThrown") page.errors.push(p.exceptionDetails.exception?.description ?? p.exceptionDetails.text);
    if (method === "Log.entryAdded" && p.entry.level === "error") page.errors.push(p.entry.text);
    if (method === "Network.requestWillBeSent") page.requests.push(p.request.url);
  });
  await Promise.all(["Page.enable", "Runtime.enable", "Log.enable", "Network.enable"].map((m) => call(m)));
  await call("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 2, mobile: true });
  await call("Emulation.setTouchEmulationEnabled", { enabled: true });
  await call("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: dark ? "dark" : "light" }] });
  const asText = (fn, args) => `(${fn})(${args.map((a) => JSON.stringify(a)).join(",")})`;
  for (const [fn, ...args] of [[clock, now], ...before]) await call("Page.addScriptToEvaluateOnNewDocument", { source: asText(fn, args) });

  page.run = async (fn, ...args) => {
    const { result, exceptionDetails } = await call("Runtime.evaluate", { expression: asText(fn, args), awaitPromise: true, returnByValue: true });
    if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
    return result.value;
  };
  page.until = async (fn, ...args) => {
    const end = Date.now() + 8000;
    for (;;) {
      const value = await page.run(fn, ...args).catch(() => null);
      if (value) return value;
      if (Date.now() > end) throw new Error(`Waited in vain for ${fn} ${JSON.stringify(args)}\nPage: ${await page.run(() => location.hash + " " + document.body.innerText).catch(() => "?")}\n${page.errors.join("\n")}`);
      await pause(20);
    }
  };
  page.ready = () => page.until(() => document.querySelector("main") && document.fonts.status === "loaded" && true);
  page.open = async (to) => {
    await call("Page.navigate", { url: to });
    await page.until((u) => location.href.startsWith(u) && document.readyState === "complete", to);
    await page.ready();
  };
  page.go = async (route) => {
    await page.run((r) => { location.hash = "#/" + r; }, route);
    await page.until((r) => location.hash === "#/" + r && document.querySelector("main") && true, route);
    await page.settled();
  };
  page.settled = () => page.run(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))));

  // The middle of what a person would tap: a selector, or the text or label of something that can be tapped.
  const middle = (what) => page.until((w) => {
    const seen = (e) => e.getClientRects().length > 0;
    let e = null;
    if (/^[.#[]/.test(w)) e = [...document.querySelectorAll(w)].find(seen);
    else {
      const top = document.querySelector("dialog[open]") ?? document;
      const all = [...top.querySelectorAll("button, a, label, [role=switch]")].filter(seen);
      const name = (x) => (x.getAttribute("aria-label") ?? x.innerText).trim().replace(/\s+/g, " ");
      e = all.find((x) => name(x) === w) ?? all.find((x) => name(x).startsWith(w));
    }
    if (!e || e.disabled) return null;
    const inView = (b) => b.top >= 0 && b.bottom <= innerHeight - 60;
    if (!inView(e.getBoundingClientRect()) && !e.closest(".bottom-bar, dialog, #messages")) e.scrollIntoView({ block: "center" });
    const b = e.getBoundingClientRect();
    return { x: b.left + b.width / 2, y: b.top + b.height / 2 };
  }, what);
  const touch = (type, x, y) => call("Input.dispatchTouchEvent", { type, touchPoints: type === "touchEnd" ? [] : [{ x, y }] });
  page.tap = async (what) => {
    const { x, y } = await middle(what);
    await touch("touchStart", x, y);
    await touch("touchEnd");
    await page.settled();
    await page.settled();
  };
  // Drags with a finger; `hold` waits first, `look` runs before it is lifted.
  page.drag = async (what, dx, dy, { hold = 0, look } = {}) => {
    const { x, y } = await middle(what);
    await touch("touchStart", x, y);
    if (hold) await pause(hold);
    for (let i = 1; i <= 8; i++) {
      await touch("touchMove", x + (dx * i) / 8, y + (dy * i) / 8);
      await page.settled();
    }
    await look?.();
    await touch("touchEnd");
    await page.settled();
    await page.settled();
  };
  page.type = async (selector, text) => {
    await page.until((s) => Boolean(document.querySelector(s)), selector);
    await page.run((s) => { const e = document.querySelector(s); e.focus(); e.select?.(); }, selector);
    await call("Input.insertText", { text });
  };
  page.set = (selector, value) => page.run((s, v) => {
    const e = document.querySelector(s);
    e.value = v;
    for (const n of ["input", "change"]) e.dispatchEvent(new Event(n, { bubbles: true }));
  }, selector, value);
  page.key = async (key, shift = false) => {
    for (const type of ["keyDown", "keyUp"]) await call("Input.dispatchKeyEvent", { type, key, code: key, modifiers: shift ? 8 : 0 });
    await page.settled();
    await page.settled();
  };
  page.file = async (selector, path) => {
    const { root } = await call("DOM.getDocument");
    const { nodeId } = await call("DOM.querySelector", { nodeId: root.nodeId, selector });
    await call("DOM.setFileInputFiles", { nodeId, files: [path] });
  };
  page.text = () => page.run(() => document.body.innerText);
  page.see = (text) => page.until((t) => document.body.innerText.includes(t), text);
  page.shot = async (file, { full = true } = {}) => {
    const { cssContentSize } = await call("Page.getLayoutMetrics");
    const tall = Math.max(height, Math.ceil(cssContentSize.height));
    // The window grows to the whole page, so that the bar at the bottom stands at its end.
    if (full && tall > height) await call("Emulation.setDeviceMetricsOverride", { width, height: tall, deviceScaleFactor: 2, mobile: true });
    await page.settled();
    const { data } = await call("Page.captureScreenshot", { format: "png" });
    if (full && tall > height) await call("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 2, mobile: true });
    writeFileSync(file, Buffer.from(data, "base64"));
  };
  page.close = async () => {
    await send("Target.closeTarget", { targetId });
    listeners.delete(sessionId);
  };
  if (url) await page.open(url);
  return page;
}
