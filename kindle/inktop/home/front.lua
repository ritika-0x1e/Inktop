-- Keeps Inktop in front: comes back when an app closes and Amazon's home has opened, until the tile Kindle is tapped.
-- What the tests on the Kindle showed (docs/build-log.md):
--   Come back when Amazon's home has finished opening. Any earlier and it goes over us again, and the two fight.
--   After a tap in the library that can take 25 seconds. So a time limit counts from its opening, never from the tap.
--   Being in front for a moment is not enough: Amazon's home covered us 1.2 s after it had said that it was open.
--   KOReader and Verso pause the window manager. Send it nothing then, or it all happens at once afterwards.
--   After a reader the window manager is busy for about 3 s. What is asked twice in that time is done twice, and the page flashes. So wait for its answer.
--   Amazon's home can open before our page is made. There is nothing to bring to the front then: it is remembered, and counts when the page is there.
local front = {}
local SETTLE, LASTS, TRIES, GUARD = 1.3, 8, 3, 5        -- seconds to look whether we stayed; to try after the opening; tries; to stay on guard afterwards
local ANSWER = 6                                        -- seconds to wait for the window manager to show the page, before asking again
local PATIENCE = 90                                     -- seconds to wait for an opening that never comes
local GUESS = 2.5                                       -- covered for so long without a word: Amazon's home is probably there

