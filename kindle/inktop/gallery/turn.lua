-- A grey picture made by lib/picture.lua, turned by quarters to the right. Usage: luajit turn.lua <picture> <quarters> <result>          writes <result>.new
local ffi = require("ffi")
local f = io.open(arg[1], "rb") or os.exit(1)
local data = f:read("*a"); f:close()
local w, h, start = data:match("^P5\n(%d+) (%d+)\n255\n()")
w, h = tonumber(w), tonumber(h)
if not w or #data ~= start - 1 + w * h then os.exit(1) end
local quarters = tonumber(arg[2]) % 4
local from, to = ffi.cast("const uint8_t *", data) + start - 1, ffi.new("uint8_t[?]", w * h)
local tw, th = quarters % 2 == 1 and h or w, quarters % 2 == 1 and w or h
for y = 0, h - 1 do
    for x = 0, w - 1 do
        local tx, ty = x, y
        if quarters == 1 then tx, ty = h - 1 - y, x elseif quarters == 2 then tx, ty = w - 1 - x, h - 1 - y elseif quarters == 3 then tx, ty = y, w - 1 - x end
        to[ty * tw + tx] = from[y * w + x]
    end
end
local out = io.open(arg[3] .. ".new", "wb") or os.exit(1)
local good = out:write(string.format("P5\n%d %d\n255\n", tw, th), ffi.string(to, w * h))
os.exit(out:close() and good and 0 or 1)
