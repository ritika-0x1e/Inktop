"""Tests the dashboard's picture and its preview on the laptop, with made-up KOReader files. See fake_kindle.py.

Usage: INKTOP_TEST_LUAJIT=/path/to/luajit python3 tests/test-dashboard.py [part] [folder for pictures]
"""
import calendar, json, random
from fake_kindle import *
import fake_kindle as fk

KO = US + "/koreader"
OUT = T + "/out.pgm"


def lua(code, *words):                          # runs a few lines with the dashboard's data.lua; the result comes back as text
    write(T + "/try.lua", 'package.path = "%s/dashboard/?.lua"\nlocal data = require("data")\n' % IK + code)
    r = subprocess.run([LUA, T + "/try.lua", *words], capture_output=True, text=True, errors="replace", timeout=30)
    return r.stdout if r.returncode == 0 else "ERROR " + r.stderr


def program():                                  # the files as app.sh would copy them
    to = T + "/copy"
    shutil.rmtree(to, ignore_errors=True)
    for f in ("ui", "lib", "dashboard"):
        shutil.copytree(IK + "/" + f, to, dirs_exist_ok=True)
    shutil.copy(LUA, to + "/luajit")
    return to


def draw(*more, **env):
    to = program()
    for a in ("icons", "fonts"): shutil.copytree(IK + "/" + a, to + "/" + a, dirs_exist_ok=True)
    r = subprocess.run([to + "/luajit", to + "/draw-dashboard.lua", OUT, *more], capture_output=True, text=True, timeout=30, env=dict(os.environ, **env))
    if r.stderr:
        print("     " + r.stderr.strip())
    return r.stdout.splitlines() if r.returncode == 0 else ["failed"]


def book(name, percent, time=100, extra="", props='["title"] = "The \\"Long\\" Book",\n["authors"] = "Ann One\\\nBo Two",', folder=None):
    write(US + "/documents/" + name, "x")
    stem, ending = name.rsplit(".", 1)
    write((folder or US + "/documents") + "/" + stem + ".sdr/metadata." + ending + ".lua",
          '-- /mnt/us/documents/%s\nreturn {\n    ["annotations"] = {},\n    ["doc_pages"] = 320,\n    ["doc_props"] = {\n%s\n    },\n    ["percent_finished"] = %s,\n%s}\n' % (name, props, percent, extra))
    return '    {\n        ["file"] = "%s/documents/%s",\n        ["time"] = %d,\n    },\n' % (US, name, time)


def history(*entries):
    write(KO + "/history.lua", "-- %s/history.lua\nreturn {\n%s}\n" % (KO, "".join(entries)))


def part_data():
    wrong = []
    for year in (2024, 2025, 2026, 2027, 2100):
        for month in range(1, 13):
            for first, python_first in ((1, 6), (2, 0)):
                out = lua("for _, w in ipairs(data.weeks(%d, %d, %d)) do print(table.concat(w, ' ')) end" % (year, month, first))
                if [list(map(int, l.split())) for l in out.splitlines()] != calendar.Calendar(python_first).monthdayscalendar(year, month):
                    wrong.append((year, month, first))
    ok("120 months are the same as Python's %s" % wrong, not wrong)
    shown = "local t, why = data.parse(io.open(arg[1], 'rb'):read('*a')); if not t then print('refused') return end\n"
    def parse(text, code):
        write(T + "/in.lua", text)
        return lua(shown + code, T + "/in.lua").strip()
    ok("texts with every sign", parse('return { ["a"] = "x\\"y\\\\z\\\nline\\0009\\195\\164" }', "io.write((t.a:gsub('.', function(c) return c:byte() .. ' ' end)))") == "120 34 121 92 122 10 108 105 110 101 0 57 195 164")
    ok("numbers, names, lists, comments", parse("-- c\nreturn { 5, -1.5e-3, a = true, [\"b\"] = { [7] = false }, 'last'; } -- end\n", "print(t[1], t[2], t.a, t.b[7], t[3])") == "5\t-0.0015\ttrue\tfalse\tlast")
    proof = T + "/proof"
    for bad in ('os.execute("touch %s") return {}' % proof, 'return { os.execute("touch %s") }' % proof, 'return { a = function() end }', 'return { a = 1 + 1 }', 'return { a = "x" .. "y" }',
                "return { a = [[x]] }", "return { a = ", 'return { a = "x', "return " + "{" * 100000, "return 5", "return {} return {}", "return { [nil] = 1 }", "return { a = 1 b = 2 }", "", "return {} --[[ x ]]"):
        ok("refused: " + bad[:40].replace("\n", " "), parse(bad, "print('taken')") == "refused")
    ok("and nothing of it was run", not os.path.exists(proof))
    random.seed(4)                              # damaged files must be refused or read, never crash or hang
    good = 'return { ["a"] = { "x\\"\\\\", 1, 2.5 }, ["b"] = true, ["c"] = { ["d"] = "e\\065" } }'
    made = []
    for _ in range(3000):
        b = list(good)
        for _ in range(random.randint(1, 4)):
            b[random.randrange(len(b))] = random.choice('"\\{}[]=,;\n-1a.\0')
        made.append("".join(b))
    write(T + "/many", "\1".join(made))
    ok("3000 damaged files", lua("local n = 0; for s in io.open(arg[1], 'rb'):read('*a'):gmatch('[^\\1]+') do data.parse(s); n = n + 1 end; print(n)", T + "/many").strip() == "3000")
    write(T + "/large", 'return {' + ('["n"] = { ["text"] = "' + "word " * 40 + '", ["page"] = 5 },') * 12000 + "}")
    started = time.time(); size = os.path.getsize(T + "/large")
    ok("a large file: %.1f MB in %.2f s" % (size / 1e6, time.time() - started), lua("print(data.parse(io.open(arg[1]):read('*a')) and 'read')", T + "/large").strip() == "read" and time.time() - started < 4)


