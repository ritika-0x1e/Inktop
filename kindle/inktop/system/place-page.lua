-- The place for the weather, chosen once by its name. The names come from Open-Meteo's search. Only the typed name is sent, and only on a tap.
local kindle, url = require("kindle"), require("url")
local list, screens = require("list"), require("screens")
local SEARCH = os.getenv("INKTOP_TEST_PLACES") or "https://geocoding-api.open-meteo.com/v1/search?count=10&language=en&format=json&name="
local place = {}
function place.words(settings)              -- as it stands in a list
    local lat, lon = tonumber(settings.latitude), tonumber(settings.longitude)
    if not lat or not lon then return nil end
    return settings.place and settings.place ~= "" and settings.place or string.format("%.1f, %.1f", lat, lon)
end
-- o: icon, change, show(view), done(note): back to where it was opened
function place.new(ui, o)
    local px = ui.px
    local job, round = nil, 0
    local view, ask = {}, nil
    local function stop() round = round + 1; if job then kindle.stop(job); job = nil end end
    local function leave(note) stop(); o.done(note) end
    local function search(name)
        stop()
        local mine = round
        o.show(screens.busy(ui, { title = "Searching...", icon = o.icon, text = name, home = true, stop = function() stop(); ask(name) end }))
        kindle.search(SEARCH .. url.encode(name), kindle.here .. "/places", "places", function(pid) job = pid end, function(problem, found)
            if mine ~= round then return end
            job = nil
            local again = function() ask(name) end
            if problem or not found[1] then
                o.show({ compose = function(w, width)
                    local y = list.head(ui, w, "Weather place", width, o.icon) + px(32)
                    list.text(ui, w, problem or "No place is named \"" .. name .. "\". Try the name of a larger town nearby.", y, width)
                    w:button("Back", function() leave() end); w:main("Search again", again)
                end })
                return
            end
            local rows, page = {}, 1
            for i, p in ipairs(found) do
                rows[i] = { label = p[1], note = p[2], key = i .. p[3] .. p[4], fn = function()
                    local good = kindle.save({ latitude = p[3], longitude = p[4], place = p[1] .. (p[2] ~= "" and ", " .. p[2] or "") })
                    if good then kindle.tell_home("reload") end
                    leave(good and "The weather is now for " .. p[1] or "Not saved. Does a computer have the Kindle's drive?")
                end }
            end
            local function on() page = page + 1; o.change() end
            local function back() page = page - 1; o.change() end
            o.show({ compose = function(w, width, height)
                local y = list.head(ui, w, "Which one?", width, o.icon)
                page = list.put(ui, w, { rows = rows, top = y, bottom = list.bottom(ui, height), width = width, page = page, on = on, back = back })
                w:button("Back", function() leave() end); w:button("Search again", again)
            end })
        end)
    end
    local function start() o.show(place.words(kindle.settings()) and view or nil) end
    function ask(text)
        o.show(screens.ask(ui, { title = "Weather place", icon = o.icon, question = "The name of your town. It is sent to Open-Meteo.com to find it.", text = text or "", paste = kindle.pasted, change = o.change,
            cancel = function() if place.words(kindle.settings()) then start() else leave() end end, done = function(typed)
                typed = typed:gsub("^%s+", ""):gsub("%s+$", "")
                if #typed < 2 then return "Type at least two letters." end
                if kindle.prop("wifid", "cmState") ~= "CONNECTED" then return "Wi-Fi is off. Turn it on, then try again." end
                search(typed)
            end }))
    end
    local function clear()
        local good = kindle.save({ latitude = false, longitude = false, place = false })
        if good then kindle.tell_home("reload") end
        leave(good and "The weather place is cleared" or "Not saved. Does a computer have the Kindle's drive?")
    end
    local function change() ask("") end
    function view.compose(w, width)
        local settings = kindle.settings()
        local y = list.head(ui, w, "Weather place", width, o.icon)
        list.put(ui, w, { rows = { { label = "Now", note = place.words(settings) or "Not set" } }, top = y, bottom = y + px(120), width = width })
        list.text(ui, w, "The home asks Open-Meteo.com for the weather here, once an hour while it shows and Wi-Fi is on. The place is rounded to about 11 km.", y + px(106 + 32), width, { size = 32 })
        w:button("Back", function() leave() end); w:button("Clear", clear); w:main("Change", change)
    end
    if place.words(kindle.settings()) then o.show(view) else ask("") end
    return { stop = stop }
end
return place
