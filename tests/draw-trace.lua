-- For tests/test-draw.py: the usual trace (INKTOP_DRAW_REAL_TRACE), and with INKTOP_DRAW_DRIVER=<file> a stand-in for the Kindle's screen driver that writes each request
-- of the Draw Test there: number, left, top, width, height, waveform, mode, flags. The laptop has no e-ink screen, so only the asking can be checked.
return function(ui)
    dofile(os.getenv("INKTOP_DRAW_REAL_TRACE"))(ui)
    local file = os.getenv("INKTOP_DRAW_DRIVER")
    if not file then return end
    ui.test_driver = {
        open = function() return { w = 1072, h = 1448 } end,
        send = function(_, number, r)
            local f = io.open(file, "a")
            f:write(string.format("%x %d %d %d %d %d %d %d\n", number, r.left, r.top, r.width, r.height, r.waveform, r.mode, r.flags)); f:close()
        end,
        close = function() end,
    }
end
