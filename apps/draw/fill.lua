-- Fill: the closed area under the finger, and how it is put into the picture. The area is found once and kept with the drawing, so later changes do not move it.
-- area: { box, n, spans }, spans: y, x0, x1 in turn (x1 is outside), row by row
local ffi, bit = require("ffi"), require("bit")
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local fill = {}
local LIKE = 40                             -- how far a grey may be from the one under the finger and still belong to the area
local GAP = 3                               -- gaps in a line up to twice this many pixels are taken as closed
local SMALL = 160                           -- a corner or a hole up to this many pixels is filled as well
local UNDER = 14                            -- how far it goes on under a line that fades
local FREE, WIDE, IN, SEEN = 1, 2, 4, 8

local function fast(fn) return function(...) jit.on(); local a = fn(...); jit.off(); return a end end
local mark = fast(function(d, s, stride, w, h, seed)          -- FREE: like the grey under the finger. WIDE: and at least GAP pixels away from everything else
    local run = ffi.new("uint8_t[?]", w * h)
    for y = 0, h - 1 do
        local last = -99
        for x = 0, w - 1 do
            local i = y * w + x
            if abs(d[y * stride + x] - seed) <= LIKE then s[i] = FREE else s[i] = 0; last = x end
            run[i] = min(9, x - last)
        end
        last = 9999
        for x = w - 1, 0, -1 do
            local i = y * w + x
            if s[i] == 0 then last = x end
            run[i] = min(run[i], last - x)
        end
    end
    for x = 0, w - 1 do                     -- the same upwards and downwards
        local last = -99
        for y = 0, h - 1 do
            local i = y * w + x
            if run[i] <= GAP then last = y end
            if y - last > GAP then s[i] = bit.bor(s[i], WIDE) end
        end
        last = 9999
        for y = h - 1, 0, -1 do
            local i = y * w + x
            if run[i] <= GAP then last = y end
            if last - y <= GAP then s[i] = bit.band(s[i], FREE) end
        end
    end
end)
-- From the places in `stack`, over all neighbours with these marks
local flood = fast(function(s, w, h, stack, n, need, set, most)
    local start = n
    while n > 0 do
        n = n - 1
        local i = stack[n]
        local x = i % w
        for k = 0, 3 do
            local j = k == 0 and i - 1 or k == 1 and i + 1 or k == 2 and i - w or i + w
            if not (k == 0 and x == 0 or k == 1 and x == w - 1 or j < 0 or j >= w * h) and bit.band(s[j], need) == need and bit.band(s[j], set) == 0 then
                s[j] = bit.bor(s[j], set); stack[n] = j; n = n + 1
            end
        end
    end
end)
local widen = fast(function(s, w, h, a, b, n)           -- the ring around the area, GAP times: what was kept away from the lines comes back
    for _ = 1, GAP do
        local m = 0
        for k = 0, n - 1 do
            local i = a[k]
            local x, y = i % w, floor(i / w)
            for v = max(0, y - 1), min(h - 1, y + 1) do for u = max(0, x - 1), min(w - 1, x + 1) do
                local j = v * w + u
                if bit.band(s[j], FREE + IN) == FREE then s[j] = bit.bor(s[j], IN); b[m] = j; m = m + 1 end
            end end
        end
        a, b, n = b, a, m
        if n == 0 then break end
    end
end)
local edge = fast(function(s, w, h, a)        -- the pixels of the area that have something else beside them
    local n = 0
    for y = 0, h - 1 do for x = 0, w - 1 do
        local i = y * w + x
        if bit.band(s[i], IN) ~= 0 and (x > 0 and bit.band(s[i - 1], IN) == 0 or x < w - 1 and bit.band(s[i + 1], IN) == 0 or y > 0 and bit.band(s[i - w], IN) == 0 or y < h - 1 and bit.band(s[i + w], IN) == 0) then
            a[n] = i; n = n + 1
        end
    end end
    return n
end)
local corners = fast(function(s, w, h, a, n, b)          -- sharp corners and small holes beside the area
    for k = 0, n - 1 do
        for side = 0, 3 do
            local x = a[k] % w
            local j = side == 0 and a[k] - 1 or side == 1 and a[k] + 1 or side == 2 and a[k] - w or a[k] + w
            if not (side == 0 and x == 0 or side == 1 and x == w - 1 or j < 0 or j >= w * h) and bit.band(s[j], FREE + IN + SEEN) == FREE then
                local m, done, good = 1, 0, true
                b[0] = j; s[j] = bit.bor(s[j], SEEN)
                while done < m and good do
                    local i = b[done]
                    done = done + 1
                    local u = i % w
                    for q = 0, 3 do
                        local o = q == 0 and i - 1 or q == 1 and i + 1 or q == 2 and i - w or i + w
                        if not (q == 0 and u == 0 or q == 1 and u == w - 1 or o < 0 or o >= w * h) then
                            local f = bit.band(s[o], FREE + IN + SEEN)
                            if f == FREE then s[o] = bit.bor(s[o], SEEN); b[m] = o; m = m + 1
                            elseif f == FREE + SEEN then       -- its own, or a large one from before
                                local own = false
                                for r = max(0, m - 200), m - 1 do if b[r] == o then own = true; break end end
                                if not own then good = false end
                            end
                        end
                    end
                    if m > SMALL then good = false end
                end
                if good then for r = 0, m - 1 do s[b[r]] = bit.bor(s[b[r]], IN) end end
            end
        end
    end
end)
local under = fast(function(d, stride, s, w, h, a, b, n)          -- on into lines that fade: as long as it gets darker, and gets darker still beyond
    for _ = 1, UNDER do
        local m = 0
        for k = 0, n - 1 do
            local i = a[k]
            local x, y = i % w, floor(i / w)
            local here = d[y * stride + x]
            for q = 0, 3 do
                local u, v = x + (q == 0 and -1 or q == 1 and 1 or 0), y + (q == 2 and -1 or q == 3 and 1 or 0)
                if u >= 0 and v >= 0 and u < w and v < h and bit.band(s[v * w + u], IN) == 0 then
                    local c = d[v * stride + u]
                    if c < here and (u > 0 and d[v * stride + u - 1] < c - 6 or u < w - 1 and d[v * stride + u + 1] < c - 6 or v > 0 and d[(v - 1) * stride + u] < c - 6
                        or v < h - 1 and d[(v + 1) * stride + u] < c - 6) then
                        s[v * w + u] = bit.bor(s[v * w + u], IN); b[m] = v * w + u; m = m + 1
                    end
                end
            end
        end
        a, b, n = b, a, m
        if n == 0 then break end
    end
end)
local spans = fast(function(s, w, h, out, box)
    local n = 0
    box[0], box[1], box[2], box[3] = w, h, 0, 0
    for y = 0, h - 1 do
        local from = -1
        for x = 0, w do
            local is = x < w and bit.band(s[y * w + x], IN) ~= 0
            if is and from < 0 then from = x
            elseif not is and from >= 0 then
                if out then out[3 * n], out[3 * n + 1], out[3 * n + 2] = y, from, x end
                n = n + 1
                box[0], box[1], box[2], box[3] = min(box[0], from), min(box[1], y), max(box[2], x), y + 1
                from = -1
            end
        end
    end
    return n
end)
local function rows(area)                   -- where each row starts, to find it quickly
    area.start = {}
    for n = area.n - 1, 0, -1 do area.start[area.spans[3 * n]] = n end
    return area
