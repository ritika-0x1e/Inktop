-- For the actions that come with Inktop: may this be put here? Usage: luajit may-write.lua <path> [names]       names: what would be in it, one on each line of the input
-- Says why not, and ends with 1. The rules are in lib/places.lua.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local places = require("places")
local why = places.closed(arg[1]:match("^(.*)/[^/]*$") or "") or places.why(arg[1])
if not why and arg[2] == "names" then
    for name in io.lines() do
        if places.why(arg[1] .. "/" .. name:gsub("/+$", "")) then why = "There is a script or a program's folder in it: " .. name .. ". In documents that would become a program. Move it to books or pictures first."; break end
    end
end
if why then print(why); os.exit(1) end