def part_picture():
    a = book("one.epub", 0.456, 200); history(a)
    before = {p: os.stat(p).st_mtime_ns for p in (KO + "/history.lua", US + "/documents/one.sdr/metadata.epub.lua")}
    now = time.localtime(); said = draw(); then = time.localtime()
    from PIL import Image
    im = Image.open(OUT); im.load()
    if fk.PICTURES: im.save(fk.PICTURES + "/dashboard-full.png")
    ok("a grey picture as large as the screen", im.size == (1072, 1448) and im.mode == "L")
    greys = im.histogram(); ok("a white page with black text and grey edges", greys[255] > 1072 * 1448 * 0.8 and greys[0] > 5000 and sum(greys[40:215]) > 1000)
    ok("nothing touches the edges", all(im.crop(c).getextrema() == (255, 255) for c in ((0, 0, 56, 1448), (1016, 0, 1072, 1448), (0, 0, 1072, 100), (0, 1392, 1072, 1448))))
    ok("the two cards are centred", im.crop((0, 396, 1072, 1392)).point(lambda v: 255 - v).getbbox() == (56, 0, 1016, 996))
    ok("time and date", said[0] in (time.strftime("%H:%M", now), time.strftime("%H:%M", then)) and said[1] == time.strftime("%A, ", now) + str(now.tm_mday) + time.strftime(" %b", now))
    ok("the month and its days", time.strftime("%B %Y", now) in said and "Mon" in said and said.index("Mon") < said.index("Sun") and said.count(str(now.tm_mday)) == 1)
    ok("today is marked", said[said.index("today:") + 1] == str(now.tm_mday))
    ok("the book: title, author, how far", all(w in said for w in ("Reading now", 'The "Long" Book', "Ann One, Bo Two", "46% of 320 pages")))
    ok("KOReader's files are as before", all(os.stat(p).st_mtime_ns == t for p, t in before.items()) and sorted(os.listdir(US + "/documents/one.sdr")) == ["metadata.epub.lua"])
    draw(T + "/small.pgm", "0.5"); ok("and a small one", Image.open(T + "/small.pgm").size == (536, 724))
    write(IK + "/settings.conf", "week_starts=sunday\n"); ok("a week can start on Sunday", (lambda s: s.index("Sun") < s.index("Mon"))(draw())); os.remove(IK + "/settings.conf")

    def reading(): said = draw(); return said[said.index("Reading now") + 1:said.index(time.strftime("%B %Y"))] if "Reading now" in said else said if said == ["failed"] else None
    plain = '["title"] = "%s",'
    b = book("two.pdf", 0, 300, props=plain % "Newest"); history(a, b); ok("the newest counts, whatever the order", reading() == ["Newest", "0% of 320 pages"])
    b = book("two.pdf", 1, 300, '["summary"] = { ["status"] = "complete" },\n', plain % "Newest"); ok("a finished book does not", reading()[0] == 'The "Long" Book')
    os.remove(US + "/documents/one.epub"); ok("nor a deleted one; no book, no widget", reading() is None)
    if fk.PICTURES: Image.open(OUT).save(fk.PICTURES + "/dashboard-no-book.png")
    write(US + "/documents/two.sdr/metadata.pdf.lua", 'os.execute("touch %s/proof") return { ["percent_finished"] = 0.5 }' % T); ok("a file with a program in it is left out and not run", reading() is None and not os.path.exists(T + "/proof"))
    c = book("no title.epub", 0.999, 400, props=""); history(c); ok("without a title the file's name", reading() == ["no title", "100% of 320 pages"])
    c = book("far.epub", "7.5", 400, props=plain % ("Very long " * 30)); history(c); ok("a long title and a strange number", reading()[-1] == "100% of 320 pages")
    if fk.PICTURES: Image.open(OUT).save(fk.PICTURES + "/dashboard-long.png")
    c = book("odd.epub", 0.5, 400, props='["title"] = 5, ["authors"] = {},'); history(c); ok("titles that are not text", reading() == ["odd", "50% of 320 pages"])
    write(US + "/documents/else.epub", "x"); book("else.epub", 0.25, props=plain % "Elsewhere", folder=KO + "/docsettings" + US + "/documents"); shutil.rmtree(US + "/documents/else.sdr", ignore_errors=True)
    history('{ ["file"] = "%s/documents/else.epub", ["time"] = 1 },' % US); ok("notes in KOReader's own folder", reading() == ["Elsewhere", "25% of 320 pages"])
    for what, text in (("no history", None), ("a broken one", "return {"), ("a strange one", 'return { 5, { ["file"] = 7 }, { ["file"] = "relative" }, ["x"] = "y" }')):
        os.path.exists(KO + "/history.lua") and os.remove(KO + "/history.lua")
        if text: write(KO + "/history.lua", text)
        ok(what + ": no widget", reading() is None)
    history(book("one.epub", 0.5)); write(T + "/root/proc/mounts", ""); ok("nothing is read while a computer has the drive", reading() is None)
    out = subprocess.run([T + "/copy/luajit", T + "/copy/draw-dashboard.lua", "/proc/none/x"], capture_output=True, text=True); ok("a place that cannot be written is an error", out.returncode == 1)


