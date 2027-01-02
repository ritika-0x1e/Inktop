-- Gallery: the pictures on the drive by date, one on the whole page, and what can be done with them. docs/files.md, "Gallery".
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local kindle, fs, photo, paper = require("kindle"), require("fs"), require("photo"), require("paper")
local list, screens, icons, thumbs = require("list"), require("screens"), require("icons"), require("thumbs")
local folders, places = require("gallery-folders"), require("places")
local page_maker = require("pages")
local photo_page, folder_page, find_page, rotate_page, crop_page = require("photo-page"), require("folder-page"), require("find-page"), require("rotate-page"), require("crop-page")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests
local px = ui.px
local ACROSS, GAP, HEADING = 3, 24, 52
local ICON = icons.load(here .. "/icons/gallery.svg") or nil
local LIST = kindle.tmp .. "/inktop-gallery.list"

local win = ui.page()
win.name = "L:A_N:application_PC:T_ID:org.inktop.gallery"
win.holds, win.buffered, win.flat = true, true, true
local view, grid
local message = require("message")(ui, win)
local all, by_path, loaded = {}, {}, false              -- newest first. all: as the view Date shows them, the same picture once
local every, order = {}, nil                            -- every: with all copies, for the view Folder. order: the pictures in the order of the present view
local by_folder = kindle.settings().gallery_view == "folder"
local marked, page = nil, 1                  -- marked: path -> true while selecting
local wallpaper                                         -- the path of the present one
local glass = require("glass")(ui, win, true)
local function change() glass.change(view) end
local function show(v) view = v; change() end
local composed                              -- the view that was there before
function win.compose(w, width, height)
    w.steady = view.typing and w.typing or view.steady and composed == view or false          -- steady: a button that changes does not stop the next touch
    composed = view
    w.typing = view.typing
    view.compose(w, width, height)
end
function win.swipe(way) if view.swipe then view.swipe(way) end end
local small = thumbs.new({ ui = ui, name = "small", most = 40, change = function() if view == grid then change() end end })          -- 40 of them take 7 MB of /tmp

local away = { compose = function(w, width)
    local y = list.head(ui, w, "Gallery", width, ICON) + px(32)
    list.text(ui, w, "The drive is in use by a computer. Eject the Kindle there. The Gallery then goes on by itself.", y, width)
    w:button("Close", ui.quit)
end }
local function taken() if kindle.drive_taken() then small:stop(); show(away); return true end; return false end

