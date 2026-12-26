-- Inktop's window base: pages and popups with text and buttons, drawn with GTK 2.
-- Screens use only the functions returned here, never GTK itself, so the drawing can be replaced later.
-- So far it holds what Remote needs.
local ffi = require("ffi")
local style = require("style")
jit.off()                                   -- GTK calls back into Lua, which compiled code does not allow. Drawing is light

ffi.cdef[[
typedef struct { int x, y, width, height; } GdkRectangle;
typedef struct { int type; void *window; signed char send_event; unsigned int time; double x, y; double *axes; unsigned int state, button; } GdkEventButton;
typedef struct { int type; void *window; signed char send_event; GdkRectangle area; void *region; int count; } GdkEventExpose;
int gtk_init_check(int *, char ***);
void *gtk_window_new(int);
void gtk_window_set_title(void *, const char *);
void gtk_window_set_decorated(void *, int);
void gtk_window_set_default_size(void *, int, int);
void gtk_window_set_resizable(void *, int);
void gtk_window_maximize(void *);
void gtk_window_set_type_hint(void *, int);
void gtk_widget_set_size_request(void *, int, int);
void gtk_widget_set_app_paintable(void *, int);
void gtk_widget_add_events(void *, int);
void gtk_widget_show(void *);
void gtk_widget_queue_draw_area(void *, int, int, int, int);
void *gtk_widget_get_window(void *);
void gdk_window_get_geometry(void *, int *, int *, int *, int *, int *);
void gdk_flush(void);
void *cairo_image_surface_create(int, int, int);
void *cairo_create(void *);
void cairo_surface_destroy(void *);
void gtk_main(void);
void gtk_main_quit(void);
void *gdk_cairo_create(void *);
void gdk_window_process_all_updates(void);
void *gdk_display_get_default(void);
void gdk_display_sync(void *);
int gdk_screen_width(void);
int gdk_screen_height(void);
unsigned long g_signal_connect_data(void *, const char *, void *, void *, void *, int);
unsigned int g_timeout_add(unsigned int, int (*)(void *), void *);
void g_object_unref(void *);
void cairo_destroy(void *);
void cairo_rectangle(void *, double, double, double, double);
void cairo_clip(void *);
void cairo_save(void *);
void cairo_restore(void *);
void cairo_set_source_rgb(void *, double, double, double);
void cairo_set_line_width(void *, double);
void cairo_paint(void *);
void cairo_fill_preserve(void *);
void cairo_fill(void *);
void cairo_stroke(void *);
void cairo_new_path(void *);
void cairo_close_path(void *);
void cairo_arc(void *, double, double, double, double, double);
void cairo_move_to(void *, double, double);
void *pango_cairo_create_layout(void *);
void pango_cairo_show_layout(void *, void *);
void pango_layout_set_text(void *, const char *, int);
void pango_layout_set_width(void *, int);
void pango_layout_set_wrap(void *, int);
void pango_layout_set_ellipsize(void *, int);
void pango_layout_set_font_description(void *, void *);
void pango_layout_get_pixel_size(void *, int *, int *);
void *pango_font_description_from_string(const char *);
void pango_font_description_set_absolute_size(void *, double);
void pango_font_description_set_weight(void *, int);
void pango_font_description_free(void *);
]]
local gtk, gdk = ffi.load("libgtk-x11-2.0.so.0"), ffi.load("libgdk-x11-2.0.so.0")
local gobject, glib = ffi.load("libgobject-2.0.so.0"), ffi.load("libglib-2.0.so.0")
local cairo, pango = ffi.load("libcairo.so.2"), ffi.load("libpango-1.0.so.0")
local pangocairo = ffi.load("libpangocairo-1.0.so.0")

if gtk.gtk_init_check(nil, nil) == 0 then error("No screen to draw on (DISPLAY=" .. tostring(os.getenv("DISPLAY")) .. ")") end
local scale = gdk.gdk_screen_width() / style.screen_width
local function px(n) return math.floor(n * scale + 0.5) end

local ui = { hooks = {}, colours = style.light }                   -- hooks: tests can watch taps and drawing
local function hook(name, ...) if ui.hooks[name] then ui.hooks[name](...) end end

