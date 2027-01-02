// Daily's sign-in helper, a Cloudflare Worker. Notes, events and totals never pass through it.
//
//   GET  /auth/start?challenge=…    to Google's page
//   GET  /auth/callback             back from Google, on to APP_URL#daily-code=… or #daily-error=<one of a few words>
//   POST /auth/finish {code, verifier}   -> {key}, once
//   POST /token       {key}              -> {access_token, expires_in}
//   POST /disconnect  {key}              -> {ok}. Never calls Google's revoke: that would also end other apps of the same project
//   POST /leetcode    {ask: "today"} or {ask: "user", user}   -> {status, bytes, data}
//
// Settings: STORE (KV), APP_URL, GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET, STORE_KEY, LIMIT (may be missing), and LOCAL_TEST for the test Worker only.
// In the store: "<kind>:<SHA-256 of the secret that opens it>" -> {v, box}. The kinds are "code" and "phone"; a Kindle's will be others.
// Nothing is logged, and errors are fixed words.

const SCOPE = "https://www.googleapis.com/auth/drive.file";
const LOCAL = "http://127.0.0.1:8321/Inktop/";
const LARGEST = 4096;
const LARGEST_ANSWER = 1 << 20;
const DAY = 86400;
const STATE_LASTS = 600;
const CODE_LASTS = 300;
const PHONE_LASTS = 183 * DAY;
const RENEW_AFTER = 30 * DAY;
const HEX = /^[0-9a-f]{64}$/;
const USER = /^[A-Za-z0-9_-]{1,60}$/;

const QUESTIONS = {
  today: `query questionOfToday {
    activeDailyCodingChallengeQuestion {
      date
      question {
        questionFrontendId title titleSlug difficulty acRate isPaidOnly content hints stats likes dislikes similarQuestions
        topicTags { name slug }
      }
    }
  }`,
  user: `query userSolved($username: String!) {
    allQuestionsCount { difficulty count }
    matchedUser(username: $username) {
      username
      submitStatsGlobal { acSubmissionNum { difficulty count } }
      userCalendar { streak totalActiveDays submissionCalendar }
    }
  }`,
};

// An answer that is one of our fixed words.
class Refusal extends Error {
  constructor(word, status) {
    super(word);
    this.word = word;
    this.status = status;
  }
}

