-- The frame of Crop, for Draw and the Gallery: its arithmetic, the finger on it, and how it looks. Each app puts its own buttons around it.
--   frame.new(w, h, k, now)      the frame itself, in pixels of the picture. No window here, so it can be tested by itself
--   frame.fit(w, h, room, margin)          where the whole picture stands on the page
--   frame.view(ui, win, o)       the part of the page with the picture and the frame on it
local ffi = require("ffi")
local floor, ceil, min, max, abs = math.floor, math.ceil, math.min, math.max, math.abs
local frame = {}
local SMALLEST, TOUCH = 136, 68             -- on the glass, of a screen 1072 wide: the smallest side, so that two corners and the inside have room for a finger each; and a touch area
local function round(v) return floor(v + 0.5) end
local function within(v, low, high) return max(low, min(high, v)) end

-- The frame: x, y, w, h. ratio: width by height, or nil when free -----------------------------------------------------------------------------------------
local rules = {}
rules.__index = rules
function frame.new(w, h, kx, ky, scale, now)          -- kx, ky: pixels of the glass to one of the picture. scale: of the screen, 1 for 1072. now: a frame to start with
    local c = setmetatable({ W = w, H = h, kx = kx, ky = ky, touch = TOUCH * scale, x = 0, y = 0, w = w, h = h }, rules)
    c.least_w, c.least_h = within(ceil(SMALLEST * scale / kx), 1, w), within(ceil(SMALLEST * scale / ky), 1, h)
    if now then c.x, c.y, c.w, c.h = now.x, now.y, now.w, now.h end
    c.own = { c.x, c.y, c.w, c.h }          -- as the finger left it. Another shape starts from there, so going through the shapes does not make it smaller and smaller
    return c
end
function rules:whole() return self.x == 0 and self.y == 0 and self.w == self.W and self.h == self.H end
function rules:reset() self.x, self.y, self.w, self.h, self.ratio = 0, 0, self.W, self.H, nil; self.own = { 0, 0, self.W, self.H } end
local function limits(self, room_w, room_h)           -- the smallest and the largest width in this shape
    local r = self.ratio
    local high = min(room_w, room_h * r)
    return min(high, max(self.least_w, self.least_h * r)), high
end
local function size(self, w, room_w, room_h) return within(round(w), 1, floor(room_w)), within(round(w / self.ratio), 1, floor(room_h)) end
function rules:shape(ratio)                 -- the largest one of this shape inside the frame as it was
    self.ratio = ratio
    if not ratio then return end
    local x, y, w, h = unpack(self.own)
    local low, high = limits(self, self.W, self.H)
    local nw, nh = size(self, within(min(w, h * ratio), low, high), self.W, self.H)
    self.x, self.y, self.w, self.h = within(round(x + (w - nw) / 2), 0, self.W - nw), within(round(y + (h - nh) / 2), 0, self.H - nh), nw, nh
end
-- What a finger at gx, gy takes hold of; the place is on the glass, from the picture's corner. Two numbers: -1 left or top, 1 right or bottom, 0 neither. Nothing when it is beside the frame
function rules:part(gx, gy)
    local x0, y0, x1, y1 = self.x * self.kx, self.y * self.ky, (self.x + self.w) * self.kx, (self.y + self.h) * self.ky
    local function side(v, a, b)            -- the areas reach inward as far as there is room, and outward for the rest
        local inward = min(self.touch / 2, (b - a) / 3)
        local outward = self.touch - inward
        if v >= a - outward and v <= a + inward then return -1 elseif v >= b - inward and v <= b + outward then return 1 end
        return v > a and v < b and 0 or nil
    end
    local sx, sy = side(gx, x0, x1), side(gy, y0, y1)
    if sx and sy then return sx, sy end
