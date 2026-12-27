-- While our keyboard is open, this also reads the touch screen itself, beside the X server and without taking anything away from it. The X server tells of a
-- press late, and of a second finger as another button, so a letter typed with the second thumb was lost. Off, unless "fast_keys=yes" is in settings.conf.
-- It is believed only after a press has come both ways at the same place. From then on a key acts on the first of the two, and the other one is recognised by its
-- place and not counted again. If the two do not fit together it is closed, and typing goes on as without it.
-- The device is found by the name in device.conf, TOUCH_DEVICE.
local ffi = require("ffi")
local kindle = require("kindle")
ffi.cdef[[
int open(const char *, int, ...);
int close(int);
int ioctl(int, unsigned long, ...);
typedef struct { long sec, usec; unsigned short type, code; int value; } inktop_input;
typedef struct { int value, minimum, maximum, fuzz, flat, resolution; } inktop_axis;
]]
local touch = {}
local NEAR, TOGETHER = 24, 1.5               -- how far the two reports of one press may lie apart: px at 1072 px wide, and seconds
local SYN, KEY, ABS, SLOT, X, Y, ID = 0, 1, 3, 47, 53, 54, 57

local function device()                      -- /dev/input/eventN, or nil
    local name = (kindle.read(kindle.here .. "/device.conf") or ""):match('\nTOUCH_DEVICE="?([^"\n]*)"?')
    if not name or name == "" then return nil end
    for block in ((kindle.read(kindle.root .. "/proc/bus/input/devices") or "") .. "\n\n"):gmatch("(.-)\n\n") do
        if block:match('Name="([^"\n]*)"') == name then
            local n = block:match("Handlers=[^\n]*(event%d+)")
            return n and kindle.root .. "/dev/input/" .. n
        end
    end
end
function touch.wanted() return (os.getenv("INKTOP_FAST_KEYS") or kindle.settings().fast_keys) == "yes" end          -- the first is for the Typing Test
-- o: ui, win, press(x, y): a finger came down there, in the window; true when a key acted. gone(): it was closed by itself
function touch.open(o)
    local ui, win = o.ui, o.win
    local path = device()
    local fd = path and ffi.C.open(path, 2048 + 524288) or -1            -- not blocking, and not for programs we start
    if fd < 0 then return nil end
    local self, slot, fingers = { trusted = false }, 0, {}
    local waiting, early = {}, {}           -- reports of a press that still miss the other one: ours, and the X server's
    local misses = 0
    local stop
    local function axis(code, size)         -- device numbers -> px
        local a = ffi.new("inktop_axis")
        local good = ffi.C.ioctl(fd, ffi.cast("unsigned long", 0x80184540 + code), a) == 0 and a.maximum > a.minimum
        local low, high = good and a.minimum or 0, good and a.maximum or size - 1
        return function(v) return (v - low) * (size - 1) / (high - low) end
    end
    local width, height = ui.screen_size()
    local to_x, to_y = axis(X, width), axis(Y, height)
    function self.close()
        if fd < 0 then return end
        stop(); ffi.C.close(fd); fd = -1
        if o.gone then o.gone() end
    end
    local function take(list, x, y)         -- the oldest one near enough, and out of the list. What is too old is dropped
        local now, near = ui.now(), ui.px(NEAR)
        for n = #list, 1, -1 do if now - list[n].at > TOGETHER then table.remove(list, n) end end
        for n, p in ipairs(list) do if math.abs(p.x - x) <= near and math.abs(p.y - y) <= near then return table.remove(list, n) end end
    end
    local function came(x, y)               -- a finger came down
        local wx, wy = win:origin()
        x, y = x - wx, y - wy
        local p = take(early, x, y)
        if p then self.trusted, misses = true, 0; return end               -- the X server was first and has done what there was to do
        waiting[#waiting + 1] = { x = x, y = y, at = ui.now(), done = self.trusted and o.press(x, y) or false }
    end
    function self.press(x, y, second)       -- the X server tells of a press, second: of another finger. True: it has been dealt with already
        local p = take(waiting, x, y)
        if p then self.trusted, misses = true, 0; return p.done end
        if second then return false end
        misses = misses + 1
        if misses >= 3 then io.stderr:write("the touch screen's own reports do not fit the presses: closed\n"); self.failed = true; ui.after(1, self.close); return false end
        early[#early + 1] = { x = x, y = y, at = ui.now() }
        return false
    end
    local size = ffi.sizeof("inktop_input")
    local buffer = ffi.new("inktop_input[64]")
    stop = ui.watch(fd, function()
        if not o.on() then return self.close() end                          -- covered, locked, or no keyboard any more
        local n = tonumber(ffi.C.read(fd, ffi.cast("char *", buffer), size * 64))
        if n == 0 or n < 0 and ffi.errno() ~= 11 then return self.close() end
        for i = 0, math.floor(n / size) - 1 do
            local e = buffer[i]
            local f = fingers[slot] or {}
            fingers[slot] = f
            if e.type == ABS then
                if e.code == SLOT then slot = e.value
                elseif e.code == ID then f.down, f.new = e.value >= 0, e.value >= 0
                elseif e.code == X then f.x = e.value
                elseif e.code == Y then f.y = e.value end
            elseif e.type == SYN and e.code == 3 then fingers, slot = {}, 0          -- the Kindle was too slow and some reports are lost
            elseif e.type == SYN and e.code == 0 then
                for _, g in pairs(fingers) do
                    if g.new and g.x and g.y then g.new = false; came(to_x(g.x), to_y(g.y)) end
                    if fd < 0 then return end
                end
            end
        end
    end)
    return self
end
return touch
