-- Inktop's own keyboard, at the bottom of a page: letters, ?123, shift, delete, space, Done, Cancel, and Clear and Paste beside the text.
-- One line of text above it. A key shows a small mark when it is touched, and only that and the new letter are drawn again.
--   local kb = keyboard.new{ ui = ui, text = "", paste = function() return "copied text" or nil end, change = function() win:change() end,
--                            done = function(text) end, cancel = function() end }
--   plain: function that says whether nothing else on the page depends on the text now; without it change() is called for every letter
--   without cancel there is one wide key in place of Cancel and Done, with the word in go
--   in window.compose:  kb:put(window, top_of_the_text_line, width, height)
local keyboard = {}
keyboard.__index = keyboard

local LETTERS = { "qwertyuiop", "asdfghjkl", "zxcvbnm" }
local SIGNS = { { "1234567890", "-/:;()&@\"", ".,?!'_+" }, { "[]{}#%^*=~", "\\|<>$`", ".,?!'_+" } }
local MOST = 500                            -- bytes of text

function keyboard.new(k)
    k.text, k.side, k.shift, k.keys = k.text or "", 0, false, {}; k.first = k.text         -- side: 0 letters, 1 and 2 signs
    return setmetatable(k, keyboard)
end

-- One function for each place on the keyboard: the key stays the same key when its letter changes, also under a finger.
function keyboard:at(place, fn) self.keys[place] = self.keys[place] or fn; return self.keys[place] end
function keyboard:type(c)
    if #self.text + #c > MOST then return end
    self.text = self.text .. c
    if self.shift then self.shift = false; return self.change() end
    self:edited()
end
function keyboard:delete()                  -- the last whole character
    self.text = self.text:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
    self:edited()
end

-- The text line alone. Its drawing is not finished before the next letter if that comes within 80 ms: then both are drawn together
local TOGETHER = 0.08
local function room_in(ui, item) return item.w - ui.px(40) end
function keyboard:used()                    -- how far the text reaches, and whether it is too long for the line
    local ui, room = self.ui, room_in(self.ui, self.line)
    local width = self.text == "" and 0 or (ui.measure({ label = self.text, size = 36 }))
    return math.min(room, width), width > room
end
function keyboard:edited()
    if self.ui.typing_step < 1 or not self.line or not self.plain or not self.plain() then return self.change() end
    if self.waiting then return end
    local since = self.ui.now() - (self.drawn_at or 0)
    if self.ui.typing_step < 4 or since >= TOGETHER then return self:draw_line() end
    self.waiting = true
    self.ui.after(math.ceil((TOGETHER - since) * 1000), function()
        self.waiting = false
        if self.page.widget and self.page:has(self.line) then self:draw_line(); self.page:out() end
    end)
end
function keyboard:draw_line()
    local px, i = self.ui.px, self.line
    local used, cut = self:used()
    local x, w = i.x, i.w
    if self.ui.typing_step >= 2 and not cut and not self.was_cut then           -- the letter before it too: its shape can reach over
        x = i.x + px(16) + math.max(0, math.min(used, self.was_used) - px(44))
        w = i.x + px(24) + math.max(used, self.was_used) - x
    end
    self.was_used, self.was_cut, self.drawn_at = used, cut, self.ui.now()
    self.page:part(i, "typed " .. self.text, x, w)
end

-- Also the touch screen itself, if the settings say so: see lib/touch.lua
local touch
function keyboard:touch_screen(w)
    if self.fast == nil then
        local there
        there, touch = pcall(require, "touch")
        self.fast = there and touch.wanted()
    end
    if not self.fast then return end
    local function open()
        if w.raw or self.failed or not w.shown or not w:takes_raw() then return end
        local raw
        raw = touch.open({ ui = self.ui, win = w, press = function(x, y) return w:raw_press(x, y) end, on = function() return w:takes_raw() end,
            gone = function() if raw and raw.failed then self.failed = true end; w.raw = nil end })
        w.raw = raw
        if not raw then self.failed = true end          -- no such device: not asked for again at every key
    end
    w.want_raw = open
    open()
end

