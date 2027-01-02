-- What a picture file says about itself at its start: its size, and for a JPEG the day it was taken. Plain reading of bytes, nothing is unpacked.
local photo = {}
local function be(data, at, n) local v = 0; for i = 0, n - 1 do v = v * 256 + (data:byte(at + i) or 0) end; return v end
local function segments(data, found)        -- the parts of a JPEG, up to the first for which found(kind, start, length) gives something
    local at = 3
    while at < #data - 9 do
        if data:byte(at) ~= 255 then at = at + 1
        else
            local m = data:byte(at + 1)
            if m == 255 then at = at + 1
            elseif m == 0 or m == 1 or m >= 0xD0 and m <= 0xD8 then at = at + 2
            else
                local a, b = found(m, at + 4, be(data, at + 2, 2) - 2)
                if a or m == 0xDA then return a, b end
                at = at + 2 + be(data, at + 2, 2)
            end
        end
    end
end
function photo.size(data)                   -- width and height, or nil if this is not a JPEG, PNG or GIF
    if data:sub(1, 8) == "\137PNG\r\n\26\n" and data:sub(13, 16) == "IHDR" then return be(data, 17, 4), be(data, 21, 4) end
    if data:find("^GIF8[79]a") then return data:byte(7) + 256 * data:byte(8), data:byte(9) + 256 * data:byte(10) end
    if data:sub(1, 3) ~= "\255\216\255" then return nil end
    return segments(data, function(m, at)
        if m >= 0xC0 and m <= 0xCF and m ~= 0xC4 and m ~= 0xC8 and m ~= 0xCC then return be(data, at + 3, 2), be(data, at + 1, 2) end
    end)
end
local function exif(data)                   -- what a camera wrote: number(offset, n), and entry(folder, tag), where the entry with this number is. Or nil
    if data:sub(1, 3) ~= "\255\216\255" then return nil end
    local start = segments(data, function(m, at) if m == 0xE1 and data:sub(at, at + 5) == "Exif\0\0" then return at + 6 end end)
    if not start then return nil end
    local little = data:sub(start, start + 1) == "II"
    if not little and data:sub(start, start + 1) ~= "MM" then return nil end
    local function number(offset, n)        -- offset: from the start of this block
        if not little then return be(data, start + offset, n) end
        local v = 0; for i = n - 1, 0, -1 do v = v * 256 + (data:byte(start + offset + i) or 0) end; return v
    end
    local function entry(folder, tag)
        for i = 0, math.min(number(folder, 2), 200) - 1 do
            local at = folder + 2 + 12 * i
            if number(at, 2) == tag then return at end
        end
    end
    return number, entry, start
end
function photo.upright(data)                -- width and height after the camera's orientation, as the picture is shown; or nil
    local w, h = photo.size(data)
    local number, entry = exif(data)
    local at = w and number and entry(number(4, 4), 0x0112)
    local turn = at and number(at + 2, 2) == 3 and number(at + 8, 2) or 1
    if turn >= 5 and turn <= 8 then w, h = h, w end
    return w, h
end
function photo.taken(data)                  -- when a camera made it, as os.time gives it, or nil
    local number, entry, start = exif(data)
    if not number then return nil end
    local function date(at)
        if not at or number(at + 2, 2) ~= 2 or number(at + 4, 4) < 19 then return nil end
        local y, mo, d, h, mi, s = data:sub(start + number(at + 8, 4)):match("^(%d%d%d%d):(%d%d):(%d%d) (%d%d):(%d%d):(%d%d)")
        y, mo, d = tonumber(y), tonumber(mo), tonumber(d)
        if not y or y < 1980 or y > 2100 or mo < 1 or mo > 12 or d < 1 or d > 31 then return nil end
        return os.time({ year = y, month = mo, day = d, hour = tonumber(h), min = tonumber(mi), sec = tonumber(s) })
    end
    local first = number(4, 4)
    local more = entry(first, 0x8769)
    return more and date(entry(number(more + 8, 4), 0x9003)) or date(entry(first, 0x0132))
end
return photo
