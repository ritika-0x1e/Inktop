-- Gets one page or picture from the internet, for the browser and "Save from link". A program of its own, without rights.
-- Usage: luajit fetch.lua <address> <result> page|picture|json        kindle.fetch() runs it
-- Writes the content to <result>.new and three lines to <result>.info.new: the last address, the kind of content, a problem in words.
-- Only http and https; certificates are always checked; no address on the Kindle itself or in a local network, also not after a redirect:
-- we look the name up ourselves, check every number, and then let curl connect to exactly the number that was checked.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ffi = require("ffi")
ffi.cdef[[
struct inktop_addr { int flags, family, kind, protocol; unsigned int length; void *address; char *name; struct inktop_addr *next; };
int getaddrinfo(const char *, const char *, const struct inktop_addr *, struct inktop_addr **);
const char *inet_ntop(int, const void *, char *, unsigned int);
int fork(void); int waitpid(int, int *, int); int execvp(const char *, char *const *); int dup2(int, int); int open(const char *, int); void _exit(int);
int ftruncate(int, long); long lseek(int, long, int); int fileno(void *); unsigned int alarm(unsigned int);
]]
local C = ffi.C
local url = require("url")
local address, result, kind = arg[1], arg[2], arg[3]
local MOST = kind == "picture" and 10 * 1048576 or kind == "json" and 1048576 or 2 * 1048576
local SECONDS, REDIRECTS = 20, 5
local TEST = os.getenv("INKTOP_TEST_NET")               -- tests only, "name=127.0.0.1:port": the one local server that is allowed

local out, info = assert(io.open(result .. ".new", "w+b")), assert(io.open(result .. ".info.new", "w"))
require("sandbox").enter(200, 30, 11)
C.alarm(SECONDS + 5)                        -- whatever happens, it ends
local function finish(last, content, problem)
    if problem then C.ftruncate(C.fileno(out), 0) end         -- nothing of a refused answer stays
    info:write((last or ""):gsub("[%c]", ""), "\n", (content or ""):gsub("[%c]", ""), "\n", problem or "", "\n"); info:close()
    os.exit(problem and 1 or 0)
end

local function local_number(family, b)      -- b: the bytes of an IP number. Everything that is not on the open internet
    if family == 2 then
        local a, c = b[0], b[1]
        return a == 0 or a == 10 or a == 127 or a >= 224 or a == 169 and c == 254 or a == 172 and c >= 16 and c <= 31 or a == 192 and c == 168
            or a == 100 and c >= 64 and c <= 127 or a == 192 and c == 0 and (b[2] == 0 or b[2] == 2) or a == 198 and (c == 18 or c == 19)
            or a == 198 and c == 51 and b[2] == 100 or a == 203 and c == 0 and b[2] == 113
    end
    return b[0] < 0x20 or b[0] >= 0x40 or b[0] == 0x20 and (b[1] == 0x01 and b[2] < 2 or b[1] == 0x02)       -- only 2000::/3, without tunnels into IPv4
