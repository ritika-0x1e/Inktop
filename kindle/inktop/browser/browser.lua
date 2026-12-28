-- Our light browser: text, links and pictures, one screen after the other. No JavaScript, no logins, no cookies. See docs/browser.md.
-- Nothing from the internet is opened in this program itself: fetch.lua, read-page.lua and picture.lua do that, without rights.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local kindle, url, flow, keep = require("kindle"), require("url"), require("flow"), require("keep")
local list, screens, keyboard = require("list"), require("screens"), require("keyboard")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests
local px = ui.px
local SEARCH = os.getenv("INKTOP_TEST_SEARCH") or "https://lite.duckduckgo.com/lite/?q="
local LINKS = kindle.home .. "/links.txt"

local win = ui.page()
win.name = "L:A_N:application_PC:T_ID:org.inktop.browser"
local message = require("message")(ui, win)
win.holds, win.buffered, win.flat = true, true, true
local ICON = require("icons").load(here .. "/icons/browser.svg") or nil
local view, start_view, page_view
local shown                                  -- the page: { address, page, flow, at }
local history, ahead = {}, {}     -- the pages before this one, and after "back" those after it
local job                                    -- the program that is loading a page or a picture
local function change() win:change() end
local function show(v) view = v; change() end
function win.compose(w, width, height)
    w.steady = view.typing and w.typing or false
    w.typing = view.typing
    view.compose(w, width, height)
end
local round = 0                              -- what was started before the last stop is not listened to any more
local function stop() round = round + 1; if job then kindle.stop(job); job = nil end end

local function button(w, x, y, bw, bh, label, fn, look)
    look = look or {}
    w:put({ x = x, y = y, w = bw, h = bh, fn = fn, key = "button " .. label, paint = function(p, i)
        p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(18) })
        p:text({ label = label, size = look.size or 34, align = look.align or "center", cut = true, x = i.x + px(20), y = i.y, w = i.w - px(40), h = i.h })
    end })
end

-- Saved links: one text file, an address and a title on each line --------------------------------------------------------------
local function saved()
    local out = {}
    for line in (kindle.read(LINKS, 100000) or ""):gmatch("[^\n]+") do
        local address, title = line:match("^(%S+)\t?(.*)$")
        if address and url.parse(address) and #out < 200 then out[#out + 1] = { address = address, title = title ~= "" and title or address } end
    end
    return out
