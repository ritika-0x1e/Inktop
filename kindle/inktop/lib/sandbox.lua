-- For programs that read something from a stranger: gives up all rights and limits memory and time. Inktop itself runs as root.
local ffi = require("ffi")
ffi.cdef[[
struct inktop_limit { unsigned long now, most; };
int setrlimit(int, const struct inktop_limit *);
int setgroups(size_t, const unsigned int *);
int setgid(unsigned int); int setuid(unsigned int); unsigned int getuid(void);
int prctl(int, unsigned long, unsigned long, unsigned long, unsigned long);
]]
local NOBODY = 65534
local sandbox = { user = NOBODY }
function sandbox.enter(megabytes, seconds, largest_file)     -- largest_file: in MB, 64 if not given
    local function limit(kind, n) local l = ffi.new("struct inktop_limit", n, n); assert(ffi.C.setrlimit(kind, l) == 0, "no limit") end
    limit(9, megabytes * 1048576); limit(0, seconds); limit(1, (largest_file or 64) * 1048576); limit(4, 0)      -- memory, processor time, file size, no core file
    if ffi.C.getuid() == 0 then
        assert(ffi.C.setgroups(0, nil) == 0 and ffi.C.setgid(NOBODY) == 0 and ffi.C.setuid(NOBODY) == 0, "could not give up rights")
        assert(ffi.C.setuid(0) ~= 0, "still has rights")
    end
    ffi.C.prctl(38, 1, 0, 0, 0)             -- no way back through another program; missing on very old kernels, so not checked
end
return sandbox
