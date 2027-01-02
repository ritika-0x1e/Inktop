-- The sheet: the picture of the drawing, at 100 % and at the present zoom, and how it gets onto the page. It knows the drawing, but no tools and no buttons.
--   flat     the whole sheet at 100 %. Always up to date: Fill, Save and the small pictures use it
--   view     what the screen shows when zoomed in          before    the shown one as it was before the stroke that is drawn now
--   under    paper and the photo to trace          mixed     the drawing over them, only when there is something below
-- The sheet is as large as the screen, not as the page: its top lies under Amazon's bar. So nothing changes its size when the bars go.
local engine, fill = require("engine"), require("fill")
local floor, min, max = math.floor, math.min, math.max
local BUDGET = 24 * 1048576                 -- for the pictures that Undo keeps. What is older is drawn again from its strokes, which takes longer
return function(ui, win)
    local W, H = ui.screen_size()
    local s = { size = { w = W, h = H }, z = 1, ox = 0, oy = 0, covered = 0 }          -- covered: how much of the screen the bars take at the top
    local flat, view, before = engine.layer(W, H), nil, engine.layer(W, H)
    local under, mixed, photo
    local all = { 0, 0, W, H }
    s.flat = flat
    local function shown() return s.z == 1 and flat or view end
    local function shift() if s.z == 1 then return s.ox, s.oy end; return 0, 0 end          -- from the screen to the shown picture
    function s.top() return H - (win.height or H) end                                       -- where the page begins on the screen
    function s.place(x, y) return (x + s.ox) / s.z, (y + s.top() + s.oy) / s.z end          -- from the page to the sheet
    local function to_page(b) local dx, dy = shift(); return { b[1] - dx, b[2] - dy - s.top(), b[3] - dx, b[4] - dy - s.top() } end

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
            local p = engine.common(to_page(b), { 0, 0, win.width or W, win.height or H })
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
    function s.paint(p, i)                  -- for the part of the page that is the sheet
        local l, dx, dy = under and mixed or shown(), shift()
        dy = dy + s.top()
        local right, bottom = i.x + i.w, i.y + i.h
        local x0, y0, x1, y1 = max(i.x, -dx), max(i.y, -dy), min(right, W - dx), min(bottom, H - dy)          -- where the picture is. Nothing is read outside it, and there it is white
        if x0 >= x1 or y0 >= y1 then return p:box(i.x, i.y, i.w, i.h, { fill = "white" }) end
        p:grey(l.data, l.stride, x0 + dx, y0 + dy, x0, y0, x1 - x0, y1 - y0)
        local function white(x, y, w, h) if w > 0 and h > 0 then p:box(x, y, w, h, { fill = "white" }) end end
        white(i.x, i.y, i.w, y0 - i.y); white(i.x, y1, i.w, bottom - y1)
        white(i.x, y0, x0 - i.x, y1 - y0); white(x1, y0, right - x1, y1 - y0)
    end

    -- The strokes -------------------------------------------------------------------------------------------------------------------------------------------
    local job                               -- the strokes that are still drawn sharp after a zoom: a few at a time, in a layer of their own. One can draw on meanwhile
    local function draw_all(layer, box, ops)
        engine.wipe(layer, box)
        for _, op in ipairs(ops) do engine.draw(op, layer, s.size, box) end
    end
    local function go_on(mine)
        ui.after(5, function()
            if job ~= mine or ui.ended then return end
            if win.drag then return ui.after(100, function() go_on(mine) end) end         -- the finger comes first
            local start = ui.now()
            while job.n <= #job.ops and ui.now() - start < 0.04 do engine.draw(job.ops[job.n], job.layer, s.size); job.n = job.n + 1 end
            if job.n <= #job.ops then return go_on(mine) end
            engine.copy(job.layer, view, all); engine.copy(view, before, all)
            job = nil
            show(all, true)
            if s.on_sharp then s.on_sharp() end
        end)
    end
    local function sharp()                  -- the view anew at this zoom and place: at once from the picture at 100 %, then stroke by stroke
        job = nil
        before.z, before.ox, before.oy = s.z, s.z == 1 and 0 or s.ox, s.z == 1 and 0 or s.oy
        if s.z == 1 then engine.copy(flat, before, all); s.below(); show(all, true); return s.on_sharp and s.on_sharp() end
        view = view or engine.layer(W, H)
        view.z, view.ox, view.oy = s.z, s.ox, s.oy
        engine.preview(flat, view, true); engine.copy(view, before, all); s.below(); show(all, true)
        job = { n = 1, ops = { unpack(s.doc.ops) }, layer = engine.layer(W, H, s.z, s.ox, s.oy) }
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

    function s.begin(op)                    -- a stroke with the finger. Returns add(x, y), away() and lift(), with places on the sheet; lift returns true if there was anything
        local layer = shown()
        before.z, before.ox, before.oy = layer.z, layer.ox, layer.oy
        local live, pts, n = engine.live(op, layer, before, s.size), {}, 0
        local gone, any = true, false
        local function out(list) for _, b in pairs(list) do changed[#changed + 1] = b end end
        local stroke = {}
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
            if not any or not box then return false end
            op.n, op.pts = n, require("ffi").new("int32_t[?]", 2 * n)
            for i = 1, 2 * n do op.pts[i - 1] = pts[i] end
            local patch
            if s.z == 1 then patch = engine.cut(before, box); engine.copy(flat, before, box)
            else
                engine.copy(view, before, box)
                local b = engine.box_in(flat, engine.bounds(op, s.size)) or { 0, 0, 1, 1 }
                patch = engine.cut(flat, b); engine.draw(op, flat, s.size)
            end
            forget(s.doc.undone)
            if job then job.ops[#job.ops + 1] = op end
            keep(s.doc:add(op), patch)
            return true
        end
        return stroke
    end
    function s.put(op)                      -- a finished one: a shape or a fill
        local b = engine.box_in(flat, engine.bounds(op, s.size))
        if not b then return end
        local patch = engine.cut(flat, b)
        engine.draw(op, flat, s.size)
        forget(s.doc.undone)
        if job then job.ops[#job.ops + 1] = op end
        keep(s.doc:add(op), patch)
        if s.z == 1 then engine.copy(flat, before, b); return show(b, true) end
        local c = engine.draw(op, view, s.size)
        engine.copy(view, before, engine.box_in(view, engine.bounds(op, s.size)) or { 0, 0, 0, 0 })
        if c then show(c, true) end
    end
    function s.fill(op, x, y)
        op.area, op.seed = fill.find(flat, x, y)
        s.put(op)
    end
    -- While a shape is dragged: only a thin outline, and only the places along it are drawn again
    function s.outline()
        local layer, old, o = shown(), {}, {}
        before.z, before.ox, before.oy = layer.z, layer.ox, layer.oy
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
                        for k = 0, steps do
                            local x, y = ax + (bx - ax) * k / steps - W / 2, ay + (by - ay) * k / steps - H / 2
                            x, y = (m[1] * x + m[2] * y + W / 2) * layer.z - layer.ox, (m[3] * x + m[4] * y + H / 2) * layer.z - layer.oy
                            for _, d in ipairs({ -3, 3 }) do
                                local cx, cy = floor((x + d) / CELL), floor((y + d) / CELL)
                                local b = engine.common({ cx * CELL, cy * CELL, (cx + 1) * CELL, (cy + 1) * CELL }, all)
                                if b then out[cy * 1000 + cx] = b end
                            end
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
            engine.draw({ tool = "pen", style = "Fineliner", v = 0x44, opacity = 100, w = 2 / s.z, mirror = op.mirror, shape = op.shape }, layer, s.size)
            for k, b in pairs(old) do if not now[k] then changed[#changed + 1] = b end end
            for _, b in pairs(now) do changed[#changed + 1] = b end
            old = now
            show(nil, true)
        end
        function o.stop(quiet)              -- quiet: the real shape comes at once, in the same drawing
            take_away()
            for _, b in pairs(old) do changed[#changed + 1] = b end
            old = {}
            if not quiet then show(nil, true) end
        end
        return o
    end
    function s.under_finger(x, y)           -- the newest line there, for Whole line. Where a spot has erased, there is nothing
        local ops = s.doc.ops
        for n = #ops, 1, -1 do
            if ops[n].tool == "spot" then if engine.hit(ops[n], s.size, x, y, 0) then return nil end
            elseif engine.hit(ops[n], s.size, x, y, 10 / s.z) then return ops[n] end
        end
    end
    function s.erase(op)
        local b = engine.box_in(flat, engine.bounds(op, s.size))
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
        local ops, steps = s.doc.ops, s.doc.steps
        local most = min(#ops, #steps, floor(BUDGET / (1.2 * (box[3] - box[1]) * (box[4] - box[2]))))
        local first = #ops + 1              -- from this stroke on
        local boxes = {}
        while #ops - first + 1 < most do
            local step, op = steps[#steps - #ops + first - 1], ops[first - 1]
            local b = step.what == "add" and step.op == op and not step.patch and engine.box_in(flat, engine.bounds(op, s.size))
            if not b or b[1] < box[1] or b[2] < box[2] or b[3] > box[3] or b[4] > box[4] then break end
            first = first - 1; boxes[first] = b
        end
        engine.wipe(flat, box)
        for n, op in ipairs(ops) do
            if boxes[n] then keep(steps[#steps - #ops + n], engine.cut(flat, boxes[n])) end
            engine.draw(op, flat, s.size, box)
        end
    end
    local function turn(step, forward)
        if not step then return false end
        local b
        if step.patch then
            b = step.patch.box; kept = kept - step.patch.bytes
            engine.swap(flat, step.patch); keep(step, step.patch)
        else
            b = step.what == "clear" and all or engine.box_in(flat, engine.bounds(step.op, s.size))
            if b and forward and step.what == "add" then
                local patch = engine.cut(flat, b)
                engine.draw(step.op, flat, s.size); keep(step, patch)          -- it was the last one, so it lies on top
            elseif b then draw_anew(b) end
        end
        again(b)
        return true
    end
    function s.undo() return turn(s.doc:undo()) end
    function s.redo() return turn(s.doc:redo(), true) end

    -- Zoom and move ----------------------------------------------------------------------------------------------------------------------------------------------------
    local function inside()                 -- not further than the edges of the sheet
        s.ox = floor(max(0, min(W * s.z - W, s.ox)) + 0.5)
        s.oy = floor(max(-s.covered, min(H * s.z - H, s.oy)) + 0.5)
    end
    function s.zoom(z)
        if z == s.z then return end
        local cx, cy = W / 2, (H + s.covered) / 2                         -- what is in the middle stays there
        local x, y = (cx + s.ox) / s.z, (cy + s.oy) / s.z
        s.z, s.ox, s.oy = z, x * z - cx, y * z - cy
        if z == 1 then s.ox, s.oy = 0, 0 end
        inside(); sharp()
    end
    function s.fit()                        -- the bars have come or gone: back inside the limits, which are others now
        local x, y = s.ox, s.oy
        inside()
        if s.ox == x and s.oy == y then return end
        if s.z == 1 then win:redraw(0, 0, win.width, win.height) else sharp() end
    end
    function s.home() if s.z == 1 and s.oy ~= 0 then s.oy = 0; win:redraw(0, 0, win.width, win.height) end end          -- at 100 %, back to where it belongs
    function s.drag(x, y)                   -- a finger moves the sheet. Quickly while it goes, sharp when it lifts
        job = nil
        local x0, y0, ox, oy, shown_at = x, y, s.ox, s.oy, ui.now()
        local function to(nx, ny) s.ox, s.oy = ox + x0 - nx, oy + y0 - ny; inside() end
        local function quick()
            if s.z == 1 then return win:redraw(0, 0, win.width, win.height) end
            view.ox, view.oy = s.ox, s.oy
            engine.preview(flat, view); s.below(); show(all, true)
        end
        return { move = function(nx, ny) to(nx, ny); if ui.now() - shown_at > 0.3 then quick(); shown_at = ui.now() end end,
            lift = function(nx, ny) to(nx, ny); if s.z == 1 then quick(); if s.on_sharp then s.on_sharp() end else sharp() end end }
    end

    -- What lies below, and other drawings ------------------------------------------------------------------------------------------------------------------------
    function s.photo(bytes, w, h) photo = bytes and { bytes = bytes, w = w, h = h } or nil end
    function s.below()                      -- paper and photo at this zoom and place
        local paper = s.doc.about.paper
        if paper == "plain" and not photo then under, mixed = nil, nil; return end
        under, mixed = under or engine.layer(W, H), mixed or engine.layer(W, H)
        under.z, under.ox, under.oy = s.z, s.z == 1 and 0 or s.ox, s.z == 1 and 0 or s.oy
        engine.wipe(under, all)
        if photo then engine.trace(under, photo.bytes, photo.w, photo.h, floor((W - photo.w) / 2), floor((H - photo.h) / 2)) end
        if paper ~= "plain" then engine.paper(under, paper) end
        engine.lay(shown(), under, mixed.data, mixed.stride, all)
    end
    function s.set(d)                       -- shows this drawing
        job = nil
        s.doc, s.z, s.ox, s.oy, kept, photo = d, 1, 0, 0, 0, nil
        before.z, before.ox, before.oy = 1, 0, 0
        draw_all(flat, all, d.ops); engine.copy(flat, before, all); s.below()
    end
    function s.picture(with_paper)          -- the whole sheet as it is saved
        if not with_paper or s.doc.about.paper == "plain" then return flat end
        local paper, out = engine.layer(W, H), engine.layer(W, H)
        engine.paper(paper, s.doc.about.paper); engine.lay(flat, paper, out.data, out.stride, all)
        return out
    end
    return s
end
