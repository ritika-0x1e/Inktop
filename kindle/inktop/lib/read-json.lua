-- Reads the answer of a search and writes only what we show, one result on each line, its values separated by tabs. A program of its own, without
-- rights, because the answer comes from a stranger. Usage: luajit read-json.lua <answer> <result> places|wallpapers [site]
--   places:      <name> <region and country> <latitude> <longitude>          rounded to one decimal, about 11 km
--   wallpapers:  <id> <width> <height> <bytes> <address of its page> <address of the picture> <address of the small one>
--                and a first line: pages <number of pages>
-- Exit code: 0 done, also with no results; 2 the answer was not understood.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local json = require("json")
local input, out = assert(io.open(arg[1], "rb")), assert(io.open(arg[2] .. ".new", "wb"))
require("sandbox").enter(200, 10)
local answer = json.read(input:read(1048577) or "")
if type(answer) ~= "table" then os.exit(2) end

local function words(v, most)               -- one line of text: no signs that end a line or turn the text around
    if type(v) ~= "string" then return "" end
    v = v:gsub("[%c\127]+", " "):gsub("\226\128[\139-\143\168-\174]", ""):gsub("\226\129[\166-\169]", ""):gsub("^ +", ""):gsub(" +$", "")
    return #v <= most and v or v:sub(1, most):gsub("[\128-\255]*$", "")
end
local function whole(v) return type(v) == "number" and v >= 1 and v < 2 ^ 31 and v == math.floor(v) and v or nil end
local function line(...) out:write(table.concat({ ... }, "\t"), "\n") end
local SITE = arg[4] or ""                   -- wallpapers: every address has to be on this site
local READ = {}
function READ.places()
    if answer.error == true then os.exit(2) end
    local list = answer.results
    if list == nil then return end          -- this is how it says that there are none
    if type(list) ~= "table" then os.exit(2) end
    for n = 1, math.min(#list, 20) do
        local p = list[n]
        local lat, lon = type(p) == "table" and p.latitude, type(p) == "table" and p.longitude
        if type(lat) == "number" and type(lon) == "number" and math.abs(lat) <= 90 and math.abs(lon) <= 180 and words(p.name, 80) ~= "" then
            local name, region, country = words(p.name, 80), words(p.admin1, 60), words(p.country, 60)
            line(name, region ~= "" and region ~= name and (region .. (country ~= "" and ", " or "")) .. country or country, string.format("%.1f", lat), string.format("%.1f", lon))
        end
    end
end
function READ.wallpapers()
    local list = answer.data
    if type(list) ~= "table" then os.exit(2) end
    line("pages", type(answer.meta) == "table" and whole(answer.meta.last_page) or 1)
    for n = 1, math.min(#list, 100) do
        local p = list[n]
        if type(p) == "table" then
            local id, w, h, bytes = p.id, whole(p.dimension_x), whole(p.dimension_y), whole(p.file_size)
            local small = type(p.thumbs) == "table" and p.thumbs.original          -- the others are cut to a wide shape
            local function site(v) return type(v) == "string" and #v < 300 and v:find("^https?://[%w.-]+/[%w/._-]+$") and ("." .. v:match("^%a+://([^/]+)")):sub(-#SITE - 1) == "." .. SITE and v end
            -- The site is asked for all of this already. Whatever it sends instead is left out here, before anything is downloaded
            if type(id) == "string" and id:find("^%w+$") and #id < 30 and w and h and bytes and p.purity == "sfw" and h > w and w * h <= 20000000 and bytes <= 10 * 1048576
                and (p.file_type == "image/jpeg" or p.file_type == "image/png") and site(p.url) and site(p.path) and site(small) then
                line(id, w, h, bytes, p.url, p.path, small)
            end
        end
    end
end
READ[arg[3]]()
assert(out:close())
os.exit(0)