-- Callbacks have to stay referenced for as long as GTK may call them.
local kept = {}
local function connect(widget, signal, kind, fn)
    local cb = ffi.cast(kind, function(...)
        local ok, result = xpcall(fn, debug.traceback, ...)
        if ok then return result and 1 or 0 end
        io.stderr:write(tostring(result), "\n")
        os.exit(1)                          -- a broken window must close, not stay and swallow touches
    end)
    kept[#kept + 1] = cb
    gobject.g_signal_connect_data(widget, signal, ffi.cast("void *", cb), nil, nil, 0)
end

local waiting, timer = {}, nil
function ui.after(ms, fn)
    timer = timer or ffi.cast("int (*)(void *)", function(id)
        id = tonumber(ffi.cast("intptr_t", id))
        local f = waiting[id]; waiting[id] = nil
        local ok, err = xpcall(f, debug.traceback)
        if not ok then io.stderr:write(tostring(err), "\n"); os.exit(1) end
        return 0
    end)
    local id = #waiting + 1
    while waiting[id] do id = id + 1 end
    waiting[id] = fn
    glib.g_timeout_add(ms, timer, ffi.cast("void *", ffi.cast("intptr_t", id)))
end

local function with_layout(cr, item, fn)
    local font = pango.pango_font_description_from_string(item.mono and style.mono or style.font)
    pango.pango_font_description_set_absolute_size(font, px(item.size) * 1024)
    pango.pango_font_description_set_weight(font, item.bold and 700 or 400)
    local layout = pangocairo.pango_cairo_create_layout(cr)
    pango.pango_layout_set_font_description(layout, font)
    if item.wrap or item.cut then pango.pango_layout_set_width(layout, item.w * 1024) end
    if item.wrap then pango.pango_layout_set_wrap(layout, 2) end            -- between words, or inside one that is too long
    if item.cut then pango.pango_layout_set_ellipsize(layout, 3) end        -- one line, "..." at its end
    pango.pango_layout_set_text(layout, item.label, -1)
    local w, h = ffi.new("int[1]"), ffi.new("int[1]")
    pango.pango_layout_get_pixel_size(layout, w, h)
    fn(layout, w[0], h[0])
    gobject.g_object_unref(layout)
    pango.pango_font_description_free(font)
end

local function rounded(cr, x, y, w, h, r)
    cairo.cairo_new_path(cr)
    cairo.cairo_arc(cr, x + w - r, y + r, r, -math.pi / 2, 0)
    cairo.cairo_arc(cr, x + w - r, y + h - r, r, 0, math.pi / 2)
    cairo.cairo_arc(cr, x + r, y + h - r, r, math.pi / 2, math.pi)
    cairo.cairo_arc(cr, x + r, y + r, r, math.pi, 3 * math.pi / 2)
    cairo.cairo_close_path(cr)
end

local function ink(cr, role) local v = ui.colours[role]; cairo.cairo_set_source_rgb(cr, v, v, v) end

local function draw_button(cr, b)
    local line = px(style.line)
    rounded(cr, b.x + line / 2, b.y + line / 2, b.w - line, b.h - line, px(style.corner))
    local filled = (b.main and not b.pressed) or (b.pressed and not b.main)          -- a tap inverts it
    ink(cr, filled and "main" or "page"); cairo.cairo_fill_preserve(cr)
    ink(cr, "border"); cairo.cairo_set_line_width(cr, line); cairo.cairo_stroke(cr)
    ink(cr, filled and "main_text" or "text")
    with_layout(cr, b, function(layout, w, h)
        cairo.cairo_move_to(cr, b.x + math.floor((b.w - w) / 2), b.y + math.floor((b.h - h) / 2))
        pangocairo.pango_cairo_show_layout(cr, layout)
    end)
end

local window = {}
window.__index = window

local function add(list, item) list[#list + 1] = item end
function window:title(label) add(self.items, { label = label, size = style.title, bold = true, wrap = true }) end
function window:text(label) add(self.items, { label = label, size = style.text, wrap = true }) end
function window:small(label) add(self.items, { label = label, size = style.small, wrap = true }) end
function window:command(label) add(self.items, { label = label, size = style.text, wrap = true, mono = true }) end
function window:row(name, value, fn) add(self.items, { label = name, value = value, size = style.text, fn = fn }) end     -- a status row; with fn it can be tapped
-- A picture. draw(paint) calls paint.box(x, y, w, h, grey) and paint.disc(x, y, radius, grey) with grey from 0 black to 1 white.
-- keep: stays the right way round when the screen is inverted for dark mode.
function window:picture(width, height, keep, draw) add(self.items, { picture = draw, w0 = width, h0 = height, keep = keep }) end
function window:button(label, fn) add(self.buttons, { label = label, size = style.text, fn = fn }) end       -- in the bottom bar, from the left
function window:main(label, fn) add(self.buttons, { label = label, size = style.text, fn = fn, main = true }) end    -- the same, filled

local ruler                                 -- a drawing nobody sees, to measure text with
function window:place(width, height)        -- where everything goes, in this size of window
    self.width, self.height = width, height
    ruler = ruler or cairo.cairo_create(cairo.cairo_image_surface_create(2, 1, 1))
    local m, gap, y = px(style.margin), px(style.gap), px(style.margin)
    for n, item in ipairs(self.items) do
        if not item.value and n > 1 and self.items[n - 1].value then y = y + gap end       -- after the last of the rows
        item.x, item.y, item.w = m, y, width - 2 * m
        if item.picture then item.h = px(item.h0); y = y + item.h + gap
        elseif item.value then item.h = px(style.row); y = y + item.h       -- rows stand close together
        else with_layout(ruler, item, function(_, _, h) item.h = h end); y = y + item.h + gap end
    end
    self.content_end = y - gap
    for _, b in ipairs(self.buttons) do with_layout(ruler, b, function(_, w) b.text_w = w end) end
    -- The bottom bar: one button keeps its own width, more of them share the whole width equally.
    local h, x, count, between = px(style.bar) - px(16), m, #self.buttons, px(style.margin) / 2
    for _, b in ipairs(self.buttons) do
        b.x, b.y, b.h = x, height - (self.popup and m + h or px(style.bar)), h
        b.w = count == 1 and px(style.bar_button) or math.floor((width - 2 * m - (count - 1) * between) / count)
        x = x + b.w + between
    end
    hook("placed", self)
end

local function looks(self)                  -- what is on the page and where, as text, to find out what a change really changed
    local list = {}
    for _, group in ipairs({ self.items, self.buttons }) do
        for _, i in ipairs(group) do
            if i.y then
                local key = table.concat({ i.x, i.y, i.w, i.h, i.size or "", tostring(i.mono), tostring(i.bold), tostring(i.main),
                    i.value or "", i.label or tostring(i) }, "|")
                list[key] = i
            end
        end
    end
    return list
end

local function tappable(self)
    local list = {}
    for _, i in ipairs(self.items) do if i.fn then list[#list + 1] = i end end
    for _, b in ipairs(self.buttons) do list[#list + 1] = b end
    return list
end
function window:settle(ms)                  -- no taps for a moment: a finger on its way must not hit something that has just appeared
    self.unsettled = (self.unsettled or 0) + 1
    ui.after(ms, function() self.unsettled = self.unsettled - 1 end)
end

-- Shows something else in the same window. build(window) adds the parts again; only what differs is drawn again.
function window:change(build)
    local before, old = looks(self), tappable(self)
    for key, i in pairs(before) do before[key] = { x = i.x, y = i.y, w = i.w, h = i.h } end
    self.items, self.buttons = {}, {}
    build(self)
    local same = 0
    for _, group in ipairs({ self.items, self.buttons }) do
        for n, b in ipairs(group) do        -- what does the same when tapped stays the same one, also under a finger
            for _, o in ipairs(b.fn and old or {}) do
                if o.fn == b.fn and o.main == b.main and (o.value == nil) == (b.value == nil) then
                    o.label, o.value = b.label, b.value; group[n] = o; same = same + 1; break
                end
            end
        end
    end
    if not self.width then return end       -- not open yet
    self:place(self.width, self.height)
    if same ~= #tappable(self) or same ~= #old then self:settle(style.settle) end
    local after = looks(self)
    local function redraw(r) gtk.gtk_widget_queue_draw_area(self.widget, r.x, r.y, r.w, r.h) end
    for key, r in pairs(before) do if not after[key] then redraw(r) end end
    for key, r in pairs(after) do if not before[key] then redraw(r) end end
end

function window:draw(area, cr)
    cr = cr or gdk.gdk_cairo_create(gtk.gtk_widget_get_window(self.widget))
    cairo.cairo_rectangle(cr, area.x, area.y, area.width, area.height); cairo.cairo_clip(cr)
    ink(cr, "page"); cairo.cairo_paint(cr)
    if self.popup then
        local b = px(style.popup_border)
        ink(cr, "border"); cairo.cairo_set_line_width(cr, b)
        cairo.cairo_rectangle(cr, b / 2, b / 2, self.width - b, self.height - b); cairo.cairo_stroke(cr)
    end
    for _, item in ipairs(self.items) do
        local y = item.y
        if y >= area.y + area.height or y + item.h <= area.y then           -- outside the part to draw
        elseif item.picture then
            local function grey(v) if item.keep and ui.inverted then v = 1 - v end; cairo.cairo_set_source_rgb(cr, v, v, v) end
            cairo.cairo_save(cr)
            cairo.cairo_new_path(cr); cairo.cairo_rectangle(cr, item.x, y, item.w, item.h); cairo.cairo_clip(cr)
            item.picture({
                box = function(x, y2, w, h, v) grey(v); cairo.cairo_rectangle(cr, item.x + px(x), y + px(y2), px(w), px(h)); cairo.cairo_fill(cr) end,
                disc = function(x, y2, r, v) grey(v); cairo.cairo_new_path(cr); cairo.cairo_arc(cr, item.x + px(x), y + px(y2), px(r), 0, 2 * math.pi); cairo.cairo_fill(cr) end,
            })
            cairo.cairo_restore(cr)
        elseif item.value then              -- name on the left, value on the right, a line below
            if item.pressed then ink(cr, "main"); cairo.cairo_new_path(cr); cairo.cairo_rectangle(cr, item.x, y, item.w, item.h); cairo.cairo_fill(cr) end
            ink(cr, item.pressed and "main_text" or "text")
            local used = 0
            with_layout(cr, item, function(layout, w, h)
                used = w
                cairo.cairo_move_to(cr, item.x, y + math.floor((item.h - h) / 2)); pangocairo.pango_cairo_show_layout(cr, layout)
            end)
            local room = item.w - used - px(style.gap)
            with_layout(cr, { label = item.value, size = item.size, bold = true, cut = true, w = room }, function(layout, w, h)
                cairo.cairo_move_to(cr, item.x + item.w - w, y + math.floor((item.h - h) / 2)); pangocairo.pango_cairo_show_layout(cr, layout)
            end)
            ink(cr, "border"); cairo.cairo_new_path(cr)
            cairo.cairo_rectangle(cr, item.x, y + item.h - px(style.line), item.w, px(style.line)); cairo.cairo_fill(cr)
        else with_layout(cr, item, function(layout)
            ink(cr, "text"); cairo.cairo_move_to(cr, item.x, y)
            pangocairo.pango_cairo_show_layout(cr, layout)
        end) end
    end
    for _, b in ipairs(self.buttons) do
        if b.y < area.y + area.height and b.x < area.x + area.width and b.y + b.h > area.y and b.x + b.w > area.x then draw_button(cr, b) end
    end
    cairo.cairo_destroy(cr)
end

function window:at(x, y)
    for _, b in ipairs(tappable(self)) do
        if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then return b end
    end
end

function window:invert(b, pressed)          -- draw it now, not when GTK gets round to it
    b.pressed = pressed
    gtk.gtk_widget_queue_draw_area(self.widget, b.x, b.y, b.w, b.h)
    gdk.gdk_window_process_all_updates()
    gdk.gdk_display_sync(gdk.gdk_display_get_default())
end

function window:show()
    local w = gtk.gtk_window_new(0)
    self.widget = w
    gtk.gtk_window_set_title(w, self.name)
    gtk.gtk_window_set_decorated(w, 0)
    gtk.gtk_widget_set_app_paintable(w, 1)
    gtk.gtk_widget_add_events(w, 256 + 512)                             -- button press and release
    if self.popup then
        gtk.gtk_window_set_type_hint(w, 1)                              -- dialog
        gtk.gtk_widget_set_size_request(w, px(style.popup_width), px(self.popup))
        gtk.gtk_window_set_resizable(w, 0)
    else
        gtk.gtk_window_set_default_size(w, gdk.gdk_screen_width(), gdk.gdk_screen_height())
        gtk.gtk_window_maximize(w)                                      -- the window manager leaves room for the status bar
    end
    -- The window manager moves a page below the status bar and shortens it, sometimes after the first drawing. Making a window smaller
    -- does not cause a redraw by itself, so ask for one, or the bottom bar stays below the edge of the screen.
    connect(w, "size-allocate", "int (*)(void *, GdkRectangle *, void *)", function(_, size)
        if size.width ~= self.width or size.height ~= self.height then
            self:place(size.width, size.height)
            hook("sized", self)
            gtk.gtk_widget_queue_draw_area(w, 0, 0, size.width, size.height)
        end
    end)
    connect(w, "expose-event", "int (*)(void *, GdkEventExpose *, void *)", function(_, e)
        if not self.shown then
            -- By now the window has its real size, but GTK has not heard of it yet. Ask, so that the page is not drawn twice.
            local width, height = ffi.new("int[1]"), ffi.new("int[1]")
            gdk.gdk_window_get_geometry(gtk.gtk_widget_get_window(w), nil, nil, width, height, nil)
            self:place(width[0], height[0])
            hook("exposed", self)
        end
        self:draw(e.area)
        hook("drawn", self, e.area)
        if not self.shown then
            self.shown = true
            if self.popup then self:settle(2 * style.settle) end    -- it comes unasked, perhaps under a finger
            ui.after(1, function() gdk.gdk_display_sync(gdk.gdk_display_get_default()); hook("shown", self) end)
        end
        return true
    end)
    connect(w, "button-press-event", "int (*)(void *, GdkEventButton *, void *)", function(_, e)
        if e.type ~= 4 or self.closing or not self.shown or (self.unsettled or 0) > 0 then return true end        -- 4: a first press, not a double tap
        local b = self:at(e.x, e.y)
        hook("touch", self, e.x, e.y, e.time, b)
        if b then self.down = b; self:invert(b, true); hook("inverted", self, b) end
        return true
    end)
    connect(w, "button-release-event", "int (*)(void *, GdkEventButton *, void *)", function(_, e)
        local b = self.down
        if not b then return true end
        self.down = nil
        if self:at(e.x, e.y) == b then
            self.closing = true
            ui.after(150, function()                                    -- long enough to see the button invert
                self.closing = false
                for _, now in ipairs(tappable(self)) do if now == b then b.fn(); break end end        -- unless it has gone meanwhile
                if b.pressed and not ui.ended then self:invert(b, false) end
            end)
        else
            self:invert(b, false)                                       -- slid off: nothing happens
        end
        return true
    end)
    connect(w, "delete-event", "int (*)(void *, void *, void *)", function() ui.quit(); return true end)
    gtk.gtk_widget_show(w)
    gdk.gdk_flush()
    -- While the window manager prepares the window, draw once out of sight: that loads the fonts, the slowest part of a first drawing.
    local surface = cairo.cairo_image_surface_create(2, self.width, self.height)        -- 2: one byte a pixel
    self:draw({ x = 0, y = 0, width = self.width, height = self.height }, cairo.cairo_create(surface))
    cairo.cairo_surface_destroy(surface)
    hook("ready", self)
end

-- The window manager reads the title: layer, role, which of Amazon's bars to keep, id.
function ui.page(title)
    local win = setmetatable({ name = "L:A_N:application_PC:T_ID:org.inktop.page", items = {}, buttons = {} }, window)
    if title then win:title(title) end
    return win
end
function ui.popup(title, height)            -- modal: the window below gets no touches
    return setmetatable({ name = "L:D_N:dialog_M:true_ID:org.inktop.popup", popup = height,
        items = { { label = title, size = style.title, bold = true, wrap = true } }, buttons = {} }, window)
end
-- Dark mode. Amazon's window manager keeps it in epdcMode: "Y8" is normal.
function ui.read_dark_mode()
    local p = io.popen("lipc-get-prop com.lab126.winmgr epdcMode 2>/dev/null")
    local value = p and p:read("*l") or ""
    if p then p:close() end
    return value ~= "" and value ~= "Y8", value
end
function ui.set_inverted(inverted, win)     -- the screen itself inverts text and buttons; only kept pictures are drawn again
    ui.inverted = inverted
    if win and win.widget and win.width then gtk.gtk_widget_queue_draw_area(win.widget, 0, 0, win.width, win.height) end
end
function ui.run() gtk.gtk_main() end
function ui.quit() ui.ended = true; gtk.gtk_main_quit() end
return ui
