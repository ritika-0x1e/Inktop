-- The first lines of a script that becomes an entry in a menu: Files' actions and saved commands. docs/files.md describes them.
local header = {}
local KINDS = { image = true, text = true, archive = true, book = true, file = true, folder = true, any = true }

function header.read(text, command)         -- the header as a table; wrong says why it cannot be used. command: it is for no file
    local a, head = {}, {}
    if text:sub(1, 2) ~= "#!" then a.wrong = "The first line is not #!/bin/sh." end
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("\r$", "")
        if line:sub(1, 1) ~= "#" and line:match("%S") then break end
        local name, value = line:match("^#%s*(%u%l+):%s*(.-)%s*$")
        if name and not head[name] then head[name] = value end
    end
    local function bad(why) a.wrong = a.wrong or why end
    a.name = head.Name
    if not a.name or a.name == "" then a.name = nil; bad("It has no line \"# Name:\".") end
    a.kinds, a.endings = {}, {}
    if not command and (not head.For or head.For == "") then bad("It has no line \"# For:\".") end
    for word in (head.For or ""):gmatch("[^%s,]+") do
        local ending = word:match("^%*%.([%w_]+)$")
        if ending then a.endings[ending:lower()] = true
        elseif KINDS[word:lower()] then a.kinds[word:lower()] = true
        else bad("\"# For: " .. word .. "\" is not known.") end
    end
    local select = (head.Select or "one"):lower()
    if select ~= "one" and select ~= "many" then bad("\"# Select:\" must be one or many.") end
    a.many = select == "many"
    a.ask = head.Ask ~= "" and head.Ask or nil
    a.writes = head.Writes and head.Writes:lower() or nil
    if a.writes and a.writes ~= "beside" and a.writes ~= "inside" then bad("\"# Writes:\" must be beside or inside.") end
    local confirm = (head.Confirm or "no"):lower()
    if confirm ~= "yes" and confirm ~= "no" then bad("\"# Confirm:\" must be yes.") end
    a.confirm = confirm == "yes"
    return a
end
return header
