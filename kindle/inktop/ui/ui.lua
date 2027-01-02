-- Inktop's window base: pages and popups with text and buttons, drawn with GTK 2.
-- Screens use only the functions returned here, never GTK itself, so the drawing can be replaced later.
-- Remote uses titles, texts, rows and buttons. The home and later screens also place parts freely, see window:put.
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
unsigned int gtk_get_current_event_time(void);
int gtk_get_current_event_state(int *);
void gtk_window_set_type_hint(void *, int);
void gtk_widget_set_size_request(void *, int, int);
void gtk_widget_set_app_paintable(void *, int);
void gtk_widget_add_events(void *, int);
void gtk_widget_show(void *);
void gtk_widget_queue_draw_area(void *, int, int, int, int);
void *gtk_widget_get_window(void *);
void gdk_window_get_geometry(void *, int *, int *, int *, int *, int *);
int gdk_window_get_origin(void *, int *, int *);
typedef struct { int x, y, width, height; } inktop_rectangle;
void pango_layout_get_pixel_extents(void *, inktop_rectangle *, inktop_rectangle *);
void gdk_flush(void);
void *cairo_image_surface_create(int, int, int);
void *cairo_create(void *);
void cairo_surface_destroy(void *);
void cairo_surface_flush(void *);
unsigned char *cairo_image_surface_get_data(void *);
int cairo_image_surface_get_stride(void *);
void gtk_main(void);
void gtk_main_quit(void);
void *gdk_cairo_create(void *);
void gdk_window_process_all_updates(void);
void *gdk_display_get_default(void);
void gdk_display_sync(void *);
void gdk_display_flush(void *);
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
void cairo_line_to(void *, double, double);
void cairo_curve_to(void *, double, double, double, double, double, double);
void cairo_translate(void *, double, double);
void cairo_scale(void *, double, double);
void cairo_set_line_cap(void *, int);
void cairo_set_line_join(void *, int);
void gtk_widget_hide(void *);
void gtk_widget_destroy(void *);
void *gdk_pixmap_new(void *, int, int, int);
void *gdk_gc_new(void *);
void gdk_draw_drawable(void *, void *, void *, int, int, int, int, int, int);
void *cairo_get_target(void *);
void cairo_surface_mark_dirty(void *);
void gdk_draw_gray_image(void *, void *, int, int, int, int, int, const char *, int);
int gdk_input_add(int, int, void (*)(void *, int, int), void *);
typedef struct { int type; void *window; signed char send_event; int state; } GdkEventVisibility;
void cairo_set_dash(void *, const double *, int, double);
void cairo_set_antialias(void *, int);
void cairo_set_source_rgba(void *, double, double, double, double);
void pango_cairo_layout_path(void *, void *);
void *cairo_image_surface_create_for_data(void *, int, int, int, int);
void cairo_mask_surface(void *, void *, double, double);
int gdk_region_rect_in(void *, GdkRectangle *);
typedef struct { long sec, nsec; } inktop_time;
int clock_gettime(int, void *);
long read(int, void *, size_t);
void gdk_input_remove(int);
int g_spawn_async_with_pipes(const char *, char **, char **, int, void *, void *, int *, int *, int *, int *, void **);
unsigned int g_unix_signal_add(int, int (*)(void *), void *);
void *g_dir_open(const char *, unsigned int, void **);
const char *g_dir_read_name(void *);
void g_dir_close(void *);
int kill(int, int);
int getpid(void);
int close(int);
int usleep(unsigned int);
int fcntl(int, int, ...);
int open(const char *, int, ...);
int ioctl(int, unsigned long, ...);
int setenv(const char *, const char *, int);
typedef struct { uint32_t top, left, width, height, waveform, mode, marker; int temperature; uint32_t flags; int dither, bits; uint32_t other[7], black_white, grey; } inktop_refresh;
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
local function connect(widget, signal, kind, fn, list)
    local cb = ffi.cast(kind, function(...)
        local ok, result = xpcall(fn, debug.traceback, ...)
        if ok then return result and 1 or 0 end
        io.stderr:write(tostring(result), "\n")
        os.exit(1)                          -- a broken window must close, not stay and swallow touches
    end)
    list = list or kept
    list[#list + 1] = cb
    gobject.g_signal_connect_data(widget, signal, ffi.cast("void *", cb), nil, nil, 0)
end

local connect_to = connect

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

-- Staying and ending ----------------------------------------------------------------------------------------------------
-- A page nobody can see must not work, and one that nobody can come back to must not stay. For every page but the home, which says win.home
-- and has its own ways: home.sh keeps it to one, and it stays on purpose while it is covered or hidden.
--   Its window is destroyed by something else: it ends, see window:show.
--   It is opened again: the older copy ends first, see only_one.
--   The home that opened it is gone, and it is covered: it ends, see look_for_home. A page in front stays.
--   Covered, or the Kindle is locked: what runs with ui.every rests, and catches up afterwards.
-- "Hidden for a while" does not end a page: whether a lock screen also hides windows is not known, and that must never cost what was typed.
local main_page                             -- the window of this program that is a page
local locked, repeats, lock_watched = false, {}, false

local function proc(pid, what) local f = io.open("/proc/" .. pid .. "/" .. what, "rb"); local text = f and f:read("*a"); if f then f:close() end; return text or "" end
local function start_of(pid)                -- process numbers are used again; together with the start time they are not
    local n = 2
    for v in (proc(pid, "stat"):match("^.*%) (.*)$") or ""):gmatch("%S+") do n = n + 1; if n == 22 then return tonumber(v) end end
end
local function spawn(script)                -- a shell script beside the page. Returns the ends of its input and its output
    local c = ffi.new("char *[4]", { ffi.cast("char *", "sh"), ffi.cast("char *", "-c"), ffi.cast("char *", script), nil })
    local into, from = ffi.new("int[1]"), ffi.new("int[1]")
    if glib.g_spawn_async_with_pipes("/", c, nil, 4 + 16, nil, nil, nil, into, from, nil, nil) == 0 then return nil end
    for _, fd in ipairs({ into[0], from[0] }) do ffi.C.fcntl(fd, 2, ffi.cast("int", 1)) end         -- programs that the page starts must not keep them open
    return into[0], from[0]
end

local function seen() return not locked and (not main_page or main_page.front ~= false) end
local function plan(r)
    ui.after(type(r.ms) == "function" and r.ms() or r.ms, function()
        if not seen() then r.rests = true; return end
        r.fn(); plan(r)
    end)
end
local function wake_up()
    if not seen() then return end
    for _, r in ipairs(repeats) do
        if r.rests then r.rests = false; ui.after(1, function() if seen() then r.fn(); plan(r) else r.rests = true end end) end
    end
end
local lock_turn = 0
local function set_locked(yes)
    lock_turn = lock_turn + 1; locked = yes; wake_up()
    if yes and main_page and main_page.raw then main_page.raw.close() end
    if main_page and main_page.on_lock then main_page.on_lock(yes) end
end
local function watch_lock()                 -- only waits. The shell around it ends the waiting program when the page is gone, however it went
    lock_watched = true
    local _, from = spawn("lipc-wait-event -m -s 0 com.lab126.powerd goingToScreenSaver,outOfScreenSaver 2> /dev/null < /dev/null & w=$!; exec >&-; read x; kill $w 2> /dev/null")
    if not from then return end
    ui.listen(from, function(line)
        if line:find("goingToScreenSaver", 1, true) then set_locked(true)
        elseif line:find("outOfScreenSaver", 1, true) then
            local mine = lock_turn
            ui.after(500, function() if mine == lock_turn then set_locked(false) end end)
        end
    end, function() set_locked(false) end)
end
function ui.every(ms, fn)                   -- again and again, but only while the page is seen. ms: a number, or a function that gives one
    if not lock_watched then watch_lock() end
    local r = { ms = ms, fn = fn }
    repeats[#repeats + 1] = r
    plan(r)
end

-- The home passes on INKTOP_OPENED_BY: the process number of its script, which outlives a crash of the home, and its start time.
-- Nothing tells when a program ends, so a covered page looks now and then. That is one small file every 30 seconds.
local home_pid, home_start = (os.getenv("INKTOP_OPENED_BY") or ""):match("^(%d+)%-(%d+)$")
local LOOK, SURE = tonumber(os.getenv("INKTOP_LOOK_SECONDS")) or 30, 10
SURE = math.min(SURE, LOOK)
local cover_turn = 0
local function look_for_home(again)         -- again: everything already said once that this page can end
    local mine = cover_turn
    ui.after((again and SURE or LOOK) * 1000, function()
        if mine ~= cover_turn or ui.ended then return end
        if start_of(home_pid) == tonumber(home_start) then return look_for_home() end
        -- The lock screen covers a page too, and its events can be late. So ask the Kindle itself, twice. No clear answer means stay.
        local state = ""
        local into, from = spawn("exec lipc-get-prop com.lab126.powerd state 2> /dev/null")
        if not from then return look_for_home() end
        ffi.C.close(into)
        ui.listen(from, function(line) state = state .. line end, function()
            if mine ~= cover_turn or ui.ended then return end
            if locked or not state:find("^%s*active%s*$") then return look_for_home() end
            if not again then return look_for_home(true) end
            io.stderr:write("the home is gone and this page is covered: it ends\n")
            ui.quit()
        end)
    end)
end
local function front_changed(front)
    cover_turn = cover_turn + 1
    if front then wake_up() elseif home_pid then look_for_home() end
end

-- The same page of ours: started by the same copy of LuaJIT in /tmp, with the same file. The youngest one stays, whatever the order in which they look.
local function only_one()
    local program, file = proc("self", "cmdline"):match("^(/[^%z]*)%z(/[^%z]*%.lua)%z")
    if not program then return end
    local same, me = program .. "\0" .. file .. "\0", ffi.C.getpid()
    local mine, older = start_of(me), {}
    local dir = glib.g_dir_open("/proc", 0, nil)
    if dir == nil or not mine then return end
    while true do
        local name = glib.g_dir_read_name(dir)
        if name == nil then break end
        local pid = tonumber(ffi.string(name))
        if pid and pid ~= me and proc(pid, "cmdline"):sub(1, #same) == same then
            local start = start_of(pid)
            if start and (start > mine or start == mine and pid > me) then glib.g_dir_close(dir); os.exit(0) end
            if start then older[#older + 1] = { pid = pid, start = start } end
        end
    end
    glib.g_dir_close(dir)
    local function wait(o, ms)
        for _ = 1, ms / 20 do
            if start_of(o.pid) ~= o.start or proc(o.pid, "cmdline") == "" then return true end
            ffi.C.usleep(20000)
        end
    end
    for _, o in ipairs(older) do if start_of(o.pid) == o.start then ffi.C.kill(o.pid, 15) end end              -- as if its Close was tapped
    for _, o in ipairs(older) do if not wait(o, 2000) and start_of(o.pid) == o.start then ffi.C.kill(o.pid, 9); wait(o, 1000) end end
end
local function end_when_asked()             -- the signal 15 ends the page as Close does, so what it started is stopped too
    if not pcall(function() return glib.g_unix_signal_add end) then return end          -- an old GLib: it ends without that
    local cb = ffi.cast("int (*)(void *)", function() ui.quit(); return 1 end)
    kept[#kept + 1] = cb
    glib.g_unix_signal_add(15, cb, nil)
end

-- The Home button ------------------------------------------------------------------------------------------------------
-- A house at the right end of the title line of every page of ours, always at the same place. place() and change() add it, so no page has to. One tap ends the program, and those of
-- our pages that lie below it, and Inktop's home shows. It is not on the home, not in popups, and not where the home is not installed. What a page can say while it adds its parts:
--   window.no_home = true      not now: only Stop is there          window.unsaved = fn      does fn() say that something typed would be lost? Then it asks first
-- It is also away while something is written on the drive, see ui.work, and where a page has neither buttons nor a keyboard, such as a picture alone.
local folder = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "."
local below = os.getenv("INKTOP_PAGE_BELOW") or ""          -- the pages that opened this one: process numbers and start times
local works, house, asking = 0, nil, nil
local function home_script()                -- on the drive, or the running copy while a computer has the drive
    for _, path in ipairs({ (os.getenv("INKTOP_HOME") or "/mnt/us/inktop") .. "/home/home.sh", (os.getenv("INKTOP_TMP") or "/tmp") .. "/inktop-home/home.sh" }) do
        local f = io.open(path)
        if f then f:close(); return path end
    end
end
local function house_shapes()               -- the drawing, or false: then there is no button
    if house == nil then
        local there, icons = pcall(require, "icons")
        house = there and home_script() and icons.load(folder .. "/icons/kindle-home.svg") or false
    end
    return house
end
local function end_pages_below()            -- as if their Close was tapped. They are covered, so nobody sees it
    for pid, start in below:gmatch("(%d+)%-(%d+)") do
        if start_of(pid) == tonumber(start) then
            ffi.C.kill(tonumber(pid), 15)
            for _ = 1, 50 do
                if start_of(pid) ~= tonumber(start) or proc(pid, "cmdline") == "" then break end
                ffi.C.usleep(20000)
            end
        end
    end
end
local function show_home()                  -- home.sh does the rest, after this page has gone
    end_pages_below()
    local script = home_script()
    if not script then return io.stderr:write("Inktop's home was not found\n") end
    os.execute("unset INKTOP_PAGE_BELOW INKTOP_OPENED_BY; setsid sh '" .. script:gsub("'", "'\\''") .. "' " .. (home_pid and "back" or "open") .. " < /dev/null > /dev/null 2>&1 &")
end
local function leave() ui.to_home = true; ui.quit() end
local function home_tapped()
    if not (main_page.unsaved and main_page.unsaved()) then return leave() end
    if asking and not asking.gone then return end
    asking = ui.popup("Leave this page?", 440)
    asking:text("What you typed is not saved.")
    asking:button("Stay", function() asking:close() end)
    asking:main("Leave", leave)
    asking:show()
end

-- For a page that draws the house in a bar of its own, as Draw does: the drawing, or false, and what a tap on it does
function ui.house() return house_shapes() end
function ui.go_home() home_tapped() end

function ui.clean(text)                      -- only whole UTF-8 characters: file names and web pages can hold anything
    local out, i = {}, 1
    while i <= #text do
        local c = text:byte(i)
        local n = c < 0x80 and 1 or c >= 0xC2 and c < 0xE0 and 2 or c >= 0xE0 and c < 0xF0 and 3 or c >= 0xF0 and c < 0xF5 and 4 or 0
        local piece = text:sub(i, i + n - 1)
        local second = piece:byte(2) or 0
        local good = n == 1 or n > 1 and #piece == n and not piece:find("[^\128-\191]", 2)
            and not (c == 0xE0 and second < 0xA0 or c == 0xED and second > 0x9F or c == 0xF0 and second < 0x90 or c == 0xF4 and second > 0x8F)
        out[#out + 1] = good and piece or "?"
        i = i + (good and n or 1)
    end
    return table.concat(out)
end

local function with_layout(cr, item, fn)
    local font = pango.pango_font_description_from_string(item.mono and style.mono or style.font)
    if item.label:find("[\128-\255]") then item = setmetatable({ label = ui.clean(item.label) }, { __index = item }) end
    pango.pango_font_description_set_absolute_size(font, px(item.size) * 1024)
    pango.pango_font_description_set_weight(font, item.bold and 700 or 400)
    local layout = pangocairo.pango_cairo_create_layout(cr)
    pango.pango_layout_set_font_description(layout, font)
    if item.wrap or item.cut then pango.pango_layout_set_width(layout, item.w * 1024) end
    if item.wrap then pango.pango_layout_set_wrap(layout, 2) end            -- between words, or inside one that is too long
    if item.cut then pango.pango_layout_set_ellipsize(layout, item.cut == "start" and 1 or 3) end        -- one line, "..." at its end or start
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
    if b.flat then                          -- only its text; what matters most stands in a filled shape
        local filled = (b.main or false) ~= (b.pressed or false)
        if filled then rounded(cr, b.x + px(6), b.y + px(16), b.w - px(12), b.h - px(32), px(style.corner)); ink(cr, "main"); cairo.cairo_fill(cr) end
        ink(cr, b.off and "faint" or filled and "main_text" or "text")
        return with_layout(cr, b, function(layout, w, h)
            if b.one == "on" then           -- the chosen one of a few: with a line below it
                cairo.cairo_new_path(cr); cairo.cairo_rectangle(cr, b.x + math.floor((b.w - w) / 2), b.y + math.floor((b.h + h) / 2) + px(2), w, px(4)); cairo.cairo_fill(cr)
            end
            cairo.cairo_move_to(cr, b.x + math.floor((b.w - w) / 2), b.y + math.floor((b.h - h) / 2))
            pangocairo.pango_cairo_show_layout(cr, layout)
        end)
    end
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

-- Free parts -----------------------------------------------------------------------------------------------------------
-- A grey picture made by lib/picture.lua: its size on a line, then one byte a pixel. It is kept by the X server, not here.
-- Its file holds what the eye should see, in dark mode too: a picture stays as it is. On a Kindle whose display turns pictures round in dark mode,
-- like everything else that is drawn, it is handed over the other way round. device.conf says which kind this is, and only this place asks.
-- A pixmap is only ever copied with GDK, see copy_pixmap. Cairo's copy is wrong on the Kindle: in dark mode it turns the greys of a large pixmap round.
local device_text
local function device(name)
    if not device_text then
        local f = io.open(((arg and arg[0] or ""):match("^(.*)/[^/]*$") or ".") .. "/device.conf")
        device_text = "\n" .. (f and f:read("*a") or "")
        if f then f:close() end
    end
    return device_text:match("\n" .. name .. "=([%w-]+)")
end
local function negative() return device("DISPLAY_INVERTS_PICTURES") == "yes" and ui.inverted or false end
local pictures = {}                         -- path -> { w, h, pixmap, inverted }
function ui.forget_picture(path)
    if pictures[path] and pictures[path].pixmap then gobject.g_object_unref(pictures[path].pixmap) end
    pictures[path] = nil
end
function ui.picture_size(path)
    local f = io.open(path, "rb")
    local w, h = (f and f:read(32) or ""):match("^P5\n(%d+) (%d+)\n255\n")
    if f then f:close() end
    return tonumber(w), tonumber(h)
end
local function pixmap_of(path, widget)
    local inverted = negative()
    local p = pictures[path]
    if p and p.inverted == inverted then return p end
    ui.forget_picture(path)
    local w, h = ui.picture_size(path)
    local f = w and w * h > 0 and w <= 4096 and h <= 4096 and io.open(path, "rb")
    if not f then return nil end
    local data = f:read("*a"); f:close()
    local start = #string.format("P5\n%d %d\n255\n", w, h)
    if #data ~= start + w * h then return nil end
    local bytes = ffi.cast("const char *", data) + start
    local turned = inverted and ffi.new("int32_t[?]", math.ceil(w * h / 4))
    if turned then                          -- four pixels at a time: there are 1.5 million on a whole page
        ffi.copy(turned, bytes, w * h)
        for n = 0, math.ceil(w * h / 4) - 1 do turned[n] = bit.bnot(turned[n]) end
        bytes = ffi.cast("const char *", turned)
    end
    local target = gtk.gtk_widget_get_window(widget)
    p = { w = w, h = h, inverted = inverted, pixmap = gdk.gdk_pixmap_new(target, w, h, -1) }
    local gc = gdk.gdk_gc_new(p.pixmap)
    gdk.gdk_draw_gray_image(p.pixmap, gc, 0, 0, w, h, 0, bytes, w)
    gobject.g_object_unref(gc)
    pictures[path] = p
    return p
end

-- Copies a part of a pixmap to a window or another pixmap, unchanged. GDK does not know cairo's clip, so x, y, w and h must be exactly what may be drawn on.
local function copy_pixmap(target, pixmap, from_x, from_y, x, y, w, h)
    local gc = gdk.gdk_gc_new(target)
    gdk.gdk_draw_drawable(target, gc, pixmap, from_x, from_y, x, y, w, h)
    gobject.g_object_unref(gc)
end

-- What a free part draws with. All places are real pixels; text sizes are for a 1072 wide screen, as in the style file.
local painter = {}
painter.__index = painter
local swapped = { page = "text", text = "page", main = "main_text", main_text = "main" }
function painter:ink(role)                  -- a pressed part is drawn with page and text swapped
    ink(self.cr, self.swap and swapped[role] or role)
end
function painter:text(t)                    -- t: label, size, x, y, w; and h to centre it upright; align, bold, mono, cut, wrap, role, edge (a role)
    self:ink(t.role or "text")
    with_layout(self.cr, t, function(layout, w, h)
        local x = t.align == "right" and t.x + t.w - w or t.align == "center" and t.x + math.floor((t.w - w) / 2) or t.x
        if t.wrap then x = t.x end
        local y = t.h and t.y + math.floor((t.h - h) / 2) or t.y
        if t.edge then                      -- a thin line around the letters, to keep them readable on a picture
            cairo.cairo_new_path(self.cr); cairo.cairo_move_to(self.cr, x, y)
            pangocairo.pango_cairo_layout_path(self.cr, layout)
            self:edge(t.edge, t.edge_width)
            self:ink(t.role or "text")
        end
        cairo.cairo_move_to(self.cr, x, y)
        pangocairo.pango_cairo_show_layout(self.cr, layout)
    end)
end
function painter:edge(role, width)          -- around the present path, which is used up
    cairo.cairo_save(self.cr)
    self:ink(role); cairo.cairo_set_line_join(self.cr, 1); cairo.cairo_set_line_width(self.cr, width or px(6)); cairo.cairo_stroke(self.cr)
    cairo.cairo_restore(self.cr)
end
function painter:box(x, y, w, h, look)      -- look: fill and border (roles), line, corner; dash: length of the dashes; crisp: only pure black and white
    local line = look.border and (look.line or px(style.line)) or 0
    if look.crisp then cairo.cairo_set_antialias(self.cr, 1) end
    if look.dash then cairo.cairo_set_dash(self.cr, ffi.new("double[2]", look.dash, look.dash * 0.8), 2, 0) end
    if look.corner then rounded(self.cr, x + line / 2, y + line / 2, w - line, h - line, look.corner)
    else cairo.cairo_new_path(self.cr); cairo.cairo_rectangle(self.cr, x + line / 2, y + line / 2, w - line, h - line) end
    if look.fill then self:ink(look.fill); cairo.cairo_fill_preserve(self.cr) end
    if look.border then self:ink(look.border); cairo.cairo_set_line_width(self.cr, line); cairo.cairo_stroke(self.cr) end
    if look.dash then cairo.cairo_set_dash(self.cr, nil, 0, 0) end
    if look.crisp then cairo.cairo_set_antialias(self.cr, 0) end
    cairo.cairo_new_path(self.cr)
end
local function picture_to_file(cr, path, x, y)          -- for ui.to_file, where there is no window: white through the picture, onto black
    local w, h = ui.picture_size(path)
    local f = w and w * h > 0 and w <= 4096 and h <= 4096 and io.open(path, "rb")
    if not f then return false end
    local data = f:read("*a"); f:close()
    local start, stride = #string.format("P5\n%d %d\n255\n", w, h), math.ceil(w / 4) * 4
    if #data ~= start + w * h then return false end
    local grey, from = ffi.new("unsigned char[?]", stride * h), ffi.cast("const unsigned char *", data) + start
    for row = 0, h - 1 do ffi.copy(grey + row * stride, from + row * w, w) end
    local surface = cairo.cairo_image_surface_create_for_data(grey, 2, w, h, stride)
    cairo.cairo_save(cr)
    cairo.cairo_set_source_rgb(cr, 0, 0, 0); cairo.cairo_rectangle(cr, x, y, w, h); cairo.cairo_fill(cr)
    cairo.cairo_set_source_rgb(cr, 1, 1, 1); cairo.cairo_mask_surface(cr, surface, x, y)
    cairo.cairo_restore(cr)
    cairo.cairo_surface_destroy(surface)
    return grey ~= nil
end
function painter:picture(path, x, y)        -- returns false when it cannot be shown
    if self.rehearsal then return true end
    if not self.widget then return picture_to_file(self.cr, path, x, y) end
    local p = pixmap_of(path, self.widget)
    if not p then return false end
    x, y = math.floor(x), math.floor(y)
    local left, top, right, bottom = x, y, x + p.w, y + p.h            -- only inside the part of the page that is drawn now, and inside the item
    local function only(rx, ry, rw, rh)
        left, top = math.max(left, math.ceil(rx)), math.max(top, math.ceil(ry))
        right, bottom = math.min(right, math.floor(rx + rw)), math.min(bottom, math.floor(ry + rh))
    end
    only(self.area.x, self.area.y, self.area.width, self.area.height)
    only(self.item.x, self.item.y, self.item.w, self.item.h)
    if left < right and top < bottom then
        local surface = cairo.cairo_get_target(self.cr)
        cairo.cairo_surface_flush(surface)  -- what cairo has drawn so far comes first, and it must know that somebody else drew
        copy_pixmap(self.target, p.pixmap, left - x, top - y, left, top, right - left, bottom - top)
        cairo.cairo_surface_mark_dirty(surface)
    end
    return true
end
-- Greys from memory: one byte a pixel, what the eye should see, `stride` bytes a line. The part w x h that begins at from_x, from_y goes to x, y. For a picture that changes while it shows,
-- such as Draw's sheet: only what lies in the part of the page that is drawn now is turned round, when it has to be, and handed over.
local turned_part, turned_size = nil, 0
function painter:grey(data, stride, from_x, from_y, x, y, w, h)
    if self.rehearsal or not self.widget then return end
    local area, item = self.area, self.item
    local left, top = math.max(x, math.ceil(area.x), math.ceil(item.x)), math.max(y, math.ceil(area.y), math.ceil(item.y))
    local right = math.min(x + w, math.floor(area.x + area.width), math.floor(item.x + item.w))
    local bottom = math.min(y + h, math.floor(area.y + area.height), math.floor(item.y + item.h))
    if left >= right or top >= bottom then return end
    local wide, high = right - left, bottom - top
    local from = ffi.cast("const uint8_t *", data) + (from_y + top - y) * stride + from_x + left - x
    if negative() then
        local line = math.ceil(wide / 4) * 4
        if turned_size < line * high then turned_part, turned_size = ffi.new("int32_t[?]", line * high / 4), line * high end
        for row = 0, high - 1 do ffi.copy(ffi.cast("uint8_t *", turned_part) + row * line, from + row * stride, wide) end
        for n = 0, line * high / 4 - 1 do turned_part[n] = bit.bnot(turned_part[n]) end
        from, stride = ffi.cast("const uint8_t *", turned_part), line
    end
    local surface = cairo.cairo_get_target(self.cr)
    cairo.cairo_surface_flush(surface)
    local gc = gdk.gdk_gc_new(self.target)
    gdk.gdk_draw_gray_image(self.target, gc, left, top, wide, high, 0, ffi.cast("const char *", from), stride)
    gobject.g_object_unref(gc)
    cairo.cairo_surface_mark_dirty(surface)
end
function painter:icon(shapes, x, y, size, edge)         -- shapes from lib/icons.lua. edge: a role, for a thin line around it, as for text
    local cr, field = self.cr, shapes.field or 120
    cairo.cairo_save(cr)
    cairo.cairo_translate(cr, x, y); cairo.cairo_scale(cr, size / field, size / field)
    cairo.cairo_set_line_cap(cr, 1); cairo.cairo_set_line_join(cr, 1)
    local function trace(s)
        cairo.cairo_new_path(cr)
        for _, step in ipairs(s) do cairo["cairo_" .. step[1]](cr, unpack(step, 2)) end
    end
    for _, s in ipairs(edge and shapes or {}) do trace(s); self:edge(edge, (s.stroke and s.width or 0) + px(6) * field / size) end
    for _, s in ipairs(shapes) do
        trace(s)
        if s.fill then self:ink(s.fill); cairo.cairo_fill_preserve(cr) end
        if s.stroke then self:ink(s.stroke); cairo.cairo_set_line_width(cr, s.width); cairo.cairo_stroke(cr) end
    end
    cairo.cairo_restore(cr)
end
function ui.ink_top(t)                      -- how far below the top of its line a text really starts to be black, in real pixels
    ui.ruler = ui.ruler or cairo.cairo_create(cairo.cairo_image_surface_create(2, 1, 1))
    local ink = ffi.new("inktop_rectangle")
    with_layout(ui.ruler, t, function(layout) pango.pango_layout_get_pixel_extents(layout, ink, nil) end)
    return ink.y
end
function ui.measure(t)                      -- width and height of a text, in real pixels
    ui.ruler = ui.ruler or cairo.cairo_create(cairo.cairo_image_surface_create(2, 1, 1))
    local w, h
    with_layout(ui.ruler, t, function(_, a, b) w, h = a, b end)
    return w, h
end
-- A grey picture in a file instead of on the screen, in the same form as lib/picture.lua's: what the eye should see, so in dark mode in dark colours.
-- draw(p) works on width x height pixels;
-- the file is that times factor. Whole or not at all; returns true when it is there.
function ui.to_file(path, width, height, factor, draw)
    local w, h = math.floor(width * factor), math.floor(height * factor)
    local surface = cairo.cairo_image_surface_create(1, w, h)           -- 1: four bytes a pixel
    local cr = cairo.cairo_create(surface)
    cairo.cairo_scale(cr, factor, factor)
    local before = ui.colours
    ui.colours = ui.inverted and style.dark or style.light
    ink(cr, "page"); cairo.cairo_paint(cr)
    draw(setmetatable({ cr = cr }, painter))
    ui.colours = before
    cairo.cairo_destroy(cr); cairo.cairo_surface_flush(surface)
    local data, stride = cairo.cairo_image_surface_get_data(surface), cairo.cairo_image_surface_get_stride(surface)
    local f = data ~= nil and io.open(path .. ".new", "wb")
    if not f then cairo.cairo_surface_destroy(surface); return false end
    local good = f:write(string.format("P5\n%d %d\n255\n", w, h))
    local line = ffi.new("unsigned char[?]", w)
    for y = 0, h - 1 do
        local row = data + y * stride
        for x = 0, w - 1 do line[x] = row[4 * x + 1] end                -- all colours are grey, so one of them is enough
        good = f:write(ffi.string(line, w)) and good
    end
    good = f:close() and good
    cairo.cairo_surface_destroy(surface)
    return good and os.rename(path .. ".new", path) and true or false
end
ui.px, ui.style, ui.scale = px, style, scale
function ui.screen_size() return gdk.gdk_screen_width(), gdk.gdk_screen_height() end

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
-- A part anywhere on the page. item: x, y, w, h in real pixels, key (a text that changes when it should look different), paint(p, item);
-- fn: can be tapped; quick: fn runs at the touch itself, for keys; hold: runs after a long press; plain: does not invert under a finger; stay: stays inverted after fn, until
-- the page turns it back with window:invert(item, false).
-- hold may return { move = fn(x, y), lift = fn(x, y) }: then the finger drags from there until it lifts. grab(x, y) does the same at the touch itself.
-- window.swipe(way), with way 1 to the left and -1 to the right, gets quick strokes across a page, if the window has holds.
-- A page that uses these sets window.compose(window, width, height), which adds all parts and runs again when the size changes.
function window:put(item) item.free = true; add(self.items, item) end
function window:button(label, fn) add(self.buttons, { label = label, size = style.text, fn = fn }) end       -- in the bottom bar, from the left
function window:one_of(label, fn, chosen) add(self.buttons, { label = label, size = style.text, fn = fn, one = chosen and "on" or "off" }) end     -- one of a few to choose from: only the chosen one is bold, with a line below
function window:off(label) add(self.buttons, { label = label, size = style.text, off = true, fn = function() end }) end          -- there, but grey: it does nothing now
function window:main(label, fn) add(self.buttons, { label = label, size = style.text, fn = fn, main = true }) end    -- the same, filled

function window:home_room()                 -- what a page leaves free for the Home button at the right end of its title line, before the margin. Also while the button is away, so nothing jumps
    if self.popup or self.home or not house_shapes() then return 0 end
    local h = style.home
    return px(h.icon + (h.w - h.icon) / 2 + h.gap)
end
local function put_home(self, width)        -- adds the button, or takes it away. Returns it
    local h, at = style.home, nil
    for n, i in ipairs(self.items) do if i.home_button then at = n end end
    if works > 0 or self.no_home or not (self.buttons[1] or self.typing) or self:home_room() == 0 then
        if at then table.remove(self.items, at) end
        return nil
    end
    local side = px((h.w - h.icon) / 2)
    local item = at and self.items[at] or { home_button = true, key = "Home button", fn = home_tapped, paint = function(p, i)
        p:box(i.x, i.y, i.w, i.h, { fill = "page", corner = px(style.corner) })          -- it can stand on a picture
        p:icon(house_shapes(), i.x + side, i.y + px((h.h - h.icon) / 2 + 5), px(h.icon))         -- as high as the picture at the left of a title
    end }
    item.x, item.y, item.w, item.h = width - px(style.margin) - px(h.icon) - side, 0, px(h.w), px(h.h)
    if not at then self:put(item) end
    return item
end
local function look_at_home()               -- only the button's own place is drawn again
    local w = main_page
    if not w or not w.width or w.gone or ui.ended then return end
    local before
    for _, i in ipairs(w.items) do if i.home_button then before = i end end
    local now = put_home(w, w.width)
    if now == before then return end
    hook("placed", w)
    local i = now or before
    w:redraw(i.x, i.y, i.w, i.h)
end
-- Something is written on the drive now: the Home button is away until it is done. Returns done, wrapped: call that when the work has ended; and a function for work that did not start.
function ui.work(done)
    works = works + 1; look_at_home()
    local function over() works = works - 1 end
    return function(...) over(); done(...); look_at_home() end, function() over(); look_at_home() end
end

local ruler                                 -- a drawing nobody sees, to measure text with
function window:place(width, height, composed)        -- where everything goes, in this size of window
    self.width, self.height = width, height
    if self.compose and not composed then self.items, self.buttons, self.no_home, self.unsaved = {}, {}, nil, nil; self.compose(self, width, height) end
    put_home(self, width)
    ruler = ruler or cairo.cairo_create(cairo.cairo_image_surface_create(2, 1, 1))
    local m, gap, y = px(style.margin), px(style.gap), px(style.margin)
    for n, item in ipairs(self.items) do
        if item.free then goto next end
        if not item.value and n > 1 and self.items[n - 1].value then y = y + gap end       -- after the last of the rows
        item.x, item.y, item.w = m, y, width - 2 * m - (n == 1 and self:home_room() or 0)          -- the first part is the title
        if item.picture then item.h = px(item.h0); y = y + item.h + gap
        elseif item.value then item.h = px(style.row); y = y + item.h       -- rows stand close together
        else with_layout(ruler, item, function(_, _, h) item.h = h end); y = y + item.h + gap end
        ::next::
    end
    self.content_end = y - gap
    for _, b in ipairs(self.buttons) do
        if self.flat then b.flat, b.bold, b.size = true, b.one ~= "off", style.foot_text end
        with_layout(ruler, b, function(_, w) b.text_w = w end)
    end
    if self.flat then self:place_footer(width, height); return hook("placed", self) end
    -- The bottom bar: one button keeps its own width, more of them share the whole width equally.
    local h, x, count, between = px(style.bar) - px(16), m, #self.buttons, px(style.margin) / 2
    for _, b in ipairs(self.buttons) do
        b.x, b.y, b.h = x, height - (self.popup and m + h or px(style.bar)), h
        b.w = count == 1 and px(style.bar_button) or math.floor((width - 2 * m - (count - 1) * between) / count)
        x = x + b.w + between
    end
    hook("placed", self)
end

-- The other kind of bottom bar, for every page but Remote's: a line, the first button on the left, the rest on the right. Set window.flat.
function window:place_footer(width, height)
    local h, pad = px(style.foot), px(26)
    self.foot = height - h
    local right, taken = width - px(style.margin) + pad, 0
    for _, b in ipairs(self.buttons) do taken = taken + b.text_w + 2 * pad end
    local room = width - 2 * px(style.margin) + 2 * pad
    if self.buttons[1] and self.buttons[#self.buttons].main then right = width - px(style.margin) + px(6) end      -- its filled shape ends at the margin
    if taken > room then pad = math.max(px(8), pad - math.ceil((taken - room) / 2 / #self.buttons)); right = width - px(style.margin) + pad end
    for n = #self.buttons, 1, -1 do
        local b = self.buttons[n]
        b.w, b.h, b.y = b.text_w + 2 * pad, h - px(3), height - h + px(3)
        if n == 1 then b.x = px(style.margin) - pad else right = right - b.w; b.x = right end
    end
end

local function looks(self)                  -- what is on the page and where, as text, to find out what a change really changed
    local list = {}
    for _, group in ipairs({ self.items, self.buttons }) do
        for _, i in ipairs(group) do
            if i.y then
                local key = table.concat({ i.x, i.y, i.w, i.h, i.size or "", tostring(i.mono), tostring(i.bold), tostring(i.main), tostring(i.off), i.one or "",
                    i.value or "", i.key or i.label or tostring(i) }, "|")
                list[key] = i
            end
        end
    end
    if self.flat and self.foot and self.buttons[1] then list["the footer's line"] = { x = 0, y = self.foot, w = self.width, h = px(style.line) } end
    return list
end

local function tappable(self)
    local list = {}
    for _, i in ipairs(self.items) do if i.fn or i.grab then list[#list + 1] = i end end
    for _, b in ipairs(self.buttons) do if not b.off then list[#list + 1] = b end end
    return list
end
function window:settle(ms)                  -- no taps for a moment: a finger on its way must not hit something that has just appeared
    self.unsettled = (self.unsettled or 0) + 1
    ui.after(ms, function() self.unsettled = self.unsettled - 1 end)
end

-- Shows something else in the same window. build(window) adds the parts again; only what differs is drawn again, or with whole, a reason, all of the page.
function window:change(build, whole)
    if not build and not self.width then return end
    local before, old = looks(self), tappable(self)
    for key, i in pairs(before) do before[key] = { x = i.x, y = i.y, w = i.w, h = i.h } end
    self.items, self.buttons, self.no_home, self.unsaved = {}, {}, nil, nil
    if build then build(self) else self.compose(self, self.width, self.height) end
    if self.width then put_home(self, self.width) end
    local same = 0
    for _, group in ipairs({ self.items, self.buttons }) do
        for n, b in ipairs(group) do        -- what does the same when tapped stays the same one, also under a finger
            for _, o in ipairs(b.fn and old or {}) do
                if b.free and o.fn == b.fn and o.free then
                    for k in pairs(o) do if k ~= "pressed" then o[k] = nil end end
                    for k, v in pairs(b) do o[k] = v end
                    group[n] = o; same = same + 1; break
                elseif o.fn == b.fn and o.main == b.main and (o.value == nil) == (b.value == nil) and not (b.free or o.free) then
                    o.label, o.value, o.one = b.label, b.value, b.one; group[n] = o; same = same + 1; break
                end
            end
        end
    end
    if not self.width then return end       -- not open yet
    self:place(self.width, self.height, true)
    if self.raw and not self.typing then self.raw.close() end
    if (same ~= #tappable(self) or same ~= #old) and not self.steady then self:settle(style.settle) end
    if whole then return self:redraw(0, 0, self.width, self.height, whole) end
    local after = looks(self)
    local function redraw(r) self:redraw(r.x, r.y, r.w, r.h) end
    for key, r in pairs(before) do if not after[key] then redraw(r) end end
    for key, r in pairs(after) do if not before[key] then redraw(r) end end
end

-- Drawing on the glass goes through here. quiet(): while it says yes, nothing is drawn, only remembered.
-- buffered: the page is also kept by the X server, so that showing it again is one copy and not a new drawing.
-- why: for a drawing of the whole page, what on_whole is told. on_whole(why) hears of each one that reached the glass, and whole_at is when the last did.
function window:redraw(x, y, w, h, why)
    if not self.widget or not self.width then return end
    if self.back then self:draw({ x = x, y = y, width = w, height = h }, self.back) end
    if self.quiet and self.quiet() then self.stale = true; return end
    self.why = why or self.why
    gtk.gtk_widget_queue_draw_area(self.widget, x, y, w, h)
end
function window:wake()                      -- allowed to draw again: catch up, if anything was missed
    if self.stale and not (self.quiet and self.quiet()) then
        self.stale, self.why = false, self.why or "something was missed"; gtk.gtk_widget_queue_draw_area(self.widget, 0, 0, self.width, self.height)
    end
end
function window:drawn_whole(e)               -- after an expose event. Its area can be larger than what is really drawn, its region is exact
    if self.unseen or self.quiet and self.quiet() then return end       -- not on the glass. GTK also draws a page that the window manager has not shown yet
    if gdk.gdk_region_rect_in(e.region, ffi.new("GdkRectangle", 0, 0, self.width, self.height)) ~= 0 then return end          -- 0: all of it
    local why = self.why or "it is shown"
    self.why, self.stale, self.whole_at = nil, false, ui.now()          -- nothing is missing any more
    if self.on_whole then self.on_whole(why) end
end
function window:show_area(area)
    if self.quiet and self.quiet() then self.stale = true; return end
    if not self.buffered then return self:draw(area) end
    if not self.back or self.back_w ~= self.width or self.back_h ~= self.height then
        if self.back then gobject.g_object_unref(self.back) end
        self.back, self.back_w, self.back_h = gdk.gdk_pixmap_new(gtk.gtk_widget_get_window(self.widget), self.width, self.height, -1), self.width, self.height
        self:draw({ x = 0, y = 0, width = self.width, height = self.height }, self.back)
    end
    copy_pixmap(gtk.gtk_widget_get_window(self.widget), self.back, area.x, area.y, area.x, area.y, area.width, area.height)
end

function window:draw(area, target, rehearsal)          -- target: a pixmap, or nil for the window. rehearsal: a cairo drawing that nobody sees, in place of both
    target = target or gtk.gtk_widget_get_window(self.widget)
    local cr = rehearsal or gdk.gdk_cairo_create(target)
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
        elseif item.free then
            if item.x < area.x + area.width and item.x + item.w > area.x then
                cairo.cairo_save(cr)
                cairo.cairo_new_path(cr); cairo.cairo_rectangle(cr, item.x, y, item.w, item.h); cairo.cairo_clip(cr)
                item.paint(setmetatable({ cr = cr, swap = item.pressed and not item.plain, widget = self.widget, target = target, area = area, item = item, rehearsal = rehearsal }, painter), item)
                cairo.cairo_restore(cr)
            end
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
    if self.flat and self.foot and not self.popup and self.buttons[1] and area.y + area.height > self.foot and area.y < self.foot + px(style.line) then
        ink(cr, "border"); cairo.cairo_new_path(cr); cairo.cairo_rectangle(cr, 0, self.foot, self.width, px(style.line)); cairo.cairo_fill(cr)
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

local moment = ffi.new("inktop_time")
-- Typing. What it gained was measured step by step, and INKTOP_TYPING_STEP takes the later steps away again: see the build log, "Fixes, round 2".
--   1 only the text line is drawn again   2 only the new letter and the cursor   3 a small mark on a key, not all of it inverted
--   4 letters that come quickly are drawn together   5 the page does not wait for the X server
ui.typing_step = tonumber(os.getenv("INKTOP_TYPING_STEP") or "") or 5
-- With INKTOP_TYPING_LOG=<file> each touch of a key is written down, in milliseconds: when the X server saw it, when it got here, and what followed
local typing_log = os.getenv("INKTOP_TYPING_LOG") and io.open(os.getenv("INKTOP_TYPING_LOG"), "a")
local function note_time(what, more)
    if not typing_log then return end
    ffi.C.clock_gettime(1, moment)          -- the X server counts by this clock
    typing_log:write(string.format("%.2f\t%s\t%s\n", tonumber(moment.sec) * 1000 + tonumber(moment.nsec) / 1e6, what, more or "")); typing_log:flush()
end
ui.note_time = note_time
local function out_now()                    -- what was drawn goes to the X server now
    gdk.gdk_window_process_all_updates()
    local display = gdk.gdk_display_get_default()
    if ui.typing_step >= 5 then gdk.gdk_display_flush(display) else gdk.gdk_display_sync(display) end
end
function window:part(item, key, x, w)       -- something in this part of the page changed, only between x and x + w: not worth a new look at the whole page
    item.key = key
    hook("placed", self)
    self:redraw(x, item.y, w, item.h)
    if ui.typing_step >= 3 then gdk.gdk_window_process_all_updates() end          -- before the mark on the key, or the display gets one large area around both
end
function window:drop(item)                  -- takes a part off the page, and draws only its place again
    for n, i in ipairs(self.items) do if i == item then table.remove(self.items, n); hook("placed", self); return self:redraw(i.x, i.y, i.w, i.h) end end
end
function window:out() out_now() end
function ui.finger()                        -- about the event that is handled now: its time in milliseconds, and whether a second finger is down
    local state = ffi.new("int[1]")
    gtk.gtk_get_current_event_state(state)
    return gtk.gtk_get_current_event_time(), bit.band(state[0], 512) ~= 0
end
function window:has(item) for _, i in ipairs(self.items) do if i == item then return true end end; return false end

function window:origin()                    -- where the window is on the screen
    local x, y = ffi.new("int[1]"), ffi.new("int[1]")
    gdk.gdk_window_get_origin(gtk.gtk_widget_get_window(self.widget), x, y)
    return x[0], y[0]
end
-- The keyboard may also read the touch screen itself, see lib/touch.lua: raw is its reader, and raw_press what it calls. The same rules as for a press from GTK
function window:takes_raw()
    if not lock_watched then watch_lock() end
    return self.typing and self.front ~= false and (self.seen or 0) == 0 and not locked and not ui.ended and not self.gone
end
function window:raw_press(x, y)             -- true when a key acted
    if self.closing or not self.shown or (self.unsettled or 0) > 0 or self.deaf and self.deaf() then return false end
    local b = self:at(x, y)
    if not b or not b.mark then return false end
    note_time("touch", b.key .. "\traw")
    if self.touched then self.touched() end
    b.fn(); note_time("action"); self:invert(b, true); self:unmark(b); note_time("done")
    return true
end

function window:invert(b, pressed)          -- draw it now, not when GTK gets round to it
    b.pressed = pressed
    if b.mark then
        self:redraw(b.x + b.mark.x, b.y + b.mark.y, b.mark.w, b.mark.h)
        return out_now()
    end
    if not b.plain then self:renew(b) end
end
function window:unmark(b)                   -- a little later, together with what comes then: one drawing less for each letter
    b.marked = (b.marked or 0) + 1
    local mine = b.marked
    ui.after(150, function() if b.marked == mine and b.pressed and self.down ~= b and not self.gone and not ui.ended then self:invert(b, false) end end)
end
function window:renew(b)                    -- this part again, at once, after something about it was changed
    self:redraw(b.x, b.y, b.w, b.h)
    gdk.gdk_window_process_all_updates()
    gdk.gdk_display_sync(gdk.gdk_display_get_default())
end

function window:show(hidden)                 -- hidden: made ready, and shown later by raise
    self.callbacks = {}
    if not self.popup then
        main_page = self
        if not self.home then
            only_one(); end_when_asked()
            ffi.C.setenv("INKTOP_PAGE_BELOW", below .. " " .. ffi.C.getpid() .. "-" .. (start_of(ffi.C.getpid()) or 0), 1)           -- for a page that this one opens
        end
    end
    local function connect(w, signal, kind, fn) return connect_to(w, signal, kind, fn, self.callbacks) end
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
        self:show_area(e.area)
        self.drawn_at = ui.now()
        self:drawn_whole(e)
        hook("drawn", self, e.area)
        if typing_log then note_time("drawn", e.area.x .. " " .. e.area.y .. " " .. e.area.width .. " " .. e.area.height) end
        if not self.shown then
            self.shown = true
            if self.popup then self:settle(2 * style.settle) end    -- it comes unasked, perhaps under a finger
            ui.after(1, function() gdk.gdk_display_sync(gdk.gdk_display_get_default()); hook("shown", self) end)
        end
        return true
    end)
    -- Only button 1 is a finger. While one is held the Kindle also sends button 9, down and up, as its own sign for "held": taken for a touch, that was a tap.
    connect(w, "button-press-event", "int (*)(void *, GdkEventButton *, void *)", function(_, e)
        if e.button == 2 and e.type == 4 and self.raw then self.raw.press(e.x, e.y, true) end          -- a second finger: only to pair it with what the touch screen said
        if e.button ~= 1 then return true end
        if locked then set_locked(false) end                            -- somebody is here, whatever was heard
        if e.type ~= 4 or self.closing or not self.shown or (self.unsettled or 0) > 0 or self.deaf and self.deaf() then return true end        -- 4: a first press, not a double tap
        if self.touched then self.touched() end                         -- see lib/message.lua
        if self.raw and self.raw.press(e.x, e.y) then return true end          -- this key has acted already
        local b = self:at(e.x, e.y)
        if b and b.mark and not self.raw and self.want_raw then self.want_raw() end
        hook("touch", self, e.x, e.y, e.time, b)
        if b and b.quick then note_time("touch", b.key .. "\t" .. e.time) end
        if self.down then self:invert(self.down, false); self.down = nil end        -- a second finger
        if self.drag then return true end                                           -- a second finger does not end a drag
        self.from_x, self.from_y = e.x, e.y
        if b and b.grab then self.drag = b.grab(e.x, e.y); return true end
        if b then
            self.down = b
            if b.mark then b.marked = (b.marked or 0) + 1; b.fn(); note_time("action"); self:invert(b, true)
            else
                self:invert(b, true); hook("inverted", self, b)
                if b.quick then b.fn(); note_time("action") end
            end
            if b.quick and typing_log then note_time("done"); ui.after(1, function() note_time("free") end) end
            if b.hold then
                self.touch = (self.touch or 0) + 1
                self.touch_x, self.touch_y = e.x, e.y
                local touch = self.touch
                ui.after(b.hold_ms or style.hold, function()
                    if self.touch ~= touch or self.down ~= b or ui.ended or self.gone then return end
                    self.down = nil; self:invert(b, false)
                    self.held = true
                    local drag = b.hold(self.touch_x, self.touch_y)
                    if type(drag) == "table" then self.drag = drag end
                end)
            end
        end
        return true
    end)
    connect(w, "button-release-event", "int (*)(void *, GdkEventButton *, void *)", function(_, e)
        if e.button ~= 1 then return true end
        local b, held = self.down, self.held
        self.held = false
        if self.drag then local d = self.drag; self.drag = nil; d.lift(e.x, e.y); return true end
        if self.swipe and self.from_x and not held then
            local dx, dy = e.x - self.from_x, e.y - self.from_y
            if math.abs(dx) > px(style.swipe) and math.abs(dx) > 2 * math.abs(dy) then
                if b then self.down, self.touch = nil, (self.touch or 0) + 1; self:invert(b, false) end
                self.from_x = nil
                self.swipe(dx < 0 and 1 or -1); return true
            end
        end
        self.from_x = nil
        if not b then return true end
        self.down, self.touch = nil, (self.touch or 0) + 1
        if b.quick then
            note_time("lifted")
            if b.mark then self:unmark(b) else self:invert(b, false) end
            note_time("lifted, done")
        elseif self:at(e.x, e.y) == b then
            self.closing = true
            ui.after(150, function()                                    -- long enough to see the button invert
                self.closing = false
                for _, now in ipairs(tappable(self)) do if now == b then b.fn(); break end end        -- unless it has gone meanwhile
                if b.pressed and not ui.ended and not self.gone and not b.stay then self:invert(b, false) end
            end)
        else
            self:invert(b, false)                                       -- slid off: nothing happens
        end
        return true
    end)
    if self.holds then                                                  -- a finger that moves is not a long press
        gtk.gtk_widget_add_events(w, 4)
        connect(w, "motion-notify-event", "int (*)(void *, GdkEventButton *, void *)", function(_, e)       -- the same start as a button event
            if self.drag then self.drag.move(e.x, e.y); return true end
            local b = self.down
            if b and b.hold and math.max(math.abs(e.x - self.touch_x), math.abs(e.y - self.touch_y)) > px(style.moved) then
                self.down, self.touch = nil, self.touch + 1; self:invert(b, false)          -- given up, and no tap either when it lifts
            end
            return true
        end)
    end
    if not self.popup then                                              -- on_cover(front): another window covers ours, or has gone
        gtk.gtk_widget_add_events(w, 131072)
        local function look(mapped, seen)
            local before = self.front
            self.mapped, self.seen = mapped, seen
            self.front = mapped and seen < 2
            if self.raw and not self:takes_raw() then self.raw.close() end
            if self.front then self.unseen = false end
            if self.front == before then return end
            if self.on_cover then self.on_cover(self.front) end
            if not self.home then front_changed(self.front) end
        end
        connect(w, "visibility-notify-event", "int (*)(void *, GdkEventVisibility *, void *)", function(_, e) look(true, e.state) end)
        connect(w, "map-event", "int (*)(void *, void *, void *)", function() self.unseen = false; if self.on_map then self.on_map() end end)        -- the window manager has shown it
        connect(w, "unmap-event", "int (*)(void *, void *, void *)", function() look(false, 2) end)
    end
    connect(w, "destroy", "int (*)(void *, void *)", function()
        if self.gone or ui.ended then return end                        -- we did it ourselves
        self.gone, self.widget = true, nil
        if self.popup and main_page and not main_page.gone then return end
        io.stderr:write("the window was destroyed by something else: the page ends\n")
        ui.lost = true
        ui.quit()
    end)
    connect(w, "delete-event", "int (*)(void *, void *, void *)", function() ui.quit(); return true end)
    if hidden then return end
    gtk.gtk_widget_show(w)
    gdk.gdk_flush()
    -- While the window manager prepares the window, draw once out of sight: that loads the fonts, the slowest part of a first drawing.
    local surface = cairo.cairo_image_surface_create(2, self.width, self.height)        -- 2: one byte a pixel
    self:draw({ x = 0, y = 0, width = self.width, height = self.height }, nil, cairo.cairo_create(surface))
    cairo.cairo_surface_destroy(surface)
    hook("ready", self)
end
-- The Kindle's window manager ignores a request to come to the front; a window that is shown anew goes on top.
function window:raise() self.unseen = true; gtk.gtk_widget_hide(self.widget); gtk.gtk_widget_show(self.widget) end
function window:hide() gtk.gtk_widget_hide(self.widget) end
function window:close()                     -- this window only; ui.quit ends the program
    if self.gone then return end
    self.gone = true
    gtk.gtk_widget_destroy(self.widget)
    ui.after(1000, function() for _, cb in ipairs(self.callbacks) do cb:free() end end)        -- not while one of them may still be running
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
function ui.set_inverted(inverted, win)     -- the display itself turns round all that is on the screen
    ui.inverted = inverted
    if win and win.widget and win.width then win:redraw(0, 0, win.width, win.height) end
end
-- One full refresh of the glass. E-ink keeps a faint trace of what was drawn fast, and only this takes it away. It flashes once and draws nothing of its own.
-- Ask for it after the last drawing has reached the screen, never while a finger draws. FULL_REFRESH in device.conf names the way:
--   driver: the screen driver updates everything from what is in its memory. driver-turned: the same, but in dark mode it is told to invert.
--   eips: Amazon's program prints an empty text with a full update.  no: never.
-- Returns the way that was asked, or nil and why not. Asked is not yet seen: only the eye can tell. way: only for the test page.
function ui.refresh_request(width, height, turned)          -- as the driver's mxcfb.h describes it for this board. The number has the size in it, so a driver with another form refuses
    local r = ffi.new("inktop_refresh")
    r.width, r.height, r.waveform, r.mode, r.temperature = width, height, 2, 1, 0x1000        -- 16 greys, full, the measured temperature
    r.marker, r.black_white, r.grey, r.flags = 1, 1, 2, turned and 1 or 0
    return 0x40000000 + ffi.sizeof(r) * 65536 + 0x462E, r
end
local function driver_refresh(turned)
    local fd = ffi.C.open((os.getenv("INKTOP_ROOT") or "") .. "/dev/fb0", 0x80002)            -- to read and write; programs started later do not get it
    if fd < 0 then return nil, "the screen driver cannot be opened" end
    local screen = ffi.new("uint32_t[40]")  -- it begins with the width and height that can be seen
    local why
    if ffi.C.ioctl(fd, 0x4600ULL, screen) ~= 0 or screen[0] == 0 or screen[1] == 0 then why = "the screen driver does not say how large it is"
    else
        local number, request = ui.refresh_request(screen[0], screen[1], turned)
        if ffi.C.ioctl(fd, ffi.cast("unsigned long", number), request) < 0 then why = "the screen driver refused, error " .. ffi.errno() end
    end
    ffi.C.close(fd)
    return not why, why
end
function ui.full_refresh(way)
    way = way or device("FULL_REFRESH") or "no"
    gdk.gdk_window_process_all_updates(); gdk.gdk_display_sync(gdk.gdk_display_get_default())
    if way == "driver" or way == "driver-turned" then
        local done, why = driver_refresh(way == "driver-turned" and ui.inverted)
        return done and way or nil, why
    elseif way == "eips" then                -- it does not wait for the answer; a failure is said in the log
        os.execute("(eips -f '' || echo 'full refresh: eips failed' >&2) < /dev/null > /dev/null &")
        return way
    end
    return nil, "switched off in device.conf"
end
function ui.now()                           -- seconds since the Kindle started, also counting sleep, as in /proc/uptime
    ffi.C.clock_gettime(7, moment); return tonumber(moment.sec) + tonumber(moment.nsec) / 1e9
end
function ui.listen(fd, fn, closed)          -- fn(line) for every line that arrives there; costs nothing while nothing does. closed(): the other side is gone
    local rest, buffer = "", ffi.new("char[4096]")
    local cb, id
    cb = ffi.cast("void (*)(void *, int, int)", function()
        local n = tonumber(ffi.C.read(fd, buffer, 4096))
        if n < 0 then return end
        local ok, err = xpcall(function()
            if n == 0 then                  -- it would call again and again
                gdk.gdk_input_remove(id); ffi.C.close(fd)
                ui.after(1000, function() cb:free() end)
                if rest ~= "" then fn(rest) end
                if closed then closed() end
                return
            end
            rest = rest .. ffi.string(buffer, n)
            while true do
                local line, more = rest:match("^([^\n]*)\n(.*)$")
                if not line then break end
                rest = more; fn(line)
            end
        end, debug.traceback)
        if not ok then io.stderr:write(tostring(err), "\n"); os.exit(1) end
    end)
    id = gdk.gdk_input_add(fd, 1, cb, nil)
end
function ui.watch(fd, fn)                   -- fn() whenever there is something to read. Returns the function that ends it; the caller closes fd
    local cb = ffi.cast("void (*)(void *, int, int)", function()
        local ok, err = xpcall(fn, debug.traceback)
        if not ok then io.stderr:write(tostring(err), "\n"); os.exit(1) end
    end)
    local id = gdk.gdk_input_add(fd, 1, cb, nil)
    return function() gdk.gdk_input_remove(id); ui.after(1000, function() cb:free() end) end
end
function ui.screen_size() return gdk.gdk_screen_width(), gdk.gdk_screen_height() end
function ui.run()                           -- ui.ending, if there is one, tidies up, however the page ends
    gtk.gtk_main()
    if ui.ending then ui.ending() end
    if ui.to_home then show_home() end
end
function ui.quit() ui.ended = true; gtk.gtk_main_quit() end
return ui
