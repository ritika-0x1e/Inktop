-- The clock: time and date as text, and four ways to draw them. The home, the dashboard and the page to choose one all use this.
-- A style is one function in `styles`. It gets a field of 500 x 232 and returns the parts to draw, so that each minute only the time is drawn again.
-- Drawing needs lib ui.lua, see clock.parts. The four are described in docs/home.md.
local ffi = require("ffi")
ffi.cdef [[
void tzset(void);
typedef struct { double x_bearing, y_bearing, width, height, x_advance, y_advance; } inktop_extents;
void *cairo_create(void *);
void *cairo_image_surface_create(int, int, int);
void cairo_destroy(void *);
void cairo_set_font_face(void *, void *);
void cairo_set_font_size(void *, double);
void cairo_text_extents(void *, const char *, inktop_extents *);
void cairo_text_path(void *, const char *);
int cairo_status(void *);
int cairo_font_face_status(void *);
void *cairo_ft_font_face_create_for_ft_face(void *, int);
int FT_Init_FreeType(void **);
typedef struct { long faces, index, flags, style, glyphs; const char *family, *style_name; } inktop_face;
int FT_New_Face(void *, const char *, long, inktop_face **);
]]
local DAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local here = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "."
local clock = { WIDTH = 500, HEIGHT = 232, order = { "bold", "dots", "dial", "classic" }, names = { bold = "Bold", dots = "Dots", dial = "Dial", classic = "Classic" } }

function clock.now()                        -- tzset: the time zone may have been changed meanwhile
    local fixed = os.getenv("INKTOP_TEST_TIME")                 -- tests only: "2026-09-30 23:59"
    if fixed then
        local y, m, d, h, min = fixed:match("(%d+)-(%d+)-(%d+) (%d+):(%d+)")
        return os.date("*t", os.time({ year = y, month = m, day = d, hour = h, min = min }))
    end
    ffi.C.tzset(); return os.date("*t")
end
function clock.time(t) return string.format("%02d:%02d", t.hour, t.min) end
function clock.date(t) return string.format("%s, %d %s", DAYS[t.wday], t.day, MONTHS[t.month]) end
function clock.wait() return (60 - os.date("*t").sec) * 1000 + 50 end   -- ms until the next full minute
function clock.style(settings) return clock.names[settings.clock_style] and settings.clock_style or "bold" end        -- an unknown word means Bold

-- Every part: x, y, w, h (real pixels), text (what it says), draw(p, look). look: role, the colour, and edge, the colour of a thin line around it.
local styles, cairo = {}, nil
local function part(f, x, y, w, h, text, draw)              -- a little wider than the text, for the thin line
    local px, more = f.px, f.px(8)
    return { x = f.x + px(x) - more, y = f.y + px(y), w = px(w) + 2 * more, h = px(h), text = text, draw = draw }
end
local function date_below(f)
    return part(f, 0, 180, 500, 52, f.date, function(p, look)
        p:text({ label = f.date, size = 38, x = f.x, y = f.y + f.px(180), w = f.px(500), h = f.px(52), role = look.role, edge = look.edge }) end)
end

function styles.bold(f)
    return { part(f, 0, 0, 500, 178, f.time, function(p, look)
        p:text({ label = f.time, size = 150, bold = true, x = f.x, y = f.y + f.px(1), w = f.px(500), h = f.px(178), role = look.role, edge = look.edge }) end), date_below(f) }
end

