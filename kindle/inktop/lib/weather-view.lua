-- The weather at the top right of the home and of the dashboard. Two states: with the time of the last update, after a tap, and without it, larger.
-- docs/home.md, "Version 2". The rules for asking and for what is too old are in weather.lua.
local icons = require("icons")
local view = { shown = false }
local shapes = {}
local function icon(name, here) if shapes[name] == nil then shapes[name] = icons.load(here .. "/icons/" .. name) or false end; return shapes[name] end

-- o: here, report (nil: none that may be shown), place (true if there is one), waiting (the very first answer is on its way), clock (now), look, tap, set_place, Y
function view.put(ui, w, o)
    local px, r, look, Y = ui.px, o.report, o.look, o.Y
    local x, y, width, height, right = px(572), Y(104), px(464), px(228), px(1016)
    local item = { x = x, y = y, w = width, h = height, fn = o.tap, plain = true }           -- plain: a tap does not flash
    local colours = "|" .. look.role .. "|" .. (look.edge or "")
    local function text(p, label, size, at, h, bold) p:text({ label = label, size = size, bold = bold, align = "right", x = x, w = right - x, y = Y(at) - math.floor(px(h) / 2), h = px(h), role = look.role, edge = look.edge }) end
    if not r then
        if o.place and o.waiting then return end
        local label = o.place and "No new weather" or "Set weather place"
        if not o.place then item.fn = o.set_place end
        item.y, item.h, item.key = Y(270), px(72), label .. colours
        item.paint = function(p)
            text(p, label, o.place and 30 or 34, 306, 52)
            if not o.place then local used = ui.measure({ label = label, size = 34 }); p:box(right - used, Y(328), used, px(2), { fill = look.role }) end
        end
        return w:put(item)
    end
    local line = view.shown and "Updated " .. os.date("%H:%M", r.at) or o.clock - r.at > 3 * 3600 and "from " .. os.date("%H:%M", r.at) or nil
    local large = not line                  -- the middle of the degrees then stands beside the middle of the clock, and the words beside the date
    local size, most = large and 126 or 96, right - x - px(8)
    local words, word_size = r.word .. "  " .. r.low .. " / " .. r.high, large and 38 or 34
    while word_size > 24 and ui.measure({ label = words, size = word_size }) > most do word_size = word_size - 1 end        -- smaller rather than cut
    item.key = table.concat({ r.icon, r.word, r.now, r.low, r.high, line or "large" }, "|") .. colours
    item.paint = function(p)
        local middle, pic = Y(large and 190 or 186), icon(r.icon, o.here)
        local degrees, s = ui.measure({ label = r.now, size = size, bold = true }), px(large and 124 or 96)
        if pic then
            local swap = p.swap
            local turned = look.role == "page"                  -- white on a dark picture: the drawing changes sides as well
            p.swap = turned
            p:icon(pic, right - degrees - px(20) - s, middle - math.floor(s / 2), s, look.edge and "page")
            p.swap = swap
        end
        text(p, r.now, size, large and 190 or 186, large and 160 or 120, true)
        text(p, words, word_size, large and 306 or 262, 52)
        if line then text(p, line, 26, 306, 36) end
    end
    w:put(item)
end
return view
