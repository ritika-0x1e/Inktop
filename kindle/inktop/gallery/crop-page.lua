-- Cutting out a part of a picture: the frame is set on the page, and Save copy then makes one copy of what is inside. The picture itself stays as it is.
-- o: photo, width and height (as the picture is shown, after the camera's orientation), icon, change, cancel, save(frame)
local ffi = require("ffi")
local kindle, list, frame = require("kindle"), require("list"), require("frame")
local MARGIN = 48                           -- free around the picture, so that a finger reaches every edge
return function(ui, win, o)
    local px = ui.px
    local view, file = { steady = true }, kindle.here .. "/crop"
    local job, problem, grey, shown, wide, high, ended = nil, nil, nil, nil, 0, 0, false          -- grey: the picture in bytes; shown: the part of the page with it
    local shape, turn = "Free", 0
    local function ratio() if shape == "Free" then return nil elseif shape == "Square" then return 1 end; local w, h = ui.screen_size(); return w / h end
    local function room(width, height)
        local top = px(ui.style.head) + px(3)
        return { x = 0, y = top, w = width, h = height - px(ui.style.foot) - top }
    end
    function view.start()
        local r = room(win.width, win.height)
        job = kindle.picture(o.photo.path, file, r.w - 2 * px(MARGIN), r.h - 2 * px(MARGIN), "fit", function(code)
            job = nil
            if ended then return os.remove(file) end
            local w, h = ui.picture_size(file)
            local text = code == 0 and w and kindle.read(file)
            os.remove(file)
            if text and #text > w * h then grey = { text = text, data = ffi.cast("const uint8_t *", text) + #text - w * h, w = w, h = h }
            else problem = code == 3 and "This picture is too large to crop here." or "This picture cannot be shown." end
            o.change()
        end)
        if not job then problem = "This picture cannot be shown."; o.change() end
    end
    local function finish(fn) return function() ended = true; if shown then shown.gone = true end; if job then kindle.stop(job) end; os.remove(file); os.remove(file .. ".new"); fn() end end
    local cancel, save = finish(o.cancel), finish(function() o.save(shown.frame) end)
    local function choose(s) return function() shape = s; if shown then shown.frame:shape(ratio()); shown.show() end; o.change() end end
    local free, screen, square = choose("Free"), choose("Screen"), choose("Square")
    local was = true                        -- is the frame the whole picture? Only then does anything else on the page change
    local function lifted() if shown.frame:whole() ~= was then o.change() end end
    local function touch() end              -- with it the part stays the same one for ui.lua, also when a button changes
    function view.compose(w, width, height)
        local top = list.head(ui, w, "Crop", width, o.icon, nil, o.photo.name)
        if problem or not grey then list.text(ui, w, problem or "Loading...", top + px(32), width)
        else
            local r = room(width, height)
            if not shown or wide ~= width or high ~= height then          -- the window got another size: the frame stays the same
                local now = shown and shown.frame
                if shown then shown.gone = true end
                wide, high, turn = width, height, turn + 1
                shown = frame.view(ui, win, { w = o.width, h = o.height, data = grey.data, stride = grey.w, dw = grey.w, dh = grey.h, at = frame.fit(o.width, o.height, r, px(MARGIN)), now = now, around = "page", changed = lifted })
                shown.frame.ratio = ratio()
            end
            w:put({ x = r.x, y = r.y, w = r.w, h = r.h, key = "crop " .. turn, plain = true, fn = touch, grab = shown.grab, paint = shown.paint })
        end
        w:button("Cancel", cancel)
        if problem then return end
        w:one_of("Free", free, shape == "Free"); w:one_of("Screen", screen, shape == "Screen"); w:one_of("Square", square, shape == "Square")
        was = not shown or shown.frame:whole()
        if was then w:off("Save copy") else w:main("Save copy", save) end
    end
    function view.where() return shown and 1 end           -- these two for lib/glass.lua
    function view.loading() return not problem and not shown end
    return view
end
