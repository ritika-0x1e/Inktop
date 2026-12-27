-- Turns the parts of a page into screens: words into lines, lines into screens, only as far as they are needed. No GTK here except measuring.
local flow = {}
local LINE = 60                              -- height of a line, so that every link is at least 60 px high to tap
local STYLES = { p = { size = 34 }, h = { size = 42, bold = true }, li = { size = 34, indent = 44, dot = true }, pre = { size = 28, mono = true }, quote = { size = 34, indent = 44 } }

function flow.read(text)                     -- the result of read-page.lua. It is only data: numbers are checked, texts only shown
    local page = { parts = {}, links = {}, title = "", words = 0, pictures = 0 }
    for line in text:gmatch("([^\n]*)\n") do
        local kind, rest = line:match("^(%a+)\t?(.*)$")
        if kind == "title" then page.title = rest
        elseif kind == "link" then local n, to = rest:match("^(%d+)\t(.*)$"); if n then page.links[tonumber(n)] = to end
        elseif kind == "script" then page.script = true
        elseif kind == "t" then page.parts[#page.parts + 1] = { "t", rest }; page.words = page.words + #rest
        elseif kind == "a" then local n, words = rest:match("^(%d+)\t(.*)$"); if n then page.parts[#page.parts + 1] = { "a", words, tonumber(n) }; page.words = page.words + #words end
        elseif kind == "img" then local to, alt = rest:match("^([^\t]*)\t(.*)$"); if to then page.pictures = page.pictures + 1; page.parts[#page.parts + 1] = { "img", to, alt, number = page.pictures } end
        elseif kind == "piclink" then local last = page.parts[#page.parts]; if last and last[1] == "img" then last.link = tonumber(rest) end
        elseif STYLES[kind] then page.parts[#page.parts + 1] = { "block", kind } end
    end
    return page
end

-- ui: for px and measure. width: of the text. Screens are made one by one: screen(n) returns a list of things to draw, or nil after the last.
function flow.new(ui, page, width, height)
    local px = ui.px
    local f = { screens = {}, done = false }
    local line_h = px(LINE)
    local widths = {}
    local function wide(text, style)
        local key = style.size .. (style.bold and "b" or "") .. (style.mono and "m" or "") .. text
        local w = widths[key]
        if not w then w = ui.measure({ label = text, size = style.size, bold = style.bold, mono = style.mono }); widths[key] = w end
        return w
    end
    local part, inside = 1, 1                -- where we are: which part, and which byte of it
    local style, screen, x, y = STYLES.p, {}, 0, 0
    local function gap_of(s) s.blank = s.blank or wide("a a", s) - wide("aa", s); return s.blank end          -- width of a space
    local run                                -- words of one kind next to each other are drawn as one
    local function finish_run() if run then screen[#screen + 1] = run; run = nil end end
    local function new_line() finish_run(); x = style.indent and px(style.indent) or 0; y = y + line_h end

    local function word(text, link, gap)    -- false: no room left on this screen
        local blank = gap_of(style)
        local w = wide(text, style)
        local left = style.indent and px(style.indent) or 0
        if x > left and x + (gap and blank or 0) + w > width then new_line(); gap = false end
        if y + line_h > height then return false end
        if x == left or x == 0 then gap = false; x = math.max(x, left) end
        if gap then x = x + blank end
        if run and run.link == link and run.y == y then run.text = run.text .. (gap and " " or "") .. text; run.w = x + w - run.x
        else
            finish_run()
            run = { kind = "words", x = x, y = y, w = w, h = line_h, text = text, link = link, style = style }
        end
        x = x + w
        return true
    end
    local function pieces(text)              -- a word that is wider than the page is cut
        if wide(text, style) <= width - px(60) then return nil end
        local n = math.max(1, math.floor(#text * (width - px(60)) / wide(text, style) * 0.9))
        while n > 1 and (text:byte(n + 1) or 0) >= 128 and text:byte(n + 1) < 192 do n = n - 1 end
        return text:sub(1, n)
    end

    local function make()                    -- the next screen
        screen, run = {}, nil
        x, y = style.indent and px(style.indent) or 0, 0
        local first = true
        while part <= #page.parts do
            local p = page.parts[part]
            if p[1] == "block" then
                finish_run()
                if not first then
                    if x > (style.indent and px(style.indent) or 0) then y = y + line_h end
                    if style ~= STYLES.pre and STYLES[p[2]] ~= STYLES.li then y = y + px(14) end
                end
                style = STYLES[p[2]]
                if y + line_h > height then return screen end
                x = style.indent and px(style.indent) or 0
                if style.dot then screen[#screen + 1] = { kind = "words", x = px(12), y = y, w = px(24), h = line_h, text = "\226\128\162", style = STYLES.p } end
                part = part + 1
            elseif p[1] == "img" then
                finish_run()
                local h = px(420)
                if x > (style.indent and px(style.indent) or 0) then y = y + line_h; x = style.indent and px(style.indent) or 0 end
                if y + h + px(16) > height and not first then return screen end
                screen[#screen + 1] = { kind = "picture", x = 0, y = y + px(8), w = width, h = h, address = p[2], text = p[3], number = p.number, link = p.link }
                y = y + h + px(24)
                part = part + 1; first = false
            else
                local text = p[2]
                while inside <= #text do
                    local s, e = text:find("[^ ]+", inside)
                    if not s then break end
                    local gap = s > inside or false
                    local w = text:sub(s, e)
                    local cut = pieces(w)
                    if cut then w = cut; e = s + #cut - 1 end
                    if not word(w, p[3], gap) then finish_run(); inside = s; return screen end
                    inside = e + 1; first = false
                end
                part = part + 1; inside = 1
            end
        end
        finish_run()
        f.done = true
        return screen
    end
    function f.screen(n)
        while #f.screens < n and not f.done do f.screens[#f.screens + 1] = make() end
        return f.screens[n]
    end
    function f.last(n) return f.done and n >= #f.screens or not f.screen(n + 1) or #f.screen(n + 1) == 0 end
    return f
end
return flow
