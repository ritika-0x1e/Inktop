-- Web addresses: taking them apart, putting them together, and joining a link to the page it is on.
local url = {}
local PORTS = { http = 80, https = 443 }
function url.encode(text) return (text:gsub("[^%w._~-]", function(c) return string.format("%%%02X", c:byte()) end)) end
function url.decode(text) return (text:gsub("+", " "):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local function tidy(path)                   -- "/a/../b" -> "/b"; signs that do not belong in an address are encoded
    local before, query = path:match("^([^?]*)(.*)$")
    local parts, last = {}, before:sub(-1) == "/" or before:find("/%.%.?$")
    for p in before:gmatch("[^/]+") do
        if p == ".." then parts[#parts] = nil elseif p ~= "." then parts[#parts + 1] = p end
    end
    local s = "/" .. table.concat(parts, "/") .. (last and #parts > 0 and "/" or "") .. query
    return (s:gsub("[^%w%-._~:/?%[%]@!$&'()*+,;=%%]", function(c) return string.format("%%%02X", c:byte()) end))
end
function url.parse(text)                    -- nil if it is not http(s) with a plain host name. No user names and passwords
    text = (text or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[\r\n\t]", "")
    if #text > 2000 then return nil end
    local scheme, rest = text:match("^(%a[%w+.-]*)://(.*)$")
    if not scheme or not PORTS[scheme:lower()] then return nil end
    scheme = scheme:lower()
    local where, path = rest:match("^([^/?#]*)([^#]*)")
    local host, port = where:match("^([%w.-]+):(%d+)$")
    if not host then host = where:match("^[%w.-]+$") end
    if not host or host:find("%.%.") or host:sub(1, 1) == "." or host:sub(1, 1) == "-" then return nil end
    port = tonumber(port) or PORTS[scheme]
    if port < 1 or port > 65535 then return nil end
    if path:sub(1, 1) ~= "/" then path = "/" .. path end
    return { scheme = scheme, host = host:lower(), port = port, path = tidy(path) }
end
function url.text(u, port)                  -- port: always with its number, for curl
    return u.scheme .. "://" .. u.host .. ((port or u.port ~= PORTS[u.scheme]) and ":" .. u.port or "") .. u.path
end
function url.join(base, link)               -- base: from parse. nil for mailto:, javascript: and the like
    link = link:gsub("^%s+", ""):gsub("%s+$", ""):gsub("#.*$", "")
    if link:find("^%a[%w+.-]*:") then return url.parse(link) end
    local site = base.scheme .. "://" .. base.host .. ":" .. base.port
    if link == "" then return url.parse(site .. base.path) end
    if link:sub(1, 2) == "//" then return url.parse(base.scheme .. ":" .. link) end
    if link:sub(1, 1) == "/" then return url.parse(site .. link) end
    local path = base.path:match("^[^?]*")
    if link:sub(1, 1) == "?" then return url.parse(site .. path .. link) end
    return url.parse(site .. path:match("^.*/") .. link)
end
return url