function keyboard:put(w, top, width, height)
    local ui = self.ui
    local px = ui.px
    local gap, key_h, side = px(8), px(100), px(16)
    local key_w = math.floor((width - 2 * side - 9 * gap) / 10)
    local rows_top = height - px(24) - 4 * key_h - 3 * gap

    local function key(place, label, x, y, kw, fn, look)
        look = look or {}
        w:put({ x = x, y = y, w = kw, h = key_h, fn = fn, quick = look.quick ~= false, key = "key " .. place .. " " .. label .. (look.on and " on" or ""),
            mark = look.quick ~= false and ui.typing_step >= 3 and { x = math.floor(kw / 4), y = key_h - px(16), w = math.ceil(kw / 2), h = px(8) } or nil, paint = function(p, i)
            p.swap = (i.pressed and not i.mark or false) ~= (look.on or false)
            p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(12) })
            p:text({ label = label, size = look.size or 40, align = "center", x = i.x, y = i.y, w = i.w, h = i.h })
            if i.mark and i.pressed then p:box(i.x + i.mark.x, i.y + i.mark.y, i.mark.w, i.mark.h, { fill = "text" }) end
        end })
    end

    -- The text line, with Clear and Paste
    local line_h = px(88)
    local x = width - px(56)
    local function small(place, label, fn)
        local bw = px(130)
        x = x - bw
        w:put({ x = x, y = top, w = bw, h = line_h, fn = fn, quick = true, key = "key " .. place, paint = function(p, i)
            p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(12) })
            p:text({ label = label, size = 32, align = "center", x = i.x, y = i.y, w = i.w, h = i.h })
        end })
        x = x - px(12)
    end
    small("clear", "Clear", self:at("clear", function() self.text = ""; self.change() end))
    if self.paste and self.paste() then
        small("paste", "Paste", self:at("paste", function()
            local t = (self.paste() or ""):gsub("[%c]+", " ")
            if #self.text + #t <= MOST then self.text = self.text .. t; self.change() end
        end))
    end
    self.page, self.line = w, { x = px(56), y = top, w = x - px(56), h = line_h, key = "typed " .. self.text, paint = function(p, i)
        p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border" })
        local text, room, used = self.text, room_in(ui, i), (self:used())
        if text ~= "" then p:text({ label = text, size = 36, cut = "start", x = i.x + px(16), y = i.y, w = room, h = i.h }) end
        p:box(i.x + px(18) + used, i.y + px(18), px(4), i.h - px(36), { fill = "text" })             -- where the next letter goes
    end }
    w:put(self.line)
    w.unsaved = function() return self.text ~= self.first end           -- the Home button asks then
    self:touch_screen(w)
    self.was_used, self.was_cut = self:used()

    -- The rows
    local function letters(n, set)
        local count, y = #set, rows_top + (n - 1) * (key_h + gap)
        local start = math.floor((width - count * key_w - (count - 1) * gap) / 2)
        for i = 1, count do
            local c = set:sub(i, i)
            if self.side == 0 and self.shift then c = c:upper() end
            local place = n .. "-" .. i .. "-" .. count
            self.now = self.now or {}; self.now[place] = c
            key(place, c, start + (i - 1) * (key_w + gap), y, key_w, self:at(place, function() self:type(self.now[place]) end))
        end
    end
    local set = self.side == 0 and LETTERS or SIGNS[self.side]
    for n = 1, 3 do letters(n, set[n]) end
    local y3, y4, wide = rows_top + 2 * (key_h + gap), rows_top + 3 * (key_h + gap), math.floor(key_w * 1.5)
    key("shift", self.side == 0 and "Shift" or self.side == 1 and "[ ]" or "123", side, y3, wide,
        self:at("shift", function() if self.side == 0 then self.shift = not self.shift else self.side = 3 - self.side end; self.change() end), { size = 30, on = self.side == 0 and self.shift })
    key("delete", "Del", width - side - wide, y3, wide, self:at("delete", function() self:delete() end), { size = 30 })

    -- Cancel and Done act when the finger leaves, so that it cannot also hit what comes next
    key("side", self.side == 0 and "?123" or "abc", side, y4, wide, self:at("side", function() self.side = self.side == 0 and 1 or 0; self.change() end), { size = 30 })
    local done_w, right = key_w * 2, width - side
    if not self.cancel then                 -- part of a page that has its own way out: one wide key
        key("done", self.go or "Done", right - 2 * done_w - gap, y4, 2 * done_w + gap, self:at("done", function() self.done(self.text) end), { size = 34, quick = false, on = true })
    else
        key("done", "Done", right - done_w, y4, done_w, self:at("done", function() self.done(self.text) end), { size = 34, quick = false, on = true })
        key("cancel", "Cancel", right - 2 * done_w - gap, y4, done_w, self:at("cancel", function() self.cancel() end), { size = 34, quick = false })
    end
    local space_x = side + wide + gap
    key("space", " ", space_x, y4, right - 2 * done_w - 2 * gap - space_x, self:at("space", function() self:type(" ") end))
    return rows_top
end
return keyboard
