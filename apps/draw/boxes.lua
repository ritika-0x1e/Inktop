-- The bar, the boxes of options and the small controls of Draw. Only what they look like and where a finger can touch; what then happens is in draw.lua.
-- All places are those of the design, on a page 1072 wide, and are scaled here.
local engine, look, shapes = require("engine"), require("look"), require("shapes")
return function(ui, icon)                   -- icon(name): a drawing from inktop/icons
    local px, b = ui.px, {}
    local L, R, ROW = look.left, look.right, look.row
    -- One part. o: key, fn (at the touch itself), grab, slip (how far beside it a touch still counts), slip_y (the same above and below), paint(p, x, y, w, h)
    function b.part(w, x, y, wide, high, o)
        local x0, y0, x1, y1, s = px(x), px(y), px(x + wide), px(y + high), px(o.slip or 0)
        local v = px(o.slip_y or o.slip or 0)
        w:put({ x = x0 - s, y = y0 - v, w = x1 - x0 + 2 * s, h = y1 - y0 + 2 * v, key = o.key, fn = o.fn, grab = o.grab, hold = o.hold, quick = not o.hold, plain = true,
            paint = function(p) if o.paint then o.paint(p, x0, y0, x1 - x0, y1 - y0) end end })
    end
    local part = b.part
    local function word(p, label, x, y, w, h, o) o = o or {}
        p:text({ label = label, size = o.size or 26, bold = o.bold, role = o.role or "words", align = o.align or "center", x = x, y = y, w = w, h = h, cut = o.cut }) end
    function b.button(w, x, y, wide, high, key, fn, o)          -- o: label, icon or draw; on: selected; main: filled; off: nothing to do now
        o = o or {}
        part(w, x, y, wide, high, { key = key .. (o.on and " on" or "") .. (o.off and " off" or ""), fn = not o.off and fn or nil, slip = o.slip or 6, hold = o.hold, paint = function(p, X, Y, W, H)
            p:box(X, Y, W, H, { fill = o.main and "words" or o.on and "on" or "button", corner = px(o.corner or 20) })
            if o.draw then o.draw(p, X, Y)
            elseif o.icon then local s = px(o.size or 38); p:icon(icon(o.icon), X + (W - s) / 2, Y + (H - s) / 2, s)
            else word(p, o.label or key, X, Y, W, H, { size = o.size, bold = o.on or o.main, role = o.off and "quiet" or o.main and "box" }) end
        end })
    end
    local function name(w, y, high, label) part(w, L, y, ROW - L - 6, high, { key = "name " .. label, paint = function(p, X, Y, W, H) word(p, label, X, Y - px(1), W, H, { size = 25, role = "quiet", align = "left" }) end }) end
    function b.choice(w, y, label, list, now, fn, bare)         -- a row to choose one of a few. list: { value, word }. bare: without the name, { where it begins, where it ends }
        if not bare then name(w, y, 70, label) end
        local ROW, R = bare and bare[1] or ROW, bare and bare[2] or R
        part(w, ROW, y, R - ROW, 70, { key = "row " .. label .. " " .. #list, paint = function(p, X, Y, W, H) p:box(X, Y, W, H, { fill = "button", corner = px(20) }) end })
        local wide = (R - ROW - 12) / #list
        for n, c in ipairs(list) do
            part(w, ROW + 6 + (n - 1) * wide, y + 6, wide, 58, { key = label .. " " .. c[2] .. (c[1] == now and " on" or ""), slip = 0, slip_y = 5, fn = function() fn(c[1]) end, paint = function(p, X, Y, W, H)
                if c[1] == now then p:box(X, Y, W, H, { fill = "on", corner = px(16) }) end
                word(p, c[2], X, Y, W, H, { bold = c[1] == now }) end })
        end
        return y + 70 + look.between
    end
    -- A slider from low to high. from, to: where its track begins and ends. set(value, done): while it is dragged, and once more when the finger has lifted
    local function slider(w, y, label, from, to, value, low, high, set)
        local function at(x) return math.max(low, math.min(high, math.floor((x / ui.scale - from) / (to - from) * high + 0.5))) end
        local function moved(x, done) set(at(x), done) end
        part(w, from - 24, y, to - from + 48, 68, { key = label .. " slider " .. value, grab = function(x) moved(x); return { move = function(x2) moved(x2) end, lift = function(x2) moved(x2, true) end } end,
            paint = function(p, X, Y, W, H)
                local x0, x1, mid = px(from), px(to), Y + H / 2
                local knob = px(from + (to - from) * value / high)
                p:box(x0, mid - px(6), x1 - x0, px(12), { fill = "on", corner = px(6) })
                if knob - x0 > px(12) then p:box(x0, mid - px(6), knob - x0, px(12), { fill = "quiet", corner = px(6) }) end
                look.disc(p, knob, mid, px(22), "words")
            end })
    end
    function b.sign(w, x, y, key, plus, fn) -- minus or plus, as lines: a font puts them where it likes
        b.button(w, x, y, 68, 68, key, fn, { draw = function(p, X, Y)
            local long, thick = px(18), px(3)
            p:box(X + (px(68) - long) / 2, Y + (px(68) - thick) / 2, long, thick, { fill = "words" })
            if plus then p:box(X + (px(68) - thick) / 2, Y + (px(68) - long) / 2, thick, long, { fill = "words" }) end
        end })
    end
    local sign = b.sign
    function b.size(w, y, value, set)       -- Size, with a dot in the real size and the number
        name(w, y, 68, "Size")
        sign(w, ROW, y, "Size less", false, function() set(math.max(1, value - 1), true) end)
        slider(w, y, "Size", 266, 754, value, 1, 80, set)
        sign(w, 782, y, "Size more", true, function() set(math.min(80, value + 1), true) end)
        part(w, 878, y, 84, 68, { key = "Size dot " .. value, paint = function(p, X, Y, W, H)
            p:box(X, Y, W, H, { fill = "white", border = "edge", line = px(2), corner = px(18) })
            look.disc(p, X + W / 2, Y + H / 2, math.min(value * ui.scale, H - px(4)) / 2, "sample")
        end })
        part(w, 976, y, 58, 68, { key = "Size number " .. value, paint = function(p, X, Y, W, H) word(p, tostring(value), px(990), Y, W, H, { align = "left" }) end })
        return y + 68 + look.between
    end
    function b.spread(w, y, value, set)
        name(w, y, 68, "Spread")
        sign(w, ROW, y, "Spread less", false, function() set(math.max(0, value - 5), true) end)
        part(w, 266, y, 84, 68, { key = "Tight", paint = function(p, X, Y, W, H) word(p, "Tight", X, Y, W, H, { role = "quiet", align = "left" }) end })
        slider(w, y, "Spread", 351, 851, value, 0, 100, set)
        part(w, 878, y, 86, 68, { key = "Wide", paint = function(p, X, Y, W, H) word(p, "Wide", X, Y, W, H, { role = "quiet", align = "left" }) end })
        sign(w, 966, y, "Spread more", true, function() set(math.min(100, value + 5), true) end)
        return y + 68 + look.between
    end
    function b.opacity(w, y, value, set) return b.choice(w, y, "Opacity", { { 25, "25" }, { 50, "50" }, { 75, "75" }, { 100, "100 %" } }, value, set) end
    function b.styles(w, list, now, sample, set)                -- a row of tiles. sample(name, width, height): the picture on it
        local gap, y = look.gap, 118
        local wide = (R - L - gap * (#list - 1)) / #list
        local high = (wide - 4) * 62 / 110 + 4
        for n, s in ipairs(list) do
            local on = s == now
            local x, line = L + (n - 1) * (wide + gap), on and 4 or 2
            part(w, x, y, wide, high + (on and 1.8 or 0) + 34, { key = "style " .. s .. (on and " on" or ""), slip = 5, fn = function() set(s) end, paint = function(p, X, Y, W)
                local H, e = px(high + (on and 1.8 or 0)), px(line)
                local l = sample(s, W - 2 * px(2), px(high) - 2 * px(2))
                p:box(X, Y, W, H, { fill = "white" })
                p:grey(l.data, l.stride, 0, 0, X + px(2), Y + px(2), l.w, l.h)
                look.corners(p, X, Y, W, H, px(18), "box")
                p:box(X, Y, W, H, { border = on and "words" or "edge", line = e, corner = px(18) - e / 2 })
                word(p, s, X - px(5), Y + H + px(6), W + px(10), px(28), { size = 21, bold = on })
            end })
        end
        return y + high + 1.8 + 32 + look.between
    end
    function b.ring(p, x, y, r, role, around)                 -- a circle in the picked grey with a thin ring
        look.disc(p, x, y, px(r + 6), "quiet"); look.disc(p, x, y, px(r + 3), around); look.disc(p, x, y, px(r), role)
    end

    -- The bar. list: { key, icon or grey, fn }; lit: the key of the one on its patch
    function b.bar(w, list, lit)
        part(w, 0, 0, 1072, look.bar, { key = "bar", paint = function(p, X, Y, W, H) p:box(X, Y, W, H, { fill = "bar" }) end })
        local wide = (1072 - 2 * look.first) / #list
        for n, i in ipairs(list) do
            part(w, look.first + (n - 1) * wide, 0, wide, look.bar, { key = i.key .. (i.grey and " " .. i.grey or "") .. (i.key == lit and " lit" or ""), fn = i.fn, paint = function(p, X, Y, W)
                local on = i.key == lit
                if on then p:box(X, Y, W, px(look.patch), { fill = "on", corner = px(look.patch_corner) }) end
                if i.grey then b.ring(p, X + W / 2, Y + px(41), 19, "grey" .. i.grey, on and "on" or "bar")
                else p:icon(i.icon, X + (W - px(look.icon)) / 2, Y + px(17), px(look.icon)) end
            end })
        end
    end
    -- An empty box: call the function that comes back when all of its rows are there, so that a touch between them does nothing
    function b.box(w, key, x, y, wide, high, corner)
        part(w, x, y, wide, high, { key = "box " .. key, paint = function(p, X, Y, W, H) p:box(X, Y, W, H, { fill = "box", border = "edge", line = px(2), corner = px(corner or look.box.corner) }) end })
        return function() part(w, x, y, wide, high, { key = "", fn = function() end }) end
    end
    function b.greys(w, now, used, set)
        local function tile(x, y, wide, high, n, key, corner, on)
            local rim = on and 10 or 0
            part(w, x, y, wide, high, { key = key .. " " .. n .. (on and " on" or ""), slip = 10, fn = function() set(n) end, paint = function(p, X, Y, W, H)
                if on then p:box(X - px(rim), Y - px(rim), W + 2 * px(rim), H + 2 * px(rim), { border = "words", line = px(4), corner = px(corner + 6) }) end
                p:box(X, Y, W, H, { fill = "grey" .. n, border = "edge", line = px(2), corner = px(corner) })
            end })
        end
        -- the ring of the selected one reaches into the gap beside it, so it is drawn last
        for pass = 1, 2 do for n = 0, 15 do if (n == now) == (pass == 2) then tile(L + n % 8 * 126.5, 118 + math.floor(n / 8) * 88, 110.5, 72, n, "grey", 16, n == now) end end end
        name(w, 294, 68, "Used last")
        for n, v in ipairs(used) do tile(ROW + (n - 1) * 118, 294, 104, 68, v, "used", 14) end
    end
    function b.recent(w, list, now, set)    -- list: { key, tool, style, grey, text, ... }
        for n, r in ipairs(list) do
            local x, y, on = n % 2 == 1 and 38 or 542, 118 + math.floor((n - 1) / 2) * 96, r.key == now
            part(w, x, y, 492, 84, { key = "recent " .. r.style .. " " .. r.text .. " " .. r.grey .. (on and " on" or ""), slip = 5, fn = function() set(r) end, paint = function(p, X, Y, W, H)
                local fill = on and "on" or "button"
                p:box(X, Y, W, H, { fill = fill, corner = px(20) })
                local l = look.sample({ tool = r.tool, style = r.style, v = r.grey * 17, density = r.density, spread = r.spread, w = px(120), h = px(68) })
                p:grey(l.data, l.stride, 0, 0, X + px(8), Y + px(8), l.w, l.h)
                look.corners(p, X + px(8), Y + px(8), l.w, l.h, px(14), fill)
                b.ring(p, X + px(160), Y + px(42), 13, "grey" .. r.grey, fill)
                word(p, r.style, X + px(192), Y + px(8), W - px(200), px(32), { size = 25, bold = true, align = "left" })
                word(p, r.text, X + px(192), Y + px(46), W - px(200), px(28), { size = 21, role = on and "words" or "quiet", align = "left", cut = true })
            end })
        end
    end
    function b.strip(w, text, height)       -- the message at the lower left. It takes no touch
        local wide = ui.measure({ label = text, size = 26 }) / ui.scale + 56
        local most = 1072 - 32
        part(w, 16, height / ui.scale - 16 - 86, math.min(wide, most), 86, { key = "message " .. text, paint = function(p, X, Y, W, H)
            p:box(X, Y, W, H, { fill = "box", border = "edge", line = px(2), corner = px(28) })
            word(p, text, X + px(28), Y, W - px(56), H, { align = "left", cut = wide > most }) end })
    end
    return b
end
