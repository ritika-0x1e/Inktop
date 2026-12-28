-- Inktop's home: wallpaper, clock, weather and tiles. Started by home.sh, which also restarts it.
-- Usage: luajit home.lua first|back|again          back: from the Home button on a page, so Amazon's home does not open next
--      again: after a crash, so it must not jump over what the owner is doing
-- What the Kindle does arrives as lines on the standard input. This writes what it notices to stderr, which is the log.
-- Its parts: front.lua (coming back), grid.lua (the tiles), weather.lua and weather-view.lua, and lib/clock.lua and lib/paper.lua.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local kindle, clock, paper, readers = require("kindle"), require("clock"), require("paper"), require("readers")
local apps, grid, front, weather, view = require("apps"), require("grid"), require("front"), require("weather"), require("weather-view")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests

local AMAZON = os.getenv("AMAZON_HOME") or "com.lab126.KPPMainApp"
local OPENER = os.getenv("AMAZON_HOME_OPENER") or "com.lab126.booklet.home"
local LAUNCHER = os.getenv("LIBRARY_LAUNCHER") or "tech.hackerdude.shell_integration.launcher"
local PATIENCE = tonumber(os.getenv("INKTOP_PATIENCE")) or 10          -- seconds until an app must be in front
local px, now = ui.px, ui.now
local function log(...) io.stderr:write(string.format("%.2f ", now()), string.format(...), "\n") end
kindle.slow = function(what, seconds) log("slow: %.1f s for %s", seconds, what) end

local home = { log = log, now = now, after = ui.after, exists = kindle.exists, paused_file = here .. "/paused", locked = false, drive = kindle.drive_taken() }
local settings = kindle.settings()
local win = ui.page()
home.win = win
win.name = "L:A_N:application_PC:T_ID:org.inktop.home"
win.home = true                             -- it stays when it is covered, and home.sh sees to it that there is only one
win.buffered, win.steady, win.holds = true, true, true

-- When it may draw -------------------------------------------------------------------------------------------------------
-- KOReader and Verso draw straight to the screen, without a window, so being in front as a window says nothing while they run.
function home.blocked()
    return home.locked and "locked" or home.drive and "a computer has the drive" or kindle.reader_runs() and "a reader has the screen" or nil
end
-- Before coming to the front. The events come from separate programs, so "Amazon's home has opened" can overtake "locked" or "a computer has
-- the drive". So also ask how things are now.
function home.blocked_now()
    return home.blocked() or kindle.drive_taken() and "a computer has the drive" or kindle.locked() and "locked" or nil
end
win.quiet = function() return home.locked or kindle.reader_runs() end
local function awake() return win.front and not home.blocked() end
function home.switched_off() return kindle.exists(kindle.us .. "/DESKTOP_OFF") end
function home.quit() ui.quit() end
local ahead = front.start(home)
win.on_map = ahead.answered

-- Opening apps -----------------------------------------------------------------------------------------------------------
local busy                                   -- the tile that was tapped, until its app is in front
win.deaf = function() return busy ~= nil end
local function rest()                        -- the app shows, or failed to
    local b = busy
    busy = nil
    if b and b.item and b.item.pressed then win:invert(b.item, false) end
end
local popup
local function problem(title, text)
    if popup and not popup.gone then popup:close() end
    popup = ui.popup(title, 520)
    popup:text(text)
    popup:button("Close", function() popup:close() end)
    popup:show()
end
local function watch_app(b)                  -- a reader has no window that could cover ours, so ask for it while it starts
    if busy ~= b then return end
    if kindle.reader_runs() then log("%s is in front, without a window", b.name); b.bare = true; return rest() end
    if now() - b.at > PATIENCE then
        log("%s did not open", b.name); rest()
        if b.seen then return end
        return problem(b.name .. " did not open", "It is not in front after " .. PATIENCE .. " seconds. It may still come, or something is wrong with it.")
    end
    ui.after(500, function() watch_app(b) end)
end
local function amazon_home()
    log("Kindle home was tapped")
    kindle.start({ "lipc-set-prop", "com.lab126.appmgrd", "start", "app://" .. OPENER })
    ahead.pause()
    -- Amazon's home may still count as the app in front. Then opening it changes nothing, so also step aside.
    ui.after(700, function() if ahead.paused and win.front then win:hide() end; rest() end)