local DOTS = {
    ["0"] = { ".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###." }, ["1"] = { "..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###." },
    ["2"] = { ".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####" }, ["3"] = { ".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###." },
    ["4"] = { "...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#." }, ["5"] = { "#####", "#....", "####.", "....#", "....#", "#...#", ".###." },
    ["6"] = { ".###.", "#....", "#....", "####.", "#...#", "#...#", ".###." }, ["7"] = { "#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..." },
    ["8"] = { ".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###." }, ["9"] = { ".###.", "#...#", "#...#", ".####", "....#", "....#", ".###." },
    [":"] = { ".", ".", "#", ".", "#", ".", "." },
}
function styles.dots(f)
    return { part(f, 0, 0, 500, 178, f.time, function(p, look)
        local function dots(more)
            local column = 0
            cairo.cairo_new_path(p.cr)
            for c in f.time:gmatch(".") do
                for row, line in ipairs(DOTS[c]) do
                    for i = 1, #line do
                        if line:sub(i, i) == "#" then
                            local x, y = f.x + f.exact(7 + (column + i - 1) * 17), f.y + f.exact(39 + (row - 1) * 17)
                            cairo.cairo_move_to(p.cr, x + f.exact(7) + more, y)
                            cairo.cairo_arc(p.cr, x, y, f.exact(7) + more, 0, 2 * math.pi)
                        end
                    end
                end
                column = column + #DOTS[c][1] + 1
            end
            cairo.cairo_fill(p.cr)
        end
        if look.edge then p:ink(look.edge); dots(f.exact(3)) end
        p:ink(look.role); dots(0)
    end), date_below(f) }
end

function styles.dial(f)
    local comma = f.date:find(",", 1, true)
    local day, rest = f.date:sub(1, comma - 1), f.date:sub(comma + 2)
    local h, m = f.time:match("(%d+):(%d+)")
    return { part(f, 0, 0, 220, 232, f.time, function(p, look)
        local cx, cy = f.x + f.exact(110), f.y + f.exact(116)
        local function line(turn, from, to, width)          -- turn: 0 to 1, clockwise from the top
            local a = turn * 2 * math.pi
            local sin, cos = math.sin(a), -math.cos(a)
            cairo.cairo_new_path(p.cr)
            cairo.cairo_move_to(p.cr, cx + f.exact(from) * sin, cy + f.exact(from) * cos); cairo.cairo_line_to(p.cr, cx + f.exact(to) * sin, cy + f.exact(to) * cos)
            cairo.cairo_set_line_width(p.cr, width); cairo.cairo_stroke(p.cr)
        end
        local function all(more)
            cairo.cairo_set_line_cap(p.cr, more > 0 and 2 or 0)
            for n = 0, 11 do
                local large = n % 3 == 0
                line(n / 12, large and 92 or 100, more > 0 and 107 or 110, f.exact(large and 9 or 4) + more)
            end
            cairo.cairo_set_line_cap(p.cr, 1)               -- the hands' round ends are part of their length
            line((h % 12 + m / 60) / 12, 0, 52 - 5.5, f.exact(11) + more)
            line(m / 60, 0, 80 - 3.5, f.exact(7) + more)
            cairo.cairo_new_path(p.cr); cairo.cairo_arc(p.cr, cx, cy, f.exact(9) + more / 2, 0, 2 * math.pi); cairo.cairo_fill(p.cr)
        end
        if look.edge then p:ink(look.edge); all(f.exact(6)) end
        p:ink(look.role); all(0)
    end), part(f, 256, 40, 244, 152, f.date, function(p, look)
        local size = 48
        while size > 24 and f.ui.measure({ label = day, size = size, bold = true }) > f.px(240) do size = size - 1 end
        local x = f.x + f.px(256)
        p:text({ label = day, size = size, bold = true, x = x, y = f.y + f.px(52), w = f.px(240), h = f.px(64), role = look.role, edge = look.edge })
        p:text({ label = rest, size = 38, x = x, y = f.y + f.px(118), w = f.px(240), h = f.px(52), role = look.role, edge = look.edge })
    end) }
end

