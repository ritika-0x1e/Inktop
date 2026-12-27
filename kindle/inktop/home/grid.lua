-- The tiles on their grid: six across, as many rows as fit, each app in a cell of its own. Holding a tile moves it. Rules and sizes: docs/home.md.
-- A cell is a number: 1 is the first one of the first row, and the second page goes on counting. In the settings it is a row and a column: 3.1
local grid = {}
grid.__index = grid
local COLUMNS, SIDE, TOP, TILE, GAP = 6, 56, 400, 144, 19.2
local ALONE = 30                                        -- seconds without a touch, then moving ends by itself

function grid.places(width, height)                     -- for a screen of this size: the only place where the sizes are worked out
    local s = width / 1072
    local function at(n) return math.floor(n * s + 0.5) end
    local g = { columns = COLUMNS, tile = at(TILE), pitch = (TILE + GAP) * s }
    local rows = math.floor((height - TOP * s + GAP * s) / g.pitch)
    if height - (TOP + rows * (TILE + GAP) - GAP) * s < 50 * s then rows = rows - 1 end               -- room for the button to the next page
    g.rows = math.max(1, rows)
    g.per_page = g.rows * COLUMNS
    g.bottom = at(TOP + g.rows * (TILE + GAP) - GAP)
    function g.corner(n)                                -- of a cell on its page, on the whole screen
        local i = (n - 1) % g.per_page
        return at(SIDE + i % COLUMNS * (TILE + GAP)), at(TOP + math.floor(i / COLUMNS) * (TILE + GAP))
    end
    function g.cell(x, y)                               -- 1 to per_page, or nil outside. The gaps belong to the cells beside them
        local c, r = math.floor((x - (SIDE - GAP / 2) * s) / g.pitch), math.floor((y - (TOP - GAP / 2) * s) / g.pitch)
        if c < 0 or c >= COLUMNS or r < 0 or r >= g.rows then return nil end
        return r * COLUMNS + c + 1
    end
    return g
end

-- The setting: read:3.1 browser:3.2 ...   Names are encoded, so that any file name is one word.
local function stem(a) return (a.file:gsub("%.app$", "")) end
local function encode(name) return (name:gsub("[^%w._-]", function(c) return string.format("%%%02X", c:byte()) end)) end
local function number(cell)
    local r, c = (cell or ""):match("^(%d%d?%d?)%.(%d)$")
    r, c = tonumber(r), tonumber(c)
    return r and r >= 1 and c >= 1 and c <= COLUMNS and (r - 1) * COLUMNS + c or nil
