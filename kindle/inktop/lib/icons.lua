-- Reads Inktop's own line drawings: square SVG files with only g, path, rect, circle and ellipse. Anything else is an error.
-- Black becomes the text colour and white the page colour, so an icon also works on an inverted tile.
local icons = {}

local function attributes(text, from)
    local a = setmetatable({}, { __index = from })
    for name, value in text:gmatch('([%w-]+)="([^"]*)"') do a[name] = value end
    return a
end
local ROLES = { ["#000"] = "text", ["#fff"] = "page", currentColor = "text" }
local function role(value)
    if value == nil or value == "none" then return nil end
    return ROLES[value] or error("colour " .. value .. " is not known")
end
local function number(a, name, default) return tonumber(a[name] or default) or error("number missing: " .. name) end

local K = 0.5522847498                      -- a quarter circle as a curve
local function ellipse(s, x, y, rx, ry)
    s[#s + 1] = { "move_to", x + rx, y }
    s[#s + 1] = { "curve_to", x + rx, y + K * ry, x + K * rx, y + ry, x, y + ry }
    s[#s + 1] = { "curve_to", x - K * rx, y + ry, x - rx, y + K * ry, x - rx, y }
    s[#s + 1] = { "curve_to", x - rx, y - K * ry, x - K * rx, y - ry, x, y - ry }
    s[#s + 1] = { "curve_to", x + K * rx, y - ry, x + rx, y - K * ry, x + rx, y }
    s[#s + 1] = { "close_path" }
end
local function arc(s, x1, y1, r, large, sweep, x2, y2)          -- part of a circle, as short lines: small enough not to be seen
    local dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    local half = math.sqrt(dx * dx + dy * dy)
    if half == 0 then return end
    r = math.max(r, half)
    local far = math.sqrt(math.max(0, r * r - half * half)) / half * (large ~= sweep and 1 or -1)
    local cx, cy = (x1 + x2) / 2 + far * dy, (y1 + y2) / 2 - far * dx
    local from, to = math.atan2(y1 - cy, x1 - cx), math.atan2(y2 - cy, x2 - cx)
    if sweep and to < from then to = to + 2 * math.pi elseif not sweep and to > from then to = to - 2 * math.pi end
    local steps = math.max(2, math.ceil(math.abs(to - from) / 0.12))
    for n = 1, steps do
        local a = from + (to - from) * n / steps
        s[#s + 1] = { "line_to", cx + r * math.cos(a), cy + r * math.sin(a) }
    end
end

local COUNT = { M = 2, L = 2, H = 1, V = 1, C = 6, A = 7, Z = 0 }
local function path(s, d)
    local x, y, x0, y0 = 0, 0, 0, 0
    for letter, rest in d:gmatch("(%a)([^%a]*)") do
        local big, near = letter:upper(), letter:upper() ~= letter
        local need = COUNT[big] or error("path step " .. letter .. " is not known")
        local v = {}
        for n in rest:gmatch("%-?%d*%.?%d+") do v[#v + 1] = tonumber(n) end
        if need == 0 then s[#s + 1] = { "close_path" }; x, y = x0, y0
        elseif #v == 0 or #v % need ~= 0 then error("path step " .. letter .. " has " .. #v .. " numbers") end
        for i = 1, #v, math.max(need, 1) do
            local ox, oy = near and x or 0, near and y or 0
            if big == "M" and i == 1 then x, y = v[i] + ox, v[i + 1] + oy; x0, y0 = x, y; s[#s + 1] = { "move_to", x, y }
            elseif big == "M" or big == "L" then x, y = v[i] + ox, v[i + 1] + oy; s[#s + 1] = { "line_to", x, y }
            elseif big == "H" then x = v[i] + ox; s[#s + 1] = { "line_to", x, y }
            elseif big == "V" then y = v[i] + oy; s[#s + 1] = { "line_to", x, y }
            elseif big == "C" then
                s[#s + 1] = { "curve_to", v[i] + ox, v[i + 1] + oy, v[i + 2] + ox, v[i + 3] + oy, v[i + 4] + ox, v[i + 5] + oy }
                x, y = v[i + 4] + ox, v[i + 5] + oy
            elseif big == "A" then
                local nx, ny = v[i + 5] + ox, v[i + 6] + oy
                arc(s, x, y, v[i], v[i + 3] ~= 0, v[i + 4] ~= 0, nx, ny); x, y = nx, ny
            end
        end
    end
end

function icons.parse(svg)
    local root = attributes(svg:match("<svg([^>]*)>") or error("not an SVG file"))
    local field = tonumber((root.viewBox or ""):match("^0 0 (%d+) "))
    if not field or field < 16 or field > 512 or root.viewBox ~= "0 0 " .. field .. " " .. field then error("the drawing must be square, such as 64 x 64") end
    local shapes, group = { field = field }, root
    for close, kind, text in svg:gsub("^.-<svg[^>]*>", ""):gmatch("<(/?)(%a+)([^>]*)>") do
        if kind == "g" then group = close == "" and attributes(text, root) or root; goto next end
        if close ~= "" then goto next end
        local a, s = attributes(text, group), {}
        s.fill, s.stroke, s.width = role(a.fill), role(a.stroke), number(a, "stroke-width", 1)
        if kind == "path" then path(s, a.d or error("path without d"))
        elseif kind == "circle" then ellipse(s, number(a, "cx"), number(a, "cy"), number(a, "r"), number(a, "r"))
        elseif kind == "ellipse" then ellipse(s, number(a, "cx"), number(a, "cy"), number(a, "rx"), number(a, "ry"))
        elseif kind == "rect" then
            local x, y, w, h, r = number(a, "x"), number(a, "y"), number(a, "width"), number(a, "height"), number(a, "rx", 0)
            path(s, string.format("M%g %gh%ga%g %g 0 0 1 %g %gv%ga%g %g 0 0 1 %g %gh%ga%g %g 0 0 1 %g %gv%ga%g %g 0 0 1 %g %gz",
                x + r, y, w - 2 * r, r, r, r, r, h - 2 * r, r, r, -r, r, 2 * r - w, r, r, -r, -r, 2 * r - h, r, r, r, -r))
        else error("<" .. kind .. "> is not known") end
        shapes[#shapes + 1] = s
        ::next::
    end
    if #shapes == 0 then error("the drawing is empty") end
    return shapes
end
function icons.load(file)                   -- shapes, or nil and what is wrong
    local f = io.open(file)
    if not f then return nil, "picture not found: " .. file end
    local text = f:read(20000) or ""; f:close()
    local ok, shapes = pcall(icons.parse, text)
    if ok then return shapes end
    return nil, "picture " .. file .. ": " .. tostring(shapes):gsub("^.-:%d+: ", "")
end
return icons
