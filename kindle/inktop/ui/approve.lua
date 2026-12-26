-- The popup "Allow this laptop?". Usage: luajit approve.lua <name> <code> <answer file> <seconds>
-- The answer is the exit code: 10 allow once, 11 always allow, 12 deny or no answer, 13 answered in a terminal. Anything else: it broke.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local name, code, answer_file, seconds = arg[1], arg[2], arg[3], tonumber(arg[4]) or 30
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests

local answer = 12
local function give(n) return function() answer = n; ui.quit() end end
local win = ui.popup("Allow this laptop?", 820)
win:row("Name", name)
win:row("Code", code:sub(1, 3) .. " " .. code:sub(4))
win:text("Allow it only if the laptop shows the same code. It can then open a terminal and change everything on this Kindle.")
win:small("Always allow: it does not ask again until you remove it. No answer in " .. seconds .. " seconds means Deny.")
win:button("Deny", give(12))
win:button("Allow once", give(10))
win:button("Always allow", give(11))
ui.after(seconds * 1000, give(12))
local function look()
    local f = io.open(answer_file)
    if f then f:close(); give(13)() else ui.after(500, look) end
end
ui.after(500, look)
win:show()
ui.run()
os.exit(answer)
