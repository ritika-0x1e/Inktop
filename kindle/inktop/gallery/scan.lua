-- Finds the pictures that the Gallery shows, with the day of each. A program of its own, so that the page does not wait for a full drive.
-- Usage: luajit scan.lua <result>       One line for each: <time> <copies> <checksum or -> <size> <changed> <path>, separated by tabs.
-- copies: how many more there are of this picture. -1: this is one of those, which is not shown. It is only kept for the next time: a file with the
-- same size and time of change is not opened again.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ffi = require("ffi")
local kindle, fs, photo, paper, folders = require("kindle"), require("fs"), require("photo"), require("paper"), require("gallery-folders")
ffi.cdef[[
void *g_checksum_new(int);
void g_checksum_update(void *, const char *, long);
const char *g_checksum_get_string(void *);
void g_checksum_free(void *);
]]
local glib = ffi.load("libglib-2.0.so.0")
local result = arg[1]
local MOST, DEEPEST = 5000, 12
local known = {}
for line in (kindle.read(result) or ""):gmatch("[^\n]+") do
    local time, sum, rest = line:match("^(%d+)\t%-?%d+\t(%S+)\t(%d+\t%d+\t.*)$")
    if time then known[rest] = { time = time, sum = sum ~= "-" and sum or nil } end
end
local found, seen = {}, {}
local function take(f)
    if f.kind ~= "image" or f.size == 0 or f.path:find("%c") or seen[f.path] or #found >= MOST then return end
    seen[f.path] = true
    local rest = f.size .. "\t" .. f.time .. "\t" .. f.path
    local old = known[rest] or {}
    found[#found + 1] = { path = f.path, size = f.size, changed = f.time, rest = rest, sum = old.sum, time = old.time or photo.taken(kindle.read(f.path, 65536 + 200) or "") or f.time }
end
local function look(folder, deep)
    if deep > DEEPEST or seen[folder] or folders.never(folder) then return end
    seen[folder] = true
    for _, f in ipairs(fs.list(folder) or {}) do
        if kindle.drive_taken() then return end
        if f.type == "folder" then look(f.path, deep + 1) else take(f) end
    end
end
local settings = kindle.settings()
look(folders.WALLPAPERS, 1)
for _, f in ipairs(fs.list(fs.root) or {}) do
    if f.type == "folder" and f.name:lower() == "pictures" then look(f.path, 1)
    elseif f.type == "file" and f.name:lower():find("^screenshot.*%.png$") then take(f) end
end
for _, a in ipairs(folders.added(settings)) do if a.there then look(a.path, 1) end end

-- The same picture twice is shown once ------------------------------------------------------------------------------------------
local function checksum(path)               -- MD5, only to compare. In pieces, so that a large file does not fill the memory
    local f = io.open(path, "rb")
    if not f then return nil end
    local sum = glib.g_checksum_new(0)
    while true do
        local piece = f:read(65536)
        if not piece then break end
        glib.g_checksum_update(sum, piece, #piece)
    end
    f:close()
    local text = ffi.string(glib.g_checksum_get_string(sum))
    glib.g_checksum_free(sum)
    return text
end
local wallpaper = paper.file(settings)
local function better(a, b)                 -- which of two copies is shown
    if (a.path == wallpaper) ~= (b.path == wallpaper) then return a.path == wallpaper end
    local wa, wb = a.path:find(folders.WALLPAPERS .. "/", 1, true) == 1, b.path:find(folders.WALLPAPERS .. "/", 1, true) == 1
    if wa ~= wb then return wa end
    if a.changed ~= b.changed then return a.changed < b.changed end
    return a.path < b.path
end
local by_size, same = {}, {}
for _, p in ipairs(found) do by_size[p.size] = by_size[p.size] or {}; table.insert(by_size[p.size], p) end
for _, p in ipairs(found) do
    p.copies = 0
    if #by_size[p.size] > 1 and not kindle.drive_taken() then
        p.sum = p.sum or checksum(p.path)
        local key = p.sum and p.size .. " " .. p.sum
        if key then same[key] = same[key] or {}; table.insert(same[key], p) end
    end
end
for _, group in pairs(same) do
    table.sort(group, better)
    for n, p in ipairs(group) do p.copies, p.hidden = #group - 1, n > 1 end
end
local lines = {}
for n, p in ipairs(found) do lines[n] = table.concat({ p.time, p.hidden and -1 or p.copies, p.sum or "-", p.rest }, "\t") end
os.exit(kindle.write(result, table.concat(lines, "\n") .. "\n") and 0 or 1)
