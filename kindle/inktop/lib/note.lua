-- A page with a title, a text and Close. Usage: luajit note.lua <title> <text>
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests
local win = ui.page(arg[1])
win.flat = true
win:text(arg[2])
win:button("Close", ui.quit)
win:show()
ui.run()
