-- The page to choose a clock: the four of lib/clock.lua, live, each on the part of the wallpaper that is behind the clock on the home.
local kindle, clock, paper = require("kindle"), require("clock"), require("paper")
local list = require("list")
local BOX, GAP = 256, 14
-- o: icon, change, redraw, back
return function(ui, o)
    local px = ui.px
    local view, picture, problem, picks = {}, nil, nil, {}
    local function choose(style)
        if kindle.set("clock_style", style) then problem = nil; kindle.tell_home("reload")
        else problem = "Not saved. Does a computer have the Kindle's drive?" end
        o.change()
    end
    for _, style in ipairs(clock.order) do picks[style] = function() choose(style) end end
    function view.prepare()                 -- the home has made the wallpaper ready already, if it runs
        local w, h = ui.screen_size()
        paper.prepare(ui, kindle.settings(), w, h, kindle.here .. "/paper", function(path) if path then picture = path; o.redraw() end end)
    end
    function view.compose(w, width, height)
        local settings, now, sw, sh = kindle.settings(), clock.now(), ui.screen_size()
        local chosen, y = clock.style(settings), list.head(ui, w, problem or "Clock", width, o.icon) + px(GAP)
        local top = sh - height
        local look = paper.look(ui, picture, px(56), px(126) - top, px(460), px(206))
        local mode = tostring(ui.inverted) .. (look.edge or "") .. look.role .. tostring(picture)
        for _, style in ipairs(clock.order) do
            local x, bw, bh = px(56), width - px(112), px(BOX)
            local is = style == chosen
            local shown = style == "classic" and not clock.classic_works() and "Classic (font missing)" or clock.names[style]
            w:put({ x = x, y = y, w = bw, h = bh, plain = true, fn = picks[style], key = table.concat({ "clock", style, clock.time(now), clock.date(now), is and "chosen" or "", mode }, "|"), paint = function(p, i)
                if picture then p:picture(picture, i.x - px(32), i.y) end          -- so that the clock stands where it stands on the home
                for _, part in ipairs(clock.parts(ui, style, now, i.x + px(24), i.y + px(12))) do part.draw(p, look) end
                local tw = ui.measure({ label = shown, size = 34, bold = true })
                local tag, tick = tw + px(is and 92 or 40), px(28)
                local tx = i.x + i.w - tag - px(28)
                p:box(tx, i.y + px(28), tag, px(64), { fill = is and "text" or "page", border = is and "page" or "border", corner = px(14) })
                p:text({ label = shown, size = 34, bold = true, role = is and "page" or "text", x = tx + tag - px(20) - tw, y = i.y + px(28), h = px(64) })
                if is then                  -- a tick, drawn, because not every font has one
                    p:icon({ field = 28, { { "move_to", 3, 15 }, { "line_to", 11, 23 }, { "line_to", 25, 6 }, stroke = "page", width = 5 } }, tx + px(22), i.y + px(28) + px(18), tick)
                end
                p:box(i.x, i.y, i.w, i.h, { border = "border", line = is and px(10) or px(3) })
            end })
            y = y + bh + px(GAP)
        end
        w:button("Back", o.back)
    end
    return view
end
