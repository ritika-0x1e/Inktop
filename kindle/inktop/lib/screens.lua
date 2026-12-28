-- Whole-page views that several programs need: asking for a text, asking yes or no, showing a long text, and working with a Stop button.
-- Each returns a view: a table with compose(window, width, height). The program shows it by calling it from its own window.compose.
local list, keyboard = require("list"), require("keyboard")
local screens = {}
local function head(ui, w, o, width)        -- a title that may be a whole question: over several lines, if it has to be
    local free = width - ui.px(112) - w:home_room()
    local room = free - (o.icon and ui.px(84) or 0)
    if ui.measure({ label = o.title, size = 44, bold = true }) <= room then return list.head(ui, w, o.title, width, o.icon) + ui.px(32) end
    return list.text(ui, w, o.title, ui.px(44), width, { size = 48, bold = true, w = free }) + ui.px(32)
end

-- All of them take icon, the page's picture (shapes), too.
-- o: title, question, text, paste, done(text) returning a problem in words or nil, cancel, change
function screens.ask(ui, o)
    local problem
    local kb
    kb = keyboard.new({ ui = ui, text = o.text or "", paste = o.paste, plain = function() return not problem end, change = function() problem = nil; o.change() end,
        done = function(text) problem = o.done(text); if problem then o.change() end end, cancel = o.cancel })
    local view = { typing = true, keyboard = kb }
    function view.compose(w, width, height)
        local px = ui.px
        local y = list.head(ui, w, o.title, width, o.icon) + px(28)
        if o.question then y = list.text(ui, w, o.question, y, width) + px(16) end
        if problem then list.text(ui, w, problem, y, width, { size = 32, bold = true }) end
        kb:put(w, height - px(24) - 4 * px(100) - 3 * px(8) - px(24) - px(88), width, height)
    end
    return view
end

-- o: title, text, yes (its label), done, cancel
function screens.confirm(ui, o)
    local view = {}
    function view.compose(w, width)
        local y = head(ui, w, o, width)
        if o.text then list.text(ui, w, o.text, y, width) end
        w:button("Cancel", o.cancel)
        w:main(o.yes or "Yes", o.done)
    end
    return view
end

-- A long text in pages. o: title, text, close, close_label, change, mono, again (label and function of a second button), line (below the title)
function screens.text(ui, o)
    local starts, page = { 1 }, 1
    local view = { where = function() return page end }       -- for lib/glass.lua
    local text = ui.clean(o.text:gsub("\r\n?", "\n"):gsub("\t", "    "))
    local function on() page = page + 1; o.change() end
    local function back() page = page - 1; o.change() end
    function view.compose(w, width, height)
        local px = ui.px
        local y = list.head(ui, w, o.title, width, o.icon, nil, o.line) + px(24)
        local bottom = list.bottom(ui, height) - px(8)
        if view.height ~= height then starts, view.height, page = { 1 }, height, 1 end
        local from = starts[page]
        local to = from <= #text and list.fit(ui, text, from, width - px(112), bottom - y, 32, o.mono) or #text
        starts[page + 1] = to + 1
        if #text > 0 then list.text(ui, w, text:sub(from, to), y, width, { size = 32, mono = o.mono }) end
        w:button(o.close_label or "Back", o.close)
        if page > 1 then w:button("Previous", back) end
        if to < #text then w:button("Next", on) elseif o.again and page == 1 then w:button(o.again[1], o.again[2]) end
        view.last = to >= #text
    end
    return view
end

-- o: title, text, stop; home: nothing is changed on the drive, so the Home button can stay
function screens.busy(ui, o)
    local view = { loading = function() return true end }
    function view.compose(w, width)
        w.no_home = not o.home
        local y = head(ui, w, o, width)
        if o.text then list.text(ui, w, o.text, y, width) end
        if o.stop then w:button("Stop", o.stop) end
    end
    return view
end
return screens
