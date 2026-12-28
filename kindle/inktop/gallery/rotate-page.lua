-- Turning a picture: it is turned on the screen first, as often as wanted, and Save copy then makes one copy as it is shown. The picture itself stays as it is.
-- o: photo, icon, change, cancel, save(quarters to the right, 1 to 3)
local kindle = require("kindle")
local list = require("list")
return function(ui, win, o)
    local px = ui.px
    local view, base = {}, kindle.here .. "/turned"
    local wanted, shown, job, problem, ended = 0, nil, nil, nil, false          -- quarters to the right: what was asked for, and what stands there
    local ready = {}
    local function file(quarters) return base .. quarters end
    local function work()                   -- one program at a time; whatever was tapped meanwhile counts afterwards
        if job or ended or problem then return end
        if ready[wanted] then if shown ~= wanted then shown = wanted; o.change() end; return end
        local mine = wanted
        local function done(code)
            job = nil
            if ended then return end
            ui.forget_picture(file(mine))
            if code ~= 0 then problem = code == 3 and "This picture is too large to turn here." or "This picture cannot be shown."; return o.change() end
            ready[mine] = true; work()
        end
        if mine == 0 then
            local side = math.min(win.width - px(112), win.height - px(ui.style.foot) - px(ui.style.head) - px(60))          -- a square, so that it has the same size in every position
            job = kindle.picture(o.photo.path, file(0), side, side, "fit", done)
        else
            job = kindle.start({ kindle.here .. "/luajit", kindle.here .. "/turn.lua", file(0), mine, file(mine) }, function(code)
                if code == 0 and not os.rename(file(mine) .. ".new", file(mine)) then code = 1 end
                done(code)
            end)
        end
        if not job then done(1) end
    end
    local function turn(by) wanted = (wanted + by) % 4; work(); o.change() end
    local function left() turn(3) end
    local function right() turn(1) end
    local function finish(fn) return function() ended = true; if job then kindle.stop(job) end; for n = 0, 3 do ui.forget_picture(file(n)); os.remove(file(n)) end; fn() end end
    local cancel, save = finish(o.cancel), finish(function() o.save(wanted) end)
    function view.compose(w, width, height)
        local top = list.head(ui, w, "Rotate", width, o.icon, nil, o.photo.name)
        if shown and not problem then
            local pw, ph = ui.picture_size(file(shown))
            local room = height - px(ui.style.foot) - top
            pw, ph = pw or 1, ph or 1
            -- The part is all that is between the title and the bottom bar, not only the picture: so nothing of the last position or of "Loading..." can stay beside it
            w:put({ x = 0, y = top, w = width, h = room, key = "turned " .. shown, paint = function(p, i)
                p:box(i.x, i.y, i.w, i.h, { fill = "page" })
                p:picture(file(shown), i.x + math.floor((i.w - pw) / 2), i.y + math.floor((i.h - ph) / 2))
            end })
        else list.text(ui, w, problem or "Loading...", top + px(32), width) end
        w:button("Cancel", cancel)
        if problem then return end
        w:button("Turn left", left); w:button("Turn right", right)
        if wanted == 0 or not shown then w:off("Save copy") else w:main("Save copy", save) end
    end
    view.start = work
    function view.where() return shown end                  -- these two for lib/glass.lua
    function view.loading() return not problem and shown ~= wanted end
    return view
end