end
local function numbers_of(host)             -- the numbers of a name, as text; nil and why not
    local want, list = ffi.new("struct inktop_addr"), ffi.new("struct inktop_addr *[1]")
    want.kind = 1
    if C.getaddrinfo(host, nil, want, list) ~= 0 then return nil, "The address " .. host .. " was not found." end
    local good, at, buffer = {}, list[0], ffi.new("char[64]")
    while at ~= nil do
        if at.family == 2 or at.family == 10 then
            local bytes = ffi.cast("unsigned char *", at.address) + (at.family == 2 and 4 or 8)
            if local_number(at.family, bytes) then return nil, "This address is on the Kindle or in the local network. The browser does not open those." end
            good[#good + 1] = { family = at.family, text = ffi.string(C.inet_ntop(at.family, bytes, buffer, 64)) }
        end
        at = at.next
    end
    table.sort(good, function(a, b) return a.family < b.family end)        -- the ordinary numbers first
    if not good[1] then return nil, "The address " .. host .. " was not found." end
    return good
end

local function run_curl(argv)               -- never through a shell. The headers go to our memory, the content to the result file
    local c = ffi.new("char *[?]", #argv + 1)
    for i, a in ipairs(argv) do c[i - 1] = ffi.cast("char *", a) end
    c[#argv] = nil
    local pid = C.fork()
    if pid == 0 then
        C.dup2(C.open("/dev/null", 0), 0); C.dup2(C.fileno(out), 1); C.dup2(C.open("/dev/null", 1), 2)
        C.execvp("curl", c); C._exit(127)
    end
    local status = ffi.new("int[1]")
    C.waitpid(pid, status, 0)
    return status[0] % 128 == 0 and math.floor(status[0] / 256) or 128 + status[0] % 128
end
local PROBLEMS = { [6] = "The address was not found.", [7] = "The site did not answer.", [28] = "The site took too long.", [63] = "It is too large.", [153] = "It is too large.",
    [35] = "No secure connection could be made.", [51] = "The site's certificate is not right, so it was not opened.", [60] = "The site's certificate is not right, so it was not opened.",
    [77] = "The Kindle's certificates cannot be read.", [127] = "This Kindle has no curl." }

local until_then = os.time() + SECONDS
local at = url.parse(address)
if not at then finish(address, "", "This is not an address the browser can open.") end
for hop = 0, REDIRECTS do
    if at.scheme ~= "http" and at.scheme ~= "https" then finish(url.text(at), "", "The browser opens only http and https.") end
    if at.port ~= 80 and at.port ~= 443 then finish(url.text(at), "", "The browser opens only the usual ports, 80 and 443.") end
    local connect
    local name, number, port = (TEST or ""):match("^([^=]+)=([%d.]+):(%d+)$")
    if name and (at.host == name or at.host == "www." .. name) then connect = number
    else
        local numbers, why = numbers_of(at.host)
        if not numbers then finish(url.text(at), "", why) end
        connect = numbers[1].text
    end
    local left = until_then - os.time()
    if left < 1 then finish(url.text(at), "", PROBLEMS[28]) end
    C.lseek(C.fileno(out), 0, 0); C.ftruncate(C.fileno(out), 0)
    local host = at.host
    local way, to = "--resolve", host .. ":" .. at.port .. ":" .. (connect:find(":") and "[" .. connect .. "]" or connect)
    if name and connect == number then way, to = "--connect-to", host .. ":" .. at.port .. ":" .. number .. ":" .. port end          -- tests only
    local code = run_curl({ "curl", "-q", "-s", "--globoff", "--noproxy", "*", "--proto", "=http,https", "--max-time", tostring(left), "--max-filesize", tostring(MOST),
        way, to, "-A", "Mozilla/5.0 (compatible; Inktop)",
        "-H", "Accept: " .. (kind == "picture" and "image/jpeg,image/png,image/gif" or kind == "json" and "application/json" or "text/html,text/plain;q=0.9,image/jpeg,image/png"), "-i", "--url", url.text(at, true) })
    C.lseek(C.fileno(out), 0, 0)
    local all = out:read(MOST + 100000) or ""
    if #all > MOST + 65536 then code = 63 end
    if code ~= 0 then finish(url.text(at), "", PROBLEMS[code] or "It could not be loaded (curl " .. code .. ").") end
    local head, body = "", all
    repeat                                  -- also skips "100 Continue"
        local h, rest = body:match("^(HTTP/%d.-\r?\n)\r?\n(.*)$")
        if not h then break end
        head, body = h, rest
    until not head:find("^HTTP/%S+ 1%d%d")
    local status = tonumber(head:match("^HTTP/%S+ (%d+)")) or 0
    local function header(wanted)
        for n, v in head:gmatch("([%w-]+):[ \t]*([^\r\n]*)") do if n:lower() == wanted then return v end end
    end
    if status >= 301 and status <= 308 and status ~= 304 and header("location") then
        at = url.join(at, header("location"))
        if not at then finish(address, "", "The site sent the browser to an address it cannot open.") end
        if hop == REDIRECTS then finish(url.text(at), "", "The site sent the browser around too many times.") end
    else
        if #body > MOST then finish(url.text(at), "", PROBLEMS[63]) end
        if status == 429 then finish(url.text(at), "", "The site says there were too many requests. Wait a minute, then try again.") end
        if kind ~= "page" and (status < 200 or status > 299) then finish(url.text(at), "", "The site answered with the error " .. status .. ".") end
        if #body == 0 then finish(url.text(at), "", status >= 400 and "The site answered with the error " .. status .. "." or "The page is empty.") end
        C.lseek(C.fileno(out), 0, 0); C.ftruncate(C.fileno(out), 0)
        out:seek("set", 0); out:write(body); out:close()
        finish(url.text(at), header("content-type") or "")
    end
end
