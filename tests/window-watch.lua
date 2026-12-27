-- For the first-window test: notes when the Kindle's screen changes and when it is touched.
-- Run from the laptop, nothing is copied: ssh inktop-kindle '/mnt/us/inktop/tools/luajit - 60' < tests/window-watch.lua
-- Watching the screen takes about 40% of the Kindle's processor and slows what it measures. To time a tap, watch touches only:
--   ssh inktop-kindle '/mnt/us/inktop/tools/luajit - 60 touches' < tests/window-watch.lua
-- Only checksums of screen rows are compared. No picture is kept or sent.
local ffi = require("ffi")
local touches_only = arg[2] == "touches"
local seconds, fb_path, touch_path = tonumber(arg[1]) or 60, not touches_only and arg[2] or "/dev/fb0", arg[3] or "/dev/input/event2"
local WIDTH, HEIGHT, TOP, STEP = 1088, 1448, 100, 12            -- TOP leaves out the status bar and its clock
ffi.cdef[[
typedef struct { long sec, nsec; } watch_time;
int clock_gettime(int, watch_time *);
int open(const char *, int, ...);
long pread(int, void *, size_t, long);
long read(int, void *, size_t);
int usleep(unsigned int);
typedef struct { long sec, usec; unsigned short type, code; int value; } watch_event;
]]
local t = ffi.new("watch_time")
local function now() ffi.C.clock_gettime(7, t); return tonumber(t.sec) + tonumber(t.nsec) / 1e9 end     -- the same clock as /proc/uptime
local fb = ffi.C.open(fb_path, 0); assert(fb >= 0, "cannot read the screen")
local touch = ffi.C.open(touch_path, 2048)                      -- 2048: do not wait
local row, event = ffi.new("uint32_t[?]", WIDTH / 4), ffi.new("watch_event[1]")

local function look()
    local rows, white, n = {}, 0, 0
    for y = TOP, HEIGHT - TOP, STEP do                          -- both ends, in case the screen memory is upside down
        ffi.C.pread(fb, row, WIDTH, y * WIDTH)
        local h = 0
        for i = 0, WIDTH / 4 - 5 do                             -- the last 16 columns are never shown
            h = (h * 31 + tonumber(row[i])) % 4503599627370449
            if row[i] == 0xffffffff then white = white + 1 end
        end
        n = n + 1; rows[n] = h
    end
    return rows, math.floor(100 * white / (n * (WIDTH / 4 - 4)) + 0.5)
end
local function same(a, b) local s = 0; for i = 1, #a do if a[i] == b[i] then s = s + 1 end end; return math.floor(100 * s / #a + 0.5) end

local first, white = look()
local last, stop = first, now() + seconds
print(string.format("%.2f watching, %d%% white%s", now(), white, touch < 0 and ", touches cannot be read" or "")); io.flush()
while now() < stop do
    while touch >= 0 and ffi.C.read(touch, event, ffi.sizeof(event[0])) == ffi.sizeof(event[0]) do
        local e = event[0]
        if (e.type == 3 and e.code == 57 and e.value >= 0) then print(string.format("%.2f touch", now())); io.flush() end
    end
    local rows, w = last, white
    if not touches_only then rows, w = look() end
    if same(rows, last) < 100 then
        print(string.format("%.2f screen changed: %d%% as at the start, %d%% white", now(), same(rows, first), w)); io.flush()
        last = rows
    end
    ffi.C.usleep(40000)
end
print(string.format("%.2f done, screen %d%% as at the start", now(), same(look(), first)))
