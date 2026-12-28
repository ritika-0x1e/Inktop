-- For the tests: writes what is on an Inktop page, and which parts are drawn again, to the file INKTOP_UI_TRACE_TO.
local real_time = os.time                      -- a file "<trace>.shift" with seconds in it plays a changed clock
os.time = function(t)
    if t then return real_time(t) end
    local f = io.open(os.getenv("INKTOP_UI_TRACE_TO") .. ".shift")
    local by = f and tonumber(f:read("*a")) or 0
    if f then f:close() end
    return real_time() + by
end

return function(ui)
    -- Dark mode as measured on the Kindle on 2026-12-28. The display turns round all that is in the screen memory: kindle_screen.look() does that part. And cairo's
    -- copy of a pixmap of about 62 px square or more arrives with its greys turned round, whatever part of it is copied: that is done here, to ui.lua's own GDK.
    -- gdk_draw_drawable, gdk_draw_gray_image and what is drawn with colours arrive unchanged.
    local ffi = require("ffi")
    pcall(ffi.cdef, "void *gdk_gc_new(void *);")
    pcall(ffi.cdef, "void gdk_draw_drawable(void *, void *, void *, int, int, int, int, int, int);")
    ffi.cdef("void gdk_drawable_get_size(void *, int *, int *); void gdk_gc_set_function(void *, int); void gdk_draw_rectangle(void *, void *, int, int, int, int, int);")
    for n = 1, 60 do
        local name, gdk = debug.getupvalue(ui.full_refresh, n)         -- all functions of ui.lua share this one
        if not name then error("ui-trace.lua: ui.full_refresh does not use gdk any more, so the display cannot be imitated") end
        if name == "gdk" then
            local last                      -- cairo needs it until the copy is done
            debug.setupvalue(ui.full_refresh, n, setmetatable({ gdk_cairo_set_source_pixmap = function(cr, pixmap, x, y)
                local w, h = ffi.new("int[1]"), ffi.new("int[1]")
                gdk.gdk_drawable_get_size(pixmap, w, h)
                if ui.inverted and w[0] >= 62 and h[0] >= 62 then
                    if last then ffi.load("libgobject-2.0.so.0").g_object_unref(last) end
                    last = gdk.gdk_pixmap_new(pixmap, w[0], h[0], -1)
                    local gc = gdk.gdk_gc_new(last)
                    gdk.gdk_draw_drawable(last, gc, pixmap, 0, 0, 0, 0, w[0], h[0])
                    gdk.gdk_gc_set_function(gc, 1)                      -- 1: turn round what is there
                    gdk.gdk_draw_rectangle(last, gc, 1, 0, 0, w[0], h[0])
                    ffi.load("libgobject-2.0.so.0").g_object_unref(gc)
                    pixmap = last
                end
                gdk.gdk_cairo_set_source_pixmap(cr, pixmap, x, y)
            end }, { __index = gdk }))
            break
        end
    end
    local speed = tonumber(os.getenv("INKTOP_TEST_SPEED"))            -- a minute passes in 60 / speed seconds
    if speed then
        local clock, start = require("clock"), os.time()
        clock.now = function() return os.date("*t", start + math.floor((ui.now() - (clock.zero or ui.now())) * speed)) end
        clock.zero = ui.now()
        clock.wait = function() return 60000 / speed end
    end
    local file = os.getenv("INKTOP_TEST_CLOCK")                         -- the time stands in this file, as 2026-09-30 23:59
    if file and package.searchpath("clock", package.path) then
        require("clock").now = function()
            local f = io.open(file); local y, m, d, h, min = f:read("*a"):match("(%d+)-(%d+)-(%d+) (%d+):(%d+)"); f:close()
            return os.date("*t", os.time({ year = y, month = m, day = d, hour = h, min = min }))
        end
    end
    local path = os.getenv("INKTOP_UI_TRACE_TO")
    local function off() local f = io.open(path .. ".off"); if f then f:close() end; return f end          -- while times are measured, tests/measure-typing.py
    ui.hooks.placed = function(w)
        if off() then return end
        local path = w.popup and path .. ".popup" or path
        local f = io.open(path .. ".new", "w")
        for _, i in ipairs(w.items) do
            if i.free then f:write("free\t", (i.key or ""):gsub("[\t\n]", " "), "\t", i.x + i.w / 2, "\t", i.y + i.h / 2, "\t", i.fn and "tap" or "", "\n")
            else f:write("text\t", i.label or "picture", i.value and "\t" .. i.value or "", "\n") end
        end
        for _, b in ipairs(w.buttons) do f:write(b.off and "off\t" or "button\t", b.label, "\t", b.x + b.w / 2, "\t", b.y + b.h / 2, "\n") end
        local first
        for _, b in ipairs(w.buttons) do first = math.min(first or b.y, b.y) end
        f:write("room\t", (first or w.height) - (w.content_end or 0), "\n")
        local spare = 999
        for _, b in ipairs(w.buttons) do spare = math.min(spare, b.w - b.text_w) end
        f:write("spare\t", spare, "\n")
        for _, h in ipairs(w.items) do      -- the Home button: where it is, and what it touches. A picture on the whole page may lie below it
            if h.home_button then
                f:write("home\t", h.x, " ", h.y, " ", h.w, " ", h.h, "\n")
                for _, i in ipairs(w.items) do
                    local below = i.home_button or (i.key or ""):find("^picture ") or (i.key or ""):find("^found ")
                    if not below and i.x < h.x + h.w and i.x + i.w > h.x and i.y < h.y + h.h and i.y + i.h > h.y then f:write("overlap\t", i.key or i.label or "picture", "\n") end
                end
            end
        end
        for _, i in ipairs(w.items) do if i.fn and not i.free then f:write("tap\t", i.label, "\t", i.x + i.w / 2, "\t", i.y + i.h / 2, "\n") end end
        f:close(); os.rename(path .. ".new", path)
    end
    ui.hooks.drawn = function(w, a)
        if w.unseen or off() then return end             -- the window manager has not shown the page: this drawing reaches nobody
        local f = io.open(path .. (w.popup and ".popup.drawn" or ".drawn"), "a"); f:write(string.format("%d %d %d %d\n", a.x, a.y, a.width, a.height)); f:close()
    end
end
