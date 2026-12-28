-- Choosing a folder on the drive, to move or copy pictures to. o: ui, icon, title, start, change, cancel, choices: { { label, fn(folder), main } }
local fs, list, places = require("fs"), require("list"), require("places")
return function(ui, o)
    local px = ui.px
    local folder, page, taps = o.start, 1, {}
    if places.closed(folder) or not fs.look(folder) then folder = fs.root end
    local folders
    local function load()
        folders = {}
        for _, f in ipairs(places.list(folder) or {}) do if f.type == "folder" and not f.locked then folders[#folders + 1] = f end end
    end
    local function go(path) folder, page = path, 1; load(); o.change() end
    local function up() local p = fs.parent(folder); if p then go(p) end end
    local function on() page = page + 1; o.change() end
    local function back() page = page - 1; o.change() end
    local buttons = {}
    for n, c in ipairs(o.choices) do buttons[n] = function() c.fn(folder) end end
    load()
    return { where = function() return folder .. "\n" .. page end, compose = function(w, width, height)
        local y = list.head(ui, w, o.title, width, o.icon) + px(20)
        y = list.text(ui, w, folder == fs.root and "Choose a folder" or "To: " .. fs.place(folder), y, width, { size = 32, bold = true, cut = "start" }) + px(12)
        local rows = {}
        if folder ~= fs.root then rows[1] = { label = "\226\128\185  Back to " .. fs.title(fs.parent(folder)), key = "up", fn = up } end
        for _, f in ipairs(folders) do
            taps[f.path] = taps[f.path] or function() go(f.path) end
            rows[#rows + 1] = { label = f.label, key = f.path, fn = taps[f.path] }
        end
        if #folders == 0 then list.text(ui, w, "There are no folders in here.", y + #rows * px(106) + px(24), width) end
        page = list.put(ui, w, { rows = rows, top = y, bottom = list.bottom(ui, height), width = width, page = page, on = on, back = back })
        w:button("Cancel", o.cancel)
        if not places.closed(folder) then for n, c in ipairs(o.choices) do if c.main then w:main(c.label, buttons[n]) else w:button(c.label, buttons[n]) end end end
    end }
end
