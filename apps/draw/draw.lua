-- Draw: drawing with a finger. docs/draw.md. This file is the page: the tools, what a touch does, and what is kept.
--   engine.lua  how strokes look      shapes.lua, fill.lua  the shapes and the area of a fill      sheet.lua  the picture on the page
--   crop-page.lua  the page Crop
--   doc.lua     a drawing and its file      look.lua, boxes.lua, open-page.lua  the design      to-png.lua  the picture for the Gallery
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local ffi = require("ffi")
local kindle, fs, places, icons = require("kindle"), require("fs"), require("places"), require("icons")
local engine, doc, look, shapes = require("engine"), require("doc"), require("look"), require("shapes")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests
local px = ui.px
local SETTINGS = "draw.conf"                -- beside the drawings, so it stays when Draw is uninstalled
local NAME = "L:A_N:application_PC:T_ID:org.inktop.draw"
local SAVE_AFTER, SAY = 1.2, 4              -- seconds: from lifting the finger until the strokes are written; how long a message stays
local SMALLEST, JUMP = 8, 200               -- pixels on the glass: a shape; and how far a finger cannot really move from one place to the next in 25 ms
local RECENT, USED = 12, 4

local drawings = {}
local function icon(name) drawings[name] = drawings[name] or icons.load(here .. "/icons/" .. name .. ".svg") or { field = 64 }; return drawings[name] end
local win = ui.page()
win.name, win.holds, win.buffered, win.steady, win.no_home = NAME, true, true, true, true
local boxes = require("boxes")(ui, icon)
local sheet = require("sheet")(ui, win, px(look.bar))

-- The tools as they were left -------------------------------------------------------------------------------------------------------------------------
local tools = {
    pen = { style = "Fineliner", size = 6, opacity = 100 },
    marker = { style = "Flat", size = 44, opacity = 100 },
    shade = { style = "Grain", size = 36, density = 2, spread = 20, opacity = 50 },
    shapes = { kind = "Box", with = "pen", filled = false, even = false },
    fill = { opacity = 100 },
    eraser = { style = "Spot", size = 32 },
}
local tool, grey, used, recent, current = "pen", 0, { 0 }, {}, nil          -- current: the drawing that was open
local DENSITY = { "Light", "Medium", "Dense" }
local settings_changed = false
local function whole(v, low, high) v = tonumber(v); return v and v == math.floor(v) and v >= low and v <= high and v or nil end
local function one_of(v, list) for _, i in ipairs(list) do if i == v then return v end end end
local function check(name, field, v)        -- a value from the file, or nil: it can have been changed by hand
    if field == "style" then return name == "eraser" and one_of(v, { "Spot", "Whole line" }) or engine.STYLES[name] and one_of(v, engine.STYLES[name]) end
    if field == "size" then return whole(v, 1, 80) elseif field == "opacity" then return one_of(tonumber(v), { 25, 50, 75, 100 }) end
    if field == "density" then return whole(v, 1, 3) elseif field == "spread" then return whole(v, 0, 100) end
    if field == "kind" then return one_of(v, shapes.KINDS) elseif field == "with" then return one_of(v, { "pen", "marker", "shade" }) end
    return v == "true"
end
local LOOK = { "tool", "style", "size", "grey", "opacity", "density", "spread" }          -- all that changes how a stroke looks: an entry of Recent. A new setting of that kind belongs here too
local function describe(r)                  -- the key and the words of an entry
    local key = {}
    for n, name in ipairs(LOOK) do key[n] = tostring(r[name] or "-") end
    r.key = table.concat(key, "|")
    r.text = r.size .. (r.density and r.style ~= "Smooth" and ", " .. DENSITY[r.density] .. ", spread " .. r.spread or "") .. ", " .. r.opacity .. " %"
    return r
end
local function look_of(name)                -- of a tool as it is now
    local t = tools[name]
    local plain = name ~= "shade" or t.style == "Smooth"
    return describe({ tool = name, style = t.style, size = t.size, grey = grey, opacity = t.opacity, density = not plain and t.density or nil, spread = not plain and t.spread or nil })
