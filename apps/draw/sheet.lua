-- The sheet: the picture of the drawing, at 100 % and at the present zoom, and how it gets onto the page. It knows the drawing, but no tools and no buttons.
--   flat     the whole sheet at 100 %. Always up to date: Fill, Save and the small pictures use it
--   view     what the screen shows when zoomed in          before    the shown one as it was before the stroke that is drawn now
--   under    paper and the photo to trace          mixed     the drawing over them, only when there is something below
-- Two sizes: the sheet's own, W x H, which stands in the drawing's file, and that of the room on the page, VW x VH: all below Draw's bar. A new drawing gets the size of the room.
-- Cropped, only a part of it can be seen, drawn on, filled and saved. The sheet itself, its place, its middle for Mirror and the photo to trace stay as they are.
-- At 100 % the sheet stands with its lower edge at that of the room. So an old drawing, which is higher, has its top under the bars, and Move reaches it.
local engine, fill = require("engine"), require("fill")
local floor, min, max = math.floor, math.min, math.max
local BUDGET = 24 * 1048576                 -- for the pictures that Undo keeps. What is older is drawn again from its strokes, which takes longer
return function(ui, win, bar)               -- bar: how high Draw's bar is, in pixels
    local VW, VH = ui.screen_size()
    VH = VH - bar             -- until the window says how large it is
    local W, H, all
    local s = { z = 1, ox = 0, oy = 0 }     -- ox, oy: the place in the picture at this zoom that stands in the upper left corner of the room
    local flat, view, before
    local under, mixed, photo
    local function shown() return s.z == 1 and flat or view end
    local function shift() if s.z == 1 then return s.ox, s.oy end; return 0, 0 end          -- from the room to the shown picture
    function s.place(x, y) return (x + s.ox) / s.z, (y - bar + s.oy) / s.z end              -- from the page to the sheet
    local function to_page(b) local dx, dy = shift(); return { b[1] - dx, b[2] - dy + bar, b[3] - dx, b[4] - dy + bar } end
    local function open()                   -- where the sheet can be seen and drawn on, on the page
        local c = s.doc.crop or { x = 0, y = 0, w = W, h = H }
        return engine.common({ c.x * s.z - s.ox, bar + c.y * s.z - s.oy, (c.x + c.w) * s.z - s.ox, bar + (c.y + c.h) * s.z - s.oy }, { 0, bar, VW, bar + VH })
    end
    function s.on(x, y) local o = open(); return o and x >= o[1] and y >= o[2] and x < o[3] and y < o[4] or false end
    local function make_before()            -- `before` belongs to the shown picture, so it has its size and place
        local l = shown()
        if not before or before.w ~= l.w or before.h ~= l.h then before = engine.layer(l.w, l.h) end
        before.z, before.ox, before.oy = l.z, l.ox, l.oy
    end

    -- Onto the glass: what changed within a moment is joined, so that the display gets few and small parts, and none of them twice ------------------------------------
    local TOGETHER = 0.024
    local changed, last, waiting = {}, 0, false
    local function join(list)
        local out = {}
        for _, b in ipairs(list) do
            local n = 1
            while n <= #out do
                local o = out[n]
                local u = engine.union(o, b)
                local function area(r) return (r[3] - r[1]) * (r[4] - r[2]) end
                if area(u) <= 1.4 * (area(o) + area(b)) + 1500 then b = u; table.remove(out, n); n = 1 else n = n + 1 end
            end
            out[#out + 1] = b
        end
        return out
    end
    function s.flush()
        if #changed == 0 then return end
        local list = join(changed)
        changed, last = {}, ui.now()
        for _, b in ipairs(list) do
            if under then engine.lay(shown(), under, mixed.data + b[2] * mixed.stride + b[1], mixed.stride, b) end
            local p = engine.common(to_page(b), open())
            if p then win:redraw(p[1], p[2], p[3] - p[1], p[4] - p[2]) end
        end
        win:out()
    end
    local function show(b, at_once)         -- b: a box in the shown picture
        if b then changed[#changed + 1] = b end
        if at_once or ui.now() - last >= TOGETHER then return s.flush() end
        if waiting then return end
        waiting = true
        ui.after(math.ceil(TOGETHER * 1000), function() waiting = false; s.flush() end)
    end
    local function show_all()               -- also what lies beside the sheet
        if under then engine.lay(shown(), under, mixed.data, mixed.stride, engine.whole(mixed)) end
        changed, last = {}, ui.now()
        win:redraw(0, bar, VW, VH); win:out()
    end
    function s.paint(p, i)                  -- for the part of the page that is the sheet. Around it there is plain grey
        local l, dx, dy = under and mixed or shown(), shift()
        local right, bottom = i.x + i.w, i.y + i.h
        local o = engine.common(open(), { i.x, i.y, right, bottom })          -- nothing is read outside the picture
        if not o then return p:box(i.x, i.y, i.w, i.h, { fill = "around" }) end
        local x0, y0, x1, y1 = o[1], o[2], o[3], o[4]
        p:grey(l.data, l.stride, x0 + dx, y0 - bar + dy, x0, y0, x1 - x0, y1 - y0)
        local function around(x, y, w, h) if w > 0 and h > 0 then p:box(x, y, w, h, { fill = "around" }) end end
        around(i.x, i.y, i.w, y0 - i.y); around(i.x, y1, i.w, bottom - y1)
        around(i.x, y0, x0 - i.x, y1 - y0); around(x1, y0, right - x1, y1 - y0)
    end

    -- The strokes -------------------------------------------------------------------------------------------------------------------------------------------
    local job                               -- the strokes that are still drawn sharp after a zoom: a few at a time, in a layer of their own. One can draw on meanwhile
    local function draw_all(layer, box, ops)
        engine.wipe(layer, box)
        for _, op in ipairs(ops) do engine.draw(op, layer, s.doc.size, box) end
    end
    local function go_on(mine)
        ui.after(5, function()
            if job ~= mine or ui.ended then return end
            if win.drag then return ui.after(100, function() go_on(mine) end) end         -- the finger comes first
            local start = ui.now()
            while job.n <= #job.ops and ui.now() - start < 0.04 do engine.draw(job.ops[job.n], job.layer, s.doc.size); job.n = job.n + 1 end
            if job.n <= #job.ops then return go_on(mine) end
            engine.copy(job.layer, view, engine.whole(view)); engine.copy(view, before, engine.whole(view))
            job = nil
            show(engine.whole(view), true)
            if s.on_sharp then s.on_sharp() end
        end)
    end
    local function quick(areas)             -- the view at this zoom and place, at once: from the picture at 100 %
        if not view or view.w ~= VW or view.h ~= VH then view = engine.layer(VW, VH) end
        view.z, view.ox, view.oy = s.z, s.ox, s.oy
        engine.preview(flat, view, areas)
    end
    local function sharp()                  -- and then stroke by stroke
        job = nil
        if s.z > 1 then quick(true) end
        make_before(); engine.copy(shown(), before, engine.whole(before)); s.below(); show_all()
        if s.z == 1 then return s.on_sharp and s.on_sharp() end
        job = { n = 1, ops = { unpack(s.doc.ops) }, layer = engine.layer(VW, VH, s.z, s.ox, s.oy) }
        go_on(job)
    end
    local kept = 0
    local function room(list, but)          -- the first ones in the list are needed last
        for _, old in ipairs(list) do
            if kept <= BUDGET then return end
            if old.patch and old ~= but then kept = kept - old.patch.bytes; old.patch = nil end
        end
    end
    local function keep(step, patch)
        step.patch = patch; kept = kept + patch.bytes
        room(s.doc.undone, step); room(s.doc.steps, step)
    end
    local function forget(steps) for _, o in ipairs(steps) do if o.patch then kept = kept - o.patch.bytes; o.patch = nil end end end
    local function again(box)               -- this part of the sheet was changed in flat: also in what shows
        if not box then return end
        if s.z == 1 then engine.copy(flat, before, box); return show(box, true) end
        if job then return sharp() end
        local b = engine.box_in(view, box)
        if not b then return end
        draw_all(view, b, s.doc.ops); engine.copy(view, before, b); show(b, true)
    end

    local function clip() local c = s.doc.crop; return c and { c.x, c.y, c.x + c.w, c.y + c.h } or nil end
    function s.begin(op)                    -- a stroke with the finger. Returns add(x, y), away() and lift(), with places on the sheet; lift returns true if there was anything
        local layer = shown()
        op.clip = clip()
        local live, pts, n = engine.live(op, layer, before, s.doc.size), {}, 0
        local gone, any = true, false
        local function out(list) for _, b in pairs(list) do changed[#changed + 1] = b end end
        local stroke = {}
        s.doc.fixed = true
        function stroke.add(x, y)
            x, y = floor(x * engine.UNIT + 0.5), floor(y * engine.UNIT + 0.5)
            if not gone and x == pts[2 * n - 1] and y == pts[2 * n] then return end
            n = n + 1; pts[2 * n - 1], pts[2 * n] = x, y
            gone, any = false, true
            out(live.add(x / engine.UNIT, y / engine.UNIT)); show()
        end
        function stroke.away()              -- the finger left the sheet, and may come back
            if gone then return end
            gone = true
            out(live.away()); show(nil, true)
            n = n + 1; pts[2 * n - 1], pts[2 * n] = engine.BREAK, 0
        end
        function stroke.lift()
            local list, box = live.lift()
            out(list); show(nil, true)
            if gone then n = n - 1 end
            if not any or not box then s.loosen(); return false end
            op.n, op.pts = n, require("ffi").new("int32_t[?]", 2 * n)
            for i = 1, 2 * n do op.pts[i - 1] = pts[i] end
            local patch
            if s.z == 1 then patch = engine.cut(before, box); engine.copy(flat, before, box)
            else
                engine.copy(view, before, box)
                local b = engine.box_in(flat, engine.bounds(op, s.doc.size)) or { 0, 0, 1, 1 }
                patch = engine.cut(flat, b); engine.draw(op, flat, s.doc.size)
            end
            forget(s.doc.undone)
            if job then job.ops[#job.ops + 1] = op end
            keep(s.doc:add(op), patch)
            return true
        end
        return stroke
    end
    function s.put(op)                      -- a finished one: a shape or a fill
        op.clip = not op.area and clip() or nil          -- an area ends at the crop by itself
        local b = engine.box_in(flat, engine.bounds(op, s.doc.size))
        if not b then return end
        local patch = engine.cut(flat, b)
        engine.draw(op, flat, s.doc.size)
        forget(s.doc.undone)
        if job then job.ops[#job.ops + 1] = op end
        keep(s.doc:add(op), patch)
        if s.z == 1 then engine.copy(flat, before, b); return show(b, true) end
        local c = engine.draw(op, view, s.doc.size)
        engine.copy(view, before, engine.box_in(view, engine.bounds(op, s.doc.size)) or { 0, 0, 0, 0 })
        if c then show(c, true) end
    end
    function s.fill(op, x, y)
        local c = s.doc.crop
        if c then
            op.area, op.seed = fill.find(engine.part(flat, c), x - c.x, y - c.y)
            op.area = fill.shift(op.area, c.x, c.y)
        else op.area, op.seed = fill.find(flat, x, y) end
        s.put(op)
    end
    -- While a shape is dragged: only a thin outline, and only the places along it are drawn again
    function s.outline()
        local layer, old, o = shown(), {}, {}
        s.doc.fixed = true
        local CELL = 48
        local function cells(op)            -- the squares of the picture that the lines go through
            local out = {}
            for _, m in ipairs(engine.mirrors(op.mirror)) do
                for _, line in ipairs(engine.shapes.lines(op.shape)) do
                    local n = #line / 2
                    for i = 1, line.closed and n or n - 1 do
                        local j = i % n + 1
                        local ax, ay, bx, by = line[2 * i - 1], line[2 * i], line[2 * j - 1], line[2 * j]
                        local steps = max(1, math.ceil(math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) * s.z / 12))
                        local last_x, last_y
                        for k = 0, steps do
                            local x, y = ax + (bx - ax) * k / steps - W / 2, ay + (by - ay) * k / steps - H / 2
                            x, y = (m[1] * x + m[2] * y + W / 2) * layer.z - layer.ox, (m[3] * x + m[4] * y + H / 2) * layer.z - layer.oy
                            local px, py = last_x or x, last_y or y          -- every square that this piece of the line can touch, also one of which it only cuts off a corner
                            for cy = floor((min(py, y) - 3) / CELL), floor((max(py, y) + 3) / CELL) do
                                for cx = floor((min(px, x) - 3) / CELL), floor((max(px, x) + 3) / CELL) do
                                    local b = engine.common({ cx * CELL, cy * CELL, (cx + 1) * CELL, (cy + 1) * CELL }, engine.whole(layer))
                                    if b then out[cy * 1000 + cx] = b end
                                end
                            end
                            last_x, last_y = x, y
                        end
                    end
                end
            end
            return out
        end
        local function take_away() for _, b in pairs(old) do engine.copy(before, layer, b) end end
        function o.draw(op)
            take_away()
            local now = cells(op)
            engine.draw({ tool = "pen", style = "Fineliner", v = 0x44, opacity = 100, w = 2 / s.z, mirror = op.mirror, shape = op.shape, clip = clip() }, layer, s.doc.size)
            for k, b in pairs(old) do if not now[k] then changed[#changed + 1] = b end end
            for _, b in pairs(now) do changed[#changed + 1] = b end
            old = now
            show(nil, true)
        end
        function o.stop(quiet)              -- quiet: the real shape comes at once, in the same drawing
            take_away()
            for _, b in pairs(old) do changed[#changed + 1] = b end
            old = {}
            if not quiet then show(nil, true); s.loosen() end
        end
        return o
    end
    function s.under_finger(x, y)           -- the newest line there, for Whole line. Where a spot has erased, there is nothing
        local ops = s.doc.ops
        for n = #ops, 1, -1 do
            if ops[n].tool == "spot" then if engine.hit(ops[n], s.doc.size, x, y, 0) then return nil end
            elseif engine.hit(ops[n], s.doc.size, x, y, 10 / s.z) then return ops[n] end
        end
    end
    function s.erase(op)
        local b = engine.box_in(flat, engine.bounds(op, s.doc.size))
        forget(s.doc.undone)
        local step = s.doc:erase(op)
        if not b then return end
        keep(step, engine.cut(flat, b))
        draw_all(flat, b, s.doc.ops); again(b)
    end
    function s.clear()
        forget(s.doc.undone)
        keep(s.doc:clear(), engine.cut(flat, all))
        engine.wipe(flat, all); again(all)
    end
    local function draw_anew(box)           -- the picture of this step is gone: the strokes once more. The steps before it get theirs back on the way, so that the next Undo has them
        local ops, steps = s.doc.ops, {}
        for _, o in ipairs(s.doc.steps) do if o.what ~= "crop" then steps[#steps + 1] = o end end          -- a crop changes nothing in the picture
        local most = min(#ops, #steps, floor(BUDGET / (1.2 * (box[3] - box[1]) * (box[4] - box[2]))))
        local first = #ops + 1              -- from this stroke on
        local boxes = {}
        while #ops - first + 1 < most do
            local step, op = steps[#steps - #ops + first - 1], ops[first - 1]
            local b = step.what == "add" and step.op == op and not step.patch and engine.box_in(flat, engine.bounds(op, s.doc.size))
            if not b or b[1] < box[1] or b[2] < box[2] or b[3] > box[3] or b[4] > box[4] then break end
            first = first - 1; boxes[first] = b
        end
        engine.wipe(flat, box)
        for n, op in ipairs(ops) do
            if boxes[n] then keep(steps[#steps - #ops + n], engine.cut(flat, boxes[n])) end
            engine.draw(op, flat, s.doc.size, box)
        end
    end
    local function turn(step, forward)
        if not step then return false end
        if step.what == "crop" then show_all(); if s.on_sharp then s.on_sharp() end; return true end          -- much of the page has changed: as after a zoom
        local b
        if step.patch then
            b = step.patch.box; kept = kept - step.patch.bytes
            engine.swap(flat, step.patch); keep(step, step.patch)
        else
            b = step.what == "clear" and all or engine.box_in(flat, engine.bounds(step.op, s.doc.size))
            if b and forward and step.what == "add" then
                local patch = engine.cut(flat, b)
                engine.draw(step.op, flat, s.doc.size); keep(step, patch)          -- it was the last one, so it lies on top
            elseif b then draw_anew(b) end
        end
        again(b)
        return true
    end
    function s.crop(c)                      -- only this part from now on. Returns true if that is something new. The page draws it
        local old = s.doc.undone
        if not s.doc:cut(c) then return false end
        forget(old)
        return true
    end
    function s.undo() return turn(s.doc:undo()) end
    function s.redo() return turn(s.doc:redo(), true) end

    -- Zoom and move ----------------------------------------------------------------------------------------------------------------------------------------------------
    local function inside()                 -- not further than the edges of the sheet. A side that has room to spare does not move
        local w, h = W * s.z - VW, H * s.z - VH
        s.ox = floor((w > 0 and max(0, min(w, s.ox)) or w / 2) + 0.5)
        s.oy = floor((h > 0 and max(0, min(h, s.oy)) or h) + 0.5)
    end
    local function home() s.ox, s.oy = 0, H - VH; inside() end
    function s.zoom(z)
        if z == s.z then return end
        local cx, cy = VW / 2, VH / 2       -- what is in the middle stays there
        local x, y = (cx + s.ox) / s.z, (cy + s.oy) / s.z
        s.z, s.ox, s.oy = z, x * z - cx, y * z - cy
        if z == 1 then home() else inside() end
        sharp()
    end
    function s.home()                       -- at 100 %, back to where it belongs
        if s.z > 1 then return end
        local x, y = s.ox, s.oy
        home()
        if s.ox ~= x or s.oy ~= y then show_all() end
    end
    function s.drag(x, y)                   -- a finger moves the sheet. Quickly while it goes, sharp when it lifts
        job = nil
        local x0, y0, ox, oy, shown_at = x, y, s.ox, s.oy, ui.now()
        local function to(nx, ny) s.ox, s.oy = ox + x0 - nx, oy + y0 - ny; inside() end
        local function now() if s.z > 1 then quick(); s.below() end; show_all() end
        return { move = function(nx, ny) to(nx, ny); if ui.now() - shown_at > 0.3 then now(); shown_at = ui.now() end end,
            lift = function(nx, ny) to(nx, ny); if s.z == 1 then now(); if s.on_sharp then s.on_sharp() end else sharp() end end }
    end

    -- What lies below, and other drawings ------------------------------------------------------------------------------------------------------------------------
    function s.photo(bytes, w, h) photo = bytes and { bytes = bytes, w = w, h = h } or nil end
    local function lower(layer)             -- paper and photo in this layer
        if photo then engine.trace(layer, photo.bytes, photo.w, photo.h, floor((W - photo.w) / 2), floor((H - photo.h) / 2)) end
        if s.doc.about.paper ~= "plain" then engine.paper(layer, s.doc.about.paper) end
    end
    function s.below()                      -- paper and photo at this zoom and place
        local paper, l = s.doc.about.paper, shown()
        if paper == "plain" and not photo then under, mixed = nil, nil; return end
        if not under or under.w ~= l.w or under.h ~= l.h then under, mixed = engine.layer(l.w, l.h), engine.layer(l.w, l.h) end
        under.z, under.ox, under.oy = l.z, l.ox, l.oy
        engine.wipe(under, engine.whole(under))
        lower(under)
        engine.lay(l, under, mixed.data, mixed.stride, engine.whole(mixed))
    end
    local function load()                   -- the pictures of this drawing, in its size
        if not flat or W ~= s.doc.size.w or H ~= s.doc.size.h then
            W, H = s.doc.size.w, s.doc.size.h
            all, flat = { 0, 0, W, H }, engine.layer(W, H)
            s.flat = flat
        end
        draw_all(flat, all, s.doc.ops)
        make_before(); engine.copy(flat, before, all); s.below()
    end
    function s.set(d)                       -- shows this drawing
        job = nil
        s.doc, s.z, kept, photo = d, 1, 0, nil
        load(); home()
        s.follow()
    end
    function s.room() return { w = VW, h = VH } end                          -- the size of a new drawing
    function s.follow()                     -- an untouched sheet is as large as the room
        if not s.doc:resize(s.room()) then return end
        job, s.z = nil, 1
        load(); home()
        if s.on_size then s.on_size() end
        return true
    end
    function s.loosen()                     -- a stroke or a shape that came to nothing does not fix the size
        s.doc.fixed = nil
        if s.follow() then show_all() end
    end
    function s.window(w, h)                 -- the page has this size now. What was drawn keeps its place on the screen: the window moves at its top
        if w == VW and h - bar == VH then return end
        local more = h - bar - VH
        VW, VH = w, h - bar
        if not s.doc then return end
        s.oy = s.oy - more; inside(); s.follow()
        if s.z == 1 then return end
        job = nil; quick(true); make_before(); s.below()
        ui.after(1, function() if s.z > 1 and not job and not ui.ended then sharp() end end)          -- the page is drawn first
    end
    function s.all()                        -- the whole sheet as it is seen, with what lies below, also outside the crop
        if s.doc.about.paper == "plain" and not photo then return flat end
        local below, out = engine.layer(W, H), engine.layer(W, H)
        lower(below); engine.lay(flat, below, out.data, out.stride, all)
        return out
    end
    function s.picture(with_paper)          -- the sheet as it is saved: cropped
        if not with_paper or s.doc.about.paper == "plain" then return engine.part(flat, s.doc.crop) end
        local paper, out = engine.layer(W, H), engine.layer(W, H)
        engine.paper(paper, s.doc.about.paper); engine.lay(flat, paper, out.data, out.stride, all)
        return engine.part(out, s.doc.crop)
    end
    return s
end
