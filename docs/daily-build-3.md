# Daily, build 3: Google sign-in, Drive, LeetCode and expenses on the phone

For the builder, in a new session that knows nothing of the earlier ones. Asked for by the owner on 2027-01-02; details by the planning chat.

**Two parts with a stop between them.** Part A answers three questions with a small test Worker and builds the sign-in. Part B builds the pages on top of it.
After Part A: **stop and report.** Part B starts only when the owner says so, because the answers can change it.

**Publishing** (owner, 2027-01-02): yes, but only after the planning chat has checked this build. Then the owner starts the workflow by hand. Until then everything is tried without publishing: Part A on a page of the test Worker,
Part B on the laptop's own address.

## Read first, in this order
1. `CLAUDE.md`. Its "current step" is the part that your prompt names.
2. This page.
3. [daily.md](daily.md): "Daily", "Data", "Signing in", "Privacy and terms" with the points below it, "Settings", "The expense app's file".
4. `apps/daily/shared/README.md`, `apps/daily/README.md`, `apps/daily/BUILD-LOG.md` (the newest part).
5. For Part B also [apps/daily/design/README.md](../apps/daily/design/README.md) and `look.html` beside it.

As a model for the sign-in, the owner's expense app has `worker/index.js` and `js/drive.js`, in the folder `expense-track` beside this repository. Read them, change nothing there.
It is the owner's own code. Take over the way it works, not its weak points: those are named below.

## Rules
- Work only in `apps/daily/`, without its `kindle/` and `design/`, and in `.github/workflows/daily-phone.yml`. Another session may work in the same folder on the Kindle's side: its files are not yours.
- **You never deploy, publish or sign in.** No `wrangler`, no `npx`, no downloads, nothing in the Google or Cloudflare console. The owner does all of that, with the commands from the tables below.
- Git only for reading. No commit, stage, stash, checkout or branch. Do not change `docs/`; what is wrong there goes into the log under "For the docs".
- Tests use stand-ins only: no real account, no real file, no request to Google, Cloudflare or LeetCode from a test. All names, numbers and questions in tests are invented.
- Do not read `apps/daily/.env`, and never repeat a value from it.
- Log in `apps/daily/BUILD-LOG.md`, in a new part "Build 3". Do not run `tests/run-all.sh`.
- Python for tools and tests, not Node. Worker code is plain JavaScript without packages, so its tests run in the headless Chrome that the other tests use, with a stand-in for the store and for `fetch`.

**Never in the chat, the repository, a log or a picture:** the client secret, the store's key, device keys, tokens, the code after the `#`, the account's address, account ids, real notes, real totals.
The Worker's address is not secret, because the published app shows it, but it stays out of the repository too: it is a setting.

## The Worker
In `apps/daily/worker/`: `index.js`, and the settings as `wrangler.example.toml` and `wrangler.try.example.toml`. The owner's own `wrangler.toml` and `wrangler.try.toml`, `.wrangler/` and `.dev.vars` are ignored by git (`apps/daily/.gitignore`).

| Name | Kind | What |
| --- | --- | --- |
| `STORE` | KV | The connections, and for a few minutes the one-time codes |
| `APP_URL` | variable | Where Daily is, ending in `/`. The only place the Worker sends anyone back to, and the only origin it answers. `https` only; `http://127.0.0.1:8321/Inktop/` is accepted only when `LOCAL_TEST = "yes"` stands in the settings too, which only the test Worker's file has |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | secret | From the Google console |
| `STORE_KEY` | secret | 32 random bytes. Encrypts Google's long-lived token in the store, and protects `state` |

