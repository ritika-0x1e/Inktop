-- System: battery, memory and space, then what can be chosen. About Inktop holds the rest.
-- Usage: luajit system.lua [place]        place: only the page for the weather's place, for the home
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local kindle, clock, icons, readers = require("kindle"), require("clock"), require("icons"), require("readers")
local list, screens, place, clock_page = require("list"), require("screens"), require("place-page"), require("clock-page")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests
local px = ui.px

local function size(kb) return kb >= 1048576 and string.format("%.1f GB", kb / 1048576) or string.format("%d MB", math.floor(kb / 1024 + 0.5)) end
local function battery()
    local level, charging = kindle.prop("powerd", "battLevel"), kindle.prop("powerd", "isCharging")
    if not level:find("^%d+$") then return "?", "" end
    return level .. "%", charging == "1" and "charging" or ""
end
local function storage()
    if kindle.drive_taken() then return "?", "a computer has it" end
    local all, free = kindle.output("df -k " .. kindle.quote(kindle.us)):match("%s(%d+)%s+%d+%s+(%d+)%s+%d+%%")
    if not all then return "?", "" end
    return size(tonumber(free)), "of " .. size(tonumber(all))
end
local function memory()
    local info = kindle.read(kindle.root .. "/proc/meminfo") or ""
    local all, free = info:match("MemTotal:%s*(%d+)"), info:match("MemAvailable:%s*(%d+)")
    if not all or not free then return "?", "" end
    return size(tonumber(free)), "of " .. size(tonumber(all))
end
local function wifi()
    if kindle.prop("wifid", "cmState") ~= "CONNECTED" then return "Not connected" end
    local name = kindle.output("iwgetid -r"):match("^[^\n]+")
    return name or "Connected"