end
function grid.assign(list, saved, per_page)             -- app file -> cell. No two apps ever share one, whatever the setting says
    local wanted, taken, cells = {}, {}, {}
    for word in (saved or ""):gmatch("%S+") do
        local name, cell = word:match("^(.*):(.-)$")
        if name and wanted[name] == nil then wanted[name] = number(cell) or false end
    end
    local pages = math.max(1, math.ceil(#list / per_page))
    local function take(a, n)
        if n and n <= pages * per_page and not taken[n] then taken[n] = a; cells[a.file] = n end
    end
    for _, a in ipairs(list) do take(a, wanted[encode(stem(a))]) end
    for _, a in ipairs(list) do if wanted[encode(stem(a))] == nil then take(a, number(a.cell)) end end
    local free = 1
    for _, a in ipairs(list) do
        if not cells[a.file] then
            while taken[free] do free = free + 1 end
            take(a, free)
        end
    end
    return cells, taken, pages
end
function grid.text(list, cells)
    local words = {}
    for i, a in ipairs(list) do
        local n = cells[a.file] - 1
        words[i] = encode(stem(a)) .. ":" .. math.floor(n / COLUMNS) + 1 .. "." .. n % COLUMNS + 1
    end
    return table.concat(words, " ")
end

-- h: ui, win, log, now, after, tap(app), save(text) returning true when it is saved, not_saved(), ended()
function grid.new(h)
    return setmetatable({ h = h, page = 1, list = {}, cells = {}, by_cell = {}, pages = 1, taps = {}, holds = {}, items = {}, places = grid.places(h.ui.screen_size()) }, grid)
end
function grid:set(list, saved)
    self.list = list
    self.cells, self.by_cell, self.pages = grid.assign(list, saved, self.places.per_page)
    if self.page > self.pages then self.page = 1 end
end

local function tile(self, item)
    local px = self.h.ui.px
    return function(p, i)
        local a = item.app
        if a then
            p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(16), line = item.thick and px(9) or px(3) })
            p:icon(a.shapes, i.x + math.floor((i.w - px(74)) / 2), i.y + px(20), px(74))
            p:text({ label = a.name, size = 24, bold = true, cut = true, align = "center", x = i.x + px(8), w = i.w - px(16), y = i.y + px(98), h = px(36) })
        elseif not item.over then           -- free: dashes, with white between them where the picture is dark
            p:box(i.x, i.y, i.w, i.h, { border = "page", corner = px(16) })
            p:box(i.x, i.y, i.w, i.h, { border = "border", corner = px(16), dash = px(8) })
        end
        if item.over then                   -- where the finger is
            p:box(i.x, i.y, i.w, i.h, { border = "border", corner = px(16), line = px(10), crisp = true })
            p:box(i.x + px(10), i.y + px(10), i.w - px(20), i.h - px(20), { border = "page", corner = px(8), line = px(4), crisp = true })
        end
    end
end

function grid:put(w, top)                   -- top: where the page starts on the screen
    local ui, g, m = self.h.ui, self.places, self.moving
    local px = ui.px
    self.items, self.top = {}, top
    for c = 1, g.per_page do
        local a = self.by_cell[(self.page - 1) * g.per_page + c]
        if a or m then
            local x, y = g.corner(c)
            local item = { x = x, y = y - top, w = g.tile, h = g.tile, app = a }
            item.paint = tile(self, item)
            if m then
                item.thick = m.picked == c
                item.key = (a and "move " .. a.file or "free cell") .. (item.thick and " picked" or "") .. " " .. c
                item.grab = function() return self:touch(c) end
            else
                self.taps[a.file] = self.taps[a.file] or function() for _, b in ipairs(self.list) do if b.file == a.file then return self.h.tap(b) end end end
                self.holds[a.file] = self.holds[a.file] or function() return self:begin(a.file) end
                item.fn, item.hold, item.hold_ms, item.stay = self.taps[a.file], self.holds[a.file], 600, true
                item.key = a.file .. "|" .. a.name .. "|" .. a.icon
            end
            self.items[c] = item
            w:put(item)
        end
    end
    if m then
        w:put({ x = px(1016 - 150), y = px(346) - top, w = px(150), h = px(50), fn = m.done, key = "Done", paint = function(p, i)
            p:box(i.x, i.y, i.w, i.h, { fill = "text", border = "page", corner = px(14) })
            p:text({ label = "Done", size = 32, bold = true, role = "page", align = "center", x = i.x, y = i.y, w = i.w, h = i.h })
        end })
    elseif self.pages > 1 then
        self.next_page = self.next_page or function() self.page = self.page % self.pages + 1; self.h.win:change() end
        local label = "Page " .. self.page .. " of " .. self.pages .. "  \226\128\186"
        w:put({ x = px(366), y = g.bottom + px(8) - top, w = px(340), h = math.min(px(68), select(2, ui.screen_size()) - g.bottom - px(12)), fn = self.next_page, key = "page " .. self.page, paint = function(p, i)
            p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(18) })
            p:text({ label = label, size = 32, align = "center", x = i.x, y = i.y, w = i.w, h = i.h })
        end })
    end
end
function grid:item_of(a)                    -- the tile as it is on the page now
    for _, i in ipairs(self.h.win.items) do if i.fn and i.fn == self.taps[a.file] then return i end end
end

