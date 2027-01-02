#!/bin/sh
# Name: Lock Test
# Author: inktop
# DontUseFBInk
# Can our own picture stay on the lock screen, change while locked, and wake the Kindle? See "Lock screen test" in docs/daily-kindle.md.
# Never installed. To use it: copy this file to documents/ on the drive, and the three .ttf files of apps/daily/kindle/fonts/ and the four .png files of
# tests/kindle/lock-test/ to inktop/state/lock-test/. It needs Inktop. "Remove" on its page deletes those and its log; then delete this file.
# It changes no system file and starts nothing at power-on. Only way B, after a tap on "Run", switches a running part of Amazon's software off for a while.
. "${INKTOP_HOME:-/mnt/us/inktop}/lib/common.sh" || exit 1
T="$TMP/inktop-lock-test"; W="$TMP/inktop-lock-watch"; LOG="$TMP/inktop-lock-error.log"
# An earlier test that still runs ends first: it would take our files with it. So does a watcher that was left alone
old="$(cat "$W/test" 2>/dev/null)"
if [ -n "$old" ] && grep -q inktop-lock-test "/proc/${old%% *}/cmdline" 2>/dev/null; then
    kill "${old%% *}"; n=0
    while [ -f "$W/test" ] && [ "$n" -lt 10 ]; do sleep 1; n=$((n + 1)); done
    note "Lock Test" "It was still running, and was ended. Open it again."; exit 1
fi
old="$(cat "$W/pid" 2>/dev/null)"
[ -n "$old" ] && grep -q inktop-lock-watch "/proc/$old/cmdline" 2>/dev/null && kill "$old"
rm -rf "$W"; mkdir -p "$W" || exit 1
cp "$SRC/lib/common.sh" "$W/common.sh" || exit 1
# What the page, its watcher and this script all need. tool.sh <word> does one thing.
cat > "$W/tool.sh" <<'TOOL'
. "${INKTOP_TMP:-/tmp}/inktop-lock-watch/common.sh" || exit 1
T="$TMP/inktop-lock-test"; W="$TMP/inktop-lock-watch"; LINES="$TMP/inktop-lock-test.log"; MARK="$TMP/inktop-lock-mark"; KEPT="$SRC/state/lock-test.log"
say() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LINES"; }
flush() {  # from /tmp to the drive, only while no computer has it
    drive_taken && return 1
    mkdir -p "$SRC/state" || return 1
    for f in "$LINES.part" "$LINES"; do
        [ -s "$f" ] || continue
        [ "$f" = "$LINES" ] && { mv "$LINES" "$LINES.part" || return 1; }            # the page may add a line meanwhile
        cat "$LINES.part" >> "$KEPT" && rm -f "$LINES.part" || return 1
    done
}
load() {  # Amazon's lock screen again, if way B has switched it off. Without the mark nothing is touched
    for n in 1 2 3 4 5; do
        [ -f "$MARK" ] || return 0
        if lipc-set-prop com.lab126.blanket load screensaver; then rm -f "$MARK"; say "Amazon's lock screen: switched on again ($1)"; return 0; fi
        sleep 1
    done
    say "Amazon's lock screen: could NOT be switched on again ($1)"; return 1
}
unload() {
    kill -0 "$(cat "$W/pid" 2>/dev/null)" 2>/dev/null || { echo "The watcher does not run, so nothing was switched off."; return 1; }
    : > "$MARK" || { echo "No mark could be left in /tmp, so nothing was switched off."; return 1; }
    if lipc-set-prop com.lab126.blanket unload screensaver; then say "Amazon's lock screen: switched off"; echo done
    else say "Amazon's lock screen: it refused to be switched off"; load "after a refusal"; echo "The Kindle refused to switch off Amazon's lock screen."; fi
}
why_not() {  # says why the test must not run now, or nothing
    if drive_taken; then echo "A computer has the Kindle's drive. Eject it there, then try again."; return; fi
    m="$(pidof awesome)"; m="${m%% *}"
    [ -n "$m" ] && grep -q '^[0-9]* ([^)]*) T' "/proc/$m/stat" 2>/dev/null && { echo "KOReader or Verso runs. Close it, then try again."; return; }
    [ "$(sh "$SRC/connect.sh" status 2>/dev/null)" = on ] && echo "Remote is on. Turn it off, then try again."
}
start_of() { sed 's/.*) //' "/proc/$1/stat" 2>/dev/null | cut -d ' ' -f 20; }
case "$1" in flush) flush ;; load) load "$2" ;; unload) unload ;; why) why_not ;; esac
TOOL
# The watcher: a process of its own. It counts its own turns, which stand still while the Kindle sleeps, so a hang is only counted in time awake.
cat > "$W/watch.sh" <<'WATCH'
pid="$1"; start="$2"; set --
. "${INKTOP_TMP:-/tmp}/inktop-lock-watch/tool.sh"
LOOK="${INKTOP_LOCK_LOOK:-3}"; before=""; same=0
echo $$ > "$W/pid"
while sleep "$LOOK"; do
    if [ "$(start_of "$pid")" != "$start" ]; then why="the test was gone"; break; fi
    beat="$(cat "$W/beat" 2>/dev/null)"
    if [ "$beat" = "$before" ]; then same=$((same + 1)); else same=0; before="$beat"; fi
    if [ "$same" -ge 20 ]; then say "watcher: the test hangs and is ended"; kill -9 "$pid"; why="the test hung"; break; fi
