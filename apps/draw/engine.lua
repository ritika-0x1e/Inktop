-- Draws strokes into grey pictures: one byte a pixel, 0 black to 255 white. No window and no Kindle here.
-- A layer is such a picture at one zoom: { data, stride, w, h, z, ox, oy }. A place x, y on the sheet is x * z - ox, y * z - oy in it.
-- A stroke never goes straight into a layer. It is first drawn into a mask, how much of it there is at each pixel, and the mask is then blended with the picture as it was
-- before the stroke. So a line that crosses itself is not darker there, and what is live under the finger is the same as what is drawn again later.
-- Where something dark was drawn that is more than a line (Fill, a filled shape, shading, Solid), a layer has two more pictures: area, with only those places and no lines, and
-- tint, the grey they were drawn with. Both are 255 for paper. A see-through marker needs them: over what is darker than itself it would not show, so there it covers. From then
-- on that place is like paper again, and the next crossing is darker. Whatever copies a layer copies them too.
-- An op is one thing that was drawn, see doc.lua:
--   tool    "pen", "marker", "shade", "spot" or "fill"          style   see STYLES          v   the grey, 0 to 255          opacity 0 to 100
--   w       width on the sheet          density 1 to 3, spread 0 to 100, for shade          mirror  1, 2, 4, 6 or 12
--   pts, n  its places on the sheet in 1/16 pixel, x and y in turn. BREAK in place of x: the finger was away from the sheet
--   clip    { x0, y0, x1, y1 } on the sheet: nothing of it lies outside, because it was drawn while the sheet was cropped. Or nil
--   shape   { kind, x0, y0, x1, y1, filled, even } in place of pts          area, seed   for fill, see fill.lua
local ffi, bit = require("ffi"), require("bit")
local floor, sqrt, min, max, abs = math.floor, math.sqrt, math.min, math.max, math.abs
local engine = { BREAK = 2 ^ 30, UNIT = 16 }
local BREAK, UNIT = engine.BREAK, engine.UNIT
local u8 = "uint8_t[?]"

-- ui.lua switches the compiler off, because GTK calls back into Lua. These loops only touch memory, so they may be compiled. Without the compiler they still work, more slowly.
-- One that is called by another one leaves the compiler as it is.
local on = false
local function fast(fn)
    return function(...)
        if on then return fn(...) end
        on = true; jit.on()
        local a, b, c, d = fn(...)
        jit.off(); on = false
        return a, b, c, d
    end
end

engine.STYLES = {
    pen = { "Fineliner", "Brush", "Pencil", "Calligraphy", "Dashes" },
    marker = { "Flat", "Round", "Dry", "Solid" },
    shade = { "Smooth", "Soft edge", "Grain", "Spray", "Fine dots", "Dots", "Lines", "Crossed" },
}
local RUBS = { Grain = true, Spray = true, ["Soft edge"] = true }               -- these get darker while rubbing. All others only after lifting
engine.NIB = math.pi / 4                    -- the angle of Calligraphy's nib

-- Tiles: for each pixel of the sheet, how much of the grey there has to be before it turns dark. They repeat, and are fixed to the sheet ----------------------
local N = 256                               -- the grain repeats after this many pixels
local seed
local function random() seed = (seed * 1103 + 12345) % 1048576; return seed / 1048576 end           -- our own, so that a drawing looks the same every time
local function flatten(from, to, n)         -- makes every value from 1 to 255 equally common, so that a level of 40 % darkens 40 % of the pixels
    local low, high = 1e9, -1e9
    for i = 0, n - 1 do low, high = min(low, from[i]), max(high, from[i]) end
    local BINS = 2048
    local count, k = ffi.new("int32_t[?]", BINS + 1), (BINS - 1) / (high - low)
    for i = 0, n - 1 do local b = floor((from[i] - low) * k); count[b] = count[b] + 1 end
    local sum = 0
    for b = 0, BINS do local c = count[b]; count[b] = sum + c / 2; sum = sum + c end
    for i = 0, n - 1 do to[i] = 1 + floor(254 * count[floor((from[i] - low) * k)] / n) end
end
local function noise(start, across, down)   -- across, down: how far a speck is smeared
    seed = start
    local a, b = ffi.new("float[?]", N * N), ffi.new("float[?]", N * N)
    for i = 0, N * N - 1 do a[i] = random() end
    for y = 0, N - 1 do for x = 0, N - 1 do
        local s = 0
        for d = -across, across do s = s + a[y * N + bit.band(x + d, N - 1)] * (across + 1 - abs(d)) end
        b[y * N + x] = s
    end end
    for y = 0, N - 1 do for x = 0, N - 1 do
        local s = 0
        for d = -down, down do s = s + b[bit.band(y + d, N - 1) * N + x] * (down + 1 - abs(d)) end
        a[y * N + x] = s
    end end
    local out = ffi.new(u8, N * N)
    flatten(a, out, N * N)
    return out
