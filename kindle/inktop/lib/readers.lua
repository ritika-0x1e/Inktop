-- The programs that the tile Read can open. `reader=` in settings.conf names one: amazon, koreader or verso. Without it, Amazon's.
-- KOReader and Verso pause the window manager while they run and open Amazon's home at their end, see docs/device.md.
-- Amazon's reader has no command (argv): its books open from Amazon's library, so it is opened like the tile Kindle.
local kindle = require("kindle")
local readers = {}
local ALL = {
    { id = "amazon", name = "Amazon's" },
    { id = "koreader", name = "KOReader", argv = { kindle.koreader .. "/koreader.sh", "--asap" } },
    { id = "verso", name = "Verso", argv = { kindle.us .. "/verso/verso.sh" } },
}
local function there(r) return not r.argv or kindle.exists(r.argv[1]) end
function readers.installed()                -- Amazon's is always there
    local list = {}
    for _, r in ipairs(ALL) do if there(r) then list[#list + 1] = r end end
    return list
end
function readers.chosen(settings)           -- the one to open, and the name of the chosen one if that is not there
    local id = settings.reader or ""
    for _, r in ipairs(ALL) do
        if r.id == id then
            if there(r) then return r end
            return ALL[1], r.name
        end
    end
    return ALL[1], id ~= "" and '"' .. id:sub(1, 30) .. '"' or nil
end
return readers