-- Finding them -------------------------------------------------------------------------------------------------------------------
local pages                                             -- worked out again when the list or the size of the page changes
local function read_list()
    all, every, by_path, pages, order = {}, {}, {}, nil, nil
    for time, copies, sum, size, changed, path in (kindle.read(LIST) or ""):gmatch("(%d+)\t(%-?%d+)\t(%S+)\t(%d+)\t(%d+)\t([^\n]+)\n") do
        local p = { path = path, same = copies ~= "0" and sum ~= "-" and size .. " " .. sum or nil, name = path:match("[^/]*$"), time = tonumber(time), size = tonumber(size), changed = tonumber(changed) }
        p.day = os.date("%Y-%m-%d", p.time)
        every[#every + 1] = p; by_path[path] = p
        if copies ~= "-1" then all[#all + 1] = p end
    end
    local function newer(a, b) if a.time ~= b.time then return a.time > b.time end; return a.path < b.path end
    table.sort(all, newer); table.sort(every, newer)
    wallpaper = paper.file(kindle.settings())
end
local scanning
local function scan(done)
    if scanning then scanning = done or true; return end                     -- once more afterwards
    scanning = false
    kindle.start({ here .. "/luajit", here .. "/scan.lua", LIST }, function()
        local again = scanning
        scanning = nil
        if view == away then return end
        read_list(); loaded = true
        if marked then for path in pairs(marked) do if not by_path[path] then marked[path] = nil end end end
        if type(done) == "function" then done() end
        if again then return scan(again) end
        if view == grid then change() end
    end)
end
local function open_grid(said) if taken() then return end; message.say(said); marked = nil; wallpaper = paper.file(kindle.settings()); show(grid) end
local function after_change(said) scan(function() if view ~= away then open_grid(said) end end) end      -- the list first, so that nothing that is gone still shows
local function problem(title, text, back) show(screens.text(ui, { title = title, icon = ICON, text = text, close = back or open_grid, change = change })) end

-- What can be done with them -------------------------------------------------------------------------------------------------------
local function counted(n) return n == 1 and "1 picture" or n .. " pictures" end
local function set_wallpaper(p, back)
    if taken() then return end
    kindle.change({ "sh", kindle.home .. "/actions/builtin/set-wallpaper.sh", p.path }, function(code)
        if code ~= 0 then return problem("Set as wallpaper", "It could not be saved. Is the drive full?") end
        scan(function() if view ~= away then open_grid(paper.file(kindle.settings()) == p.path and "This is the wallpaper now" or "The wallpaper now. A copy is in Wallpapers") end end)
    end)
end
local function no_wallpaper()
    local back = view
    show(screens.confirm(ui, { title = "No wallpaper?", icon = ICON, text = "The home gets a plain page. The picture itself stays.", yes = "No wallpaper", cancel = function() show(back) end, done = function()
        if taken() then return end
        local good = kindle.set("wallpaper", "")
        if good then kindle.tell_home("reload") end
        open_grid(good and "The home has a plain page now" or "Not saved. Is the drive full?")
    end }))
end
local function was_wallpaper(paths)          -- the setting must not name a picture that is gone. Says so, for the message
    for _, path in ipairs(paths) do
        if path == wallpaper then kindle.set("wallpaper", ""); kindle.tell_home("reload"); return ". The home has a plain page now" end
    end
    return ""
end
local function copy_beside(p, o)            -- a program makes a file out of a picture, which is then put beside it. o: title, word (at the end of its name), program, args, problems (by exit code)
    if taken() then return end
    local temp = kindle.here .. "/" .. o.word
    local from, stopped = temp .. ".new", false
    local argv = { here .. "/luajit", here .. "/" .. o.program, p.path, temp }
    for _, a in ipairs(o.args) do argv[#argv + 1] = a end
    local pid = kindle.change(argv, function(code)
        if stopped or code ~= 0 then
            os.remove(from)
            if view ~= away then if stopped then open_grid("Nothing was saved") else problem(o.title, o.problems[code] or o.problems[1]) end end
            return
        end
        if taken() then os.remove(from); return end
        local folder, stem = p.path:match("^(.*)/([^/]*)$")
        local name = stem:gsub("%.[%w_]+$", "") .. " " .. o.word .. ((kindle.read(from, 3) or "") == "\255\216\255" and ".jpg" or ".png")
        if fs.look(folder .. "/" .. name) then name = fs.free_name(folder, name) end
        local started, why = places.change({ what = "put", from = from, to = folder .. "/" .. name, like = p.path }, function(result)          -- with the time of the first one, so that it stands beside it
            if result ~= 0 then return problem(o.title, "The copy could not be saved. Is the drive full?") end
            after_change("Saved as " .. name)
        end)
        if not started then os.remove(from); problem(o.title, why or "It could not be started.") end
    end)
    show(screens.busy(ui, { title = o.title, icon = ICON, text = "Saving a copy...", stop = function() stopped = true; kindle.stop(pid) end }))
end
local function too_large(p, w, h) return w and w * h > 12600000 or p.size > 40 * 1048576 end          -- the limits of rotate.lua and cut.lua
local function rotate(p)
    if taken() then return end
    local before = view
    if too_large(p, photo.size(kindle.read(p.path, 2 * 1048576) or "")) then return problem("Rotate", "This picture is too large to turn here.", function() show(before) end) end
    local v = rotate_page(ui, win, { photo = p, icon = ICON, change = change, cancel = function() show(before) end, save = function(quarters)
        copy_beside(p, { title = "Rotate", word = "rotated", program = "rotate.lua", args = { quarters }, problems = { "This picture could not be turned.", [3] = "This picture is too large to turn here." } })
    end })
    show(v); v.start()
end
local function crop(p)
    if taken() then return end
    local before = view
    local function back() show(before) end
    local w, h = photo.upright(kindle.read(p.path, 2 * 1048576) or "")
    local was = fs.look(p.path)
    if too_large(p, w, h) then return problem("Crop", "This picture is too large to crop here.", back) end
    if not w or w < 1 or h < 1 or not was then return problem("Crop", "This picture cannot be shown.", back) end
    local CHANGED = "This picture has changed meanwhile. Nothing was saved."
    local v = crop_page(ui, win, { photo = p, width = w, height = h, icon = ICON, change = change, cancel = back, save = function(f)
        if taken() then return end
        local is = fs.look(p.path)
        if not is or is.size ~= was.size or is.time ~= was.time then return scan(function() if view ~= away then problem("Crop", CHANGED) end end) end
        copy_beside(p, { title = "Crop", word = "cropped", program = "cut.lua", args = { f.x, f.y, f.w, f.h, w, h }, problems = { "This picture could not be cropped.", [3] = "This picture is too large to crop here.", [4] = CHANGED } })
    end })
    show(v); v.start()
end
local function rename(p)
    local back = view
    local stem, ending = p.name:match("^(.+)(%.[%w_]+)$")
    show(screens.ask(ui, { title = "Rename", icon = ICON, question = p.name, text = stem, change = change, paste = kindle.pasted, cancel = function() show(back) end, done = function(typed)
        local name = typed .. ending         -- the ending stays: it says what kind of picture it is
        if name == p.name then show(back); return end
        local folder = p.path:match("^(.*)/")
        local wrong = typed == "" and "The name is empty." or fs.wrong_name(name) or fs.look(folder .. "/" .. name) and name:lower() ~= p.name:lower() and "There is already something with this name."
        if wrong then return wrong end
        if taken() then return end
        local pid, why = places.change({ what = "move", from = p.path, to = folder .. "/" .. name }, function(code)
            if code ~= 0 then return problem("Rename", "It could not be renamed.") end
            if p.path == wallpaper then kindle.set("wallpaper", name); kindle.tell_home("reload") end
            after_change("Renamed to " .. name)
        end)
        if not pid then return why or "It could not be started." end
    end }))
end
local last_folder
local function move(photos)                  -- or copy. Never over something that is there: then the new one gets a number
    local back = view
    local function put(moving) return function(folder)
        if taken() then return end
        if moving and #photos == 1 and photos[1].path:match("^(.*)/") == folder then return problem("Move", "It is in this folder already.", function() show(back) end) end
        last_folder = folder
        local n, done, stopped = 0, {}, false
        local pid
        local verb = moving and "Moved " or "Copied "
        local function finish(why)
            local more = moving and was_wallpaper(done) or ""
            if why then return scan(function() if view ~= away then problem(moving and "Move" or "Copy", why .. (#done > 0 and "\n" .. verb .. counted(#done) .. " before that." or "")) end end) end
            local state = folders.state(folder)
            after_change(verb .. counted(#done) .. " to " .. fs.title(folder) .. (state ~= "shown" and state ~= "added" and ", which is not shown here" or "") .. more)
        end
        local function next_one()
            n = n + 1
            local p = photos[n]
            if not p then return finish() end
            if stopped then return finish("Stopped.") end
            if moving and p.path:match("^(.*)/") == folder then return next_one() end
            local name = fs.look(folder .. "/" .. p.name) and fs.free_name(folder, p.name) or p.name
            local to = folder .. "/" .. name
            if taken() then return end
            local why
            pid, why = places.change({ what = moving and "move" or "copy", from = p.path, to = to, times = true }, function(code)
                if code == 0 then done[#done + 1] = p.path; return next_one() end
                finish(stopped and "Stopped." or p.name .. " did not work. Is the drive full?")
            end)
            if not pid then finish(p.name .. ": " .. (why or "It could not be started.")) end
        end
        show(screens.busy(ui, { title = moving and "Moving..." or "Copying...", icon = ICON, text = counted(#photos), stop = function() stopped = true; if pid then kindle.stop(pid) end end }))
        next_one()
    end end
    local choices = { { label = "Copy here", fn = put(false) }, { label = "Move here", fn = put(true), main = true } }
    for _, p in ipairs(photos) do if places.why(p.path) then choices = { { label = "Copy here", fn = put(false), main = true } }; break end end
    show(folder_page(ui, { icon = ICON, title = #photos == 1 and photos[1].name or counted(#photos), start = last_folder or fs.root, change = change, cancel = function() show(back) end,
        choices = choices }))
end
local function delete(photos)
    for _, p in ipairs(photos) do
        local why, before = places.why(p.path), view
        if why then return problem("Delete", (#photos > 1 and p.name .. ": " or "") .. why, function() show(before) end) end
    end
    local back, is, copies = view, false, 0
    for _, p in ipairs(photos) do is = is or p.path == wallpaper; end
    local going, counted_too = {}, {}
    for _, p in ipairs(photos) do going[p.path] = true; if p.same then counted_too[p.same] = true end end
    for _, p in ipairs(every) do if p.same and counted_too[p.same] and not going[p.path] then copies = copies + 1 end end
    local what = #photos == 1 and '"' .. photos[1].name .. '"' or counted(#photos)
    show(screens.confirm(ui, { title = "Delete " .. what .. "?", icon = ICON, text = "There is no recycle bin: this cannot be undone."
        .. (is and (#photos == 1 and " It is the wallpaper. The home then gets a plain page." or " One of them is the wallpaper. The home then gets a plain page.") or "")
        .. (copies == 0 and "" or #photos > 1 and "\n\nThere are more copies of some of them. Those stay, and show here afterwards."
            or "\n\nThere " .. (copies == 1 and "is 1 more copy" or "are " .. copies .. " more copies") .. " of this picture. Only the one shown is deleted: " .. fs.place(photos[1].path:match("^(.*)/")) .. "."), yes = "Delete", cancel = function() show(back) end, done = function()
        if taken() then return end
        local paths = {}
        for n, p in ipairs(photos) do paths[n] = p.path end
        local pid, why = places.change({ what = "delete", paths = paths }, function(code)
            local gone = {}
            for _, path in ipairs(paths) do if not fs.look(path) then gone[#gone + 1] = path end end
            local more = was_wallpaper(gone)
            if code ~= 0 then return scan(function() if view ~= away then problem("Delete", "Not everything could be deleted.") end end) end
            after_change("Deleted " .. what .. more)
        end)
        if not pid then problem("Delete", why or "It could not be started.") end
    end }))
end
local function details(p)
    local back = view
    if taken() then return end
    local w, h = photo.size(kindle.read(p.path, 2 * 1048576) or "")
    show(screens.text(ui, { title = "Details", icon = ICON, close = function() show(back) end, change = change, text = "Name: " .. p.name .. "\nSize: " .. fs.size_text(p.size) .. (w and ", " .. w .. " x " .. h .. " pixels" or "")
        .. "\nDate: " .. fs.date_text(p.time) .. os.date(" %H:%M", p.time) .. (p.time ~= p.changed and "\nFile changed: " .. fs.date_text(p.changed) or "")
        .. "\nFolder: " .. fs.place(p.path:match("^(.*)/")) .. (p.path == wallpaper and "\nThis is the wallpaper." or "") }))
end
local one                                    -- the page of a single picture
local function menu(p)
    wallpaper = paper.file(kindle.settings())
    local shut = places.why(p.path)          -- a protected place: its pictures can be looked at and copied
    local rows = { p.path == wallpaper and { label = "No wallpaper", fn = no_wallpaper } or { label = "Set as wallpaper", fn = function() set_wallpaper(p) end },
        not shut and { label = "Rotate", fn = function() rotate(p) end, note = "saves a copy" } or false, not shut and { label = "Crop", fn = function() crop(p) end, note = "saves a copy" } or false,
        not shut and { label = "Rename", fn = function() rename(p) end } or false,
        { label = shut and "Copy" or "Move or copy", fn = function() move({ p }) end }, { label = "Details", fn = function() details(p) end }, not shut and { label = "Delete", fn = function() delete({ p }) end } or false }
    for n = #rows, 1, -1 do if not rows[n] then table.remove(rows, n) end end
    local v = { compose = function(w, width, height)
        list.put(ui, w, { rows = rows, top = list.head(ui, w, p.name, width, ICON), bottom = list.bottom(ui, height), width = width })
        w:button("Back", function() show(one) end)
    end }
    show(v)
end

-- The page with all of them -------------------------------------------------------------------------------------------------------
local TODAY, YESTERDAY
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local function day_words(p)
    if p.day == TODAY then return "Today" elseif p.day == YESTERDAY then return "Yesterday" end
    local d = os.date("*t", p.time)
    return d.day .. " " .. MONTHS[d.month] .. " " .. d.year
end
-- The view Folder: one group for each folder, the one with the newest picture first
local function folder_words(folder)
    if folder == fs.root then return "Screenshots" end
    local function below(top) return folder:sub(1, #top + 1) == top .. "/" and folder:sub(#top + 2):gsub("/", " / ") or nil end
    if folder == folders.WALLPAPERS then return "Wallpapers" end
    if below(folders.WALLPAPERS) then return "Wallpapers / " .. below(folders.WALLPAPERS) end
    local first = folder:match("^" .. fs.root:gsub("%p", "%%%0") .. "/([^/]+)")
    if first and first:lower() == "pictures" then return below(fs.root .. "/" .. first) or "Pictures" end
    local top                               -- the added folder that it is in, the nearest one
    for _, a in ipairs(folders.added(kindle.settings())) do if (folder == a.path or below(a.path)) and #a.path > #(top or "") then top = a.path end end
    if not top then return fs.title(folder) end
    return top:match("[^/]*$") .. (below(top) and " / " .. below(top) or "")
end
local function set_order()                  -- each picture gets the heading it stands under
    order = all
    if not by_folder then for _, p in ipairs(all) do p.group, p.heading = p.day, day_words(p) end; return end
    local groups, words = {}, {}
    for _, p in ipairs(every) do            -- they are sorted, so the first one in a folder is its newest
        local folder = p.path:match("^(.*)/")
        if not words[folder] then words[folder] = { folder_words(folder) }; groups[#groups + 1] = words[folder] end
        p.group, p.heading = folder, words[folder][1]
        table.insert(words[folder], p)
    end
    order = {}
    for _, g in ipairs(groups) do for n = 2, #g do order[#order + 1] = g[n] end end
end
local function lay_out(width, height)        -- pages of things with a place: a heading or a picture
    TODAY, YESTERDAY = os.date("%Y-%m-%d"), os.date("%Y-%m-%d", os.time() - 86400)
    set_order()
    local side = math.floor((width - px(112) - (ACROSS - 1) * px(GAP)) / ACROSS)
    local out = page_maker(order, { top = px(ui.style.head) + px(3) + px(4), bottom = list.bottom(ui, height), buttons = px(84) + px(4), side = side, high = side, heading = px(HEADING),
        line = px(16), gap = px(GAP), left = px(56), across = ACROSS })
    out.side, out.width, out.height = side, width, height
    return out
end
local taps, holds = {}, {}
local function open_one(path)
    message.say(nil)
    one = photo_page(ui, win, { all = function() return order or all end, path = path, change = change, menu = menu, back = function(at)
        for n, p in ipairs(pages or {}) do if at and p.first <= at then page = n end end
        open_grid()
    end })
    view = one; one.load()
end
local function tap_of(path)
    taps[path] = taps[path] or function()
        if marked then marked[path] = not marked[path] or nil; return change() end
        if by_path[path] and not taken() then small:stop(); open_one(path) end
    end
    return taps[path]
end
local function hold_of(path)
    holds[path] = holds[path] or function() if not marked then message.say(nil); marked = { [path] = true }; change() end end
    return holds[path]
end
local function chosen() local out = {}; for _, p in ipairs(order or all) do if marked[p.path] then out[#out + 1] = p end end; return out end
local function on() page = page + 1; change() end
local function back() page = page - 1; change() end
local function select() message.say(nil); marked = {}; change() end
local function unmark() marked = nil; change() end
local function delete_chosen() local c = chosen(); if #c > 0 then delete(c) end end
local function move_chosen() local c = chosen(); if #c > 0 then move(c) end end
local function find() message.say(nil); small:stop(); find_page(ui, win, { icon = ICON, message = message, change = change, show = show, is = function(v) return view == v end, away = taken, back = function() after_change() end, set_wallpaper = set_wallpaper }) end
-- The folders that were added in Files
local function folder_menu()
    if taken() then return end
    message.say(nil)
    local at, rows = 1, {}
    for n, a in ipairs(folders.added(kindle.settings())) do
        rows[n] = { label = a.name:gsub("/", " / "), key = a.path, note = a.there and "Remove" or "Not there. Remove", fn = function()
            show(screens.confirm(ui, { title = "Remove from Gallery?", icon = ICON, text = a.name:gsub("/", " / ") .. "\n\nThe folder and its pictures stay on the drive. Only the Gallery does not show them any more.", yes = "Remove", cancel = folder_menu, done = function()
                if taken() then return end
                if folders.remove(a.path) then after_change("Removed from the Gallery: " .. a.path:match("[^/]*$")) else problem("Remove from Gallery", "It could not be saved. Is the drive full?") end
            end }))
        end }
    end
    local on, back = function() at = at + 1; change() end, function() at = at - 1; change() end
    show({ where = function() return at end, compose = function(w, width, height)
        local y = list.head(ui, w, "Folders in the Gallery", width, ICON) + px(28)
        y = list.text(ui, w, "Always shown: Wallpapers, pictures, and screenshots. To add a folder: in Files, hold it, then tap Show in Gallery.", y, width, { size = 32 }) + px(20)
        if #rows == 0 then list.text(ui, w, "No folder was added.", y + px(12), width) end
        at = list.put(ui, w, { rows = rows, top = y, bottom = list.bottom(ui, height), width = width, page = at, on = on, back = back })
        w:button("Back", function() open_grid() end)
    end })
end
local function show_by(folder) return function()
    if by_folder == folder then return end
    message.say(nil)
    by_folder, pages, page = folder, nil, 1
    if not kindle.drive_taken() then kindle.set("gallery_view", folder and "folder" or "date") end
    change()
end end
local by_date, by_name = show_by(false), show_by(true)
local SWITCH = 256
local function switch(w, right)             -- Date | Folder, as high as the button beside it and in the same look
    local y, h, half = px(list.HEAD_BUTTON.y), px(list.HEAD_BUTTON.h), px(SWITCH / 2)
    local x = right - 2 * half
    for n, part in ipairs({ { "Date", by_date, not by_folder }, { "Folder", by_name, by_folder } }) do
        w:put({ x = x + (n - 1) * half, y = y, w = half, h = h, fn = part[2], key = "show " .. part[1] .. (part[3] and " on" or ""), paint = function(p, i)
            p:box(x, y, 2 * half, h, { fill = "page", border = "border", corner = px(18) })          -- each part draws its half of the same box
            if part[3] then p:box(i.x + px(7), y + px(7), half - px(14), h - px(14), { fill = "text", corner = px(12) }) end
            p:text({ label = part[1], size = 30, bold = part[3], role = part[3] and "page" or "text", align = "center", x = i.x, y = i.y, w = i.w, h = i.h })
        end })
    end
end
grid = { where = function() return page end, busy = function() return small.job ~= nil end, swipe = function(way) if pages and pages[page + way] then page = page + way; change() end end, compose = function(w, width, height)
    if not pages or pages.width ~= width or pages.height ~= height then pages = lay_out(width, height) end
    local n = marked and #chosen() or 0
    message.rest = marked and (n == 0 and "Tap pictures to select them" or n .. " selected") or nil
    local top = list.head(ui, w, "Gallery", width, ICON, not marked and (wallpaper and px(290) or 0) + (#all > 0 and px(SWITCH + 20) or 0), message)
    if not marked and #all > 0 then switch(w, list.right(ui, w, width) - (wallpaper and px(290) or 0)) end
    if not marked and wallpaper then
        w:put({ x = list.right(ui, w, width) - px(270), y = px(list.HEAD_BUTTON.y), w = px(270), h = px(list.HEAD_BUTTON.h), fn = no_wallpaper, key = "No wallpaper", paint = function(p, i)
            p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(18) })
            p:text({ label = "No wallpaper", size = 30, align = "center", x = i.x, y = i.y, w = i.w, h = i.h })
        end })
    end
    if #all == 0 then
        list.text(ui, w, loaded and "There are no pictures yet. Copy some to the folder pictures, save one in the Browser, or tap Find wallpapers. In Files, the menu of a folder has Show in Gallery." or "Looking for pictures...", top + px(32), width)
        w:button("Close", ui.quit); w:button("Find wallpapers", find); w:button("Menu", folder_menu); return
    end
    page = math.max(1, math.min(page, #pages))
    local side, high, wanted = pages.side, pages.high, {}
    for _, i in ipairs(pages[page]) do
        if i.heading then
            w:put({ x = px(56), y = i.y, w = width - px(112), h = px(HEADING), key = "day " .. i.heading, paint = function(p, o)
                p:text({ label = i.heading, size = 30, bold = true, cut = "start", x = o.x, y = o.y, w = o.w, h = o.h }) end })
        else
            local p0 = i.photo
            local key = p0.path .. "|" .. p0.changed .. "|" .. p0.size .. "|" .. high          -- the window changes its height once at the start
            local state, is, picked = small:state(key), p0.path == wallpaper, marked and marked[p0.path]
            wanted[#wanted + 1] = { key = key, make = function(file, done, started)
                started(kindle.picture(p0.path, file, side, high, "cover", function(code) done(code == 0) end)) end }
            w:put({ x = i.x, y = i.y, w = side, h = high, fn = tap_of(p0.path), hold = hold_of(p0.path),
                key = table.concat({ "photo", p0.path, tostring(state and "ready" or state), is and "wallpaper" or "", marked and (picked and "picked" or "free") or "" }, "|"), paint = function(p, o)
                local pressed = o.pressed
                p.swap = false
                if state then p:picture(state, o.x, o.y)
                else p:text({ label = state == false and "Cannot be shown\n" .. p0.name or p0.name, size = 26, wrap = true, x = o.x + px(16), w = side - px(32), y = o.y, h = high }) end
                if is then
                    p:box(o.x, o.y + high - px(48), side, px(48), { fill = "page", border = "border" })
                    p:text({ label = "Wallpaper", size = 26, bold = true, align = "center", x = o.x, w = side, y = o.y + high - px(48), h = px(48) })
                end
                p:box(o.x, o.y, side, high, { border = "border", line = pressed and px(20) or picked and px(10) or px(3) })
                if marked then
                    p:box(o.x + px(20), o.y + px(20), px(56), px(56), { fill = picked and "text" or "page", border = picked and "page" or "border", corner = px(10) })
                    if picked then p:icon({ field = 28, { { "move_to", 5, 15 }, { "line_to", 12, 22 }, { "line_to", 23, 7 }, stroke = "page", width = 4 } }, o.x + px(28), o.y + px(28), px(40)) end
                end
            end })
        end
    end
    if #pages > 1 then list.pages(ui, w, { page = page, pages = #pages, bottom = list.bottom(ui, height), width = width, back = back, on = on }) end
    if marked then w:button("Cancel", unmark); w:button("Move", move_chosen); w:button("Delete", delete_chosen)
    else w:button("Close", ui.quit); w:button("Select", select); w:button("Find wallpapers", find); w:button("Menu", folder_menu) end
    if not kindle.drive_taken() then small:want(wanted) end
end }

kindle.events(ui, {
    drive = function(gone)
        if gone then small:stop(); show(away)
        else ui.after(1000, function() if view == away and not kindle.drive_taken() then open_grid(); scan() end end) end
    end,
    dark = function() ui.set_inverted(kindle.dark(ui.inverted), win) end,
})
ui.inverted = kindle.dark()
places.tidy()
view = grid; glass.start(grid)
read_list()                                  -- what was there the last time shows at once
if #all > 0 then loaded = true end
win:show()
scan()
ui.run()
small:stop()
os.exit(0)