end
local function open_app(a, item)
    busy = { item = item, name = a.name, at = now() }
    ahead.other_app()                        -- or we would come back over the app that is just opening
    if a.run == "@kindle-home" then return amazon_home() end
    if kindle.drive_taken() then rest(); return problem("The drive is in use", "A computer has the Kindle's drive. Eject it there, then try again.") end
    local argv = a.argv or { "sh", "-c", a.run }
    if a.run == "@reader" then
        local r = readers.chosen(settings)
        if not r then rest(); return problem("There is no reader", "Neither KOReader nor Verso is on this Kindle.") end
        argv, busy.name = r.argv, r.name
    end
    log("opens %s", busy.name)
    local b = busy
    local pid = kindle.start(argv, function(code)
        log("%s ended with %d", b.name, code)
        -- A reader drew over our page without the window system knowing. Its script opens Amazon's home as its last step; if that
        -- does not happen, our page is still in front, but the glass shows the book.
        -- Drawn in full since the end, for example because it came to the front: then the book is gone from the glass, and once more would only flash.
        local ended = now()
        if b.bare then ui.after(3000, function()
            if not awake() then return end
            if win.whole_at and win.whole_at > ended then return log("not drawn again: the whole page was drawn %.2f s after %s had ended", win.whole_at - ended, b.name) end
            win:redraw(0, 0, win.width, win.height, b.name .. " has ended"); home.stays()
        end) end
        if busy == b and code ~= 0 and not b.seen then rest(); problem(b.name .. " did not open", "Its command ended with the error " .. code .. ".") end
    end)
    if not pid then rest(); return problem(b.name .. " did not open", "It could not be started.") end
    ui.after(500, function() watch_app(b) end)
end

-- The tiles --------------------------------------------------------------------------------------------------------------
local refresh, whole, tiles_move
-- Moving tiles leaves a faint trace on the glass, and so does what was there before the home came to the front: Amazon's home, an app, a reader. When moving has
-- ended, or the home is in front to stay (front.lua says when), the glass is refreshed in full, once: after the last drawing, never while tiles move, and not over an app.
-- Then it waits until the page is in front again. Not after unlocking: the lock picture has cleaned the glass.
local SETTLE = 0.6                           -- seconds from a drawing until it surely is on the glass
local traces, cleaning = false, false
local function clean_glass()
    if not traces or cleaning then return end
    cleaning = true
    ui.after(SETTLE * 1000, function()
        cleaning = false
        if tiles_move() or busy or not awake() or ahead.unsettled() then return end          -- the next drawing asks again, or home.stays
        if win.drawn_at and now() - win.drawn_at < SETTLE - 0.05 then return clean_glass() end
        if not traces then return end
        traces = false
        local way, why = ui.full_refresh()
        log("full refresh: %s", way or "not done, " .. why)
    end)
end
function home.stays() if not home.locked then traces = true; clean_glass() end end
local by_lock, covered_at = false, 0         -- by_lock: it is the lock screen that covers the page, not an app
local tiles = grid.new({ ui = ui, win = win, log = log, now = now, after = ui.after, blocked = home.blocked,
    save = function(text) if not kindle.set("cells", text) then return false end; settings.cells = text; return true end,
    not_saved = function() problem("Not saved", "The tile is back in its old place. Does a computer have the Kindle's drive, or is it full?") end,
    ended = function() traces = not home.locked; if awake() then whole("moving tiles has ended") else win:change() end end })
function tiles_move() return tiles.moving end
function win.on_whole(why) log("the whole page was drawn: %s", why); clean_glass() end
tiles.h.tap = function(a) open_app(a, tiles:item_of(a)) end
local function load_tiles() tiles:set(apps.list(log), settings.cells) end
load_tiles()

-- Weather ----------------------------------------------------------------------------------------------------------------
local KEPT = kindle.tmp .. "/inktop-weather"
local report = weather.from_line(kindle.read(KEPT))
local asking, asked, looked, answered = false, 0, 0, false
local function forget_weather() report = nil; asked, looked, answered = 0, 0, false; os.remove(KEPT) end        -- it was for another place
local function ask_weather(tapped)
    local lat, lon = weather.place(settings)
    if not lat or asking then return end
    local t = os.time()
    local old = report and (report.at > t and math.huge or t - report.at) or math.huge
    if tapped then if old <= weather.TAP_AFTER or math.abs(t - asked) < 60 then return end          -- once a minute at most
    elseif old < weather.ASK_EVERY or math.abs(t - asked) < weather.ASK_EVERY or math.abs(t - looked) < 600 then return end
    asking, looked = true, t                 -- looked: whether Wi-Fi is on
    os.remove(KEPT .. ".answer")
    kindle.start({ "sh", here .. "/weather.sh", lat, lon, KEPT .. ".answer" }, function(code)
        asking, answered = false, true
        if lat ~= weather.place(settings) or lon ~= select(2, weather.place(settings)) then return ask_weather() end          -- the place was changed meanwhile
        if code ~= 3 then asked = t end      -- without Wi-Fi nothing was asked
        local new = code == 0 and weather.read(kindle.read(KEPT .. ".answer"), os.time())
        if code == 0 and not new then log("weather: the answer was not understood") elseif code ~= 0 then log("weather: no answer, %d", code) end
        if new then report = new; kindle.write(KEPT, weather.line(new)) end
        if awake() and not tiles.moving then win:change() end
    end)
