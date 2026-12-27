-- The wallpaper: made ready once, and whether text on it has to be black or white. For the home, the dashboard and the previews of the clock.
local kindle = require("kindle")
local paper = {}

function paper.file(settings)               -- the picture's path, or nil and why there is none
    local name = settings.wallpaper or ""
    if name == "" then return nil end
    local file = kindle.home .. "/wallpapers/" .. name
    if name:find("/") or name:find("^%.") or not kindle.exists(file) then return nil, "the wallpaper is missing" end
    return file
end
-- Scaled and, for dark mode, darkened. The result stays in /tmp until the picture or the size changes, so it is not made again at every start.
-- done(path or nil, why). to: where to put it. The home uses paper.HOME; other screens take that one if it fits, and never change it.
paper.HOME = kindle.tmp .. "/inktop-wallpaper"
function paper.prepare(ui, settings, w, h, to, done)
    local file, why = paper.file(settings)
    if not file then return done(nil, why) end
    local stamp = kindle.output("ls -l " .. kindle.quote(file)) .. w .. "x" .. h .. " version 2"
    for _, ready in ipairs({ paper.HOME, to }) do
        if kindle.read(ready .. ".of") == stamp and kindle.exists(ready) and kindle.exists(ready .. ".inv") then return done(ready) end
    end
    os.remove(to .. ".of"); ui.forget_picture(to)
    kindle.picture(file, to, w, h, "paper", function(code)
        if code == 0 then kindle.write(to .. ".of", stamp); return done(to) end
        done(nil, "the wallpaper cannot be shown (" .. code .. ")")
    end)
end
-- How text looks on this part of the picture: role, its colour, and edge, a thin line around it where the picture is mixed.
-- In dark mode the picture is dark everywhere and the display turns black into white, so there it is always "text".
function paper.look(ui, path, x, y, w, h)
    local plain = { role = "text" }
    if not path or ui.inverted then return plain end
    local pw, ph = ui.picture_size(path)
    local f = pw and io.open(path, "rb")
    if not f then return plain end
    local head = #string.format("P5\n%d %d\n255\n", pw, ph)
    local count, dark, light = 0, 0, 0
    x = math.max(0, x)
    for row = math.max(0, y), math.min(ph, y + h) - 1, 4 do
        f:seek("set", head + row * pw + x)
        local line = f:read(math.min(w, pw - x)) or ""
        for i = 1, #line, 5 do
            local v = line:byte(i)
            count = count + 1
            if v < 140 then dark = dark + 1 end                 -- too dark for black letters
            if v > 115 then light = light + 1 end               -- too light for white ones
        end
    end
    f:close()
    if count == 0 or dark / count < 0.04 then return plain end
    if light / count < 0.04 then return { role = "page" } end
    if dark <= light then return { role = "text", edge = "page" } end
    return { role = "page", edge = "text" }
end
return paper
