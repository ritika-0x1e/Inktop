-- Does the SSH server answer inside the Kindle? Asked by connect.sh before the firewall opens. Exit code 0: yes.
-- Usage: luajit answers.lua <address> <port>
-- It waits for the server's greeting and the first packet after it. It does not log in, so it needs no key.
local ffi = require("ffi")
ffi.cdef[[
struct in_address { unsigned short family, port; unsigned int address; char zero[8]; };
struct time_value { long sec, usec; };
int socket(int, int, int);
int setsockopt(int, int, int, const void *, unsigned int);
int connect(int, const struct in_address *, unsigned int);
long recv(int, void *, size_t, int);
unsigned int inet_addr(const char *);
unsigned short htons(unsigned short);
]]
local C = ffi.C
local s, to = C.socket(2, 1, 0), ffi.new("struct in_address")
to.family, to.port, to.address = 2, C.htons(tonumber(arg[2])), C.inet_addr(arg[1])
local limit = ffi.new("struct time_value", 5, 0)
C.setsockopt(s, 1, 20, limit, ffi.sizeof(limit)); C.setsockopt(s, 1, 21, limit, ffi.sizeof(limit))      -- 5 seconds of silence mean no
if C.connect(s, to, ffi.sizeof(to)) ~= 0 then os.exit(1) end
local heard, buffer, stop = "", ffi.new("char[4096]"), os.time() + 10
while #heard < 16384 and os.time() < stop do
    local n = tonumber(C.recv(s, buffer, 4096, 0))
    if n <= 0 then os.exit(1) end
    heard = heard .. ffi.string(buffer, n)
    -- After the greeting: 4 bytes of length, 1 of padding, and 20 for "these are the ways I can talk"
    local rest = heard:match("^SSH%-2%.0%-[^\n]*\n(.*)$")
    if rest and #rest >= 6 then os.exit(rest:byte(6) == 20 and 0 or 1) end
end
os.exit(1)
