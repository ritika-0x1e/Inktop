-- Remote's page: off, starting, on, problem. Opened by open.sh.
-- The work is done by connect.sh, which writes what is going on to a small file. This page only shows that file and starts connect.sh,
-- so closing the page, or a crash of it, changes nothing about Remote.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")

local LIST = (os.getenv("INKTOP_HOME") or "/mnt/us/inktop") .. "/keys/authorized_keys"
local STATE = (os.getenv("INKTOP_TMP") or "/tmp") .. "/inktop-remote.state"
local BACKEND = "sh '" .. here .. "/connect.sh' "
local PATIENCE = tonumber(os.getenv("INKTOP_PATIENCE")) or 60      -- seconds before the page stops waiting for connect.sh
local WIFI_SECONDS = tonumber(os.getenv("INKTOP_WIFI_SECONDS")) or 60       -- its name is asked for this often, and when the network changes
local ROUTES = (os.getenv("INKTOP_ROOT") or "") .. "/proc/net/route"        -- another text when the Kindle joins or leaves a network
local OLD = 12 * 3600                                              -- a reason older than this is not shown any more

local function read(path) local f = io.open(path); local s = f and f:read("*a"); if f then f:close() end; return s end
local function uptime() return tonumber(read("/proc/uptime"):match("^[%d.]+")) end

local function read_state()
    local raw, s = read(STATE) or "", { state = "off" }
    for name, value in raw:gmatch("(%w+)=([^\n]*)\n") do s[name] = value end
    s.raw = raw
    return s
end

local function gone(s)                      -- connect.sh died before it could say how it ended?
    if s.state == "off" or s.state == "problem" then return false end
    local command = read("/proc/" .. (s.pid or "none") .. "/cmdline") or ""
    return not command:find("connect.sh", 1, true) and read_state().raw == s.raw       -- it may just have finished normally
end

