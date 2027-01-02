// The test Worker of build 3, Part A: index.js as it is, and one page, /try/. It is deleted after Part B.
import daily from "./index.js";

// Plain text, not a function made into text: the tool that deploys may put its own helpers into functions.
const SCRIPT = String.raw`
"use strict";
const DRIVE = "https://www.googleapis.com/drive/v3/";
const VERIFIER = "inktop-daily-try-verifier", KEY = "inktop-daily-try-key", SINCE = "inktop-daily-try-since";
const WAITS = [2, 4, 8, 15, 20, 25];
const WORDS = {
  setup: "A setting of the Worker is missing or wrong.",
  origin: "APP_URL in the Worker's settings is not this page's address.",
  busy: "Too many tries. Wait a minute.",
  store: "The Worker's store does not answer.",
  expired: "The sign-in took too long or was not started here. Sign in again.",
  refused: "Google says that access was not allowed.",
  "not-ticked": "The permission for Drive was not ticked. Sign in again and tick it.",
  google: "Google did not give access.",
  revoked: "Google says that the permission is gone. Sign in again.",
  unknown: "The Worker does not know this connection. Sign in again.",
  unreadable: "The Worker cannot read this connection. Sign in again.",
  verifier: "This sign-in was not started on this phone.",
  network: "The Worker cannot be reached.",
};
const $ = (id) => document.getElementById(id);
const keep = localStorage;
const yes = (v) => (v ? "yes" : "no");
const say = (id, ...lines) => { $(id).textContent = lines.join("\n"); };
const inWords = (word) => (Object.hasOwn(WORDS, word) ? WORDS[word] : "It failed.");
const wait = (seconds) => new Promise((r) => setTimeout(r, seconds * 1000));
const hex = (bytes) => [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");

async function worker(path, body) {
  try {
    const answer = await fetch(path, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
    return await answer.json();
  } catch {
    return { error: "network" };
  }
}

function forget() {
  for (const name of [KEY, SINCE]) keep.removeItem(name);
}

// The store can take a minute to know a new connection everywhere.
const justConnected = () => Date.now() - Number(keep.getItem(SINCE)) < 120000;

// ---------- LeetCode ----------
async function askLeetcode() {
  const user = $("user").value.trim();
  if (user && !/^[A-Za-z0-9_-]{1,60}$/.test(user)) return say("leetcode", "A user name has only letters, digits, _ and -.");
  say("leetcode", "Asking…");
  const line = (name, a, there, more = "") =>
    typeof a.status !== "number" ? name + ": " + inWords(a.error)
      : name + ": " + (there ? "answered" : "refused") + ", HTTP " + a.status + ", " + a.bytes + " bytes" + more;
  const today = await worker("/leetcode", { ask: "today" });
  const number = today.data?.activeDailyCodingChallengeQuestion?.question?.questionFrontendId;
  const lines = [line("Today's question", today, number, number ? ", number " + number : "")];
  if (user) {
    const solved = await worker("/leetcode", { ask: "user", user });
    const found = solved.data?.matchedUser;
    lines.push(line("Solved counts", solved, found?.submitStatsGlobal), line("Calendar", solved, found?.userCalendar));
    if (solved.data && !found) lines.push("LeetCode does not know this user name.");
  }
  say("leetcode", ...lines);
}

// ---------- Google ----------
async function signIn() {
  if (keep.getItem(KEY)) return say("google", "Already connected. Press Disconnect first.");
  const verifier = hex(crypto.getRandomValues(new Uint8Array(32)));
  keep.setItem(VERIFIER, verifier);
  const challenge = hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier)));
  location.href = "/auth/start?challenge=" + challenge;
}

async function comeBack() {
  const given = new URLSearchParams(location.hash.slice(1));
  const code = given.get("daily-code"), error = given.get("daily-error");
  if (code === null && error === null) return say("google", keep.getItem(KEY) ? "Connected." : "Not connected.");
  history.replaceState(null, "", location.pathname);
  if (code === null) return say("google", inWords(error));
  const verifier = keep.getItem(VERIFIER);
  if (!verifier || !/^[0-9a-f]{64}$/.test(code)) return say("google", WORDS.verifier);
  say("google", "Finishing the sign-in. This can take a minute.");
  let answer = await worker("/auth/finish", { code, verifier });
  for (const seconds of WAITS) {
    if (!["unknown", "network", "store", "busy"].includes(answer.error)) break;
    await wait(seconds);
    answer = await worker("/auth/finish", { code, verifier });
  }
  if (!answer.key) return say("google", "Not connected. " + inWords(answer.error));
  keep.setItem(KEY, answer.key);
  keep.setItem(SINCE, String(Date.now()));
  keep.removeItem(VERIFIER);
  say("google", "Connected.", "Asking Drive for the account…");
  try {
    const about = await drive("about?fields=user(emailAddress)");
    say("google", "Connected.", "Drive tells the account's address: " + yes((await about.json()).user?.emailAddress));
  } catch (problem) {
    say("google", "Connected.", "Drive tells the account's address: no", problem.message);
  }
}

// The Google token stays in this function's answer: it is neither kept nor shown.
async function drive(path) {
  const key = keep.getItem(KEY);
  if (!key) throw new Error("not connected");
  const given = await worker("/token", { key });
  if (!given.access_token) {
    if (given.error === "unknown" && justConnected()) throw new Error("The Worker does not know the new connection yet. Try again in a minute.");
    if (["unknown", "revoked", "unreadable"].includes(given.error)) forget();
    throw new Error(inWords(given.error));
  }
  let answer;
  try {
    answer = await fetch(DRIVE + path, { headers: { Authorization: "Bearer " + given.access_token } });
  } catch {
    throw new Error("Drive cannot be reached.");
  }
  if (!answer.ok) throw new Error("Drive answered with HTTP " + answer.status + ".");
  return answer;
}

// ---------- The totals file: only read ----------
function sound(text) {
  let t;
  try {
    t = JSON.parse(text);
  } catch {
    return false;
  }
  const amount = (v) => typeof v === "number" && Number.isFinite(v);
  return Boolean(t) && /^\d{4}-(0[1-9]|1[0-2])$/.test(t.month) && /^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$/.test(t.today)
    && typeof t.currency === "string" && /^[A-Z]{3}$/.test(t.currency) && (t.budget === null || amount(t.budget)) && amount(t.monthTotal) && amount(t.todayTotal);
}

async function look() {
  if (!keep.getItem(KEY)) return say("file", "not connected");
  say("file", "Looking…");
  const found = { "Folder found": false, "File found": false, "File readable": false, "Fields sound": false };
  const show = (...more) => say("file", ...Object.entries(found).map(([name, v]) => name + ": " + yes(v)), ...more);
  const list = async (q) => {
    const how = new URLSearchParams({ q: q + " and trashed=false", fields: "files(id)", orderBy: "modifiedTime desc", spaces: "drive" });
    return (await (await drive("files?" + how)).json()).files ?? [];
  };
  try {
    const folders = await list("name='Expenses' and mimeType='application/vnd.google-apps.folder'");
    found["Folder found"] = folders.length > 0;
    if (!folders.length) return show();
    const inside = folders.map((f) => "'" + f.id + "' in parents").join(" or ");
    const files = await list("name='current_month_summary.json' and (" + inside + ")");
    found["File found"] = files.length > 0;
    if (!files.length) return show();
    const text = await (await drive("files/" + encodeURIComponent(files[0].id) + "?alt=media")).text();
    found["File readable"] = true;
    found["Fields sound"] = sound(text);
    show();
  } catch (problem) {
    if (keep.getItem(KEY)) show(problem.message);
    else say("file", "not connected", problem.message);
  }
}

async function disconnect() {
  const key = keep.getItem(KEY);
  if (!key) return say("end", "not connected");
  const answer = await worker("/disconnect", { key });
  if (!answer.ok && !(answer.error === "unknown" && !justConnected())) {
    return say("end", "Still connected. " + (answer.error === "unknown" ? "The Worker does not know the new connection yet. Try again in a minute." : inWords(answer.error)));
  }
  forget();
  say("google", "Not connected.");
  say("end", "Disconnected.");
}

for (const [id, job] of Object.entries({ ask: askLeetcode, sign: signIn, look, leave: disconnect })) {
  $(id).addEventListener("click", async () => {
    $(id).disabled = true;
    try {
      await job();
    } finally {
      $(id).disabled = false;
    }
  });
}
// Also when the way back only changes what is after the #.
addEventListener("hashchange", comeBack);
comeBack();
`;