end
-- The finger took hold there: returns to(gx, gy), which puts the frame where it belongs now; or nil
function rules:take(gx, gy)
    local sx, sy = self:part(gx, gy)
    if not sx then return nil end
    local x0, y0, x1, y1 = self.x, self.y, self.x + self.w, self.y + self.h
    local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    return function(nx, ny)
        local dx, dy = (nx - gx) / self.kx, (ny - gy) / self.ky
        if sx == 0 and sy == 0 then
            self.x, self.y = within(round(x0 + dx), 0, self.W - self.w), within(round(y0 + dy), 0, self.H - self.h)
        elseif not self.ratio then
            local a, b, c, d = x0, y0, x1, y1
            if sx < 0 then a = within(round(x0 + dx), 0, max(0, x1 - self.least_w)) elseif sx > 0 then c = within(round(x1 + dx), min(self.W, x0 + self.least_w), self.W) end
            if sy < 0 then b = within(round(y0 + dy), 0, max(0, y1 - self.least_h)) elseif sy > 0 then d = within(round(y1 + dy), min(self.H, y0 + self.least_h), self.H) end
            self.x, self.y, self.w, self.h = a, b, c - a, d - b
        else                                -- a corner keeps the one across, an edge keeps the middle of the other direction
            local r = self.ratio
            local room_w = sx < 0 and x1 or sx > 0 and self.W - x0 or 2 * min(cx, self.W - cx)
            local room_h = sy < 0 and y1 or sy > 0 and self.H - y0 or 2 * min(cy, self.H - cy)
            local w, h = x1 - x0 + sx * dx, y1 - y0 + sy * dy
            local low, high = limits(self, room_w, room_h)
            w, h = size(self, within(sx == 0 and h * r or sy == 0 and w or (w + h * r) / 2, low, high), room_w, room_h)
            self.x = sx < 0 and x1 - w or sx > 0 and x0 or within(round(cx - w / 2), 0, self.W - w)
            self.y = sy < 0 and y1 - h or sy > 0 and y0 or within(round(cy - h / 2), 0, self.H - h)
            self.w, self.h = w, h
        end
        self.own = { self.x, self.y, self.w, self.h }
    end
end

-- On the page -----------------------------------------------------------------------------------------------------------------------------------------------------
function frame.fit(w, h, room, margin)      -- room: { x, y, w, h }. Returns the place and the size. A small picture is shown larger
    local k = min((room.w - 2 * margin) / w, (room.h - 2 * margin) / h)
    local sw, sh = max(1, round(w * k)), max(1, round(h * k))
    return { x = room.x + floor((room.w - sw) / 2), y = room.y + floor((room.h - sh) / 2), w = sw, h = sh }
end
-- ui.lua has the compiler off, because GTK calls back into Lua. This loop only touches memory.
local function fast(fn) return function(...) jit.on(); local a, b = fn(...); jit.off(); return a, b end end
local COVER, GREY = 0.62, 0x77              -- outside the frame: this grey over the picture
local pictures = fast(function(data, stride, w, h, sw, sh)        -- as it is shown: bright and covered
    local line = ceil(sw / 4) * 4
    local bright, dim = ffi.new("uint8_t[?]", line * sh), ffi.new("uint8_t[?]", line * sh)
    for y = 0, sh - 1 do
        local from, to = floor(y * h / sh) * stride, y * line
        for x = 0, sw - 1 do
            local v = data[from + floor(x * w / sw)] + 0
            bright[to + x] = v; dim[to + x] = floor(v * (1 - COVER) + GREY * COVER + 0.5)
        end
    end
    return bright, dim
end)
local LONGEST, THICKEST = 4096, 64
local solid = {}
local function grey(v) if not solid[v] then solid[v] = ffi.new("uint8_t[?]", LONGEST * THICKEST); ffi.fill(solid[v], LONGEST * THICKEST, v) end; return solid[v] end
local function bar(p, v, x, y, w, h)        -- a box in one grey. As a picture, so that it looks the same in dark mode
    if w <= 0 or h <= 0 then return end
    p:grey(grey(v), w > h and LONGEST or THICKEST, 0, 0, x, y, w, h)
