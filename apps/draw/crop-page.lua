-- The page Crop: the whole sheet, and the frame around the part that stays. The frame itself is in lib/frame.lua, which the Gallery uses too.
local frame, look = require("frame"), require("look")
local MARGIN, LOW = 48, 110                 -- free around the picture; how high the box at the bottom is
return function(ui, win, boxes, o)          -- o: picture (a layer), now (the present crop, or nil), change(), back(), done(frame)
    local px, page = ui.px, {}
    local view, wide, high, turn = nil, 0, 0, 0
    local shape = "Free"
    local SHAPES = { { "Free", "Free" }, { "Screen", "Screen" }, { "Square", "Square" } }
    local function ratio() if shape == "Free" then return nil elseif shape == "Square" then return 1 end; local w, h = ui.screen_size(); return w / h end
    local function choose(s) shape = s; view.frame:shape(ratio()); view.show(); o.change() end
    local function all() shape = "Free"; view.frame:reset(); view.show(); o.change() end
    local function done() o.done(view.frame) end
    function page.stop() if view then view.gone = true end end
    function page.bar(w)
        boxes.part(w, 0, 0, 1072, look.bar, { key = "bar", paint = function(p, X, Y, W, H) p:box(X, Y, W, H, { fill = "bar" }) end })
        boxes.button(w, 16, 10, 170, 68, "Cancel", o.back)
        boxes.part(w, 336, 10, 400, 68, { key = "title Crop", paint = function(p, X, Y, W, H) p:text({ label = "Crop", size = 34, bold = true, role = "words", align = "center", x = X, y = Y, w = W, h = H }) end })
        boxes.button(w, 886, 10, 170, 68, "Done", done, { main = true })
    end
    function page.compose(w, width, height)
        local low = height / ui.scale - 16 - LOW          -- where the box at the bottom begins
        local room = { x = 0, y = px(look.bar), w = width, h = px(low - 8) - px(look.bar) }
        if not view or width ~= wide or height ~= high then          -- the window got another size: the frame stays the same
            local now = view and view.frame or o.now
            if view then view.gone = true end
            wide, high, turn = width, height, turn + 1
            view = frame.view(ui, win, { w = o.picture.w, h = o.picture.h, data = o.picture.data, stride = o.picture.stride, dw = o.picture.w, dh = o.picture.h,
                at = frame.fit(o.picture.w, o.picture.h, room, px(MARGIN)), now = now, around = "around" })
            view.frame.ratio = ratio()
        end
        boxes.part(w, 0, low - 8, 1072, LOW + 24, { key = "below", paint = function(p, X, Y, W, H) p:box(X, Y, W, H, { fill = "around" }) end })
        w:put({ x = room.x, y = room.y, w = room.w, h = room.h, key = "crop " .. turn, plain = true, grab = view.grab, paint = view.paint })
        local closes = boxes.box(w, "crop", 16, low, 1040, LOW)
        boxes.choice(w, low + 20, "Shape", SHAPES, shape, choose, { look.left, 702 })
        boxes.button(w, 714, low + 20, look.right - 714, 70, "Whole picture", all)
        closes()
    end
    return page
end