const page = (nonce) => `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Daily: test page</title>
<style nonce="${nonce}">body { font: 1rem/1.5 sans-serif; margin: 1rem; } button, input { font: inherit; min-height: 44px; } p { white-space: pre-line; }</style>
</head>
<body>
<main>
<h1>Daily: test page</h1>
<h2>LeetCode</h2>
<label>User name, may stay empty <input id="user" maxlength="60" autocapitalize="none" autocomplete="off" spellcheck="false"></label>
<button id="ask">Ask LeetCode</button>
<p id="leetcode" role="status"></p>
<h2>Google</h2>
<button id="sign">Sign in with Google</button>
<p id="google" role="status"></p>
<button id="look">Look for the totals file</button>
<p id="file" role="status"></p>
<button id="leave">Disconnect</button>
<p id="end" role="status"></p>
</main>
<script nonce="${nonce}">${SCRIPT}</script>
</body>
</html>
`;

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method !== "GET" || url.protocol !== "https:" || url.pathname !== "/try/") return daily.fetch(request, env);
    const nonce = [...crypto.getRandomValues(new Uint8Array(16))].map((b) => b.toString(16).padStart(2, "0")).join("");
    return new Response(page(nonce), {
      headers: {
        "Content-Type": "text/html; charset=utf-8",
        "Cache-Control": "no-store",
        "Referrer-Policy": "no-referrer",
        "X-Content-Type-Options": "nosniff",
        "Content-Security-Policy": `default-src 'none'; script-src 'nonce-${nonce}'; style-src 'nonce-${nonce}'; connect-src 'self' https://www.googleapis.com; base-uri 'none'; form-action 'none'; frame-ancestors 'none'`,
      },
    });
  },
};
