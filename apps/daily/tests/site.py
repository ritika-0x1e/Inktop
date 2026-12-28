"""Puts together what is published: the phone app, and from shared/ only what it needs. Nothing is translated or packed;
only the build settings, the version and the list of files with their checksums are filled in.
Build settings: see ../.env.example. They come from the environment, or from ../.env.
  python3 site.py build FOLDER    writes the site there
  python3 site.py serve [PORT]    shows it on this computer, under /Inktop/

Python has a module of its own named "site", so the tests load this file through common.py.
"""

import hashlib
import json
import os
import re
import socket
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import quote, urlsplit

DAILY = Path(__file__).resolve().parent.parent
SHARED = ["data.js", "rules.js", "layout.js", "view.js", "config.example.json", "symbols.json", "layout.json"]
PHONE = re.compile(r"((index|about|privacy|terms)\.html|(app|old|pages)\.css|sw\.js|manifest\.webmanifest|js/[a-z-]+\.js|icons/[a-z0-9-]+\.png|fonts/(Inter-(Regular|Bold)\.woff2|Inter-LICENSE\.txt|DMSerifDisplay-(Regular\.ttf|LICENSE\.txt)))")
PAGES = ["about.html", "privacy.html", "terms.html"]
SETTINGS = {"address": "DAILY_ADDRESS", "contact": "DAILY_CONTACT"}
TYPES = {
    ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".css": "text/css; charset=utf-8", ".json": "application/json",
    ".webmanifest": "application/manifest+json", ".png": "image/png", ".woff2": "font/woff2", ".ttf": "font/ttf", ".txt": "text/plain; charset=utf-8",
}

# Only for the tests and for looking at Daily on this computer. Never published.
TRY_OUT = {"address": "https://daily.test/Inktop/", "contact": "https://daily.test/contact?a=1&b=2"}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def read_env(text):
    values = {}
    for line in re.split(r"\r?\n", text):
        found = re.fullmatch(r"\s*([A-Z_]+)\s*=\s*(.*?)\s*", line)
        if found:
            values[found[1]] = re.sub(r"""^(["'])(.*)\1$""", r"\2", found[2])
    return values


def _address(text):
    """The parts of an https address without a name or password in it, or None."""
    try:
        url = urlsplit(text.strip())
        host, port = url.hostname, url.port
        if url.scheme != "https" or not host or "@" in url.netloc:
            return None
        host = host.encode("idna").decode()
    except ValueError:
        return None
    if not re.fullmatch(r"[a-z0-9_-]+(\.[a-z0-9_-]+)*\.?", host) or re.search(r"[\x00-\x1f\x7f\\]", text):
        return None
    if re.search(r"/\.\.?(/|$)", url.path):
        return None
    odd = lambda part, more: quote(part, safe="%/:@!$&()*+,;=~[]|?" + more)
    href = f"https://{host}" + (f":{port}" if port not in (None, 443) else "") + (odd(url.path, "'") or "/")
    href += ("?" + odd(url.query, "^`{}") if url.query else "") + ("#" + odd(url.fragment, "'^{}#") if url.fragment else "")
    return host, href


def check_settings(values):
    """What the public pages need, or an error that says what is missing. Everyone who opens the site can read these."""
    settings = {}
    for name, variable in SETTINGS.items():
        value = values.get(variable)
        if not value:
            raise ValueError(f"The build setting {variable} is missing. See apps/daily/.env.example.")
        found = _address(value)
        if not found:
            raise ValueError(f"{variable} must be an address that starts with https://")
        host, href = found
        if re.search(r"(^|\.)example(\.(com|org|net))?$", host):
            raise ValueError(f"{variable} is still the one of the example. Set your own.")
        settings[name] = href
    if not re.fullmatch(r"[^?#]*/", settings["address"]):
        raise ValueError("DAILY_ADDRESS must end with /")
    return settings


def own_settings():
    file = DAILY / ".env"
    values = read_env(file.read_text("utf-8-sig")) if file.exists() else {}
    values.update({v: os.environ[v] for v in SETTINGS.values() if os.environ.get(v)})
    return check_settings(values)


def _fill(files, name, old, new):
    text = files[name].decode()
    if text.count(old) != 1:
        raise ValueError(f"{name} must hold this exactly once: {old}")
    files[name] = text.replace(old, new).encode()