const utf8 = new TextEncoder();
const now = () => Math.floor(Date.now() / 1000);
const hex = (bytes) => [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
const random = () => hex(crypto.getRandomValues(new Uint8Array(32)));
const sha = async (text) => hex(await crypto.subtle.digest("SHA-256", utf8.encode(text)));
const toText = (bytes) => btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const toBytes = (text) => Uint8Array.from(atob(text.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));

function setting(env, name) {
  const value = typeof env[name] === "string" ? env[name].trim() : "";
  if (!value) throw new Refusal("setup", 500);
  return value;
}

function appAddress(env) {
  const text = setting(env, "APP_URL");
  if (text === LOCAL && env.LOCAL_TEST === "yes") return new URL(text);
  let url = null;
  try {
    url = new URL(text);
  } catch {
    // Said below.
  }
  if (!url || url.protocol !== "https:" || url.username || url.password || !text.endsWith("/") || /[?#]/.test(text)) throw new Refusal("setup", 500);
  return url;
}

// ---------- Sealed texts: AES-GCM, bound to the place they are for ----------

// States and stored tokens have keys of their own: anyone can have any number of states made.
async function sealKey(env, use) {
  let raw = null;
  try {
    raw = toBytes(setting(env, "STORE_KEY"));
  } catch {
    // Said below.
  }
  if (raw?.length !== 32) throw new Refusal("setup", 500);
  const base = await crypto.subtle.importKey("raw", raw, "HKDF", false, ["deriveKey"]);
  const how = { name: "HKDF", hash: "SHA-256", salt: new Uint8Array(32), info: utf8.encode(`inktop-daily ${use}`) };
  return crypto.subtle.deriveKey(how, base, { name: "AES-GCM", length: 256 }, false, ["encrypt", "decrypt"]);
}

async function seal(env, use, place, value) {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const key = await sealKey(env, use);
  const box = await crypto.subtle.encrypt({ name: "AES-GCM", iv, additionalData: utf8.encode(place) }, key, utf8.encode(JSON.stringify(value)));
  return toText(new Uint8Array([...iv, ...new Uint8Array(box)]));
}

// null for anything that was not sealed here, for this place.
async function unseal(env, use, place, text) {
  const key = await sealKey(env, use);
  try {
    const bytes = toBytes(text);
    const plain = await crypto.subtle.decrypt({ name: "AES-GCM", iv: bytes.slice(0, 12), additionalData: utf8.encode(place) }, key, bytes.slice(12));
    return JSON.parse(new TextDecoder().decode(plain));
  } catch {
    return null;
  }
}

// ---------- The store ----------

async function put(env, place, value, expirationTtl) {
  const text = JSON.stringify({ v: 1, box: await seal(env, "store", place, value) });
  try {
    await env.STORE.put(place, text, { expirationTtl });
  } catch {
    throw new Refusal("store", 503);
  }
}

async function read(env, place) {
  let text;
  try {
    text = await env.STORE.get(place);
  } catch {
    throw new Refusal("store", 503);
  }
  return text;
}

async function open(env, place) {
  const text = await read(env, place);
  if (text === null) throw new Refusal("unknown", 401);
  let entry = null;
  try {
    entry = JSON.parse(text);
  } catch {
    // Said below.
  }
  const value = entry?.v === 1 && typeof entry.box === "string" ? await unseal(env, "store", place, entry.box) : null;
  if (!value) throw new Refusal("unreadable", 401);
  return value;
}

// ---------- Requests ----------

// The body as text, or null when it is larger. The length that the sender names is not trusted.
async function readText(body, largest) {
  if (!body) return { text: "", bytes: 0 };
  const reader = body.getReader();
  const decoder = new TextDecoder("utf-8", { fatal: true });
  let text = "";
  let bytes = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) return { text: text + decoder.decode(), bytes };
    bytes += value.length;
    if (bytes > largest) {
      reader.cancel().catch(() => {});
      return null;
    }
    text += decoder.decode(value, { stream: true });
  }
}

// Exactly these fields, each of exactly its form.
function fits(value, shape) {
  if (!value || typeof value !== "object" || Array.isArray(value)) return false;
  const names = Object.keys(shape);
  return Object.keys(value).length === names.length && names.every((n) => Object.hasOwn(value, n) && typeof value[n] === "string" && shape[n].test(value[n]));
}

async function fields(request, ...shapes) {
  let read = null;
  try {
    read = await readText(request.body, LARGEST);
  } catch {
    throw new Refusal("request", 400);
  }
  if (!read) throw new Refusal("size", 413);
  let value = null;
  try {
    value = JSON.parse(read.text);
  } catch {
    // Said below.
  }
  if (!shapes.some((shape) => fits(value, shape))) throw new Refusal("request", 400);
  return value;
}

async function askGoogle(env, more) {
  const body = new URLSearchParams({ client_id: setting(env, "GOOGLE_CLIENT_ID"), client_secret: setting(env, "GOOGLE_CLIENT_SECRET"), ...more });
  try {
    const answer = await fetch("https://oauth2.googleapis.com/token", { method: "POST", body, redirect: "manual", signal: AbortSignal.timeout(10000) });
    const value = await answer.json();
    return { ok: answer.ok, value: value && typeof value === "object" ? value : {} };
  } catch {
    return { ok: false, value: {} };
  }
}

// ---------- The routes ----------

const comeBack = (url) => `${url.origin}/auth/callback`;

async function start(url, env) {
  const given = [...url.searchParams];
  if (given.length !== 1 || given[0][0] !== "challenge" || !HEX.test(given[0][1])) throw new Refusal("request", 400);
  setting(env, "GOOGLE_CLIENT_SECRET");
  const state = await seal(env, "state", "state", { challenge: given[0][1], random: random(), until: now() + STATE_LASTS });
  const q = new URLSearchParams({
    client_id: setting(env, "GOOGLE_CLIENT_ID"), redirect_uri: comeBack(url), response_type: "code", scope: SCOPE, access_type: "offline", prompt: "consent", state,
  });
  return `https://accounts.google.com/o/oauth2/v2/auth?${q}`;
}

// Gives the one-time code. A state is not marked as used: that would cost a write, and Google's code works only once anyway.
async function callback(url, env) {
  const state = await unseal(env, "state", "state", url.searchParams.get("state") ?? "");
  if (!state || state.until < now()) throw new Refusal("expired", 400);
  if (url.searchParams.has("error")) throw new Refusal(url.searchParams.get("error") === "access_denied" ? "refused" : "google", 400);
  const code = url.searchParams.get("code");
  if (!code) throw new Refusal("google", 400);
  const { ok, value } = await askGoogle(env, { grant_type: "authorization_code", code, redirect_uri: comeBack(url) });
  if (!ok) throw new Refusal("google", 502);
  if (!String(value.scope ?? "").split(" ").includes(SCOPE)) throw new Refusal("not-ticked", 400);
  if (typeof value.refresh_token !== "string" || !value.refresh_token) throw new Refusal("google", 502);
  const once = random();
  await put(env, `code:${await sha(once)}`, { challenge: state.challenge, token: value.refresh_token, until: now() + CODE_LASTS }, CODE_LASTS);
  return once;
}

async function finish(request, env) {
  const { code, verifier } = await fields(request, { code: HEX, verifier: HEX });
  const place = `code:${await sha(code)}`;
  const entry = await open(env, place);
  if (entry.until < now()) throw new Refusal("unknown", 401);
  if (await sha(verifier) !== entry.challenge) throw new Refusal("verifier", 403);
  const key = random();
  await put(env, `phone:${await sha(key)}`, { token: entry.token, renewed: now() }, PHONE_LASTS);
  // If this fails, the code ends by itself, and without the verifier it opens nothing.
  await env.STORE.delete(place).catch(() => {});
  return { key };
}

async function token(request, env) {
  const { key } = await fields(request, { key: HEX });
  const place = `phone:${await sha(key)}`;
  const entry = await open(env, place);
  const { ok, value } = await askGoogle(env, { grant_type: "refresh_token", refresh_token: entry.token });
  if (value.error === "invalid_grant") {
    await env.STORE.delete(place).catch(() => {});
    throw new Refusal("revoked", 401);
  }
  if (!ok || typeof value.access_token !== "string" || !Number.isFinite(value.expires_in)) throw new Refusal("google", 502);
  // Not worth failing for: the next call tries again.
  if (now() - entry.renewed > RENEW_AFTER) await put(env, place, { ...entry, renewed: now() }, PHONE_LASTS).catch(() => {});
  return { access_token: value.access_token, expires_in: value.expires_in };
}

async function disconnect(request, env) {
  const { key } = await fields(request, { key: HEX });
  const place = `phone:${await sha(key)}`;
  // Made-up keys must not use up the day's deletions.
  if (await read(env, place) === null) throw new Refusal("unknown", 401);
  try {
    await env.STORE.delete(place);
  } catch {
    throw new Refusal("store", 503);
  }
  return { ok: true };
}

// The status and size go back even when LeetCode refuses; its own words do not.
async function leetcode(request) {
  const { ask, user } = await fields(request, { ask: /^today$/ }, { ask: /^user$/, user: USER });
  const no = (status, bytes) => ({ error: "leetcode", status, bytes });
  let status = 0;
  try {
    const answer = await fetch("https://leetcode.com/graphql/", {
      method: "POST", redirect: "manual", signal: AbortSignal.timeout(10000),
      headers: { "Content-Type": "application/json", "User-Agent": "Daily" },
      body: JSON.stringify({ query: QUESTIONS[ask], variables: ask === "user" ? { username: user } : {} }),
    });
    status = answer.status;
    const read = await readText(answer.body, LARGEST_ANSWER);
    if (!read) return no(status, LARGEST_ANSWER);
    let data = null;
    try {
      data = JSON.parse(read.text)?.data;
    } catch {
      // A page instead of an answer.
    }
    return answer.ok && data && typeof data === "object" ? { status, bytes: read.bytes, data } : no(status, read.bytes);
  } catch {
    return no(status, 0);
  }
}

const GETS = { "/auth/start": start, "/auth/callback": callback };
const POSTS = { "/auth/finish": finish, "/token": token, "/disconnect": disconnect, "/leetcode": leetcode };

const QUIET = { "Cache-Control": "no-store", "Referrer-Policy": "no-referrer", "X-Content-Type-Options": "nosniff" };
const redirect = (to) => new Response(null, { status: 302, headers: { ...QUIET, Location: to } });

async function tooMany(request, env) {
  if (!env.LIMIT) return false;
  try {
    return !(await env.LIMIT.limit({ key: request.headers.get("CF-Connecting-IP") ?? "none" })).success;
  } catch {
    return false;
  }
}

async function answerGet(url, request, env) {
  let app = null;
  try {
    app = appAddress(env).href;
    if (await tooMany(request, env)) throw new Refusal("busy", 429);
    const made = await GETS[url.pathname](url, env);
    return redirect(url.pathname === "/auth/start" ? made : `${app}#daily-code=${made}`);
  } catch (error) {
    const word = error instanceof Refusal ? error.word : "worker";
    return app ? redirect(`${app}#daily-error=${word}`) : new Response(word, { status: 500, headers: { ...QUIET, "Content-Type": "text/plain" } });
  }
}

async function answerPost(url, request, env) {
  const headers = { ...QUIET, Vary: "Origin" };
  const json = (value, status) => new Response(JSON.stringify(value), { status, headers: { ...headers, "Content-Type": "application/json" } });
  try {
    const { origin } = appAddress(env);
    if (request.headers.get("Origin") !== origin) throw new Refusal("origin", 403);
    headers["Access-Control-Allow-Origin"] = origin;
    if (request.method === "OPTIONS") {
      const more = { "Access-Control-Allow-Methods": "POST", "Access-Control-Allow-Headers": "Content-Type", "Access-Control-Max-Age": "7200" };
      return new Response(null, { status: 204, headers: { ...headers, ...more } });
    }
    if (await tooMany(request, env)) throw new Refusal("busy", 429);
    const value = await POSTS[url.pathname](request, env);
    return json(value, value.error ? 502 : 200);
  } catch (error) {
    return error instanceof Refusal ? json({ error: error.word }, error.status) : json({ error: "worker" }, 500);
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.protocol === "https:" && request.url.length <= LARGEST) {
      if (request.method === "GET" && Object.hasOwn(GETS, url.pathname)) return answerGet(url, request, env);
      if (["POST", "OPTIONS"].includes(request.method) && Object.hasOwn(POSTS, url.pathname)) return answerPost(url, request, env);
    }
    return new Response("Not found", { status: 404, headers: { ...QUIET, "Content-Type": "text/plain" } });
  },
};