end
-- o: w, h (the picture's real size); data, stride, dw, dh (the picture as grey bytes, in any size); at (from frame.fit); now (a frame to start with, or nil); around (the role of what lies
-- beside the picture); changed() after the finger has lifted
function frame.view(ui, win, o)
    local px, at = ui.px, o.at
    local v = {}
    local c = frame.new(o.w, o.h, at.w / o.w, at.h / o.h, ui.scale, o.now)
    local stride = ceil(at.w / 4) * 4
    local bright, dim = pictures(o.data, o.stride, o.dw, o.dh, at.w, at.h)
    local line, rim, long, thick = px(3), px(2), px(44), px(10)
    local out = ceil(thick / 2) + rim       -- how far all of it reaches beyond the frame's edge
    local function place()                  -- the frame on the page
        local x0, y0 = at.x + round(c.x * c.kx), at.y + round(c.y * c.ky)
        return { x0, y0, max(x0 + 1, at.x + round((c.x + c.w) * c.kx)), max(y0 + 1, at.y + round((c.y + c.h) * c.ky)) }
    end
    local drawn = place()
    v.frame = c
    local function handles(f)               -- their boxes
        local x0, y0, x1, y1 = unpack(f)
        local lw, lh, t = min(long, floor((x1 - x0) / 3)), min(long, floor((y1 - y0) / 3)), floor(thick / 2)
        local mx, my = floor((x0 + x1) / 2), floor((y0 + y1) / 2)
        local list = {}
        for _, y in ipairs({ y0, y1 }) do
            list[#list + 1] = { x0 - t, y - t, lw + t, thick }; list[#list + 1] = { x1 - lw, y - t, lw - t + thick, thick }
            list[#list + 1] = { mx - floor(lw / 2), y - t, lw, thick }
        end
        for _, x in ipairs({ x0, x1 }) do
            list[#list + 1] = { x - t, y0 - t, thick, lh + t }; list[#list + 1] = { x - t, y1 - lh, thick, lh - t + thick }
            list[#list + 1] = { x - t, my - floor(lh / 2), thick, lh }
        end
        return list
    end
    function v.paint(p, i)
        p:box(i.x, i.y, i.w, i.h, { fill = o.around })
        local f = drawn
        local x0, y0, x1, y1 = unpack(f)
        p:grey(dim, stride, 0, 0, at.x, at.y, at.w, at.h)
        p:grey(bright, stride, x0 - at.x, y0 - at.y, x0, y0, min(x1, at.x + at.w) - x0, min(y1, at.y + at.h) - y0)
        local a, list = floor(line / 2), handles(f)
        for pass = 1, 2 do                  -- all of the rim first, so that no white lies over the black
            local r, ink = pass == 1 and rim or 0, pass == 1 and 255 or 0
            for _, y in ipairs({ y0, y1 }) do bar(p, ink, x0 - a - r, y - a - r, x1 - x0 + line + 2 * r, line + 2 * r) end
            for _, x in ipairs({ x0, x1 }) do bar(p, ink, x - a - r, y0 - a - r, line + 2 * r, y1 - y0 + line + 2 * r) end
            for _, b in ipairs(list) do bar(p, ink, b[1] - r, b[2] - r, b[3] + 2 * r, b[4] + 2 * r) end
        end
    end
    function v.show()                       -- draws what has changed: where an edge was and is, and its handles
        local a, b = drawn, place()
        drawn = b
        local moved = {}
        for n = 1, 4 do moved[n] = a[n] ~= b[n] end
        local left, top, right, bottom = min(a[1], b[1]) - out, min(a[2], b[2]) - out, max(a[3], b[3]) + out, max(a[4], b[4]) + out
        local function again(x0, y0, x1, y1) win:redraw(x0, y0, x1 - x0, y1 - y0); win:out() end          -- each by itself: together they would count as one large area around them
        for n, side in ipairs({ { a[1], b[1] }, { a[2], b[2] }, { a[3], b[3] }, { a[4], b[4] } }) do
            local low, high = min(side[1], side[2]) - out, max(side[1], side[2]) + out
            if moved[n] then
                if n % 2 == 1 then again(low, top, high, bottom) else again(left, low, right, high) end
            end
        end
        local before, now = handles(a), handles(b)
        for n, h in ipairs(before) do       -- of the other edges: where each one was and is
            local g = now[n]
            if h[1] ~= g[1] or h[2] ~= g[2] or h[3] ~= g[3] or h[4] ~= g[4] then
                again(min(h[1], g[1]) - rim, min(h[2], g[2]) - rim, max(h[1] + h[3], g[1] + g[3]) + rim, max(h[2] + h[4], g[2] + g[4]) + rim)
            end
        end
    end
    local OFTEN, last, waiting = 0.06, 0, false          -- seconds: not more often than the glass can show
    local function soon()
        local left = OFTEN - (ui.now() - last)
        if left <= 0 then last = ui.now(); return v.show() end
        if waiting then return end
        waiting = true
        ui.after(max(1, ceil(left * 1000)), function() waiting = false; if not v.gone and not ui.ended then last = ui.now(); v.show() end end)
    end
    function v.grab(x, y)
        local to = c:take(x - at.x, y - at.y)
        if not to then return { move = function() end, lift = function() end } end
        return { move = function(nx, ny) if not v.gone then to(nx - at.x, ny - at.y); soon() end end,
            lift = function(nx, ny) if v.gone then return end; if nx then to(nx - at.x, ny - at.y) end; v.show(); if o.changed then o.changed() end end }
    end
    return v
end
return frame
