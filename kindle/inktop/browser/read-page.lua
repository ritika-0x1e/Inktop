-- Reads a web page (HTML) and writes only what the browser shows: text, links and pictures. A program of its own, without rights,
-- because the page comes from a stranger. Usage: luajit read-page.lua <page> <result> <address of the page> <kind of content>
-- The result is one part on each line, "kind<TAB>values", made by us alone; line breaks and tabs from the page are gone:
--   title  <text>
--   p|h|li|pre|quote            a new block starts
--   t      <text>               words in the block
--   a      <number> <text>      words that are a link
--   link   <number> <address>
--   img    <address> <words that describe it>
--   script                      the page has programs we do not run
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ffi, url = require("ffi"), require("url")
local glib = ffi.load("libglib-2.0.so.0")
ffi.cdef[[ char *g_convert(const char *, long, const char *, const char *, unsigned long *, unsigned long *, void **); void g_free(void *); ]]
local input, out = assert(io.open(arg[1], "rb")), assert(io.open(arg[2] .. ".new", "wb"))
require("sandbox").enter(200, 15)
local html = input:read(2 * 1048576 + 1) or ""; input:close()
local base = url.parse(arg[3]) or os.exit(1)
local content = (arg[4] or ""):lower()
local MOST_PARTS, MOST_LINKS, MOST_PICTURES = 40000, 3000, 200

-- Letters: to UTF-8
local set = content:match("charset=[\"']?([%w_-]+)") or html:sub(1, 4096):lower():match("<meta[^>]-charset=[\"']?%s*([%w_-]+)") or "utf-8"
if html:sub(1, 3) == "\239\187\191" then html = html:sub(4); set = "utf-8" end
if set == "iso-8859-1" or set == "latin1" or set == "us-ascii" then set = "windows-1252" end           -- as every browser does
if set == "windows-1252" then
    local HIGH = { 8364, 32, 8218, 402, 8222, 8230, 8224, 8225, 710, 8240, 352, 8249, 338, 32, 381, 32, 32, 8216, 8217, 8220, 8221, 8226, 8211, 8212, 732, 8482, 353, 8250, 339, 32, 382, 376 }
    html = html:gsub("[\128-\255]", function(c)
        local n = c:byte(); if n < 160 then n = HIGH[n - 127] end
        return n < 0x800 and string.char(192 + math.floor(n / 64), 128 + n % 64) or string.char(224 + math.floor(n / 4096), 128 + math.floor(n / 64) % 64, 128 + n % 64)
    end)
