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
-- Scaled. The same picture is for light and dark mode. The result stays in /tmp until the picture or the size changes, so it is not made again at every start.
-- done(path or nil, why). to: where to put it. The home uses paper.HOME; other screens take that one if it fits, and never change it.
paper.HOME = kindle.tmp .. "/inktop-wallpaper"
function paper.prepare(ui, settings, w, h, to, done)
    local file, why = paper.file(settings)
    if not file then return done(nil, why) end
    local stamp = kindle.output("ls -l " .. kindle.quote(file)) .. w .. "x" .. h .. " version 3"
    for _, ready in ipairs({ paper.HOME, to }) do
        if kindle.read(ready .. ".of") == stamp and kindle.exists(ready) then return done(ready) end
    end
    os.remove(to .. ".of"); os.remove(to .. ".inv"); ui.forget_picture(to)          -- .inv: from an older version
    kindle.picture(file, to, w, h, "cover", function(code)
        if code == 0 then kindle.write(to .. ".of", stamp); return done(to) end
        done(nil, "the wallpaper cannot be shown (" .. code .. ")")
    end)
end
-- How text looks on this part of the picture: role, its colour, and edge, a thin line around it where the picture is mixed.
-- First what the eye should see, white or black by the picture, and only then the role: in dark mode the roles have changed sides, and the picture has not.
-- In dark mode it is white, and black only on a very light picture. In light mode, on a mixed picture, whatever fits more of it.
function paper.look(ui, path, x, y, w, h)
    local plain = { role = "text" }          -- without a picture: black on a white page, white on a black one
    if not path then return plain end
    local white, black = "page", "text"
    if ui.inverted then white, black = black, white end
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
    if count == 0 then return plain end
    if dark / count < 0.04 then return { role = black } end
    if light / count < 0.04 then return { role = white } end
    if dark <= light and not ui.inverted then return { role = black, edge = white } end
    return { role = white, edge = black }
end
return paper
