-- Files: browse, open, select, new folder, rename, copy, move, delete. Everything else is an action, a script. See docs/files.md.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local kindle, fs, actions, gallery = require("kindle"), require("fs"), require("actions"), require("gallery-folders")
local places = require("places")
local list, screens, running, icons = require("list"), require("screens"), require("running"), require("icons")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests
local px = ui.px

local win = ui.page()
win.name = "L:A_N:application_PC:T_ID:org.inktop.files"
win.holds, win.buffered, win.flat = true, true, true
local ICON = icons.load(here .. "/icons/files.svg") or nil
local view                                   -- what is shown now, see screens.lua
local folder, page = arg[1] and fs.allowed(arg[1]) and arg[1] or fs.root, 1
local message = require("message")(ui, win)
local entries, marked, clipboard = {}, nil, nil         -- marked: path -> entry while selecting; clipboard: { move, items }
local pages = {}                             -- where each folder was left
local folder_view
local system_files = false                   -- "Show system files": the protected ones too, only to look at, until Files closes
local stop_running                           -- set while a script or a copy runs

local glass = require("glass")(ui, win)
local function change() glass.change(view) end
local function show(v) view = v; change() end
function win.compose(w, width, height)
    w.steady = view.typing and w.typing or false                      -- keys must not wait for the page to settle
    w.typing = view.typing
    view.compose(w, width, height)
end

-- The drive ----------------------------------------------------------------------------------------------------------------
local away = { compose = function(w, width)
    local y = list.head(ui, w, "Files", width, ICON) + px(32)
    list.text(ui, w, "The drive is in use by a computer. Eject the Kindle there. Files then goes on by itself.", y, width)
    w:button("Close", ui.quit)
end }
local function taken() if kindle.drive_taken() then show(away); return true end; return false end

local shapes = {}
local LOCK = icons.load(here .. "/icons/lock.svg") or nil
local function icon(kind)
    local name = ({ folder = "folder", image = "file-image", text = "file-text", archive = "file-archive", book = "file-book" })[kind] or "file"
    if shapes[name] == nil then shapes[name] = icons.load(here .. "/icons/" .. name .. ".svg") or false end
    return shapes[name] or nil
end

local function load()                        -- the folder again, or the nearest one that is still there
    while not fs.allowed(folder) or not fs.look(folder) do
        if folder == fs.root then break end
        folder = fs.parent(folder) or fs.root
    end
    entries = places.list(folder, system_files) or {}
end
local function open_folder(path, note)
    if taken() then return end
    if not fs.allowed(path) then message.say("Links to other places are not opened"); return show(folder_view) end
    pages[folder] = page
    folder, page, marked = path, pages[path] or 1, nil
    message.say(note)
    load(); show(folder_view)
end
local function reload(note) if taken() then return end; message.say(note); marked = nil; load(); show(folder_view) end
local function back_to_folder() message.say(nil); show(folder_view) end
local function result(title, text) show(screens.text(ui, { icon = ICON, title = title, text = text ~= "" and text or "It said nothing.", close = function() reload() end, change = change })) end

-- Working on files. All of it goes through places.change, which refuses what is protected -------------------------------------
local function work(title, o, done)
    if taken() then return end
    local over
    local pid, why = places.change(o, function(code) over = true; stop_running = nil; done(code) end)
    if not pid then return result(title, why or "It could not be started.") end
    stop_running = function() if not over then kindle.stop(pid) end end
    local v = screens.busy(ui, { icon = ICON, title = title, stop = stop_running })
    ui.after(400, function() if not over and view ~= away then show(v) end end)        -- short work shows nothing in between
end
local function count(n) return n == 1 and "1 file or folder" or n .. " files and folders" end

local function ask(title, question, text, done)
    show(screens.ask(ui, { icon = ICON, title = title, question = question, text = text, change = change, cancel = back_to_folder, paste = function() return kindle.pasted() end, done = done }))
end

local function new_folder()
    if taken() then return end
    ask("New folder", "Its name:", "", function(name)
        if taken() then return end
        local o = { what = "make", to = folder .. "/" .. name }
        local wrong = fs.wrong_name(name) or places.refuses(o)
        if wrong then return wrong end
        work("New folder", o, function(code) if code == 0 then reload(name .. " was made") else result("New folder", "It could not be made.") end end)
    end)