elseif set ~= "utf-8" and set ~= "utf8" then
    local size = ffi.new("unsigned long[1]")
    local text = glib.g_convert(html, #html, "UTF-8//TRANSLIT", set, nil, size, nil)
    if text ~= nil then html = ffi.string(text, tonumber(size[0])); glib.g_free(text) end
end

local function utf8(n)
    if n < 32 and n ~= 10 or n > 0x10FFFF or n >= 0xD800 and n <= 0xDFFF or n >= 127 and n < 160 then return " " end
    if n < 0x80 then return string.char(n) end
    if n < 0x800 then return string.char(192 + math.floor(n / 64), 128 + n % 64) end
    if n < 0x10000 then return string.char(224 + math.floor(n / 4096), 128 + math.floor(n / 64) % 64, 128 + n % 64) end
    return string.char(240 + math.floor(n / 262144), 128 + math.floor(n / 4096) % 64, 128 + math.floor(n / 64) % 64, 128 + n % 64)
end
local NAMES = { amp = "&", lt = "<", gt = ">", quot = '"', apos = "'", nbsp = " ", shy = "", copy = utf8(169), reg = utf8(174), deg = utf8(176), middot = utf8(183), laquo = utf8(171),
    raquo = utf8(187), ndash = utf8(8211), mdash = utf8(8212), lsquo = utf8(8216), rsquo = utf8(8217), sbquo = utf8(8218), ldquo = utf8(8220), rdquo = utf8(8221), bdquo = utf8(8222),
    bull = utf8(8226), hellip = utf8(8230), euro = utf8(8364), trade = utf8(8482), times = utf8(215), frac12 = utf8(189), larr = utf8(8592), rarr = utf8(8594), uarr = utf8(8593), darr = utf8(8595),
    lsaquo = utf8(8249), rsaquo = utf8(8250), minus = utf8(8722), pound = utf8(163), sect = utf8(167), para = utf8(182), szlig = utf8(223), thinsp = " ", ensp = " ", emsp = " ", zwnj = "", zwj = "",
    auml = utf8(228), ouml = utf8(246), uuml = utf8(252), Auml = utf8(196), Ouml = utf8(214), Uuml = utf8(220), eacute = utf8(233), egrave = utf8(232), ecirc = utf8(234), agrave = utf8(224),
    aacute = utf8(225), acirc = utf8(226), ccedil = utf8(231), ntilde = utf8(241), oacute = utf8(243), ocirc = utf8(244), iacute = utf8(237), uacute = utf8(250), aring = utf8(229), oslash = utf8(248), aelig = utf8(230) }
local function entities(s)
    return (s:gsub("&(#?[%w]+);?", function(name)
        local n = name:match("^#(%d+)$"); if n then return utf8(tonumber(n)) end
        n = name:match("^#[xX](%x+)$"); if n then return #n < 8 and utf8(tonumber(n, 16)) or " " end
        return NAMES[name]
    end))
end
local function flat(s) return (s:gsub("[%c\127]+", " "):gsub("\226\128[\168-\174]", " "):gsub("\226\129[\166-\169]", "")) end       -- no line breaks, and no signs that turn text around

local parts = 0
local function put(...)
    parts = parts + 1
    if parts > MOST_PARTS then out:write("t\t...\n"); out:close(); os.exit(0) end
    out:write(table.concat({ ... }, "\t"), "\n")
end

if content:find("^text/plain") then
    for line in (html .. "\n"):gmatch("([^\n]*)\n") do if line:find("%S") then put("p"); put("t", flat(line)) end end
    out:close(); os.exit(0)
end
local start = html:sub(1, 1000):lower()
if html:sub(1, 2000):find("%z") or not (content:find("html") or content:find("xml") or content == "" and start:find("<")) then out:close(); os.exit(4) end       -- 4: not a page

local SKIP = { script = true, style = true, noscript = true, template = true, svg = true, head = false, select = true, textarea = true, iframe = true, object = true, video = true, audio = true, canvas = true, math = true, button = false }
local BLOCK = { p = "p", div = "p", section = "p", article = "p", header = "p", footer = "p", main = "p", nav = "p", aside = "p", table = "p", tr = "p", ul = "p", ol = "p", dl = "p", dt = "p", dd = "p", form = "p",
    figure = "p", figcaption = "p", address = "p", br = "p", hr = "p", h1 = "h", h2 = "h", h3 = "h", h4 = "h", h5 = "h", h6 = "h", li = "li", pre = "pre", blockquote = "quote", body = "p", option = "p", td = "", th = "" }
local links, pictures, scripts = 0, 0, 0
local block, wanted = nil, "p"               -- a block is only written when words come
local link, pre = nil, 0
local space = false
local function open_block() if wanted then put(wanted); block, wanted, space = wanted, nil, false end end
local function words(s)
    if s == "" then return end
    s = entities(s)
    if pre > 0 then
        local first = true
        for line in (s .. "\n"):gmatch("([^\n]*)\n") do
            if not first then wanted = "pre" end
            first = false
            if line:find("%S") then open_block(); put(link and "a\t" .. link or "t", flat(line:gsub("\t", "    "))) end
        end
        return
    end
    s = flat(s):gsub("%s+", " ")
    if s == " " or s == "" then space = space or s == " "; return end
    open_block()
    if space and s:sub(1, 1) ~= " " then s = " " .. s end
    space = s:sub(-1) == " "
    if space then s = s:sub(1, -2) end
    put(link and "a\t" .. link or "t", s)
end
local function attribute(text, name)
    for n, _, v in text:gmatch("([%w:_-]+)%s*=%s*([\"'])(.-)%2") do if n:lower() == name then return entities(v) end end
    for n, v in text:gmatch("([%w:_-]+)%s*=%s*([^%s\"'>]+)") do if n:lower() == name then return entities(v) end end
    return nil
end

local at, size = 1, #html
local lower = html:lower()
while at <= size do
    local tag = html:find("<", at, true)
    if not tag then words(html:sub(at)); break end
    if tag > at then words(html:sub(at, tag - 1)) end
    if html:sub(tag, tag + 3) == "<!--" then
        local _, e = html:find("-->", tag + 4, true); at = (e or size) + 1
    elseif not html:find("^</?%a", tag) then
        if html:find("^<[!?]", tag) then at = (html:find(">", tag, true) or size) + 1 else words("<"); at = tag + 1 end
    else
        -- the end of the tag; a > between quotes does not count
        local e, quote = tag + 1, nil
        local limit = math.min(size, tag + 20000)
        while e <= limit do
            local c = html:byte(e)
            if quote then if c == quote then quote = nil end
            elseif (c == 34 or c == 39) and html:sub(math.max(tag, e - 3), e - 1):find("=%s*$") then quote = c
            elseif c == 62 then break end
            e = e + 1
        end
        if e > limit then e = html:find(">", tag, true) or size end
        local text = html:sub(tag + 1, e - 1)
        local close, name = text:match("^(/?)(%a[%w]*)")
        name = (name or ""):lower(); close = close == "/"          -- no name: the page ends in the middle of a tag
        at = e + 1
        if name == "title" and not close then
            local stop = lower:find("</title", at, true) or size + 1
            if not block then put("title", (flat(entities(html:sub(at, stop - 1))):gsub("%s+", " "):gsub("^ ", ""):sub(1, 300))) end
            at = stop
        elseif SKIP[name] and not close then
            if name == "script" then scripts = scripts + 1 end
            local stop = lower:find("</" .. name, at, true)
            at = stop and (html:find(">", stop, true) or size) + 1 or (text:sub(-1) == "/" and at or size + 1)
        elseif name == "a" then
            link = nil
            local href = not close and links < MOST_LINKS and attribute(text, "href")
            local to = href and not href:find("^%s*#") and url.join(base, href)
            if to then links = links + 1; link = links; put("link", links, url.text(to)) end
        elseif name == "img" and pictures < MOST_PICTURES then
            local w, h = tonumber(attribute(text, "width")), tonumber(attribute(text, "height"))
            local src = attribute(text, "src")
            if not src or src:find("^data:") then src = attribute(text, "data-src") end          -- pictures that a program would load later
            local to = src and not src:find("^data:") and url.join(base, src)
            local alt = flat(attribute(text, "alt") or ""):sub(1, 200)
            if to and not (w and w < 40 or h and h < 40) and not to.path:lower():find("%.svg$") then
                pictures = pictures + 1; put("img", url.text(to), alt); wanted = "p"; if link then put("piclink", link) end
            elseif alt ~= "" and link then words(alt) end
        elseif BLOCK[name] then
            if name == "td" or name == "th" then space = true
            else
                if name == "pre" then pre = math.max(0, pre + (close and -1 or 1)) end
                wanted = close and "p" or BLOCK[name]
            end
        end
    end
end
if scripts > 0 then put("script") end
out:close()
os.exit(0)