done
sleep "$LOOK"                               # the test's own script does it first, if it is still there
n=0
until load "watcher: $why"; do n=$((n + 1)); [ "$n" -lt 100 ] || break; sleep "$LOOK"; done
flush
[ "$(cat "$W/pid" 2>/dev/null)" != $$ ] || rm -rf "$W" "$T"
WATCH
. "$W/tool.sh"
load "found at the start" || { note "Restart the Kindle" "Amazon's lock screen is still switched off from the last test, and could not be switched on. Hold the power button for about 40 seconds."; exit 1; }
refuse() { say "not run: $1"; flush; rm -rf "$W"; note "Lock Test did not run" "$1"; exit 1; }
tested_device || { rm -rf "$W"; note "Not tested here" "This Kindle or its firmware has not been tested with Inktop. Nothing was changed."; exit 1; }
why="$(why_not)"; [ -z "$why" ] || refuse "$why"
FILES="$SRC/state/lock-test"
for f in DMSerifDisplay-Regular.ttf Inter-Regular.ttf Inter-Bold.ttf battery-light.png battery-dark.png charging-light.png charging-dark.png; do
    [ -s "$FILES/$f" ] || refuse "The file $f is missing in inktop/state/lock-test on the drive."
done
copy_part "$T" && mkdir -p "$T/own" && cp "$FILES"/*.ttf "$FILES"/*.png "$T/own/" || { rm -rf "$T"; refuse "Its files could not be copied. Is /tmp full?"; }
cat > "$T/test.lua" <<'LUA'
local here = arg[0]:match("^(.*)/[^/]*$")
package.path = here .. "/?.lua"
local ui, kindle, list, clock = require("ui"), require("kindle"), require("list"), require("clock")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end
local ffi = require("ffi")
local px = ui.px
for _, d in ipairs({
    "void g_type_init(void);", "void *gdk_pixbuf_new_from_file(const char *, void **);", "int gdk_pixbuf_get_width(void *);", "int gdk_pixbuf_get_height(void *);",
    "int gdk_pixbuf_get_rowstride(void *);", "int gdk_pixbuf_get_n_channels(void *);", "unsigned char *gdk_pixbuf_get_pixels(void *);", "void g_object_unref(void *);",
    "void cairo_move_to(void *, double, double);", "void cairo_new_path(void *);", "void cairo_set_source_rgb(void *, double, double, double);", "void cairo_set_line_width(void *, double);",
    "void cairo_set_line_join(void *, int);", "void cairo_stroke_preserve(void *);", "void cairo_fill(void *);", "void *cairo_image_surface_create_for_data(unsigned char *, int, int, int, int);", "void cairo_set_operator(void *, int);", "void cairo_paint(void *);",
    "void cairo_set_source_rgba(void *, double, double, double, double);", "void cairo_rotate(void *, double);", "void cairo_translate(void *, double, double);", "void cairo_surface_destroy(void *);",
    "void cairo_surface_flush(void *);", "unsigned long crc32(unsigned long, const void *, unsigned int);", "unsigned long adler32(unsigned long, const void *, unsigned int);", "void gtk_window_set_title(void *, const char *);",
}) do pcall(ffi.cdef, d) end
local cairo, gtk, freetype = ffi.load("libcairo.so.2"), ffi.load("libgtk-x11-2.0.so.0"), ffi.load("libfreetype.so.6")
local zlib = ffi.load("libz.so.1")

-- Tests on a computer make a minute shorter, and say how long the Kindle slept
local MINUTE, SLEPT = tonumber(os.getenv("INKTOP_LOCK_MINUTE")) or 60, os.getenv("INKTOP_LOCK_SLEPT")
local WATCH = kindle.tmp .. "/inktop-lock-watch"
local LINES, KEPT = kindle.tmp .. "/inktop-lock-test.log", kindle.home .. "/state/lock-test.log"
local moment = ffi.new("inktop_time")
local function clock_of(id) ffi.C.clock_gettime(id, moment); return tonumber(moment.sec) + tonumber(moment.nsec) / 1e9 end
local function slept() return clock_of(7) - clock_of(1) + (SLEPT and tonumber(kindle.read(SLEPT) or "") or 0) end      -- 7 also counts sleep, 1 does not
local function now() return clock_of(1) + slept() end

-- The log: times, states, events, percentages and HTTP statuses. Nothing personal. To /tmp at once, and from there to the drive
local function say(text)
    local f = io.open(LINES, "a")
    if f then f:write(os.date("%Y-%m-%d %H:%M:%S "), (text:gsub("[^\32-\126]", "?")), "\n"); f:close() end
end
local flushing = false
local function flush()
    if flushing or kindle.drive_taken() then return end
    flushing = true
    if not kindle.start({ "sh", WATCH .. "/tool.sh", "flush" }, function() flushing = false end) then flushing = false end
end
local function tool(...) return (kindle.run({ "sh", WATCH .. "/tool.sh", ... }, 15000):match("^%s*(.-)%s*$")) end
local function battery() return kindle.prop("powerd", "battLevel") end
local function charging() return kindle.prop("powerd", "isCharging") end

-- Pictures. Each is a grey one in memory, one byte a pixel, as the eye should see it. LuaJIT is slow with 1.5 million pixels on a Kindle, so cairo and zlib do that work --------------
local WIDE, HIGH = ui.screen_size()
local beat = 0
local function alive() beat = beat + 1; local f = io.open(WATCH .. "/beat", "w"); if f then f:write(beat, "\n"); f:close() end end       -- the sign of life for the watcher
local function save(path, bytes) return kindle.write(path, string.format("P5\n%d %d\n255\n", WIDE, HIGH) .. ffi.string(bytes, WIDE * HIGH)) end
local base = {}                             -- the design's pictures, unpacked when first needed. The charging ones lie on their side: their top is at the right side of the Kindle
local function design(name)
    if base[name] then return base[name] end
    alive()
    local pixbuf, gobject = ffi.load("libgdk_pixbuf-2.0.so.0"), ffi.load("libgobject-2.0.so.0")
    gobject.g_type_init()
    local p = pixbuf.gdk_pixbuf_new_from_file(here .. "/own/" .. name .. ".png", nil)
    local land = name:find("charging", 1, true)
    if p == nil or pixbuf.gdk_pixbuf_get_width(p) ~= (land and HIGH or WIDE) or pixbuf.gdk_pixbuf_get_height(p) ~= (land and WIDE or HIGH) then say("the picture " .. name .. " cannot be used"); os.exit(3) end
    local line, step, from = pixbuf.gdk_pixbuf_get_rowstride(p), pixbuf.gdk_pixbuf_get_n_channels(p), pixbuf.gdk_pixbuf_get_pixels(p)
    local to = ffi.new("uint8_t[?]", WIDE * HIGH)
    for y = 0, HIGH - 1 do
        local at, along = land and (WIDE - 1) * line + y * step or y * line, land and -line or step
        for x = y * WIDE, y * WIDE + WIDE - 1 do to[x] = from[at]; at = at + along end
    end
    gobject.g_object_unref(p)
    base[name] = to
    return to
end
local function design_file(name)            -- the same as a file, for the page
    local file = here .. "/own/" .. name .. ".grey"
    if not kindle.exists(file) then save(file, design(name)) end
    return file
end
-- Draws into grey bytes. For cairo they are see-through values, and its operators put them there as they are. 1: as given. 4: turned round
local function on_grey(bytes, fn)
    local surface = cairo.cairo_image_surface_create_for_data(bytes, 2, WIDE, HIGH, WIDE)
    local cr = cairo.cairo_create(surface)
    fn(cr)
    cairo.cairo_destroy(cr); cairo.cairo_surface_flush(surface); cairo.cairo_surface_destroy(surface)
end
local function four(n) return string.char(bit.band(bit.rshift(n, 24), 255), bit.band(bit.rshift(n, 16), 255), bit.band(bit.rshift(n, 8), 255), bit.band(n, 255)) end
local function write_png(path, grey, turned)                -- for eips: 8 bits of grey, not compressed, it only lies in /tmp. In dark mode turned round, because the display does that again
    if turned then on_grey(grey, function(cr) cairo.cairo_set_operator(cr, 4); cairo.cairo_set_source_rgba(cr, 0, 0, 0, 1); cairo.cairo_paint(cr) end) end
    local size = (WIDE + 1) * HIGH
    local rows = ffi.new("uint8_t[?]", size)                 -- each row begins with a 0: no filter
    for y = 0, HIGH - 1 do ffi.copy(rows + y * (WIDE + 1) + 1, grey + y * WIDE, WIDE) end
    local out = { "\120\1" }
    for at = 0, size - 1, 65535 do
        local n = math.min(65535, size - at)
        out[#out + 1] = string.char(at + n == size and 1 or 0, n % 256, math.floor(n / 256), 255 - n % 256, 255 - math.floor(n / 256)) .. ffi.string(rows + at, n)
    end
    out[#out + 1] = four(tonumber(zlib.adler32(1, rows, size)))
    local function chunk(kind, data) local all = kind .. data; return four(#data) .. all .. four(tonumber(zlib.crc32(0, all, #all))) end
    return kindle.write(path, "\137PNG\r\n\26\n" .. chunk("IHDR", four(WIDE) .. four(HIGH) .. "\8\0\0\0\0") .. chunk("IDAT", table.concat(out)) .. chunk("IEND", ""))
end

-- The fonts, from our own folder and not installed in the system
local library, faces = ffi.new("void *[1]"), {}
local function face(name)
    if faces[name] == nil then
        if library[0] == nil then freetype.FT_Init_FreeType(library) end
        local f = ffi.new("inktop_face *[1]")
        faces[name] = freetype.FT_New_Face(library[0], here .. "/own/" .. name .. ".ttf", 0, f) == 0 and cairo.cairo_ft_font_face_create_for_ft_face(f[0], 0) or false
        say("font " .. name .. ": " .. (faces[name] and "loaded" or "NOT loaded"))
    end
    return faces[name]
end
local extents = ffi.new("inktop_extents")
local function write_text(cr, o)            -- o: font, size, x (where: left, right or centre), base, spacing, grey, edge
    if not face(o.font) then return end
    cairo.cairo_set_font_face(cr, face(o.font)); cairo.cairo_set_font_size(cr, o.size)
    local parts, width = {}, 0
    for c in (o.spacing and o.text or o.text .. "\0"):gmatch(o.spacing and "." or "[^%z]+") do
        cairo.cairo_text_extents(cr, c, extents)
        parts[#parts + 1] = { c, width }; width = width + extents.x_advance + (o.spacing or 0)
    end
    local x = o.where == "right" and o.x - width or o.where == "centre" and o.x - width / 2 or o.x
    cairo.cairo_new_path(cr)
    for _, p in ipairs(parts) do cairo.cairo_move_to(cr, x + p[2], o.base); cairo.cairo_text_path(cr, p[1]) end
    if o.edge then
        cairo.cairo_set_source_rgba(cr, 0, 0, 0, o.edge); cairo.cairo_set_line_join(cr, 1); cairo.cairo_set_line_width(cr, 6); cairo.cairo_stroke_preserve(cr)
    end
    if o.grey then cairo.cairo_set_source_rgba(cr, 0, 0, 0, o.grey) end
    cairo.cairo_fill(cr)
end
-- The dashboard, with a number and a time where the design has "Last synced"; and the clock on its side. Places and sizes are the design's. Both return grey bytes
local function copy_of(name) local to = ffi.new("uint8_t[?]", WIDE * HIGH); ffi.copy(to, design(name), WIDE * HIGH); return to end
local function dashboard(text)
    local dark = ui.inverted
    local to = copy_of(dark and "battery-dark" or "battery-light")
    on_grey(to, function(cr)
        cairo.cairo_set_operator(cr, 1)
        write_text(cr, { font = "Inter-Regular", text = text, size = 28, x = 1016, where = "right", base = 1396, grey = dark and 238 / 255 or 17 / 255 })
    end)
    return to
end
local function big_clock()
    local dark, t = ui.inverted, clock.now()
    local to = copy_of(dark and "charging-dark" or "charging-light")
    on_grey(to, function(cr)
        cairo.cairo_set_operator(cr, 1)
        cairo.cairo_translate(cr, WIDE, 0); cairo.cairo_rotate(cr, math.pi / 2)
        write_text(cr, { font = "Inter-Bold", text = string.format("%d:%02d", t.hour, t.min), size = 380, spacing = -12, x = HIGH / 2, where = "centre", base = 412, grey = dark and 1 or 0, edge = dark and 0 or 1 })
    end)
    return to
end

-- The page ---------------------------------------------------------------------------------------------------------------------------------------------------
local PARTS = {
    { id = "look", name = "Look", time = "2 min", next = "Look at greys, stripes and letters. Do it in light and in dark mode: change the mode in Amazon's quick settings." },
    { id = "charger", name = "Charger", time = "1 min", next = "Have the cable ready. For one minute, plug the charger in and out." },
    { id = "network", name = "Network", time = "1 min", next = "Turn Wi-Fi on first. It asks two sites whether they answer." },
    { id = "lock", name = "Lock", time = "12 min", locked = true, next = "Unplug the cable. Lock, look at the number on the picture, tap it, wait 10 minutes, look again, unlock." },
    { id = "home", name = "Lock from the home", time = "2 min", locked = true, next = "This page goes away. Lock from the home, unlock, and look at what is left over. The page comes back 20 seconds later." },
    { id = "clock", name = "Charging clock", time = "18 min", locked = true, next = "With a wall charger, not a computer. Lock, plug in, watch for 15 minutes, unplug, look, unlock." },
    { id = "wake", name = "Timed wake", time = "2 h 10 min", locked = true, hourly = true, next = "Unplug the cable. Lock and leave it for 2 hours and 10 minutes. The picture should change each hour." },
    { id = "night", name = "Night with timed wake", time = "a night", locked = true, hourly = true, next = "Unplugged, in the evening. Lock and leave it until the morning." },
    { id = "still", name = "Night without", time = "a night", locked = true, still = true, next = "Another night, same Wi-Fi setting, about the same charge. Lock and leave it until the morning." },
}
local LEFT = { "Yes", "No", "Not looked" }
local QUESTIONS = {
    look = { { "Are all 16 greys different?", LEFT }, { "Are the stripes clean?", LEFT }, { "Do both lines of text look right?", LEFT } },
    lock = { { "What was on the lock screen in the end?", { "Our picture", "Amazon's", "Something else" }, sure = "Our picture" },
        { "Did it stay for 10 minutes?", LEFT, sure = "Yes" }, { "Which number was on it?", { "1", "2", "3", "4", "Not looked" }, only = "A" },
        { "Did a tap on the locked screen do anything?", { "No", "Yes", "Not tried" } }, { "Were black and white the right way round?", LEFT },
        { "After unlocking: was this page back, with nothing left over?", { "Yes", "No" } } },
    home = { { "After unlocking: was the home back, with nothing left over?", LEFT } },
    clock = { { "Did the clock come after plugging in?", LEFT }, { "Did its time change each minute?", LEFT }, { "How was the flashing in the first 10 minutes?", { "None", "Fine", "Too much" } },
        { "And after that, with a full update each minute?", { "None", "Fine", "Too much" } }, { "Did leftovers of old numbers stay in the first 10 minutes?", LEFT }, { "Did the other picture come after unplugging?", LEFT } },
    wake = { { "Did the picture show a time that was less than about an hour old?", LEFT } },
}
QUESTIONS.night = QUESTIONS.wake
local view, way, message, session = "passcode", "A", nil, nil
local asked, question = nil, 0              -- the questions after a part
local seen = {}                             -- what the parts Charger and Network have found
local finished, a_failed = {}, false        -- kept in the log, so the next start knows them
for line in ((kindle.read(KEPT) or "") .. (kindle.read(LINES .. ".part") or "") .. (kindle.read(LINES) or "")):gmatch("[^\n]+") do
    local id, by = line:match("^%S+ %S+ finished: (%l+) (%u)$")
    if id then finished[id .. by] = true end
    if line:find("way A does not keep the picture", 1, true) then a_failed = true end
end
local function done(p) return finished[p.id .. (p.locked and way or "A")] end
local function next_part()
    if way == "A" and a_failed then return nil end
    for _, p in ipairs(PARTS) do if not done(p) and (way == "A" or p.locked) then return p end end
end
local BARS, ALONE = "L:A_N:application_PC:T_ID:org.inktop.locktest", "L:A_N:application_PC:N_ID:org.inktop.locktest"         -- with and without Amazon's status bar
local win = ui.page()
win.name, win.buffered, win.flat = BARS, true, true
local function show(name) view = name; win:change() end
local function finish_part(p) finished[p.id .. (p.locked and way or "A")] = true; say("finished: " .. p.id .. " " .. (p.locked and way or "A")); flush() end
local function ask_after(p)
    asked, question = { part = p }, 0
    for _, q in ipairs(QUESTIONS[p.id] or {}) do if not q.only or q.only == way then asked[#asked + 1] = q end end
    if asked[1] then question = 1; show("question") else finish_part(p); show("list") end
end

-- While locked -------------------------------------------------------------------------------------------------------------------------------------------------
local locked, charge_known, charge_asked = false, nil, 0
local function paint(file, full, what)      -- way A: Amazon's own program puts it on the glass, over whatever is there. Way B: our window shows it
    local s, asked_at = session, now()
    s.painted = s.painted + 1
    local number = s.painted
    if s.way == "A" then
        local argv = full and { "eips", "-f", "-g", file .. ".png" } or { "eips", "-g", file .. ".png" }
        if not kindle.start(argv, function(code) say(string.format("painted %d, %s%s: eips ended with %d after %.1f s", number, what, full and ", full" or "", code, now() - asked_at)) end) then
            say("painted " .. number .. ", " .. what .. ": eips did not start") end
    else
        ui.forget_picture(file); s.picture, s.turn = file, number
        win:change()
        if s.hidden then win:raise() end
        ui.after(300, function() say(string.format("painted %d, %s%s: in our window, %d x %d", number, what, full and ", full" or "", win.width or 0, win.height or 0)); if full then ui.full_refresh() end end)
    end
end
local function make(name, draw, ...)        -- a picture ready to paint
    alive()
    local file, started = here .. "/own/now-" .. name, now()
    local grey = draw(...)
    if not (way == "B" and save(file, grey) or way == "A" and write_png(file .. ".png", grey, ui.inverted)) then say("the picture " .. name .. " could not be made") end
    return file, now() - started
end
local function prepare()                    -- before locking, so that it is quick then
    for n = 1, way == "A" and 4 or 1 do make("start" .. n, dashboard, "Picture " .. n) end
end
local function prepare_next()
    local s = session
    s.count = s.painted + 1
    s.next = make("hour", dashboard, "Picture " .. s.count .. ", " .. os.date("%H:%M", os.time() + math.max(0, math.floor(s.due - now()))))
end
local function paint_dashboard(why) paint(make("dashboard", dashboard, "Picture " .. session.painted + 1 .. ", " .. os.date("%H:%M")), true, "dashboard, " .. why) end
local function paint_clock(full)
    local s = session
    s.minute = clock.now().min; s.minutes = (s.minutes or 0) + 1
    local file, took = make("clock", big_clock)
    paint(file, full or s.minutes > 10, string.format("clock, minute %d, made in %.1f s", s.minutes, took))
end
local function begin()
    local s = session
    s.begun, s.slept = now(), slept()
    for n, after in ipairs(s.way == "A" and { 0, 1, 3, 10 } or { 0 }) do
        local function one() if session == s and locked and not s.clock_shows then paint(here .. "/own/now-start" .. n, true, "dashboard, after " .. after .. " s") end end
        if after == 0 then one() else ui.after(after * 1000, one) end
    end
    say(string.format("locked: %s, way %s, battery %s, charging %s, dark mode %s", s.part.id, s.way, s.battery, charging(), tostring(ui.inverted)))
    if s.part.hourly then
        s.due = s.begun + 60 * MINUTE
        ui.after(12000, function() if session == s and s.due and not s.next then prepare_next() end end)
    end
end
local function clean_up(s, why)             -- way B only: the window as it was, and Amazon's lock screen again
    if s.way ~= "B" then return end
    tool("load", why)
    if kindle.exists(kindle.tmp .. "/inktop-lock-mark") then message = "Amazon's lock screen could not be switched on again. Tap Close, then restart the Kindle: hold power for about 40 seconds." end
    s.picture = nil
    if win.widget and not ui.ended then gtk.gtk_window_set_title(win.widget, BARS); if s.hidden then win:hide() else win:raise() end end
end
local function unlocked()
    local s = session
    local minutes = (now() - s.begun) / 60
    say(string.format("unlocked: %s, way %s, after %.1f min, of it asleep %.1f min, battery %s to %s, woke %d times, timer accepted %d times, painted %d times",
        s.part.id, s.way, minutes, math.floor(math.max(0, slept() - s.slept) / 6) / 10, s.battery, battery(), s.woke, s.accepted, s.painted))
    clean_up(s, "after unlocking")
    session, view = nil, "list"
    local function after() if message then finish_part(s.part); show("list") else ask_after(s.part) end end
    if s.part.id == "home" then
        ui.after(200, function() local good, why = ui.full_refresh(); say("full refresh: " .. (good or why)) end)
        ui.after(20000 * MINUTE / 60, function() win:raise(); after() end)
    else
        after()
        ui.after(200, function() local good, why = ui.full_refresh(); say("full refresh: " .. (good or why)) end)
    end
    flush()
end
local function stop_session(why)
    local s = session
    if not s then return end
    session, view = nil, "list"
    say("stopped: " .. s.part.id .. ", " .. why); clean_up(s, why)
    if s.hidden then win:raise() end
    if not ui.ended then message = message or "Nothing was locked. " .. why .. "."; show("list") end
end
local function start_session(p)
    message = "Getting ready"; show("list")
    ui.after(50, function()
        ui.inverted = kindle.dark(ui.inverted)
        local began = now()
        prepare()
        if p.id == "clock" then design(ui.inverted and "charging-dark" or "charging-light") end
        say(string.format("pictures ready after %.1f s", now() - began))
        if way == "B" then
            local answer = tool("unload")
            if answer ~= "done" then message = answer ~= "" and answer or "It did not answer, so this part did not run."; tool("load", "after no answer"); return show("list") end
        end
        message = nil
        session = { part = p, way = way, painted = 0, woke = 0, accepted = 0, armed = now(), battery = battery() }
        say("ready: " .. p.id .. ", way " .. way)
        if way == "B" then gtk.gtk_window_set_title(win.widget, ALONE); win:raise() end
        show("armed")
        if p.id == "home" then
            local s = session
            ui.after(4000, function()
                if session ~= s or s.begun then return end
                s.hidden = true; win:hide()
                if kindle.exists(kindle.home .. "/home/home.sh") then kindle.start({ "sh", kindle.home .. "/home/home.sh", "open" }) end
            end)
        end
    end)
end

-- Every second while awake: the sign of life, sleep that has passed, the clock's minute, the hour, the log
local known_sleep, turns = slept(), 0
local function tick()
    alive(); turns = turns + 1
    local s, total = session, slept()
    if total - known_sleep > 2 then
        if s and s.begun then s.woke = s.woke + 1 end
        if not (s and s.part.still) then say(string.format("woke, after %d s of sleep%s", total - known_sleep, s and s.timer and (now() >= s.timer - 5 and ", at the time that was asked" or ", before the time that was asked") or "")) end
        if s then s.timer = nil end
    end
    known_sleep = total
    if s and not s.begun and now() - s.armed > 5 * 60 then stop_session("The Kindle was not locked for 5 minutes"); s = nil end
    if s and s.begun and locked and s.part.id == "clock" then
        if charge_known == nil or now() - charge_asked >= 5 then
            charge_asked = now()
            local c = charging()
            if c ~= "" and c ~= charge_known then charge_known = c; say("charging while locked: " .. c) end
        end
        if charge_known and charge_known ~= "0" then
            if not s.clock_shows then s.clock_shows = true; paint_clock(true)
            elseif clock.now().min ~= s.minute then paint_clock() end
        elseif s.clock_shows then s.clock_shows = false; paint_dashboard("unplugged") end
    end
    if s and s.begun and locked and s.due and now() >= s.due then
        if not s.next then prepare_next() end
        s.hours = (s.hours or 0) + 1
        paint(s.next, true, "hour " .. s.hours)
        s.due, s.next = now() + 60 * MINUTE, nil
        ui.after(3000, function() if session == s and not s.next then prepare_next() end end)
    end
    if turns % 15 == 0 and not (s and s.part.still) then if (kindle.read(LINES, 1) or "") ~= "" or kindle.exists(LINES .. ".part") then flush() end end
end
local function keep_ticking() tick(); ui.after(1000, keep_ticking) end

local lock_turn = 0
local function power(line)                  -- what powerd tells
    if line:find("goingToScreenSaver", 1, true) then
        lock_turn = lock_turn + 1; locked = true
        if session and not session.begun then begin() elseif session then say("locked again") end
    elseif line:find("outOfScreenSaver", 1, true) then
        lock_turn = lock_turn + 1
        local mine = lock_turn
        ui.after(500, function() if mine == lock_turn then locked = false; if session and session.begun then unlocked() end end end)
    elseif line:find("readyToSuspend", 1, true) and session and session.due and locked then
        local s, seconds = session, math.max(30, math.ceil(session.due - now()))
        s.timer = now() + seconds
        say("timer: asked for " .. seconds .. " s")
        if not kindle.start({ "lipc-set-prop", "-i", "com.lab126.powerd", "rtcWakeup", seconds }, function(code)
            if code == 0 then s.accepted = s.accepted + 1 end
            say("timer: " .. (code == 0 and "accepted" or "refused, " .. code))
        end) then say("timer: could not be asked") end
    end
end

-- Parts that are not locked ------------------------------------------------------------------------------------------------------------------------------------
local function charger(p)
    seen = { title = "Charger", "Plug the charger in and out now.", events = 0, charger = true }
    say("charger: one minute begins, charging " .. charging()); show("watch")
    local mine, last, left = seen, nil, 12
    local function look()
        if seen ~= mine or view ~= "watch" then return end
        local c = charging()
        if c ~= last then last = c; say("isCharging: " .. (c == "" and "no answer" or c)); seen[#seen + 1] = "isCharging says " .. (c == "" and "nothing" or c) end
        left = left - 1
        seen[1] = left > 0 and "Plug the charger in and out now. " .. left * 5 .. " seconds left." or "The minute is over. " .. seen.events .. " messages came from the Kindle."
        if left <= 0 then seen.charger, seen.over = false, true; say("charger: the minute is over, " .. seen.events .. " events"); finish_part(p) end
        win:change()
        if left > 0 then ui.after(5000 * MINUTE / 60, look) end
    end
    look()
end
local SITES = {
    { name = "www.googleapis.com", "https://www.googleapis.com/" },
    { name = "leetcode.com", "https://leetcode.com/graphql", "-H", "Content-Type: application/json", "-d", '{"query":"query { activeDailyCodingChallengeQuestion { date } }"}', must = '"activeDailyCodingChallengeQuestion":{"date":"' },
}
local function network(p)
    seen = { title = "Network", "Asking two sites. This takes up to 40 seconds." }
    show("watch")
    local mine, left = seen, #SITES
    for n, site in ipairs(SITES) do
        local out = here .. "/own/answer" .. n
        local argv = { "sh", "-c", 'out="$1"; shift; exec curl -q -s --proto =https --max-time 20 --max-filesize 1000000 -o "$out" -w "%{http_code}" "$@" > "$out.status"', "sh", out }
        for _, a in ipairs(site) do argv[#argv + 1] = a end
        local function over(code)
            local status = (kindle.read(out .. ".status", 10) or ""):match("%d%d%d") or "000"
            local text = status ~= "000" and "HTTP " .. status or "no answer, curl says " .. code
            if site.must then text = text .. ((kindle.read(out, 1000000) or ""):find(site.must, 1, true) and ", the question of the day came" or ", no question of the day") end
            os.remove(out); os.remove(out .. ".status")
            say("network: " .. site.name .. ": " .. text); mine[#mine + 1] = site.name .. ": " .. text
            left = left - 1
            if left == 0 then mine[1], mine.over = "Both are done.", true; finish_part(p) end
            if seen == mine and view == "watch" then win:change() end
        end
        if not kindle.start(argv, over) then over(127) end
    end
end
local function run(p)
    local why = tool("why")
    if why ~= "" then message = why; say("not run: " .. p.id .. ", " .. why); return show("list") end
    message = nil
    say("start: " .. p.id .. ", battery " .. battery())
    if p.locked then return start_session(p) end
    if p.id == "look" then show("look") elseif p.id == "charger" then charger(p) else network(p) end
end

-- What the page shows -------------------------------------------------------------------------------------------------------------------------------------------
local taps = {}                             -- the same function for a part every time
for _, p in ipairs(PARTS) do taps[p.id] = function() if not session then run(p) end end end
local function big(w, y, h, label, note, fn, look)
    w:put({ x = px(56), y = y, w = w.width - px(112), h = h, key = (look or "row") .. "|" .. label .. "|" .. (note or ""), fn = fn, paint = function(p, i)
        local full = look == "next"
        p:box(i.x, i.y, i.w, i.h, { fill = full and "text" or "page", border = look == "grey" and "faint" or "text", line = 3, corner = 16 })
        p:text({ label = label, size = 34, bold = true, x = i.x + px(28), y = i.y, w = i.w - px(330), h = i.h, role = full and "page" or "text" })
        p:text({ label = note or "", size = 28, align = "right", x = i.x + i.w - px(330), y = i.y, w = px(302), h = i.h, role = full and "page" or "text" })
    end })
    return y + h + px(12)
end
local function way_b() message = nil; if way == "B" then way = "A"; say("way A again"); return show("list") end; if not a_failed then message = "Way B is only for when Lock has failed with way A."; return show("list") end; show("wayb") end
local function remove() message = nil; show("remove") end
local views = {}
function views.passcode(w, width)
    local y = list.head(ui, w, "Lock Test", width) + px(40)
    if kindle.exists(kindle.root .. "/var/local/system/userpasswdenabled") then
        list.text(ui, w, "This Kindle seems to have a passcode. The test does not run with one. Switch the passcode off in Amazon's settings, then open this again.", y, width)
        return w:button("Close", ui.quit)
    end
    y = list.text(ui, w, "Does this Kindle ask for a passcode when you unlock it?", y, width, { size = 44, bold = true }) + px(24)
    y = list.text(ui, w, "With a passcode the test must not run. Without an answer it does not run either.", y, width) + px(40)
    y = big(w, y, px(130), "No passcode", nil, function() say("passcode: no, says the owner"); show("list") end)
    big(w, y, px(130), "Yes, or not sure", nil, function() say("passcode: yes or not sure, so nothing ran"); ui.quit() end)
    w:button("Close", ui.quit)
end
function views.list(w, width)
    local n = next_part()
    local y = list.head(ui, w, "Lock Test", width, nil, nil, "Way " .. way .. (way == "A" and ": Amazon's lock screen stays as it is" or ": our own window, Amazon's is off during a part")) + px(14)
    local text = message or (n and "Next: " .. n.name .. ". " .. n.next) or way == "A" and a_failed and "Next: way B. Way A did not keep our picture." or "All parts are done. Connect the cable and copy inktop/state/lock-test.log to the computer. Then tap Remove."
    w:put({ x = px(56), y = y, w = width - px(112), h = px(116), key = "say|" .. text, paint = function(p, i) p:text({ label = text, size = 29, bold = true, wrap = true, x = i.x, y = i.y, w = i.w }) end })
    y = y + px(122)
    for k, p in ipairs(PARTS) do y = big(w, y, px(80), k .. "  " .. p.name, done(p) and "Done" or p.time, taps[p.id], p == n and "next") end
    big(w, y, px(80), way == "B" and "Back to way A" or "Way B", a_failed and "" or "only if Lock fails", way_b, not n and way == "A" and a_failed and "next" or not a_failed and "grey" or nil)
    w:button("Close", ui.quit); w:button("Remove", remove)
end
local greys
function views.look(w, width)
    local y = list.head(ui, w, "Look", width, nil, nil, ui.inverted and "Dark mode" or "Light mode") + px(20)
    local size = math.floor((width - px(112)) / 8)
    if not greys then
        greys = ffi.new("uint8_t[?]", size * 8 * size * 2)
        for r = 0, 2 * size - 1 do for c = 0, size * 8 - 1 do greys[r * size * 8 + c] = (math.floor(r / size) * 8 + math.floor(c / size)) * 17 end end
    end
    y = list.text(ui, w, "16 greys, from black to white", y, width, { size = 28 }) + px(8)
    w:put({ x = px(56), y = y, w = size * 8, h = size * 2, key = "greys", paint = function(p, i) p:grey(greys, size * 8, 0, 0, i.x, i.y, i.w, i.h) end })
    y = list.text(ui, w, "Stripes from the design", y + size * 2 + px(28), width, { size = 28 }) + px(8)
    w:put({ x = 0, y = y, w = width, h = px(112), key = "stripes", paint = function(p, i) p:picture(design_file("battery-" .. (ui.inverted and "dark" or "light")), i.x, i.y - px(1330)) end })
    y = y + px(140)
    for _, l in ipairs({ { "DMSerifDisplay-Regular", 84, "Sunday, 27 December" }, { "Inter-Regular", 44, "Sunday, 27 December, 21:02, 43%" }, { "Inter-Bold", 44, "Sunday, 27 December, 21:02, 43%" } }) do
        y = list.text(ui, w, l[1], y, width, { size = 24 })
        w:put({ x = px(56), y = y, w = width - px(112), h = px(l[2] * 1.35), key = "font " .. l[1], paint = function(p, i) p:ink("text"); write_text(p.cr, { font = l[1], text = l[3], size = px(l[2]), x = i.x, base = i.y + px(l[2]) }) end })
        y = y + px(l[2] * 1.35) + px(14)
    end
    w:button("Back", function() show("list") end)
    w:main("Questions", function() say("look: seen in " .. (ui.inverted and "dark" or "light") .. " mode"); ask_after(PARTS[1]) end)
end
function views.watch(w, width)
    local y = list.head(ui, w, seen.title, width) + px(40)
    for n, l in ipairs(seen) do if n == 1 or n > #seen - 12 then y = list.text(ui, w, l, y, width, { size = n == 1 and 40 or 32, bold = n == 1 }) + px(n == 1 and 30 or 12) end end
    w:button("Back", function() if seen.charger then say("charger: stopped") end; seen = {}; show("list") end)
end
function views.armed(w, width, height)
    local s = session
    w.no_home = true
    if s.picture then
        return w:put({ x = 0, y = 0, w = width, h = height, key = "picture " .. s.turn, paint = function(p, i) p:picture(s.picture, 0, height - HIGH) end })
    end
    local y = list.head(ui, w, s.part.name, width) + px(60)
    y = list.text(ui, w, s.part.id == "home" and "Wait until this page has gone. Then press the power button." or "Press the power button now.", y, width, { size = 60, bold = true }) + px(40)
    list.text(ui, w, s.part.next, y, width)
    w:button("Stop", function() stop_session("You tapped Stop") end)
end
function views.question(w, width)
    local q = asked[question]
    local y = list.head(ui, w, asked.part.name, width, nil, nil, "Question " .. question .. " of " .. #asked) + px(40)
    y = list.text(ui, w, q[1], y, width, { size = 44, bold = true }) + px(40)
    for _, a in ipairs(q[2]) do
        y = big(w, y, px(120), a, nil, function()
            local p = asked.part
            say("answer: " .. p.id .. ", way " .. way .. ": " .. q[1] .. " " .. a)
            if p.id == "lock" and way == "A" and q.sure and a ~= q.sure and a ~= "Not looked" and not a_failed then a_failed = true; say("way A does not keep the picture") end
            if question < #asked then question = question + 1; return show("question") end
            finish_part(p); show("list")
        end)
    end
end
function views.wayb(w, width)
    local y = list.head(ui, w, "Way B", width) + px(40)
    y = list.text(ui, w, "Amazon's lock screen is switched off while the test runs, and switched on again after.", y, width, { size = 44, bold = true }) + px(30)
    y = list.text(ui, w, "A second program watches the test and switches it on again if the test crashes or hangs.", y, width) + px(24)
    y = list.text(ui, w, "If both are killed, open Lock Test again, or restart the Kindle: hold the power button for about 40 seconds. As far as we know that brings it back.", y, width) + px(40)
    y = big(w, y, px(130), "Do not run", nil, function() say("way B: do not run"); show("list") end)
    big(w, y, px(130), "Run", nil, function() way = "B"; say("way B: run"); show("list") end)
end
local removed
function views.remove(w, width)
    local y = list.head(ui, w, "Remove", width) + px(40)
    y = list.text(ui, w, message or "This deletes the log, the copied fonts and the pictures of the test. Copy the log to the computer first.", y, width, { size = 40, bold = true }) + px(40)
    y = big(w, y, px(130), "Keep them", nil, function() message = nil; show("list") end)
    big(w, y, px(130), "Delete them", nil, function()
        if kindle.drive_taken() then message = "A computer has the drive. Eject it there first."; return win:change() end
        removed = true; ui.quit()
    end)
end
function win.compose(w, width, height) w.width = width; views[view](w, width, height) end

ui.listen(0, function(line)                 -- what the page acts on
    if line:find("nightModeStateChanged", 1, true) then
        ui.set_inverted(kindle.dark(ui.inverted)); win:change(); win:redraw(0, 0, win.width, win.height)
        if session and not session.begun then prepare() end
    elseif line:find("driveModeStateChanged", 1, true) then say("drive: " .. (kindle.drive_taken() and "a computer has it" or "free"))
    else power(line) end
end)
ui.listen(4, function(line)                 -- everything powerd says, for the log only
    if session and session.part.still and session.begun then return end
    say("event: " .. line:sub(1, 120))
    if seen.charger then seen.events = seen.events + 1; seen[#seen + 1] = line:sub(1, 60); win:change() end
end)
ui.ending = function()
    if session then stop_session("the page closed") end
    say("closed")
    if removed then kindle.write(WATCH .. "/remove", "") end
end
ui.inverted = kindle.dark()
say("opened: screen " .. WIDE .. " x " .. HIGH .. ", dark mode " .. tostring(ui.inverted) .. ", battery " .. battery() .. ", sign of a passcode: " .. tostring(kindle.exists(kindle.root .. "/var/local/system/userpasswdenabled")))
local function start_time(pid) return ((kindle.read("/proc/" .. pid .. "/stat") or ""):match("%) (.*)") or ""):match("^" .. ("%S+ "):rep(19) .. "(%d+)") end
local me = ffi.C.getpid()
kindle.write(WATCH .. "/test", me .. " " .. start_time(me) .. "\n")
tick(); ui.after(1000, keep_ticking)
if not kindle.start({ "sh", WATCH .. "/watch.sh", me, start_time(me) }) then say("the watcher did not start"); os.exit(4) end
win:show(); ui.run(); os.exit(0)
LUA
mkfifo "$T/events.$$" "$T/all.$$" && exec 3<> "$T/events.$$" 4<> "$T/all.$$" && rm -f "$T/events.$$" "$T/all.$$" || { rm -rf "$T" "$W"; exit 1; }
lipc-wait-event -m -s 0 com.lab126.winmgr nightModeStateChanged >&3 2> /dev/null < /dev/null 4>&- & A=$!
lipc-wait-event -m -s 0 com.lab126.powerd goingToScreenSaver,outOfScreenSaver,readyToSuspend >&3 2> /dev/null < /dev/null 4>&- & B=$!
lipc-wait-event -m -s 0 com.lab126.volumd driveModeStateChanged >&3 2> /dev/null < /dev/null 4>&- & C=$!
lipc-wait-event -m -s 0 com.lab126.powerd '*' >&4 2> /dev/null < /dev/null 3>&- & D=$!
finish() {
    code=$?
    trap '' TERM INT HUP
    kill $A $B $C $D 2>/dev/null
    [ "$code" = 0 ] || say "the test ended by itself with $code: $(tail -n 3 "$LOG" 2>/dev/null | tr '\n' ' ' | sed "s|$TMP||g" | cut -c 1-300)"
    if load "at the end"; then
        flush
        if [ -f "$W/remove" ] && ! drive_taken; then rm -rf "${SRC:?}/state/lock-test" "$KEPT" "$LINES" "$LINES.part"; rmdir "$SRC/state" 2>/dev/null; fi
        kill "$(cat "$W/pid" 2>/dev/null)" 2>/dev/null
        rm -rf "$T" "$W"
    else                                    # the watcher stays and goes on trying
        flush; note "Restart the Kindle" "Amazon's lock screen could not be switched on again. Hold the power button for about 40 seconds."
    fi
}
trap finish EXIT
trap 'exit 1' TERM INT HUP
cd / && "$T/luajit" "$T/test.lua" <&3 2> "$LOG" 3>&-
exit $?
