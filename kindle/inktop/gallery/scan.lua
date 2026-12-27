-- Finds the pictures that Files can show, with the day of each. A program of its own, so that the page does not wait for a full drive.
-- Usage: luajit scan.lua <result>       One line for each: <time> <size> <changed> <path>, separated by tabs. The result of the last time is
-- used again: a file with the same size and time of change is not opened a second time.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local kindle, fs, photo = require("kindle"), require("fs"), require("photo")
local result = arg[1]
local MOST, DEEPEST = 5000, 12
local known = {}
for line in (kindle.read(result) or ""):gmatch("[^\n]+") do
    local time, rest = line:match("^(%d+)\t(.*)$")
    if time then known[rest] = time end
end
local lines = {}
local function look(folder, deep)
    if deep > DEEPEST then return end
    for _, f in ipairs(fs.list(folder) or {}) do
        if #lines >= MOST or kindle.drive_taken() then return end
        if f.type == "folder" then look(f.path, deep + 1)
        elseif f.kind == "image" and f.size > 0 and not f.path:find("%c") then
            local rest = f.size .. "\t" .. f.time .. "\t" .. f.path
            lines[#lines + 1] = (known[rest] or photo.taken(kindle.read(f.path, 65536 + 200) or "") or f.time) .. "\t" .. rest
        end
    end
end
look(fs.root, 1)
os.exit(kindle.write(result, table.concat(lines, "\n") .. "\n") and 0 or 1)
