-- The tiles: one small text file per app in inktop/apps/, read line by line and never run as a script. See home.md.
--   name=Read               what is under the picture
--   icon=read.svg           from inktop/icons/, or next to the app file
--   order=10                small numbers first, when they look for a free cell
--   cell=3.1                row and column at first. May be left out: then the first free cell
--   needs=/path             no tile if this is missing; /one|/two: one of them is enough. May be left out
--   run=command             started as root when the tile is tapped. @kindle-home opens Amazon's home, @reader the chosen reader
local ffi = require("ffi")
local kindle, icons = require("kindle"), require("icons")
ffi.cdef[[
void *g_dir_open(const char *, unsigned int, void **);
const char *g_dir_read_name(void *);
void g_dir_close(void *);
]]
local glib = ffi.load("libglib-2.0.so.0")
local KNOWN = { name = true, icon = true, order = true, cell = true, needs = true, run = true }
local apps = {}

local function read(folder, file)
    local a = {}
    for line in ((kindle.read(folder .. "/" .. file, 4000) or error("cannot be read")) .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("\r$", "")
        if not line:match("^%s*$") and not line:match("^%s*#") then
            local name, value = line:match("^(%l+)=(.*)$")
            if not name or not KNOWN[name] then error("this line is not understood: " .. line:sub(1, 60)) end
            a[name] = value
        end
    end
    if not a.name or a.name == "" then error("no name") end
    if not a.run or a.run == "" then error("no command") end
    if not a.icon or not a.icon:find("^[%w._-]+%.svg$") then error("no picture") end
    a.order = a.order and (tonumber(a.order) or error("the order is not a number")) or 500
    if a.cell and not a.cell:find("^%d+%.%d+$") then error("the cell is not a row and a column") end
    if a.needs and a.needs ~= "" then
        local found = false
        for path in a.needs:gmatch("[^|]+") do found = found or kindle.exists(path) end
        if not found then return nil end
    end
    local own = folder .. "/" .. a.icon
    local wrong
    a.shapes, wrong = icons.load(kindle.exists(own) and own or kindle.home .. "/icons/" .. a.icon)
    if not a.shapes then error(wrong) end
    a.file = file
    return a
end

function apps.list(log)                     -- a file with a mistake is left out and logged; the rest still shows
    local list, folder = {}, kindle.home .. "/apps"
    local dir = glib.g_dir_open(folder, 0, nil)
    if dir == nil then log("no apps folder"); return list end
    while true do
        local name = glib.g_dir_read_name(dir)
        if name == nil then break end
        name = ffi.string(name)
        if name:find("^[^.].*%.app$") then
            local ok, a = pcall(read, folder, name)
            if ok and a then list[#list + 1] = a
            elseif not ok then log("app file %s left out: %s", name, tostring(a):gsub("^[^ ]*:%d+: ", "")) end
        end
    end
    glib.g_dir_close(dir)
    table.sort(list, function(a, b) if a.order ~= b.order then return a.order < b.order end; return a.file < b.file end)
    return list
end
return apps
