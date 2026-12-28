#!/bin/sh
# Name: Dark Mode Test
# Author: inktop
# DontUseFBInk
# Shows what this Kindle's display does to text, boxes and pictures in dark mode. Changes nothing. Switch dark mode while it is open.
# Never installed. To use it: copy this one file to documents/ on the drive. It needs Inktop. Delete it afterwards.
. "${INKTOP_HOME:-/mnt/us/inktop}/lib/common.sh" || exit 1
T="$TMP/inktop-dark-test"; LOG="$TMP/inktop-dark-test.log"
copy_part "$T" || exit 1
cat > "$T/test.lua" <<'LUA'
local here = arg[0]:match("^(.*)/[^/]*$")
package.path = here .. "/?.lua"
local ui, kindle, list = require("ui"), require("kindle"), require("list")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end
local ffi = require("ffi")
pcall(ffi.cdef, "void *cairo_image_surface_create_for_data(void *, int, int, int, int);")
pcall(ffi.cdef, "void cairo_set_source_surface(void *, void *, double, double);")
local cairo, px = ffi.load("libcairo.so.2"), ui.px
-- The same picture both ways: from black on the left to white on the right, with a white square at the left and a black one at the right
local W, H = 320, 160
local grey, colour = ffi.new("uint8_t[?]", W * H), ffi.new("uint32_t[?]", W * H)
for y = 0, H - 1 do for x = 0, W - 1 do
    local v = math.floor(x * 255 / (W - 1))
    if y >= 50 and y < 110 then if x >= 30 and x < 90 then v = 255 elseif x >= 230 and x < 290 then v = 0 end end
    grey[y * W + x], colour[y * W + x] = v, v * 65793
end end
local file = here .. "/test-picture"
local f = assert(io.open(file, "wb")); f:write("P5\n", W, " ", H, "\n255\n", ffi.string(grey, W * H)); f:close()
local surface = cairo.cairo_image_surface_create_for_data(colour, 1, W, H, W * 4)
local win = ui.page()
win.name = "L:A_N:application_PC:T_ID:org.inktop.darktest"
win.buffered, win.flat = true, true
function win.compose(w, width, height)
    local y = list.head(ui, w, "Dark mode test", width, nil, nil, "Now: " .. (ui.inverted and "dark" or "light") .. ". Switch dark mode and look again") + px(20)
    local function part(name, should, h, paint)
        w:put({ x = px(56), y = y, w = px(340), h = px(h), key = name .. tostring(ui.inverted), paint = paint })
        w:put({ x = px(430), y = y, w = width - px(486), h = px(h), key = "words " .. name, paint = function(p, i)
            p:text({ label = name, size = 32, bold = true, x = i.x, y = i.y, w = i.w })
            p:text({ label = should, size = 28, wrap = true, x = i.x, y = i.y + px(48), w = i.w }) end })
        y = y + px(h) + px(40)
    end
    part("1. Text", "Light: black on white. Dark: white on black.", 170, function(p, i) p:text({ label = "Inktop", size = 80, bold = true, x = i.x, y = i.y, w = i.w, h = i.h }) end)
    part("2. Box", "Light: black. Dark: white.", 170, function(p, i) p:box(i.x, i.y, px(320), px(160), { fill = "text" }) end)
    part("3. Picture, as Inktop shows it", "Always the same: black at the left with a white square, white at the right with a black square.", 210, function(p, i) p:picture(file, i.x, i.y) end)
    part("4. The same, without Inktop's correction", "Light: the same as 3. Dark: the other way round, because the display turns everything round.", 210, function(p, i)
        cairo.cairo_set_source_surface(p.cr, surface, i.x, i.y); cairo.cairo_rectangle(p.cr, i.x, i.y, W, H); cairo.cairo_fill(p.cr) end)
    list.text(ui, w, "If 3 changes with dark mode, DISPLAY_INVERTS_PICTURES in device.conf is wrong for this Kindle.", y, width, { size = 28 })
    w:button("Close", ui.quit)
end
kindle.events(ui, { dark = function() ui.set_inverted(kindle.dark(ui.inverted)); win:change(); win:redraw(0, 0, win.width, win.height); io.stderr:write("dark mode: ", tostring(ui.inverted), "\n") end })
ui.inverted = kindle.dark()
win:show(); ui.run(); os.exit(0)
LUA
mkfifo "$T/events.$$" && exec 3<> "$T/events.$$" && rm -f "$T/events.$$" || exit 1
lipc-wait-event -m -s 0 com.lab126.winmgr nightModeStateChanged >&3 2> /dev/null < /dev/null & W=$!
trap 'kill $W 2>/dev/null; rm -rf "$T"' EXIT
trap 'exit 1' TERM INT HUP
cd / && "$T/luajit" "$T/test.lua" <&3 2> "$LOG" 3>&-
