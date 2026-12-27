-- Packs files and folders into a zip file. Usage: luajit zip.lua <new zip file> <file or folder>...
-- Written from the public description of the zip format; the packing itself is done by the Kindle's own libz.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ffi, bit = require("ffi"), require("bit")
local fs = require("fs")
ffi.cdef[[
unsigned long crc32(unsigned long, const char *, unsigned int);
unsigned long compressBound(unsigned long);
int compress2(unsigned char *, unsigned long *, const char *, unsigned long, int);
]]
local z = ffi.load("libz.so.1")
local PIECE, MOST = 8 * 1048576, 2000 * 1048576           -- larger files are stored as they are, piece by piece
local target = arg[1]
local function fail(text) print(text); os.remove(target .. ".part"); os.exit(1) end
local out = io.open(target .. ".part", "wb") or fail("The zip file cannot be written.")
local function le(n, size) local s = {}; for i = 1, size do s[i] = string.char(n % 256); n = math.floor(n / 256) end; return table.concat(s) end
local function unsigned(n) return tonumber(n) % 4294967296 end
local at, list, files = 0, {}, 0
local function put(s) if not out:write(s) then fail("The drive is full.") end; at = at + #s; if at > MOST then fail("This is too much for one zip file.") end end
local function entry(path, name, f)
    local t = os.date("*t", f.time)
    local when = bit.lshift(t.hour, 11) + bit.lshift(t.min, 5) + math.floor(t.sec / 2)
    local day = bit.lshift(math.max(t.year, 1980) - 1980, 9) + bit.lshift(t.month, 5) + t.day
    local start, crc, method, packed, data = at, 0, 0, 0, nil
    local input
    if f.type == "file" then
        input = io.open(path, "rb") or fail("Cannot read " .. name)
        if f.size <= PIECE then
            data = input:read("*a") or ""; input:close(); input = nil
            crc = z.crc32(0, data, #data); f.size, packed = #data, #data
            local n = ffi.new("unsigned long[1]", z.compressBound(#data))
            local buffer = ffi.new("unsigned char[?]", n[0])
            if #data > 0 and z.compress2(buffer, n, data, #data, 6) == 0 and tonumber(n[0]) - 6 < #data then
                data, method = ffi.string(buffer + 2, tonumber(n[0]) - 6), 8          -- without zlib's own start and end
                packed = #data
            end
        else
            local c = ffi.new("unsigned long", 0)
            f.size = 0
            while true do local s = input:read(262144); if not s then break end; c = z.crc32(c, s, #s); f.size = f.size + #s end
            input:seek("set", 0); crc, packed = c, f.size
        end
        files = files + 1
    end
    local same = le(20, 2) .. le(0x800, 2) .. le(method, 2) .. le(when, 2) .. le(day, 2) .. le(unsigned(crc), 4) .. le(packed, 4) .. le(f.type == "file" and f.size or 0, 4) .. le(#name, 2)
    put("PK\3\4" .. same .. le(0, 2) .. name)
    if data then put(data) elseif input then
        while true do local s = input:read(262144); if not s then break end; put(s) end
        input:close()
    end
    list[#list + 1] = "PK\1\2" .. le(20, 2) .. same .. le(0, 2) .. le(0, 2) .. le(0, 2) .. le(0, 2) .. le(f.type == "folder" and 16 or 0, 4) .. le(start, 4) .. name
    if #list > 60000 then fail("These are too many files for one zip file.") end
end
local function add(path, name, depth)
    local f = fs.look(path)
    if not f or f.type == "link" or f.type == "other" or path == target .. ".part" then return end
    if f.type == "file" then return entry(path, name, f) end
    if depth > 30 then fail("The folders are too deep.") end
    entry(path, name .. "/", f)
    for _, c in ipairs(fs.read_folder(path) or {}) do add(c.path, name .. "/" .. c.name, depth + 1) end
end
if fs.look(target) then fail(target:match("[^/]*$") .. " already exists.") end
for i = 2, #arg do add(arg[i], arg[i]:match("[^/]*$"), 0) end
local start, size = at, 0
for _, c in ipairs(list) do put(c) end
size = at - start
put("PK\5\6" .. le(0, 4) .. le(#list, 2) .. le(#list, 2) .. le(size, 4) .. le(start, 4) .. le(0, 2))
if not out:close() or not os.rename(target .. ".part", target) then fail("The zip file could not be finished.") end
print("Packed " .. files .. (files == 1 and " file into " or " files into ") .. target:match("[^/]*$"))
