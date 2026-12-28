-- What Inktop's pages have in common, except Remote's: a title with its picture over a line, and a list of tall rows with pages instead of scrolling.
-- rows: { label, note, icon (shapes), mark (shapes, small, at the end), checked (nil, false or true), key, fn, hold }. fn and hold must be the same functions every time. note may
-- also be a function, asked only for the rows that show.
-- Sizes: "Page layouts for version 2" in docs/ui.md. These pages set window.flat, which draws the footer.
local list = {}
local ROW, NAV = 106, 84
-- The title of a page. icon: shapes, or nil. right: what is left free there, for buttons that end above HEAD_LINE and at list.right;
-- the room for the Home button comes on top of it. line: what stands on the small line
-- below the title, a text or a lib/message.lua; its room is always kept. Returns where the page itself starts.
function list.right(ui, w, width) return width - ui.px(56) - w:home_room() end         -- where buttons in the title line end: before the Home button
list.HEAD_BUTTON = { y = 12, h = 74 }
local HEAD_LINE, LINE = 90, 36
function list.head(ui, w, title, width, icon, right, line)
    local px = ui.px
    local h = px(ui.style.head)
    local x = px(56) + (icon and px(84) or 0)
    right = (right or 0) + w:home_room()
    local room, size = width - px(56) - right - x, 52
    while size > 38 and ui.measure({ label = title, size = size, bold = true }) > room do size = size - 2 end
    local th = px(HEAD_LINE + 6)
    w:put({ x = px(56), y = 0, w = width - px(112) - right, h = th, key = "head " .. title, paint = function(p, i)
        if icon then p:icon(icon, i.x, math.floor((th - px(64)) / 2) + px(2), px(64)) end
        p:text({ label = title, size = size, bold = true, cut = true, x = x, y = 0, w = room, h = th })
    end })
    local place = { x = px(56), y = px(HEAD_LINE), w = width - px(112), h = px(LINE), size = 28 }
    if type(line) == "table" then line.put(w, place)
    elseif line then w:put({ x = place.x, y = place.y, w = place.w, h = place.h, key = "message " .. line, paint = function(p, i)
        p:text({ label = line, size = place.size, bold = true, cut = true, x = i.x, y = i.y, w = i.w, h = i.h }) end }) end
    w:put({ x = px(56), y = h, w = width - px(112), h = px(3), key = "head line", paint = function(p, i) p:box(i.x, i.y, i.w, i.h, { fill = "text" }) end })
    return h + px(3)
end
function list.bottom(ui, height) return height - ui.px(ui.style.foot) - ui.px(12) end                 -- where a page with a footer ends
function list.count(ui, top, bottom, total)       -- rows on a page, and pages
    local room = bottom - top
    local fit = math.max(1, math.floor(room / ui.px(ROW)))
    if total <= fit then return fit, 1 end
    fit = math.max(1, math.floor((room - ui.px(NAV) - ui.px(12)) / ui.px(ROW)))
    return fit, math.ceil(total / fit)
end
-- Previous, "Page 1 of 3" and Next, just above the footer. For lists and for other pages with pages. Returns where they start.
function list.pages(ui, w, o)               -- o: page, pages, bottom, width, back, on, text (in place of "Page 1 of 3")
    local px = ui.px
    local top, bw = o.bottom - px(NAV), px(280)
    local function nav(x, label, fn) w:put({ x = x, y = top, w = bw, h = px(NAV) - px(8), fn = fn, key = label, paint = function(p, i)
        p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(18) })
        p:text({ label = label, size = 34, align = "center", x = i.x, y = i.y, w = i.w, h = i.h })
    end }) end
    if o.page > 1 then nav(px(56), "Previous", o.back) end
    if o.page < o.pages then nav(o.width - px(56) - bw, "Next", o.on) end
    local text = o.text or "Page " .. o.page .. " of " .. o.pages
    w:put({ x = px(56) + bw, y = top, w = o.width - px(112) - 2 * bw, h = px(NAV) - px(8), key = text, paint = function(p, i)
        p:text({ label = text, size = 32, align = "center", x = i.x, y = i.y, w = i.w, h = i.h }) end })
    return top
