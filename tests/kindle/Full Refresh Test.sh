#!/bin/sh
# Name: Full Refresh Test
# Author: inktop
# DontUseFBInk
# Leaves a faint trace of a grid on the glass, as moving tiles does, and compares the ways to take it away. Changes no settings.
# Never installed. To use it: copy this one file to documents/ on the drive. It needs Inktop. Delete it afterwards.
. "${INKTOP_HOME:-/mnt/us/inktop}/lib/common.sh" || exit 1
T="$TMP/inktop-refresh-test"; LOG="$TMP/inktop-refresh-test.log"
copy_part "$T" || exit 1
cat > "$T/test.lua" <<'LUA'
local here = arg[0]:match("^(.*)/[^/]*$")
package.path = here .. "/?.lua"
local ui, kindle, list = require("ui"), require("kindle"), require("list")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end
local px = ui.px
local win = ui.page()
win.name = "L:A_N:application_PC:T_ID:org.inktop.refreshtest"
win.buffered, win.flat = true, true
local step, said, asking = 0, "Nothing asked yet", false           -- step: above 0 while the grid is drawn, again and again
local function grid(p, i)
    local w, h = math.floor(i.w / 5), math.floor(i.h / 3)
    for n = 0, 14 do
        local x, y = i.x + n % 5 * w + px(8), i.y + math.floor(n / 5) * h + px(8)
        p:box(x, y, w - px(16), h - px(16), { border = "text", line = 4, dash = 12, corner = 20, crisp = true, fill = (n + step) % 2 == 0 and "text" or nil })
    end
end
local function traces()
    if step > 0 or asking then return end
    step = 7; said = "Look for a faint grid now"
    local function next_one()
        step = step - 1; win:change()
        if step > 0 then ui.after(250, next_one) end
    end
    next_one()
end
local function ask(way)
    if step > 0 or asking then return end
    asking = true
    said = way .. ": asked"; win:change()
    ui.after(1000, function()                -- after this page's own drawing, as in the home
        asking = false
        local done, why = ui.full_refresh(way)
        io.stderr:write(way, ", dark mode ", tostring(ui.inverted), ": ", done and "asked" or why, "\n")
        if not done then said = way .. ": " .. why; win:change() end
    end)
end
local ROWS = { { "Make traces", traces }, { "1 driver", function() ask("driver") end }, { "2 driver-turned", function() ask("driver-turned") end }, { "3 eips", function() ask("eips") end } }
function win.compose(w, width, height)
    local y = list.head(ui, w, "Full refresh test", width, nil, nil, said) + px(10)
    y = list.text(ui, w, "Tap Make traces, wait, then tap a way. It should flash once, and the faint grid should be gone. Make traces again before the next way. "
        .. "Then the same in dark mode: the page must not turn light. Now: " .. (ui.inverted and "dark" or "light") .. ".", y, width, { size = 28 }) + px(24)
    for _, r in ipairs(ROWS) do
        w:put({ x = px(56), y = y, w = width - px(112), h = px(84), key = "row|" .. r[1], fn = r[2], paint = function(p, i)
            p:box(i.x, i.y, i.w, i.h, { border = "text", line = 3, corner = 16 }); p:text({ label = r[1], size = 34, bold = true, x = i.x + px(30), y = i.y, w = i.w - px(60), h = i.h }) end })
        y = y + px(100)
    end
    w:put({ x = px(56), y = y + px(10), w = width - px(112), h = px(400), key = "grid " .. step, paint = function(p, i) if step > 0 then grid(p, i) end end })
    w:button("Close", ui.quit)
end
kindle.events(ui, { dark = function() ui.set_inverted(kindle.dark(ui.inverted)); win:change(); win:redraw(0, 0, win.width, win.height) end })
ui.inverted = kindle.dark()
win:show(); ui.run(); os.exit(0)
LUA
mkfifo "$T/events.$$" && exec 3<> "$T/events.$$" && rm -f "$T/events.$$" || exit 1
lipc-wait-event -m -s 0 com.lab126.winmgr nightModeStateChanged >&3 2> /dev/null < /dev/null & W=$!
trap 'kill $W 2>/dev/null; rm -rf "$T"' EXIT
trap 'exit 1' TERM INT HUP
cd / && "$T/luajit" "$T/test.lua" <&3 2> "$LOG" 3>&-
