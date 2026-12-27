-- What the dashboard shows: the month, and the current book from KOReader. It only reads.
-- KOReader keeps its history and its notes on each book as Lua files. They are read here as text and never run: a file that holds anything
-- but plain values is refused, and the book is left out.
local data = {}

-- The month as weeks of seven numbers, 0 for a day of another month. first: the weekday a week starts with, 1 Sunday, 2 Monday
function data.weeks(year, month, first)
    local days = os.date("*t", os.time({ year = year, month = month + 1, day = 0, hour = 12 })).day
    local start = os.date("*t", os.time({ year = year, month = month, day = 1, hour = 12 })).wday
    local weeks, day = {}, 1 - (start - first) % 7
    while day <= days do
        local week = {}
        for i = 1, 7 do week[i] = day >= 1 and day <= days and day or 0; day = day + 1 end
        weeks[#weeks + 1] = week
    end
    return weeks
end

-- "return { ... }" with tables, texts, numbers, true, false and nil. Anything else gives nil.
local PLAIN = { a = "\a", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", v = "\v", ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }
function data.parse(text)
    local at = 1
    local function space()
        while true do
            at = text:find("%S", at) or #text + 1
            if text:sub(at, at + 1) ~= "--" or text:find("^%-%-%[=*%[", at) then return end
            at = text:find("\n", at, true) or #text + 1
        end
    end
    local function take(sign) space(); if text:sub(at, at + #sign - 1) == sign then at = at + #sign; return true end end
    local function word(w) if text:find("^" .. w .. "%f[^%w_]", at) then at = at + #w; return true end end
    local function str(mark)
        local parts = {}
        while true do
            local stop = text:find('[\\\n' .. mark .. ']', at) or error("text without an end")
            parts[#parts + 1] = text:sub(at, stop - 1)
            local c = text:sub(stop, stop)
            if c == mark then at = stop + 1; return table.concat(parts) end
            if c == "\n" then error("text without an end") end
            local digits = text:match("^%d%d?%d?", stop + 1)
            if digits then
                if tonumber(digits) > 255 then error("no such character") end
                parts[#parts + 1] = string.char(tonumber(digits)); at = stop + 1 + #digits
            else
                parts[#parts + 1] = PLAIN[text:sub(stop + 1, stop + 1)] or error("unknown sign"); at = stop + 2
            end
        end
    end
    local value
    local function tab(depth)
        if depth > 20 then error("too deep") end
        local t, n = {}, 0
        while not take("}") do
            local key
            if take("[") then
                key = value(depth); if key == nil or key ~= key then error("no name") end
                if not (take("]") and take("=")) then error("no value") end
            else
                local name = text:match("^([%a_][%w_]*)%s*=[^=]", at)
                if name then key = name; at = text:find("=", at, true) + 1 else n = n + 1; key = n end
            end
            t[key] = value(depth)
            if not (take(",") or take(";")) then
                if take("}") then return t end
                error("no comma")
            end
        end
        return t
    end
    function value(depth)
        space()
        local c = text:sub(at, at)
        if c == "{" then at = at + 1; return tab(depth + 1) end
        if c == '"' or c == "'" then at = at + 1; return str(c) end
        if word("true") then return true elseif word("false") then return false elseif word("nil") then return nil end
        local digits = text:match("^%-?[%d.][%w.]*", at)
        if digits and digits:find("[eE]$") then digits = text:match("^%-?[%d.]+[eE][+-]?%d+", at) end
        local number = digits and tonumber(digits)
        if not number then error("not a plain value") end
        at = at + #digits
        return number
    end
    local good, result = pcall(function()
        space()
        if not word("return") then error("no return") end
        local v = value(0)
        space()
        if at <= #text then error("more than one value") end
        return v
    end)
    if good and type(result) == "table" then return result end
    return nil, good and "not a table" or tostring(result)
end

local function file(path, most)             -- nil when it is not there or far too large
    local f = io.open(path, "rb")
    local text = f and f:read(most + 1)
    if f then f:close() end
    return text and #text <= most and text or nil
end
local function look(t, ...)                 -- t.a.b, or nil
    for _, name in ipairs({ ... }) do if type(t) ~= "table" then return nil end; t = t[name] end
    return t
end
local function text_of(v) return type(v) == "string" and v:find("%S") and v:gsub("^%s+", ""):gsub("%s+$", "") or nil end

local function notes_on(koreader, path)     -- next to the book, or all in KOReader's own folder: both are settings of KOReader
    local stem, ending = path:match("^(.+)%.([^./]+)$")
    if not stem then stem, ending = path, "" end
    for _, folder in ipairs({ stem .. ".sdr", koreader .. "/docsettings" .. stem .. ".sdr" }) do
        local text = file(folder .. "/metadata." .. ending .. ".lua", 4 * 1048576)
        local t = text and data.parse(text)
        if t then return t end
    end
end

-- The book opened last that is not finished: { title, author, part (0 to 1), pages }. nil: none
function data.book(koreader)
    local text = file(koreader .. "/history.lua", 1048576)
    local list = {}
    for _, h in pairs(text and data.parse(text) or {}) do
        if type(h) == "table" and type(h.file) == "string" then list[#list + 1] = { file = h.file, time = tonumber(h.time) or 0 } end
    end
    table.sort(list, function(a, b) if a.time ~= b.time then return a.time > b.time end; return a.file < b.file end)
    for n = 1, math.min(#list, 20) do
        local path = list[n].file
        local f = path:sub(1, 1) == "/" and io.open(path, "rb")
        if f then f:close() end
        local t = f and notes_on(koreader, path)
        local state = look(t, "summary", "status")
        local part = look(t, "percent_finished")
        if type(part) == "number" and part == part and state ~= "complete" and state ~= "abandoned" then
            local author = text_of(look(t, "doc_props", "authors")) or text_of(look(t, "stats", "authors"))
            if author == "N/A" then author = nil end
            local pages = look(t, "doc_pages") or look(t, "stats", "pages")
            return {
                title = text_of(look(t, "doc_props", "title")) or text_of(look(t, "stats", "title")) or path:match("([^/]+)%.[^./]+$") or path:match("[^/]*$"),
                author = author and author:gsub("%s*\n%s*", ", ") or nil,
                part = math.max(0, math.min(1, part)),
                pages = type(pages) == "number" and pages >= 1 and pages < 1e6 and math.floor(pages) or nil,
            }
        end
    end
end
return data
