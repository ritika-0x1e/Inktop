-- A drawing: what was drawn, in order, and its file. No window and no picture here.
-- The file only grows while somebody draws, so whatever happens, what was written stays. Each line is
--   <number> <what> ... .        The numbers go up. A line without its dot at the end was cut off, and is written again, so it is left out
--   a: something was drawn, see text_of      d <number>: that one was taken away by Whole line      c: Clear      u, r: Undo, Redo      m <name> <value>: something about the drawing
--   k <x> <y> <w> <h>: Crop, the part of the sheet that shows from then on, in pixels of the sheet; without numbers: all of it again
-- When a drawing is opened that has more in its file than what shows, the file is made anew.
local ffi = require("ffi")
local engine, fill = require("engine"), require("fill")
local kindle, places, fs = require("kindle"), require("places"), require("fs")
local doc = {}
doc.__index = doc
local BREAK = engine.BREAK
local FIRST = "inktop-draw 1 "

function doc.new(size, id)
    return setmetatable({ id = id or doc.new_id(), size = size, about = { paper = "plain", mirror = "1" }, ops = {}, steps = {}, undone = {}, number = 0, waiting = { FIRST .. size.w .. " " .. size.h .. " .\n" }, loose = true }, doc)
end
function doc:resize(size)                   -- a new sheet follows the page's size until the first stroke: fixed is set while one is drawn. Returns true when it has changed
    if not self.loose or self.fixed or self.steps[1] or self.undone[1] or size.w < 1 or size.h < 1 or self.size.w == size.w and self.size.h == size.h then return false end
    local before = self.size
    self.size = size
    local first = FIRST .. size.w .. " " .. size.h .. " .\n"
    if (self.waiting[1] or ""):find(FIRST, 1, true) == 1 then self.waiting[1] = first
    elseif places.drawing("write", self:file(), self:whole()) then self.waiting = {}          -- its paper is in the file already
    else self.size = before; return false end
    return true
end
function doc.new_id()                       -- the time, and one second more as long as there is such a drawing
    local t = os.time()
    while true do
        local id = os.date("%Y-%m-%d %H.%M.%S", t)
        if not fs.look(places.DRAWINGS .. "/" .. id .. ".draw") then return id end
        t = t + 1
    end
end