end
function fill.area(n, list, box) return rows({ n = n, spans = list, box = box }) end

function fill.find(l, x, y)                 -- l: the drawing at 100 %. Returns the area and the grey under the finger
    local w, h = l.w, l.h
    x, y = max(0, min(w - 1, floor(x))), max(0, min(h - 1, floor(y)))
    local seed = l.data[y * l.stride + x]
    local s, a, b = ffi.new("uint8_t[?]", w * h), ffi.new("int32_t[?]", w * h), ffi.new("int32_t[?]", w * h)
    mark(l.data, s, l.stride, w, h, seed)
    local at, need
    for r = 0, GAP + 2 do                   -- near a line the finger itself is not in the wide part, but something beside it is
        for v = max(0, y - r), min(h - 1, y + r) do for u = max(0, x - r), min(w - 1, x + r) do
            if not at and bit.band(s[v * w + u], WIDE) ~= 0 then at = v * w + u end
        end end
    end
    if at then need = WIDE else at, need = y * w + x, FREE end          -- too narrow everywhere: then without looking for gaps
    s[at] = bit.bor(s[at], IN); a[0] = at
    flood(s, w, h, a, 1, need, IN)
    if need == WIDE then
        widen(s, w, h, a, b, edge(s, w, h, a))
        corners(s, w, h, a, edge(s, w, h, a), b)
    end
    if seed >= 96 then under(l.data, l.stride, s, w, h, a, b, edge(s, w, h, a)) end
    local box = ffi.new("int32_t[4]")
    local n = spans(s, w, h, nil, box)
    local list = ffi.new("int32_t[?]", 3 * n)
    spans(s, w, h, list, box)
    return fill.area(n, list, { box[0], box[1], box[2], box[3] }), seed
end
function fill.shift(area, x, y)             -- found in a part of the sheet: to its place on the whole one
    for n = 0, area.n - 1 do
        local s = area.spans + 3 * n
        s[0], s[1], s[2] = s[0] + y, s[1] + x, s[2] + x
    end
    local b = area.box
    return fill.area(area.n, area.spans, { b[1] + x, b[2] + y, b[3] + x, b[4] + y })
end
function fill.has(area, x, y)
    local n = area.start[y]
    while n and n < area.n and area.spans[3 * n] == y do
        if x >= area.spans[3 * n + 1] and x < area.spans[3 * n + 2] then return true end
        n = n + 1
    end
    return false
end
-- What is darker than the area was, such as the soft edge of a line, stays as much darker than the new grey. So no light rim is left.
local lay = fast(function(row, x0, x1, v, seed, opa)
    for x = x0, x1 - 1 do
        local d = row[x] + 0
        local aim = d < seed and v * d / seed or v
        row[x] = floor(d + (aim - d) * opa + 0.5)
    end
end)
local tint = fast(function(row, x0, x1, v, all) for x = x0, x1 - 1 do if all or v < row[x] then row[x] = v end end end)
function fill.draw(op, l, clip)
    local area, z = op.area, l.z
    require("engine").areas(l)
    for y = clip[2], clip[4] - 1 do
        local v = floor((y + l.oy) / z)
        local n = area.start[v]
        while n and n < area.n and area.spans[3 * n] == v do
            local x0, x1 = max(clip[1], area.spans[3 * n + 1] * z - l.ox), min(clip[3], area.spans[3 * n + 2] * z - l.ox)
            if x1 > x0 then
                local opa = (op.opacity or 100) / 100
                lay(l.data + y * l.stride, x0, x1, op.v, op.seed, opa); lay(l.area + y * l.stride, x0, x1, op.v, op.seed, opa)
                tint(l.tint + y * l.stride, x0, x1, op.v, opa == 1)
            end
            n = n + 1
        end
    end
    return clip
end
return fill
