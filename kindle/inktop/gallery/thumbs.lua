-- Small pictures for a page: made one after the other, and kept in /tmp up to a limit. The ones that were not needed for the longest time go first.
local kindle = require("kindle")
local thumbs = {}
thumbs.__index = thumbs
-- o: ui, name (for the files), most (how many are kept), change (runs when one is ready)
function thumbs.new(o)
    local t = setmetatable({ o = o, by_key = {}, order = {}, queue = {}, needed = {}, free = {} }, thumbs)
    for n = 1, o.most do t.free[n] = kindle.here .. "/" .. o.name .. n; t:remove(t.free[n]) end          -- what is there is from the last time
    return t
end
function thumbs:remove(file) self.o.ui.forget_picture(file); os.remove(file); os.remove(file .. ".inv") end
function thumbs:state(key) local s = self.by_key[key]; return s and s.state end              -- nil: not yet, false: it cannot be shown, else its file
-- wanted: { key, make(file, done(good), started(pid)) } for each picture on the page
function thumbs:want(wanted)
    self.queue = {}
    self.needed = {}
    for _, i in ipairs(wanted) do
        self.needed[i.key] = true
        local s = self.by_key[i.key]
        if s then
            for n, o in ipairs(self.order) do if o == s then table.remove(self.order, n); self.order[#self.order + 1] = s; break end end
        else self.queue[#self.queue + 1] = i end
    end
    self:go_on()
end
function thumbs:forget(s)                   -- its file can be used for another one
    self.by_key[s.key] = nil
    for n, o in ipairs(self.order) do if o == s then table.remove(self.order, n); break end end
    self:remove(s.file)
    self.free[#self.free + 1] = s.file
end
function thumbs:go_on()
    if self.job then return end
    local i = table.remove(self.queue, 1)
    if not i then return end
    if #self.order >= self.o.most then self:forget(self.order[1]) end
    local file = table.remove(self.free)
    local s = { key = i.key, file = file }
    self.by_key[i.key], self.order[#self.order + 1] = s, s
    local job = { small = s }
    self.job = job
    i.make(file, function(good)
        if self.job ~= job then return end
        self.job, s.state = nil, good and file or false
        self.o.ui.forget_picture(file)
        if self.needed[i.key] then self.o.change() end
        self:go_on()
    end, function(pid) job.pid = pid end)
end
function thumbs:stop()                      -- the one that is being made is given up, and made again when it is wanted again
    local job = self.job
    self.queue, self.job = {}, nil
    if job then kindle.stop(job.pid); self:forget(job.small) end
end
return thumbs