end
local function rename(f)
    ask("Rename", f.name, f.name, function(name)
        if name == f.name then back_to_folder(); return end
        if taken() then return end
        local o = { what = "move", from = f.path, to = f.path:match("^(.*)/") .. "/" .. name }
        local wrong = fs.wrong_name(name) or places.refuses(o)
        if wrong then return wrong end
        work("Rename", o, function(code) if code == 0 then reload("Renamed to " .. name) else result("Rename", "It could not be renamed.") end end)
    end)
end
local function delete(files)
    local what = #files == 1 and '"' .. files[1].label .. '"' or count(#files)
    local text = "This cannot be undone."
    if #files == 1 and files[1].type == "folder" then text = "The folder goes with everything in it. " .. text end
    show(screens.confirm(ui, { icon = ICON, title = "Delete " .. what .. "?", text = text, yes = "Delete", cancel = back_to_folder, done = function()
        if taken() then return end
        local paths = {}
        for n, f in ipairs(files) do paths[n] = f.path end
        work("Delete", { what = "delete", paths = paths }, function(code) if code == 0 then reload("Deleted " .. what) else result("Delete", "Not everything could be deleted.") end end)
    end }))
end

local function take(files, move) clipboard = { move = move, items = files }; message.say(nil); marked = nil; show(folder_view) end
local function no_paste() clipboard = nil; back_to_folder() end
local function paste()                       -- one after the other. Never over something that is there: then it asks for another name
    local job = clipboard
    clipboard = nil
    local target, n, done = folder, 0, 0
    local verb = job.move and "Moving" or "Copying"
    local function next_one()
        n = n + 1
        local f = job.items[n]
        if not f then return reload((job.move and "Moved " or "Copied ") .. count(done)) end
        if not fs.look(f.path) and f.name:lower():find("%.sdr$") and fs.look(target .. "/" .. f.name) then done = done + 1; return next_one() end          -- it went along with its book
        if not fs.look(f.path) then return result(verb, f.label .. " is not there any more.") end
        if f.type == "folder" and (target .. "/"):sub(1, #f.path + 1) == f.path .. "/" then return result(verb, "A folder cannot go into itself: " .. f.label) end
        local function put(name)
            local to = target .. "/" .. name
            if taken() then return end
            work(verb .. " " .. f.label, { what = job.move and "move" or "copy", from = f.path, to = to }, function(code)
                if code == 0 then done = done + 1; return next_one() end
                if view ~= away then result(verb, f.label .. (code > 128 and " was stopped." or " did not work. Is the drive full?") .. (done > 0 and "\nBefore that, " .. count(done) .. " went well." or "")) end
            end)
        end
        if job.move and f.path == target .. "/" .. f.name then return next_one() end          -- it is here already
        if not fs.look(target .. "/" .. f.name) then return put(f.name) end
        ask(job.move and "Move" or "Copy", f.label .. " is already here. Another name:", fs.free_name(target, f.name), function(name)
            local wrong = fs.wrong_name(name) or places.refuses({ what = job.move and "move" or "copy", from = f.path, to = target .. "/" .. name })
            if wrong then return wrong end
            put(name)
        end)
    end
    next_one()
end

local function details(f)
    if taken() then return end
    local now = fs.look(f.path)
    if not now then return reload(f.label .. " is not there any more") end
    local kinds = { image = "Picture", text = "Text", archive = "Packed files", book = "Book", folder = "Folder", file = "File", link = "Link to another place" }
    local text = "Name: " .. f.label .. "\nKind: " .. (kinds[f.kind] or "Something else")
        .. (now.type == "file" and "\nSize: " .. fs.size_text(now.size) .. " (" .. now.size .. " bytes)" or "") .. "\nChanged: " .. fs.date_text(now.time) .. os.date(" %H:%M", now.time) .. "\nIn: " .. fs.title(f.path:match("^(.*)/") or fs.root)
        .. (f.fixed and f.type ~= "link" and f.type ~= "other" and "\n\n" .. (places.why(f.path) or places.PROTECTED) or "")
    show(screens.text(ui, { icon = ICON, title = "Details", text = text, close = back_to_folder, change = change }))
end

-- Pictures and texts --------------------------------------------------------------------------------------------------------
local SHOWN = here .. "/shown"
local function open_picture(f)
    local all, at = {}, 1
    for _, e in ipairs(entries) do if e.kind == "image" then all[#all + 1] = e; if e.path == f.path then at = #all end end end
    local state, turn = nil, 0               -- nil: loading, a text: what is wrong, true: it is there
    local v = { opened = function() return state == true end }
    local function load_picture()
        turn = turn + 1; state = nil
        local mine = turn
        if taken() then return end
        change()
        local file = SHOWN .. mine % 2       -- two files in turn, so that a slow one never lands in the one that shows
        kindle.picture(all[at].path, file, win.width, win.height - px(ui.style.foot), "fit", function(code)
            if turn ~= mine or view ~= v then return end
            ui.forget_picture(file)
            v.file = file
            state = code == 0 and true or code == 2 and "This is not a JPEG, PNG or GIF picture." or code == 3 and "This picture is too large." or "This picture cannot be shown."
            change()
        end)
    end
    local function on() at = at + 1; load_picture() end
    local function back() at = at - 1; load_picture() end
    local function menu() win.menu({ all[at] }) end
    function v.compose(w, width, height)
        local room = height - px(ui.style.foot)
        if state == true then
            local pw, ph = ui.picture_size(v.file)
            pw, ph = pw or 1, ph or 1
            w:put({ x = math.floor((width - pw) / 2), y = math.floor((room - ph) / 2), w = pw, h = ph, key = "picture " .. all[at].path .. turn, paint = function(p, i) p:picture(v.file, i.x, i.y) end })
        else list.text(ui, w, state or "Loading " .. all[at].label .. "...", px(56), width, { w = width - px(112) - w:home_room() }) end
        w:button("Back", back_to_folder)
        if at > 1 then w:button("Previous", back) end
        if at < #all then w:button("Next", on) end
        w:button("Menu", menu)
    end
    view = v
    load_picture()
end
local function open_text(f)
    if taken() then return end
    if f.size > 1048576 then return details(f) end
    local text = kindle.read(f.path, 1048576) or "It cannot be read."
    local short = text:gsub("%s+$", "")       -- a link or a name sent to the Kindle can be pasted into Inktop's keyboard
    local copy = #short > 0 and #short <= 500 and { "Copy text", function() kindle.copied(short); message.say("Copied. The keyboard now has a Paste button"); show(folder_view) end } or nil
    show(screens.text(ui, { icon = ICON, title = f.label, text = text, close = back_to_folder, change = change, again = copy }))
end
local function open(f)
    if taken() then return end
    if f.type == "folder" then open_folder(f.path)
    elseif f.kind == "image" then open_picture(f)
    elseif f.kind == "text" then open_text(f)
    else details(f) end
end

-- Menu and actions -----------------------------------------------------------------------------------------------------------
local function run_action(a, files, answer)
    if taken() then return end
    local why = actions.refused(a, files)
    if why then return result(a.name, why) end
    local paths, over = {}, false
    for i, f in ipairs(files) do
        if not fs.allowed(f.path) then return result(a.name, "This cannot be used here: " .. f.label) end
        paths[i] = f.path
    end
    local stop = running.start({ ui = ui, script = a.path, arguments = paths, folder = folder, answer = answer, done = function(code, said)
        over, stop_running = true, nil
        if view == away then return end
        if code == 0 then reload(running.last_line(said) or a.name .. ": done") else result(a.name .. (code == -1 and "" or " did not work"), said) end
    end })
    if over then return end
    stop_running = stop
    show(screens.busy(ui, { icon = ICON, title = a.name, text = "Working...", stop = function() stop() end }))
end
local function begin(a, files)
    local function confirmed(answer)
        if not a.confirm then return run_action(a, files, answer) end
        show(screens.confirm(ui, { icon = ICON, title = a.name .. "?", text = "Are you sure? For " .. (#files == 1 and files[1].label or count(#files)) .. ".", cancel = back_to_folder, done = function() run_action(a, files, answer) end }))
    end
    if a.ask then ask(a.name, a.ask, "", function(text) if text == "" then return "Nothing was typed." end; confirmed(text) end)
    else confirmed() end
end

local function in_gallery(f, yes)
    if taken() then return end
    local good = (yes and gallery.add or gallery.remove)(f.path)
    message.say(not good and "Not saved. Is the drive full?" or yes and "The Gallery shows " .. f.label .. " now" or "Removed from the Gallery: " .. f.label)
    show(folder_view)
end
function win.menu(files, of_folder)          -- of_folder: the menu of the folder that is shown
    if taken() then return end
    local one = #files == 1 and files[1]
    local rows = {}
    local function row(label, fn, note) rows[#rows + 1] = { label = label, fn = fn, note = note, key = label .. #rows } end
    local fixed = false
    for _, f in ipairs(files) do fixed = fixed or f.fixed or f.type == "link" or f.type == "other" end
    if not of_folder then
        if one then row("Open", function() open(one) end) end
        if one and not fixed then row("Select", function() marked = { [one.path] = one }; back_to_folder() end) end
        if one and not fixed then row("Rename", function() rename(one) end) end
        if not fixed then
            row("Copy", function() take(files, false) end)
            row("Move", function() take(files, true) end)
            row("Delete", function() delete(files) end)
        end
        if one then row("Details", function() details(one) end) end
    end
    if one and one.type == "folder" then
        local state = gallery.state(one.path)
        if state == "no" then row("Show in Gallery", function() in_gallery(one, true) end)
        elseif state == "added" then row("Remove from Gallery", function() in_gallery(one, false) end) end
    end
    if of_folder and folder == fs.root then
        row(system_files and "Hide system files" or "Show system files", function() system_files = not system_files; page = 1; reload(system_files and "A lock: only to look at" or nil) end)
    end
    local good, bad = actions.fitting(files)
    for _, a in ipairs(good) do row(a.name, function() begin(a, files) end) end
    for _, a in ipairs(bad) do row(a.file, function() result(a.file, "This action can't be used. " .. a.wrong .. "\n\nIt is in " .. a.path) end, "can't be used") end
    local at, v = 1, {}
    local on, back = function() at = at + 1; change() end, function() at = at - 1; change() end
    function v.compose(w, width, height)
        local y = list.head(ui, w, one and one.label or count(#files), width, one and icon(one.kind) or ICON)
        if #rows == 0 then list.text(ui, w, "There is no action for this.", y + px(32), width) end
        at = list.put(ui, w, { rows = rows, top = y, bottom = list.bottom(ui, height), width = width, page = at, on = on, back = back })
        w:button("Back", back_to_folder)
    end
    show(v)
end

-- The folder ------------------------------------------------------------------------------------------------------------------
local taps, holds = {}, {}                   -- one function for each path, so that a row stays the same row
local by_path = {}
local function tap_of(path)
    taps[path] = taps[path] or function()
        local f = by_path[path]
        if not f then return end
        if marked then
            if f.fixed or f.type == "link" or f.type == "other" then return end
            marked[path] = not marked[path] and f or nil
            return change()
        end
        open(f)
    end
    return taps[path]
end
local function hold_of(path)
    holds[path] = holds[path] or function() local f = by_path[path]; if f and not marked then win.menu({ f }) end end
    return holds[path]
end
local function items_in(f)                   -- read once for each time the folder is shown
    f.items = f.items or #(places.list(f.path, system_files) or {})
    return f.items == 0 and "empty" or f.items == 1 and "1 item" or f.items .. " items"
end
local function up() local p = fs.parent(folder); if p then open_folder(p) end end
local function on() page = page + 1; change() end
local function back() page = page - 1; change() end
local function select() marked = {}; message.say(nil); change() end
local function chosen()
    local files = {}
    for _, f in ipairs(entries) do if marked[f.path] then files[#files + 1] = f end end
    return files
end
local function select_all()
    local free, all = 0, 0
    for _, f in ipairs(entries) do if not f.fixed and f.type ~= "link" and f.type ~= "other" then all = all + 1; if not marked[f.path] then free = free + 1 end end end
    marked = {}
    if free > 0 then for _, f in ipairs(entries) do if not f.fixed and f.type ~= "link" and f.type ~= "other" then marked[f.path] = f end end end
    change()
end
local function chosen_menu() local files = chosen(); if #files > 0 then win.menu(files) end end
local function folder_menu() win.menu({ { name = fs.title(folder), label = fs.title(folder), path = folder, type = "folder", kind = "folder", fixed = true } }, true) end

local function unmark() marked = nil; back_to_folder() end

folder_view = { list = true, compose = function(w, width, height)
    by_path = {}
    local rows = {}
    for i, f in ipairs(entries) do
        by_path[f.path] = f
        rows[i] = { label = f.label, icon = icon(f.kind), key = f.path, fn = tap_of(f.path), hold = hold_of(f.path),
            note = f.type == "file" and fs.size_text(f.size) .. "   " .. fs.date_text(f.time) or f.type == "folder" and function() return items_in(f) end or f.type == "link" and "Link" or "",
            mark = f.locked and LOCK or nil, checked = nil }
        if marked and not (f.fixed or f.type == "link" or f.type == "other") then rows[i].checked = marked[f.path] ~= nil end
    end
    local free = not marked and not clipboard
    message.rest = marked and (#chosen() == 0 and "Tap what you want to select" or #chosen() .. " selected")
        or clipboard and (clipboard.move and "Move " or "Copy ") .. count(#clipboard.items) .. ": open the folder where it should go" or nil
    local y = list.head(ui, w, folder == fs.root and "Files" or fs.title(folder), width, ICON, free and px(210), message)
    if free then
        w:put({ x = list.right(ui, w, width) - px(190), y = px(list.HEAD_BUTTON.y), w = px(190), h = px(list.HEAD_BUTTON.h), fn = folder_menu, key = "Menu", paint = function(p, i)
            p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(18) })
            p:text({ label = "Menu", size = 34, align = "center", x = i.x, y = i.y, w = i.w, h = i.h })
        end })
    end
    -- Where we are. A tap goes one folder up
    local inside = folder ~= fs.root
    w:put({ x = px(56), y = y, w = width - px(112), h = px(76), fn = inside and up or nil, key = (inside and "Back to " .. fs.title(fs.parent(folder)) .. ", " or "At ") .. fs.place(folder), paint = function(p, i)
        if i.pressed then p:box(i.x, i.y, i.w, i.h, { fill = "page" }) end
        p:text({ label = (inside and "\226\128\185   " or "") .. fs.place(folder), size = 30, cut = "start", x = i.x + px(8), y = i.y, w = i.w - px(16), h = i.h })
        p:box(i.x, i.y + i.h - px(2), i.w, px(2), { fill = "faint" })
    end })
    y = y + px(76)
    if #entries == 0 then list.text(ui, w, "This folder is empty.", y + px(24), width) end
    page = list.put(ui, w, { rows = rows, top = y, bottom = list.bottom(ui, height), width = width, page = page, on = on, back = back })
    local closed = places.closed(folder)      -- the top folder is closed too, but New is possible there
    if marked then w:button("Cancel", unmark); w:button("All", select_all); w:main("Actions", chosen_menu)
    elseif clipboard then w:button("Cancel", no_paste); if not closed then w:main("Paste here", paste) end
    else
        w:button("Close", ui.quit)
        if not closed or folder == fs.root then w:button("Select", select); w:button("New", new_folder) end
    end
end }

kindle.events(ui, {
    drive = function(gone)
        if gone then if stop_running then stop_running() end; show(away)
        else ui.after(1000, function() if view == away and not kindle.drive_taken() then clipboard = nil; places.tidy(); reload() end end) end
    end,
    dark = function() ui.set_inverted(kindle.dark(ui.inverted), win) end,
})
ui.inverted = kindle.dark()
places.tidy()
load()
view = folder_view
win:show()
ui.run()
if stop_running then stop_running() end
os.exit(0)
