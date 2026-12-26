-- Listens for new laptops that ask to be allowed. Started by connect.sh, only while Remote is on, on Remote's address only.
-- Usage: luajit ask.lua <address> <port> <the Kindle's public key> <path of connect.sh>
--
-- Both sides work out a 6-digit code from the laptop's key, the Kindle's key and a random number from each side. The laptop has to
-- commit to its key and number before it sees the Kindle's number. So somebody in between, who swaps a key, cannot search for one that
-- gives the same code, and has one chance in a million.
--   laptop: inktop 1 <sha256 of "commit number key name">       Kindle: <number> <Kindle's key>
--   laptop: <number> <key> <name>                               Kindle: wait, then once | always | denied | busy | bad
local ffi = require("ffi")
local address, port, kindle_key, backend = arg[1], tonumber(arg[2]), arg[3], arg[4]
local PAUSE = tonumber(os.getenv("INKTOP_ASK_PAUSE")) or 10         -- seconds of rest after a request that was not allowed

ffi.cdef[[
struct in_address { unsigned short family, port; unsigned int address; char zero[8]; };
struct time_value { long sec, usec; };
struct poll_one { int fd; short events, revents; };
int socket(int, int, int);
int setsockopt(int, int, int, const void *, unsigned int);
int bind(int, const struct in_address *, unsigned int);
int listen(int, int);
int accept(int, void *, void *);
long recv(int, void *, size_t, int);
long send(int, const void *, size_t, int);
int close(int);
int poll(struct poll_one *, unsigned long, int);
unsigned int inet_addr(const char *);
unsigned short htons(unsigned short);
unsigned int sleep(unsigned int);
]]
local C = ffi.C

local function hash(text)                   -- text holds only characters that were checked before, none of them special to the shell
    assert(not text:find("[^%w+/=._ -]"))
    local p = io.popen("printf %s '" .. text .. "' | sha256sum")
    local sum = p:read("*a"):match("^%x+"); p:close()
    assert(sum and #sum == 64)
    return sum
end
local function random()
    local f = assert(io.open("/dev/urandom", "rb")); local s = f:read(16); f:close()
    return (s:gsub(".", function(c) return string.format("%02x", c:byte()) end))
end

local listener = C.socket(2, 1, 0)
local on, a = ffi.new("int[1]", 1), ffi.new("struct in_address")
C.setsockopt(listener, 1, 2, on, 4)                                 -- the address may be used again at once
a.family, a.port, a.address = 2, C.htons(port), C.inet_addr(address)
if C.bind(listener, a, ffi.sizeof(a)) ~= 0 or C.listen(listener, 4) ~= 0 then error("cannot listen for new laptops") end

local function say(s, text) return C.send(s, text .. "\n", #text + 1, 0x4000) > 0 end        -- 0x4000: no signal if it has gone
local function hear(s)                      -- one line, short and soon, or nothing
    local byte, line, stop = ffi.new("char[1]"), {}, os.time() + 10
    while #line < 300 and os.time() < stop do
        if C.recv(s, byte, 1, 0) ~= 1 then return nil end
        local c = ffi.string(byte, 1)
        if c == "\n" then return table.concat(line) end
        line[#line + 1] = c
    end
end

local function serve(s)                     -- returns false when there should be a pause before the next one
    local commit = (hear(s) or ""):match("^inktop 1 (%x+)$")
    if not commit or #commit ~= 64 then say(s, "bad"); return true end
    local ours = random()
    say(s, ours .. " " .. kindle_key)
    local theirs, key, name = (hear(s) or ""):match("^(%x+) ([%w+/]+) ([%w._-]+)$")
    if not theirs or #theirs ~= 32 or #key ~= 68 or key:sub(1, 25) ~= "AAAAC3NzaC1lZDI1NTE5AAAAI" or #name > 32
        or hash("commit " .. theirs .. " " .. key .. " " .. name) ~= commit then say(s, "bad"); return true end
    local sum = hash("code " .. theirs .. " " .. ours .. " " .. key .. " " .. kindle_key .. " " .. name)
    local code = string.format("%06d", tonumber(sum:sub(1, 8), 16) % 1000000)
    say(s, "wait")
    print("a laptop asks: " .. name); io.flush()
    local p = io.popen("sh '" .. backend .. "' decide '" .. name .. "' '" .. key .. "' '" .. code .. "'")
    local answer = p:read("*l"); p:close()
    if answer ~= "once" and answer ~= "always" then answer = "denied" end
    print("answer for " .. name .. ": " .. answer); io.flush()
    say(s, answer)
    return answer ~= "denied"
end

local limit, waiting = ffi.new("struct time_value", 5, 0), ffi.new("struct poll_one[1]", { { listener, 1, 0 } })
print("listening for new laptops"); io.flush()
while true do
    local s = C.accept(listener, nil, nil)
    if s >= 0 then
        C.setsockopt(s, 1, 20, limit, ffi.sizeof(limit))            -- 5 seconds without a word is enough
        local good = serve(s)
        C.close(s)
        while C.poll(waiting, 1, 0) > 0 do                          -- who came meanwhile must not get a popup of its own at once
            local other = C.accept(listener, nil, nil)
            if other < 0 then break end
            say(other, "busy"); C.close(other)
        end
        if not good then C.sleep(PAUSE) end
    else C.sleep(1) end
end
