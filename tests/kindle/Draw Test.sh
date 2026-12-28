#!/bin/sh
# Name: Draw Test
# Author: inktop
# DontUseFBInk
# A sheet to draw on with a finger, to feel whether drawing is good on this Kindle, with three ways to compare. Not the Draw app.
# Saves nothing and changes no settings. It writes only to /tmp: each line to /tmp/inktop-draw-test.log, and at Close a summary to /tmp/inktop-draw-summary.txt.
# Never installed. To use it: copy this one file to documents/ on the drive. It needs Inktop. Delete it afterwards.
. "${INKTOP_HOME:-/mnt/us/inktop}/lib/common.sh" || exit 1
T="$TMP/inktop-draw-test"; LOG="$TMP/inktop-draw-test.log"
copy_part "$T" || exit 1
cat > "$T/test.lua" <<'LUA'
local here = arg[0]:match("^(.*)/[^/]*$")
package.path = here .. "/?.lua"
local ui, kindle = require("ui"), require("kindle")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end
local ffi = require("ffi")
local px = ui.px
for _, d in ipairs({
    "void cairo_set_source_surface(void *, void *, double, double);", "void *cairo_pattern_create_for_surface(void *);", "void cairo_pattern_set_extend(void *, int);",
    "void cairo_mask(void *, void *);", "void cairo_push_group(void *);", "void cairo_pop_group_to_source(void *);", "void cairo_set_source(void *, void *);",
    "void *cairo_pattern_create_radial(double, double, double, double, double, double);", "void cairo_pattern_destroy(void *);",
    "void cairo_pattern_add_color_stop_rgba(void *, double, double, double, double, double);", "void cairo_set_source_rgba(void *, double, double, double, double);",
    "unsigned int gtk_get_current_event_time(void);", "int gtk_get_current_event_state(int *);",
    "typedef struct { long sec, usec; unsigned short type, code; int value; } draw_input;",
    "typedef struct { int value, minimum, maximum, fuzz, flat, resolution; } draw_axis;",
}) do pcall(ffi.cdef, d) end
local cairo, gtk, gdk = ffi.load("libcairo.so.2"), ffi.load("libgtk-x11-2.0.so.0"), ffi.load("libgdk-x11-2.0.so.0")

