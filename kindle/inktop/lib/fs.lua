-- Files and folders on the Kindle's drive: listing, kinds, and what may be touched. Uses GLib, so that names are never read back from text.
local ffi = require("ffi")
local kindle = require("kindle")
ffi.cdef[[
void g_type_init(void);
void g_object_unref(void *);
void *g_file_new_for_path(const char *);
void *g_file_enumerate_children(void *, const char *, int, void *, void **);
void *g_file_enumerator_next_file(void *, void *, void **);
void *g_file_query_info(void *, const char *, int, void *, void **);
const char *g_file_info_get_name(void *);
int g_file_info_get_file_type(void *);
long long g_file_info_get_size(void *);
unsigned long long g_file_info_get_attribute_uint64(void *, const char *);
]]
local gio, gobject = ffi.load("libgio-2.0.so.0"), ffi.load("libgobject-2.0.so.0")
gobject.g_type_init()
local WANT = "standard::name,standard::type,standard::size,time::modified"
local TYPES = { [1] = "file", [2] = "folder", [3] = "link" }
local fs = { root = kindle.us }

local function facts(info)
    return { type = TYPES[gio.g_file_info_get_file_type(info)] or "other", size = tonumber(gio.g_file_info_get_size(info)),
        time = tonumber(gio.g_file_info_get_attribute_uint64(info, "time::modified")) }
end
function fs.look(path)                      -- what is there, without following a link. nil: nothing
    local file = gio.g_file_new_for_path(path)
    local info = gio.g_file_query_info(file, WANT, 1, nil, nil)
    gobject.g_object_unref(file)
    if info == nil then return nil end
    local f = facts(info); gobject.g_object_unref(info)
    return f
end
function fs.read_folder(path)               -- every entry, unsorted. nil: it cannot be read
    local file = gio.g_file_new_for_path(path)
    local all = gio.g_file_enumerate_children(file, WANT, 1, nil, nil)
    gobject.g_object_unref(file)
    if all == nil then return nil end
    local out = {}
    while true do
        local info = gio.g_file_enumerator_next_file(all, nil, nil)
        if info == nil then break end
        local f = facts(info)
        f.name = ffi.string(gio.g_file_info_get_name(info))
        f.path = path .. "/" .. f.name
        gobject.g_object_unref(info)
        out[#out + 1] = f
    end
    gobject.g_object_unref(all)
    return out
end

-- Below the drive, and no link on the way there
function fs.allowed(path)
    if path == fs.root then return true end
    if path:sub(1, #fs.root + 1) ~= fs.root .. "/" then return false end
    local at = fs.root
    for part in path:sub(#fs.root + 2):gmatch("[^/]+") do
        if part == "." or part == ".." then return false end
        at = at .. "/" .. part
        local f = fs.look(at)
        if f and f.type == "link" then return false end
    end
    return true
end

local KINDS = {}
for kind, endings in pairs({ image = "jpg jpeg png gif", archive = "zip tar gz tgz bz2 xz 7z rar", book = "epub pdf mobi azw azw3 kfx prc fb2 djvu cbz cbr",
    text = "txt md log conf ini csv json xml html htm sh lua app css js py c h yml yaml tsv url" }) do
    for e in endings:gmatch("%S+") do KINDS[e] = kind end
end
function fs.ending(name) return (name:match("^.+%.([%w_]+)$") or ""):lower() end
function fs.kind(f) return f.type == "file" and (KINDS[fs.ending(f.name)] or "file") or f.type end

local HIDDEN = { system = true, koreader = true, kmc = true, libkh = true, inktop = true }
local function natural(name) return (name:lower():gsub("%d+", function(d) return string.format("%012s", d):gsub(" ", "0") end)) end
function fs.list(path)                      -- as Files shows it: folders first, then by name
    local all = fs.read_folder(path)
    if not all then return nil end
    local out = {}
    for _, f in ipairs(all) do
        if f.name:sub(1, 1) ~= "." and not (path == fs.root and HIDDEN[f.name:lower()]) then
            f.label = f.name
            f.fixed = path == fs.root and f.name:lower() == "documents"        -- Amazon's own library: never renamed, moved or deleted here
            out[#out + 1] = f
        end
    end
    if path == fs.root then
        for name, label in pairs({ wallpapers = "Wallpapers", actions = "Actions" }) do
            local at = kindle.home .. "/" .. name
            local f = fs.look(at)
            if f and f.type == "folder" then f.name, f.label, f.path, f.fixed = name, label, at, true; out[#out + 1] = f end
        end
    end
    for _, f in ipairs(out) do f.kind = fs.kind(f); f.sort = (f.type == "folder" and "0" or "1") .. natural(f.label) end
    table.sort(out, function(a, b) if a.sort ~= b.sort then return a.sort < b.sort end; return a.name < b.name end)
    return out
end
function fs.title(path)
    if path == fs.root then return "Kindle" end
    if path == kindle.home .. "/wallpapers" then return "Wallpapers" end
    if path == kindle.home .. "/actions" then return "Actions" end
    return path:match("[^/]*$")
end
function fs.place(path)                     -- the whole way there, as Files names it: Kindle / Pictures / 2026
    local names, at = {}, path
    while at do table.insert(names, 1, fs.title(at)); at = fs.parent(at) end
    return table.concat(names, " / ")
end
function fs.parent(path)
    if path == kindle.home .. "/wallpapers" or path == kindle.home .. "/actions" then return fs.root end
    return path ~= fs.root and path:match("^(.*)/[^/]*$") or nil
end

function fs.wrong_name(name)                -- why this cannot be a name on the drive, or nil
    if name:match("^%s*$") then return "The name is empty." end
    if name:sub(1, 1) == "." then return "A name cannot start with a dot." end
    if name:find('[/\\:*?"<>|%c]') then return 'A name cannot contain / \\ : * ? " < > |' end
    if name:find("[%s.]$") or name:find("^%s") then return "A name cannot start or end with a space, or end with a dot." end
    if #name > 200 then return "The name is too long." end
end
function fs.free_name(folder, name)         -- "a.png" -> "a 2.png", the first that is not taken
    local stem, ending = name:match("^(.+)(%.[%w_]+)$")
    if not stem then stem, ending = name, "" end
    for n = 2, 999 do
        local try = stem .. " " .. n .. ending
        if not fs.look(folder .. "/" .. try) then return try end
    end
    return name
end
function fs.size_text(n)
    if n < 1000 then return n .. (n == 1 and " byte" or " bytes") end
    if n < 1024 * 1000 then return math.floor(n / 1024 + 0.5) .. " KB" end
    if n < 1024 * 1024 * 1000 then return string.format("%.1f MB", n / 1048576) end
    return string.format("%.1f GB", n / 1073741824)
end
function fs.date_text(t) return os.date("%d.%m.%Y", t) end
return fs
