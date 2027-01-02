-- The page of the earlier drawings, and the one to choose a photo to trace. Both are three small pictures in a row below the bar.
local ffi = require("ffi")
local kindle, fs, places, folders = require("kindle"), require("fs"), require("places"), require("gallery-folders")
local engine, doc, look, new_thumbs = require("engine"), require("doc"), require("look"), require("thumbs")
return function(ui, boxes, o)               -- o: change() draws the page anew
    local px, pages = ui.px, {}
    local COLUMNS, WIDE, HIGH, GAP, TOP, STEP = 3, 325.33, 438, 24, 202, 508
    local small = new_thumbs.new({ ui = ui, name = "photo", most = 24, change = function() o.change() end })
    local function inner() return px(WIDE) - 2 * px(2), px(HIGH) - 2 * px(2) end
    local function when(t)
        local d, now = os.date("*t", t), os.date("*t")
        if d.year == now.year and d.yday == now.yday then return os.date("Today, %H:%M", t) end
        return d.day .. os.date(d.year == now.year and " %B" or " %B %Y", t)
    end

    -- Small pictures of the drawings: beside each drawing, made when it is left. One that is missing or older is made while the page shows
    local function small_name(id) return id .. ".small" end
    local function small_path(id) return places.DRAWINGS .. "/" .. small_name(id) end
    function pages.keep_small(d, flat)      -- as large as fits, in its own shape
        local w, h = inner()
        local k = math.min(w / flat.w, h / flat.h)
        w, h = math.max(1, math.min(w, math.floor(flat.w * k + 0.5))), math.max(1, math.min(h, math.floor(flat.h * k + 0.5)))
        local l = engine.shrink(flat, w, h)
        local lines = {}
        for y = 0, h - 1 do lines[y + 1] = ffi.string(l.data + y * l.stride, w) end
        if places.drawing("write", small_name(d.id), string.format("P5\n%d %d\n255\n", w, h) .. table.concat(lines)) then ui.forget_picture(small_path(d.id)) end
    end
    local function fresh(d)
        local f = fs.look(small_path(d.id))
        if not f or f.time < d.time - 2 then return false end
        local w, h = ui.picture_size(small_path(d.id))
        local a, b = inner()
        return w == a and h <= b or h == b and (w or a) < a
    end

    local function grid(w, width, height, title, list, buttons, at, turn)        -- list: { key, label, paint(p, x, y, w, h), on, fn, hold }. Returns the pages there are
        boxes.part(w, 0, look.bar, 1072, height / ui.scale - look.bar, { key = "page " .. title, paint = function(p, X, Y, W, H) p:box(X, Y, W, H, { fill = "box" }) end })
        boxes.part(w, 24, 112, 400, 66, { key = "title " .. title, paint = function(p, X, Y, W, H)
            p:text({ label = title, size = 34, bold = true, role = "words", x = X, y = Y - px(1), w = W, h = H }) end })
        local x = 1048
        for n = #buttons, 1, -1 do
            local wide = ui.measure({ label = buttons[n][1], size = 26 }) / ui.scale + 56
            x = x - wide
            boxes.button(w, x, 112, wide, 66, buttons[n][1], buttons[n][2], { off = buttons[n][3] })
            x = x - 12
        end
        local rows = math.max(1, math.floor((height / ui.scale - TOP - 80 + STEP - 490) / STEP))
        local count = math.max(1, math.ceil(#list / (rows * COLUMNS)))
        at = math.max(1, math.min(count, at))
        local shown = {}
        for n = (at - 1) * rows * COLUMNS + 1, math.min(#list, at * rows * COLUMNS) do
            local i, place = list[n], (n - 1) % (rows * COLUMNS)
            shown[#shown + 1] = i
            boxes.part(w, 24 + place % COLUMNS * (WIDE + GAP), TOP + math.floor(place / COLUMNS) * STEP, WIDE, HIGH + 40, { key = i.key .. (i.on and " on" or ""), fn = i.fn, hold = i.hold or function() i.fn() end, slip = 6, paint = function(p, X, Y, W)
                local H = px(HIGH)
                p:box(X, Y, W, H, { fill = "white" })
                i.paint(p, X + px(2), Y + px(2), W - 2 * px(2), H - 2 * px(2))
                look.corners(p, X, Y, W, H, px(20), "box")
                p:box(X, Y, W, H, { border = i.on and "words" or "edge", line = px(i.on and 4 or 2), corner = px(19) })
                if i.label then p:text({ label = i.label, size = 24, role = "quiet", align = "center", cut = true, x = X, y = Y + H + px(8), w = W, h = px(30) }) end
            end })
        end
        if count > 1 then
            local y = height / ui.scale - 84
            boxes.button(w, 24, y, 150, 66, "Previous", function() turn(at - 1) end, { off = at == 1 })
            boxes.part(w, 436, y, 200, 66, { key = at .. " / " .. count, paint = function(p, X, Y, W, H) p:text({ label = at .. " / " .. count, size = 26, role = "quiet", align = "center", x = X, y = Y, w = W, h = H }) end })
            boxes.button(w, 898, y, 150, 66, "Next", function() turn(at + 1) end, { off = at == count })
        end
        return at, count, shown
    end

    -- The drawings: a tap opens one, a long press selects it for Copy and Delete
    function pages.drawings(a)              -- a: now (the id of the open one), open(id), new(), copy(id), remove(id), back()
        local page, list, at, working, count = {}, doc.list(), 1, false, 1
        page.chosen = a.now
        local waits = {}
        function page.again() list = doc.list(); waits = {}; o.change() end
        local function make_next(shown)
            if working then return end
            for _, i in ipairs(shown) do
                if not waits[i.id] and not fresh(i.d) then
                    working, waits[i.id] = true, true
                    ui.after(30, function()
                        working = false
                        if o.now() ~= page or kindle.drive_taken() then return end
                        local d = doc.open(i.id)
                        if d then
                            local l = engine.layer(d.size.w, d.size.h)
                            for _, op in ipairs(d.ops) do engine.draw(op, l, d.size) end
                            pages.keep_small(d, engine.part(l, d.crop))
                        end
                        o.change()
                    end)
                    return
                end
            end
        end
        local function turn(n) at = n; o.change() end
        function page.swipe(way) if at + way >= 1 and at + way <= count then turn(at + way) end end
        function page.compose(w, width, height)
            local tiles, there = {}, false
            for n, d in ipairs(list) do
                there = there or d.id == page.chosen
                local good = fresh(d)
                tiles[n] = { id = d.id, d = d, key = "drawing " .. d.id .. (good and "" or " waits"), label = when(d.time), on = d.id == page.chosen,
                    fn = function() a.open(d.id) end, hold = function() page.chosen = d.id; o.change() end,
                    paint = function(p, x, y, pw, ph)
                        if not good then return end
                        local a, b = ui.picture_size(small_path(d.id))
                        p:box(x, y, pw, ph, { fill = "around" })
                        p:picture(small_path(d.id), x + math.floor((pw - (a or pw)) / 2), y + math.floor((ph - (b or ph)) / 2))
                    end }
            end
            if not there then page.chosen = nil end
            local shown
            at, count, shown = grid(w, width, height, "Drawings", tiles, { { "New", a.new }, { "Copy", function() a.copy(page.chosen) end, not there }, { "Delete", function() a.remove(page.chosen) end, not there }, { "Back", a.back } }, at, turn)
            if #list == 0 then boxes.part(w, 24, TOP, 1024, 60, { key = "nothing", paint = function(p, X, Y, W, H) p:text({ label = "There are no drawings yet.", size = 26, role = "quiet", x = X, y = Y, w = W, h = H }) end }) end
            make_next(shown)
        end
        return page
    end

    -- The photos: what the Gallery shows, newest first
    local function photos()
        local out, seen = {}, {}
        local function take(f) if fs.kind(f) == "image" and f.size > 0 and not f.path:find("%c") and not seen[f.path] and #out < 2000 then seen[f.path] = true; out[#out + 1] = f end end
        local function inside(folder, deep)
            if deep > 8 or seen[folder] or folders.never(folder) then return end
            seen[folder] = true
            for _, f in ipairs(fs.read_folder(folder) or {}) do
                if f.name:sub(1, 1) ~= "." then if f.type == "folder" then inside(f.path, deep + 1) else take(f) end end
            end
        end
        inside(folders.WALLPAPERS, 1)
        for _, f in ipairs(fs.read_folder(fs.root) or {}) do
            if f.type == "folder" and f.name:lower() == "pictures" then inside(f.path, 1)
            elseif f.type == "file" and f.name:lower():find("^screenshot.*%.png$") then take(f) end
        end
        for _, f in ipairs(folders.added(kindle.settings())) do if f.there then inside(f.path, 1) end end
        table.sort(out, function(x, y) if x.time ~= y.time then return x.time > y.time end; return x.path < y.path end)
        return out
    end
    function pages.trace(a)                 -- a: now (the path of the present one), choose(path or nil), back()
        local page, list, at, count = {}, photos(), 1, 1
        local function turn(n) at = n; o.change() end
        function page.swipe(way) if at + way >= 1 and at + way <= count then turn(at + way) end end
        function page.stop() small:stop() end
        function page.compose(w, width, height)
            local tiles, wanted = {}, {}
            for n, f in ipairs(list) do
                local key = f.path .. "|" .. f.time .. "|" .. f.size
                local state = small:state(key)
                tiles[n] = { small = key, path = f.path, key = "photo " .. f.path .. " " .. tostring(state and true or state), label = f.name, on = f.path == a.now, fn = function() a.choose(f.path) end,
                    paint = function(p, x, y, pw, ph)
                        if state then p:picture(state, x, y)
                        elseif state == false then p:text({ label = "Cannot be shown", size = 24, role = "sample", align = "center", x = x, y = y, w = pw, h = ph }) end
                    end }
            end
            local buttons = { { "Back", a.back } }
            if a.now then table.insert(buttons, 1, { "No photo", function() a.choose(nil) end }) end
            local shown
            at, count, shown = grid(w, width, height, "Trace a photo", tiles, buttons, at, turn)
            if #list == 0 then boxes.part(w, 24, TOP, 1024, 60, { key = "nothing", paint = function(p, X, Y, W, H) p:text({ label = "There are no pictures in the Gallery.", size = 26, role = "quiet", x = X, y = Y, w = W, h = H }) end }) end
            local iw, ih = inner()
            for n, i in ipairs(shown) do wanted[n] = { key = i.small, make = function(file, done, started) started(kindle.picture(i.path, file, iw, ih, "cover", function(code) done(code == 0) end)) end } end
            if not kindle.drive_taken() then small:want(wanted) end
        end
        return page
    end
    return pages
end