-- What can be chosen ----------------------------------------------------------------------------------------------------------
local WAYS = {
    { short = "1 GTK", long = "Finger positions from GTK", note = "The line drawn the normal way" },
    { short = "2 Direct", long = "The touch screen read directly", note = "Beside the X server, taking nothing away from it" },
    { short = "3 Fast", long = "As 2, with fast black and white", note = "The driver's DU mode while drawing, once in 16 greys after lifting" },
}
local PENS = { { "Thin", 3, 10 }, { "Medium", 8, 22 }, { "Thick", 18, 40 } }      -- name, width of a line, radius of a shade: px at 1072 wide
local TOOLS = { "Grain", "Spray", "Soft edge" }
-- From the public mxcfb.h for this board (KOReader's copy): DU is the fast black and white mode, GC16 the one with 16 greys
local DU, GC16, PARTIAL, FULL = 1, 2, 0, 1
local BAR, TOOLROW, FOOT = 100, 84, 92

local way, pen, grey, sheet_name, tool = 1, 2, 0, "lines", 1
local panel                                 -- "way" or "grey" while one is open
local off = {}                              -- way -> why it cannot be used
local front, locked = true, false
local status = "Draw with a finger. Way 1: " .. WAYS[1].long .. "."
local win = ui.page()
win.name = "L:A_N:application_PC:T_ID:org.inktop.drawtest"
win.buffered, win.holds = true, true
local summary_file = os.getenv("INKTOP_DRAW_SUMMARY") or kindle.tmp .. "/inktop-draw-summary.txt"
local function log(...) io.stderr:write(...); io.stderr:write("\n"); io.stderr:flush() end
local conf = "\n" .. (kindle.read(kindle.here .. "/device.conf") or "")
local function setting(name)              -- a value of device.conf, with or without quotes, without its note
    local text = conf:match("\n" .. name .. "=([^\n]*)")
    return text and (text:match('^"([^"]*)"') or text:match("^([^%s#]*)"))
end

local moment = ffi.new("inktop_time")
local function clock_ms(id) ffi.C.clock_gettime(id, moment); return tonumber(moment.sec) * 1000 + tonumber(moment.nsec) / 1e6 end

-- The sheets: each one a picture of its own, kept here. Only the new piece of a line is drawn into it and then shown -------------------------------
local sheets = {}
local function rect(name)                   -- where a sheet is in the window
    local top = px(BAR) + (name == "shades" and px(TOOLROW) or 0)
    return 0, top, win.width, win.height - px(FOOT) - top
end
local function sheet(name)
    name = name or sheet_name
    local x, y, w, h = rect(name)
    local s = sheets[name]
    if not s or s.w ~= w or s.h ~= h then
        if s then cairo.cairo_destroy(s.cr); cairo.cairo_surface_destroy(s.surface) end
        s = { surface = cairo.cairo_image_surface_create(1, w, h), w = w, h = h, cleared = s and s.cleared or 0 }
        s.cr = cairo.cairo_create(s.surface)
        cairo.cairo_set_source_rgb(s.cr, 1, 1, 1); cairo.cairo_paint(s.cr)
        sheets[name] = s
    end
    s.x, s.y = x, y
    return s
end
local function paint_sheet(name) return function(p) local s = sheet(name); cairo.cairo_set_source_surface(p.cr, s.surface, s.x, s.y); cairo.cairo_paint(p.cr) end end

local noise                                 -- the paper's grain: fixed to the sheet, so rubbing the same place darkens the same spots
local function grain()
    if noise then return noise end
    local n = 97
    local surface = cairo.cairo_image_surface_create(2, n, n)          -- 2: one byte of cover a pixel
    local data, stride = cairo.cairo_image_surface_get_data(surface), cairo.cairo_image_surface_get_stride(surface)
    math.randomseed(1072)
    for y = 0, n - 1 do for x = 0, n - 1 do data[y * stride + x] = math.random() < 0.55 and math.floor(25 + math.random() * 70) or 0 end end
    cairo.cairo_surface_mark_dirty(surface)
    noise = cairo.cairo_pattern_create_for_surface(surface)
    cairo.cairo_pattern_set_extend(noise, 1)                            -- repeated
    return noise
end
local function value() return grey / 15 end

-- Draws from a to b, bending towards c (or straight without c), into the sheet. carry: for the stamps of Soft edge and Spray. Returns the box that changed.
local function piece(s, line, a, c, b)
    local cr, v = s.cr, value()
    local width, radius = px(PENS[line.pen][2]), px(PENS[line.pen][3])
    local reach = (line.sheet == "lines" and width / 2 or radius) + 2
    local left, top = math.min(a[1], b[1], c and c[1] or a[1]) - reach, math.min(a[2], b[2], c and c[2] or a[2]) - reach
    local box = { left, top, math.max(a[1], b[1], c and c[1] or a[1]) + reach - left, math.max(a[2], b[2], c and c[2] or a[2]) + reach - top }
    local function path()
        cairo.cairo_new_path(cr); cairo.cairo_move_to(cr, a[1], a[2])
        if c then cairo.cairo_curve_to(cr, a[1] + 2 / 3 * (c[1] - a[1]), a[2] + 2 / 3 * (c[2] - a[2]), b[1] + 2 / 3 * (c[1] - b[1]), b[2] + 2 / 3 * (c[2] - b[2]), b[1], b[2])
        else cairo.cairo_line_to(cr, b[1], b[2]) end
    end
    local function walk(step, fn)           -- points along it, every step px, carried on from the piece before
        local cx, cy = c and c[1] or (a[1] + b[1]) / 2, c and c[2] or (a[2] + b[2]) / 2
        local lx, ly = a[1], a[2]
        for i = 1, 16 do
            local t = i / 16
            local x = (1 - t) ^ 2 * a[1] + 2 * (1 - t) * t * cx + t * t * b[1]
            local y = (1 - t) ^ 2 * a[2] + 2 * (1 - t) * t * cy + t * t * b[2]
            local d = math.sqrt((x - lx) ^ 2 + (y - ly) ^ 2)
            local at = step - line.carry
            while at <= d do fn(lx + (x - lx) * at / d, ly + (y - ly) * at / d); at = at + step end
            line.carry = d - (at - step)
            lx, ly = x, y
        end
    end
    local kind = line.sheet == "lines" and "line" or TOOLS[line.tool]
    cairo.cairo_save(cr)
    if kind == "line" then
        path(); cairo.cairo_set_source_rgb(cr, v, v, v); cairo.cairo_set_line_width(cr, width)
        cairo.cairo_set_line_cap(cr, 1); cairo.cairo_set_line_join(cr, 1); cairo.cairo_stroke(cr)
    elseif kind == "Grain" then             -- the curves meet without a corner, so plain ends neither overlap nor leave gaps: one pass darkens once
        cairo.cairo_rectangle(cr, box[1], box[2], box[3], box[4]); cairo.cairo_clip(cr)
        cairo.cairo_push_group(cr)
        path(); cairo.cairo_set_source_rgb(cr, v, v, v); cairo.cairo_set_line_width(cr, 2 * radius); cairo.cairo_set_line_cap(cr, 0); cairo.cairo_stroke(cr)
        cairo.cairo_pop_group_to_source(cr); cairo.cairo_mask(cr, grain())
    elseif kind == "Spray" then
        cairo.cairo_new_path(cr)
        walk(px(2), function(x, y)
            for _ = 1, math.max(1, math.floor(radius / 10)) do
                local angle, r = math.random() * 2 * math.pi, radius * math.random() ^ 0.8
                local dx, dy = x + r * math.cos(angle), y + r * math.sin(angle)
                cairo.cairo_move_to(cr, dx + px(1.3), dy); cairo.cairo_arc(cr, dx, dy, px(1.3), 0, 2 * math.pi)
            end
        end)
        cairo.cairo_set_source_rgba(cr, v, v, v, 0.45); cairo.cairo_fill(cr)
    else                                    -- Soft edge: round stamps that fade out to the edge
        walk(math.max(1, radius / 4), function(x, y)
            local g = cairo.cairo_pattern_create_radial(x, y, 0, x, y, radius)
            cairo.cairo_pattern_add_color_stop_rgba(g, 0, v, v, v, 0.10); cairo.cairo_pattern_add_color_stop_rgba(g, 1, v, v, v, 0)
            cairo.cairo_set_source(cr, g); cairo.cairo_new_path(cr); cairo.cairo_arc(cr, x, y, radius, 0, 2 * math.pi); cairo.cairo_fill(cr)
            cairo.cairo_pattern_destroy(g)
        end)
    end
    cairo.cairo_restore(cr)
    return box
end
local function dot(s, line, p)              -- a touch without moving
    local cr, v = s.cr, value()
    local width, radius = px(PENS[line.pen][2]), px(PENS[line.pen][3])
    cairo.cairo_save(cr)
    if line.sheet == "lines" then
        cairo.cairo_new_path(cr); cairo.cairo_arc(cr, p[1], p[2], width / 2, 0, 2 * math.pi); cairo.cairo_set_source_rgb(cr, v, v, v); cairo.cairo_fill(cr)
    else
        line.carry = 0
        local one = { p[1] + 0.01, p[2] }
        if TOOLS[line.tool] == "Grain" then
            cairo.cairo_new_path(cr); cairo.cairo_arc(cr, p[1], p[2], radius, 0, 2 * math.pi); cairo.cairo_clip(cr)
            cairo.cairo_set_source_rgb(cr, v, v, v); cairo.cairo_mask(cr, grain())
        else cairo.cairo_restore(cr); piece(s, line, p, nil, one); line.carry = 0; return { p[1] - radius - 2, p[2] - radius - 2, 2 * radius + 4, 2 * radius + 4 } end
    end
    cairo.cairo_restore(cr)
    local r = (line.sheet == "lines" and width / 2 or radius) + 2
    return { p[1] - r, p[2] - r, 2 * r, 2 * r }
end

-- Way 3: the screen driver, asked directly. ui.test_driver stands in for it in the laptop's tests --------------------------------------------------------
local marker = 0
local driver = ui.test_driver or {
    open = function()
        local fd = ffi.C.open(kindle.root .. "/dev/fb0", 0x80002)
        if fd < 0 then return nil, "the screen driver cannot be opened" end
        local screen = ffi.new("uint32_t[40]")
        if ffi.C.ioctl(fd, 0x4600ULL, screen) ~= 0 or screen[0] == 0 then ffi.C.close(fd); return nil, "the screen driver does not say how large it is" end
        return { fd = fd, w = screen[0], h = screen[1] }
    end,
    send = function(d, number, r) if ffi.C.ioctl(d.fd, ffi.cast("unsigned long", number), r) < 0 then return "the screen driver refused, error " .. ffi.errno() end end,
    close = function(d) ffi.C.close(d.fd) end,
}
local function refresh(d, box, waveform, mode)          -- box: x, y, w, h on the screen. Returns why not, or nil
    local x, y = math.max(0, math.floor(box[1])), math.max(0, math.floor(box[2]))
    local w, h = math.min(d.w, math.ceil(box[1] + box[3])) - x, math.min(d.h, math.ceil(box[2] + box[4])) - y
    if w <= 0 or h <= 0 then return end
    local number, r = ui.refresh_request(w, h, setting("FULL_REFRESH") == "driver-turned" and ui.inverted)
    marker = marker + 1
    r.top, r.left, r.waveform, r.mode, r.marker = y, x, waveform, mode, marker
    return driver.send(d, number, r)
end

-- The touch screen itself, read beside the X server as lib/touch.lua does: never grabbed, so the X server gets every touch as before ---------------------------
local raw
local function touch_device()               -- as in lib/touch.lua: the name in device.conf, found in the list of input devices
    local name = setting("TOUCH_DEVICE")
    if not name or name == "" then return nil, "device.conf names no touch device" end
    for block in ((kindle.read(kindle.root .. "/proc/bus/input/devices") or "") .. "\n\n"):gmatch("(.-)\n\n") do
        if block:match('Name="([^"\n]*)"') == name then
            local n = block:match("Handlers=[^\n]*(event%d+)")
            if n then return kindle.root .. "/dev/input/" .. n end
        end
    end
    return nil, "no input device is named " .. name .. ", the name in device.conf"
end
local function raw_close(why)
    if not raw then return end
    raw.stop(); ffi.C.close(raw.fd); raw = nil
    log("touch screen let go: ", why)
end

-- Lines and what is measured -------------------------------------------------------------------------------------------------------------
local line                                  -- the line being drawn
local totals = { {}, {}, {} }               -- way -> lines, points, gaps, delays
for n = 1, 3 do totals[n] = { lines = 0, points = 0, gaps = {}, delays = {}, firsts = {} } end
local function middle(t) if #t == 0 then return nil end; local c = {}; for i, v in ipairs(t) do c[i] = v end; table.sort(c); return c[math.ceil(#c / 2)], c[#c], c[math.max(1, math.ceil(#c * 0.9))] end
local function ms(v) return v and string.format("%.0f ms", v) or "?" end

local function show(s, box, d)              -- the changed part, out of the sheet onto the screen, and waits until the X server has it
    local x, y = math.max(0, math.floor(box[1])), math.max(0, math.floor(box[2]))
    local w, h = math.min(s.w, math.ceil(box[1] + box[3])) - x, math.min(s.h, math.ceil(box[2] + box[4])) - y
    if w <= 0 or h <= 0 then return end
    win:redraw(s.x + x, s.y + y, w, h)
    gdk.gdk_window_process_all_updates(); gdk.gdk_display_sync(gdk.gdk_display_get_default())
    if d then
        local why = refresh(d, { line.ox + s.x + x, line.oy + s.y + y, w, h }, DU, PARTIAL)
        if why then line.driver_failed = why end
        line.fast = (line.fast or 0) + 1
    end
    local b = line.box
    if b then local l, t = math.min(b[1], x), math.min(b[2], y); line.box = { l, t, math.max(b[1] + b[3], x + w) - l, math.max(b[2] + b[4], y + h) - t }
    else line.box = { x, y, w, h } end
end

local function begin(x, y, at, from)        -- x, y in the window; at: when it was touched, in ms of the clock that `from` uses
    local s = sheet()
    local ox, oy = win:origin()
    line = { way = way, sheet = sheet_name, pen = pen, tool = tool, grey = grey, from = from, pts = {}, got = 0, times = {}, delays = {}, carry = 0, ox = ox, oy = oy, started = at }
    if way == 3 then line.d, line.driver_failed = driver.open() end
    line.pts[1], line.first = { x - s.x, y - s.y }, { x, y }
    line.got, line.times[1] = 1, at
    local box = line.sheet == "lines" and dot(s, line, line.pts[1])
    return s, box
end
local function mid(a, b) return { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 } end
local function add(s, x, y, at)             -- one more place of the finger. Returns the box that changed, or nil
    line.got = line.got + 1; line.times[#line.times + 1] = at
    local p, pts = { x - s.x, y - s.y }, line.pts
    local last = pts[#pts]
    if (p[1] - last[1]) ^ 2 + (p[2] - last[2]) ^ 2 < px(2) ^ 2 then return nil end         -- too close to the last one to matter
    pts[#pts + 1] = p
    if #pts > 3 then table.remove(pts, 1) end
    if #pts == 2 then return piece(s, line, pts[1], nil, mid(pts[1], pts[2])) end
    return piece(s, line, mid(pts[1], pts[2]), pts[2], mid(pts[2], pts[3]))
end
local function union(a, b) if not a then return b end; if not b then return a end; local l, t = math.min(a[1], b[1]), math.min(a[2], b[2]); return { l, t, math.max(a[1] + a[3], b[1] + b[3]) - l, math.max(a[2] + a[4], b[2] + b[4]) - t } end
local function drawn(now, from)             -- every place that came since the last drawing: how long from its touch until now
    for n = #line.delays + 1, #line.times do line.delays[n] = (from == "x" and (now - line.times[n]) % 4294967296 or now - line.times[n]) end
end
local function now_for(from) return from == "x" and clock_ms(1) % 4294967296 or clock_ms(raw and raw.clock or 1) end

local foot_item
local function say(text)
    status = text
    if foot_item and win.width then win:part(foot_item, "foot|" .. text, foot_item.x, foot_item.w) end
end
local function finish(why)                  -- the finger lifted, or the line has to end. Draws its end, and writes down what was measured
    if not line then return end
    local l, s = line, sheet(line.sheet)
    line = nil
    if l.sheet ~= sheet_name then return end
    local pts, box = l.pts, nil
    if #pts == 1 and l.sheet ~= "lines" then box = dot(s, l, pts[1])
    elseif #pts >= 2 then box = piece(s, l, mid(pts[#pts - 1], pts[#pts]), nil, pts[#pts]) end
    line = l
    if box then show(s, box, l.d) end
    line = nil
    if l.d then
        if l.box then
            local why2 = refresh(l.d, { l.ox + s.x + l.box[1], l.oy + s.y + l.box[2], l.box[3], l.box[4] }, GC16, FULL)
            l.driver_failed = l.driver_failed or why2
        end
        driver.close(l.d)
    end
    local gaps = {}
    for n = 2, #l.times do gaps[#gaps + 1] = (l.times[n] - l.times[n - 1]) % 4294967296 end
    local gap, longest_gap = middle(gaps)
    local delay, longest = middle(l.delays)
    local t = totals[l.way]
    t.lines, t.points = t.lines + 1, t.points + l.got
    for _, g in ipairs(gaps) do t.gaps[#t.gaps + 1] = g end
    for _, d in ipairs(l.delays) do t.delays[#t.delays + 1] = d end
    if l.delays[1] then t.firsts[#t.firsts + 1] = l.delays[1] end
    local what = l.sheet == "lines" and "Lines" or TOOLS[l.tool]
    log(string.format("way %d, %s, %s, grey %d: %d points in %s%s. Between points: middle %s, longest %s. Touch to the end of our drawing: first point %s, middle %s, longest %s"
        .. " (our own drawing only, not the time until it shows on the glass)%s%s%s%s",
        l.way, what, PENS[l.pen][1]:lower(), l.grey + 1, l.got, ms((l.times[#l.times] - l.times[1]) % 4294967296), why and ", ended because " .. why or "",
        ms(gap), ms(longest_gap), ms(l.delays[1]), ms(delay), ms(longest),
        l.apart and string.format(". Touch screen and X server %d px apart", l.apart) or "", l.second and ". A second finger was seen and left out" or "",
        l.jumps and string.format(". %d jumps left out", l.jumps) or "",
        l.way == 3 and (l.driver_failed and ". Driver: " .. l.driver_failed or string.format(". Driver: %d fast updates, then one in 16 greys", l.fast or 0)) or ""))
    local warn = l.apart and l.apart > px(40) and string.format(" The touch screen's places are %d px away from the X server's: way %d may draw in the wrong place.", l.apart, l.way) or ""
    say(string.format("Way %s, %s: %d points, %s apart, %s from touch to our drawing done (not to the glass).%s", WAYS[l.way].short, what, l.got, ms(gap), ms(delay), warn))
end

-- Way 2 and 3: reading the touch screen ------------------------------------------------------------------------------------------------
local SYN, ABS, SLOT, X, Y, ID = 0, 3, 47, 53, 54, 57
local function allowed(x, y)                -- may a finger start a line there, in the window?
    local s = sheet()
    return not panel and front and not locked and (win.unsettled or 0) == 0 and not win.closing and x >= s.x and y >= s.y and x < s.x + s.w and y < s.y + s.h
end
local close_box
local function raw_open()
    if raw or way == 1 or not front or locked or ui.ended then return true end
    local path, why = touch_device()
    local fd = path and ffi.C.open(path, 2048 + 524288) or -1            -- read only, not blocking, not for programs we start. Never grabbed
    if fd < 0 then return false, why or "the touch screen cannot be opened" end
    local clock = ffi.C.ioctl(fd, ffi.cast("unsigned long", 0x400445A0), ffi.new("int[1]", 1)) == 0 and 1 or 0       -- its times by our clock, for this reader only
    local function axis(code, size)
        local a = ffi.new("draw_axis")
        local good = ffi.C.ioctl(fd, ffi.cast("unsigned long", 0x80184540 + code), a) == 0 and a.maximum > a.minimum
        local low, high = good and a.minimum or 0, good and a.maximum or size - 1
        return function(v) return (v - low) * (size - 1) / (high - low) end
    end
    local width, height = ui.screen_size()
    local r = { fd = fd, clock = clock, slot = 0, fingers = {}, to_x = axis(X, width), to_y = axis(Y, height) }
    local size, buffer = ffi.sizeof("draw_input"), ffi.new("draw_input[64]")
    r.stop = ui.watch(fd, function()
        local n = tonumber(ffi.C.read(fd, ffi.cast("char *", buffer), size * 64))
        if n == 0 or n < 0 and ffi.errno() ~= 11 then finish("the touch screen stopped"); return raw_close("it could not be read") end
        if n < 0 then return end
        local box, s
        for i = 0, math.floor(n / size) - 1 do
            local e = buffer[i]
            local f = r.fingers[r.slot] or {}
            r.fingers[r.slot] = f
            if e.type == ABS then
                if e.code == SLOT then r.slot = e.value
                elseif e.code == ID then if e.value >= 0 then f.new, f.down = true, true else f.up, f.down = true, false end
                elseif e.code == X then f.x, f.moved = e.value, true
                elseif e.code == Y then f.y, f.moved = e.value, true end
            elseif e.type == SYN and e.code == 3 then            -- the Kindle was too slow and reports are lost
                r.fingers, r.slot = {}, 0
                if line and line.from == "raw" then finish("touch reports were lost") end
                r.mine = nil
            elseif e.type == SYN and e.code == 0 then
                local at = tonumber(e.sec) * 1000 + tonumber(e.usec) / 1000
                local wx, wy = win:origin()
                for slot, g in pairs(r.fingers) do
                    local x, y = g.x and r.to_x(g.x) - wx, g.y and r.to_y(g.y) - wy
                    if slot == r.mine then
                        if g.up then
                            if box then show(s, box, line.d); box = nil end
                            drawn(now_for("raw"), "raw"); finish(); r.mine = nil
                        elseif g.moved and line and x then s = s or sheet(); box = union(box, add(s, x, y, at)) end
                    elseif g.new and x then
                        if not r.mine and not line and allowed(x, y) then
                            r.mine = slot
                            s, box = begin(x, y, at, "raw")
                        elseif close_box and x >= close_box.x and y >= close_box.y and x < close_box.x + close_box.w and y < close_box.y + close_box.h then
                            log("a second finger on Close"); finish("Close was touched"); return ui.quit()
                        elseif r.mine and line then line.second = true end
                    end
                    g.new, g.up, g.moved = false, false, false
                end
            end
        end
        if box and line then show(s, box, line.d); drawn(now_for("raw"), "raw") end
    end)
    raw = r
    log("touch screen opened: ", path, ", times by the ", clock == 1 and "monotonic" or "wall", " clock")
    return true
end

-- Way 1: what GTK says, and for ways 2 and 3 only a check of the places -------------------------------------------------------------------------
local JUMP = 200                            -- px at 1072 wide in under 25 ms: no finger moves like that
local function grab(x, y)
    local at = gtk.gtk_get_current_event_time()
    if way ~= 1 then
        if line and line.from == "raw" and not line.apart and line.got >= 1 then
            local first = line.first
            line.apart = math.floor(math.sqrt((first[1] - x) ^ 2 + (first[2] - y) ^ 2) + 0.5)
        end
        return { move = function() end, lift = function()            -- in case the touch screen misses the lift: end the line soon after the X server's
            local mine = line
            ui.after(400, function() if line and line == mine then drawn(now_for("raw"), "raw"); finish("only the X server told of the lift"); if raw then raw.mine = nil end end end)
        end }
    end
    if line or not allowed(x, y) then return { move = function() end, lift = function() end } end
    local s, box = begin(x, y, at, "x")
    if box then show(s, box) end
    drawn(now_for("x"), "x")
    local last_x, last_y, last_at = x, y, at
    return {
        move = function(mx, my)
            if not line or line.from ~= "x" then return end
            local t, state = gtk.gtk_get_current_event_time(), ffi.new("int[1]")
            gtk.gtk_get_current_event_state(state)
            if bit.band(state[0], 512) ~= 0 then line.second = true; return end         -- while a second finger is down
            if (mx - last_x) ^ 2 + (my - last_y) ^ 2 > px(JUMP) ^ 2 and (t - last_at) % 4294967296 < 25 then line.jumps = (line.jumps or 0) + 1; return end
            last_x, last_y, last_at = mx, my, t
            local b = add(s, mx, my, t)
            if b then show(s, b) end
            drawn(now_for("x"), "x")
        end,
        lift = function(mx, my)
            if not line or line.from ~= "x" then return end
            if mx ~= last_x or my ~= last_y then local b = add(s, mx, my, gtk.gtk_get_current_event_time()); if b then show(s, b) end; drawn(now_for("x"), "x") end
            finish()
        end,
    }
end

-- The page ------------------------------------------------------------------------------------------------------------------------------
local function change() win:change() end
local function probe()                      -- can ways 2 and 3 be used? Way 3 asks the driver for a fast update of 8 px that are blank anyway
    local path, why = touch_device()
    if not path then off[2] = why
    else
        local fd = ffi.C.open(path, 2048 + 524288)
        if fd < 0 then off[2] = "the touch screen cannot be opened" else ffi.C.close(fd); off[2] = nil end
    end
    if off[2] then off[3] = "as for way 2: " .. off[2]
    elseif not off[3] then
        local board = (kindle.read(kindle.root .. "/proc/device-tree/compatible") or ""):match("^[^%z]*")
        if board ~= setting("DEVICE_BOARD") then off[3] = "this Kindle's screen driver has not been tried"
        else
            local d, why2 = driver.open()
            if not d then off[3] = why2
            else
                local s = sheet()
                local ox, oy = win:origin()
                off[3] = refresh(d, { ox + s.x + s.w - 8, oy + s.y + s.h - 8, 8, 8 }, DU, PARTIAL)
                if off[3] then off[3] = "no fast black and white mode: " .. off[3] end
                driver.close(d)
            end
        end
        off[3] = off[3] or false
    end
    for n = 2, 3 do if off[n] then log("way ", n, " cannot be used: ", off[n]) end end
end
local function set_way(n)
    if off[n] then say("Way " .. n .. " cannot be used here: " .. off[n] .. "."); return end
    finish("the way changed"); raw_close("the way changed")
    way, panel = n, nil
    if n > 1 then
        local good, why = raw_open()
        if not good then off[2] = why; off[3] = "as for way 2: " .. why; log("way ", n, " cannot be used: ", why); way = 1 end
    end
    status = "Way " .. WAYS[way].short .. ": " .. WAYS[way].long .. ". " .. WAYS[way].note .. "."
    change()
end
local pick_way, pick_grey, pick_tool = {}, {}, {}
for n = 1, 3 do pick_way[n] = function() set_way(n) end; pick_tool[n] = function() finish(); tool = n; change() end end
for n = 0, 15 do pick_grey[n] = function() grey, panel = n, nil; change() end end
local function tap_way() finish(); if panel == "way" then panel = nil else probe(); panel = "way" end; change() end
local function tap_pen() finish(); pen = pen % 3 + 1; change() end
local function tap_grey() finish(); panel = panel ~= "grey" and "grey" or nil; change() end
local function tap_sheet() finish("the sheet changed"); sheet_name, panel = sheet_name == "lines" and "shades" or "lines", nil; change() end
local function tap_clear()
    finish("Clear"); local s = sheet()
    cairo.cairo_set_source_rgb(s.cr, 1, 1, 1); cairo.cairo_paint(s.cr); s.cleared = s.cleared + 1; panel = nil; change()
end
local function tap_close() ui.quit() end
local function no_panel() panel = nil; change() end
local function nothing() end

local function bar_box(w, n, caption, label, fn, extra)
    local m, gap = px(56), px(10)
    local bw = math.floor((win.width - 2 * m - 5 * gap) / 6)
    local item = { x = m + (n - 1) * (bw + gap), y = px(8), w = bw, h = px(84), fn = fn, key = "bar|" .. (caption ~= "" and caption or label) .. "|" .. label, paint = function(p, i)
        p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(18) })
        if caption == "" then return p:text({ label = label, size = 32, bold = true, align = "center", x = i.x, y = i.y, w = i.w, h = i.h }) end
        p:text({ label = caption, size = 22, align = "center", x = i.x, y = i.y + px(6), w = i.w })
        p:text({ label = label, size = 28, bold = true, align = extra and "left" or "center", cut = true, x = i.x + px(extra and 18 or 6), y = i.y + px(36), w = i.w - px(extra and 64 or 12) })
        if extra then extra(p, i) end
    end }
    w:put(item)
    return item
end
local function swatch(p, x, y, size, n, chosen)
    local v = n / 15
    cairo.cairo_new_path(p.cr); cairo.cairo_rectangle(p.cr, x, y, size, size); cairo.cairo_set_source_rgb(p.cr, v, v, v); cairo.cairo_fill(p.cr)
    p:box(x, y, size, size, { border = "border", line = chosen and px(7) or px(2) })
    if chosen then p:box(x + px(7), y + px(7), size - px(14), size - px(14), { border = "page", line = px(3) }) end
end

function win.compose(w, width, height)
    bar_box(w, 1, "Way", WAYS[way].short, tap_way)
    bar_box(w, 2, "Pen", PENS[pen][1], tap_pen)
    bar_box(w, 3, "Grey", tostring(grey + 1), tap_grey, function(p, i) swatch(p, i.x + i.w - px(52), i.y + px(36), px(36), grey, false) end)
    bar_box(w, 4, "Sheet", sheet_name == "lines" and "Lines" or "Shades", tap_sheet)
    bar_box(w, 5, "", "Clear", tap_clear)
    close_box = bar_box(w, 6, "", "Close", tap_close)
    local s = sheet()
    if sheet_name == "shades" then
        local m, gap = px(56), px(10)
        local tw = math.floor((width - 2 * m - 2 * gap) / 3)
        for n, name in ipairs(TOOLS) do
            local chosen = n == tool
            w:put({ x = m + (n - 1) * (tw + gap), y = px(BAR) + px(4), w = tw, h = px(TOOLROW) - px(12), fn = pick_tool[n], key = "tool|" .. name .. "|" .. tostring(chosen), paint = function(p, i)
                p:box(i.x, i.y, i.w, i.h, { fill = chosen and "text" or "page", border = "border", corner = px(18) })
                p:text({ label = name, size = 30, bold = true, align = "center", role = chosen and "page" or "text", x = i.x, y = i.y, w = i.w, h = i.h })
            end })
        end
    end
    w:put({ x = 0, y = s.y - px(3), w = width, h = px(3), key = "bar line", paint = function(p, i) p:box(i.x, i.y, i.w, i.h, { fill = "text" }) end })
    if panel then                           -- a band at the top of the sheet; a tap below it closes it
        local rows = panel == "way" and 3 or 2
        local bh = panel == "way" and px(24) + 3 * px(118) or px(70) + 2 * px(120)
        w:put({ x = 0, y = s.y, w = width, h = bh, key = "panel " .. panel, paint = function(p, i)
            p:box(i.x, i.y, i.w, i.h, { fill = "page" }); p:box(i.x, i.y + i.h - px(6), i.w, px(6), { fill = "text" })
            if panel == "grey" then p:text({ label = "16 greys, as the screen shows them", size = 28, bold = true, x = px(56), y = i.y + px(18), w = i.w - px(112) }) end
        end })
        if panel == "way" then
            for n = 1, rows do
                local chosen, why = n == way, off[n]
                w:put({ x = px(56), y = s.y + px(12) + (n - 1) * px(118), w = width - px(112), h = px(108), fn = pick_way[n], key = "way|" .. n .. "|" .. tostring(chosen) .. "|" .. (why or "on"),
                    paint = function(p, i)
                        p:box(i.x, i.y, i.w, i.h, { fill = "page", border = why and "faint" or "border", line = chosen and px(7) or px(3), corner = px(18) })
                        p:text({ label = n .. "  " .. WAYS[n].long, size = 34, bold = true, role = why and "faint" or "text", cut = true, x = i.x + px(24), y = i.y + px(12), w = i.w - px(48) })
                        p:text({ label = why and "Not here: " .. why or WAYS[n].note, size = 26, role = why and "faint" or "text", cut = true, x = i.x + px(24), y = i.y + px(62), w = i.w - px(48) })
                    end })
            end
        else
            local size, gap = math.floor((width - px(112) - 7 * px(10)) / 8), px(10)
            for n = 0, 15 do
                local x, y = px(56) + n % 8 * (size + gap), s.y + px(70) + math.floor(n / 8) * px(120)
                w:put({ x = x, y = y, w = size, h = px(110), fn = pick_grey[n], plain = true, key = "grey|" .. n .. "|" .. tostring(n == grey), paint = function(p, i)
                    swatch(p, i.x, i.y, i.w, n, n == grey)
                    p:text({ label = tostring(n + 1), size = 26, bold = true, align = "center", role = n < 8 and "page" or "text", x = i.x, y = i.y, w = i.w, h = i.h })
                end })
            end
        end
        w:put({ x = 0, y = s.y + bh, w = width, h = s.h - bh, fn = no_panel, plain = true, key = "sheet below the panel|" .. sheet_name .. "|" .. s.cleared, paint = paint_sheet(sheet_name) })
    else
        w:put({ x = s.x, y = s.y, w = s.w, h = s.h, fn = nothing, grab = grab, plain = true, key = "sheet|" .. sheet_name .. "|" .. s.cleared, paint = paint_sheet(sheet_name) })
    end
    w:put({ x = 0, y = height - px(FOOT), w = width, h = px(3), key = "foot line", paint = function(p, i) p:box(i.x, i.y, i.w, i.h, { fill = "text" }) end })
    foot_item = { x = px(56), y = height - px(FOOT) + px(8), w = width - px(112), h = px(FOOT) - px(12), key = "foot|" .. status, paint = function(p, i)
        p:text({ label = status, size = 24, wrap = true, x = i.x, y = i.y, w = i.w }) end }
    w:put(foot_item)
end

-- Covered, locked, closed: the line ends and the touch screen is let go. It is opened again when the page is seen ------------------------------------------
local function seen_again() if way > 1 and front and not locked then local good, why = raw_open(); if not good then log("touch screen not opened again: ", why) end end end
function win.on_cover(now)
    front = now
    if not now then finish("the page was covered"); raw_close("the page is covered") else seen_again() end
end
local lock_turn = 0
ui.listen(0, function(text)
    if text:find("nightModeStateChanged", 1, true) then ui.set_inverted(kindle.dark(ui.inverted)); win:change(); win:redraw(0, 0, win.width, win.height)
    elseif text:find("goingToScreenSaver", 1, true) then lock_turn = lock_turn + 1; locked = true; finish("the Kindle locked"); raw_close("the Kindle locks")
    elseif text:find("outOfScreenSaver", 1, true) then
        lock_turn = lock_turn + 1
        local mine = lock_turn
        ui.after(500, function() if mine == lock_turn then locked = false; seen_again() end end)
    end
end)
ui.ending = function()
    finish("the page closed"); raw_close("the page closed")
    local out = { "Draw test, " .. os.date("%Y-%m-%d %H:%M"),
        "Times are from the touch until our own drawing had reached the X server. They are NOT the time until the line shows on the glass: the e-ink screen takes longer, and only the eye can tell.", "" }
    for n = 1, 3 do
        local t = totals[n]
        local gap = middle(t.gaps)
        local delay, longest, ninety = middle(t.delays)
        if t.lines == 0 then out[#out + 1] = "Way " .. n .. ", " .. WAYS[n].long .. ": " .. (off[n] and "cannot be used here: " .. off[n] or "not tried")
        else out[#out + 1] = string.format("Way %d, %s: %d lines, %d points. Between points: middle %s. Touch to our drawing: first point of a line, middle %s; all points: middle %s, 9 in 10 under %s, longest %s",
            n, WAYS[n].long, t.lines, t.points, ms(gap), ms((middle(t.firsts))), ms(delay), ms(ninety), ms(longest)) end
    end
    kindle.write(summary_file, table.concat(out, "\n") .. "\n")
end
ui.inverted = kindle.dark()
win:show(); ui.run(); os.exit(0)
LUA
mkfifo "$T/events.$$" && exec 3<> "$T/events.$$" && rm -f "$T/events.$$" || exit 1
lipc-wait-event -m -s 0 com.lab126.winmgr nightModeStateChanged >&3 2> /dev/null < /dev/null & W=$!
lipc-wait-event -m -s 0 com.lab126.powerd goingToScreenSaver,outOfScreenSaver >&3 2> /dev/null < /dev/null & P=$!
trap 'kill $W $P 2>/dev/null; rm -rf "$T"' EXIT
trap 'exit 1' TERM INT HUP
cd / && INKTOP_DRAW_SUMMARY="$TMP/inktop-draw-summary.txt" "$T/luajit" "$T/test.lua" <&3 2> "$LOG" 3>&-