-- h: what the home offers: win, log, now, after, blocked, blocked_now, switched_off, quit, and paused_file, which outlives a crash
-- h.stays() is called once for each coming back, when the page is in front to stay. Not when the lock screen has cleaned the glass meanwhile.
function front.start(h)
    local win, log, now = h.win, h.log, h.now
    local jump, landed, doubted                         -- the coming back that is going on, the last one that worked, and that one while it is in doubt
    local t = { paused = h.exists(h.paused_file) }
    local early = false                                 -- Amazon's home had opened before the page was made
    local waiting, missed, looks = false, false, 0      -- something is in the way: ask again and again, or wait for the event that ends it

    local request, shown = nil, 0                       -- when the window manager was asked to show the page, until it has; and when it last did
    local function ask(why)
        log("to the front, %s", why)
        request = now()
        win:raise()
    end

    local start
    local function look_again()
        if not waiting then return end
        if h.locked or h.drive then waiting, missed = false, true; return end          -- their end is an event, see unblocked
        looks = looks + 1
        if h.blocked_now() then h.after(looks < 30 and 1000 or 5000, look_again) else waiting = false; start("nothing is in the way any more", true) end
    end
    local function wait_for(why)
        log("waiting: %s", why)
        if h.locked or h.drive then missed = true
        elseif not waiting then waiting, looks = true, 0; h.after(1000, look_again) end
    end

    local function look(j, timer)
        if jump ~= j then return end
        local at = now()
        if timer and at - j.asked > SETTLE + 2 then log("the page stood still for %.1f s", at - j.asked - SETTLE) end
        if not j.ready and not win.front and at - j.since > GUESS then j.ready = at end
        if win.front and j.ready and at - math.max(j.last, j.ready, shown - 0.3) >= SETTLE then
            jump, landed = nil, { at = at, jump = j }
            log("in front to stay, %.2f s after %s, %d times", at - j.since, j.why, j.count)
            if not j.cleaned then h.stays() end
            return
        end
        if j.ready and at - j.ready > LASTS then jump = nil; log("FAILED: not in front %.2f s after Amazon's home had opened, %d times", at - j.ready, j.count); return end
        if not j.ready and at - j.since > PATIENCE then
            jump = nil; log("Amazon's home has not opened. The page is in front")
            if win.front and not j.cleaned then h.stays() end
            return
        end
        if request and at - request >= ANSWER then log("no answer for %.1f s", at - request); request = nil end
        if not win.front and j.ready and not request and at - shown > 0.3 then          -- just shown: whether it is covered comes a moment later
            local why = h.blocked_now()
            if why then jump = nil; return wait_for(why) end
            if j.count >= TRIES then jump = nil; log("FAILED: %d times", j.count); return end
            if now() - j.last >= SETTLE - 0.1 then
                j.count, j.last = j.count + 1, now()
                ask(j.why)
            end
        end
        if timer or not j.timed or j.last > j.asked then       -- the next look is always a full SETTLE after the last try
            j.timed, j.asked = (j.timed or 0) + 1, now()
            local mine = j.timed
            h.after(SETTLE * 1000 + 10, function() if j.timed == mine then look(j, true) end end)
        end
    end
    function start(why, ready, last)
        if not win.widget then early = early or ready; return log("the page is not made yet: %s", why) end
        ready, early = ready or early, false
        waiting, missed, landed = false, false, nil
        jump = { since = now(), last = last or 0, count = 0, ready = ready and now(), why = why, asked = now() }
        look(jump)
    end

    function t.answered()                               -- the window manager has shown the page
        if not request then return end
        log("shown, %.2f s after it was asked for", now() - request)
        request, shown = nil, now()
        h.after(350, function() if jump and not win.front then look(jump) end end)
    end
    function t.raise(why) if win.widget and not request then ask(why) end end
    function t.opened()                                 -- Amazon's home says that it has opened, however late
        if t.paused then return log("Amazon's home is in front: paused") end
        if h.switched_off() then log("DESKTOP_OFF found: the home ends"); return h.quit() end
        if jump then
            jump.ready, jump.count = now(), math.min(jump.count, TRIES - 1)
            return look(jump)
        end
        start("Amazon's home has opened", true)
    end
    function t.covered()
        local j = jump
        if j and j.ready and now() - j.last < 60 and now() - j.last > 0.3 then        -- it was in front for a moment. Perhaps an app is opening, and says so next
            return h.after(400, function() if jump == j and not win.front then look(j) end end)
        end
        if j then return look(j) end
        local l = landed
        landed = nil
        if not l or now() - l.at > GUARD or t.paused then return end
        -- A moment later, so that an app that is just opening can say so first. The tries go on counting, so the two never fight for long.
        h.after(400, function()
            if jump or waiting or missed or t.paused or l.gone or win.front then return end
            log("covered again after %.1f s", now() - l.at)
            jump = l.jump; jump.ready, jump.asked = now(), now()
            look(jump)
        end)
        doubted = l
    end
    -- An app has closed and our page simply shows again. Often Amazon's home opens next, and then the coming back above counts, not this
    local again = 0
    function t.uncovered()
        again = again + 1
        local mine = again
        h.after(SETTLE * 1000, function() if mine == again and win.front and not t.unsettled() then log("in front again, and nothing else came"); h.stays() end end)
    end
    function t.hidden() again = again + 1 end           -- covered, or the Kindle is locked
    function t.locked() again = again + 1; if jump then jump.cleaned = true end end
    function t.unsettled() return jump ~= nil or waiting or missed end
    function t.unblocked(unlocked)                      -- unlocked, or the computer has given the drive back
        if missed and not h.locked and not h.drive then
            if h.switched_off() then log("DESKTOP_OFF found: the home ends"); return h.quit() end
            start("nothing is in the way any more", true)
            if jump and unlocked then jump.cleaned = true end
        end
    end
    function t.other_app()                              -- something else is opening: stay out of its way
        if landed then landed.gone = true end
        if doubted then doubted.gone = true end
        jump, landed, waiting, missed, early = nil, nil, false, false, false
    end
    function t.asked_for(why, ready, last)              -- a tap in the library, or the start. The launcher ends now, and Amazon's home opens once more over us
        t.paused, t.wanted = false, true; os.remove(h.paused_file)
        if last and win.widget then request = last end   -- it is just being shown for the first time
        start(why, ready, last)
    end
    function t.pause()
        t.other_app(); t.paused = true
        local f = io.open(h.paused_file, "w"); if f then f:close() end
    end
    return t
end
return front
