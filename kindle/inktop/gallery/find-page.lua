-- Find wallpapers: a search on wallhaven.cc, small pictures first, and one saved to `pictures` with a tap. docs/files.md, "Gallery".
-- Nothing is sent before the owner searches, and then only the typed words. Always the family-safe setting, only upright pictures, and only what
-- lib/read-json.lua lets through. Everything that comes from the site is read by programs without rights.
local kindle, url, keep = require("kindle"), require("url"), require("keep")
local list, screens, thumbs = require("list"), require("screens"), require("thumbs")
local SEARCH = os.getenv("INKTOP_TEST_WALLPAPERS") or "https://wallhaven.cc/api/v1/search?categories=111&purity=100&ratios=portrait&sorting=relevance"
local PAUSE = 2                             -- seconds between two searches, at least
local ACROSS, DOWN, GAP = 3, 2, 24
local last_search = 0
-- o: icon, change, show(view), is(view), away() (says true and shows it when a computer has the drive), back, set_wallpaper(picture)
return function(ui, win, o)
    local px = ui.px
    local words, found, site_page, site_pages, page = "", {}, 0, 1, 1
    local message = o.message
    local job
    local round = 0
    local results, ask
    local small = thumbs.new({ ui = ui, name = "found", most = 24, change = function() if o.is(results) then o.change() end end })
    local function stop() round = round + 1; if job then kindle.stop(job); job = nil end end
    local function leave() stop(); small:stop(); o.back() end

    local function search(more)             -- more: the next page of the same search
        stop(); small:stop()
        local mine = round
        local function again() if found[1] then o.show(results) else ask() end end
        local function sorry(text)
            o.show({ compose = function(w, width)
                list.text(ui, w, text, list.head(ui, w, "Find wallpapers", width, o.icon) + px(32), width)
                w:button("Back", again); w:main("Try again", function() search(more) end)
            end })
        end
        if kindle.prop("wifid", "cmState") ~= "CONNECTED" then return sorry("Wi-Fi is off. Turn it on, then try again.") end
        o.show(screens.busy(ui, { title = "Searching...", icon = o.icon, text = words, home = true, stop = function() stop(); again() end }))
        local wanted = more and site_page + 1 or 1
        ui.after(math.max(1, (last_search + PAUSE - ui.now()) * 1000), function()
            if mine ~= round then return end
            last_search = ui.now()
            kindle.search(SEARCH .. "&page=" .. wanted .. "&q=" .. url.encode(words), kindle.here .. "/answer", "wallpapers", function(pid) job = pid end, function(problem, lines)
                if mine ~= round then return end
                job = nil
                last_search = ui.now()
                if problem then return sorry(problem) end
                local before = more and #found or 0
                if not more then found, page = {}, 1 end
                site_page, site_pages = wanted, tonumber(lines[1] and lines[1][1] == "pages" and lines[1][2]) or 1
                for n = 2, #lines do
                    local l = lines[n]
                    found[#found + 1] = { id = l[1], width = tonumber(l[2]), height = tonumber(l[3]), size = tonumber(l[4]), page = l[5], path = l[6], small = l[7] }
                end
                if not found[1] then return sorry("Nothing was found for \"" .. words .. "\". Try other words, in English.") end
                message.say(nil)
                if more and #found == before then message.say("There is nothing more")
                elseif more and before % (ACROSS * DOWN) == 0 then page = page + 1 end        -- otherwise this page had room left and is now fuller
                o.show(results)
            end, url.parse(SEARCH).host)
        end)
    end
    function ask()
        o.show(screens.ask(ui, { title = "Find wallpapers", icon = o.icon, question = "Searches wallhaven.cc for upright, family-safe pictures. Only your words are sent.", text = words, change = o.change, paste = kindle.pasted,
            cancel = function() if found[1] then o.show(results) else leave() end end, done = function(typed)
                typed = typed:gsub("^%s+", ""):gsub("%s+$", "")
                if typed == "" then return "Nothing was typed." end
                words = typed:sub(1, 200); search()
            end }))
    end

    -- One of them, on the whole page. It is only loaded now
    local function look_at(f)
        stop(); small:stop()
        local mine, state = round, nil
        local file, shown = kindle.here .. "/wallpaper", kindle.here .. "/wallpaper.of"
        local view = { opened = function() return state == true end, loading = function() return state == nil end }
        local function back() stop(); o.show(results) end
        local function save(done)
            if o.away() then return end
            local folder = kindle.us .. "/pictures"
            local name, wrong = keep.picture(file, folder)
            if not name then message.say(wrong); return o.show(results) end
            local text = kindle.read(folder .. "/wallpaper sources.txt", 1000000) or "Where these pictures come from. They belong to their makers and are for your own use.\n"
            kindle.write(folder .. "/wallpaper sources.txt", text .. name .. "\t" .. f.page .. "\n")
            message.say("Saved in pictures: " .. name)
            done(folder .. "/" .. name)
        end
        local function keep_it() save(function() o.show(results) end) end
        local function use_it() save(function(path) small:stop(); o.set_wallpaper({ path = path }) end) end
        function view.compose(w, width, height)
            if state == true then
                local pw, ph = ui.picture_size(shown)
                w:put({ x = math.floor((width - (pw or 1)) / 2), y = math.floor((height - px(ui.style.foot) - (ph or 1)) / 2), w = pw or 1, h = ph or 1, key = "found " .. f.id, paint = function(p, i) p:picture(shown, i.x, i.y) end })
            else
                local y = list.head(ui, w, state and "Not loaded" or "Loading...", width, o.icon) + px(32)
                list.text(ui, w, state or f.width .. " x " .. f.height .. ", " .. string.format("%.1f MB", math.max(0.1, f.size / 1048576)), y, width)
            end
            w:button("Back", back)
            if state == true then w:button("Save", keep_it); w:main("Set as wallpaper", use_it) end
        end
        o.show(view)
        job = kindle.fetch(f.path, file, "picture", function(problem)
            if mine ~= round then return end
            job = nil
            if problem then state = problem; return o.change() end
            job = kindle.picture(file, shown, win.width, win.height - px(ui.style.foot), "fit", function(code)
                if mine ~= round then return end
                job = nil
                ui.forget_picture(shown)
                state = code == 0 and true or code == 3 and "This picture is too large." or "This picture cannot be shown."
                o.change()
            end)
        end)
    end

    local taps = {}
    local function tap_of(f) taps[f] = taps[f] or function() message.say(nil); look_at(f) end; return taps[f] end
    local function pages() return math.ceil(#found / (ACROSS * DOWN)) end
    local function on() message.say(nil); if page < pages() then page = page + 1; o.change() elseif site_page < site_pages then search(true) end end
    local function back() message.say(nil); if page > 1 then page = page - 1; o.change() end end
    local function other_words() ask() end
    results = { where = function() return page end, busy = function() return small.job ~= nil end, swipe = function(way) if way > 0 then on() else back() end end, compose = function(w, width, height)
        local top = list.head(ui, w, words, width, o.icon, nil, message) + px(16)
        local more = page < pages() or site_page < site_pages
        local bottom = list.bottom(ui, height)
        local bw, bh = math.floor((width - px(112) - (ACROSS - 1) * px(GAP)) / ACROSS), math.floor((bottom - px(84) - px(12) - top - (DOWN - 1) * px(GAP)) / DOWN)
        local wanted, first = {}, (page - 1) * ACROSS * DOWN
        for n = 1, ACROSS * DOWN do
            local f = found[first + n]
            if f then
                local state = small:state(f.small)
                wanted[n] = { key = f.small, make = function(file, done, started)
                    started(kindle.fetch(f.small, file .. ".web", "picture", function(problem)
                        if problem then return done(false) end
                        started(kindle.picture(file .. ".web", file, bw, bh, "cover", function(code) os.remove(file .. ".web"); done(code == 0) end))
                    end))
                end }
                w:put({ x = px(56) + (n - 1) % ACROSS * (bw + px(GAP)), y = top + math.floor((n - 1) / ACROSS) * (bh + px(GAP)), w = bw, h = bh, fn = tap_of(f), key = "result " .. f.id .. " " .. tostring(state and "ready" or state), paint = function(p, i)
                    local pressed = i.pressed
                    p.swap = false
                    if state then p:picture(state, i.x, i.y)
                    else p:text({ label = state == false and "No preview" or "Loading...", size = 28, align = "center", x = i.x, y = i.y, w = i.w, h = i.h }) end
                    p:box(i.x, i.y, i.w, i.h, { border = "border", line = pressed and px(20) or px(3) })
                end })
            end
        end
        if page > 1 or more then list.pages(ui, w, { page = page, pages = more and page + 1 or page, bottom = bottom, width = width, back = back, on = on, text = "Page " .. page }) end
        w:button("Back", leave); w:button("Other words", other_words)
        small:want(wanted)
    end }
    ask()
end
