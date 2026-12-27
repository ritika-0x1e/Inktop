-- Saved commands: shell scripts in inktop/commands/ that run with a tap. The same header lines as Files' actions, without "# For:".
-- Only these two folders are read, because the scripts run as root. Nothing runs by itself.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local kindle, fs, header = require("kindle"), require("fs"), require("header")
local list, screens, running = require("list"), require("screens"), require("running")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests
local px = ui.px

local win = ui.page()
win.name, win.buffered, win.flat = "L:A_N:application_PC:T_ID:org.inktop.saved", true, true
local ICON = require("icons").load(here .. "/icons/commands.svg") or nil
local view, front, stop_running
local commands, page = {}, 1
local function change() win:change() end
local function show(v) view = v; change() end
function win.compose(w, width, height)
    w.steady = view.typing and w.typing or false                      -- keys must not wait for the page to settle
    w.typing = view.typing
    view.compose(w, width, height)
end

local away = { compose = function(w, width)
    list.text(ui, w, "The drive is in use by a computer. Eject the Kindle there.", list.head(ui, w, "Commands", width, ICON) + px(32), width); w:button("Close", ui.quit) end }
local function load()
    commands = {}
    for _, folder in ipairs({ kindle.home .. "/commands", kindle.home .. "/commands/builtin" }) do
        local some = {}
        for _, f in ipairs(fs.read_folder(folder) or {}) do
            if f.type == "file" and f.name:find("^[^.].*%.sh$") then
                local c = header.read(kindle.read(f.path, 8000) or "", true)
                c.path, c.name = f.path, c.name or f.name
                some[#some + 1] = c
            end
        end
        table.sort(some, function(a, b) return a.name:lower() < b.name:lower() end)
        for _, c in ipairs(some) do commands[#commands + 1] = c end
    end
end
local function home()                       -- the list, read again, so that a new command shows up at once
    if kindle.drive_taken() then return show(away) end
    load(); show(front)
end

local function run(c, answer)
    if kindle.drive_taken() then return show(away) end
    local over = false
    local stop = running.start({ ui = ui, script = c.path, answer = answer, done = function(code, said)
        over, stop_running = true, nil
        if view == away then return end
        show(screens.text(ui, { icon = ICON, title = c.name, line = code ~= 0 and (code == -1 and "Stopped" or "Did not work") or nil, mono = true, close = home, change = change,
            text = said:find("%S") and said or code == 0 and "Done. It said nothing." or "It said nothing. Its result was " .. code .. ".",
            again = not c.confirm and not c.ask and { "Run again", function() run(c) end } or nil }))
    end })
    if over then return end
    stop_running = stop
    show(screens.busy(ui, { icon = ICON, title = c.name, text = "Working...", stop = function() stop() end }))
end
local function begin(c)
    if c.wrong then return show(screens.text(ui, { icon = ICON, title = c.name .. " can't be used", text = c.wrong, close = home, change = change })) end
    local function confirmed(answer)
        if not c.confirm then return run(c, answer) end
        show(screens.confirm(ui, { icon = ICON, title = c.name .. "?", text = "Are you sure?" .. (answer and " With: " .. answer or ""), cancel = home, done = function() run(c, answer) end }))
    end
    if not c.ask then return confirmed() end
    show(screens.ask(ui, { icon = ICON, title = c.name, question = c.ask, change = change, cancel = home, paste = function() return kindle.pasted() end,
        done = function(text) if text == "" then return "Nothing was typed." end; confirmed(text) end }))
end

local function on() page = page + 1; change() end
local function back() page = page - 1; change() end
front = { compose = function(w, width, height)
    local y = list.head(ui, w, "Commands", width, ICON)
    y = list.text(ui, w, #commands == 0 and "Put scripts into inktop/commands to see them here." or "A tap runs it.", y + px(16), width, { size = 30 }) + px(4)
    local rows = {}
    for i, c in ipairs(commands) do
        c.fn = c.fn or function() begin(c) end
        rows[i] = { label = c.name, note = c.wrong and "can't be used" or nil, key = c.path, fn = c.fn }
    end
    page = list.put(ui, w, { rows = rows, top = y, bottom = list.bottom(ui, height), width = width, page = page, back = back, on = on })
    w:button("Close", ui.quit)
end }

kindle.events(ui, {
    drive = function(gone)
        if gone then if stop_running then stop_running() end; show(away)
        else ui.after(1000, function() if view == away then home() end end) end
    end,
    dark = function() ui.set_inverted(kindle.dark(ui.inverted), win) end,
})
ui.inverted = kindle.dark()
load()
view = front
win:show()
ui.run()
if stop_running then stop_running() end
os.exit(0)