end
local function weather_tap()
    if tiles.moving then return end
    view.shown = not view.shown
    win:change()
    if view.shown then ask_weather(true) end
end
local function set_place()
    if not tiles.moving then open_app({ name = "Weather place", run = "place", argv = { "sh", kindle.home .. "/app.sh", "system", "place" } }) end
end

-- The page ---------------------------------------------------------------------------------------------------------------
local picture, paper_count, looks, judged = nil, 0, {}, nil           -- picture: the wallpaper, made ready, or nil for a plain page
local time
local function field(w, x, y, width, height) return paper.look(ui, picture, px(x), px(y) - w.top, px(width), px(height)) end
function win.compose(w, width, height)
    local screen_w, screen_h = ui.screen_size()
    w.top = screen_h - height                -- where the page starts: places are on the whole screen
    local function Y(n) return px(n) - w.top end
    local which = tostring(picture and settings.wallpaper) .. tostring(ui.inverted) .. paper_count .. height
    if judged ~= which then judged = which; looks = { clock = field(w, 56, 126, 460, 206), weather = field(w, 600, 126, 416, 206) } end
    if picture then
        w:put({ x = 0, y = 0, w = width, h = height, key = "paper " .. which, paint = function(p) p:picture(picture, 0, 0) end })
    end
    time = clock.now()
    local style = clock.style(settings)
    for _, part in ipairs(clock.parts(ui, style, time, px(56), Y(100 + clock.GAP))) do
        w:put({ x = part.x, y = part.y, w = part.w, h = part.h, key = "clock " .. style .. " " .. part.text .. " " .. looks.clock.role .. (looks.clock.edge or ""),
            paint = function(p) part.draw(p, looks.clock) end })
    end
    local place = weather.place(settings) ~= nil
    view.put(ui, w, { here = here, report = place and weather.fresh(report, os.time()) and report, place = place, waiting = not report and not answered, clock = os.time(),
        look = looks.weather, tap = weather_tap, set_place = set_place, Y = function(n) return Y(n) + clock.shift(ui, style) end })
    tiles:put(w, w.top)
end

function refresh()                           -- draws only what differs. Nothing is drawn over a finger that moves a tile
    if tiles.moving then return end
    win:change(); win:wake(); clean_glass()
end
function whole(why)                          -- everything once
    win:change(); win:redraw(0, 0, win.width, win.height, why); win:wake()
end
local arrange_until = 0                      -- Screen layout was tapped in System, which then closes: until then the page has time to come to the front
local function arrange() if now() < arrange_until and awake() then arrange_until = 0; tiles:arrange() end end
local function check_sleep() if awake() then refresh(); ask_weather() end end
function win.on_cover(is_front)
    log("the home is %s", is_front and "in front" or "covered")
    if is_front then
        if not by_lock then ahead.uncovered() end
        by_lock = false
    else ahead.hidden(); by_lock, covered_at = home.locked, now() end
    if is_front then ahead.answered(); ui.after(50, function() check_sleep(); arrange() end); return end
    view.shown = false
    tiles:finish("something else is in front")
    if busy then rest() end
    ahead.covered()
end
local function memory()
    log("memory: %d MB available, home %.1f MB", (kindle.read(kindle.root .. "/proc/meminfo") or ""):match("MemAvailable:%s*(%d+)") / 1024,
        (kindle.read("/proc/self/status") or ""):match("VmRSS:%s*(%d+)") / 1024)
end
local hour
local function tick()
    if awake() then
        refresh(); ask_weather()
        if hour ~= time.hour then hour = time.hour; pcall(memory) end
    end
    ui.after(clock.wait(), tick)
end

-- What the Kindle tells --------------------------------------------------------------------------------------------------
local round = 0
local function prepare(done)
    round = round + 1
    local mine = round
    paper.prepare(ui, settings, win.width or ui.screen_size(), select(2, ui.screen_size()), paper.HOME, function(path, why)
        if mine ~= round then return end     -- settings changed again meanwhile; that round draws
        if why then log("%s: plain page", why) end
        picture = path
        done()
    end)
