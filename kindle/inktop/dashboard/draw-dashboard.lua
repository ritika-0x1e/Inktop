-- Draws the dashboard into a file: a grey picture as large as the screen. No page opens and nothing is put on the lock screen.
-- Usage: luajit draw-dashboard.lua <picture> [<small picture> <how much smaller, such as 0.7> [<wallpaper, made ready by lib/paper.lua>]]
-- In dark mode it is drawn like every page: the display turns black and white around, so the file holds the opposite.
-- It writes what is on the picture as text to its output.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local kindle, clock, data, paper = require("kindle"), require("clock"), require("data"), require("paper")
local weather, weather_view = require("weather"), require("weather-view")
local px = ui.px
local width, height = ui.screen_size()
local now, settings = clock.now(), kindle.settings()
local first = settings.week_starts == "sunday" and 1 or 2
local picture = arg[4] and arg[4] ~= "" and arg[4] or nil
ui.inverted = kindle.dark()
local ok, book = pcall(data.book, kindle.koreader)
if not ok then io.stderr:write("The book was left out: ", tostring(book), "\n"); book = nil end
if kindle.drive_taken() then book = nil end
-- Only what the home has fetched already. Too old, or no place: left out
local report = weather.place(settings) and weather.from_line(kindle.read(kindle.tmp .. "/inktop-weather"))
report = report and weather.fresh(report, os.time()) and report or nil
local DAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local TOP, BOTTOM, BOOK, MONTH, GAP = 396, 1392, 276, 696, 24           -- the space for the cards, and their heights
local said = {}

local function draw(p)
    local left, wide, pad = px(56), width - 2 * px(56), px(32)
    local function text(t) said[#said + 1] = t.label; p:text(t) end
    local function card(y, h) p:box(left, y, wide, h, { fill = "page", border = "border", corner = px(18) }) end
    if picture then p:picture(picture, 0, 0) end

    -- The clock and the weather, in the same places as on the home
    for _, part in ipairs(clock.parts(ui, clock.style(settings), now, px(56), px(100))) do
        said[#said + 1] = part.text; part.draw(p, paper.look(ui, picture, px(56), px(126), px(460), px(206)))
    end
    if report then
        weather_view.shown = true            -- with the time it is from
        weather_view.put(ui, { put = function(_, i) said[#said + 1] = "weather " .. i.key; i.paint(p) end }, { here = here, report = report, place = true, clock = os.time(),
            look = paper.look(ui, picture, px(600), px(126), px(416), px(206)), Y = px })
    end

    -- As one block from the top; without a book the month stands in the middle of the space
    local space = height - px(1448 - BOTTOM) - px(TOP)
    local y = px(TOP) + (book and 0 or math.floor((space - px(MONTH)) / 2))
    if book then
        card(y, px(BOOK))
        local x, w = left + pad, wide - 2 * pad
        text({ label = "Reading now", size = 30, x = x, w = w, y = y + px(22), h = px(44) })
        text({ label = book.title, size = 46, bold = true, cut = true, x = x, w = w, y = y + px(68), h = px(66) })
        if book.author then text({ label = book.author, size = 34, cut = true, x = x, w = w, y = y + px(136), h = px(48) }) end
        local percent = math.floor(book.part * 100 + 0.5) .. "%"
        if book.pages then percent = percent .. " of " .. book.pages .. " pages" end
        local used = ui.measure({ label = percent, size = 30 })
        text({ label = percent, size = 30, align = "right", x = x, w = w, y = y + px(202), h = px(44) })
        local bar = w - used - px(32)
        p:box(x, y + px(212), bar, px(24), { fill = "page", border = "border" })
        if book.part > 0 then p:box(x, y + px(212), math.max(px(6), math.floor(bar * book.part)), px(24), { fill = "text" }) end
        y = y + px(BOOK) + px(GAP)
    end

    card(y, px(MONTH))
    text({ label = MONTHS[now.month] .. " " .. now.year, size = 42, bold = true, x = left + pad, w = wide - 2 * pad, y = y + px(20), h = px(64) })
    local inner, column = left + px(16), (wide - px(32)) / 7
    for i = 0, 6 do
        text({ label = DAYS[(first - 1 + i) % 7 + 1], size = 30, align = "center", x = math.floor(inner + i * column), w = math.floor(column), y = y + px(92), h = px(48) })
    end
    local row, days = px(88), y + px(148)                   -- always room for six weeks, so that nothing moves from month to month
    for n, week in ipairs(data.weeks(now.year, now.month, first)) do
        for i, day in ipairs(week) do
            if day > 0 then
                local x, at = math.floor(inner + (i - 1) * column), days + (n - 1) * row
                local today = day == now.day
                if today then
                    local s = px(76)
                    p:box(math.floor(x + (column - s) / 2), at + math.floor((row - s) / 2), s, s, { fill = "main", corner = px(18) })
                    said[#said + 1] = "today:"
                end
                text({ label = tostring(day), size = 38, bold = today, role = today and "main_text" or nil, align = "center", x = x, w = math.floor(column), y = at, h = row })
            end
        end
    end
end

local good = ui.to_file(arg[1], width, height, 1, draw)
local words = table.concat(said, "\n")
if good and arg[2] then good = ui.to_file(arg[2], width, height, tonumber(arg[3]), draw) end
if good and arg[2] and ui.inverted then good = kindle.write(arg[2] .. ".inv", kindle.read(arg[2])) end          -- ui.lua shows this one in dark mode
print(words)
os.exit(good and 0 or 1)
