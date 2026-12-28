-- What Inktop may change on the drive, and the one function that does it: every move, copy, rename, delete, new folder and saved picture of Files,
-- Gallery and Browser goes through places.change, which asks again at that moment. docs/files.md, "Protected places".
-- It is a list of what is allowed, so a program that nobody has heard of is safe too:
--   books, documents, pictures and Wallpapers, with what is in them, but not these folders themselves
--   screenshot*.png at the top of the drive: moved or deleted
--   folders made at the top with New folder in Files. Their names are kept in inktop/state/made-folders, which updates leave alone
--   inktop/drawings: the drawings of Draw, its settings and small pictures, through places.drawing alone
-- In documents some things are protected: scripts, which are the programs in the library, dictionaries, reading data (.sdr) and Amazon's folder.
local ffi = require("ffi")
local kindle, fs = require("kindle"), require("fs")
ffi.cdef[[
char *g_compute_checksum_for_string(int, const char *, ssize_t);
void g_free(void *);
int open(const char *, int, ...);
int close(int);
ssize_t write(int, const void *, size_t);
long lseek(int, long, int);
int ftruncate(int, long);
]]
local glib = ffi.load("libglib-2.0.so.0")
local places = { WALLPAPERS = kindle.home .. "/wallpapers", LIST = kindle.home .. "/state/made-folders" }
local OPEN = { books = true, documents = true, pictures = true }
local AMAZON = { dictionaries = true, downloads = true }            -- in documents
local PROGRAMS = {}                         -- a new folder does not get one of these names: a program could be put into it later
for name in ("system koreader kmc libkh inktop verso kterm extensions audible fonts screensaver linkfonts mrpackages dashboard voice"):gmatch("%S+") do PROGRAMS[name] = true end
PROGRAMS["system volume information"] = true
places.PROTECTED = "This belongs to the Kindle or to a program, so Inktop does not change it. A folder that was copied to the top of the drive with a computer is protected too: its place is inside books, documents or pictures."
places.FIXED = "This folder always stays where it is, under this name. What is in it can be changed."
local TOP = "Nothing can be put at the top of the drive. Choose books, documents, pictures, or a folder made with New in Files."
local APP = "In documents this is a program's entry in the library, or belongs to one of Amazon's or a reader's own folders. Inktop does not change it."