def make_site(edit=None, settings=None):
    """Version, and name and bytes of every published file. `edit` lets the tests make another version."""
    settings = settings or TRY_OUT
    files = {}
    phone = DAILY / "phone"
    for file in sorted(phone.rglob("*")):
        if not file.is_file():
            continue
        name = file.relative_to(phone).as_posix()
        if not PHONE.fullmatch(name):
            raise ValueError(f"phone/{name} is not on the list of files to publish")
        files[name] = file.read_bytes()
    for name in SHARED:
        files["shared/" + name] = (DAILY / "shared" / name).read_bytes()

    def value(found):
        if found[1] not in settings:
            raise ValueError(f"{name}: there is no build setting {found[1]}")
        return re.sub(r"""[&<>"']""", lambda c: f"&#{ord(c[0])};", settings[found[1]])

    for name in PAGES:
        files[name] = re.sub(r"\{\{(\w+)\}\}", value, files[name].decode()).encode()
    if edit:
        edit(files)
    names = sorted(files)
    version = sha("\n".join(n + sha(files[n]) for n in names).encode())[:10]
    _fill(files, "index.html", 'name="daily-version" content="dev"', f'name="daily-version" content="{version}"')
    checksums = {n: sha(files[n]) for n in names if n != "sw.js"}
    _fill(files, "sw.js", 'const VERSION = "dev";', f'const VERSION = "{version}";')
    _fill(files, "sw.js", "const FILES = {};", f"const FILES = {json.dumps(checksums, indent=2)};")
    return version, files


class Server(ThreadingHTTPServer):
    """`site()` is asked at every request, so a test can publish another version meanwhile."""

    daemon_threads = True
    block_on_close = False

    def __init__(self, site, port=0, prefix="/Inktop/"):
        self.site, self.prefix = site, prefix
        self.open, self.lock = set(), threading.Lock()
        super().__init__(("127.0.0.1", port), Handler)
        self.url = f"http://127.0.0.1:{self.server_address[1]}{prefix}"

    def start(self):
        threading.Thread(target=self.serve_forever, kwargs={"poll_interval": 0.02}, daemon=True).start()
        return self

    def process_request(self, request, client_address):
        with self.lock:
            self.open.add(request)
        super().process_request(request, client_address)

    def shutdown_request(self, request):
        with self.lock:
            self.open.discard(request)
        super().shutdown_request(request)

    def handle_error(self, request, client_address):
        # A browser that hangs up early is nothing to report.
        if not isinstance(sys.exc_info()[1], ConnectionError):
            super().handle_error(request, client_address)

    def stop(self):
        """Gone at once, with the connections a browser keeps open."""
        self.shutdown()
        self.server_close()
        with self.lock:
            for request in self.open:
                try:
                    request.shutdown(socket.SHUT_RDWR)
                except OSError:
                    pass


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path, prefix = urlsplit(self.path).path, self.server.prefix
        files = self.server.site()
        name = (path[len(prefix):] or "index.html") if path.startswith(prefix) else None
        body = files.get(name) if files else None
        self.send_response(200 if body else 404 if files else 503)
        if body:
            self.send_header("Content-Type", TYPES[Path(name).suffix])
            self.send_header("Cache-Control", "max-age=600")
        self.send_header("Content-Length", str(len(body or b"")))
        self.end_headers()
        if body and self.command == "GET":
            self.wfile.write(body)

    do_HEAD = do_GET

    def log_message(self, *args):
        pass


def main(args):
    what, where = (args + [None, None])[:2]
    if what == "build" and where:
        folder = Path(where)
        if folder.exists() and any(folder.iterdir()):
            raise ValueError(f"{where} is not empty")
        version, files = make_site(settings=own_settings())
        for name, body in files.items():
            (folder / name).parent.mkdir(parents=True, exist_ok=True)
            (folder / name).write_bytes(body)
        print(f"Version {version}: {len(files)} files in {where}")
    elif what == "serve":
        settings = None
        try:
            settings = own_settings()
        except ValueError as error:
            print(f"{error} Until then the public pages show invented addresses.", flush=True)
        server = Server(lambda: make_site(settings=settings)[1], int(where or 8321))
        print(f"Daily is at {server.url}", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
    else:
        print("python3 site.py build FOLDER | python3 site.py serve [PORT]")
        return 1
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except (ValueError, OSError) as problem:
        sys.exit(f"Error: {problem}")