| Route | What it does |
| --- | --- |
| `GET /auth/start?challenge=…` | Sends the browser to Google |
| `GET /auth/callback` | Google comes back here. Ends at `APP_URL#daily-code=…`, or `#daily-error=…` with one of a few fixed words |
| `POST /auth/finish` `{code, verifier}` | Gives the lasting device key, once |
| `POST /token` `{key}` | Gives a Google token for an hour |
| `POST /disconnect` `{key}` | Deletes the connection |
| `POST /leetcode` `{ask, user}` | Passes on one of the fixed questions, see [LeetCode](#leetcode) |

Everything else is 404. The Kindle's pairing is **not** in this build. Leave room for it: entries in the store begin with their kind (`phone:`, `code:`; later `kindle:`, `pair:`), a stored entry has
a version, and a connection is found by its key's hash, never by "the only one there is".

**Sign-in, better than the model:**
1. The phone makes a random `verifier` and keeps it in `localStorage`, not in `sessionStorage`: the way back can open in another window of the same browser. It sends only its SHA-256, the `challenge`.
2. `state` is a sealed text, made with `STORE_KEY`: the challenge, a random number and a time limit of 10 minutes. Nothing is written to the store for it, so calling `/auth/start` a thousand times costs no writes.
3. At `/auth/callback` the Worker checks `state` first, then swaps Google's code. Scope `https://www.googleapis.com/auth/drive.file` only, `access_type=offline`, `prompt=consent`, no `include_granted_scopes`. If the
   permission was not ticked, it says so.
4. Google's long-lived token is encrypted (AES-GCM, a new random IV each time) and kept under `code:` with the challenge for 5 minutes. Only a random one-time code goes back after the `#`, never the key or a token.
5. The phone takes the code out of the address at once (`history.replaceState`) and sends it with the `verifier` to `/auth/finish`. Only if the verifier fits does the Worker make the device key, 32 random bytes, store
   the connection under `phone:` and the key's SHA-256, and delete the code. Somebody else's link therefore cannot put a foreign account on the phone.
   The store can take a minute to know something everywhere, so the phone tries `/auth/finish` a few times before it says that it failed.

**Keeping and ending:**
- A connection that is not used ends after 6 months: the entry has a time limit, and `/token` writes it anew at most once in 30 days.
- **Disconnect deletes our entry and never calls Google's `revoke`.** That would also end the expense app's sign-in, because both belong to one Google project.
- If Google says that the permission is gone (`invalid_grant`), the entry is deleted and the phone says "Connect Google Drive again". Nothing on the phone is lost.

**Limits.** Cloudflare's free plan, read in its documentation on 2027-01-02: 100,000 requests a day, 10 ms of processor time for each, and for KV 1,000 writes and 100,000 reads a day.
- Writes happen only after Google has said yes: 3 for a sign-in (code, connection, deleting the code), then one in 30 days.
- Requests have a largest size (4 KB) and exact shapes for every field; anything else is refused before the store is read.
- `/token`, `/disconnect`, `/auth/finish` and `/leetcode` answer only to the origin of `APP_URL`. That keeps other web pages away, not programs.
- Look in Cloudflare's documentation whether its rate limiting works on the free plan. If so: 20 calls a minute for each address. If not, say so in the report; the day's limits are then the only brake.

**Nothing is logged.** In the settings file `[observability] enabled = false`, no `console.log`, and errors to the phone are fixed words without details from Google. Answers carry `Cache-Control: no-store`.

## Part A: three questions
1. Does LeetCode answer a Cloudflare Worker?
2. Does the sign-in work, with the owner's Google project?
3. Can Daily open the file that the expense app made, with `drive.file`?

**A second Worker, only for this test:** `inktop-daily-try`, from `worker/try.js`, which takes in `index.js` unchanged and adds one page, `/try/`. Its `APP_URL` is that page's own address. So **nothing has to be
published for Part A**, and the sign-in is the real one. It has its own store. Part B tries the real app with it, and then it is deleted.

The page `/try/` has three buttons, plain words, no design:
- **Ask LeetCode:** today's question and, for a user name typed there, the solved counts and the calendar. It shows for each only: answered or refused, the HTTP status, the number of bytes, and the question's number.
- **Sign in with Google:** the whole way above, then "Connected" and whether Drive tells the account's address (`about.get`): only "yes" or "no", not the address.
- **Look for the totals file:** the folder `Expenses`, in it `current_month_summary.json`. It shows: folder found, file found, file readable, fields sound (yes or no each), and never a number from it. It reads
  only, and makes nothing in Drive.
- **Disconnect**, and after it a second press of "Look for the totals file" must say "not connected".

It has a strict Content-Security-Policy, and shows texts from outside as text only.

**If LeetCode refuses the Worker:** the phone keeps the account page and says that LeetCode cannot be reached from here; the Kindle, which asks directly, shows it later and passes it on in `kindle.txt`.
**If the file cannot be opened:** the owner picks it once with Google's own file picker, which gives Daily the permission for that one file; it needs an API key and Google's script on the page, so ask before building it.

Tests for Part A, with stand-ins: a whole sign-in; a wrong, old, changed or used `state`; a wrong verifier; a code used twice; the permission not ticked; Google refusing; a foreign origin; too large and broken requests; the
token in the store is not readable and a changed entry is refused; Disconnect calls nothing at Google; the count of writes for one sign-in and for 1,000 calls of `/auth/start`; no answer holds a secret.

### What the owner does for Part A
Write the real commands into the report after checking their spelling in Cloudflare's documentation. All run in `apps/daily/worker`.

| | Step | Command or place |
| --- | --- | --- |
| 1 | Is the laptop signed in to Cloudflare? If not, sign in | `npx wrangler whoami`, then `npx wrangler login` |
| 2 | Own settings file | `cp wrangler.try.example.toml wrangler.try.toml` |
| 3 | The store. Put the printed id into `wrangler.try.toml` | `npx wrangler kv namespace create STORE -c wrangler.try.toml` |
| 4 | Deploy, and note the address it prints | `npx wrangler deploy -c wrangler.try.toml` |
| 5 | Put that address, with `/try/` at the end, as `APP_URL` into `wrangler.try.toml`, and deploy again | `npx wrangler deploy -c wrangler.try.toml` |
| 6 | Open the address with `/try/` and press **Ask LeetCode** | On the phone. **If it is refused, tell the planning chat; the other steps still make sense** |
| 7 | Google console, the **same project as the expense app**: Audience says "In production" | Google Auth Platform, Audience |
| 8 | A new client, type **Web application**, name `Daily`. Redirect address: the Worker's address and `/auth/callback` | Google Auth Platform, Clients, Create client |
| 9 | The client's id, pasted when asked | `npx wrangler secret put GOOGLE_CLIENT_ID -c wrangler.try.toml` |
| 10 | The client's secret, pasted when asked | `npx wrangler secret put GOOGLE_CLIENT_SECRET -c wrangler.try.toml` |
| 11 | The store's key. Nobody sees it | `openssl rand -base64 32 \| npx wrangler secret put STORE_KEY -c wrangler.try.toml` |
| 12 | On the phone, `/try/` again: sign in with the **same Google account as in the expense app**, look for the file, disconnect | Report only what the page says |
| 13 | Is the expense app still connected? | Open it, back up once |

Do not delete the client in the Google console afterwards: Part B uses it.

**Report of Part A:** what was built, the tests, the table above with the final commands, what is not known. Then stop.

## Part B: the pages
Only after the owner's word. Order: settings and site, Drive sync, Sync and settings, LeetCode, expenses, Home, Widgets, public pages. Compare each page with the design before the next, light and dark, with
`tests/compare.py`, as in build 2. **What differs is listed, not explained away.**

**Settings.** A third build setting, `DAILY_WORKER`, in `.env.example`, `site.py` and the workflow. Missing: building stops with a message. The word `none`: a copy without connections, where Connect says so.
`site.py` writes the Worker's address and `https://www.googleapis.com` into `connect-src` of `index.html`, and nothing wider. The service worker leaves foreign addresses and the way back from Google alone.

### Drive
- The folder **Daily** in Drive, found by its saved id, then by its name, made if there is none. If it was deleted in Drive, it is made again and everything is uploaded.
- `phone.txt`: read, merged with the phone's entries by the rules in `shared/`, then written. So a second phone, or an old file, never loses anything. `kindle.txt` is read when there is one, and never written.
- A file with a higher version is not read, changed or overwritten; the page says so. Damaged lines are kept.
- `config.json`: the settings file that Backup can already make, written when a setting has changed. The entries in `phone.txt` are what counts; `config.json` is a copy and is not read back by itself.
- A copy each month, `copy-2027-01.txt`, the last 3. Only files of exactly such a name that Daily made are ever deleted.
- **When:** on opening, 5 s after the last change, on leaving if the browser allows it, on coming back online, and with **Sync everything**. One at a time, also over two open windows. A failure is tried again after 30 s, then at the next of these moments.
  Writing never waits for the network, and something that arrives must not replace the text or the cursor of a note that is being written.
- The first connection puts both sides together and asks nothing. If the phone was connected to **another** account before, it asks first whether this phone's entries go to the new one.
- The account's address comes from Drive, stays on the phone, and is not in a backup. Neither is the device key.
- **Sign out** ends the connection in the Worker. The data stays on the phone and in Drive; the question says so. Without a network the key is deleted on the phone all the same, and the page says that the Worker still has it.
- **Delete everything** (daily.md, point 5), which asks first: the folder Daily in Drive, the connection, the data on the phone, in this order, and it stops with a plain message where something fails. **Only this phone** is the other choice.
  No screen shows it. Proposed: a quiet link below the last card on 22, like "Remove this account" on 08.

### LeetCode
- Two kinds of questions, fixed in the Worker, nothing else is passed on: the question of the day in full, and for a user name the solved counts, the streak and the calendar. Only public data, never a password or a cookie.
- The Worker stores nothing of it, neither the name nor the question. The phone keeps the last answer, also offline, outside the synced entries: LeetCode's text never goes to Drive.
- Pictures in a question: a further fixed route, only from LeetCode's own address for pictures, only pictures, 1 MB at most. They are kept with the text, and shown in grey.
- The text is HTML from outside. It is read into a detached document and built anew from the tags that daily.md names, without any attribute except a checked picture. Never `innerHTML` into the page.
- Asked when Daily opens and the kept answer is from another day (the question changes at 00:00 UTC), and with **Check now**. Not more often than once a minute.
- For some accounts LeetCode refuses the calendar: then there is no streak, and the card shows the solved count with its name. A failure keeps the last answer and shows its age.
- 07 and 08 as drawn, with the rules in daily.md, "The question in full". Similar questions and hints only when there are any.

### Expenses
- From Drive directly, with the rules in daily.md, "The expense app's file". Found by folder and name; the newest one if there are several. **Only read, never written.**
- Defaults: folder `Expenses`, file `current_month_summary.json`, where the design shows `totals.txt`. Changing them on 21 is a setting, so it syncs: new ids `expenses-folder` and `expenses-file`, written into `shared/README.md` with samples.
- **The budget is not shown.** Last entry: the file's change time.
- 09 and 21 as drawn. Without a connection or a file: "Not connected", "No totals yet", never 0.

### The other pages
- **Sync and settings (10):** each service with its own time and its health. Working: the last try was good. Old: the last good one is from before yesterday. Failed: with the reason in plain words. The **Kindle** row says "Not paired" and that
  it comes with a later build; **New code** and 23 are not in this build. 11 stays a draft.
- **Home (01):** as drawn, but without the weather and Currently reading, which come from a Kindle.
- **Widgets (20):** the columns are called **Enable tile** and **Use on lock screen** (owner, 2027-01-02). The second switch shows only while the tile is enabled, and its setting is kept. This differs from the drawing on purpose.
- **About, privacy, terms:** say what now works, with a new date. The privacy promise stays as it is. Remove "This version cannot connect to them yet" and "These buttons do not exist yet" only where it is true. Do not say as a fact that Daily
  reads the expense app's file if Part A showed otherwise. The expense app and its policy are not touched.

Tests for Part B, with stand-ins for Drive, the Worker and LeetCode: two phones and a `kindle.txt` in every order give the same result; offline and back; the network lost in the middle of each step; the folder deleted; two folders of one
name; a newer version; another account; signing out without a network; HTML with scripts, event attributes, foreign pictures and unknown tags; a totals file that is missing, broken, of yesterday and of last month; neither key, address nor
LeetCode text in a backup, in `config.json` or in `phone.txt`. All 172 older tests still pass.

### What the owner does for Part B
**First on the laptop, not published.** The test Worker of Part A now answers the real app on the laptop.

| | Step | Command or place |
| --- | --- | --- |
| 1 | In `wrangler.try.toml`: `APP_URL = "http://127.0.0.1:8321/Inktop/"` and `LOCAL_TEST = "yes"`. Then deploy. The client at Google stays as it is, because Google comes back to the Worker | `npx wrangler deploy -c wrangler.try.toml` |
| 2 | The test Worker's address as `DAILY_WORKER` in `apps/daily/.env` | |
| 3 | Start the app with the own settings, and open it in the laptop's Chrome at exactly `http://127.0.0.1:8321/Inktop/`, not `localhost` | `python3 apps/daily/tests/site.py serve --own`, to be built; `serve` alone keeps the made-up settings |
| 4 | Connect, write a note, look for the folder Daily in Drive, LeetCode, expenses, sign out | Report only what the pages say |
| 5 | **Stop.** The planning chat checks the build and the report | |

**After the check, the real one.**

| | Step | Command or place |
| --- | --- | --- |
| 6 | Own settings file, with Daily's published address as `APP_URL` | `cp wrangler.example.toml wrangler.toml` |
| 7 | Its store, the id into `wrangler.toml` | `npx wrangler kv namespace create STORE` |
| 8 | Deploy, note the address | `npx wrangler deploy` |
| 9 | The client `Daily` at Google: this Worker's address and `/auth/callback` as a second redirect address | Google Auth Platform, Clients |
| 10 | The three secrets as in Part A, with a **new** store key | `npx wrangler secret put …` without `-c` |
| 11 | The real Worker's address as `DAILY_WORKER`: in `apps/daily/.env`, and as a variable on GitHub beside `DAILY_ADDRESS` and `DAILY_CONTACT` | GitHub, Settings, Secrets and variables, Actions, **Variables** |
| 12 | Pages comes from "GitHub Actions" | GitHub, Settings, Pages |
| 13 | Commit, push, and start the workflow by hand. From now on anyone with the link can open the empty app | GitHub, Actions, "Daily phone app", Run workflow |
| 14 | On the phone: open Daily, Connect, write a note | |
| 15 | When all is well, remove the test Worker, its store, and its redirect address at Google | `npx wrangler delete -c wrangler.try.toml`, then `npx wrangler kv namespace delete --namespace-id …` |

## The report of each part
What was built, the test results, what differs from the design, what was never tried with a real account, what the owner does next with the exact commands, a list of the changed files and a commit message.
