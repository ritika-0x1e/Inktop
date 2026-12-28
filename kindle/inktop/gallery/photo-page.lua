-- One picture on the whole page, with Previous, Next and its menu.
-- o: all(), the list of pictures; path, the one to start with; change; back; wallpaper(), its path or nil; menu(p) opens the menu
local kindle = require("kindle")
local list = require("list")
local SHOWN = kindle.here .. "/shown"
return function(ui, win, o)
    local px = ui.px
    local view, at, turn, state = {}, 1, 0, nil           -- state: nil while it loads, a text: what is wrong, true: it is there
    local job
    for n, p in ipairs(o.all()) do if p.path == o.path then at = n end end
    local function load()
        turn = turn + 1; state = nil
        local mine, p = turn, o.all()[at]
        if not p then return o.back() end
        view.photo = p
        if job then kindle.stop(job) end
        o.change()
        local file = SHOWN .. mine % 2                    -- two files in turn, so that a slow one never lands in the one that shows
        job = kindle.picture(p.path, file, win.width, win.height - px(ui.style.foot), "fit", function(code)
            if turn ~= mine then return end
            job = nil
            ui.forget_picture(file); view.file = file
            state = code == 0 and true or code == 2 and "This is not a JPEG, PNG or GIF picture." or code == 3 and "This picture is too large." or "This picture cannot be shown."
            o.change()
        end)
    end
    local function on() if at < #o.all() then at = at + 1; load() end end
    local function back() if at > 1 then at = at - 1; load() end end
    local function menu() o.menu(view.photo) end
    local function leave() turn = turn + 1; if job then kindle.stop(job); job = nil end; o.back(at) end
    function view.swipe(way) if way > 0 then on() else back() end end
    view.load = load
    function view.opened() return state == true end       -- these three for lib/glass.lua
    function view.loading() return state == nil end
    function view.where() return turn end
    function view.compose(w, width, height)
        local room = height - px(ui.style.foot)
        if state == true then
            local pw, ph = ui.picture_size(view.file)
            pw, ph = pw or 1, ph or 1
            w:put({ x = math.floor((width - pw) / 2), y = math.floor((room - ph) / 2), w = pw, h = ph, key = "picture " .. view.photo.path .. turn, paint = function(p, i) p:picture(view.file, i.x, i.y) end })
        else list.text(ui, w, state or "Loading " .. view.photo.name .. "...", px(56), width, { w = width - px(112) - w:home_room() }) end
        w:button("Back", leave)
        if at > 1 then w:button("Previous", back) end
        if at < #o.all() then w:button("Next", on) end
        w:button("Menu", menu)
    end
    return view
end