end
local function programs()                    -- the largest ones. Parts that share memory are each counted in full
    local out = {}
    for name, kb in kindle.output("sed -n 's/^Name:[[:space:]]*//p;s/^VmRSS:[[:space:]]*\\([0-9]*\\).*/=\\1/p' /proc/[0-9]*/status"):gmatch("([^\n]+)\n=(%d+)\n") do
        out[#out + 1] = { name = name, kb = tonumber(kb) }
    end
    table.sort(out, function(a, b) return a.kb > b.kb end)
    return out
end

local win = ui.page()
win.name = "L:A_N:application_PC:T_ID:org.inktop.system"
win.buffered, win.flat = true, true
local ICON, PLACE = icons.load(here .. "/icons/system.svg") or nil, icons.load(here .. "/icons/weather-partly-cloudy.svg") or nil
local view, system, about, clocks
local facts = {}
local message = require("message")(ui, win)
local function change() win:change() end
local function show(v) view = v; change() end
function win.compose(w, width, height)
    w.steady = view.typing and w.typing or false
    w.typing = view.typing
    view.compose(w, width, height)
end
local function measure() facts = { battery = { battery() }, memory = { memory() }, storage = { storage() } } end
local function open() message.say(nil); measure(); show(system) end
local function opens(part) return function() message.say(nil); kindle.start({ "sh", kindle.home .. "/app.sh", part }) end end

-- The rows ---------------------------------------------------------------------------------------------------------------------
local function to_clock() message.say(nil); clocks.prepare(); show(clocks) end
local function to_place() message.say(nil); place.new(ui, { icon = PLACE, change = change, show = show, done = function(said) open(); message.say(said); change() end }) end
local function next_reader()                 -- there are two, so a tap changes to the other one
    local now = readers.chosen(kindle.settings())
    for _, r in ipairs(readers.installed()) do
        if r.id ~= now.id then
            if kindle.set("reader", r.id) then message.say("Read now opens " .. r.name); kindle.tell_home("reload") else message.say("Not saved. Does a computer have the Kindle's drive?") end
            break
        end
    end
    change()
end
local function reset()
    show(screens.confirm(ui, { title = "Reset screen layout?", icon = ICON, text = "Every tile on the home goes back to its first place. Nothing else changes.", yes = "Reset", cancel = open, done = function()
        local good = kindle.save({ cells = false })
        if good then kindle.tell_home("reload") end
        open(); message.say(good and "The tiles are back in their first places" or "Not saved. Does a computer have the Kindle's drive?"); change()
    end }))
end
local function arrange()                    -- on the home, which is behind this page
    if kindle.tell_home("arrange") then return ui.quit() end
    message.say("Open Inktop first"); change()
end
local function screenshot()                  -- counts and saves outside this page, which closes
    if kindle.drive_taken() then message.say("No screenshot: a computer has the drive"); return change() end
    if kindle.start({ "sh", here .. "/screenshot.sh" }) then return ui.quit() end
    message.say("It could not be started"); change()
end
local function no_screenshot()               -- why the last one was not saved, said once
    local file = kindle.tmp .. "/inktop-screenshot/problem"
    local why = kindle.read(file, 200)
    if why then os.remove(file); message.say((why:gsub("%s+$", ""))) end
end
local function fast_keys()
    local on = kindle.settings().fast_keys == "yes"
    message.say(not kindle.set("fast_keys", on and "no" or "yes") and "Not saved. Does a computer have the Kindle's drive?" or on and "The keyboard works as before" or "On test. If letters are doubled or lost, switch it off here")
    change()
end
local row_page = 1
local function rows_on() row_page = row_page + 1; change() end
local function rows_back() row_page = row_page - 1; change() end
local to_dashboard, to_commands = opens("dashboard"), opens("saved")
local function to_about() message.say(nil); facts.wifi, facts.programs = wifi(), programs(); show(about) end

system = { compose = function(w, width, height)
    local settings = kindle.settings()
    local y = list.head(ui, w, "System", width, ICON, nil, message)
    local third = math.floor((width - px(112)) / 3)
    for n, f in ipairs({ { "Battery", facts.battery }, { "Free memory", facts.memory }, { "Free space", facts.storage } }) do
        w:put({ x = px(56) + (n - 1) * third, y = y, w = third, h = px(190), key = table.concat({ f[1], f[2][1], f[2][2] }, "|"), paint = function(p, i)
            p:text({ label = f[1], size = 28, align = "center", x = i.x, w = i.w, y = i.y + px(20), h = px(40) })
            p:text({ label = f[2][1], size = 56, bold = true, align = "center", x = i.x, w = i.w, y = i.y + px(60), h = px(72) })
            p:text({ label = f[2][2], size = 26, align = "center", x = i.x, w = i.w, y = i.y + px(134), h = px(36) })
            if n > 1 then p:box(i.x, i.y + px(30), px(2), i.h - px(60), { fill = "faint" }) end
            p:box(i.x, i.y + i.h - px(2), i.w, px(2), { fill = "faint" })
        end })
    end
    y = y + px(190)
    local rows = {}
    local function row(label, value, fn) rows[#rows + 1] = { label = label, note = value, fn = fn } end
    row("Clock", clock.names[clock.style(settings)], to_clock)
    row("Weather place", place.words(settings) or "Not set", to_place)
    if #readers.installed() > 1 then row("Reader", readers.chosen(settings).name, next_reader) end
    if kindle.exists(kindle.home .. "/dashboard/dashboard.lua") then row("Dashboard", "Preview", to_dashboard) end
    if kindle.exists(kindle.home .. "/saved/saved.lua") then row("Commands", nil, to_commands) end
    row("Screenshot in 5 seconds", nil, screenshot)
    row("Screen layout", nil, arrange)
    row("Reset screen layout", nil, reset)
    row("Fast keys", settings.fast_keys == "yes" and "On test" or "Off", fast_keys)
    row("About Inktop", nil, to_about)
    row_page = list.put(ui, w, { rows = rows, top = y, bottom = list.bottom(ui, height), width = width, page = row_page, on = rows_on, back = rows_back })
    w:button("Close", ui.quit); w:button("Refresh", open)
end }
about = { compose = function(w, width, height)
    local y = list.head(ui, w, "About Inktop", width, ICON)
    local rows = { { label = "Inktop", note = "Version " .. (kindle.read(kindle.home .. "/version", 40) or "?"):gsub("%s+$", "") }, { label = "Wi-Fi", note = facts.wifi } }
    y = y + #rows * px(106)
    list.put(ui, w, { rows = rows, top = y - #rows * px(106), bottom = y, width = width })
    y = list.text(ui, w, "Largest programs", y + px(28), width, { bold = true, size = 34 }) + px(4)
    local largest = {}
    for i, p in ipairs(facts.programs) do if i <= 4 then largest[i] = { label = p.name, note = size(p.kb), key = "program" .. i } end end
    list.put(ui, w, { rows = largest, top = y, bottom = y + #largest * px(106), width = width })
    y = y + #largest * px(106) + px(28)
    list.text(ui, w, "Weather and place search: Open-Meteo.com, CC BY 4.0. Place names: GeoNames.\nThe clock Classic: DM Serif Display, SIL Open Font License 1.1.\nEverything Inktop uses is listed in docs/credits.md of its project.\n\nFiles, Gallery and Browser leave the folders of programs alone. Terminal, Remote and a computer on the cable can change everything.", y, width, { size = 28 })
    w:button("Back", open); w:button("Refresh", to_about)
end }
clocks = clock_page(ui, { icon = ICON, message = message, change = change, redraw = function() if view == clocks then change() end end, back = open })

ui.every(clock.wait, function() if view == clocks then change() end end)
kindle.events(ui, { dark = function()
    ui.set_inverted(kindle.dark(ui.inverted)); change(); win:redraw(0, 0, win.width, win.height)
end })
ui.inverted = kindle.dark()
if arg[1] == "place" then
    view = { compose = function() end }
    place.new(ui, { icon = PLACE, change = change, show = show, done = function(said) if said and said:find("^Not saved") then measure(); view = system; message.say(said); change() else ui.quit() end end })
else measure(); no_screenshot(); view = system end
win:show()
ui.run()
os.exit(0)
