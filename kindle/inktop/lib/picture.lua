-- Turns a picture file into a grey one of the wanted size, for ui.lua. A program of its own: a broken or huge picture can only end
-- this, not the page that asked, and its memory is free again afterwards.
-- Usage: luajit picture.lua <picture> <result> <width> <height> cover|fit|paper        kindle.picture() runs it
--   cover: fills the size; what is too tall is cut at the bottom, what is too wide on both sides
--   fit: all of it, never larger than it is
--   paper: as cover, and what is seen in dark mode is darkened, for the home's wallpaper: docs/home.md
-- Writes <result>.new and, for dark mode, <result>.inv.new; kindle.picture gives them their names when all went well.
-- The picture may come from a stranger: it is read first, then all rights are given up, and only then is it opened.
-- Exit code: 0 done, 2 not a JPEG, PNG or GIF, 3 too large, 1 anything else.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ffi = require("ffi")
ffi.cdef[[
void g_type_init(void);
void *g_memory_input_stream_new_from_data(const void *, ssize_t, void *);
void *gdk_pixbuf_new_from_stream_at_scale(void *, int, int, int, void *, void *);
const char *gdk_pixbuf_get_option(void *, const char *);
void *gdk_pixbuf_apply_embedded_orientation(void *);
int gdk_pixbuf_get_width(void *); int gdk_pixbuf_get_height(void *);
int gdk_pixbuf_get_rowstride(void *); int gdk_pixbuf_get_n_channels(void *);
unsigned char *gdk_pixbuf_get_pixels(void *);
void g_object_unref(void *);
]]
local MOST, LARGEST = 20000000, 40 * 1048576            -- pixels, bytes of the file
local input, output, width, height, mode = arg[1], arg[2], tonumber(arg[3]), tonumber(arg[4]), arg[5]
local negative = {}                                     -- what to draw in dark mode: the display inverts it
for v = 0, 255 do negative[v] = 255 - v end
if mode == "paper" then
    mode = "cover"                                      -- at most 40 % grey, in the 16 greys of the screen
    for v = 0, 255 do negative[v] = 255 - math.floor((v / 255) ^ 1.25 * 0.42 * 15 + 0.5) * 17 end
end

local f = io.open(input, "rb") or os.exit(1)
local data = f:read(LARGEST + 1) or ""; f:close()
if #data > LARGEST then os.exit(3) end
local out, out_dark = assert(io.open(output .. ".new", "wb")), assert(io.open(output .. ".inv.new", "wb"))
local pixbuf, gio, gobject = ffi.load("libgdk_pixbuf-2.0.so.0"), ffi.load("libgio-2.0.so.0"), ffi.load("libgobject-2.0.so.0")
require("sandbox").enter(300, 30)

gobject.g_type_init()
local w, h = require("photo").size(data)                -- from the file's own header, before anything is unpacked
if not w then os.exit(2) end
if w < 1 or h < 1 or w * h > MOST then os.exit(3) end

local function load(turned)                 -- turned: the camera was held sideways, so the sides swap
    local tw, th = width, height
    if turned then tw, th = height, width end
    local scale = mode == "cover" and math.max(tw / w, th / h) or math.min(tw / w, th / h, 1)
    local sw, sh = math.max(1, math.floor(w * scale + 0.5)), math.max(1, math.floor(h * scale + 0.5))
    if mode == "cover" then sw, sh = math.max(sw, tw), math.max(sh, th) end
    if sw * sh > MOST then os.exit(3) end   -- a very long, narrow picture
    local stream = gio.g_memory_input_stream_new_from_data(data, #data, nil)
    local p = pixbuf.gdk_pixbuf_new_from_stream_at_scale(stream, sw, sh, 0, nil, nil)
    gobject.g_object_unref(stream)
    if p == nil then os.exit(1) end
    return p
end
local p = load(false)
local turn = pixbuf.gdk_pixbuf_get_option(p, "orientation")
turn = turn ~= nil and tonumber(ffi.string(turn)) or 1
if turn > 1 then
    if turn >= 5 then gobject.g_object_unref(p); p = load(true) end
    p = pixbuf.gdk_pixbuf_apply_embedded_orientation(p)
end
local pw, ph = pixbuf.gdk_pixbuf_get_width(p), pixbuf.gdk_pixbuf_get_height(p)
local stride, step, from = pixbuf.gdk_pixbuf_get_rowstride(p), pixbuf.gdk_pixbuf_get_n_channels(p), pixbuf.gdk_pixbuf_get_pixels(p)
local ow, oh = math.min(pw, width), math.min(ph, height)
local left = math.floor((pw - ow) / 2)
local grey, dark = ffi.new("unsigned char[?]", ow * oh), ffi.new("unsigned char[?]", ow * oh)
for y = 0, oh - 1 do
    local row, to = from + y * stride + left * step, y * ow
    for x = 0, ow - 1 do
        local v = math.floor((row[0] * 77 + row[1] * 150 + row[2] * 29) / 256)
        if step == 4 then v = math.floor((v * row[3] + 255 * (255 - row[3])) / 255) end          -- see-through parts are white
        grey[to + x], dark[to + x] = v, negative[v]
        row = row + step
    end
end
local head = string.format("P5\n%d %d\n255\n", ow, oh)
assert(out:write(head, ffi.string(grey, ow * oh))); assert(out:close())
assert(out_dark:write(head, ffi.string(dark, ow * oh))); assert(out_dark:close())
os.exit(0)