end
local function keep_links(all)
    if kindle.drive_taken() then return false end
    local lines = {}
    for i, l in ipairs(all) do lines[i] = l.address .. "\t" .. l.title:gsub("[%c]", " ") end
    return kindle.write(LINKS, table.concat(lines, "\n") .. (#lines > 0 and "\n" or ""))
end
local function save_link(address, title)
    local all = saved()
    for _, l in ipairs(all) do if l.address == address then return "This link is saved already" end end
    all[#all + 1] = { address = address, title = title ~= "" and title:sub(1, 200) or address }
    return keep_links(all) and "Link saved" or "Not saved. Does a computer have the drive?"
end

-- Loading ----------------------------------------------------------------------------------------------------------------------
local PAGE = here .. "/page"
local go, amazon
local function problem(address, text, again)
    show({ compose = function(w, width)
        local y = list.head(ui, w, "This page did not open", width, ICON) + px(28)
        y = list.text(ui, w, text, y, width) + px(24)
        list.text(ui, w, address, y, width, { size = 28 })
        w:button("Back", function() if shown then show(page_view) else show(start_view) end end)
        w:button("Try again", again)
        if url.parse(address) then w:button("Amazon's browser", function() amazon(address) end) end
    end })
end
local function clean_pictures()              -- those of the last screen
    if shown and shown.pictures then for _, p in pairs(shown.pictures) do if p.file then ui.forget_picture(p.file); for _, e in ipairs({ "", ".of" }) do os.remove(p.file .. e) end end end end
    if shown then shown.pictures = {} end
end
local function open_page(address, page, at)
    clean_pictures()
    shown = { address = address, page = page, at = at or 1, pictures = {} }
    message.say(nil)
    show(page_view)
end
function go(address, at, how)                 -- at: the screen to open, when going back. how: "back" or "forward", or nil for a new page
    local u = url.parse(address)
    if not u then return problem(address, "The browser opens only addresses that start with http or https.", function() go(address) end) end
    address = url.text(u)
    stop(); message.say(nil)
    local over, mine = false, round
    local function done(text, last)
        if round ~= mine then return end
        over, job = true, nil
        if text then return problem(address, text, function() go(address, at, how) end) end
        if how then table.remove(how == "back" and history or ahead) else ahead = {} end
        local to = how == "back" and ahead or history
        if shown then to[#to + 1] = { address = shown.address, at = shown.at }; if #to > 50 then table.remove(to, 1) end end
        local result = kindle.read(PAGE .. ".parts") or ""
        os.remove(PAGE .. ".parts"); os.remove(PAGE)
        open_page(last, flow.read(result), at)
    end
    job = kindle.fetch(address, PAGE, "page", function(wrong, last, content)
        if round ~= mine then return end
        if wrong then return done(wrong) end
        if content:find("^image/") then      -- an address of a picture alone
            kindle.write(PAGE .. ".parts", "img\t" .. last .. "\t\n"); return done(nil, last)
        end
        job = kindle.start({ here .. "/luajit", here .. "/read-page.lua", PAGE, PAGE .. ".parts", last, content }, function(code)
            if code == 0 and os.rename(PAGE .. ".parts.new", PAGE .. ".parts") then return done(nil, last) end
            os.remove(PAGE .. ".parts.new")
            done(code == 4 and "This is a file, not a page. The browser shows only pages and pictures." or "This page could not be read.")
        end)
    end)
    ui.after(300, function()                  -- quick pages show nothing in between
        if over or round ~= mine then return end
        show(screens.busy(ui, { title = "Loading...", icon = ICON, text = u.host, home = true, stop = function() if not over then over = true; stop(); if shown then show(page_view) else show(start_view) end end end }))
    end)
end
-- A page that needs JavaScript goes to Amazon's browser. The address is one word of a list, and never part of a command line.
function amazon(address)
    kindle.start({ "lipc-set-prop", "com.lab126.appmgrd", "start", "app://com.lab126.browser?view=" .. address:gsub("[^%w:/._~-]", function(c) return string.format("%%%02X", c:byte()) end) })
    ui.after(700, ui.quit)
end
local function follow(address)               -- DuckDuckGo sends results through itself; the real address is in the link
    local real = address:match("^https?://[%w.]*duckduckgo%.com/l/%?.*uddg=([^&]+)")
    go(real and url.decode(real) or address)
end

-- Asking for an address or a search ----------------------------------------------------------------------------------------------
local function wanted(typed)                 -- a problem in words, or nil and it opens
    typed = typed:gsub("^%s+", ""):gsub("%s+$", "")
    if typed == "" then return "Nothing was typed." end
    if typed:find("^https?://") then go(typed)
    elseif typed:find("^[%w-]+%.[%w.-]+[/%w]") and not typed:find("%s") then go("https://" .. typed)
    else go(SEARCH .. url.encode(typed)) end
end
local function ask_address()
    show(screens.ask(ui, { title = "Search or address", icon = ICON, text = shown and shown.address or "", change = change, paste = kindle.pasted, cancel = function() show(page_view) end, done = wanted }))
end

-- The start page ----------------------------------------------------------------------------------------------------------------
local link_page = 1
local function links_on() link_page = link_page + 1; change() end
local function links_back() link_page = link_page - 1; change() end
local taps, holds = {}, {}
local function forget(l) return function()
    show(screens.confirm(ui, { title = "Remove this link?", text = l.title .. "\n" .. l.address, yes = "Remove", cancel = function() show(start_view) end, done = function()
        local all = saved()
        for i, o in ipairs(all) do if o.address == l.address then table.remove(all, i); break end end
        message.say(keep_links(all) and "Removed" or "Not removed. Does a computer have the drive?")
        show(start_view)
    end }))
end end
local function to_page() show(page_view) end
local function forward() local next = ahead[#ahead]; if next then go(next.address, next.at, "forward") end end
local search                                 -- the keyboard of the start page, with what is typed there
search = keyboard.new({ ui = ui, paste = kindle.pasted, go = "Search", plain = function() return true end, change = change, done = function(typed)
    local wrong = wanted(typed)
    message.say(wrong)
    if wrong then change() else search.text = "" end
end })
start_view = { typing = true, compose = function(w, width, height)
    local y = list.head(ui, w, "Browser", width, ICON, nil, message) + px(20)
    local bottom = search:put(w, y, width, height - px(ui.style.foot) + px(8)) - px(12)
    y = y + px(88) + px(20)
    y = list.text(ui, w, "Bookmarks", y, width, { size = 32, bold = true, cut = true }) + px(4)
    local all, rows = saved(), {}
    if #all == 0 then list.text(ui, w, "Links that you save stand here. This browser shows text and pictures; sites that need more open in Amazon's browser.", y + px(12), width, { size = 30 }) end
    for i, l in ipairs(all) do
        local key = l.address .. i
        taps[key] = taps[key] or function() message.say(nil); go(l.address) end
        holds[key] = holds[key] or forget(l)
        rows[i] = { label = l.title, note = l.address:match("^%a+://([^/]*)"), key = key, fn = taps[key], hold = holds[key] }
    end
    link_page = list.put(ui, w, { rows = rows, top = y, bottom = bottom, width = width, page = link_page, on = links_on, back = links_back })
    w:button("Close", ui.quit)
    if shown then w:button("Back to the page", to_page) elseif ahead[1] then w:button("Forward", forward) end
end }

-- Pictures of the screen that shows, one after the other ------------------------------------------------------------------------------
local box_w, box_h
local function load_pictures(items)
    if job then return end
    local mine, this = shown, round
    for _, i in ipairs(items) do
        if i.kind == "picture" and not mine.pictures[i.number] then
            local p = { file = here .. "/picture" .. i.number }
            mine.pictures[i.number] = p
            local function done(state) if round ~= this then return end; job = nil; p.state = state; if shown == mine and view == page_view then change() end end
            job = kindle.fetch(i.address, p.file, "picture", function(wrong)
                if round ~= this then return end
                if wrong then return done(wrong) end
                job = kindle.picture(p.file, p.file .. ".of", box_w, box_h, "fit", function(code)
                    ui.forget_picture(p.file .. ".of")
                    if code ~= 0 then os.remove(p.file) end
                    done(code == 0 and true or code == 3 and "This picture is too large." or "Only JPEG, PNG and GIF can be shown.")
                end)
            end)
            return
        end
    end
end
local function save_picture(i, wallpaper)
    local p = shown.pictures[i.number]
    if not p or p.state ~= true then message.say("The picture is not loaded"); return show(page_view) end
    local name, wrong = keep.picture(p.file, wallpaper and kindle.home .. "/wallpapers" or kindle.us .. "/pictures")
    if not name then message.say(wrong)
    elseif not wallpaper then message.say("Saved in pictures: " .. name)
    elseif kindle.set("wallpaper", name) then kindle.tell_home("reload"); message.say("Saved, and it is the wallpaper now")
    else message.say("Saved, but the wallpaper could not be set") end
    show(page_view)
end
local function link_menu(address, title, picture)
    local rows = {}
    local function row(label, fn) rows[#rows + 1] = { label = label, fn = fn, key = label } end
    if picture then
        row("Save", function() save_picture(picture, false) end)
        row("Save and set as wallpaper", function() save_picture(picture, true) end)
    end
    if address then
        row("Open", function() follow(address) end)
        row("Save link", function() message.say(save_link(address, title)); show(page_view) end)
        row("Copy link", function() kindle.copied(address); message.say("Copied. The keyboard now has a Paste button"); show(page_view) end)
        row("Open in Amazon's browser", function() amazon(address) end)
    end
    show({ compose = function(w, width, height)
        local y = list.head(ui, w, picture and "This picture" or title ~= "" and title or "This link", width, ICON) + px(16)
        y = list.text(ui, w, (picture and picture.address or address), y, width, { size = 26, cut = true }) + px(8)
        list.put(ui, w, { rows = rows, top = y, bottom = list.bottom(ui, height), width = width })
        w:button("Cancel", to_page)
    end })
end

-- A page --------------------------------------------------------------------------------------------------------------------------------
local function turn(by) stop(); clean_pictures(); message.say(nil); shown.at = shown.at + by; change() end
local function next_screen() turn(1) end
local function previous_screen() turn(-1) end
local function back()
    local last = history[#history]
    if last then return go(last.address, last.at, "back") end
    ahead[#ahead + 1] = { address = shown.address, at = shown.at }
    stop(); clean_pictures(); shown = nil; message.say(nil); show(start_view)
end
local function to_start() stop(); message.say(nil); show(start_view) end
local function menu()                        -- of the whole page
    local s, rows = shown, {}
    local function row(label, fn) rows[#rows + 1] = { label = label, fn = fn, key = label } end
    row("Open in Amazon's browser", function() amazon(s.address) end)
    row("Save link", function() message.say(save_link(s.address, s.page.title)); show(page_view) end)
    row("Copy address", function() kindle.copied(s.address); message.say("Copied. The keyboard now has a Paste button"); show(page_view) end)
    row("Load again", function() local address, at = s.address, s.at; shown = nil; go(address, at) end)
    row("Bookmarks and search", to_start)
    show({ compose = function(w, width, height)
        local y = list.head(ui, w, s.page.title ~= "" and s.page.title or "This page", width, ICON) + px(16)
        y = list.text(ui, w, s.address, y, width, { size = 26, cut = true }) + px(8)
        list.put(ui, w, { rows = rows, top = y, bottom = list.bottom(ui, height), width = width })
        w:button("Back", to_page)
    end })
end
local function this_in_amazon() amazon(shown.address) end
local BACK = { field = 64, { { "move_to", 40, 14 }, { "line_to", 22, 32 }, { "line_to", 40, 50 }, stroke = "text", width = 5 } }
local FORWARD = { field = 64, { { "move_to", 24, 14 }, { "line_to", 42, 32 }, { "line_to", 24, 50 }, stroke = "text", width = 5 } }
local NOWHERE = { field = 64, { { "move_to", 24, 14 }, { "line_to", 42, 32 }, { "line_to", 24, 50 }, stroke = "faint", width = 5 } }
local MENU = { field = 64 }
for n = 1, 3 do MENU[n] = { { "move_to", 14, 4 + 14 * n }, { "line_to", 50, 4 + 14 * n }, stroke = "text", width = 5 } end
local TOP = 104                              -- the bar above a page
local function bar(w, width)
    local s, h, right = shown, px(TOP), list.right(ui, w, width) + (w:home_room() > 0 and 0 or px(28))
    local function sign(name, x, shapes, fn)
        w:put({ x = x, y = 0, w = px(88), h = h, fn = fn, key = "top " .. name, paint = function(p, i)
            if i.pressed then p:box(i.x, i.y, i.w, i.h, { fill = "page" }) end
            p:icon(shapes, i.x + px(12), i.y + math.floor((h - px(64)) / 2), px(64))
        end })
    end
    sign("back", px(28), BACK, back)
    if ahead[1] then sign("forward", px(116), FORWARD, forward) else sign("no forward", px(116), NOWHERE) end
    sign("menu", right - px(88), MENU, menu)
    local host = s.address:match("^%a+://([^/]*)") or ""
    local label = (s.address:find("^http:") and "Not secure: " or "") .. host .. (s.page.title ~= "" and "  -  " .. s.page.title or "")
    w:put({ x = px(212), y = px(6), w = right - px(96) - px(212), h = px(60), fn = ask_address, key = "address " .. label, paint = function(p, i)
        p:box(i.x, i.y, i.w, i.h, { fill = "page", border = "border", corner = px(18) })
        p:text({ label = label, size = 28, cut = true, x = i.x + px(20), w = i.w - px(40), y = i.y, h = i.h })
    end })
    message.put(w, { x = px(212), y = px(68), w = right - px(96) - px(212), h = px(34), size = 26 })
    w:put({ x = 0, y = h, w = width, h = px(3), key = "line", paint = function(p, i) p:box(i.x, i.y, i.w, i.h, { fill = "text" }) end })
    return h + px(3)
end
local function count_pages(s, flow, n)        -- the rest of a long page, one screen at a time while nothing else happens, so that "of 12" can be said
    ui.after(250, function()
        if shown ~= s or s.flow ~= flow or ui.ended then return end
        if job or win.down then return count_pages(s, flow, n) end
        if not flow.done and n < 200 and flow.screen(n) then return count_pages(s, flow, n + 1) end
        if view == page_view then change() end
    end)
end
page_view = { compose = function(w, width, height)
    local s = shown
    local y = bar(w, width) + px(12)
    if s.page.script and s.page.words < 200 and s.page.pictures == 0 then
        y = list.text(ui, w, "This page seems to need JavaScript, which this browser does not run.", y + px(16), width) + px(16)
        button(w, px(56), y, px(560), px(88), "Open in Amazon's browser", this_in_amazon)
        y = y + px(88) + px(24)
    elseif s.page.words == 0 and s.page.pictures == 0 then y = list.text(ui, w, "There is no text on this page.", y + px(16), width) + px(16) end
    local bottom = list.bottom(ui, height)
    local room, text_w = bottom - y, width - px(112)
    if not s.flow or s.room ~= room then s.flow, s.room = flow.new(ui, s.page, text_w, room), room; count_pages(s, s.flow, 2) end
    while s.at > 1 and not s.flow.screen(s.at) do s.at = s.at - 1 end
    local items = s.flow.screen(s.at) or {}
    box_w, box_h = text_w, px(420) - px(6)
    for n, i in ipairs(items) do
        local address = i.link and s.page.links[i.link]
        if address and not i.fn then         -- one function for each piece, so that it stays the same piece
            i.fn = function() follow(address) end
            if i.kind == "words" then i.hold = function() link_menu(address, i.text) end end
        end
        if i.kind == "picture" and not i.hold then
            i.hold = function() link_menu(address, "", i) end
            i.fn = i.fn or i.hold
        end
        if i.kind == "words" then
            w:put({ x = px(56) + i.x, y = y + i.y, w = i.w + px(4), h = i.h, fn = i.fn, hold = i.hold, key = (i.fn and "a " or "w ") .. s.at .. "." .. n .. " " .. i.text, paint = function(p, o)
                if o.pressed then p:box(o.x, o.y, o.w, o.h, { fill = "page" }) end
                p:text({ label = i.text, size = i.style.size, bold = i.style.bold, mono = i.style.mono, x = o.x, y = o.y, w = o.w, h = o.h })
                if i.fn then p:box(o.x, o.y + o.h - px(10), i.w, px(2), { fill = "text" }) end
            end })
        else
            local pic = s.pictures[i.number]
            local state = pic and pic.state
            w:put({ x = px(56), y = y + i.y, w = i.w, h = i.h, fn = i.fn, hold = i.hold, key = "img " .. s.at .. "." .. n .. " " .. tostring(state), paint = function(p, o)
                local file = pic and pic.file and pic.file .. ".of"
                local pw, ph
                if state == true then pw, ph = ui.picture_size(file) end
                if pw and p:picture(file, o.x + math.floor((o.w - pw) / 2), o.y + math.floor((o.h - ph) / 2)) then
                    if o.pressed or i.link then p:box(o.x + math.floor((o.w - pw) / 2), o.y + math.floor((o.h - ph) / 2), pw, ph, { border = "border", line = o.pressed and px(12) or px(3) }) end
                else
                    p:box(o.x, o.y, o.w, o.h, { fill = "page", border = "border" })
                    p:text({ label = (state or "Loading the picture...") .. (i.text ~= "" and "\n" .. i.text or ""), size = 28, wrap = true, x = o.x + px(24), y = o.y, w = o.w - px(48), h = o.h })
                end
            end })
        end
    end
    local last = s.flow.last(s.at)
    w:button("Close", ui.quit)
    if s.at > 1 then w:button("Previous", previous_screen) end
    if not last then w:button("Next", next_screen) end
    local label = "Page " .. s.at .. (s.flow.done and " of " .. math.max(s.at, #s.flow.screens - (#s.flow.screens[#s.flow.screens] == 0 and 1 or 0)) or "")
    w:put({ x = px(366), y = height - px(ui.style.foot) + px(3), w = px(340), h = px(ui.style.foot) - px(3), key = label, paint = function(p, i) p:text({ label = label, size = 30, align = "center", x = i.x, y = i.y, w = i.w, h = i.h }) end })
    load_pictures(items)
end }

function win.swipe(way)                      -- to the left: the next part of the page
    if view ~= page_view or not shown.flow then return end
    if way < 0 and shown.at > 1 then previous_screen() elseif way > 0 and not shown.flow.last(shown.at) then next_screen() end
end
kindle.events(ui, { dark = function() ui.set_inverted(kindle.dark(ui.inverted), win) end })
ui.inverted = kindle.dark()
view = start_view
if arg[1] and url.parse(arg[1]) then ui.after(200, function() go(arg[1]) end) end
win:show()
ui.run()
stop()
os.exit(0)
