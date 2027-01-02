-- Writes a part of a picture as a copy. A program of its own, without rights, because the picture may come from a stranger. Made like gallery/rotate.lua, with the same limits.
-- Usage: luajit cut.lua <picture> <result> <x> <y> <width> <height> <all of its width> <all of its height>          writes <result>.new: a JPEG for a JPEG, else a PNG
-- All numbers count after the camera's orientation, as the picture is shown. The last two say which size the picture had then.
-- Exit code: 0 done, 2 not a JPEG, PNG or GIF, 3 too large, 4 it has another size by now, 1 anything else.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ffi = require("ffi")
ffi.cdef[[
void g_type_init(void);
void *g_memory_input_stream_new_from_data(const void *, ssize_t, void *);
void *gdk_pixbuf_new_from_stream(void *, void *, void *);
void *gdk_pixbuf_apply_embedded_orientation(void *);
void *gdk_pixbuf_new_subpixbuf(void *, int, int, int, int);
int gdk_pixbuf_get_width(void *); int gdk_pixbuf_get_height(void *);
int gdk_pixbuf_save_to_bufferv(void *, char **, size_t *, const char *, char **, char **, void *);
void g_object_unref(void *);
size_t fwrite(const void *, size_t, size_t, void *);
]]
local MOST, LARGEST = 12600000, 40 * 1048576            -- pixels: a photo of 12 million, all of it in memory twice
local x, y, cw, ch, whole_w, whole_h = tonumber(arg[3]), tonumber(arg[4]), tonumber(arg[5]), tonumber(arg[6]), tonumber(arg[7]), tonumber(arg[8])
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
if pixbuf.gdk_pixbuf_get_width(p) ~= whole_w or pixbuf.gdk_pixbuf_get_height(p) ~= whole_h then os.exit(4) end
if x < 0 or y < 0 or cw < 1 or ch < 1 or x + cw > whole_w or y + ch > whole_h then os.exit(1) end
p = turned(p, pixbuf.gdk_pixbuf_new_subpixbuf, x, y, cw, ch)          -- it shares the memory of the whole one
local jpeg = data:sub(1, 3) == "\255\216\255"
local names, values = ffi.new("char *[2]"), ffi.new("char *[2]")
if jpeg then names[0], values[0] = ffi.cast("char *", "quality"), ffi.cast("char *", "92") end
local bytes, size = ffi.new("char *[1]"), ffi.new("size_t[1]")
if pixbuf.gdk_pixbuf_save_to_bufferv(p, bytes, size, jpeg and "jpeg" or "png", names, values, nil) == 0 then os.exit(1) end
if ffi.C.fwrite(bytes[0], 1, size[0], out) ~= size[0] or not out:close() then os.exit(1) end
os.exit(0)
