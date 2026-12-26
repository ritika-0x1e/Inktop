-- The first-window test from docs/ui.md. Usage: luajit window-test.lua page|popup <uptime when it was started> [log file]
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ffi = require("ffi")
local kind, started, log_path = arg[1], tonumber(arg[2]), arg[3] or "/tmp/inktop-window.log"

ffi.cdef[[
typedef struct { long sec, nsec; } inktop_time;
int clock_gettime(int, inktop_time *);
int open(const char *, int, ...);
long pread(int, void *, size_t, long);
int usleep(unsigned int);
int getpid(void);
]]
local t = ffi.new("inktop_time")
local function ms() ffi.C.clock_gettime(1, t); return tonumber(t.sec) * 1000 + tonumber(t.nsec) / 1e6 end
local function uptime() local f = io.open("/proc/uptime"); local v = f:read("*n"); f:close(); return v end
local log = assert(io.open(log_path, "a"))
local function note(...) log:write(string.format("%.2f %s ", uptime(), kind), string.format(...), "\n"); log:flush() end

local function memory()                     -- Pss shares common libraries fairly; private is what closing gives back
    local pss, private = 0, 0
    for line in io.lines("/proc/self/smaps") do
        pss = pss + (tonumber(line:match("^Pss:%s*(%d+)")) or 0)
        private = private + (tonumber(line:match("^Private_%a+:%s*(%d+)")) or 0)
    end
    return pss / 1024, private / 1024
end

-- What the screen itself holds, to see when a change really reaches it. Works only where /dev/fb0 can be read.
local fb = ffi.C.open("/dev/fb0", 0)
local function screen(b, top)               -- a few pixels across the middle of a button, for both ways up
    if fb < 0 then return nil end
    local parts, buf = {}, ffi.new("char[64]")
    for _, y in ipairs({ top + b.y + 12, 1447 - (top + b.y + 12) }) do
        for _, x in ipairs({ b.x + 40, 1071 - b.x - 104 }) do
            if ffi.C.pread(fb, buf, 64, y * 1088 + x) == 64 then parts[#parts + 1] = ffi.string(buf, 64) end
        end
    end
    return table.concat(parts)
end

local ui = require("ui")
local loaded = uptime()
local win
if kind == "popup" then
    win = ui.popup("Test popup", 480)
    win:text("Started from the background. It closes by itself after two minutes.")
    ui.after(120000, function() note("closed by itself"); ui.quit() end)
else
    win = ui.page("Window test")
    win:text("Tap the empty space a few times, then tap Close.")
    local function scene(paint)             -- light sky, white sun, dark hills, and all greys from black to white
        for i = 0, 9 do paint.box(0, i * 24, 440, 24, 0.55 + i * 0.03) end
        paint.disc(340, 80, 44, 1)
        paint.disc(110, 330, 160, 0.25); paint.disc(330, 360, 170, 0.1)
        for i = 0, 9 do paint.box(i * 44, 240, 44, 50, i / 9) end
    end
    win:text("Picture drawn as it is:"); win:picture(440, 290, false, scene)
    win:text("Picture corrected for dark mode:"); win:picture(440, 290, true, scene)
end
win:button("Close", function() note("closed by its button"); ui.quit() end)

local touches, pressed, before, top = 0, nil, nil, 0
ffi.cdef[[int gdk_window_get_origin(void *, int *, int *);]]
local gdk = ffi.load("libgdk-x11-2.0.so.0")
ui.hooks.sized = function(w) note("size is now %dx%d", w.width, w.height) end
ui.hooks.ready = function() note("fonts loaded, waiting for the window manager") end
ui.hooks.exposed = function(w) note("may draw now, %dx%d", w.width, w.height) end
local drawings = 0
ui.hooks.drawn = function(_, a) drawings = drawings + 1; if drawings <= 6 then note("drew %dx%d at %d,%d", a.width, a.height, a.x, a.y) end end
ui.hooks.shown = function(w)
    local x, y = ffi.new("int[1]"), ffi.new("int[1]")
    gdk.gdk_window_get_origin(ffi.load("libgtk-x11-2.0.so.0").gtk_widget_get_window(w.widget), x, y)
    top = y[0]
    local pss, private = memory()
    note("shown %.2f s after start (libraries %.2f s), window %dx%d at %d,%d, memory %.1f MB fair share, %.1f MB private",
        uptime() - started, loaded - started, w.width, w.height, x[0], y[0], pss, private)
    before = screen(w.buttons[1], top)
end
ui.hooks.touch = function(_, x, y, time, b)
    touches = touches + 1
    pressed = ms()
    local late = (pressed - time) % 4294967296
    note("touch %d at %d,%d on %s, reached us after %s", touches, x, y, b and b.label or "nothing",
        late < 60000 and string.format("%.0f ms", late) or "an unknown time")
    if b then before = screen(b, top) end
end
ui.hooks.inverted = function(_, b)
    local drawn = ms() - pressed
    local reached
    while before and ms() - pressed < 1000 do
        if screen(b, top) ~= before then reached = ms() - pressed; break end
        ffi.C.usleep(2000)
    end
    note("inverted: drawn after %.0f ms, in screen memory after %s", drawn, reached and string.format("%.0f ms", reached) or "unknown")
end

note("started, pid %d", ffi.C.getpid())
ffi.cdef[[int ioctl(int, unsigned long, void *);]]
local info = ffi.new("uint32_t[64]")
local function grey_mode() return fb >= 0 and ffi.C.ioctl(fb, 0x4600, info) == 0 and tonumber(info[7]) or -1 end   -- the display driver's own word for it
local dark, value = ui.read_dark_mode()
ui.set_inverted(dark)
note("dark mode at start: %s (epdcMode %s, driver %d)", dark and "on" or "off", value, grey_mode())
-- Two ways to notice a switch: the driver, asked twice a second, and the window manager's event, which the launcher writes to a file.
local driver, events = grey_mode(), 0
local function watch()
    local now_driver, n = grey_mode(), 0
    local f = io.open(here .. "/dark-events")
    if f then for _ in f:lines() do n = n + 1 end; f:close() end
    if now_driver ~= driver then note("driver changed from %d to %d", driver, now_driver) end
    if n ~= events then note("event from the window manager") end
    if now_driver ~= driver or n ~= events then
        dark, value = ui.read_dark_mode()
        note("dark mode is now %s (epdcMode %s)", dark and "on" or "off", value)
        ui.set_inverted(dark, win)
    end
    driver, events = now_driver, n
    ui.after(500, watch)
end
ui.after(500, watch)
note("opening")
local close_after = tonumber(os.getenv("INKTOP_CLOSE_AFTER"))      -- for measuring without anybody tapping
if close_after then ui.after(close_after, ui.quit) end
win:show()
ui.run()
local pss, private = memory()
note("end, %d touches, memory %.1f MB fair share, %.1f MB private", touches, pss, private)
