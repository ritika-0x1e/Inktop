-- For the tests: writes what is on an Inktop page, and which parts are drawn again, to the file INKTOP_UI_TRACE_TO.
return function(ui)
    local path = os.getenv("INKTOP_UI_TRACE_TO")
    ui.hooks.placed = function(w)
        local path = w.popup and path .. ".popup" or path
        local f = io.open(path .. ".new", "w")
        for _, i in ipairs(w.items) do f:write("text\t", i.label or "picture", i.value and "\t" .. i.value or "", "\n") end
        for _, b in ipairs(w.buttons) do f:write("button\t", b.label, "\t", b.x + b.w / 2, "\t", b.y + b.h / 2, "\n") end
        local first
        for _, b in ipairs(w.buttons) do first = math.min(first or b.y, b.y) end
        f:write("room\t", (first or w.height) - w.content_end, "\n")
        local spare = 999
        for _, b in ipairs(w.buttons) do spare = math.min(spare, b.w - b.text_w) end
        f:write("spare\t", spare, "\n")
        for _, i in ipairs(w.items) do if i.fn then f:write("tap\t", i.label, "\t", i.x + i.w / 2, "\t", i.y + i.h / 2, "\n") end end
        f:close(); os.rename(path .. ".new", path)
    end
    ui.hooks.drawn = function(w, a)
        local f = io.open(path .. (w.popup and ".popup.drawn" or ".drawn"), "a"); f:write(string.format("%d %d %d %d\n", a.x, a.y, a.width, a.height)); f:close()
    end
end
