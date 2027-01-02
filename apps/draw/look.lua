-- How Draw looks: all its colours and sizes stand here, taken from docs/design/draw/draw-design.html. Sizes are for a screen 1072 wide, places from the top of the page.
local ffi = require("ffi")
local engine, shapes = require("engine"), require("shapes")
local look = {
    bar = 88, icon = 48, first = 8, patch = 82, patch_corner = 22,              -- the bar and the soft patch behind the selected tool
    box = { x = 16, y = 98, w = 1040, corner = 28, line = 2, pad = 20 },
    left = 38, right = 1034, row = 170,                                          -- where the rows of a box begin and end, and where they stand after their name
    gap = 12, between = 16, button = 68, corner = 18,
}
-- What the eye should see. In dark mode the display turns round all that is on the screen, so there the opposite is handed over.
local COLOURS = {
    light = { bar = 0xEE, box = 0xFF, edge = 0xBB, button = 0xEE, on = 0xCC, words = 0x22, quiet = 0x66, around = 0xCC },
    dark = { bar = 0x22, box = 0x33, edge = 0x55, button = 0x44, on = 0x66, words = 0xEE, quiet = 0xAA, around = 0x44 },
}
function look.set(ui)                       -- after dark mode was switched
    local from, c = ui.inverted and COLOURS.dark or COLOURS.light, {}
    local function hand_over(v) return (ui.inverted and 255 - v or v) / 255 end
    for role, v in pairs(from) do c[role] = hand_over(v) end
    for n = 0, 15 do c["grey" .. n] = hand_over(n * 17) end                     -- the 16 greys, and what stands on a sample, are the same in both modes
    c.white, c.sample = hand_over(255), hand_over(0x11)
    c.page, c.text, c.border, c.main, c.main_text, c.faint = c.box, c.words, c.edge, c.words, c.box, c.edge          -- for icons and for ui.lua itself
    ui.colours = c
end

local cairo = ffi.load("libcairo.so.2")
function look.disc(p, x, y, r, role)
    p:ink(role); cairo.cairo_new_path(p.cr); cairo.cairo_arc(p.cr, x, y, r, 0, 2 * math.pi); cairo.cairo_fill(p.cr)
end
function look.corners(p, x, y, w, h, r, role)           -- rounds a picture by drawing over its corners
    local cr = p.cr
    p:ink(role)
    for n, c in ipairs({ { x, y, 1, 1 }, { x + w, y, -1, 1 }, { x + w, y + h, -1, -1 }, { x, y + h, 1, -1 } }) do
        cairo.cairo_new_path(cr)
        cairo.cairo_move_to(cr, c[1], c[2])
        cairo.cairo_arc(cr, c[1] + c[3] * r, c[2] + c[4] * r, r, math.pi * (0.5 * n + 0.5), math.pi * (0.5 * n + 1))
        cairo.cairo_close_path(cr); cairo.cairo_fill(cr)
    end
end

-- Samples of the real strokes -------------------------------------------------------------------------------------------------------------------------
-- Their places are those of the design, on a field of 110 x 62. Dots, lines and grain are shown at half their size, or there would be hardly any in so small a picture.
local HALF = 0.5
local function curve(x0, y0, x1, y1, x2, y2, x3, y3)
    local out = {}
    for n = 0, 24 do
        local t = n / 24; local u = 1 - t
        out[#out + 1] = u * u * u * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x3
        out[#out + 1] = u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y3
    end
    return out
end
local WAVE = {}
for n = 0, 43 do WAVE[#WAVE + 1] = 12 + 2 * n; WAVE[#WAVE + 1] = 31 + 14 * math.sin(2 * math.pi * 2 * n / 66) end
local SHAPES = { Line = { 25, 48, 85, 14 }, Arrow = { 25, 48, 85, 14 }, Box = { 27, 14, 83, 48 }, ["Round box"] = { 27, 13, 83, 48 }, Oval = { 25, 12, 85, 50 }, Triangle = { 25, 11, 85, 50 },
    Star = { 32.5, 9, 77.5, 51 } }
local PATHS = {
    pen = { { w = 4, WAVE } }, marker = { { w = 15, { 18, 32, 93, 27 } }, { w = 11, { 43, 15, 60, 47 } } },
    shade = { { w = 26, curve(22, 40, 38, 14, 54, 48, 88, 22) } },
}
local WIDTH = { Pencil = 4.6, Brush = 9, Calligraphy = 11, Spray = 20, ["Soft edge"] = 20 }
local SPREAD, DENSITY = { ["Soft edge"] = 45, Spray = 35 }, { Spray = 3, ["Soft edge"] = 3 }
local kept, order = {}, {}
-- o: tool, style, v; density and spread; w, h in real pixels. Or shape: one of the shapes
function look.sample(o)
    local key = table.concat({ o.tool or "", o.style or "", o.shape or "", o.v, o.density or "", o.spread or "", o.w, o.h }, "|")
    if kept[key] then return kept[key] end
    local l = engine.layer(o.w, o.h, HALF)
    local size = { w = math.ceil(o.w / HALF), h = math.ceil(o.h / HALF) }
    local unit = math.min(o.w / 110, o.h / 62)
    local left, top = (o.w - 110 * unit) / 2, (o.h - 62 * unit) / 2
    local function at(x, y) return (left + x * unit) / HALF, (top + y * unit) / HALF end
    if o.shape then
        local s = SHAPES[o.shape]
        local x0, y0 = at(s[1], s[2]); local x1, y1 = at(s[3], s[4])
        local w = 4.5 * unit / HALF
        engine.draw({ tool = "pen", style = "Fineliner", v = o.v, opacity = 100, w = w, mirror = 1, shape = { kind = o.shape, x0 = x0, y0 = y0, x1 = x1, y1 = y1, w = w } }, l, size)
    else
        for _, line in ipairs(PATHS[o.tool]) do
            local n = #line[1] / 2
            local pts = ffi.new("int32_t[?]", 2 * n)
            for i = 0, n - 1 do local x, y = at(line[1][2 * i + 1], line[1][2 * i + 2]); pts[2 * i], pts[2 * i + 1] = x * engine.UNIT, y * engine.UNIT end
            engine.draw({ tool = o.tool, style = o.style, v = o.v, opacity = 100, w = (WIDTH[o.style] or line.w) * unit / HALF, density = o.density or DENSITY[o.style] or 2, spread = o.spread or SPREAD[o.style] or 0,
                mirror = 1, pts = pts, n = n }, l, size)
        end
    end
    kept[key], order[#order + 1] = l, key
    if #order > 80 then kept[table.remove(order, 1)] = nil end
    return l
end
return look
