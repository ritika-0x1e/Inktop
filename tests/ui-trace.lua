-- For the tests: writes what is on an Inktop page, and which parts are drawn again, to the file INKTOP_UI_TRACE_TO.
local real_time = os.time                      -- a file "<trace>.shift" with seconds in it plays a changed clock
os.time = function(t)
    if t then return real_time(t) end
    local f = io.open(os.getenv("INKTOP_UI_TRACE_TO") .. ".shift")
    local by = f and tonumber(f:read("*a")) or 0
    if f then f:close() end
    return real_time() + by
end

return function(ui)
    -- Dark mode as the Kindle's display does it: what is drawn with colours is inverted, a picture that is handed over as finished pixels is not. The
    -- nested screen inverts nothing, so here the colours themselves are turned round, and the screen shows what the eye would see.
    local light = require("style").light
    ui.colours = setmetatable({}, { __index = function(_, role) local v = light[role]; return ui.inverted and 1 - v or v end })
    local speed = tonumber(os.getenv("INKTOP_TEST_SPEED"))            -- a minute passes in 60 / speed seconds
    if speed then
        local clock, start = require("clock"), os.time()
        clock.now = function() return os.date("*t", start + math.floor((ui.now() - (clock.zero or ui.now())) * speed)) end
        clock.zero = ui.now()
        clock.wait = function() return 60000 / speed end
    end
    local file = os.getenv("INKTOP_TEST_CLOCK")                         -- the time stands in this file, as 2026-09-30 23:59
    if file and package.searchpath("clock", package.path) then
        require("clock").now = function()
            local f = io.open(file); local y, m, d, h, min = f:read("*a"):match("(%d+)-(%d+)-(%d+) (%d+):(%d+)"); f:close()
            return os.date("*t", os.time({ year = y, month = m, day = d, hour = h, min = min }))
        end
    end
    local path = os.getenv("INKTOP_UI_TRACE_TO")
    local function off() local f = io.open(path .. ".off"); if f then f:close() end; return f end          -- while times are measured, tests/measure-typing.py
    ui.hooks.placed = function(w)
        if off() then return end
        local path = w.popup and path .. ".popup" or path
        local f = io.open(path .. ".new", "w")
        for _, i in ipairs(w.items) do
            if i.free then f:write("free\t", (i.key or ""):gsub("[\t\n]", " "), "\t", i.x + i.w / 2, "\t", i.y + i.h / 2, "\t", i.fn and "tap" or "", "\n")
            else f:write("text\t", i.label or "picture", i.value and "\t" .. i.value or "", "\n") end
        end
        for _, b in ipairs(w.buttons) do f:write(b.off and "off\t" or "button\t", b.label, "\t", b.x + b.w / 2, "\t", b.y + b.h / 2, "\n") end
        local first
        for _, b in ipairs(w.buttons) do first = math.min(first or b.y, b.y) end
        f:write("room\t", (first or w.height) - (w.content_end or 0), "\n")
        local spare = 999
        for _, b in ipairs(w.buttons) do spare = math.min(spare, b.w - b.text_w) end
        f:write("spare\t", spare, "\n")
        for _, i in ipairs(w.items) do if i.fn and not i.free then f:write("tap\t", i.label, "\t", i.x + i.w / 2, "\t", i.y + i.h / 2, "\n") end end
        f:close(); os.rename(path .. ".new", path)
    end
    ui.hooks.drawn = function(w, a)
        if w.unseen or off() then return end             -- the window manager has not shown the page: this drawing reaches nobody
        local f = io.open(path .. (w.popup and ".popup.drawn" or ".drawn"), "a"); f:write(string.format("%d %d %d %d\n", a.x, a.y, a.width, a.height)); f:close()
    end
end