-- Moving. While a finger drags, only the cells that change are drawn. The tile itself goes to its new cell when the finger lifts.
function grid:begin(file)                   -- a tile was held
    local n = self.cells[file]
    if not n or self.h.blocked() then return end
    local c = (n - 1) % self.places.per_page + 1
    self:start(c)
    return self:touch(c, true)
end
function grid:arrange() if not self.moving and not self.h.blocked() then self:start() end end          -- without a hold, from System
function grid:start(c)                      -- c: the cell that is picked already
    local m = { picked = c, at = self.h.now(), done = function() self:finish("Done") end }
    self.moving = m
    self.h.log("moving tiles")
    self.h.win:change()
    local function look()
        if self.moving ~= m then return end
        local left = ALONE - (self.h.now() - m.at)
        if left <= 0 and not m.finger then return self:finish("nobody touched it") end
        self.h.after(math.max(1, left) * 1000, look)
    end
    self.h.after(ALONE * 1000, look)
end
local function mark(self, c, name, on)
    local i = c and self.items[c]
    if i and (i[name] or false) ~= on then i[name] = on; self.h.win:renew(i) end
end
function grid:touch(c, held)
    local m = self.moving
    m.at, m.from, m.over, m.dragging, m.finger = self.h.now(), c, c, false, true
    m.again = not held and m.picked == c    -- a tap on the picked tile lets go of it
    if not m.picked and self.items[c].app then m.picked = c; mark(self, c, "thick", true) end
    return { move = function(x, y) if self.moving == m then self:drag(x, y) end end, lift = function(x, y) if self.moving == m then self:lift(x, y) end end }
end
function grid:drag(x, y)
    local m = self.moving
    local c = self.places.cell(x, y + self.top)
    m.at = self.h.now()
    if c == m.over then return end
    if not m.dragging then
        if not self.items[m.from].app then return end                       -- an empty cell cannot be dragged
        m.dragging = true
        if m.picked ~= m.from then mark(self, m.picked, "thick", false); m.picked = m.from; mark(self, m.picked, "thick", true) end
    end
    if m.over ~= m.picked then mark(self, m.over, "over", false) end
    m.over = c
    if c ~= m.picked then mark(self, c, "over", true) end
end
function grid:lift(x, y)
    local m = self.moving
    self:drag(x, y)
    m.finger, m.at = false, self.h.now()
    local c, picked = m.over, m.picked
    local function let_go() m.picked = nil; mark(self, picked, "thick", false) end
    if m.dragging then
        m.dragging = false
        if c and c ~= picked then return self:drop(picked, c) end
        let_go()                            -- outside the grid, or back where it was
    elseif picked and m.from ~= picked then self:drop(picked, m.from)
    elseif m.again then let_go() end
end
function grid:drop(from, to)                -- what is in the other cell comes here
    local m, start = self.moving, (self.page - 1) * self.places.per_page
    local a, b = self.by_cell[start + from], self.by_cell[start + to]
    local function put(app, cell) self.by_cell[cell] = app; if app then self.cells[app.file] = cell end end
    put(a, start + to); put(b, start + from)
    m.picked = nil
    local saved = self.h.save(grid.text(self.list, self.cells))
    if not saved then put(a, start + from); put(b, start + to) end
    for c, app in pairs({ [from] = self.by_cell[start + from] or false, [to] = self.by_cell[start + to] or false }) do
        local i = self.items[c]
        i.app, i.thick, i.over = app or nil, false, false
        i.key = (app and "move " .. app.file or "free cell") .. " " .. c
        self.h.win:renew(i)
    end
    self.h.log("moved %s from %d to %d%s", a.name, from, to, saved and "" or ": NOT saved")
    if not saved then self:finish("it could not be saved"); self.h.not_saved() end
end
function grid:finish(why)                   -- also when an app comes up or a computer takes the drive: what was not dropped yet stays where it was
    if not self.moving then return end
    self.moving = nil
    self.h.win.drag = nil
    self.h.log("moving ends: %s", why)
    self.h.ended()
end
return grid
