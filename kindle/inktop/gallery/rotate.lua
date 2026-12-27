-- Writes a copy of a picture, turned by quarters to the right. A program of its own, without rights, because the picture may come from a stranger.
-- Usage: luajit rotate.lua <picture> <result> <quarters>          writes <result>.new: a JPEG for a JPEG, else a PNG
-- Exit code: 0 done, 2 not a JPEG, PNG or GIF, 3 too large, 1 anything else.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ffi = require("ffi")
ffi.cdef[[
void g_type_init(void);
void *g_memory_input_stream_new_from_data(const void *, ssize_t, void *);
void *gdk_pixbuf_new_from_stream(void *, void *, void *);
void *gdk_pixbuf_apply_embedded_orientation(void *);
void *gdk_pixbuf_rotate_simple(void *, int);
int gdk_pixbuf_save_to_bufferv(void *, char **, size_t *, const char *, char **, char **, void *);
void g_object_unref(void *);
size_t fwrite(const void *, size_t, size_t, void *);
]]
local MOST, LARGEST = 12600000, 40 * 1048576            -- pixels: a photo of 12 million, all of it in memory twice
local f = io.open(arg[1], "rb") or os.exit(1)
local data = f:read(LARGEST + 1) or ""; f:close()
if #data > LARGEST then os.exit(3) end
local out = assert(io.open(arg[2] .. ".new", "wb"))
local pixbuf, gio, gobject = ffi.load("libgdk_pixbuf-2.0.so.0"), ffi.load("libgio-2.0.so.0"), ffi.load("libgobject-2.0.so.0")
require("sandbox").enter(300, 60)
gobject.g_type_init()
local w, h = require("photo").size(data)
if not w then os.exit(2) end
if w < 1 or h < 1 or w * h > MOST then os.exit(3) end
local function turned(p, how, ...)
    local q = how(p, ...)
    gobject.g_object_unref(p)
    if q == nil then os.exit(1) end
    return q
end
local p = pixbuf.gdk_pixbuf_new_from_stream(gio.g_memory_input_stream_new_from_data(data, #data, nil), nil, nil)
if p == nil then os.exit(1) end
p = turned(p, pixbuf.gdk_pixbuf_apply_embedded_orientation)
p = turned(p, pixbuf.gdk_pixbuf_rotate_simple, 360 - 90 * (tonumber(arg[3]) or 1) % 360)          -- it counts against the clock
local jpeg = data:sub(1, 3) == "\255\216\255"
local names, values = ffi.new("char *[2]"), ffi.new("char *[2]")
if jpeg then names[0], values[0] = ffi.cast("char *", "quality"), ffi.cast("char *", "92") end
local bytes, size = ffi.new("char *[1]"), ffi.new("size_t[1]")
if pixbuf.gdk_pixbuf_save_to_bufferv(p, bytes, size, jpeg and "jpeg" or "png", names, values, nil) == 0 then os.exit(1) end
if ffi.C.fwrite(bytes[0], 1, size[0], out) ~= size[0] or not out:close() then os.exit(1) end
os.exit(0)
