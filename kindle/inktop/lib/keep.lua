-- Puts a downloaded picture into a folder. The name is made here, from the time, and never taken from a page.
local kindle = require("kindle")
local keep = {}
function keep.picture(from, folder)         -- the new name, or nil and why not
    local start = kindle.read(from, 8) or ""
    local ending = start:find("^\255\216\255") and "jpg" or start:find("^\137PNG") and "png" or start:find("^GIF8") and "gif"
    if not ending then return nil, "This is not a JPEG, PNG or GIF picture." end
    if kindle.drive_taken() then return nil, "A computer has the Kindle's drive. Eject it there, then try again." end
    os.execute("mkdir -p " .. kindle.quote(folder))
    local stem, n = "picture " .. os.date("%Y-%m-%d %H.%M"), 1
    local name = stem .. "." .. ending
    while kindle.exists(folder .. "/" .. name) do n = n + 1; name = stem .. " " .. n .. "." .. ending end
    if not kindle.write(folder .. "/" .. name, kindle.read(from)) then os.remove(folder .. "/" .. name .. ".new"); return nil, "It could not be saved. Is the drive full?" end
    return name
end
return keep
