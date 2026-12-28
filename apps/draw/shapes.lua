-- The shapes: from corner to corner on the sheet to the lines they are made of. No drawing here.
local shapes = { KINDS = { "Line", "Arrow", "Box", "Round box", "Oval", "Triangle", "Star" } }
local pi = math.pi
local STEP = pi / 12                        -- 15 degrees, for Line and Arrow with even sides

function shapes.even(kind, x0, y0, x1, y1)  -- the second corner, moved so that the shape is regular
    local dx, dy = x1 - x0, y1 - y0
    if kind == "Line" or kind == "Arrow" then
        local a, r = math.floor(math.atan2(dy, dx) / STEP + 0.5) * STEP, math.sqrt(dx * dx + dy * dy)
        return x0 + r * math.cos(a), y0 + r * math.sin(a)
    end
    local side, tall = math.max(math.abs(dx), math.abs(dy)), 1
    if kind == "Triangle" then tall = math.sqrt(3) / 2 elseif kind == "Star" then tall = 0.95106 end         -- a regular one is not as high as it is wide
    return x0 + (dx < 0 and -side or side), y0 + (dy < 0 and -side or side) * tall
end
local function arc(out, x, y, rx, ry, from, to)
    local n = math.max(4, math.ceil(math.abs(to - from) * math.sqrt(math.max(rx, ry)) / 1.2))
    for i = 0, n do local a = from + (to - from) * i / n; out[#out + 1] = x + rx * math.cos(a); out[#out + 1] = y + ry * math.sin(a) end
end
-- s: kind, x0, y0, x1, y1, even. Returns lists of x and y in turn; closed: it goes back to its start
function shapes.lines(s)
    if s.lines then return s.lines end
    local x0, y0, x1, y1 = s.x0, s.y0, s.x1, s.y1
    if s.even then x1, y1 = shapes.even(s.kind, x0, y0, x1, y1) end
    local out
    if s.kind == "Line" then out = { { x0, y0, x1, y1 } }
    elseif s.kind == "Arrow" then
        local a, len = math.atan2(y1 - y0, x1 - x0), math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
        local head = math.max(math.min(len * 0.28, 60), math.min(len * 0.6, (s.w or 0) * 2.5))
        local function side(by) return x1 - head * math.cos(a + by), y1 - head * math.sin(a + by) end
        local ax, ay = side(0.58); local bx, by = side(-0.58)
        out = { { x0, y0, x1, y1 }, { ax, ay, x1, y1, bx, by } }
    else
        local l, t, r, b = math.min(x0, x1), math.min(y0, y1), math.max(x0, x1), math.max(y0, y1)
        local cx, cy, line = (l + r) / 2, (t + b) / 2, { closed = true }
        if s.kind == "Box" then line = { l, t, r, t, r, b, l, b }
        elseif s.kind == "Round box" then
            local q = math.min(r - l, b - t) * 0.28
            arc(line, r - q, t + q, q, q, -pi / 2, 0); arc(line, r - q, b - q, q, q, 0, pi / 2); arc(line, l + q, b - q, q, q, pi / 2, pi); arc(line, l + q, t + q, q, q, pi, 1.5 * pi)
        elseif s.kind == "Oval" then
            arc(line, cx, cy, (r - l) / 2, (b - t) / 2, -pi / 2, 1.5 * pi); line[#line] = nil; line[#line] = nil
        elseif s.kind == "Triangle" then line = { cx, t, r, b, l, b }
        else                                -- a star with five points that fills the box
            local w, h = (r - l) / 2 / math.cos(pi / 10), (b - t) / (1 + math.cos(pi / 5))
            for i = 0, 9 do
                local q = i % 2 == 0 and 1 or 0.42
                line[#line + 1] = cx + w * q * math.sin(i * pi / 5); line[#line + 1] = t + h - h * q * math.cos(i * pi / 5)
            end
        end
        line.closed = true
        out = { line }
    end
    s.lines = out
    return out
end
return shapes
