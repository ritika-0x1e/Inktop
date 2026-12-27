-- One change through kindle/inktop/lib/places.lua, for tests/test-places.py. Usage: luajit places-try.lua <what> <from or -> <to or ->, or: delete <path>..., or: list <folder> [all]
-- Without a check before it, as if the page had offered it. Prints "done <code>" or "no <why>".
package.path = os.getenv("INKTOP_TEST_LIB") .. "/?.lua"
local ffi, kindle, places = require("ffi"), require("kindle"), require("places")
ffi.cdef "int g_main_context_iteration(void *, int);"
local glib = ffi.load("libglib-2.0.so.0")
local what, over = arg[1], nil
if what == "tidy" then places.tidy(); os.exit(0) end
if what == "save" then local good, why = places.save(arg[2], arg[3]); print(good and "done 0" or "no " .. why); os.exit(0) end
if what == "list" then for _, f in ipairs(places.list(arg[2], arg[3] == "all") or {}) do print((f.locked and "locked " or f.fixed and "fixed " or "free ") .. f.label) end; os.exit(0) end
local o = { what = what, from = arg[2] ~= "-" and arg[2] or nil, to = arg[3] ~= "-" and arg[3] or nil }
if what == "delete" then o = { what = what, paths = { unpack(arg, 2) } } end
local pid, why = places.change(o, function(code) over = code end)
if not pid then print("no " .. tostring(why)); os.exit(0) end
while not over do glib.g_main_context_iteration(nil, 1) end
print("done " .. over)
