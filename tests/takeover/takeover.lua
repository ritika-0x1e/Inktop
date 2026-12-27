-- The page of the takeover test, see run.sh. It writes everything it notices to stderr, which is the log.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local ffi = require("ffi")
ffi.cdef[[
typedef struct { long sec, nsec; } take_time;
int clock_gettime(int, take_time *);
long read(int, void *, size_t);
int getpid(void);
typedef struct { int type; void *window; signed char send_event; int state; } GdkEventVisibility;
void gtk_widget_hide(void *);
unsigned int gdk_input_add(int, int, void (*)(void *, int, int), void *);
]]
local gtk, gdk = ffi.load("libgtk-x11-2.0.so.0"), ffi.load("libgdk-x11-2.0.so.0")
local gobject = ffi.load("libgobject-2.0.so.0")
local HOME = { ["com.lab126.KPPMainApp"] = true, ["com.lab126.booklet.home"] = true }
local HOME_READY = "com.lab126.KPPMainApp"        -- booklet.home only leads to it
local LAUNCHER = "tech.hackerdude.shell_integration.launcher"        -- in front for a moment whenever a library item is tapped
local OPEN = "lipc-set-prop com.lab126.appmgrd start app://"
local WINDOW, STEP, MAX_BACK = 4, 200, 12        -- watch 4 s after Amazon's home opened, look every 200 ms, at most 12 raises a minute

local t = ffi.new("take_time")
local function now() ffi.C.clock_gettime(7, t); return tonumber(t.sec) + tonumber(t.nsec) / 1e9 end      -- as /proc/uptime
local function log(...) io.stderr:write(string.format("%.2f ", now()), string.format(...), "\n") end
local function run(cmd) local p = io.popen(cmd); local s = p:read("*a"); p:close(); return s end

local win = ui.page("Takeover test")
win.name = "L:A_N:application_PC:T_ID:org.inktop.takeover"
if arg[1] == "untested" then
    win:text("This Kindle or its firmware has not been tested. Nothing was changed.")
    win:button("Close", ui.quit); win:show(); ui.run(); return
end

local mapped, seen = false, 2                    -- seen: 0 nothing in front of us, 1 partly covered, 2 covered
local coming_back, paused, locked, drive = false, false, false, false
local app, clock, skipped, note = nil, "--:--:--", nil, "Only watching"
local function front() return mapped and seen < 2 end
local function file(path) local f = io.open(path); local text = f and f:read("*a") or ""; if f then f:close() end; return text end
-- KOReader draws straight to the screen without a window, so being in front as a window says nothing while it runs.
-- Its start script pauses the window manager for exactly that time, which is quick to see: state T.
local manager = run("pidof awesome"):match("%d+") or "none"
local function koreader() return file("/proc/" .. manager .. "/stat"):match("^%d+ %b() (%a)") == "T" end
local function blocked()
    return locked and "locked" or drive and "a computer has the drive" or koreader() and "KOReader runs"
end

local build
local function refresh() if not blocked() and front() then win:change(build) end end