end
noise = fast(noise)
local SOURCES = { grain = { 7, 1, 1 }, specks = { 77, 1, 1 }, streaks = { 777, 14, 1 } }
local sources = {}
local function source(name) sources[name] = sources[name] or noise(unpack(SOURCES[name])); return sources[name] end
local enlarge = fast(function(from, size, z)  -- the grain at another zoom: smooth between its points, so that a speck has a clean edge
    local t = floor(size * z)
    local out = ffi.new(u8, t * t)
    for y = 0, t - 1 do
        local fy = (y + 0.5) / z - 0.5
        local y0 = floor(fy); local ky = fy - y0
        local r0, r1 = bit.band(y0, size - 1) * size, bit.band(y0 + 1, size - 1) * size
        for x = 0, t - 1 do
            local fx = (x + 0.5) / z - 0.5
            local x0 = floor(fx); local kx = fx - x0
            local a, b = bit.band(x0, size - 1), bit.band(x0 + 1, size - 1)
            out[y * t + x] = (from[r0 + a] * (1 - kx) + from[r0 + b] * kx) * (1 - ky) + (from[r1 + a] * (1 - kx) + from[r1 + b] * kx) * ky
        end
    end
    return out
end)
-- Dots stand in a grid turned by 45 degrees: two in each square of `size`. The value is the part of the grid's area that lies nearer to a dot.
local dots = fast(function(size, z)
    local t = floor(size * z)
    local out = ffi.new(u8, t * t)
    for y = 0, t - 1 do for x = 0, t - 1 do
        local px, py, near = (x + 0.5) / z, (y + 0.5) / z, 1e9
        for i = -1, 1 do for j = -1, 1 do
            local dx, dy = px - (i + 0.25) * size, py - (j + 0.25) * size
            near = min(near, dx * dx + dy * dy)
            dx, dy = dx - size / 2, dy - size / 2
            near = min(near, dx * dx + dy * dy)
        end end
        out[y * t + x] = max(1, min(255, 255 * near * math.pi / (size * size / 2)))
    end end
    return out
end)
local lines = fast(function(size, z, crossed)
    local t = floor(size * z)
    local out = ffi.new(u8, t * t)
    for y = 0, t - 1 do for x = 0, t - 1 do
        local a = ((x + y + 1) / z % size) / size                       -- 0 to 1 across one line and its gap
        local m = abs(a - 0.5) * 2
        if crossed then
            local b = ((x - y) / z % size) / size
            m = min(m, abs(b - 0.5) * 2)
            m = 1 - (1 - m) * (1 - m)
        end
        out[y * t + x] = max(1, min(255, 255 * m))
    end end
    return out
end)
-- size of the tile, and how much of the area is dark, for Light, Medium and Dense
local PATTERN = {
    ["Fine dots"] = { kind = "dots", size = { 12, 12, 12 }, level = { 0.10, 0.18, 0.32 } },
    Dots = { kind = "dots", size = { 26, 26, 26 }, level = { 0.10, 0.19, 0.34 } },
    Lines = { kind = "lines", size = { 24, 16, 12 }, level = { 0.27, 0.27, 0.30 } },
    Crossed = { kind = "crossed", size = { 28, 20, 14 }, level = { 0.34, 0.36, 0.40 } },
    Grain = { kind = "grain", level = { 0.32, 0.55, 0.80 }, gain = 3.5 },
    Spray = { kind = "specks", level = { 0.40, 0.66, 0.95 }, gain = 3.5 },
}
local tiles, tile_order = {}, {}
local function tile(kind, size, z)          -- its values and how many pixels wide it is
    local key = kind .. " " .. size .. " " .. z
    local t = tiles[key]
    if not t then
        local data
        if SOURCES[kind] then data = z == 1 and source(kind) or enlarge(source(kind), N, z)
        elseif kind == "dots" then data = dots(size, z) else data = lines(size, z, kind == "crossed") end
        t = { data = data, size = floor(size * z) }
        tiles[key] = t
        tile_order[#tile_order + 1] = key
        if #tile_order > 24 then tiles[table.remove(tile_order, 1)] = nil end
    end
    return t.data, t.size
end

-- Into the mask ----------------------------------------------------------------------------------------------------------------------------------------
-- All of them stay inside the clip x0, y0, x1, y1 (x1 and y1 are outside) and keep the larger value, but slab and half, which add.
-- A line with round ends that may get wider or narrower. ka, kb: how dark at each end, 0 to 255, for lines thinner than a pixel
local capsule = fast(function(m, stride, x0, y0, x1, y1, ax, ay, ra, ka, bx, by, rb, kb)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local inv = len2 > 1e-9 and 1 / len2 or 0
    local r = max(ra, rb) + 1
    x0, y0 = max(x0, floor(min(ax, bx) - r)), max(y0, floor(min(ay, by) - r))
    x1, y1 = min(x1, floor(max(ax, bx) + r) + 1), min(y1, floor(max(ay, by) + r) + 1)
    local dr, dk = rb - ra, kb - ka
    for y = y0, y1 - 1 do
        local row, py = m + y * stride, y + 0.5 - ay
        for x = x0, x1 - 1 do
            local px = x + 0.5 - ax
            local t = (px * dx + py * dy) * inv
            t = max(0, min(1, t))
            local ex, ey = px - t * dx, py - t * dy
            local c = ra + t * dr + 0.5 - sqrt(ex * ex + ey * ey)
            if c > 0 then
                local v = floor(min(1, c) * (ka + t * dk) + 0.5)
                if v > row[x] then row[x] = v end
            end
        end
    end
end)
-- The same with an even width, for the marker: ea, eb over 0 make an end square, sticking out that far. streaks: paper that shows through, along the line; s0: how far along the
-- line a is. k: pixels to a pixel of the sheet
local ribbon = fast(function(m, stride, x0, y0, x1, y1, ax, ay, bx, by, r, ea, eb, streaks, s0, k)
    local dx, dy = bx - ax, by - ay
    local len = sqrt(dx * dx + dy * dy)
    if len < 1e-6 then dx, dy, len = 1, 0, 1e-6 else dx, dy = dx / len, dy / len end
    local far = r * 1.42 + 2
    x0, y0 = max(x0, floor(min(ax, bx) - far)), max(y0, floor(min(ay, by) - far))
    x1, y1 = min(x1, floor(max(ax, bx) + far) + 1), min(y1, floor(max(ay, by) + far) + 1)
    for y = y0, y1 - 1 do
        local row, py = m + y * stride, y + 0.5 - ay
        for x = x0, x1 - 1 do
            local px = x + 0.5 - ax
            local s, d = px * dx + py * dy, px * dy - py * dx
            local c = r + 0.5 - abs(d)
            if s < 0 then
                if ea > 0 then c = min(c, s + ea + 0.5) else c = r + 0.5 - sqrt(s * s + d * d) end
            elseif s > len then
                if eb > 0 then c = min(c, len + eb + 0.5 - s) else local o = s - len; c = r + 0.5 - sqrt(o * o + d * d) end
            end
            if c > 0 then
                c = min(1, c) * 255
                if streaks then
                    local t = streaks[bit.band(floor(d * k + 1024), N - 1) * N + bit.band(floor((s + s0) * k * 0.5 + 4096), N - 1)]
                    c = c * max(0, min(1, (168 - t) / 40))
                end
                local v = floor(c + 0.5)
                if v > row[x] then row[x] = v end
            end
        end
    end
end)
-- A nib that never turns: half its length along nx, ny, half its thickness t. It goes from a to b
local nib = fast(function(m, stride, x0, y0, x1, y1, ax, ay, bx, by, nx, ny, half, t)
    local dx, dy = bx - ax, by - ay
    local along, down = dx * nx + dy * ny, dx * -ny + dy * nx
    local far = half + t + 2
    x0, y0 = max(x0, floor(min(ax, bx) - far)), max(y0, floor(min(ay, by) - far))
    x1, y1 = min(x1, floor(max(ax, bx) + far) + 1), min(y1, floor(max(ay, by) + far) + 1)
    local low, high = min(0, down) - t, max(0, down) + t
    local slope = abs(down) / sqrt(along * along + down * down + 1e-9)
    if abs(down) < t then slope = 1 end
    local inv = abs(down) > 1e-6 and 1 / down or 0
    for y = y0, y1 - 1 do
        local row, py = m + y * stride, y + 0.5 - ay
        for x = x0, x1 - 1 do
            local px = x + 0.5 - ax
            local n, d = px * nx + py * ny, px * -ny + py * nx
            local out = max(low - d, d - high)
            if out < 0.5 then
                local t0, t1 = 0, 1
                if inv ~= 0 then
                    t0, t1 = (d - t) * inv, (d + t) * inv
                    if t0 > t1 then t0, t1 = t1, t0 end
                    t0, t1 = max(0, min(1, t0)), max(0, min(1, t1))
                end
                local a, b = t0 * along, t1 * along
                if a > b then a, b = b, a end
                out = max(out, max(a - half - n, n - b - half) * slope)
                if out < 0.5 then
                    local v = floor(min(1, 0.5 - out) * 255 + 0.5)
                    if v > row[x] then row[x] = v end
                end
            end
        end
    end
end)
-- A line whose darkness goes by the distance from its middle: prof[0..256] from the middle to R
local soft = fast(function(m, stride, x0, y0, x1, y1, ax, ay, bx, by, R, prof)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local inv, k, R2 = len2 > 1e-9 and 1 / len2 or 0, 256 / R, R * R
    x0, y0 = max(x0, floor(min(ax, bx) - R)), max(y0, floor(min(ay, by) - R))
    x1, y1 = min(x1, floor(max(ax, bx) + R) + 1), min(y1, floor(max(ay, by) + R) + 1)
    for y = y0, y1 - 1 do
        local row, py = m + y * stride, y + 0.5 - ay
        for x = x0, x1 - 1 do
            local px = x + 0.5 - ax
            local t = max(0, min(1, (px * dx + py * dy) * inv))
            local ex, ey = px - t * dx, py - t * dy
            local d = ex * ex + ey * ey
            if d < R2 then
                local v = prof[floor(sqrt(d) * k)]
                if v > row[x] then row[x] = v end
            end
        end
    end
end)
-- One pass of rubbing: the part of the line between two edges, s through a and e through b. Neighbours share their edge, so that nothing is counted twice or left out
local slab = fast(function(m, stride, x0, y0, x1, y1, ax, ay, bx, by, sx, sy, ex, ey, R, prof)
    local dx, dy = bx - ax, by - ay
    local len = sqrt(dx * dx + dy * dy)
    local ux, uy, k = dx / len, dy / len, 256 / R
    x0, y0 = max(x0, floor(min(ax, bx) - R)), max(y0, floor(min(ay, by) - R))
    x1, y1 = min(x1, floor(max(ax, bx) + R) + 1), min(y1, floor(max(ay, by) + R) + 1)
    for y = y0, y1 - 1 do
        local row, py = m + y * stride, y + 0.5 - ay
        for x = x0, x1 - 1 do
            local px = x + 0.5 - ax
            if px * sx + py * sy >= 0 and (px - dx) * ex + (py - dy) * ey < 0 then
                local d = abs(px * uy - py * ux)
                if d < R then row[x] = min(255, row[x] + prof[floor(d * k)]) end
            end
        end
    end
end)
local half = fast(function(m, stride, x0, y0, x1, y1, ax, ay, nx, ny, R, prof)              -- the round end of it, on the side that n points to. n = 0, 0: all round
    local k, R2 = 256 / R, R * R
    local whole = nx == 0 and ny == 0
    x0, y0, x1, y1 = max(x0, floor(ax - R)), max(y0, floor(ay - R)), min(x1, floor(ax + R) + 1), min(y1, floor(ay + R) + 1)
    for y = y0, y1 - 1 do
        local row, py = m + y * stride, y + 0.5 - ay
        for x = x0, x1 - 1 do
            local px = x + 0.5 - ax
            local d = px * px + py * py
            if d < R2 and (whole or px * nx + py * ny >= 0) then row[x] = min(255, row[x] + prof[floor(sqrt(d) * k)]) end
        end
    end
end)
-- The inside of a shape, by even and odd crossings, four lines to a pixel. xs, ys: its n corners
local inside = fast(function(m, stride, x0, y0, x1, y1, xs, ys, n, level, cuts, cover, width)
    for y = y0, y1 - 1 do
        for x = 0, width do cover[x] = 0 end
        local any = false
        for s = 0, 3 do
            local sy, c = y + 0.125 + s * 0.25, 0
            local j = n - 1
            for i = 0, n - 1 do
                if (ys[i] > sy) ~= (ys[j] > sy) then
                    local x = xs[i] + (sy - ys[i]) / (ys[j] - ys[i]) * (xs[j] - xs[i])
                    local at = c
                    while at > 0 and cuts[at - 1] > x do cuts[at] = cuts[at - 1]; at = at - 1 end
                    cuts[at] = x; c = c + 1
                end
                j = i
            end
            for i = 0, c - 2, 2 do
                local a, b = max(x0, cuts[i]), min(x1, cuts[i + 1])
                if b > a then
                    any = true
                    local fa, fb = floor(a), floor(b)
                    if fa == fb then cover[fa] = cover[fa] + (b - a)
                    else
                        cover[fa] = cover[fa] + (fa + 1 - a)
                        for x = fa + 1, fb - 1 do cover[x] = cover[x] + 1 end
                        cover[fb] = cover[fb] + (b - fb)
                    end
                end
            end
        end
        if any then
            local row = m + y * stride
            for x = x0, x1 - 1 do
                local v = floor(cover[x] * 0.25 * level + 0.5)
                if v > row[x] then row[x] = v end
            end
        end
    end
end)

-- The mask onto the picture ---------------------------------------------------------------------------------------------------------------------------
-- from: the picture as it was before; to: where it goes, may be the same. v: the grey, dark: "darker where it crosses" instead of covering. opa: 0 to 256.
-- t, size: a tile, or nil; tx, ty: where the clip's corner is in it. how: 0 the tile decides where the mask is dark, 1 it only breaks the mask up (Pencil), 2 it only roughens it a little
-- (Soft edge). area0, tint0: from's, or nil; area1, tint1: to's. is: whether this is such an area itself. Returns what really changed: left, top, right, bottom, or nothing
local blend = fast(function(from, to, m, stride, x0, y0, x1, y1, v, dark, opa, t, size, tx, ty, gain, how, area0, tint0, area1, tint1, is)
    local left, top, right, bottom = 1e9, 1e9, -1, -1
    for y = y0, y1 - 1 do
        local b, i, r = from + y * stride, to + y * stride, m + y * stride
        local line = t and t + (ty + y - y0) % size * size
        local at, row = tx, y * stride
        for x = x0, x1 - 1 do
            local c = r[x] + 0
            local new = b[x] + 0
            if c > 0 then
                if t then
                    local n = line[at]
                    if how == 0 then c = max(0, min(255, (c - n) * gain + 128))
                    elseif how == 1 then c = c * max(0, min(255, (172 - n) * gain + 128)) / 255
                    else c = max(0, min(255, c + (n - 128) * c * (255 - c) / 130000)) end
                    c = floor(c)
                end
                local a = bit.rshift(c * opa, 8)
                local aim = v
                if area0 then
                    local g, k = area0[row + x] + 0, tint0[row + x] + 0
                    if dark then
                        if k >= v then aim = bit.rshift(new * v * 257 + 32768, 16)
                        else                -- a line on the area stays as much darker as it was
                            if new < g then aim = floor(v * new / g + 0.5) end
                            g = g + bit.arshift((255 - g) * a * 257 + 32768, 16)
                            if a >= 240 then k = 255 end
                        end
                    elseif is then
                        g = g + bit.arshift((v - g) * a * 257 + 32768, 16)
                        if a >= 240 or a > 0 and v < k then k = v end
                    end
                    area1[row + x], tint1[row + x] = g, k
                elseif dark then aim = bit.rshift(new * v * 257 + 32768, 16) end
                new = new + bit.arshift((aim - new) * a * 257 + 32768, 16)
            end
            if i[x] ~= new then
                i[x] = new
                if x < left then left = x end
                if x > right then right = x end
                if y < top then top = y end
                bottom = y
            end
            at = at + 1
            if at == size then at = 0 end
        end
    end
    if right >= 0 then return left, top, right + 1, bottom + 1 end
end)

-- Boxes: { x0, y0, x1, y1 }, or nil for nothing -------------------------------------------------------------------------------------------------------------
function engine.union(a, b)
    if not a then return b end
    if not b then return a end
    return { min(a[1], b[1]), min(a[2], b[2]), max(a[3], b[3]), max(a[4], b[4]) }
end
function engine.common(a, b)
    if not a or not b then return nil end
    local x0, y0, x1, y1 = max(a[1], b[1]), max(a[2], b[2]), min(a[3], b[3]), min(a[4], b[4])
    return x1 > x0 and y1 > y0 and { x0, y0, x1, y1 } or nil
end
local union, common = engine.union, engine.common

function engine.layer(w, h, z, ox, oy)
    local stride = math.ceil(w / 4) * 4
    local l = { w = w, h = h, stride = stride, z = z or 1, ox = ox or 0, oy = oy or 0, data = ffi.new(u8, stride * h) }
    ffi.fill(l.data, stride * h, 255)
    return l
end
function engine.whole(l) return { 0, 0, l.w, l.h } end
function engine.areas(l)                    -- gives a layer its two more pictures, if it has none yet
    if l.area then return end
    l.area, l.tint = ffi.new(u8, l.stride * l.h), ffi.new(u8, l.stride * l.h)
    ffi.fill(l.area, l.stride * l.h, 255); ffi.fill(l.tint, l.stride * l.h, 255)
end
local EXTRA = { "area", "tint" }
local scratch                               -- the mask. All of it is 0 between two strokes
local function mask(l)
    if not scratch or scratch.size < l.stride * l.h then scratch = { size = l.stride * l.h, data = ffi.new(u8, l.stride * l.h) } end
    return scratch.data
end
function engine.wipe(l, box, value)         -- one grey into a part of a layer
    for y = box[2], box[4] - 1 do ffi.fill(l.data + y * l.stride + box[1], box[3] - box[1], value or 255) end
    if l.area then for _, e in ipairs(EXTRA) do for y = box[2], box[4] - 1 do ffi.fill(l[e] + y * l.stride + box[1], box[3] - box[1], 255) end end end
end
local function clear_mask(l, box)
    local m = mask(l)
    for y = box[2], box[4] - 1 do ffi.fill(m + y * l.stride + box[1], box[3] - box[1], 0) end
end
function engine.copy(from, to, box)         -- between two layers of the same size
    for y = box[2], box[4] - 1 do ffi.copy(to.data + y * to.stride + box[1], from.data + y * from.stride + box[1], box[3] - box[1]) end
    if not from.area and not to.area then return end
    engine.areas(from); engine.areas(to)
    for _, e in ipairs(EXTRA) do for y = box[2], box[4] - 1 do ffi.copy(to[e] + y * to.stride + box[1], from[e] + y * from.stride + box[1], box[3] - box[1]) end end
end
-- Parts of a picture that Undo keeps, put away small, and exactly. Each row is a list of pieces: two bytes with what it is and how long, and for some the bytes themselves:
--   0 these bytes      1 as the row above      2 as the pixel before      3 as it follows from another picture, which is put back first:
-- area is mostly the same as data, and tint mostly what it was the last time that area had this grey. So the two cost next to nothing, and a filled sheet too.
pcall(ffi.cdef, "int memcmp(const void *, const void *, size_t);")
local compare = ffi.C.memcmp
local LEAST, packed = 5, nil                -- shorter pieces than this do not pay; packed: room to work in
local guess = ffi.new(u8, 256)              -- for each grey in area the tint it had last
local pack = fast(function(from, other, rule, stride, w, h)        -- rule: 0 there is no other picture, 1 the same as in other, 2 tint from area
    local most = (w + 2) * h
    if not packed or packed.size < most then packed = { size = most, data = ffi.new(u8, most) } end
    local out, n = packed.data, 0
    ffi.fill(guess, 256, 255)
    for y = 0, h - 1 do
        local row, o = from + y * stride, other + y * stride
        local up = row - stride
        local x, open = 0, 0                -- open: from here on the bytes themselves, not written yet
        while x < w do
            while x > 0 and x + LEAST <= w do       -- grain: a piece from here would reach this pixel too. If nothing fits there, the next one can only begin after it
                local e = x + LEAST - 1
                local v = row[e]
                if v == row[e - 1] or y > 0 and v == up[e] or rule == 1 and v == o[e] or rule == 2 and v == guess[o[e]] then break end
                if rule == 2 then for i = x, e do guess[o[i]] = row[i] end end
                x = e + 1
            end
            if x >= w then break end
            local best, what = 0, 0
            if x == 0 and y > 0 and compare(row, up, w) == 0 then best, what = w, 1          -- often, and much quicker than one by one
            elseif x == 0 and rule == 1 and compare(row, o, w) == 0 then best, what = w, 3
            elseif rule == 1 then
                local e = x
                while e < w and row[e] == o[e] do e = e + 1 end
                best, what = e - x, 3
            elseif rule == 2 then
                local e = x
                while e < w and row[e] == guess[o[e]] do e = e + 1 end
                best, what = e - x, 3
            end
            if y > 0 and x + best < w then
                local e = x
                while e < w and row[e] == up[e] do e = e + 1 end
                if e - x > best then best, what = e - x, 1 end
            end
            if x > 0 and x + best < w then
                local e, v = x, row[x - 1]
                while e < w and row[e] == v do e = e + 1 end
                if e - x > best then best, what = e - x, 2 end
            end
            if best >= LEAST or best > 0 and x + best == w and open == x then
                if x > open then
                    out[n], out[n + 1] = bit.rshift(x - open, 8), bit.band(x - open, 255); n = n + 2
                    ffi.copy(out + n, row + open, x - open); n = n + x - open
                end
                out[n], out[n + 1] = what * 64 + bit.rshift(best, 8), bit.band(best, 255); n = n + 2
                if rule == 2 and what ~= 3 then for i = x, x + best - 1 do guess[o[i]] = row[i] end end
                x = x + best; open = x
            else
                if rule == 2 then guess[o[x]] = row[x] end
                x = x + 1
            end
        end
        if x > open then
            out[n], out[n + 1] = bit.rshift(x - open, 8), bit.band(x - open, 255); n = n + 2
            ffi.copy(out + n, row + open, x - open); n = n + x - open
        end
    end
    local part = ffi.new(u8, n)
    ffi.copy(part, out, n)
    return part, n
end)
local unpack_into = fast(function(part, to, other, rule, stride, w, h)
    local n = 0
    ffi.fill(guess, 256, 255)
    for y = 0, h - 1 do
        local row, o, x = to + y * stride, other + y * stride, 0
        while x < w do
            local what, long = bit.rshift(part[n], 6), bit.band(part[n], 63) * 256 + part[n + 1]
            n = n + 2
            if what == 0 then ffi.copy(row + x, part + n, long); n = n + long
            elseif what == 1 then ffi.copy(row + x, row - stride + x, long)
            elseif what == 2 then ffi.fill(row + x, long, row[x - 1])
            elseif rule == 1 then ffi.copy(row + x, o + x, long)
            else for i = x, x + long - 1 do row[i] = guess[o[i]] end end
            if rule == 2 and what ~= 3 then for i = x, x + long - 1 do guess[o[i]] = row[i] end end
            x = x + long
        end
    end
end)
local PLANES = { { "data", "data", 0 }, { "area", "data", 1 }, { "tint", "area", 2 } }          -- in this order
local SMALL = 400000                        -- bytes: up to here they are kept as they are, which is quicker
local exchange = fast(function(a, stride, b, w, h)
    local row = ffi.new(u8, w)
    for y = 0, h - 1 do ffi.copy(row, a + y * stride, w); ffi.copy(a + y * stride, b + y * w, w); ffi.copy(b + y * w, row, w) end
end)
function engine.cut(l, box)                 -- a part of a layer, to put it back later. bytes: how much room it takes
    local w, h, at = box[3] - box[1], box[4] - box[2], box[2] * l.stride + box[1]
    local p = { box = box, bytes = 0, plain = w * h * (l.area and 3 or 1) <= SMALL }
    for _, e in ipairs(PLANES) do
        local from, n = l[e[1]], w * h
        if from and p.plain then
            p[e[1]] = ffi.new(u8, n)
            for y = 0, h - 1 do ffi.copy(p[e[1]] + y * w, from + at + y * l.stride, w) end
        elseif from then p[e[1]], n = pack(from + at, l[e[2]] + at, e[3], l.stride, w, h) end
        if from then p.bytes = p.bytes + n end
    end
    return p
end
function engine.swap(l, p)                  -- puts it back, and keeps in it what was there. That can take more room, or less
    local box, at = p.box, p.box[2] * l.stride + p.box[1]
    local w, h = box[3] - box[1], box[4] - box[2]
    if p.plain and (p.area or not l.area) then
        for _, e in ipairs(PLANES) do if p[e[1]] then exchange(l[e[1]] + at, l.stride, p[e[1]], w, h) end end
        return
    end
    local now = engine.cut(l, box)
    for _, e in ipairs(PLANES) do
        local from, to = p[e[1]], l[e[1]]
        if from and p.plain then for y = 0, h - 1 do ffi.copy(to + at + y * l.stride, from + y * w, w) end
        elseif from then unpack_into(from, to + at, l[e[2]] + at, e[3], l.stride, w, h)
        elseif to then for y = 0, h - 1 do ffi.fill(to + at + y * l.stride, w, 255) end end
    end
    for _, e in ipairs(PLANES) do p[e[1]] = now[e[1]] end
    p.bytes, p.plain = now.bytes, now.plain
end

-- How a mirror repeats a stroke: { a, b, c, d } for x' = a x + b y, y' = c x + d y around the middle of the sheet
local mirrors = {}
function engine.mirrors(parts)
    if not mirrors[parts] then
        local out = { { 1, 0, 0, 1 } }
        if parts > 1 then
            out = {}
            for n = 0, parts / 2 - 1 do
                local a = n * 4 * math.pi / parts
                local c, s = math.cos(a), math.sin(a)
                out[#out + 1] = { c, -s, s, c }; out[#out + 1] = { -c, -s, -s, c }          -- turned, and turned after a mirror from left to right
            end
        end
        mirrors[parts] = out
    end
    return mirrors[parts]
end

-- One copy of one stroke, piece by piece --------------------------------------------------------------------------------------------------------------------
-- All its places are pixels of the layer. feed(x, y) for each place of the finger, curved between them; corner(x, y) for a shape, straight between them; stop() at the end.
-- It draws into the mask and says in self.box which part it has touched.
local pen = {}
pen.__index = pen
local function profile(op)                  -- how dark from the middle outwards, and how far out in widths
    local level = (PATTERN[op.style] and PATTERN[op.style].level or { 0.4, 0.7, 1 })[op.density or 2]
    local s = (op.spread or 0) / 100
    local outer = 1 + 2 * s                 -- up to three times as wide
    local core = 1 - 0.8 * s                -- even up to here
    if op.style == "Spray" then core = 0.55 - 0.45 * s elseif op.style == "Soft edge" then core = 0.25 - 0.2 * s end
    local most = op.style == "Soft edge" and level or min(1, 2 / (core + outer) * (op.style == "Spray" and 0.8 or 1)) * level          -- the same amount, over a wider place
    local out = ffi.new(u8, 258)
    for n = 0, 256 do
        local d = n / 256 * outer
        local f = d <= core and 1 or 0.5 + 0.5 * math.cos(math.pi * (d - core) / (outer - core))
        out[n] = floor(255 * most * f + 0.5)
    end
    return out, outer
end
local function new_pen(op, layer, clip, map, live)
    local self = setmetatable({ op = op, clip = clip, m = mask(layer), stride = layer.stride, z = layer.z, r = op.w * layer.z / 2, s = 0, live = live, map = map }, pen)
    self.thin = 255 * min(1, 2 * self.r)                                -- below one pixel a line gets lighter, not thinner
    self.r1 = max(self.r, 0.5)
    self.kind = op.tool == "spot" and "Fineliner" or op.style
    self.step = max(3, min(14, self.r / 3))
    self.near_by = op.shape and 0 or min(6, self.r * 0.3)               -- places closer together than this are passed over: with a wide line nobody sees them, and each one costs
    if op.tool == "shade" and op.style ~= "Smooth" then
        local outer
        self.prof, outer = profile(op)
        self.R = max(1.2, self.r * outer)
        self.step = max(3, min(24, self.R / 4))
        self.rub = RUBS[op.style] and not op.shape
    end
    if self.kind == "Brush" then self.tail, self.swell = 2.4 * self.r * 2, max(1, 7 * self.r * 2); self.step = max(2.5, self.r / 3) end
    if self.kind == "Calligraphy" then
        local a = engine.NIB
        local x, y = math.cos(a), -math.sin(a)
        if map then x, y = map[1] * x + map[2] * y, map[3] * x + map[4] * y end
        self.nx, self.ny = x, y
    end
    if self.kind == "Dry" then self.streaks = source("streaks") end
    return self
end
function pen:touch(ax, ay, bx, by, r)
    r = r + 1.5
    self.box = union(self.box, common(self.clip, { floor(min(ax, bx) - r), floor(min(ay, by) - r), floor(max(ax, bx) + r) + 1, floor(max(ay, by) + r) + 1 }))
end
function pen:near(ax, ay, bx, by, r)        -- is any of it in the clip?
    local c = self.clip
    return max(ax, bx) + r >= c[1] and min(ax, bx) - r <= c[3] and max(ay, by) + r >= c[2] and min(ay, by) - r <= c[4]
end
function pen:width_at(s, all)               -- Brush: pointed at both ends, and swelling along the way
    local f = min(1, s / self.tail, (all - s) / self.tail)
    f = max(0, f)
    f = f * (2 - f)
    return self.r * f * (0.78 - 0.22 * math.cos(2 * math.pi * s / self.swell))
end
function pen:brush(v)                       -- the last part gets wider as the line goes on: only that is drawn again
    v = v or self.vertices
    local all = v[#v][3]
    for n = max(self.done or 2, 2), #v do
        local a, b = v[n - 1], v[n]
        local ra, rb = self:width_at(a[3], all), self:width_at(b[3], all)
        if self:near(a[1], a[2], b[1], b[2], self.r + 2) then
            local c = self.clip
            capsule(self.m, self.stride, c[1], c[2], c[3], c[4], a[1], a[2], max(ra, 0.5), 255 * min(1, 2 * ra), b[1], b[2], max(rb, 0.5), 255 * min(1, 2 * rb))
            self:touch(a[1], a[2], b[1], b[2], max(ra, rb))
        end
        if a[3] >= self.tail and all - b[3] >= self.tail then self.done = n + 1 end
    end
end
function pen:rubbed(last)                   -- the piece from self.a to self.b, now that it is known where the next one goes
    local a, b = self.a, self.b
    if not a then return end
    local ux, uy = b.ux, b.uy
    local ex, ey, sharp = ux, uy, true
    if last and last.ux * ux + last.uy * uy > -0.2 then ex, ey, sharp = ux + last.ux, uy + last.uy, false end
    local c, m, s, R = self.clip, self.m, self.stride, self.R
    if self:near(a.x, a.y, b.x, b.y, R) then
        if not self.sx then half(m, s, c[1], c[2], c[3], c[4], a.x, a.y, -ux, -uy, R, self.prof) end
        slab(m, s, c[1], c[2], c[3], c[4], a.x, a.y, b.x, b.y, self.sx or ux, self.sy or uy, ex, ey, R, self.prof)
        if sharp then half(m, s, c[1], c[2], c[3], c[4], b.x, b.y, ux, uy, R, self.prof) end
        self:touch(a.x, a.y, b.x, b.y, R)
    end
    if last then self.sx, self.sy = sharp and last.ux or ex, sharp and last.uy or ey end
end
function pen:vertex(x, y, last)              -- last: the end of the line, never passed over
    local v = self.last
    if v and not last and (x - v[1]) ^ 2 + (y - v[2]) ^ 2 < self.near_by ^ 2 then return end
    self.last = { x, y }
    if not v then
        if self.kind == "Brush" then self.vertices = { { x, y, 0 } } end
        if self.rub then self.b = { x = x, y = y } end
        return
    end
    local ax, ay = v[1], v[2]
    local dx, dy = x - ax, y - ay
    local len = sqrt(dx * dx + dy * dy)
    if len < 1e-3 then self.last = v; return end
    local from = self.s
    self.s = from + len
    self.drew = true
    local c, m, s, kind = self.clip, self.m, self.stride, self.kind
    if kind == "Brush" then
        self.vertices[#self.vertices + 1] = { x, y, self.s }
        if self.live then self:brush() end
        return
    end
    if self.rub then
        local b = { x = x, y = y, ux = dx / len, uy = dy / len }
        if self.a then self:rubbed(b) end
        self.a, self.b = { x = ax, y = ay }, b
        return
    end
    if not self:near(ax, ay, x, y, (self.R or self.r1 * 1.42) + 2) then self.ends = { ax, ay, x, y, from }; return end
    if self.prof then
        soft(m, s, c[1], c[2], c[3], c[4], ax, ay, x, y, self.R, self.prof); return self:touch(ax, ay, x, y, self.R)
    elseif kind == "Flat" or kind == "Solid" or kind == "Dry" then
        ribbon(m, s, c[1], c[2], c[3], c[4], ax, ay, x, y, self.r1, from == 0 and not self.closed and self.r1 or 0, 0, self.streaks, from, 1 / self.z)
        self.ends = { ax, ay, x, y, from }
        return self:touch(ax, ay, x, y, self.r1 * 1.42)
    elseif kind == "Calligraphy" then
        nib(m, s, c[1], c[2], c[3], c[4], ax, ay, x, y, self.nx, self.ny, max(0.5, self.r * 0.92), max(0.4, self.r * 0.09))
    elseif kind == "Dashes" then            -- on for two widths, then off for 2.6: with the round ends the gap is a little longer than the width
        local on, all = 4 * self.r1, 9.2 * self.r1
        local at = from
        while at < self.s - 1e-6 do
            local phase = at % all
            local to = min(self.s, at + (phase < on and on - phase or all - phase) + 1e-6)
            if phase < on then
                local p, q = (at - from) / len, (to - from) / len
                capsule(m, s, c[1], c[2], c[3], c[4], ax + p * dx, ay + p * dy, self.r1, self.thin, ax + q * dx, ay + q * dy, self.r1, self.thin)
            end
            at = to
        end
    else capsule(m, s, c[1], c[2], c[3], c[4], ax, ay, self.r1, self.thin, x, y, self.r1, self.thin) end
    self:touch(ax, ay, x, y, self.r1)
end
function pen:along(x, y, last)                    -- straight from the last vertex, in steps
    local v = self.last
    if not v then return self:vertex(x, y) end
    local dx, dy = x - v[1], y - v[2]
    local n = math.ceil(sqrt(dx * dx + dy * dy) / self.step)
    for i = 1, n do self:vertex(v[1] + dx * i / n, v[2] + dy * i / n, last and i == n) end
end
function pen:feed(x, y)                     -- the curve goes through the middles between the places, so it has no corners
    local p, q = self.p, self.q
    self.p, self.q = q, { x, y }
    if not q then return self:vertex(x, y) end
    local mx, my = (q[1] + x) / 2, (q[2] + y) / 2
    if not p then return self:along(mx, my) end
    local sx, sy = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
    local n = math.ceil((sqrt((q[1] - sx) ^ 2 + (q[2] - sy) ^ 2) + sqrt((mx - q[1]) ^ 2 + (my - q[2]) ^ 2)) / self.step)
    for i = 1, n do
        local t = i / n
        local a, b, c = (1 - t) * (1 - t), 2 * t * (1 - t), t * t
        self:vertex(a * sx + b * q[1] + c * mx, a * sy + b * q[2] + c * my)
    end
end
function pen:dot(x, y)                      -- a touch that did not move
    local c, m, s, kind = self.clip, self.m, self.stride, self.kind
    local reach = self.R or self.r1 * 1.42
    if not self:near(x, y, x, y, reach + 2) then return end
    if self.prof then half(m, s, c[1], c[2], c[3], c[4], x, y, 0, 0, self.R, self.prof)
    elseif kind == "Flat" or kind == "Solid" or kind == "Dry" then ribbon(m, s, c[1], c[2], c[3], c[4], x, y, x + 0.01, y, self.r1, self.r1, self.r1, self.streaks, 0, 1 / self.z)
    elseif kind == "Calligraphy" then nib(m, s, c[1], c[2], c[3], c[4], x, y, x, y, self.nx, self.ny, max(0.5, self.r * 0.92), max(0.4, self.r * 0.09))
    else
        local r = kind == "Brush" and max(0.5, self.r * 0.6) or self.r1
        capsule(m, s, c[1], c[2], c[3], c[4], x, y, r, self.thin, x, y, r, self.thin)
    end
    self:touch(x, y, x, y, reach)
end
function pen:stop()                         -- the finger lifted, or left the sheet
    local q, p = self.q, self.p
    if q then self:along(q[1], q[2], true) end
    if self.last and not self.drew then self:dot(self.last[1], self.last[2])
    elseif self.kind == "Brush" and self.vertices then self:brush()
    elseif self.rub and self.a then self:rubbed(nil)
    elseif self.ends and not self.closed then
        local e, c = self.ends, self.clip
        if self.kind == "Flat" or self.kind == "Solid" or self.kind == "Dry" then
            ribbon(self.m, self.stride, c[1], c[2], c[3], c[4], e[1], e[2], e[3], e[4], self.r1, 0, self.r1, self.streaks, e[5], 1 / self.z)
            self:touch(e[1], e[2], e[3], e[4], self.r1 * 1.42)
        end
    end
    self.p, self.q, self.last, self.a, self.b, self.sx, self.sy, self.ends, self.vertices, self.done, self.drew = nil
    self.s = 0
end

-- A whole op ------------------------------------------------------------------------------------------------------------------------------------------------
local function finish(op, layer, from, to, box)         -- the mask of this op, in this box, onto the picture. Returns what changed
    if not box then return nil end
    local t, size, gain, how, tx, ty = nil, 0, 1, 0, 0, 0
    local p, z = PATTERN[op.style], layer.z
    if op.tool == "shade" and p then
        local d = op.density or 2
        t, size = tile(p.kind, p.size and p.size[d] or N, z)
        if p.gain then gain = p.gain
        else                                -- so that the edge of a dot or a line is one pixel wide: how fast the tile's values change there
            local slope = p.kind == "dots" and 2 * math.sqrt(math.pi * p.level[d] / (p.size[d] ^ 2 / 2)) or 2.83 / p.size[d] * (p.kind == "crossed" and 1.6 or 1)
            gain = z / slope
        end
    elseif op.style == "Pencil" then t, size = tile("grain", N, z); gain, how = 4, 1
    elseif op.style == "Soft edge" then t, size = tile("grain", N, z); how = 2 end
    if t then
        tx = floor((box[1] + layer.ox) % size); ty = floor((box[2] + layer.oy) % size)
    end
    local v, dark = op.v, op.tool == "marker" and op.style ~= "Solid"
    if op.tool == "spot" then v = 255 end
    local is = not dark and (op.tool ~= "pen" or op.shape and op.shape.filled) or false
    if from.area or to.area or is and v < 255 then engine.areas(from); engine.areas(to) end
    local a, b, c, d = blend(from.data, to.data, mask(layer), layer.stride, box[1], box[2], box[3], box[4], v, dark, floor((op.opacity or 100) * 2.56 + 0.5), t, size, tx, ty, gain, how,
        from.area, from.tint, to.area, to.tint, is)
    return a and { a, b, c, d } or nil
end

local function place(layer, map, cx, cy)    -- from the sheet to this copy of the stroke in the layer
    local z, ox, oy = layer.z, layer.ox, layer.oy
    if not map or map[1] == 1 and map[4] == 1 then return function(x, y) return x * z - ox, y * z - oy end end
    return function(x, y)
        x, y = x - cx, y - cy
        return (map[1] * x + map[2] * y + cx) * z - ox, (map[3] * x + map[4] * y + cy) * z - oy
    end
end
engine.shapes = require("shapes")
local cuts, cover = ffi.new("double[4096]"), ffi.new("double[8200]")
local function draw_shape(op, p, at)
    local s = op.shape
    for _, line in ipairs(engine.shapes.lines(s)) do
        p.closed = line.closed
        if line.closed and s.filled then
            local n = #line / 2
            local xs, ys = ffi.new("double[?]", n), ffi.new("double[?]", n)
            local b = { 1e9, 1e9, -1e9, -1e9 }
            for i = 0, n - 1 do
                xs[i], ys[i] = at(line[2 * i + 1], line[2 * i + 2])
                b = { min(b[1], xs[i]), min(b[2], ys[i]), max(b[3], xs[i]), max(b[4], ys[i]) }
            end
            b = common(p.clip, { floor(b[1]), floor(b[2]), floor(b[3]) + 1, floor(b[4]) + 1 })
            if b then
                inside(p.m, p.stride, b[1], b[2], b[3], b[4], xs, ys, n, p.prof and p.prof[0] or 255, cuts, cover, b[3])
                p.box = union(p.box, b)
            end
        end
        for i = 1, #line, 2 do p:along(at(line[i], line[i + 1])) end
        if line.closed then p:along(at(line[1], line[2])) end
        p:stop()
    end
end
function engine.reach(op)                   -- how far from its middle a stroke goes, on the sheet
    local r = op.w / 2
    if op.tool == "shade" and op.style ~= "Smooth" then r = r * (1 + 2 * (op.spread or 0) / 100) end
    return r * 1.42 + 2
end
function engine.bounds(op, size)            -- the part of the sheet it can touch, over all its copies. size: { w, h } of the sheet
    if op.bounds then return op.bounds end
    if op.tool == "fill" then op.bounds = op.area.box; return op.bounds end
    local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
    local function take(x, y) x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y) end
    if op.shape then for _, line in ipairs(engine.shapes.lines(op.shape)) do for i = 1, #line, 2 do take(line[i], line[i + 1]) end end
    else for i = 0, op.n - 1 do if op.pts[2 * i] ~= BREAK then take(op.pts[2 * i] / UNIT, op.pts[2 * i + 1] / UNIT) end end end
    if x0 > x1 then return { 0, 0, 0, 0 } end
    local cx, cy, b = size.w / 2, size.h / 2, nil
    for _, map in ipairs(engine.mirrors(op.mirror or 1)) do
        local at = place({ z = 1, ox = 0, oy = 0 }, map, cx, cy)
        for _, c in ipairs({ { x0, y0 }, { x1, y0 }, { x0, y1 }, { x1, y1 } }) do local x, y = at(c[1], c[2]); b = union(b, { x, y, x, y }) end
    end
    local r = engine.reach(op)
    op.bounds = { floor(b[1] - r), floor(b[2] - r), floor(b[3] + r) + 1, floor(b[4] + r) + 1 }
    return op.bounds
end
function engine.box_in(layer, b)            -- the same part, in a layer
    local z = layer.z
    return common(engine.whole(layer), { floor(b[1] * z - layer.ox) - 1, floor(b[2] * z - layer.oy) - 1, math.ceil(b[3] * z - layer.ox) + 1, math.ceil(b[4] * z - layer.oy) + 1 })
end
local function cropped(op, layer, clip)     -- what is left of this box in a layer for an op that has a clip of its own
    local c, z = op.clip, layer.z
    if not c then return clip end
    return common(clip, { c[1] * z - layer.ox, c[2] * z - layer.oy, c[3] * z - layer.ox, c[4] * z - layer.oy })
end
function engine.part(l, c)                  -- this part of a layer as a layer of its own, in the same memory. c: { x, y, w, h }, or nil for all of it
    if not c then return l end
    return { w = c.w, h = c.h, stride = l.stride, z = 1, ox = 0, oy = 0, data = l.data + c.y * l.stride + c.x, whole = l }          -- whole: so that the memory stays
end
-- Draws an op into a layer, only inside clip. size: of the sheet. Returns what changed
engine.draw = fast(function(op, layer, size, clip)
    clip = common(engine.box_in(layer, engine.bounds(op, size)), clip or engine.whole(layer))
    clip = cropped(op, layer, clip)
    if not clip then return nil end
    if op.tool == "fill" then return require("fill").draw(op, layer, clip) end
    local box
    for _, map in ipairs(engine.mirrors(op.mirror or 1)) do
        local p = new_pen(op, layer, clip, map)
        local at = place(layer, map, size.w / 2, size.h / 2)
        if op.shape then draw_shape(op, p, at)
        else
            for i = 0, op.n - 1 do
                if op.pts[2 * i] == BREAK then p:stop() else p:feed(at(op.pts[2 * i] / UNIT, op.pts[2 * i + 1] / UNIT)) end
            end
            p:stop()
        end
        box = union(box, p.box)
    end
    local changed = finish(op, layer, layer, layer, box)
    if box then clear_mask(layer, box) end
    return changed
end)
-- The same while the finger draws. before: a layer with the picture as it was. The caller brings it up to date afterwards.
-- live.add(x, y), live.away() and live.lift() return a list of the boxes that changed, one for each copy. lift also returns the box around all of it
function engine.live(op, layer, before, size)
    local live, copies, all = {}, {}, nil
    local clip = cropped(op, layer, engine.whole(layer)) or { 0, 0, 0, 0 }
    for n, map in ipairs(engine.mirrors(op.mirror or 1)) do
        copies[n] = { pen = new_pen(op, layer, clip, map, true), at = place(layer, map, size.w / 2, size.h / 2) }
    end
    local function show()
        local out = {}
        for _, c in ipairs(copies) do
            local box = c.pen.box
            c.pen.box = nil
            all = union(all, box)
            out[#out + 1] = finish(op, layer, before, layer, box)
        end
        return out
    end
    function live.add(x, y) for _, c in ipairs(copies) do c.pen:feed(c.at(x, y)) end; return show() end
    function live.away() for _, c in ipairs(copies) do c.pen:stop() end; return show() end
    function live.lift()
        local out = live.away()
        if all then clear_mask(layer, all) end
        return out, all
    end
    return live
end

-- Is this place on the stroke? near: how far beside it still counts. For the eraser Whole line
local function distance2(x, y, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local l = dx * dx + dy * dy
    local t = l > 0 and max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / l)) or 0
    return (ax + t * dx - x) ^ 2 + (ay + t * dy - y) ^ 2
end
function engine.hit(op, size, x, y, near)
    local b = engine.bounds(op, size)
    if x < b[1] - near or y < b[2] - near or x > b[3] + near or y > b[4] + near then return false end
    if op.clip and (x < op.clip[1] or y < op.clip[2] or x >= op.clip[3] or y >= op.clip[4]) then return false end
    if op.tool == "fill" then return require("fill").has(op.area, floor(x), floor(y)) end
    local r2, cx, cy = (op.w / 2 + near) ^ 2, size.w / 2, size.h / 2
    for _, m in ipairs(engine.mirrors(op.mirror or 1)) do
        local dx, dy = x - cx, y - cy       -- the place is taken back to the first copy: these maps are turned back by swapping two numbers
        local px, py = m[1] * dx + m[3] * dy + cx, m[2] * dx + m[4] * dy + cy
        if op.shape then
            for _, line in ipairs(engine.shapes.lines(op.shape)) do
                local n, odd = #line / 2, false
                for i = 1, line.closed and n or n - 1 do
                    local j = i % n + 1
                    local ax, ay, bx, by = line[2 * i - 1], line[2 * i], line[2 * j - 1], line[2 * j]
                    if distance2(px, py, ax, ay, bx, by) <= r2 then return true end
                    if (ay > py) ~= (by > py) and px < ax + (py - ay) / (by - ay) * (bx - ax) then odd = not odd end
                end
                if odd and op.shape.filled then return true end
            end
        else
            local ax, ay
            for i = 0, op.n - 1 do
                if op.pts[2 * i] == BREAK then ax = nil
                else
                    local bx, by = op.pts[2 * i] / UNIT, op.pts[2 * i + 1] / UNIT
                    if distance2(px, py, ax or bx, ay or by, bx, by) <= r2 then return true end
                    ax, ay = bx, by
                end
            end
        end
    end
    return false
end

-- Small pictures and what lies below the sheet -----------------------------------------------------------------------------------------------------------------
engine.shrink = fast(function(from, w, h)     -- each pixel is the middle of those it stands for
    local to = engine.layer(w, h)
    local kx, ky = from.w / w, from.h / h
    for y = 0, h - 1 do
        local y0, y1 = floor(y * ky), max(floor(y * ky) + 1, floor((y + 1) * ky))
        for x = 0, w - 1 do
            local x0, x1, s = floor(x * kx), max(floor(x * kx) + 1, floor((x + 1) * kx)), 0
            for v = y0, y1 - 1 do for u = x0, x1 - 1 do s = s + from.data[v * from.stride + u] end end
            to.data[y * to.stride + x] = floor(s / ((y1 - y0) * (x1 - x0)) + 0.5)
        end
    end
    return to
end)
engine.preview = fast(function(from, to, areas)          -- the sheet at another zoom, quickly: from the picture at 100 %, until the strokes are drawn sharp
    local z, a, b = to.z, from.data, to.data
    for y = 0, to.h - 1 do
        local v = floor((y + to.oy) / z)
        for x = 0, to.w - 1 do
            local u = floor((x + to.ox) / z)
            b[y * to.stride + x] = (u >= 0 and v >= 0 and u < from.w and v < from.h) and a[v * from.stride + u] or 255
        end
    end
    if not areas or not from.area and not to.area then return end          -- areas: something will be drawn on it
    engine.areas(from); engine.areas(to)
    for _, e in ipairs(EXTRA) do
        a, b = from[e], to[e]
        for y = 0, to.h - 1 do
            local v = floor((y + to.oy) / z)
            for x = 0, to.w - 1 do
                local u = floor((x + to.ox) / z)
                b[y * to.stride + x] = (u >= 0 and v >= 0 and u < from.w and v < from.h) and a[v * from.stride + u] or 255
            end
        end
    end
end)
engine.lay = fast(function(ink, under, to, stride, box)          -- the drawing over what lies below: as two sheets of glass
    for y = box[2], box[4] - 1 do
        local a, b, c = ink.data + y * ink.stride, under.data + y * under.stride, to + (y - box[2]) * stride - box[1]
        for x = box[1], box[3] - 1 do c[x] = bit.rshift(a[x] * b[x] * 257 + 32768, 16) end
    end
end)
engine.paper = fast(function(layer, kind)     -- kind: dots, lines or grid. Every 48 pixels of the sheet
    local z, ox, oy, GAP, GREY = layer.z, layer.ox, layer.oy, 48, 187
    local thick = z > 1 and z or 1.6
    for y = 0, layer.h - 1 do
        local dy = abs((y + 0.5 + oy) / z % GAP - GAP / 2) * z
        for x = 0, layer.w - 1 do
            local dx = abs((x + 0.5 + ox) / z % GAP - GAP / 2) * z
            local c = 0
            if kind == "dots" then c = 2.2 * z + 0.5 - sqrt(dx * dx + dy * dy)
            else
                c = thick / 2 + 0.5 - dy
                if kind == "grid" then c = max(c, thick / 2 + 0.5 - dx) end
            end
            if c > 0 then
                local at = y * layer.stride + x
                layer.data[at] = layer.data[at] * (1 - min(1, c) * (255 - GREY) / 255)
            end
        end
    end
end)
engine.trace = fast(function(layer, photo, pw, ph, left, top)         -- photo: bytes, at its place on the sheet. Faint, so that a grey line on it can be seen
    local z = layer.z
    for y = 0, layer.h - 1 do
        local v = (y + 0.5 + layer.oy) / z - top
        if v >= 0 and v < ph then
            for x = 0, layer.w - 1 do
                local u = (x + 0.5 + layer.ox) / z - left
                if u >= 0 and u < pw then
                    local at = y * layer.stride + x
                    layer.data[at] = layer.data[at] * (255 - (255 - photo[floor(v) * pw + floor(u)]) * 0.35) / 255
                end
            end
        end
    end
end)
return engine