end
local function reload()                      -- settings, tiles or the wallpaper may have changed
    if kindle.drive_taken() then return end
    tiles:finish("the settings are read again")
    local old = settings
    settings = kindle.settings()
    if weather.place(settings) ~= weather.place(old) or select(2, weather.place(settings)) ~= select(2, weather.place(old)) then forget_weather() end
    load_tiles()
    prepare(function()
        if settings.wallpaper ~= old.wallpaper then paper_count = paper_count + 1 end
        if awake() then refresh(); ask_weather() end
    end)
end
local gave_back = 0
local function drive_back(turn, tries)       -- the computer let go, but the drive can take a while to be there again
    if turn ~= gave_back then return end     -- a newer event counts
    home.drive = kindle.drive_taken()
    if home.drive then return ui.after(tries < 30 and 1000 or 10000, function() drive_back(turn, tries + 1) end) end
    if home.switched_off() then log("DESKTOP_OFF found: the home ends"); return ui.quit() end
    local there, places = pcall(require, "places")          -- comes with Files. A folder that the computer removed is forgotten before something else gets its name
    if there then places.tidy() end
    reload()
    ahead.unblocked()
end
local function dark_changed(again)
    local mode = kindle.dark(ui.inverted)
    if mode ~= ui.inverted then
        ui.set_inverted(mode)
        tiles:finish("dark mode changed")
        whole("dark mode changed")          -- also behind another app: then only the kept page is drawn, and it is right when that app goes
    elseif not again then ui.after(1500, function() dark_changed(true) end) end         -- the event can come before the setting
end
local app
ui.listen(0, function(line)
    log("%s", line)
    if line == "stop" then return ui.quit() end
    if line == "reload" then return reload() end
    if line == "show" then                   -- tapped in the library. The launcher ends now, and Amazon's home opens once more over us
        reload()
        if not win.mapped then ahead.raise("it was hidden") end
        return ahead.asked_for("the tap", false)
    end
    if line == "back" then                   -- the Home button of a page that we had opened. That page is going now, and then ours shows by itself: the same as after its Close
        return ui.after(700, function()      -- unless something else lies between
            if ahead.paused or not win.front then ahead.asked_for("the Home button", true) end
        end)
    end
    if line == "arrange" then
        arrange_until = now() + 10
        if not win.mapped then ahead.raise("it was hidden"); ahead.asked_for("Screen layout", true) end
        return arrange()
    end
    local there, name = line:match('appActivating (%d) "([^"]+)"')          -- 0: it opens, 1: it is there
    if name and name ~= LAUNCHER then
        if name == OPENER then name = AMAZON end
        app = name
        if name ~= AMAZON then
            if busy then busy.seen = true end
            ahead.other_app()
        elseif there == "1" then ahead.opened() end
    end
    if line:find("goingToScreenSaver", 1, true) then
        by_lock = win.front or by_lock or now() - covered_at < 2         -- the lock screen can cover the page before this is heard
        home.locked = true; traces = false; ahead.locked()               -- the lock picture cleans the glass
        tiles:finish("the Kindle is locked")
    elseif line:find("outOfScreenSaver", 1, true) then
        home.locked = false
        ui.after(500, function() check_sleep(); win:wake() end)
        ahead.unblocked(true)
    end
    local mode = line:match("driveModeStateChanged%D*(%d)")
    if mode then
        gave_back = gave_back + 1
        local turn = gave_back
        if mode ~= "0" then home.drive = true; tiles:finish("a computer has the drive") else ui.after(1000, function() drive_back(turn, 1) end) end
    end
    if line:find("nightModeStateChanged", 1, true) then dark_changed() end
end)

-- Start ------------------------------------------------------------------------------------------------------------------
ui.inverted = kindle.dark()
local again = arg[1] == "again"
if again then app = kindle.prop("appmgrd", "activeApp") end
local shown = false
local function show()
    if shown then return end
    shown = true
    if again and not ahead.wanted and (ahead.paused or app ~= AMAZON and app ~= OPENER) then log("restarted, out of sight"); win:show(true); return end
    log("home opens")
    win:show()
    ahead.asked_for("the start", again or arg[1] == "back", now())
end
prepare(function() if not shown then show() else refresh() end end)
ui.after(3000, show)                         -- a slow picture does not hold up the home
ui.after(clock.wait(), tick)
ui.run()
os.exit(ui.lost and 1 or 0)                  -- its window was destroyed: home.sh starts it again, as after a crash
