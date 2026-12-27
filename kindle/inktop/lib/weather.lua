-- The weather's rules: what to ask, how to read the answer, when it is too old. Drawing is in weather-view.lua, the download in home/weather.sh.
local weather = { ASK_EVERY = 3600, TAP_AFTER = 1800, TOO_OLD = 12 * 3600 }         -- seconds

function weather.place(settings)            -- one decimal, about 11 km, is all that leaves the Kindle. nil without a place
    local lat, lon = tonumber(settings.latitude), tonumber(settings.longitude)
    if not lat or not lon or not (math.abs(lat) <= 90 and math.abs(lon) <= 180) then return nil end
    return string.format("%.1f", lat), string.format("%.1f", lon)
end

local function look(code, day)              -- WMO weather codes, as Open-Meteo lists them
    if code == 0 or code == 1 then return "clear", day and "Sunny" or "Clear" end
    if code == 2 then return "partly-cloudy", "Partly cloudy" end
    if code == 3 then return "cloudy", "Cloudy" end
    if code == 45 or code == 48 then return "fog", "Fog" end
    if code >= 51 and code <= 57 then return "rain", "Drizzle" end
    if code >= 61 and code <= 67 or code >= 80 and code <= 82 then return "rain", "Rain" end
    if code >= 71 and code <= 77 or code == 85 or code == 86 then return "snow", "Snow" end
    if code >= 95 and code <= 99 then return "thunder", "Storm" end
end
local function degrees(n) n = math.floor(n + 0.5); return (n == 0 and 0 or n) .. "\194\176" end

function weather.read(text, at)             -- the answer as we show it, or nil if anything in it is not as expected
    if not text or #text > 20000 then return nil end
    local now, today = text:match('"current"%s*:%s*(%b{})'), text:match('"daily"%s*:%s*(%b{})')
    if not now or not today then return nil end
    local function number(from, name, list) return tonumber(from:match('"' .. name .. '"%s*:%s*' .. (list and "%[%s*" or "") .. "(%-?%d+%.?%d*)")) end
    local t, code, day = number(now, "temperature_2m"), number(now, "weather_code"), number(now, "is_day")
    local high, low = number(today, "temperature_2m_max", true), number(today, "temperature_2m_min", true)
    if not (t and code and high and low) then return nil end
    for _, v in ipairs({ t, high, low }) do if math.abs(v) > 90 then return nil end end
    local icon, word = look(code, day ~= 0)
    if not icon then return nil end
    return { icon = "weather-" .. icon .. ".svg", word = word, now = degrees(t), low = degrees(low), high = degrees(high), at = at }
end
function weather.line(w)                    -- to keep the last answer, and read it again
    return table.concat({ w.icon, w.word, w.now, w.low, w.high, w.at }, "\t") .. "\n"
end
function weather.from_line(text)
    local icon, word, now, low, high, at = (text or ""):match("^(weather%-[%w-]+%.svg)\t([%a ]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)\t(%d+)\n$")
    return icon and { icon = icon, word = word, now = now, low = low, high = high, at = tonumber(at) }
end
function weather.fresh(w, clock)            -- may it still be shown? A time in the future means that the clock was wrong
    return w and clock - w.at < weather.TOO_OLD and w.at - clock < 300
end
return weather
