-- Saves the picture behind a link into a folder. Usage: luajit save-link.lua <folder> <link>. Same rules as the browser: lib/fetch.lua.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local kindle, keep = require("kindle"), require("keep")
local folder, link = arg[1], arg[2]
if not link:find("://") then link = "https://" .. link end
local temp = kindle.tmp .. "/inktop-link." .. require("ffi").C.getpid()
local function call(...) local list = { ... }; for i, a in ipairs(list) do list[i] = kindle.quote(tostring(a)) end; return os.execute(table.concat(list, " ")) end
call(here .. "/luajit", here .. "/fetch.lua", link, temp, "picture")
local last, _, problem = (kindle.read(temp .. ".info.new") or ""):match("^([^\n]*)\n([^\n]*)\n([^\n]*)")
local ok = problem == ""
if ok then
    local code = call(here .. "/luajit", here .. "/picture.lua", temp .. ".new", temp .. ".test", 100, 100, "fit")
    if code ~= 0 and code ~= true then ok, problem = false, "This is not a picture we can open. Only JPEG, PNG and GIF are saved." end
end
local name
if ok then name, problem = keep.picture(temp .. ".new", folder); ok = name ~= nil end
for _, e in ipairs({ ".new", ".info.new", ".test.new", ".test.inv.new" }) do os.remove(temp .. e) end
print(ok and "Saved as " .. name or problem or "It could not be loaded.")
os.exit(ok and 0 or 1)
