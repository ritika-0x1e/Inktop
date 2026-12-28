-- What Inktop's screens ask of the Kindle: settings, starting programs, who has the drive. No drawing here.
-- Tests put stand-ins in INKTOP_ROOT (system files), INKTOP_HOME and INKTOP_US.
local ffi = require("ffi")
ffi.cdef[[
int g_spawn_async(const char *, char **, char **, int, void *, void *, int *, void **);
unsigned int g_child_watch_add(int, void (*)(int, int, void *), void *);
int kill(int, int);
int waitpid(int, int *, int);
int getpid(void);
int g_spawn_async_with_pipes(const char *, char **, char **, int, void *, void *, int *, int *, int *, int *, void **);
struct inktop_poll { int fd; short wanted, got; };
int poll(struct inktop_poll *, unsigned long, int);
long read(int, void *, size_t);
int close(int);
typedef struct { long sec, nsec; } inktop_time;
int clock_gettime(int, void *);
]]
local glib = ffi.load("libglib-2.0.so.0")
local kindle = {}
kindle.here = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "."            -- the running copy in /tmp
kindle.root = os.getenv("INKTOP_ROOT") or ""
kindle.us = os.getenv("INKTOP_US") or "/mnt/us"
kindle.home = os.getenv("INKTOP_HOME") or "/mnt/us/inktop"
kindle.tmp = os.getenv("INKTOP_TMP") or "/tmp"
kindle.koreader = os.getenv("INKTOP_KOREADER") or "/mnt/us/koreader"

function kindle.read(path, most)
    local f = io.open(path, "rb")
    if not f then return nil end
    local text = f:read(most or "*a"); f:close()
    return text or ""
end
function kindle.exists(path) local f = io.open(path, "rb"); if f then f:close() end; return f ~= nil end
function kindle.write(path, text)           -- whole or not at all
    local f = io.open(path .. ".new", "wb")
    if not f then return false end
    local good = f:write(text) and f:flush()
    good = f:close() and good
    return good and os.rename(path .. ".new", path) and true or false
end
function kindle.quote(text) return "'" .. text:gsub("'", "'\\''") .. "'" end

