-- Actions: shell scripts in inktop/actions/ that become entries in Files' menu. docs/files.md describes their header lines.
-- Only these two folders are read, because the scripts run as root.
local kindle, fs, header = require("kindle"), require("fs"), require("header")
local actions = {}

function actions.all()                      -- read again each time, so that a new one shows up at once
    local out = {}
    for _, folder in ipairs({ kindle.home .. "/actions", kindle.home .. "/actions/builtin" }) do
        local list = {}
        for _, f in ipairs(fs.read_folder(folder) or {}) do
            if f.type == "file" and f.name:find("^[^.].*%.sh$") then
                local a = header.read(kindle.read(f.path, 8000) or "")
                a.path, a.file, a.name = f.path, f.name, a.name or f.name
                list[#list + 1] = a
            end
        end
        table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
        for _, a in ipairs(list) do out[#out + 1] = a end
    end
    return out
end

local function matches(a, f)
    local kind = fs.kind(f)
    if kind == "link" or kind == "other" then return false end
    return a.kinds.any or a.kinds[kind] or f.type == "file" and (a.kinds.file or a.endings[fs.ending(f.name)]) or false
end
function actions.fitting(files)             -- those for all of these files, and then the ones that cannot be used
    local good, bad = {}, {}
    for _, a in ipairs(actions.all()) do
        if a.wrong then bad[#bad + 1] = a
        else
            local fits = #files == 1 or a.many
            for _, f in ipairs(files) do fits = fits and matches(a, f) end
            if fits then good[#good + 1] = a end
        end
    end
    return good, bad
end
return actions
