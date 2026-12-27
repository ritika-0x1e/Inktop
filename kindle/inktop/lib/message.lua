-- The small line below a page's title: what has just been done. The title itself never changes, and room for this line is always kept, so nothing jumps.
-- It goes at the next tap or after 4 seconds. Only the line is drawn again then, not the page.
--   local message = require("message")(ui, win);  message.say("Deleted 2 pictures");  list.head(ui, w, title, width, icon, right, message)
-- message.rest: what stands there as long as nothing is said, such as "3 selected". Set it before list.head. A plain text in place of message stays.
local SECONDS = 4
return function(ui, win)
    local m, turn, timed, item = {}, 0, false, nil
    function m.say(text) turn = turn + 1; timed = false; m.text = text ~= "" and text or nil end
    function m.clear()
        if not m.text then return end
        m.say(nil)
        if not item or not win.widget or not win:has(item) then return end
        if m.rest then win:part(item, "message " .. m.rest, item.x, item.w) else win:drop(item) end
    end
    function m.put(w, place)                -- place: x, y, w, h and size
        local now = m.text or m.rest
        item = nil
        if not now then return end
        item = { x = place.x, y = place.y, w = place.w, h = place.h, key = "message " .. now, paint = function(p, i)
            p:text({ label = m.text or m.rest or "", size = place.size, bold = true, cut = true, x = i.x, y = i.y, w = i.w, h = i.h }) end }
        w:put(item)
        if m.text and not timed then
            timed = true
            local mine = turn
            ui.after(SECONDS * 1000, function() if turn == mine and not ui.ended then m.clear() end end)
        end
    end
    win.touched = m.clear
    return m
end