-- To text and back ----------------------------------------------------------------------------------------------------------------------------
local NAMES = { "tool", "style", "v", "opacity", "w", "density", "spread", "mirror" }
local NUMBER = { v = true, opacity = true, w = true, density = true, spread = true, mirror = true }
local function text_of(op)
    local out = {}
    for _, name in ipairs(NAMES) do if op[name] ~= nil then out[#out + 1] = name .. "=" .. (NUMBER[name] and string.format("%.10g", op[name]) or op[name]:gsub(" ", "_")) end end
    if op.clip then out[#out + 1] = string.format("clip=%d,%d,%d,%d", unpack(op.clip)) end
    if op.shape then
        local s = op.shape
        out[#out + 1] = string.format("shape=%s,%.10g,%.10g,%.10g,%.10g,%d,%d", s.kind:gsub(" ", "_"), s.x0, s.y0, s.x1, s.y1, s.filled and 1 or 0, s.even and 1 or 0)
    elseif op.area then
        out[#out + 1] = "seed=" .. op.seed; out[#out + 1] = "spans=" .. op.area.n; out[#out + 1] = ":"
        local y = 0
        for n = 0, op.area.n - 1 do
            local s = op.area.spans + 3 * n
            out[#out + 1] = (s[0] - y) .. " " .. s[1] .. " " .. (s[2] - s[1]); y = s[0]
        end
    else
        out[#out + 1] = "places=" .. op.n; out[#out + 1] = ":"
        local x, y = 0, 0
        for n = 0, op.n - 1 do              -- how far from the one before
            if op.pts[2 * n] == BREAK then out[#out + 1] = "b 0"
            else out[#out + 1] = (op.pts[2 * n] - x) .. " " .. (op.pts[2 * n + 1] - y); x, y = op.pts[2 * n], op.pts[2 * n + 1] end
        end
    end
    return table.concat(out, " ")
end
local TOOLS = { pen = true, marker = true, shade = true, spot = true, fill = true }
local STYLE = {}
for tool, list in pairs(engine.STYLES) do STYLE[tool] = {}; for _, s in ipairs(list) do STYLE[tool][s] = true end end
local function op_of(text)                  -- nil when something is wrong with it
    local head, rest = text:match("^(.-) : ?(.*)$")
    head, rest = head or text, rest or ""
    local op, f = {}, {}
    for name, value in head:gmatch("(%l+)=(%S+)") do f[name] = value end
    for _, name in ipairs(NAMES) do if f[name] then op[name] = NUMBER[name] and tonumber(f[name]) or f[name]:gsub("_", " ") end end
    if not TOOLS[op.tool] or STYLE[op.tool] and not STYLE[op.tool][op.style] or not op.v or not op.opacity then return nil end
    op.mirror = op.mirror or 1
    if f.clip then                          -- drawn while the sheet was cropped: nothing of it lies outside
        local x0, y0, x1, y1 = f.clip:match("^(%d+),(%d+),(%d+),(%d+)$")
        if not x0 then return nil end
        op.clip = { tonumber(x0), tonumber(y0), tonumber(x1), tonumber(y1) }
    end
    if op.tool ~= "fill" and not (op.w and op.w > 0 and op.w < 1000) then return nil end
    if f.shape then
        local kind, x0, y0, x1, y1, filled, even = f.shape:match("^([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),(%d),(%d)$")
        if not kind or not tonumber(x0) or not tonumber(y0) or not tonumber(x1) or not tonumber(y1) then return nil end
        op.shape = { kind = kind:gsub("_", " "), x0 = tonumber(x0), y0 = tonumber(y0), x1 = tonumber(x1), y1 = tonumber(y1), filled = filled == "1", even = even == "1", w = op.w }
        return op
    end
    if op.tool == "fill" then
        local n, i, y = tonumber(f.spans), 0, 0
        op.seed = tonumber(f.seed)
        if not n or not op.seed or n < 1 then return nil end
        local list, box = ffi.new("int32_t[?]", 3 * n), { 1e9, 1e9, 0, 0 }
        for dy, x, w in rest:gmatch("(%d+) (%d+) (%d+)") do
            if i >= n then return nil end
            y = y + dy
            x, w = tonumber(x), tonumber(w)
            list[3 * i], list[3 * i + 1], list[3 * i + 2] = y, x, x + w
            box = { math.min(box[1], x), math.min(box[2], y), math.max(box[3], x + w), y + 1 }
            i = i + 1
        end
        if i ~= n then return nil end
        op.area = fill.area(n, list, box)
        return op
    end
    local n, i, x, y = tonumber(f.places), 0, 0, 0
    if not n or n < 1 then return nil end
    op.pts, op.n = ffi.new("int32_t[?]", 2 * n), n
    for dx, dy in rest:gmatch("(%S+) (%S+)") do
        if i >= n then return nil end
        if dx == "b" then op.pts[2 * i], op.pts[2 * i + 1] = BREAK, 0
        else
            dx, dy = tonumber(dx), tonumber(dy)
            if not dx or not dy then return nil end
            x, y = x + dx, y + dy
            op.pts[2 * i], op.pts[2 * i + 1] = x, y
        end
        i = i + 1
    end
    return i == n and op or nil
end

-- What happens ----------------------------------------------------------------------------------------------------------------------------------
function doc:line(text)
    self.number = self.number + 1
    self.waiting[#self.waiting + 1] = self.number .. " " .. text .. " .\n"
end
-- A step: { what = "add" or "del", op, at }, { what = "clear", ops } or { what = "crop", from, to }. The page may keep the picture as it was in it: patch
local function step(self, s) self.steps[#self.steps + 1] = s; self.undone = {}; return s end
function doc:add(op)
    self.ops[#self.ops + 1] = op
    self:line("a " .. text_of(op)); op.number = self.number
    return step(self, { what = "add", op = op })
end
local function take(self, op) for n = #self.ops, 1, -1 do if self.ops[n] == op then table.remove(self.ops, n); return n end end end
function doc:erase(op) self:line("d " .. op.number); return step(self, { what = "del", op = op, at = take(self, op) }) end
function doc:clear() self:line("c"); local s = step(self, { what = "clear", ops = self.ops }); self.ops = {}; return s end
local function crop_of(size, x, y, w, h)    -- nil for the whole sheet; false when it is none
    if x == 0 and y == 0 and w == size.w and h == size.h then return nil end
    return x >= 0 and y >= 0 and w >= 1 and h >= 1 and x + w <= size.w and y + h <= size.h and { x = x, y = y, w = w, h = h }
end
function doc:cut(c)                         -- Crop. c: { x, y, w, h }. Returns nil when that changes nothing
    local to, now = crop_of(self.size, c.x, c.y, c.w, c.h), self.crop
    if to == false or not to and not now or to and now and to.x == now.x and to.y == now.y and to.w == now.w and to.h == now.h then return nil end
    self.crop = to
    self:line(to and string.format("k %d %d %d %d", to.x, to.y, to.w, to.h) or "k")
    return step(self, { what = "crop", from = now, to = to })
end
local function back(self)
    local s = table.remove(self.steps)
    if not s then return nil end
    self.undone[#self.undone + 1] = s
    if s.what == "add" then take(self, s.op) elseif s.what == "del" then table.insert(self.ops, s.at, s.op) elseif s.what == "crop" then self.crop = s.from else self.ops = s.ops end
    return s
end
local function again(self)
    local s = table.remove(self.undone)
    if not s then return nil end
    self.steps[#self.steps + 1] = s
    if s.what == "add" then self.ops[#self.ops + 1] = s.op elseif s.what == "del" then take(self, s.op) elseif s.what == "crop" then self.crop = s.to else self.ops = {} end
    return s
end
function doc:undo() local s = back(self); if s then self:line("u") end; return s end
function doc:redo() local s = again(self); if s then self:line("r") end; return s end
function doc:set(name, value)               -- about the drawing: paper, mirror, trace, and its picture. nil takes it out
    if self.about[name] == value then return end
    self.about[name] = value
    self:line("m " .. name .. " " .. (value or ""))
end

-- The file ---------------------------------------------------------------------------------------------------------------------------------------------
function doc:file() return self.id .. ".draw" end
function doc:used() return self.number > 0 end                      -- an empty sheet that nobody touched gets no file
function doc:save()                         -- writes what is waiting. Returns true, or false and why not. What could not be written waits on
    if #self.waiting == 0 or not self:used() then return true end
    local good, why = places.drawing("add", self:file(), table.concat(self.waiting))
    if good then self.waiting = {} end
    return good, why
end
function doc:whole(copy)                    -- the file anew, only with what shows
    local lines, number = { FIRST .. self.size.w .. " " .. self.size.h .. " .\n" }, 0
    local names = {}
    for name in pairs(self.about) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        if not (copy and name:find("^picture")) then number = number + 1; lines[#lines + 1] = number .. " m " .. name .. " " .. self.about[name] .. " .\n" end
    end
    for _, op in ipairs(self.ops) do number = number + 1; lines[#lines + 1] = number .. " a " .. text_of(op) .. " .\n"; if not copy then op.number = number end end
    local c = self.crop
    if c then number = number + 1; lines[#lines + 1] = string.format("%d k %d %d %d %d .\n", number, c.x, c.y, c.w, c.h) end
    if not copy then self.number = number end
    return table.concat(lines)
end
function doc:copy()                         -- the name of a second drawing with all that shows, or nil and why not
    local id = doc.new_id()
    local good, why = places.drawing("write", id .. ".draw", self:whole(true))
    return good and id or nil, why
end
function doc.open(id)                 -- a drawing from its file, or nil
    local text = kindle.read(places.DRAWINGS .. "/" .. id .. ".draw")
    local w, h = (text or ""):match("^" .. FIRST:gsub("%-", "%%-") .. "(%d+) (%d+) %.\n")
    if not w then return nil end
    local d = doc.new({ w = tonumber(w), h = tonumber(h) }, id)
    d.waiting, d.loose = {}, nil
    local by, more = {}, not text:find("\n$")          -- by: number -> op. more: the file has to be made anew
    for line in text:gmatch("[^\n]+") do
        local number, what, rest = line:match("^(%d+) (%l)(.-) %.$")
        number, rest = tonumber(number), rest and rest:gsub("^ ", "")
        if number and number > d.number then
            if what == "a" then
                local op = op_of(rest)
                if op then op.number = number; by[number] = op; d.ops[#d.ops + 1] = op; step(d, { what = "add", op = op }); d.number = number end
            elseif what == "d" then
                local op = by[tonumber(rest)]
                local at = op and take(d, op)
                if at then step(d, { what = "del", op = op, at = at }) end
                d.number, more = number, true
            elseif what == "c" then step(d, { what = "clear", ops = d.ops }); d.ops = {}; d.number, more = number, true
            elseif what == "k" then
                local x, y, cw, ch = rest:match("^(%d+) (%d+) (%d+) (%d+)$")
                local to = false
                if x then to = crop_of(d.size, tonumber(x), tonumber(y), tonumber(cw), tonumber(ch)) elseif rest == "" then to = nil end
                if to ~= false then
                    more = more or d.crop ~= nil or not to          -- a single one can stay as it is
                    step(d, { what = "crop", from = d.crop, to = to }); d.crop, d.number = to, number
                end
            elseif what == "u" then back(d); d.number, more = number, true
            elseif what == "r" then again(d); d.number, more = number, true
            elseif what == "m" then
                local name, value = rest:match("^(%l+) ?(.*)$")
                if name then if d.about[name] ~= nil then more = true end; d.about[name] = value ~= "" and value or nil end
                d.number = number
            end
        elseif not line:find("^inktop%-draw ") then more = true end
    end
    d.about.paper, d.about.mirror = d.about.paper or "plain", d.about.mirror or "1"
    d.steps, d.undone = {}, {}
    if more and not text:find("\n$") then d.waiting[1] = "\n" end          -- the last line was cut off: the next one must not be joined to it
    if more then
        local number, numbers = d.number, {}
        for n, op in ipairs(d.ops) do numbers[n] = op.number end
        if places.drawing("write", d:file(), d:whole()) then d.waiting = {}
        else d.number = number; for n, op in ipairs(d.ops) do op.number = numbers[n] end end
    end
    return d
end
function doc.list()                         -- the drawings on the drive: { id, time }, the one that was changed last first
    local out = {}
    for _, f in ipairs(fs.read_folder(places.DRAWINGS) or {}) do
        local id = f.type == "file" and f.name:match("^(%d%d%d%d%-%d%d%-%d%d %d%d%.%d%d%.%d%d)%.draw$")
        if id then out[#out + 1] = { id = id, time = f.time, size = f.size } end
    end
    table.sort(out, function(a, b) if a.time ~= b.time then return a.time > b.time end; return a.id > b.id end)
    return out
end
return doc