-- Classic's font comes from our own folder and is given to cairo as this very file, for this program only. So it cannot be mixed up with another
-- font, and nothing is installed. Without it Bold is drawn.
local face, looked
local function classic_face()
    if looked then return face end
    looked = true
    local file = os.getenv("INKTOP_TEST_FONT") or here .. "/fonts/DMSerifDisplay-Regular.ttf"
    local good, why = pcall(function()
        local f = io.open(file, "rb"); assert(f, "not found: " .. file); f:close()
        local ft = ffi.load("libfreetype.so.6")
        clock.freetype = ft                 -- both stay loaded for as long as the program runs
        local library, opened = ffi.new("void *[1]"), ffi.new("inktop_face *[1]")
        assert(ft.FT_Init_FreeType(library) == 0, "FreeType does not start")
        assert(ft.FT_New_Face(library[0], file, 0, opened) == 0, "this is not a font: " .. file)
        clock.family = opened[0].family ~= nil and ffi.string(opened[0].family) or "?"
        assert(clock.family == "DM Serif Display", "another font: " .. clock.family)
        local made = cairo.cairo_ft_font_face_create_for_ft_face(opened[0], 0)
        assert(cairo.cairo_font_face_status(made) == 0, "cairo does not take it")
        face = made
    end)
    if not good then io.stderr:write("The clock Classic is drawn as Bold: ", tostring(why):gsub("^[^ ]*:%d+: ", ""), "\n") end
    return face
end
function styles.classic(f)
    if not classic_face() then return styles.bold(f) end
    return { part(f, 0, 0, 500, 178, f.time, function(p, look)
        local cr, e = p.cr, ffi.new("inktop_extents")
        cairo.cairo_save(cr)
        cairo.cairo_set_font_face(cr, face); cairo.cairo_set_font_size(cr, f.exact(168))
        local function write()
            local x = f.x
            cairo.cairo_new_path(cr)
            for c in f.time:gmatch(".") do
                cairo.cairo_text_extents(cr, c, e)
                if x == f.x then x = x - e.x_bearing end                    -- the first one stands exactly above the date
                cairo.cairo_move_to(cr, x, f.y + f.exact(146)); cairo.cairo_text_path(cr, c)
                x = x + e.x_advance - f.exact(2)
            end
        end
        if look.edge then write(); p:edge(look.edge) end
        write(); p:ink(look.role); cairo.cairo_fill(cr)
        cairo.cairo_restore(cr)
    end), date_below(f) }
end

-- Where the digits, or the dial, really start in the field, in real pixels. Measured on all ten digits, so the clock does not move when the time changes.
local tops = {}
local function top_of(ui, style)
    cairo = cairo or ffi.load("libcairo.so.2")
    if style == "classic" and not classic_face() then style = "bold" end
    if tops[style] then return tops[style] end
    local top
    if style == "dots" then top = ui.px(32)
    elseif style == "dial" then top = ui.px(6)
    elseif style == "classic" then
        local cr, e = cairo.cairo_create(cairo.cairo_image_surface_create(2, 1, 1)), ffi.new("inktop_extents")
        cairo.cairo_set_font_face(cr, face); cairo.cairo_set_font_size(cr, 168 * ui.scale)
        cairo.cairo_text_extents(cr, "0123456789", e)
        cairo.cairo_destroy(cr)
        top = math.floor(146 * ui.scale + e.y_bearing + 0.5)
    else
        local digits = { label = "0123456789", size = 150, bold = true }
        local _, h = ui.measure(digits)
        top = ui.px(1) + math.floor((ui.px(178) - h) / 2) + ui.ink_top(digits)
    end
    tops[style] = top
    return top
end
clock.GAP = 24                              -- between the status bar, or the edge of a picture, and the digits, at 1072 px wide
function clock.shift(ui, style) return ui.px(clock.GAP) - top_of(ui, style) end          -- the weather goes along: how much lower than with its field at the status bar
function clock.parts(ui, style, t, x, y)    -- x, y: real pixels, the left and the top of the digits themselves
    y = y - top_of(ui, style)
    local scale = ui.scale
    return (styles[style] or styles.bold)({ ui = ui, px = ui.px, exact = function(n) return n * scale end, x = x, y = y, time = clock.time(t), date = clock.date(t) })
end
function clock.classic_works() cairo = cairo or ffi.load("libcairo.so.2"); return classic_face() ~= nil end
return clock
