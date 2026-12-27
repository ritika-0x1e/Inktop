-- Inktop's own keyboard, at the bottom of a page: letters, ?123, shift, delete, space, Done, Cancel, and Clear and Paste beside the text.
-- One line of text above it. A key inverts while it is touched, and only that key and the text are drawn again.
--   local kb = keyboard.new{ ui = ui, text = "", paste = function() return "copied text" or nil end, change = function() win:change() end,
--                            done = function(text) end, cancel = function() end }
--   without cancel there is one wide key in place of Cancel and Done, with the word in go
--   in window.compose:  kb:put(window, top_of_the_text_line, width, height)
local keyboard = {}
keyboard.__index = keyboard

local LETTERS = { "qwertyuiop", "asdfghjkl", "zxcvbnm" }
local SIGNS = { { "1234567890", "-/:;()&@\"", ".,?!'_+" }, { "[]{}#%^*=~", "\\|<>$`", ".,?!'_+" } }
local MOST = 500                            -- bytes of text

function keyboard.new(k)
    k.text, k.side, k.shift, k.keys = k.text or "", 0, false, {}         -- side: 0 letters, 1 and 2 signs
    return setmetatable(k, keyboard)
end

-- One function for each place on the keyboard: the key stays the same key when its letter changes, also under a finger.
function keyboard:at(place, fn) self.keys[place] = self.keys[place] or fn; return self.keys[place] end
function keyboard:type(c)
    if #self.text + #c > MOST then return end
    self.text = self.text .. c
    if self.shift then self.shift = false end
    self.change()
end
function keyboard:delete()                  -- the last whole character
    self.text = self.text:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
    self.change()
end

function keyboard:put(w, top, width, height)
    local ui = self.ui
    local px = ui.px
    local gap, key_h, side = px(8), px(100), px(16)
    local key_w = math.floor((width - 2 * side - 9 * gap) / 10)
    local rows_top = height - px(24) - 4 * key_h - 3 * gap

    local function key(place, label, x, y, kw, fn, look)
        look = look or {}
        w:put({ x = x, y = y, w = kw, h = key_h, fn = fn, quick = look.quick ~= false, key = "key " .. place .. " " .. label .. (look.on and " on" or ""), paint = function(p, i)
            p.swap = (i.pressed or false) ~= (look.on or false)
            p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(12) })
            p:text({ label = label, size = look.size or 40, align = "center", x = i.x, y = i.y, w = i.w, h = i.h })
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
    local text = self.text
    w:put({ x = px(56), y = top, w = x - px(56), h = line_h, key = "typed " .. text, paint = function(p, i)
        p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border" })
        local room = i.w - px(40)
        local used = text == "" and 0 or math.min(room, (ui.measure({ label = text, size = 36 })))
        if text ~= "" then p:text({ label = text, size = 36, cut = "start", x = i.x + px(16), y = i.y, w = room, h = i.h }) end
        p:box(i.x + px(18) + used, i.y + px(18), px(4), i.h - px(36), { fill = "text" })             -- where the next letter goes
    end })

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
