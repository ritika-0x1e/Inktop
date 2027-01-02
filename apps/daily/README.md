# Daily

A small app for notes, exercise and a calendar, part of [Inktop](../../README.md). It works in the phone's browser, can be installed, and works offline.
Google Drive, the Kindle, LeetCode and expense totals are planned. The sign-in helper for them is built and has only been tested with stand-ins; the app does not use it yet. The app is not published yet and was tested in a laptop's browser only.

- [About](phone/about.html)
- [Privacy](phone/privacy.html)
- [Terms](phone/terms.html)

These links show the pages' source. Once Daily is published they are `about.html`, `privacy.html` and `terms.html` under its address, and can be read without signing in.

## Look at it
Needs Python 3.10 or newer, no packages:

    python3 apps/daily/tests/site.py serve

Then open http://127.0.0.1:8321/Inktop/.

## Run your own copy
Copy [.env.example](.env.example) to `.env` and set your own address and contact link. Building stops with a message when one is missing:

    python3 apps/daily/tests/site.py build FOLDER

The public pages describe Daily as it is here. If you change what your copy stores or sends, change them and their date too.

## Folders
| Folder | What it holds |
| --- | --- |
| [phone](phone/) | The web app and the public pages |
| [shared](shared/README.md) | Data format, rules and samples |
| [worker](worker/) | The sign-in helper, a Cloudflare Worker, and `try.js`, a small test page for it. Copy an example settings file and set your own values; your copy is not in git |
| [kindle](kindle/README.md) | Nothing yet |
| [tests](tests/) | Building, tests and pictures, in Python. The tests also need an installed Chrome: `python3 apps/daily/tests/run.py`. `compare.py FOLDER` measures the app against the [design](design/README.md) |

What was built and tested is in the [build log](BUILD-LOG.md).
