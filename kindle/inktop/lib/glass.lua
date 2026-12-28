-- Pages that open a picture over the whole page: the Gallery and Files. Nothing of what was there before may stay, not on the page and not on the glass.
--   On the page: another screen is drawn whole, not only what differs.
--   On the glass: e-ink keeps a faint shadow. One full refresh, which flashes, takes it away. It comes after the last drawing, never while something loads, with quick taps only
--   for the last screen, and not over another app.
-- every: the Gallery asks for one after every change of screen. Files only after Previous or Next in a picture, and when the list is back after a picture.
-- What a view may say about itself:
--   where()    which of its screens shows, such as the number of the page. Without it a view is one screen
--   loading()  what shows now is only there until something is ready
--   busy()     small pictures are still on their way to the page
--   opened()   for a picture on the whole page: does it show?          list = true: the list that pictures are opened from. Both only for Files' rule
--   local glass = require("glass")(ui, win, every);  glass.change(view)          in place of win:change()
local kindle = require("kindle")
local SETTLE = 1                            -- seconds from a drawing until it surely is on the glass, and long enough for the next quick tap: a page takes none in its first 0.5 s
return function(ui, win, every)
    local g, now, before, place = {}, nil, nil, nil          -- before and place: the view and the screen of it that were drawn last
    local due, waiting = false, false
    local shadow, stepped = false, false    -- Files: a picture was on the glass since the last refresh; Previous or Next was used since one was opened
    local function where(view) return view.where and view.where() end
    local function loads() return now.loading and now.loading() end
    local function look()
        if waiting or not due then return end
        waiting = true
        ui.after(SETTLE * 1000, function()
            waiting = false
            if not due or loads() or ui.ended or win.gone or win.front == false then return end          -- the next change asks again, or win.on_cover
            if win.down or now.busy and now.busy() or ui.now() - (win.drawn_at or 0) < SETTLE - 0.05 then return look() end
            due = false
            if kindle.locked() or kindle.reader_runs() then return end                          -- those clean the glass themselves
            shadow = now.opened ~= nil and now.opened()
            local way, why = ui.full_refresh()
            io.stderr:write("full refresh: ", way or "not done, " .. why, "\n")
        end)
    end
    win.on_cover = function(front) if front then look() end end
    function g.change(view)
        now = view
        local other = before ~= nil and (view ~= before or where(view) ~= place)
        if every then due = due or other
        elseif view.opened then
            if view ~= before then stepped = false elseif not view.opened() then stepped = true end
            due = view.opened() and stepped
            shadow = shadow or view.opened()
        elseif view.list and shadow then due = true end
        local whole = (other or view.opened) and "another screen" or nil
        before = view
        win:change(nil, whole)
        place = where(view)                 -- the page may have found that there are fewer of them
        look()
    end
    function g.start(view) before, now, place = view, view, where(view) end          -- what shows when the program opens
    return g
end