-- argv is a list, never one string, so no name can turn into a command. done(code, signal) runs when it has ended.
-- Everything runs in a group of its own: it does not end with the page, and kindle.stop ends all of it.
local ended, watcher = {}, nil
local helpers = {}                          -- our own small programs that make a file for this page
function kindle.start(argv, done, folder)
    local list = { "setsid" }
    for _, a in ipairs(argv) do list[#list + 1] = tostring(a) end
    local c = ffi.new("char *[?]", #list + 1)
    for i, a in ipairs(list) do c[i - 1] = ffi.cast("char *", a) end
    c[#list] = nil
    local pid = ffi.new("int[1]")
    if glib.g_spawn_async(folder or "/", c, nil, 2 + 4 + 8 + (argv[1] == kindle.here .. "/luajit" and 0 or 16), nil, nil, pid, nil) == 0 then return nil end
    -- 2: we hear of its end; 4: search PATH; 8 and 16: no output and no errors. The errors of our own small programs go to our log.
    watcher = watcher or ffi.cast("void (*)(int, int, void *)", function(p, status)
        local fn = ended[p]; ended[p], helpers[p] = nil, nil
        local signal = status % 128
        if fn then
            local ok, err = xpcall(fn, debug.traceback, signal == 0 and math.floor(status / 256) % 256 or 128 + signal)
            if not ok then io.stderr:write(tostring(err), "\n"); os.exit(1) end
        end
    end)
    ended[pid[0]] = done or function() end
    for n = 3, #argv do if argv[1] == kindle.here .. "/luajit" and tostring(argv[n]):sub(1, #kindle.here + 1) == kindle.here .. "/" then helpers[pid[0]] = true end end
    glib.g_child_watch_add(pid[0], watcher, nil)
    return pid[0]
end
-- The same for what writes on the drive: copy, move, delete, zip, save. The Home button is away until it is done, see ui.work.
function kindle.work(done) return done, function() end end               -- a program without a page. kindle.events puts ui.work here
function kindle.change(argv, done, folder)
    local over, not_started = kindle.work(done)
    local pid = kindle.start(argv, over, folder)
    if not pid then not_started() end
    return pid
end
-- When a page ends, however it ends: what still makes a file for it is stopped, and what it made in its folder in /tmp goes. The copy of the program itself stays, for the next time.
-- A newer copy of the same page waits until this one has gone, see only_one in ui.lua, so nothing of that one is taken.
function kindle.tidy()
    for pid in pairs(helpers) do ffi.C.kill(-pid, 9); ffi.C.kill(pid, 9) end
    for pid in pairs(helpers) do ffi.C.waitpid(pid, nil, 0) end
    os.execute("cd " .. kindle.quote(kindle.here) .. ' && for f in *; do case "$f" in run.*) rm -f "$f" ;; *.lua | *.sh | *.conf | luajit | luajit.new) ;; *) [ ! -f "$f" ] || rm -f "$f" ;; esac; done')
end
-- A picture file as a grey one for ui.lua. done(code): 0, or why not, see lib/picture.lua.
function kindle.picture(input, output, width, height, mode, done)
    return kindle.start({ kindle.here .. "/luajit", kindle.here .. "/picture.lua", input, output, width, height, mode }, function(code)
        if code == 0 and not os.rename(output .. ".new", output) then code = 1 end
        if code ~= 0 then os.remove(output .. ".new") end
        done(code)
    end)
end
-- Something from the internet, by the rules in lib/fetch.lua. kind: page, picture or json. done(problem or nil, last address, kind of content).
function kindle.fetch(address, output, kind, done)
    return kindle.start({ kindle.here .. "/luajit", kindle.here .. "/fetch.lua", address, output, kind }, function(code)
        local last, content, problem = (kindle.read(output .. ".info.new") or ""):match("^([^\n]*)\n([^\n]*)\n([^\n]*)")
        os.remove(output .. ".info.new")
        if code == 0 and problem == "" and os.rename(output .. ".new", output) then return done(nil, last, content) end
        os.remove(output .. ".new")
        done(problem and problem ~= "" and problem or code == 142 and "The site took too long." or "It could not be loaded.", last)
    end)
end
-- A search on a site that answers with JSON. what: see lib/read-json.lua. done(problem or nil, lines), each line a list of its values.
-- started(pid) gets the program that runs now, for kindle.stop.
function kindle.search(address, file, what, started, done, site)
    started(kindle.fetch(address, file, "json", function(problem)
        if problem then return done(problem) end
        started(kindle.start({ kindle.here .. "/luajit", kindle.here .. "/read-json.lua", file, file .. ".lines", what, site or "" }, function(code)
            local lines = {}
            for line in (code == 0 and kindle.read(file .. ".lines.new", 1000000) or ""):gmatch("[^\n]+") do
                local values = {}
                for v in (line .. "\t"):gmatch("([^\t]*)\t") do values[#values + 1] = v end
                lines[#lines + 1] = values
            end
            os.remove(file .. ".lines.new"); os.remove(file)
            done(code ~= 0 and "The answer was not understood." or nil, lines)
        end))
    end))
end
function kindle.stop(pid) if pid and pid > 1 then ffi.C.kill(-pid, 9) end end
-- The page waits for these, so each has a time limit and is ended after it. Without one, a question that the Kindle did not answer held up the
-- whole page for 25 seconds, the time its messages wait for an answer. Returns what was said, and false after the limit.
local moment = ffi.new("inktop_time")
local function now() ffi.C.clock_gettime(7, moment); return tonumber(moment.sec) + tonumber(moment.nsec) / 1e9 end
function kindle.run(argv, ms)
    local list = { "setsid" }
    for _, a in ipairs(argv) do list[#list + 1] = a end
    local c = ffi.new("char *[?]", #list + 1)
    for i, a in ipairs(list) do c[i - 1] = ffi.cast("char *", a) end
    c[#list] = nil
    local pid, out = ffi.new("int[1]"), ffi.new("int[1]")
    if glib.g_spawn_async_with_pipes("/", c, nil, 4 + 16, nil, nil, pid, nil, out, nil, nil) == 0 then return "", true end
    local started = now()
    local ends, parts, good = started + ms / 1000, {}, true
    local p, buffer = ffi.new("struct inktop_poll", { out[0], 1, 0 }), ffi.new("char[4096]")
    while true do
        local left = math.ceil((ends - now()) * 1000)
        if left <= 0 then good = false; ffi.C.kill(-pid[0], 9); ffi.C.kill(pid[0], 9); break end
        if ffi.C.poll(p, 1, left) > 0 then
            local n = tonumber(ffi.C.read(out[0], buffer, 4096))
            if n <= 0 then break end
            parts[#parts + 1] = ffi.string(buffer, n)
        end
    end
    ffi.C.close(out[0])
    if now() - started > 0.7 and kindle.slow then kindle.slow(table.concat(argv, " "):sub(1, 80), now() - started) end
    return table.concat(parts), good
end
function kindle.output(command, ms) return (kindle.run({ "sh", "-c", command }, ms or 5000)) end
local silent = {}                           -- service -> until when it is not asked again, because it did not answer
function kindle.prop(service, name)
    if silent[service] and now() < silent[service] then return "" end
    local text, good = kindle.run({ "lipc-get-prop", "com.lab126." .. service, name }, 1500)
    silent[service] = not good and now() + 20 or nil
    return text:match("^%s*(.-)%s*$")
end
function kindle.dark(before)                -- dark mode. before: what counts when there is no answer
    local mode = kindle.prop("winmgr", "epdcMode")
    if mode == "" then return before or false end
    return mode ~= "Y8"
end

function kindle.drive_taken()               -- does a computer have the drive? /mnt/us itself stays listed, so it says nothing
    return not (kindle.read(kindle.root .. "/proc/mounts") or ""):find(" /mnt/base-us ", 1, true)
end

-- Is the lock screen on, or is the Kindle about to sleep? Asked of the Kindle itself, because its events can arrive late. This starts a small
-- program, so only ask before coming to the front. An answer that is not known counts as no; then only the events tell.
function kindle.locked()
    local state = kindle.prop("powerd", "state")
    return state:find("creenSaver") ~= nil or state:find("uspend") ~= nil
end

-- KOReader and Verso draw straight to the screen. Their start scripts pause the window manager for exactly that time: state T.
local manager
function kindle.reader_runs()
    local stat = manager and kindle.read("/proc/" .. manager .. "/stat")
    if not stat then
        manager = kindle.output("pidof awesome"):match("%d+")
        stat = manager and kindle.read("/proc/" .. manager .. "/stat")
    end
    return (stat or ""):match("^%d+ %b() (%a)") == "T"
end

-- settings.conf: name=value lines, kept by updates. Lines we do not know stay as they are.
function kindle.settings()
    local s = {}
    for line in ((kindle.read(kindle.home .. "/settings.conf", 20000) or "") .. "\n"):gmatch("([^\n]*)\n") do
        local name, value = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if name then s[name] = value end
    end
    return s
end
function kindle.save(values)                -- name = value, or name = false to take the line out. All of them at once, or none
    if kindle.drive_taken() then return false end
    local lines, new, done = {}, {}, {}
    for line in (kindle.read(kindle.home .. "/settings.conf") or ""):gmatch("[^\n]+") do
        local name = line:match("^%s*([%w_]+)%s*=")
        local value = values[name or ""]
        if value == nil then lines[#lines + 1] = line
        elseif value and not done[name] then lines[#lines + 1] = name .. "=" .. value:gsub("[%c]", " ") end
        done[name or ""] = true
    end
    for name, value in pairs(values) do if value and not done[name] then new[#new + 1] = name .. "=" .. value:gsub("[%c]", " ") end end
    table.sort(new)
    for _, line in ipairs(new) do lines[#lines + 1] = line end
    return kindle.write(kindle.home .. "/settings.conf", table.concat(lines, "\n") .. "\n")
end
function kindle.set(name, value) return kindle.save({ [name] = value }) end
-- What was copied last in Inktop, for the keyboard's Paste. In /tmp, so a restart forgets it.
function kindle.copied(text) return kindle.write(kindle.tmp .. "/inktop-copied", text) end
function kindle.pasted() local t = kindle.read(kindle.tmp .. "/inktop-copied", 2000); return t and t ~= "" and t or nil end

-- For screens started by app.sh, which passes on what the Kindle tells: drive(taken) and dark(). See ui.listen.
function kindle.events(ui, on)
    kindle.work, ui.ending = ui.work, kindle.tidy
    ui.listen(0, function(line)
        local mode = line:match("driveModeStateChanged%D*(%d)")
        if mode and on.drive then on.drive(mode ~= "0") end
        if line:find("nightModeStateChanged", 1, true) and on.dark then on.dark() end
    end)
end
function kindle.tell_home(word)             -- a line for the home. False if it does not run. Opened for reading too, so it never waits
    local f = io.open(kindle.tmp .. "/inktop-home/events", "r+")
    if f then f:write(word, "\n"); f:close() end
    return f ~= nil
end
return kindle