end
local function read_settings()
    for line in (kindle.read(places.DRAWINGS .. "/" .. SETTINGS, 20000) or ""):gmatch("[^\n]+") do
        local name, value = line:match("^([%w.]+)=(.*)$")
        local t, field = (name or ""):match("^(%l+)%.(%l+)$")
        if t and tools[t] and tools[t][field] ~= nil then
            local v = check(t, field, value)
            if v ~= nil then tools[t][field] = v end
        elseif name == "tool" then tool = tools[value] and value or tool
        elseif name == "grey" then grey = whole(value, 0, 15) or grey
        elseif name == "used" then
            local list = {}
            for v in value:gmatch("%d+") do if whole(v, 0, 15) and #list < USED then list[#list + 1] = tonumber(v) end end
            if list[1] then used = list end
        elseif name == "drawing" then current = value:match("^%d[%d. -]+$")
        elseif name == "recent" and #recent < RECENT then
            local r, n = {}, 0
            for v in (value .. "|"):gmatch("([^|]*)|") do n = n + 1; if LOOK[n] then r[LOOK[n]] = v ~= "-" and v or nil end end
            local good = r.tool and engine.STYLES[r.tool] and check(r.tool, "style", r.style) and check(r.tool, "size", r.size) and whole(r.grey, 0, 15) and check(r.tool, "opacity", r.opacity)
            for _, f in ipairs({ "size", "grey", "opacity", "density", "spread" }) do r[f] = tonumber(r[f]) end
            if r.tool == "shade" and r.style ~= "Smooth" then good = good and check("shade", "density", r.density) and check("shade", "spread", r.spread) else r.density, r.spread = nil, nil end
            if good then recent[#recent + 1] = describe(r) end
        end
    end
end
local function write_settings()
    local out = { "# What Draw remembers", "tool=" .. tool, "grey=" .. grey, "used=" .. table.concat(used, " ") }
    for _, name in ipairs({ "pen", "marker", "shade", "shapes", "fill", "eraser" }) do
        local fields = {}
        for f in pairs(tools[name]) do fields[#fields + 1] = f end
        table.sort(fields)
        for _, f in ipairs(fields) do out[#out + 1] = name .. "." .. f .. "=" .. tostring(tools[name][f]) end
    end
    out[#out + 1] = "drawing=" .. sheet.doc.id
    for _, r in ipairs(recent) do out[#out + 1] = "recent=" .. r.key end
    return places.drawing("write", SETTINGS, table.concat(out, "\n") .. "\n")
end
local function used_now()                   -- something was really drawn with the present look
    if tool == "eraser" then return end
    for n = #used, 1, -1 do if used[n] == grey then table.remove(used, n) end end
    table.insert(used, 1, grey); used[USED + 1] = nil
    if tool ~= "fill" then
        local r = look_of(tool == "shapes" and tools.shapes.with or tool)
        for n = #recent, 1, -1 do if recent[n].key == r.key then table.remove(recent, n) end end
        table.insert(recent, 1, r); recent[RECENT + 1] = nil
    end
    settings_changed = true
end

-- The page ---------------------------------------------------------------------------------------------------------------------------------------------------
local box, lit, control, moving, full, question, page          -- the open box; the icon on its patch when it is not the tool; the zoom control, and whether Move is on; a page over the sheet
local message, trouble, unsaved             -- what the strip says now; that the strokes are not saved; and that the last Save failed. These two stay until it is saved
local bar, boxed = {}, {}
local function compose(w, width, height)
    local tall = px(look.bar)
    sheet.window(width, height)
    if page then
        if page.bar then page.bar(w) else boxes.bar(w, bar, "more") end
        page.compose(w, width, height)
    else
        w:put({ x = 0, y = tall, w = width, h = height - tall, key = "sheet", paint = function(p, i) sheet.paint(p, i) end })
        if full then w:put({ x = 0, y = 0, w = width, h = tall, key = "no bar", paint = function(p, i) p:box(i.x, i.y, i.w, i.h, { fill = "around" }) end })          -- the sheet stays where it is
        else boxes.bar(w, bar, box or lit or tool) end
    end
    local bottom = height / ui.scale
    if question then                        -- nothing else can be tapped while it waits; a touch beside it closes it
        for _, i in ipairs(w.items) do i.fn, i.hold, i.grab = nil, nil, nil end
        local closes = boxes.box(w, "question " .. question.text, 16, 98, 1040, 162)
        boxes.part(w, 38, 116, 996, 44, { key = "question", paint = function(p, X, Y, W, H) p:text({ label = question.text, size = 28, bold = true, role = "words", cut = true, x = X, y = Y, w = W, h = H }) end })
        local x = 38
        for _, a in ipairs(question.answers) do
            local wide = ui.measure({ label = a[1], size = 26 }) / ui.scale + 56
            boxes.button(w, x, 174, wide, 66, a[1], function() question = nil; a[2]() end); x = x + wide + 12
        end
        closes()
        if page then w:put({ x = 0, y = 0, w = width, h = height, key = "", quick = true, plain = true, fn = function() question = nil; win.again() end, paint = function() end }) end
    elseif box and not page then
        local high = boxed[box].high; high = type(high) == "function" and high() or high
        local closes = boxes.box(w, box, look.box.x, look.box.y, look.box.w, high)
        boxed[box].put(w)
        closes()
    end
    local said = message or trouble or unsaved
    if said then boxes.strip(w, said, height) end
    if page then return end
    if full then
        local closes = boxes.box(w, "full", 1072 - 16 - 92, bottom - 16 - 92, 92, 92)
        boxes.button(w, 1072 - 16 - 80, bottom - 16 - 80, 68, 68, "Show the bar", function() win.canvas(false) end, { icon = "draw-full", slip = 12 }); closes()
    end
    if control then
        local x, y = full and 604 or 712, bottom - 108
        local closes = boxes.box(w, "zoom", x, y, 344, 92)
        boxes.sign(w, x + 12, y + 12, "Zoom out", false, function() win.zoom(sheet.z / 2) end)
        boxes.part(w, x + 88, y + 12, 92, 68, { key = "zoom " .. sheet.z * 100 .. " %", slip = 6, fn = function() win.zoom(1) end, paint = function(p, X, Y, W, H)
            p:text({ label = sheet.z * 100 .. " %", size = 26, role = "words", align = "center", x = X, y = Y, w = W, h = H }) end })
        boxes.sign(w, x + 188, y + 12, "Zoom in", true, function() win.zoom(sheet.z * 2) end)
        boxes.button(w, x + 264, y + 12, 68, 68, "Move", function() moving = not moving; lit = moving and "zoom" or nil; win.again() end, { icon = "draw-move", on = moving })
        closes()
    end
    w:put({ x = 0, y = 0, w = width, h = height, key = "touch", grab = function(x, y) return win.finger(x, y) end, paint = function() end })
end
win.compose = compose

-- Shows what has changed, in as few parts as possible: a part that lies inside another one is not drawn twice
local function same(a, b) return a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h and a.key == b.key end
function win.again()
    if not win.width then return end
    local before = win.items
    win.items, win.buttons = {}, {}
    compose(win, win.width, win.height)
    for n, i in ipairs(win.items) do        -- what is still there stays the same part: a tap on a tile counts a moment after the finger lifts, and the page may have changed meanwhile
        for _, o in ipairs(i.hold and before or {}) do
            if o.hold and same(o, i) then
                local pressed = o.pressed
                for k in pairs(o) do o[k] = nil end
                for k, v in pairs(i) do o[k] = v end
                o.pressed = pressed; win.items[n] = o; break
            end
        end
    end
    win:place(win.width, win.height, true)
    local list = {}
    local function differs(from, to)
        for _, a in ipairs(from) do
            local found = a.key == ""
            for _, b in ipairs(to) do if same(a, b) then found = true; break end end
            if not found then list[#list + 1] = { a.x, a.y, a.x + a.w, a.y + a.h } end
        end
    end
    differs(before, win.items); differs(win.items, before)
    local function holds(a, b) return a[1] <= b[1] and a[2] <= b[2] and a[3] >= b[3] and a[4] >= b[4] end
    for n, a in ipairs(list) do
        local inside = false
        for m, b in ipairs(list) do if m ~= n and holds(b, a) and not (holds(a, b) and n < m) then inside = true; break end end
        if not inside then win:redraw(a[1], a[2], a[3] - a[1], a[4] - a[2]) end
    end
    win:out()
end

local say_turn = 0
local function quiet()                      -- the message goes. What is not saved yet stays
    if not message then return end
    message = nil; win.again()
end
local function say(text)
    say_turn = say_turn + 1
    local mine = say_turn
    message = text; win.again()
    if text then ui.after(SAY * 1000, function() if mine == say_turn then quiet() end end) end
end

-- One full refresh of the glass, which flashes: after Clear and after a zoom. Never while a finger draws
local clean_due, touched_at = false, 0
local function clean()
    clean_due = true
    ui.after(400, function()
        if not clean_due or ui.ended or win.gone then return end
        if win.drag or ui.now() - touched_at < 0.4 then return clean() end
        clean_due = false
        if win.front == false or kindle.locked() then return end
        local way, why = ui.full_refresh()
        io.stderr:write("full refresh: ", way or "not done, " .. tostring(why), "\n")
    end)
end
sheet.on_sharp = clean

-- Keeping --------------------------------------------------------------------------------------------------------------------------------------------------------------
local NOT_SAVED = "Not saved: "
local small_due = false                     -- the small picture on the page Open is older than the drawing
local pages
local function save_now()                   -- the strokes and the settings. Returns true, or false and why not
    local good, why = sheet.doc:save()
    if good and settings_changed then if write_settings() then settings_changed = false end end
    local now = not good and NOT_SAVED .. why:gsub("^%u", string.lower) or nil
    if now ~= trouble then trouble = now; win.again() end
    return good, why
end
local save_turn, waits_since, written = 0, nil, false          -- since when something waits to be saved; written in between, without a sync yet
local LONGEST = 5                           -- seconds: strokes one after the other do not put it off for longer
local function save_soon(seconds)
    save_turn = save_turn + 1
    local mine = save_turn
    ui.after((seconds or SAVE_AFTER) * 1000, function()
        if mine ~= save_turn or ui.ended then return end
        if win.drag then return save_soon() end
        local waited = #sheet.doc.waiting > 0 or written
        waits_since, written = nil, false
        if not save_now() then return end          -- ui.every below tries again
        if waited then kindle.start({ "sync" }) end          -- the drive writes it down for good. Not waited for
    end)
end
local function changed()                    -- the finger is up
    small_due = true
    if not trouble and waits_since and ui.now() - waits_since > LONGEST then save_turn = save_turn + 1; waits_since = nil; written = save_now(); return save_soon() end
    waits_since = waits_since or ui.now(); save_soon()
end
local function leave_drawing()              -- before another one is opened, and at the end
    local good, why = save_now()
    if good and small_due and sheet.doc:used() then pages.keep_small(sheet.doc, sheet.picture(true)); small_due = false end
    return good, why
end
local photo_turn = 0
local function show_photo()                 -- the photo below the sheet, as soon as it is read
    photo_turn = photo_turn + 1
    local mine, path, file = photo_turn, sheet.doc.about.trace, here .. "/trace-photo"
    if not path then return end
    if not fs.look(path) then return say("The photo to trace is not there any more") end
    kindle.picture(path, file, sheet.doc.size.w, sheet.doc.size.h, "fit", function(code)
        if mine ~= photo_turn or ui.ended then return end
        local w, h = ui.picture_size(file)
        local text = code == 0 and w and kindle.read(file)
        if not text then return say("This photo cannot be shown") end
        os.remove(file)
        local bytes = ffi.new("uint8_t[?]", w * h)
        ffi.copy(bytes, ffi.cast("const char *", text) + #text - w * h, w * h)
        sheet.photo(bytes, w, h); sheet.below()
        if not page then win:redraw(0, 0, win.width, win.height) end
    end)
end
local function take(d)                      -- this drawing is on the sheet now
    photo_turn = photo_turn + 1
    sheet.set(d); small_due, settings_changed, trouble, unsaved = false, true, nil, nil
    page, box, lit, control, moving = nil, nil, nil, false, false
    show_photo()
    if win.width then win.again(); win:redraw(0, 0, win.width, win.height); clean() end
    save_soon()
end
local function other(fn)                    -- what leaves the present drawing: only when that is safe
    box = nil
    if not leave_drawing() then return win.again() end
    fn()
end
local function new_drawing() other(function() take(doc.new(sheet.room())) end) end
local function open_drawing(id)
    if id == sheet.doc.id then page = nil; win.again(); return end
    other(function()
        local d = doc.open(id)
        if d then take(d) else say("This drawing cannot be opened") end
    end)
end
local function copy_drawing(id)
    box = nil
    local good, why = leave_drawing()
    if not good then return win.again() end
    local from = id == sheet.doc.id and sheet.doc or doc.open(id)
    if not from then return say("This drawing cannot be opened") end
    if from == sheet.doc and not from:used() then return say("There is nothing to copy yet") end
    local new
    new, why = from:copy()
    local d = new and doc.open(new)
    if not d then return say("Not copied: " .. (why or "it cannot be read"):gsub("^%u", string.lower)) end
    take(d); small_due = true
    say("This is the copy")
end

-- The picture for the Gallery -------------------------------------------------------------------------------------------------------------------------------------------
local function folder_in(parent, name)      -- the drive takes Pictures and pictures for one
    for _, f in ipairs(fs.read_folder(parent) or {}) do if f.type == "folder" and f.name:lower() == name:lower() then return f.path end end
end
local function picture_of(about)            -- the path of its own picture, and what stands there now; or nil: never saved, or renamed, moved, deleted or replaced since
    local folder = folder_in(fs.root, "pictures")
    folder = folder and folder_in(folder, "Drawings")
    if not folder or not about.picture then return nil end
    local path = folder .. "/" .. about.picture
    local f = fs.look(path)
    if f and f.type == "file" and f.size == tonumber(about.picturesize) and math.abs(f.time - (tonumber(about.picturetime) or 0)) <= 2 then return path, f end
end
local saving = false
local function save_picture()
    if saving then return end
    local d = sheet.doc
    local good = save_now()
    if not good then unsaved = trouble; return end          -- the strokes may be saved later by themselves, but not the picture
    saving = true
    local grey_file, png = here .. "/save-grey", here .. "/save-png"
    local function failed(why) saving = false; os.remove(grey_file); os.remove(png)
        local text = NOT_SAVED .. why:gsub("^%u", string.lower)
        if d ~= sheet.doc then return say(text) end          -- another drawing is open by now
        unsaved, message = text, nil; win.again()
    end
    local function done(path)
        saving = false
        local f = fs.look(path)
        if f then d:set("picture", path:match("[^/]*$")); d:set("picturesize", tostring(f.size)); d:set("picturetime", tostring(f.time)); d:save() end
        kindle.start({ "sync" })
        if d == sheet.doc then unsaved = nil end
        say("Saved in Drawings")
    end
    local function put(folder)
        local path, there = picture_of(d.about)
        if not path then
            local name = "Drawing " .. d.id .. ".png"
            if fs.look(folder .. "/" .. name) then name = fs.free_name(folder, name) end
            path = folder .. "/" .. name
        end
        local pid, why = places.change({ what = "put", from = png, to = path, over = there }, function(code) if code == 0 then done(path) else failed("the drive is full.") end end)
        if not pid then failed(why or "it could not be written.") end
    end
    local function make(parent, name, next_step)
        local path = folder_in(parent, name)
        if path then return next_step(path) end
        local pid, why = places.change({ what = "make", to = parent .. "/" .. name }, function(code)
            if code == 0 then next_step(parent .. "/" .. name) else failed("the folder could not be made. Is the drive full?") end end)
        if not pid then failed(why or "the folder could not be made.") end
    end
    local l = sheet.picture(d.about.withpaper == "yes")
    local f = io.open(grey_file, "wb")
    local good_file = f and f:write(string.format("P5\n%d %d\n255\n", l.w, l.h))
    for y = 0, good_file and l.h - 1 or -1 do good_file = good_file and f:write(ffi.string(l.data + y * l.stride, l.w)) end
    good_file = f and f:close() and good_file
    if not good_file then return failed("/tmp is full.") end
    kindle.start({ here .. "/luajit", here .. "/to-png.lua", grey_file, png }, function(code)
        os.remove(grey_file)
        if ui.ended then return end
        if code ~= 0 then return failed("the picture could not be made.") end
        make(fs.root, "pictures", function(pictures) make(pictures, "Drawings", put) end)
    end)
end
local function save()
    box = nil
    if sheet.doc.about.paper ~= "plain" and not sheet.doc.about.withpaper then
        question = { text = "Shall the paper be in the picture as well?", answers = {
            { "With paper", function() sheet.doc:set("withpaper", "yes"); win.again(); save_picture() end },
            { "Only the drawing", function() sheet.doc:set("withpaper", "no"); win.again(); save_picture() end } } }
        return win.again()
    end
    win.again(); save_picture()
end
local function remove_drawing(id)           -- asks first
    local d = id == sheet.doc.id and sheet.doc or doc.open(id)
    local picture = d and picture_of(d.about)
    local function go(with_picture)
        local good, why = places.drawing("delete", id .. ".draw")
        if not good then win.again(); return say("Not deleted: " .. why:gsub("^%u", string.lower)) end
        places.drawing("delete", id .. ".small")
        if id == sheet.doc.id then
            local back = page
            take(doc.new(sheet.room())); page = back; page.chosen = nil
        end
        if page then page.again() else win.again() end
        if not (with_picture and picture) then return say("Deleted") end
        local pid
        pid, why = places.change({ what = "delete", paths = { picture } }, function(code) say(code == 0 and "Deleted, with its picture" or "The picture could not be deleted") end)
        if not pid then say("The picture is still there: " .. why) end
    end
    local answers = { { picture and "Delete the drawing only" or "Delete", function() go(false) end } }
    if picture then answers[2] = { "Delete its picture too", function() go(true) end } end
    answers[#answers + 1] = { "Keep it", function() win.again() end }
    question = { text = picture and "Delete this drawing? It also has a picture in the Gallery." or "Delete this drawing? It cannot be brought back.", answers = answers }
    win.again()
end

-- The boxes -----------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function with(name, field) return function(v) tools[name][field] = v; settings_changed = true; save_soon(); win.again() end end
local slid_at = 0
local function sliding(name, field)         -- while the finger is on a slider: not more often than the glass can show
    return function(v, done)
        if tools[name][field] == v and not done then return end
        tools[name][field] = v; settings_changed = true
        if done then save_soon() elseif ui.now() - slid_at < 0.06 then return end
        slid_at = ui.now(); win.again()
    end
end
local function sample_of(name)
    return function(style, w, h) return look.sample({ tool = name, style = style, v = name == "pen" and 0x11 or math.min(grey * 17, 0xCC), w = w, h = h }) end
end
for _, name in ipairs({ "pen", "marker", "shade" }) do
    local t = tools[name]
    local tile = ((look.right - look.left - look.gap * (#engine.STYLES[name] - 1)) / #engine.STYLES[name] - 4) * 62 / 110 + 4 + 1.8 + 32 + 16
    boxed[name] = { high = function() return 20 + tile + 84 + (name == "shade" and t.style ~= "Smooth" and 86 + 84 or 0) + 70 + 20 end, put = function(w)
        local y = boxes.styles(w, engine.STYLES[name], t.style, sample_of(name), with(name, "style"))
        y = boxes.size(w, y, t.size, sliding(name, "size"))
        if name == "shade" and t.style ~= "Smooth" then
            y = boxes.choice(w, y, "Density", { { 1, "Light" }, { 2, "Medium" }, { 3, "Dense" } }, t.density, with(name, "density"))
            y = boxes.spread(w, y, t.spread, sliding(name, "spread"))
        end
        boxes.opacity(w, y, t.opacity, with(name, "opacity"))
    end }
end
boxed.shapes = { high = 407.9, put = function(w)
    local t = tools.shapes
    local y = boxes.styles(w, shapes.KINDS, t.kind, function(kind, wide, high) return look.sample({ shape = kind, v = 0x11, w = wide, h = high }) end, with("shapes", "kind"))
    y = boxes.choice(w, y, "With", { { "pen", "Pen" }, { "marker", "Marker" }, { "shade", "Shade" } }, t.with, with("shapes", "with"))
    y = boxes.choice(w, y, "Inside", { { false, "Empty" }, { true, "Filled" } }, t.filled, with("shapes", "filled"))
    boxes.choice(w, y, "Sides", { { false, "Free" }, { true, "Even" } }, t.even, with("shapes", "even"))
end }
boxed.fill = { high = 126, put = function(w) boxes.opacity(w, 134, tools.fill.opacity, with("fill", "opacity")) end }
boxed.eraser = { high = function() return tools.eraser.style == "Spot" and 210 or 126 end, put = function(w)
    local y = boxes.choice(w, 134, "Erase", { { "Spot", "Spot" }, { "Whole line", "Whole line" } }, tools.eraser.style, with("eraser", "style"))
    if tools.eraser.style == "Spot" then boxes.size(w, y, tools.eraser.size, sliding("eraser", "size")) end
end }
boxed.grey = { high = 284, put = function(w)
    boxes.greys(w, grey, used, function(v) grey = v; settings_changed = true; save_soon(); win.again() end) end }
boxed.recent = { high = function() return #recent == 0 and 126 or 40 + math.ceil(#recent / 2) * 96 - 12 end, put = function(w)
    if #recent == 0 then
        return boxes.part(w, 38, 118, 996, 86, { key = "nothing yet", paint = function(p, X, Y, W, H) p:text({ label = "What you draw with comes here.", size = 26, role = "quiet", x = X, y = Y, w = W, h = H }) end })
    end
    local now = engine.STYLES[tool] and look_of(tool).key
    boxes.recent(w, recent, now, function(r)
        tool, grey = r.tool, r.grey
        for _, f in ipairs({ "style", "size", "opacity", "density", "spread" }) do if r[f] ~= nil then tools[tool][f] = r[f] end end
        box, lit, moving = nil, nil, false
        settings_changed = true; save_soon(); win.again()
    end)
end }
local function about(name) return function(v)
    sheet.doc:set(name, v)
    if name == "paper" then sheet.doc:set("withpaper", nil); sheet.below(); win:redraw(0, px(look.bar), win.width, win.height - px(look.bar)) end
    changed(); win.again()
end end
local function clear() box = nil; if #sheet.doc.ops > 0 then win.again(); sheet.clear(); changed(); clean() else win.again() end end
local function show_page(make) return function()
    box = nil
    if not leave_drawing() then return win.again() end
    page = make(); win.again()
end end
local function back() if page.stop then page.stop() end; page = nil; win.again() end
local open_page = show_page(function() return pages.drawings({ now = sheet.doc.id, open = open_drawing, new = new_drawing, copy = copy_drawing, remove = remove_drawing, back = back }) end)
local trace_page = show_page(function() return pages.trace({ now = sheet.doc.about.trace, back = back, choose = function(path)
    page.stop(); page = nil
    sheet.doc:set("trace", path); sheet.photo(nil); sheet.below(); changed()
    win.again(); show_photo()
end }) end)
local crop_page = show_page(function() return require("crop-page")(ui, win, boxes, { picture = sheet.all(), now = sheet.doc.crop, change = function() win.again() end, back = back, done = function(c)
    local new = sheet.crop(c)
    back()
    if new then changed(); clean() end
end }) end)
function win.canvas(on)                     -- Full canvas
    full, box, lit, moving = on, nil, nil, false
    win.again()
end
local stop_drawing
local function leave(go)                    -- Close and the house. It asks only when the strokes cannot be saved
    stop_drawing(); box = nil
    if leave_drawing() then return go() end
    question = { text = "Not saved", answers = {
        { "Try again", function() leave(go) end },
        { "Stay", function() win.again() end },
        { "Leave anyway", go } } }
    win.again()
end
boxed.more = { high = 434, put = function(w)
    for n, i in ipairs({ { "Save", save }, { "Clear", clear }, { "New", new_drawing }, { "Open", open_page }, { "Copy", function() copy_drawing(sheet.doc.id) end },
        { "Trace a photo", trace_page }, { "Crop", crop_page }, { "Full canvas", function() win.canvas(true) end }, { "Close", function() leave(ui.quit) end } }) do
        boxes.button(w, 38 + (n - 1) % 3 * 336, 118 + math.floor((n - 1) / 3) * 78, 324, 66, i[1], i[2], { corner = 18 })
    end
    boxes.choice(w, 356, "Paper", { { "plain", "Plain" }, { "dots", "Dots" }, { "lines", "Lines" }, { "grid", "Grid" } }, sheet.doc.about.paper, about("paper"))
    boxes.choice(w, 442, "Mirror", { { "1", "Off" }, { "2", "2" }, { "4", "4" }, { "6", "6" }, { "12", "12" } }, sheet.doc.about.mirror, about("mirror"))
end }

-- The bar ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function off_page() if page and page.stop then page.stop() end; page, question = nil, nil end
local function pick(name) return function() -- a tap selects a tool, a second one opens its options
    local first = tool ~= name or lit ~= nil or page ~= nil
    off_page()
    if first then tool, box, lit, moving = name, nil, nil, false; settings_changed = true; save_soon()
    else box = box ~= name and name or nil end
    win.again()
end end
local function toggle(name) return function() local was = box == name and not page; off_page(); box = not was and name or nil; win.again() end end
local function turn(how) return function()
    off_page(); box = nil; win.again()
    if sheet[how]() then changed() end
end end
function win.zoom(z)
    if z < 1 or z > 4 or z == sheet.z then return end
    sheet.zoom(z); lit = "zoom"
    if z == 1 then moving = false end
    win.again()
end
local function zoom_control()
    off_page(); box = nil
    if not control then control, lit = true, "zoom"
    elseif sheet.z == 1 then control, lit, moving = false, nil, false; sheet.home()
    else lit = "zoom" end
    win.again()
end
local function make_bar()
    bar = {}
    local function tap(fn) return function() message = nil; fn() end end          -- a message goes at the next touch, also here
    local function add(key, picture, fn) bar[#bar + 1] = { key = key, icon = icon(picture), fn = tap(fn) } end
    for _, name in ipairs({ "pen", "marker", "shade", "shapes", "fill", "eraser" }) do add(name, "draw-" .. name, pick(name)) end
    bar[#bar + 1] = setmetatable({ key = "grey", fn = tap(toggle("grey")) }, { __index = function(_, k) if k == "grey" then return grey end end })
    add("recent", "draw-recent", toggle("recent"))
    add("undo", "draw-undo", turn("undo")); add("redo", "draw-redo", turn("redo"))
    add("zoom", "draw-zoom", zoom_control); add("more", "draw-more", toggle("more"))
    add("home", "kindle-home", function() leave(ui.house() and ui.go_home or ui.quit) end)
end

-- The finger ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local nothing = { move = function() end, lift = function() end }
local function op_with(name)                -- an op in the present look of this tool. The size is what is seen on the glass, so on the sheet it is smaller when zoomed in
    local t = tools[name]
    return { tool = name, style = t.style, v = grey * 17, opacity = t.opacity, w = t.size / sheet.z, density = t.density, spread = t.spread, mirror = tonumber(sheet.doc.about.mirror) or 1 }
end
local drawing                               -- what ends the present stroke, when the Kindle is locked or the page closes
local function shape_finger(x, y)
    local t = tools.shapes
    local x0, y0 = sheet.place(x, y)
    local outline, op, at, last = sheet.outline(), nil, { x, y }, 0
    local function now(nx, ny)
        at = { nx, ny }
        local o = op_with(t.with)
        local x1, y1 = sheet.place(nx, ny)
        o.shape = { kind = t.kind, x0 = x0, y0 = y0, x1 = x1, y1 = y1, filled = t.filled and t.kind ~= "Line" and t.kind ~= "Arrow", even = t.even, w = o.w }
        op = math.max(math.abs(nx - x), math.abs(ny - y)) >= SMALLEST * ui.scale and o or nil
    end
    local function lift()
        drawing = nil
        if not op then return outline.stop() end
        outline.stop(true); sheet.put(op); used_now(); changed()
    end
    drawing = lift
    return { move = function(nx, ny)
        now(nx, ny)
        if op and ui.now() - last >= 0.07 then last = ui.now(); outline.draw({ mirror = op.mirror, shape = { kind = t.kind, x0 = op.shape.x0, y0 = op.shape.y0, x1 = op.shape.x1, y1 = op.shape.y1, even = t.even, w = op.w } }) end
    end, lift = function(nx, ny) if not drawing then return end; if nx then now(nx, ny) end; lift() end }
end
local function line_eraser(x, y)
    local at
    local function try(nx, ny)
        if at and math.max(math.abs(nx - at[1]), math.abs(ny - at[2])) < px(24) then return end
        at = { nx, ny }
        if not sheet.on(nx, ny) then return end
        local op = sheet.under_finger(sheet.place(nx, ny))
        if op then sheet.erase(op); changed() end
    end
    try(x, y)
    return { move = try, lift = function() end }
end
function win.finger(x, y)
    touched_at = ui.now()
    if question or box then question, box = nil, nil; message = nil; win.again(); return nothing end          -- closes the box and draws nothing
    quiet()
    if y < px(look.bar) then return nothing end
    if moving then return sheet.drag(x, y) end
    local line = tool == "pen" or tool == "marker" or tool == "shade" or tool == "eraser" and tools.eraser.style == "Spot"
    if not line and not sheet.on(x, y) then return nothing end          -- only a line can come from beside the sheet
    if tool == "shapes" then return shape_finger(x, y) end
    if tool == "fill" then
        return { move = function() end, lift = function()
            local sx, sy = sheet.place(x, y)
            sheet.fill({ tool = "fill", v = grey * 17, opacity = tools.fill.opacity, mirror = 1 }, sx, sy); used_now(); changed()
        end }
    end
    if tool == "eraser" and tools.eraser.style == "Whole line" then return line_eraser(x, y) end
    local op = tool == "eraser" and { tool = "spot", v = 255, opacity = 100, w = tools.eraser.size / sheet.z, mirror = tonumber(sheet.doc.about.mirror) or 1 } or op_with(tool)
    if op.style == "Smooth" or op.tool ~= "shade" then op.density, op.spread = nil, nil end
    local stroke = sheet.begin(op)
    local last_x, last_y, last_at = x, y, nil
    local function take_place(nx, ny)
        if not sheet.on(nx, ny) then return stroke.away() end          -- over the bar, or beside the sheet. The line goes on when it comes back
        stroke.add(sheet.place(nx, ny))
    end
    take_place(x, y)
    local function lift()
        if not drawing then return end
        drawing = nil; touched_at = ui.now()
        if stroke.lift() then used_now(); changed() end
    end
    drawing = lift
    return { move = function(nx, ny)
        if not drawing then return end
        local at, second = ui.finger()
        if second then return end           -- only the first finger counts
        if last_at and (nx - last_x) ^ 2 + (ny - last_y) ^ 2 > px(JUMP) ^ 2 and (at - last_at) % 4294967296 < 25 and not os.getenv("INKTOP_TEST_JUMPS") then return end
        last_x, last_y, last_at = nx, ny, at
        take_place(nx, ny)
    end, lift = lift }
end
function stop_drawing() win.drag = nil; if drawing then drawing() end end
function win.on_lock(yes) if yes then stop_drawing(); save_turn = save_turn + 1; save_now() end end
function win.swipe(way) if page and page.swipe and not question then page.swipe(way) end end

-- Begin and end --------------------------------------------------------------------------------------------------------------------------------------------------------------------------
kindle.events(ui, {
    drive = function(gone)
        if gone then if sheet.doc.waiting[1] and sheet.doc:used() then save_now() end
        else ui.after(1000, function() if not ui.ended then save_soon(0) end end) end
    end,
    dark = function() ui.inverted = kindle.dark(ui.inverted); look.set(ui); if win.width then win:redraw(0, 0, win.width, win.height) end end,
})
local tidy = ui.ending
function ui.ending()                        -- however the page ends: Home, Close, or asked by the system
    stop_drawing(); leave_drawing()
    if settings_changed then write_settings() end
    tidy()
end
ui.inverted = kindle.dark(); look.set(ui)
read_settings()
make_bar()
pages = require("open-page")(ui, boxes, { change = function() win.again() end, now = function() return page end })
local start = current and doc.open(current)
if not start and not current then           -- the settings are gone, but drawings may be there
    local list = doc.list()
    start = list[1] and doc.open(list[1].id)
end
sheet.on_size = show_photo
sheet.set(start or doc.new(sheet.room()))
show_photo()
ui.every(30000, function() if trouble and not win.drag then save_now() end end)          -- also what makes ui.lua listen for the lock
win:show()
ui.run()
os.exit(0)