KEPT = TMP + "/inktop-weather"


def report(age=600, now="-12\u00b0"): write(KEPT, "weather-partly-cloudy.svg\tPartly cloudy\t%s\t-18\u00b0\t-7\u00b0\t%d\n" % (now, time.time() - age))


def paper(name, colour, spots=False):           # a wallpaper as lib/picture.lua makes it
    from PIL import Image, ImageDraw
    im = Image.new("L", (1072, 1448), colour)
    if spots: d = ImageDraw.Draw(im); [d.rectangle((x, y, x + 50, y + 50), fill=255 - colour) for x in range(0, 1072, 100) for y in range(0, 1448, 100)]
    im.save(T + "/" + name + ".pgm")
    return T + "/" + name + ".pgm"


def part_weather():                             # the clocks, the weather and the wallpaper
    from PIL import Image
    history(book("one.epub", 0.456)); said = lambda *a, **e: [l for l in draw(*a, **e) if l.startswith("weather")]
    write(IK + "/settings.conf", "latitude=52.5\nlongitude=13.4\n"); ok("nothing fetched yet: no weather", said() == [])
    report(); w = said(); ok("the weather with its time: %s" % w, len(w) == 1 and "Partly cloudy" in w[0] and "Updated " + time.strftime("%H:%M", time.localtime(time.time() - 600))[:4] in w[0])
    report(13 * 3600); ok("too old: left out", said() == []); report(-3600); ok("from the future: left out", said() == [])
    write(KEPT, "x\t\n"); ok("a damaged file: left out", said() == []); report(); write(IK + "/settings.conf", "clock_style=dots\n"); ok("without a place: left out", said() == [])
    plain = None; bad = []; black = paper("black", 20); white = paper("white", 240); mixed = paper("mixed", 30, True); n = 0
    def whole(im, back): return all(im.crop(c).point(lambda v: 255 if abs(v - back) > 2 else 0).getbbox() is None for c in ((0, 0, 40, 390), (1032, 0, 1072, 390), (0, 0, 1072, 90), (40, 350, 1032, 394), (0, 1394, 1072, 1448)))
    for style in ("bold", "dots", "dial", "classic"):
        write(IK + "/settings.conf", "latitude=52.5\nlongitude=13.4\nclock_style=%s\n" % style)
        for mode in ("Y8", "Y8INV"):
            write(T + "/prop.epdcMode", mode + "\n"); page = 0 if mode == "Y8INV" else 255          # the file holds what the eye sees: dark cards, the wallpaper as it is
            for at in ("00:00", "11:11", "12:00", "23:59"):
                out = draw(INKTOP_TEST_TIME="2026-09-30 " + at); im = Image.open(OUT); im.load(); n += 1
                clear = im.crop((519 + 40, 100, 600, 340)).getextrema() == (page, page)         # between the clock and the weather
                if at not in out or not any("Wednesday, 30 Sep" in l for l in out) or not whole(im, page) or not clear: bad.append((style, mode, at, clear))
            for name, path, back in (("black", black, 20), ("white", white, 240)):
                draw(T + "/small.pgm", "0.5", path, INKTOP_TEST_TIME="2026-09-30 23:59"); im = Image.open(OUT); im.load(); n += 1
                ink = im.crop((56, 105, 500, 340)).getextrema()               # the clock: white on black, black on white, in both modes
                if not whole(im, back) or im.getpixel((200, 230 + 200)) != page or ink != ((back, 255) if name == "black" else (0, back)): bad.append((style, mode, name, ink))
                if fk.PICTURES: im.save(fk.PICTURES + "/dashboard-%s-%s-%s.png" % (style, name, mode))
        write(T + "/prop.epdcMode", "Y8\n"); draw(T + "/small.pgm", "0.5", mixed, INKTOP_TEST_TIME="2026-09-30 23:59")
        if fk.PICTURES: Image.open(OUT).save(fk.PICTURES + "/dashboard-%s-mixed.png" % style)
    ok("%d pictures: four clocks, light and dark, four times, the longest date, two wallpapers %s" % (n, bad), not bad)
    write(T + "/prop.epdcMode", "Y8\n"); ok("a wallpaper that is gone leaves a plain page", "failed" not in draw(T + "/small.pgm", "0.5", "/none/x") and Image.open(OUT).getpixel((10, 10)) == 255)


