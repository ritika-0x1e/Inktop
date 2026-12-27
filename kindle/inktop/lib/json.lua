-- Reads JSON, as the sites we ask send it. Anything that is not exactly JSON gives nil. Only for programs without rights, see read-json.lua.
local json = {}
local DEEPEST = 20
local SIGNS = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = " ", f = " ", n = " ", r = " ", t = " " }
local function letter(n)                    -- a number as UTF-8
    if n < 0x80 then return string.char(n) end
    if n < 0x800 then return string.char(192 + math.floor(n / 64), 128 + n % 64) end
    if n < 0x10000 then return string.char(224 + math.floor(n / 4096), 128 + math.floor(n / 64) % 64, 128 + n % 64) end
    return string.char(240 + math.floor(n / 262144), 128 + math.floor(n / 4096) % 64, 128 + math.floor(n / 64) % 64, 128 + n % 64)
end
function json.read(text)
    local at, value = 1, nil
    local function skip() at = text:find("[^ \t\r\n]", at) or #text + 1; return text:sub(at, at) end
    local function words()
        local parts = {}
        at = at + 1
        while true do
            local stop = text:find('["\\%c]', at) or error("no end")
            parts[#parts + 1] = text:sub(at, stop - 1)
            local c = text:sub(stop, stop)
            if c == '"' then at = stop + 1; return table.concat(parts) end
            if c ~= "\\" then error("sign") end
            local sign = text:sub(stop + 1, stop + 1)
            if sign == "u" then
                local n = tonumber(text:match("^%x%x%x%x", stop + 2) or error("letter"), 16)
                at = stop + 6
                if n >= 0xD800 and n < 0xDC00 then
                    local low = tonumber(text:match("^\\u(%x%x%x%x)", at) or "0", 16)
                    if low >= 0xDC00 and low < 0xE000 then n = 0x10000 + (n - 0xD800) * 1024 + low - 0xDC00; at = at + 6 else n = 63 end
                elseif n >= 0xDC00 and n < 0xE000 then n = 63 end
                parts[#parts + 1] = letter(n)
            else parts[#parts + 1] = SIGNS[sign] or error("sign"); at = stop + 2 end
        end
    end
    function value(deep)
        if deep > DEEPEST then error("too deep") end
        local c = skip()
        if c == '"' then return words() end
        if c == "{" or c == "[" then
            local out, ending, n = {}, c == "{" and "}" or "]", 0
            at = at + 1
            if skip() == ending then at = at + 1; return out end
            while true do
                local name
                if c == "{" then
                    if skip() ~= '"' then error("name") end
                    name = words()
                    if skip() ~= ":" then error("colon") end
                    at = at + 1
                else n = n + 1; name = n end
                out[name] = value(deep + 1)
                local after = skip()
                at = at + 1
                if after == ending then return out end
                if after ~= "," then error("comma") end
            end
        end
        for word, v in pairs({ ["true"] = true, ["false"] = false, null = json.null }) do
            if text:sub(at, at + #word - 1) == word then at = at + #word; return v end
        end
        local number = text:match("^%-?%d+%.?%d*[eE]?[+-]?%d*", at)
        at = at + #(number or "")
        return tonumber(number) or error("value")
    end
    local good, result = pcall(value, 1)
    if not good or skip() ~= "" then return nil end
    return result
end
json.null = setmetatable({}, { __tostring = function() return "" end })
return json