-- Coming back ----------------------------------------------------------------------------------------------------------
local raises, chase = {}, nil                    -- chase: we are coming back since then
local function raise(c)
    local at = now()
    while raises[1] and at - raises[1] > 60 do table.remove(raises, 1) end
    if #raises >= MAX_BACK then
        coming_back, chase, note = false, nil, "Gave up: it came back too often"
        log("GAVE UP: %d raises in a minute", #raises); return
    end
    raises[#raises + 1] = at
    c.raises = c.raises + 1; c.last = at
    log("raise %d", c.raises)                    -- the Kindle's window manager ignores gtk_window_present; a window shown anew goes on top
    gtk.gtk_widget_hide(win.widget); gtk.gtk_widget_show(win.widget)
end
-- Jump once, when Amazon's home has finished opening. Any earlier and it goes over us again. Then look whether we stayed in front.
local follow_now
local function follow(once)
    local c = chase
    if not c then return end
    local at = now()
    if at - c.at > (c.window or WINDOW) then
        chase = nil
        log("return %s after %.2f s, %d raises", front() and "done" or "FAILED", (c.front or at) - c.at, c.raises)
        refresh(); return
    end
    if blocked() then c.at = at                  -- not now: requests would pile up at the window manager
    elseif front() then c.front = c.front or at
    else
        c.front = nil
        if (c.ready or at - c.at > 2.5) and at - c.last > 1.2 then raise(c) end
    end
    if chase and not once then ui.after(STEP, function() follow() end) end
end
follow_now = function() follow(true) end
local waiting = false                            -- Amazon's home opened while we may not come back yet
local function come_back(why)
    if not coming_back or paused then return log("home is in front, no return: %s", paused and "paused" or "only watching") end
    local no = blocked()
    if no then
        log("home is in front, waiting: %s", no)
        if not waiting then
            waiting = true
            local function look()
                if not waiting then return end
                if paused or not coming_back then waiting = false; return end
                if blocked() then ui.after(500, look) else waiting = false; come_back("no longer blocked"); if chase then chase.ready = true end end      -- it has long opened
            end
            ui.after(500, look)
        end
        return
    end
    log("coming back: %s", why)
    if chase then chase.at = now() else chase = { at = now(), last = 0, raises = 0 }; follow() end
end

-- What we notice -------------------------------------------------------------------------------------------------------
local function memory()
    log("memory: %d MB available, page %.1f MB", (file("/proc/meminfo"):match("MemAvailable:%s*(%d+)") or 0) / 1024,
        (file("/proc/self/status"):match("VmRSS:%s*(%d+)") or 0) / 1024)
end
local function app_is(name, how)
    if not name or name == "" or name == app or name == LAUNCHER then return end
    local before = app
    app = name
    log("app in front: %s (%s)", name, how)
    ui.after(1500, memory)
    if HOME[name] then if before then come_back(how) end
    else chase, waiting = nil, false end         -- something else was opened: stay out of its way
end
local function heard(line)
    log("%s", line)
    if line == "stop" then return ui.quit() end
    if line == "resume" then
        paused, note = false, coming_back and "Coming back" or "Only watching"
        chase = { at = now(), last = now(), raises = 0, window = 8 }      -- asked for by a tap, so also when only watching
        return follow()
    end
    if line:find("^ended ") then return end
    local done, name = line:match('appActivating (%d) "([^"]+)"')          -- 0: it opens, 1: it is there
    app_is(name, "event")
    if done == "1" and name == HOME_READY and chase then chase.ready = true; ui.after(1, follow_now) end
    if line:find("goingToScreenSaver") then locked = true
    elseif line:find("outOfScreenSaver") then locked = false; ui.after(500, refresh) end
    local mode = line:match("driveModeStateChanged%D*(%d)")
    if mode then drive = mode ~= "0"; if not drive then ui.after(500, refresh) end end
end

local rest, buffer = "", ffi.new("char[4096]")
local input = ffi.cast("void (*)(void *, int, int)", function()
    local n = tonumber(ffi.C.read(0, buffer, 4096))
    if n <= 0 then return end
    rest = rest .. ffi.string(buffer, n)
    local ok, err = xpcall(function()
        while true do
            local line, more = rest:match("^([^\n]*)\n(.*)$")
            if not line then break end
            rest = more; heard(line)
        end
    end, debug.traceback)
    if not ok then io.stderr:write(err, "\n"); os.exit(1) end
end)

local kept = {}
local function connect(signal, kind, fn)
    local cb = ffi.cast(kind, function(...)
        local ok, err = xpcall(fn, debug.traceback, ...)
        if not ok then io.stderr:write(tostring(err), "\n"); os.exit(1) end
        return 0
    end)
    kept[#kept + 1] = cb
    gobject.g_signal_connect_data(win.widget, signal, ffi.cast("void *", cb), nil, nil, 0)
end

-- The page -------------------------------------------------------------------------------------------------------------
local ARROW = "  \226\128\186"
local rows = {}
for line in io.lines(here .. "/apps.txt") do
    local name, cmd = line:match("^([^#|]+)|(.+)$")
    if name then
        rows[#rows + 1] = { name, function()
            log("tapped %s", name)
            chase, waiting = nil, false          -- or we would come back over the app that is just opening
            os.execute("setsid sh -c '" .. cmd .. " > /dev/null 2>&1 < /dev/null; echo \"ended " .. name .. "\" 1<> " .. here .. "/events' 3>&- &")
        end }
    end
end
local function switch()
    coming_back, paused = not coming_back, false
    note = coming_back and "Coming back" or "Only watching"
    log("coming back is now %s", coming_back and "on" or "off"); refresh()
end
local function amazon()
    paused, chase, note = true, nil, "Paused"
    log("tapped Kindle home: paused"); refresh()
    -- Our page was opened over Amazon's home, which may still count as the app in front. Then opening it changes nothing, so also step aside.
    os.execute(OPEN .. "com.lab126.booklet.home > /dev/null 2>&1 &")
    ui.after(700, function() if paused and front() then log("stepping aside"); gtk.gtk_widget_hide(win.widget) end end)
end
function build(w)
    w:title("Takeover test"); w:title(clock)
    w:row("Coming back by itself", (coming_back and "On" or "Off") .. ARROW, switch)
    for _, r in ipairs(rows) do w:row(r[1], "Open" .. ARROW, r[2]) end
    w:row("Kindle home", "Open and pause" .. ARROW, amazon)
    w:small(note .. ". To get this page back, tap Takeover Test in the library. It ends by itself after 3 hours.")
    w:button("Stop the test", ui.quit)
end
local function tick()                            -- a clock that changes every 10 s, to see whether it shows up over a book
    local why = blocked() or not front() and "not in front" or nil
    if why ~= skipped then log("clock %s", why and "stands still: " .. why or "runs"); skipped = why end
    if not why then clock = os.date("%H:%M:%S"); win:change(build) end
    ui.after(10000 - (os.time() % 10) * 1000, tick)
end

ui.hooks.touch = function(_, x, y, _, b) log("touch at %d,%d: %s", x, y, b and b.label or "nothing") end
clock = os.date("%H:%M:%S"); win:change(build)
win:show()
gtk.gtk_widget_add_events(win.widget, 131072)    -- tells us when another window covers ours
connect("visibility-notify-event", "int (*)(void *, GdkEventVisibility *, void *)", function(_, e)
    if e.state ~= seen then seen = e.state; log("page is %s", ({ [0] = "in front", "partly covered", "covered" })[seen]); if front() then ui.after(50, refresh) end end
end)
connect("map-event", "int (*)(void *, void *, void *)", function() if not mapped then mapped = true; log("page is shown") end end)
connect("unmap-event", "int (*)(void *, void *, void *)", function() mapped, seen = false, 2; log("page is hidden") end)
gdk.gdk_input_add(0, 1, input, nil)
-- The library's launcher closes after the tap and Amazon's home opens again, over us. That one time, come back in any case.
chase = { at = now(), last = now(), raises = 0, window = 8 }; ui.after(1000, function() follow() end)
ui.after(1000, tick)
ui.after(3 * 3600 * 1000, function() log("3 hours are over"); ui.quit() end)
log("page starts"); ui.after(2000, memory)
ui.run()
os.exit(0)