end
function list.put(ui, w, o)                 -- o: rows, top, bottom, width, page, back (fn), on (fn)
    local px = ui.px
    local fit, pages = list.count(ui, o.top, o.bottom, #o.rows)
    local page = math.max(1, math.min(o.page or 1, pages))
    local y = o.top
    for n = (page - 1) * fit + 1, math.min(#o.rows, page * fit) do
        local r = o.rows[n]
        local note = r.note
        if type(note) == "function" then note = note() end
        w:put({ x = px(56), y = y, w = o.width - px(112), h = px(ROW), fn = r.fn, hold = r.hold,
            key = table.concat({ "row", r.key or r.label, r.label, note or "", tostring(r.checked), r.mark and "mark" or nil }, "|"), paint = function(p, i)
            if i.pressed then p:box(i.x, i.y, i.w, i.h, { fill = "page" }) end
            local x = i.x + px(8)
            if r.checked ~= nil then
                p:box(x + px(4), i.y + px(31), px(44), px(44), { fill = r.checked and "text" or "page", border = "border" })
                x = x + px(68)
            end
            if r.icon then p:icon(r.icon, x, i.y + px(21), px(64)); x = x + px(84) end
            local used, right = 0, i.x + i.w - px(8)
            if r.mark then right = right - px(40); p:icon(r.mark, right, i.y + px(33), px(40)); right = right - px(16) end
            if note and note ~= "" then     -- it may take up to 60 % of the row, and all that the name leaves free
                local free = right - x
                local most = math.max(math.floor(free * 0.6), free - (ui.measure({ label = r.label, size = 36 })) - px(24))
                used = math.min(most, (ui.measure({ label = note, size = 30 })))
                p:text({ label = note, size = 30, cut = true, x = right - used, w = used + 1, y = i.y, h = i.h })
                used = used + px(24)
            end
            p:text({ label = r.label, size = 36, cut = true, x = x, w = right - used - x, y = i.y, h = i.h })
            p:box(i.x, i.y + i.h - px(2), i.w, px(2), { fill = "faint" })
        end })
        y = y + px(ROW)
    end
    if pages > 1 then list.pages(ui, w, { page = page, pages = pages, bottom = o.bottom, width = o.width, back = o.back, on = o.on }) end
    return page, pages
end
-- Free text, bold for a title. Returns where it ends.
function list.text(ui, w, label, y, width, look)
    look = look or {}
    local t = { label = label, size = look.size or 36, bold = look.bold, mono = look.mono, w = look.w or width - 2 * ui.px(56), wrap = not look.cut, cut = look.cut }
    local _, h = ui.measure(t)
    w:put({ x = ui.px(56), y = y, w = t.w, h = h, key = "text " .. label, paint = function(p, i)
        p:text({ label = label, size = t.size, bold = t.bold, mono = t.mono, wrap = t.wrap, cut = t.cut, x = i.x, y = i.y, w = i.w }) end })
    return y + h
end
-- How much of a long text fits in a box: the end of the part that starts at `from`.
function list.fit(ui, text, from, width, height, size, mono)
    local most = math.min(#text, from + 3999)
    local low, high = from, most
    local function fits(to)
        local _, h = ui.measure({ label = text:sub(from, to), size = size, mono = mono, wrap = true, w = width })
        return h <= height
    end
    if not fits(high) then
        while high - low > 1 do
            local middle = math.floor((low + high) / 2)
            if fits(middle) then low = middle else high = middle end
        end
        high = low
    end
    if high < #text then                    -- not in the middle of a word or a character
        local back = text:sub(from, high):match("^.*()\n")
        if not back or back < (high - from) * 0.8 then back = text:sub(from, high):match("^.*()[\n ]") end       -- best at the end of a line
        if back and back > 1 then high = from + back - 1
        else while high > from and (text:byte(high + 1) or 0) >= 128 and text:byte(high + 1) < 192 do high = high - 1 end end
    end
    return math.max(high, from)
end
return list
