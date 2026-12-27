-- The preview of the dashboard, opened from System. The picture itself is made by draw-dashboard.lua. Nothing goes to the lock screen.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/?.lua"
local ui = require("ui")
local kindle, list, paper, icons = require("kindle"), require("list"), require("paper"), require("icons")
if os.getenv("INKTOP_UI_TRACE") then dofile(os.getenv("INKTOP_UI_TRACE"))(ui) end          -- for tests
local px = ui.px
local FULL, SMALL = here .. "/dashboard.pgm", here .. "/dashboard-small.pgm"
local ICON = icons.load(here .. "/icons/system.svg") or nil
local win = ui.page()
win.name = "L:A_N:application_PC:T_ID:org.inktop.dashboard"
win.flat = true
local state, factor, version, wanted = nil, nil, 0, nil     -- state: nil while drawing, then true or false
local again = false                                         -- something changed while it was drawn

local function make()
    state, wanted, again = nil, factor, false
    local w, h = ui.screen_size()
    paper.prepare(ui, kindle.settings(), w, h, here .. "/paper", function(picture)
        kindle.start({ here .. "/luajit", here .. "/draw-dashboard.lua", FULL, SMALL, factor, picture or "" }, function(code)
            if factor ~= wanted or again then return make() end         -- the page got another size meanwhile, or dark mode was switched
            ui.forget_picture(SMALL)
            state, version = code == 0, version + 1
            win:change()
        end)
    end)
end
local function refresh() if state ~= nil then make(); win:change() end end

function win.compose(w, width, height)
    local y = list.head(ui, w, "Dashboard", width, ICON)
    local top = list.text(ui, w, "Preview. This is not on the lock screen.", y + px(12), width, { size = 28 }) + px(12)
    local screen_w, screen_h = ui.screen_size()
    local f = math.floor(math.min((height - px(ui.style.foot) - px(20) - top) / screen_h, 1) * 1000) / 1000
    if f ~= factor then factor = f; if not wanted or state ~= nil then make() end end
    local pw, ph = math.floor(screen_w * f), math.floor(screen_h * f)
    if state then
        local line = px(3)
        w:put({ x = math.floor((width - pw) / 2) - line, y = top - line, w = pw + 2 * line, h = ph + 2 * line, key = "dashboard " .. version, paint = function(p, i)
            p:box(i.x, i.y, i.w, i.h, { fill = "border" }); p:picture(SMALL, i.x + line, i.y + line) end })
    else list.text(ui, w, state == nil and "Drawing..." or "It could not be drawn. The reason is in /tmp/inktop-dashboard.log.", top + px(40), width) end
    w:button("Close", ui.quit)
    w:button("Refresh", refresh)
end
kindle.events(ui, {
    drive = function() if state == nil then again = true else refresh() end end,           -- the book comes from the drive
    dark = function()
        ui.set_inverted(kindle.dark(ui.inverted), win)
        if state == nil then again = true else refresh() end
    end,
})
ui.inverted = kindle.dark()
win:show()
ui.run()
os.exit(0)
