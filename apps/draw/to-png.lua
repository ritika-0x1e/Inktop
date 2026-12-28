-- Writes a grey picture of ours, see lib/picture.lua, as a PNG. A program of its own, so that the page does not wait.
-- Usage: luajit to-png.lua <grey picture> <result>          Exit code: 0 done
local ffi = require("ffi")
ffi.cdef[[
void g_type_init(void);
void *gdk_pixbuf_new_from_data(const unsigned char *, int, int, int, int, int, int, void *, void *);
int gdk_pixbuf_save_to_bufferv(void *, char **, size_t *, const char *, char **, char **, void *);
size_t fwrite(const void *, size_t, size_t, void *);
]]
local f = io.open(arg[1], "rb") or os.exit(1)
local text = f:read("*a"); f:close()
local w, h = text:match("^P5\n(%d+) (%d+)\n255\n")
w, h = tonumber(w), tonumber(h)
local start = w and #string.format("P5\n%d %d\n255\n", w, h)
if not w or #text ~= start + w * h then os.exit(1) end
local pixbuf, gobject = ffi.load("libgdk_pixbuf-2.0.so.0"), ffi.load("libgobject-2.0.so.0")
gobject.g_type_init()
local grey, colour = ffi.cast("const uint8_t *", text) + start, ffi.new("uint8_t[?]", w * h * 3)
for n = 0, w * h - 1 do local v = grey[n]; colour[3 * n], colour[3 * n + 1], colour[3 * n + 2] = v, v, v end
local p = pixbuf.gdk_pixbuf_new_from_data(colour, 0, 0, 8, w, h, w * 3, nil, nil)
local none = ffi.new("char *[1]")
local bytes, size = ffi.new("char *[1]"), ffi.new("size_t[1]")
if pixbuf.gdk_pixbuf_save_to_bufferv(p, bytes, size, "png", none, none, nil) == 0 then os.exit(1) end
local out = io.open(arg[2], "wb") or os.exit(1)
if ffi.C.fwrite(bytes[0], 1, size[0], out) ~= size[0] or not out:close() then os.exit(1) end
os.exit(0)