def part_preview():
    from PIL import Image
    report(); os.makedirs(IK + "/wallpapers", exist_ok=True); Image.new("L", (1072, 1448), 60).save(IK + "/wallpapers/one.png"); write(IK + "/settings.conf", "wallpaper=one.png\nlatitude=52.5\nlongitude=13.4\n")
    history(book("one.epub", 0.456)); p = subprocess.Popen(["sh", IK + "/app.sh", "system"], stdin=subprocess.DEVNULL)
    ok("System offers it", wait(lambda: shows("Dashboard"), 6)); ks.shrink(); press("row|Dashboard", 0.8)
    ok("the preview opens", wait(lambda: shows("dashboard 1"), 8) and shows("head Dashboard")); ks.shrink(); time.sleep(1.5); im = fk.picture("dashboard-preview")
    x0, y0, x1, y1 = im.crop((0, BAR, 1072, 1448 - 110)).point(lambda v: 255 if v < 128 else 0).getbbox(); ok("the whole picture is on the page", y1 < 1448 - BAR - 110 and x1 < 1072)
    ok("and says that it is only a preview", shows("not on the lock screen")); press("Refresh", 0.8); ok("Refresh draws it again", wait(lambda: shows("dashboard 2"), 6))
    write(T + "/prop.epdcMode", "Y8INV\n"); event("winmgr", "nightModeStateChanged"); ok("dark mode draws it dark", wait(lambda: shows("dashboard 3"), 8)); time.sleep(1); im = ks.look(); ok("the cards turn black, the wallpaper stays as it is: %d" % im.getpixel((536, 330)), abs(im.getpixel((536, 330)) - 60) < 3 and im.getpixel((20, 700)) == 0 and im.crop((250, 560, 820, 700)).getextrema()[0] == 0); fk.PICTURES and im.save(fk.PICTURES + "/dashboard-preview-dark.png"); write(T + "/prop.epdcMode", "Y8\n"); event("winmgr", "nightModeStateChanged"); wait(lambda: shows("dashboard 4"), 8)
    ok("nothing was asked of the Kindle", not [l for l in read(T + "/set").splitlines() if "dashboard" in l.lower() or "powerd" in l or "blanket" in l])
    press("Close", 0.8); ok("Close goes back to System", wait(lambda: not processes("dashboard.lua"), 4) and p.poll() is None); p.kill()
    shutil.move(IK + "/dashboard/data.lua", T + "/data.lua"); q = subprocess.Popen(["sh", IK + "/app.sh", "dashboard"], stdin=subprocess.DEVNULL)
    shutil.rmtree(TMP + "/inktop-app-dashboard", ignore_errors=True)
    ok("a broken one says so", wait(lambda: shows("could not be drawn"), 8)); ks.shrink(); press("Close", 0.8); q.wait(4)


parts = {"data": part_data, "picture": part_picture, "weather": part_weather, "preview": part_preview}
if __name__ == "__main__":
    run_parts(parts)
