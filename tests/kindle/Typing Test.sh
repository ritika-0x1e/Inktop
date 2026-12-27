#!/bin/sh
# Name: Typing Test
# Author: inktop
# DontUseFBInk
# Measures Inktop's keyboard, as it was before and with each step of the faster one. Changes no settings. All times stay in /tmp/inktop-typing.log.
# Never installed. To use it: copy this one file to documents/ on the drive. It needs Inktop. Delete it afterwards.
. "${INKTOP_HOME:-/mnt/us/inktop}/lib/common.sh" || exit 1
T="$TMP/inktop-typing-test"
copy_part "$T" || exit 1
cat > "$T/test.lua" <<'LUA'
local here = arg[0]:match("^(.*)/[^/]*$")
package.path = here .. "/?.lua"
local ui, kindle, list, screens = require("ui"), require("kindle"), require("list"), require("screens")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end
local STEPS = { [0] = "0 As it was", "1 Only the text line", "2 Only the letter", "3 A mark, no inverting", "4 Fast letters together", "5 No waiting", "6 Fast keys as well" }
local WORD = "the quick brown fox"
local step, results, log = tonumber(arg[1]), here .. "/results", os.getenv("INKTOP_TYPING_LOG")
local win = ui.page()
win.name = "L:A_N:application_PC:T_ID:org.inktop.typingtest"
win.buffered, win.flat = true, true
local view
local function change() win:change() end
function win.compose(w, width, height) w.steady = view.typing and w.typing or false; w.typing = view.typing; view.compose(w, width, height) end
local function middle(t) table.sort(t); return t[math.ceil(#t / 2)] end
local function measure(typed)               -- one line about what was just typed
    local lines, line_top = {}, nil
    for l in (kindle.read(log) or ""):gmatch("[^\n]+") do local at, what, more = l:match("^(%S+)\t([^\t]*)\t(.*)$"); if what then lines[#lines + 1] = { at = tonumber(at), what = what, more = more } end end
    for _, i in ipairs(win.items) do if (i.key or ""):find("^typed") then line_top = i.y + i.h / 2 end end
    local heard, drawn, letters = {}, {}, 0
    for n, l in ipairs(lines) do
        if l.what == "touch" then
            letters = letters + 1
            local server = tonumber(l.more:match("\t(%d+)$"))
            if server then heard[#heard + 1] = (l.at - server) % 4294967296 end
            for m = n + 1, #lines do
                local y, h = lines[m].more:match("^%d+ (%d+) %d+ (%d+)$")
                if lines[m].what == "drawn" and y and line_top and tonumber(y) <= line_top and line_top < y + h then drawn[#drawn + 1] = lines[m].at - l.at; break end
            end
        end
    end
    local function ms(t) return #t > 0 and string.format("%.0f ms", middle(t)) or "?" end
    return string.format("%s\t%d touches, %s right. To us: %s. Drawn: %s", STEPS[step], letters, typed == WORD and "all" or "NOT", ms(heard), ms(drawn))
end
if step then
    view = screens.ask(ui, { title = STEPS[step], question = "Type this, then Done: " .. WORD, change = change, cancel = ui.quit, done = function(typed)
        local f = io.open(results, "a"); if f then f:write(measure(typed), "\n"); f:close() end
        ui.quit()
    end })
else
    local picks = {}
    for n = 0, 6 do picks[n] = function() os.exit(10 + n) end end
    view = { compose = function(w, width, height)
        local y, said, rows = list.head(ui, w, "Typing test", width, nil, nil, "Type the same words with each one, always as fast as you can"), {}, {}
        for l in (kindle.read(results) or ""):gmatch("[^\n]+") do local name, text = l:match("^([^\t]*)\t(.*)$"); if name then said[name] = text end end
        for n = 0, 6 do rows[#rows + 1] = { label = STEPS[n], key = STEPS[n], fn = picks[n] } end
        list.put(ui, w, { rows = rows, top = y, bottom = y + 7 * ui.px(106), width = width })
        y = y + 7 * ui.px(106) + ui.px(12)
        for n = 0, 6 do if said[STEPS[n]] then y = list.text(ui, w, STEPS[n]:match("^%S+") .. ": " .. said[STEPS[n]], y, width, { size = 24, cut = true }) end end
        local names = {}
        for name in (kindle.read(kindle.root .. "/proc/bus/input/devices") or ""):gmatch('Name="([^"]*)"') do names[#names + 1] = name end
        list.text(ui, w, "Input devices: " .. table.concat(names, ", "), y, width, { size = 24, cut = true })
        w:button("Close", function() os.exit(0) end)
    end }
end
ui.inverted = kindle.dark()
win:show(); ui.run(); os.exit(0)
LUA
trap 'rm -rf "$T"' EXIT
trap 'exit 1' TERM INT HUP
cd / || exit 1
ALL="$TMP/inktop-typing.log"
while :; do
    "$T/luajit" "$T/test.lua" 2>> "$ALL" < /dev/null; N=$(($? - 10))
    [ "$N" -ge 0 ] && [ "$N" -le 6 ] || break
    F=no; S=$N; [ "$N" = 6 ] && { F=yes; S=5; }
    rm -f "$T/times"
    INKTOP_TYPING_STEP=$S INKTOP_FAST_KEYS=$F INKTOP_TYPING_LOG="$T/times" "$T/luajit" "$T/test.lua" "$N" 2>> "$ALL" < /dev/null
    { echo "== $N"; cat "$T/times"; tail -n 1 "$T/results"; } >> "$ALL" 2>/dev/null
done
