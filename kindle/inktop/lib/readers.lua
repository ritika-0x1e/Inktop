-- The programs that the tile Read can open. `reader=` in settings.conf names one; if it is missing, the other opens. KOReader is the default.
-- Both pause the window manager while they run and open Amazon's home at their end, see docs/device.md.
local kindle = require("kindle")
local readers = {}
local ALL = {
    { id = "koreader", name = "KOReader", argv = { kindle.koreader .. "/koreader.sh", "--asap" } },
    { id = "verso", name = "Verso", argv = { kindle.us .. "/verso/verso.sh" } },
}
function readers.installed()
    local list = {}
    for _, r in ipairs(ALL) do if kindle.exists(r.argv[1]) then list[#list + 1] = r end end
    return list
end
function readers.chosen(settings)           -- nil when there is none
    local list = readers.installed()
    for _, r in ipairs(list) do if r.id == settings.reader then return r end end
    return list[1]
end
return readers