local laptops, list_text = {}, nil
local function read_list()                  -- the laptops that are always allowed. Was there anything new?
    local list = read(LIST)
    if list and list ~= list_text then
        list_text = list
        laptops = {}
        for line in (list .. "\n"):gmatch("([^\n]*)\n") do
            local key, name = line:match("^ssh%-ed25519 ([%w+/=]+) *(.*)$")
            if key then laptops[#laptops + 1] = { key = key, name = name ~= "" and name or "No name" } end
        end
        return true
    end
end

-- Asking for the Wi-Fi's name starts several programs: nearly all the work of this page. Only the Off screen needs it; while Remote is on, it is in the state.
local wifi, wifi_due, routes, changed = "", 0, nil, false
local function wifi_is_due()
    local now = read(ROUTES) or ""
    if routes and now ~= routes then wifi_due, changed = 0, true end
    routes = now
    return uptime() >= wifi_due
end
local function ask_wifi()
    local p = io.popen(BACKEND .. "wifi 2>/dev/null")
    wifi = p and p:read("*l") or ""
    if p then p:close() end
    wifi_due = uptime() + (changed and 5 or WIFI_SECONDS)               -- just changed: the name can come a moment later
    changed = false
end

local function tmp_full()
    local f = io.open(STATE .. ".try", "w")
    local good = f and f:write("x") and f:flush()
    if f then f:close() end
    os.remove(STATE .. ".try")
    return not good
end

local waiting                               -- after a tap: { want, raw, since }, until connect.sh answers
local win, refresh = ui.page(), nil
local function order(what)
    waiting = { want = what:match("^%a+"), raw = read_state().raw, since = uptime() }
    os.execute("setsid " .. BACKEND .. what .. " < /dev/null > /dev/null 2>&1 &")
    refresh()
end
local by_cable = false                      -- chosen on the Off screen
local function turn_on() order(by_cable and "on cable" or "on") end
local function turn_off() order("off") end
local function close() ui.quit() end
local function switch_link() by_cable = not by_cable; refresh() end

local view = { name = "main" }              -- main, list, or remove (one laptop)
local function go(name, laptop, page) return function() view = { name = name, laptop = laptop, page = page }; refresh() end end
local show_main, show_list = go("main"), go("list", nil, 1)
local chosen = {}                           -- one function for each laptop, so that its row stays the same row
local function choose(l) chosen[l.key] = chosen[l.key] or go("remove", l); return chosen[l.key] end
local pages = {}
local function show_page(n) pages[n] = pages[n] or go("list", nil, n); return pages[n] end
local function remove()
    os.execute(BACKEND .. "remove '" .. view.laptop.key .. "' < /dev/null > /dev/null 2>&1")
    show_list()
end

local clocks = {}
local function clock(at)                    -- seconds since the Kindle started, as a time of day
    local now = os.time() + tonumber(at) - uptime()
    if not clocks[at] or math.abs(clocks[at] - now) > 5 then clocks[at] = now end       -- the clock was changed. Smaller steps are rounding
    return os.date("%H:%M", math.floor(clocks[at] + 0.5))
end
local function count(n) return n == 1 and "1 laptop" or n .. " laptops" end
local function add_text(w, s) if s and s ~= "" then w:text(s) end end

local ARROW = "  \226\128\186"                -- a small arrow: this row can be tapped
local function laptops_row(w) w:row("Allowed laptops", (#laptops == 0 and "None" or tostring(#laptops)) .. ARROW, show_list) end

local screens = {}
function screens.off(w, s)
    w:title("Remote is off")
    if s.reason and s.reason ~= "" and uptime() - (tonumber(s.at) or 0) < OLD then
        w:text("It turned off at " .. (s.clock or "?") .. ". " .. s.reason)
        add_text(w, s.hint)
    end
    if s.replug == "1" and uptime() - (tonumber(s.at) or 0) < OLD then w:text("To use the cable as a drive, unplug it and plug it in again.") end
    w:text("Remote lets a laptop you allow open a terminal on this Kindle. While it is off, no laptop can connect or ask.")
    w:row("Connect over", (by_cable and "USB cable" or "Wi-Fi") .. ARROW, switch_link)
    if not by_cable then w:row("Wi-Fi", wifi ~= "" and wifi or "Not connected") end
    laptops_row(w)
    if by_cable then w:small("Unplug the cable before you turn it on. While Remote is on, the cable is a network and not a drive.") end
    w:button("Close", close)
    w:main("Turn on", turn_on)
end
function screens.starting(w) w:title("Remote"); w:text("Starting...") end
function screens.stopping(w) w:title("Remote"); w:text("Turning off...") end
function screens.on(w, s)
    local n, waits = tonumber(s.laptops) or 0, tonumber(s.waiting)          -- waits: for the Wi-Fi, until then
    w:title(waits and "Remote is waiting" or "Remote is on")
    if waits then w:text("The Wi-Fi is gone. If the same one comes back before " .. clock(waits) .. ", Remote goes on. If not, it turns off.")
    else
        w:text("On the laptop, in the Inktop folder, run:")
        w:command("./laptop/connect.sh " .. (s.link == "cable" and "cable" or s.address or "?"))
    end
    if s.link == "cable" then w:row("Connect over", "USB cable") elseif waits then w:row("Waiting for", s.wifi) else w:row("Wi-Fi", s.wifi ~= "" and s.wifi or "Unknown") end
    w:row("Connected", n == 0 and "No laptop" or count(n))
    local limit, idle = tonumber(s["until"]), tonumber(s.ends)
    w:row(limit and "Turns off at " .. clock(limit) or "Turns off by itself", limit and idle and idle >= limit and "Time limit"
        or n == 0 and idle and "At " .. clock(idle) .. " if no laptop connects" or (s.minutes or "?") .. " min after the last one leaves")
    laptops_row(w)
    if s.link == "cable" then w:small("Plug the cable in now, if it is not in yet.") end
    if s.button == "off" then w:small("The power button does not lock the Kindle while Remote is on.") end
    if not waits then w:small("A new laptop asks first: a popup opens here with a 6-digit code to compare.") end
    w:button("Close, keep it on", close)
    w:main("Turn off", turn_off)
end
function screens.problem(w, s)
    w:title(s.stuck and "Remote is not fully off" or "Remote did not start")
    add_text(w, s.reason); add_text(w, s.hint)
    w:button("Close", close)
    w:main("Try again", s.stuck and turn_off or turn_on)
end

local PER_PAGE = 9
function screens.list(w)
    local last = math.max(1, math.ceil(#laptops / PER_PAGE))
    local page = math.min(view.page or 1, last)
    w:title("Allowed laptops")
    w:text(#laptops == 0 and "None yet. Turn Remote on and connect from a laptop: it then asks here."
        or "These connect without asking while Remote is on. Tap one to remove it.")
    for n = (page - 1) * PER_PAGE + 1, math.min(#laptops, page * PER_PAGE) do w:row(laptops[n].name, "Remove" .. ARROW, choose(laptops[n])) end
    w:button("Back", show_main)
    if last > 1 then w:button("Page " .. page .. " of " .. last .. ARROW, show_page(page % last + 1)) end
end
function screens.remove(w)
    w:title("Remove this laptop?")
    w:row("Name", view.laptop.name)
    w:text("Its open sessions end now. To connect again it has to ask, and you decide in the popup.")
    w:button("Cancel", show_list)
    w:main("Remove", remove)
end

local function current()                    -- which screen, and what it needs
    local s = read_state()
    if waiting then
        local answered = s.raw ~= waiting.raw and not (waiting.want == "off" and s.state == "on")
        if answered or waiting.want == s.state then waiting = nil
        elseif uptime() - waiting.since > 5 and tmp_full() then           -- then connect.sh cannot write its answer either
            return "problem", { stuck = waiting.want == "off" or nil, reason = "The Kindle's space for temporary files, /tmp, is full.",
                hint = "Restart the Kindle: hold power about 40 seconds. After that Remote is off." }
        elseif uptime() - waiting.since < PATIENCE then return waiting.want == "on" and "starting" or "stopping", s
        else
            return "problem", { stuck = waiting.want == "off" or nil, reason = "Remote did not answer.",
                hint = "Try again. If that does not help, restart the Kindle: hold power about 40 seconds." }
        end
    end
    if gone(s) then order("off"); return "stopping", s end          -- clean up what is left; it then says why
    return screens[s.state] and s.state or "off", s
end

local shown, last, clock_was, turn, off_shown
local function clock_now() return os.time() - uptime() end              -- moves only when somebody changes the clock
function refresh()
    local name, s = current()
    last, clock_was = s, clock_now()
    local calm = name == "off" or name == "on"
    if not calm then view = { name = "main" } end                   -- news goes before the list
    if calm then read_list() end
    off_shown = name == "off" and view.name == "main" and not by_cable
    if off_shown and wifi_is_due() then ask_wifi() end
    local key = { name, s.raw or s.reason }
    if calm then
        for _, l in ipairs(laptops) do key[#key + 1] = l.key .. l.name end
        key[#key + 1] = wifi .. tostring(by_cable) .. (tonumber(s["until"]) and clock(tonumber(s["until"])) or "") .. (tonumber(s.ends) and clock(tonumber(s.ends)) or "")
            .. (tonumber(s.waiting) and clock(tonumber(s.waiting)) or "")
    end
    if view.name ~= "main" then key[1], key[2] = view.name .. (view.page or view.laptop.key), ""; name = view.name end
    key = table.concat(key, "\n")
    if key == shown then return end
    shown = key
    win:change(function(w) screens[name](w, s) end)
end

-- Once a second. While nothing changes this reads three or four small files and starts nothing.
local function look()
    turn = ((turn or 0) + 1) % 2
    if waiting or (read(STATE) or "") ~= last.raw or gone(last) or math.abs(clock_now() - clock_was) > 5
        or off_shown and wifi_is_due() or turn == 0 and screens[last.state] and read_list() then refresh() end
end

-- An old problem that left nothing behind is not news when the page is opened again.
local first = read_state()
if first.state == "problem" and not first.stuck then os.remove(STATE) end
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests
refresh()
ui.every(1000, look)                        -- the news from connect.sh, only while somebody can see it
win:show()
ui.run()