local function split(path) return path:match("^(.*)/([^/]*)$") end
local function plain(name) return (name:lower():gsub("[%s.]+$", "")) end            -- as the drive sees it: Books and books are one, and so are kterm and "kterm."
local function within(path, top) return path:sub(1, #top + 1) == top .. "/" end

-- The folders made in Files ----------------------------------------------------------------------------------------------------------
-- Each line has a checksum. A damaged line counts as none, so a damaged list allows less and never more.
local function checksum(name)
    local text = "inktop made " .. name
    local sum = glib.g_compute_checksum_for_string(0, text, #text)
    local out = ffi.string(sum); glib.g_free(sum)
    return out
end
local function listed()                     -- the good lines, whether their folder is there or not
    local out = {}
    for line in (kindle.read(places.LIST, 100000) or ""):gmatch("[^\n]+") do
        local sum, name = line:match("^(%x+)\t([^\t]+)$")
        if name and sum == checksum(name) and not fs.wrong_name(name) and not PROGRAMS[plain(name)] then out[#out + 1] = name end
    end
    return out
end
local function keep(names)
    if kindle.drive_taken() then return false end
    os.execute("mkdir -p " .. kindle.quote(split(places.LIST)))
    local lines = {}
    for n, name in ipairs(names) do lines[n] = checksum(name) .. "\t" .. name .. "\n" end
    return kindle.write(places.LIST, table.concat(lines))
end
local function replace(old, new)            -- new: nil takes it out
    local names, done = {}, new == nil
    for _, name in ipairs(listed()) do
        if plain(name) ~= plain(old or "") then names[#names + 1] = name elseif not done then names[#names + 1] = new; done = true end
    end
    if not done then names[#names + 1] = new end
    return keep(names)
end
local function made()                       -- plain name -> true, for those that are really there
    local out = {}
    for _, name in ipairs(listed()) do local f = fs.look(fs.root .. "/" .. name); if f and f.type == "folder" then out[plain(name)] = true end end
    return out
end
function places.tidy()                      -- a folder that is gone is forgotten, so that a later program with this name is not allowed by accident
    if kindle.drive_taken() or not fs.look(fs.root .. "/documents") then return end
    local names, all = {}, listed()
    for _, name in ipairs(all) do local f = fs.look(fs.root .. "/" .. name); if f and f.type == "folder" then names[#names + 1] = name end end
    if #names < #all then keep(names) end
end

-- What is allowed ------------------------------------------------------------------------------------------------------------------------
local function in_documents(name, first)    -- first: directly in documents
    local n = plain(name)
    return n:find("%.sh$") or n:find("%.sdr$") or n:sub(1, 1) == "." or first and AMAZON[n] or false
end
-- Why this thing itself, a file or a folder, cannot be changed or put there, or nil. By its name and place only: what is in a folder is looked at in refuses
function places.why(path)
    if path == places.WALLPAPERS then return places.FIXED end
    if not fs.allowed(path) or path == fs.root or not within(path, fs.root) or path:find("/$") or path:find("//", 1, true) then return places.PROTECTED end
    if within(path, places.WALLPAPERS) then return nil end
    local parts = {}
    for part in path:sub(#fs.root + 2):gmatch("[^/]+") do parts[#parts + 1] = part end
    local top = plain(parts[1])
    if #parts == 1 then
        if OPEN[top] then return places.FIXED end
        local f = fs.look(path)
        if f and f.type == "file" and top:find("^screenshot.*%.png$") then return nil end
        return not (f and f.type == "folder" and made()[top]) and places.PROTECTED or nil
    end
    if not OPEN[top] and not made()[top] then return places.PROTECTED end
    if top == "documents" then for n = 2, #parts do if in_documents(parts[n], n == 2) then return APP end end end
end
function places.closed(folder)              -- why nothing can be put into this folder, or nil
    if folder == fs.root then return TOP end
    if folder == places.WALLPAPERS then return nil end
    return places.why(folder .. "/x")
end
function places.list(folder, all)           -- fs.list with fixed (this one stays as it is) and locked (protected). all: the protected ones as well
    local list = fs.list(folder)
    if not list then return nil end
    local out, shut = {}, folder ~= fs.root and places.closed(folder)
    local documents = plain(folder:sub(#fs.root + 2)) == "documents"
    local deeper = plain(folder:sub(#fs.root + 2):match("^[^/]*")) == "documents"
    local mine = folder == fs.root and made()
    for _, f in ipairs(list) do
        local why = shut
        if folder == fs.root then
            local n = plain(f.name)
            if f.path == places.WALLPAPERS or OPEN[n] and f.type == "folder" then why = places.FIXED
            elseif not (f.type == "file" and n:find("^screenshot.*%.png$") or f.type == "folder" and within(f.path, fs.root) and f.path == fs.root .. "/" .. f.name and mine[n]) then why = places.PROTECTED end
        elseif not why and deeper and in_documents(f.name, documents) then why = APP end
        f.locked = why and why ~= places.FIXED or false
        f.fixed = why and true or f.type == "link" or f.type == "other"
        if all or shut or not f.locked or f.path == kindle.home .. "/actions" then out[#out + 1] = f end          -- Actions can always be looked at
    end
    return out
end

-- A book's reading data stands beside it, in a folder with its name and .sdr ---------------------------------------------------------------
local function stem(name) return name:match("^(.+)%.[^.]+$") end
local function data_of(path)                -- that folder, and whether another book of the same name uses it as well
    local folder, name = split(path)
    local s = stem(name)
    local f = s and fs.look(path)
    if not f or f.type ~= "file" then return nil end
    local data = fs.look(folder .. "/" .. s .. ".sdr")
    if not data or data.type ~= "folder" then return nil end
    local others = {}
    for _, o in ipairs(fs.read_folder(folder) or {}) do
        if o.type == "file" and o.name ~= name and (stem(o.name) or ""):lower() == s:lower() then others[#others + 1] = o.path end
    end
    return folder .. "/" .. s .. ".sdr", others
end
local function protected_inside(folder, first, depth)          -- would this be protected in documents? Reading data beside its own book goes along with it
    if depth > 30 then return true end
    local list = fs.read_folder(folder)
    if not list then return true end
    local books = {}
    for _, f in ipairs(list) do if f.type == "file" and stem(f.name) then books[stem(f.name):lower()] = true end end
    for _, f in ipairs(list) do
        local s = f.type == "folder" and f.name:match("^(.+)%.[sS][dD][rR]$")
        if s then if not books[s:lower()] then return true end
        elseif f.name:sub(1, 1) ~= "." and in_documents(f.name, first) then return true
        elseif f.type == "folder" and protected_inside(f.path, false, depth + 1) then return true end
    end
    return false
end
local function documents_part(path) return plain(path:sub(#fs.root + 2):match("^[^/]*")) == "documents" end
local INSIDE = "There is something in this folder that belongs to a program or a reader, such as a script. In documents that cannot be changed here."

-- The one function -------------------------------------------------------------------------------------------------------------------------
-- o.what: "make" (o.to), "move" (o.from, o.to; also for a new name), "copy" (o.from, o.to; o.times keeps the time), "delete" (o.paths),
-- "put" (o.from, a finished file in /tmp; o.to; o.like, whose time it gets; o.over = { size, time }: replaces the file at o.to, but only if it still is exactly this one)
local function target(o)                    -- why nothing can be put at o.to, or nil
    local folder, name = split(o.to)
    local before = o.from and select(2, split(o.from))
    if name ~= before then local wrong = fs.wrong_name(name); if wrong then return wrong end end
    if not fs.allowed(o.to) then return places.PROTECTED end
    if folder == fs.root then
        local own = o.what == "move" and split(o.from) == fs.root and fs.look(o.from)
        if o.what ~= "make" and not (own and own.type == "folder") then return TOP end
        if PROGRAMS[plain(name)] then return "This name is kept for a program. Choose another one." end
        if o.what ~= "make" and OPEN[plain(name)] then return "This name is kept. Choose another one." end
    else
        local at = fs.look(folder)
        if not at or at.type ~= "folder" then return "The folder is not there any more." end
        local why = places.closed(folder) or places.why(o.to)
        if why then return why end
    end
    local there = fs.look(o.to)
    if there and o.what == "put" and o.over and there.type == "file" and there.size == o.over.size and there.time == o.over.time then return nil end
    if there and not (o.what == "move" and o.to:lower() == o.from:lower()) then return "There is already something with this name." end
end
function places.refuses(o)                  -- why this cannot be done now, or nil
    if kindle.drive_taken() then return "A computer has the Kindle's drive. Eject it there, then try again." end
    if o.what == "delete" then
        if not o.paths[1] then return "There is nothing to delete." end
        for _, path in ipairs(o.paths) do
            local f = fs.look(path)
            local why = places.why(path) or f and f.type == "folder" and documents_part(path) and protected_inside(path, false, 1) and INSIDE
            if why then return why end
        end
        return nil
    end
    local why = target(o)
    if why then return why end
    if o.what == "make" or o.what == "put" then return nil end
    local f = fs.allowed(o.from) and o.from ~= fs.root and fs.look(o.from)
    if not f then return "It is not there any more." end
    if f.type ~= "file" and f.type ~= "folder" then return places.PROTECTED end
    if o.what == "move" then why = places.why(o.from) end              -- a copy only reads
    if why then return why end
    if f.type == "folder" then
        if within(o.to, o.from) then return "A folder cannot go into itself." end
        if (o.what == "move" and documents_part(o.from) or documents_part(o.to)) and protected_inside(o.from, false, 1) then return INSIDE end
    elseif o.what == "move" and data_of(o.from) then
        local to = o.to:match("^(.+)%.[^./]+$")
        local there = to and fs.look(to .. ".sdr")
        if not to then return "This book needs an ending, such as .epub: its reading data goes by its name." end
        if there and (to .. ".sdr"):lower() ~= (data_of(o.from)):lower() then return "The reading data of another book with this name is there already. Choose another name." end
    end
end
local function top_name(path) local folder, name = split(path); return folder == fs.root and name or nil end
-- $6: a name for in between, when only capital letters change. The drive takes both names for one, and mv would put a folder into itself
local MOVE = 'if [ -n "$6" ]; then mv "$1" "$6" || exit 1; mv "$6" "$2" || { mv "$6" "$1"; exit 1; }; else mv "$1" "$2" || exit 1; fi; [ -n "$3" ] || exit 0; if [ -n "$5" ]; then cp -R "$3" "$4"; else mv "$3" "$4"; fi && exit 0; [ -z "$5" ] || rm -rf "$4"; mv "$2" "$1"; exit 1'
local PUT = 'cp "$1" "$2.new" && mv "$2.new" "$2" && { [ -z "$3" ] || touch -r "$3" "$2"; }; r=$?; rm -f "$1" "$2.new"; exit $r'
function places.change(o, done)             -- does it. Returns the program that works on it, for kindle.stop, or nil and why not. done(code): 0 when it is done
    local why = places.refuses(o)
    if why then return nil, why end
    local argv, after
    if o.what == "make" then
        argv = { "mkdir", o.to }
        local name = top_name(o.to)
        if name and not OPEN[plain(name)] then after = function(code)
            if code == 0 and not replace(name, name) then os.remove(o.to); return 1 end          -- not remembered, it would be protected at once
        end end
    elseif o.what == "move" then
        local data, others = data_of(o.from)
        local to = data and o.to:match("^(.+)%.[^./]+$") .. ".sdr"
        if data == to then data = nil end   -- only the ending changes
        argv = { "sh", "-c", MOVE, "sh", o.from, o.to, data or "", data and to or "", data and #others > 0 and "copy" or "",
            o.to:lower() == o.from:lower() and o.to ~= o.from and o.from .. " (new name)" or "" }
        local old = fs.look(o.from).type == "folder" and top_name(o.from)
        if old then after = function(code) if code == 0 then replace(old, top_name(o.to)) end end end
    elseif o.what == "copy" then
        argv = { "cp", "-R", "-P", o.from, o.to }
        if o.times then table.insert(argv, 2, "-p") end
    elseif o.what == "put" then
        argv = { "sh", "-c", PUT, "sh", o.from, o.to, o.like or "" }
    elseif o.what == "delete" then
        local going, names = {}, {}
        argv = { "rm", "-rf" }
        for _, path in ipairs(o.paths) do going[path] = true end
        for _, path in ipairs(o.paths) do
            local data, others = data_of(path)
            for _, other in ipairs(others or {}) do if not going[other] then data = nil end end          -- another book still needs it
            argv[#argv + 1] = path
            if data and not going[data] then argv[#argv + 1] = data; going[data] = true end
            if top_name(path) then names[#names + 1] = top_name(path) end
        end
        after = function() for _, name in ipairs(names) do if not fs.look(fs.root .. "/" .. name) then replace(name, nil) end end end
    else return nil, "Unknown: " .. tostring(o.what) end
    return kindle.change(argv, function(code)
        if after and not kindle.drive_taken() then code = after(code) or code end
        if code == 0 or o.what ~= "copy" or kindle.drive_taken() or not fs.look(o.to) then return done(code) end
        kindle.change({ "rm", "-rf", o.to }, function() done(code) end)          -- what is there was made by this copy: before it, the name was free
    end)
end
-- The same for a picture that was just loaded, for programs that do not wait: from, a finished file in /tmp, is copied to `to`
function places.save(from, to)              -- true, or false and why not
    local folder = split(to)
    if not kindle.drive_taken() and not fs.look(folder) and (folder == places.WALLPAPERS or split(folder) == fs.root and OPEN[plain(folder:match("[^/]*$"))]) then os.execute("mkdir -p " .. kindle.quote(folder)) end
    local why = places.refuses({ what = "put", from = from, to = to })
    if why then return false, why end
    if kindle.write(to, kindle.read(from) or "") then return true end
    os.remove(to .. ".new")
    return false, "It could not be saved. Is the drive full?"
end

-- Draw's own folder. Its files are written while the finger rests, so this does not start a program. A list in the installer never names them ---------------------------
places.DRAWINGS = kindle.home .. "/drawings"
local FULL = "The drive is full."
-- how: "add" (text at the end: all of it or nothing), "write" (the whole file), "delete". Returns true, or false and why not
function places.drawing(how, name, text)
    if kindle.drive_taken() then return false, "A computer has the drive." end
    if not name:find("^%w[%w ._-]*$") or name:find("..", 1, true) then return false, places.PROTECTED end
    local path = places.DRAWINGS .. "/" .. name
    if how == "delete" then os.remove(path); return not fs.look(path), "It could not be deleted." end
    if not fs.look(places.DRAWINGS) then os.execute("mkdir -p " .. kindle.quote(places.DRAWINGS)) end
    if not fs.allowed(path) then return false, places.PROTECTED end
    if how == "write" then
        if kindle.write(path, text) then return true end
        os.remove(path .. ".new")
        return false, FULL
    end
    local fd = ffi.C.open(path, 0x80441, ffi.cast("int", 420))          -- to write at the end, made when it is not there; programs started later do not get it
    if fd < 0 then return false, FULL end
    local before, done = ffi.C.lseek(fd, 0, 2), 0
    while done < #text do
        local n = tonumber(ffi.C.write(fd, ffi.cast("const char *", text) + done, #text - done))
        if n <= 0 then break end
        done = done + n
    end
    if done < #text then ffi.C.ftruncate(fd, before) end
    local closed = ffi.C.close(fd) == 0
    return done == #text and closed, FULL
end
return places
