-- Which folders the Gallery shows: a short list, not the whole drive. For the Gallery, its scan and Files.
-- Always inktop/wallpapers and pictures. The owner adds others in Files; they are kept in settings.conf as gallery_folders=Trip|Photos/2025
-- "|" cannot be in a name on the drive.
local kindle, fs = require("kindle"), require("fs")
local folders = { WALLPAPERS = kindle.home .. "/wallpapers" }
local NEVER = {}
for name in ("system documents books koreader verso kterm kmc libkh extensions"):gmatch("%S+") do NEVER[name] = true end

local function inktop(path, name)           -- Inktop itself, or an old version that was kept beside it
    if name == "inktop" or name:find("^inktop[%s._-]*v?%d") or name:find("^inktop[%s._-]*version") or name:find("^inktop[%s._-]*old") or name:find("^inktop[%s._-]*ba[ck]") then return true end
    return kindle.exists(path .. "/connect.sh") and fs.look(path .. "/ui") ~= nil
end
function folders.never(path)                -- not shown, whatever was added: one of the names on the way there is reserved
    if path == folders.WALLPAPERS then return false end
    if path:sub(1, #folders.WALLPAPERS + 1) == folders.WALLPAPERS .. "/" then return folders.reserved_below(folders.WALLPAPERS, path) end
    if path == fs.root or not fs.allowed(path) then return true end
    return folders.reserved_below(fs.root, path)
end
function folders.reserved(path)             -- the last name alone
    local name = path:match("[^/]*$"):lower()
    return name:sub(1, 1) == "." or name:find("%.sdr$") ~= nil or NEVER[name] or inktop(path, name) or false
end
function folders.reserved_below(top, path)
    local at = top
    for part in path:sub(#top + 2):gmatch("[^/]+") do at = at .. "/" .. part; if folders.reserved(at) then return true end end
    return false
end

function folders.added(settings)            -- as they stand in the settings: { path, there }. Also those that are gone
    local out, seen = {}, {}
    for word in (settings.gallery_folders or ""):gmatch("[^|]+") do
        local name = word:gsub("^[%s/]+", ""):gsub("[%s/]+$", "")
        local path = fs.root .. "/" .. name
        if name ~= "" and not seen[path] then
            seen[path] = true
            local f = not folders.never(path) and fs.look(path)
            out[#out + 1] = { path = path, name = name, there = f and f.type == "folder" or false }
        end
    end
    return out
end
local function save(list)
    local names = {}
    for n, a in ipairs(list) do names[n] = a.name end
    return kindle.set("gallery_folders", #names > 0 and table.concat(names, "|") or false)
end
function folders.add(path)
    local list = folders.added(kindle.settings())
    list[#list + 1] = { name = path:sub(#fs.root + 2) }
    return save(list)
end
function folders.remove(path)
    local list = {}
    for _, a in ipairs(folders.added(kindle.settings())) do if a.path ~= path then list[#list + 1] = a end end
    return save(list)
end
local function within(path, top) return path == top or path:sub(1, #top + 1) == top .. "/" end
function folders.pictures(path) return (path:sub(#fs.root + 2) .. "/"):lower():find("^pictures/") ~= nil end
function folders.state(path)                -- "never", "added", "shown" (always, or with a folder above it), or "no"
    if path:find("[%c|]") or folders.never(path) then return "never" end
    local shown = within(path, folders.WALLPAPERS) or folders.pictures(path)
    for _, a in ipairs(folders.added(kindle.settings())) do
        if a.path == path then return "added" end
        shown = shown or a.there and within(path, a.path)
    end
    return shown and "shown" or "no"
end
return folders
