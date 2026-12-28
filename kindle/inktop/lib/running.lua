-- Runs a script and keeps what it says. Used by Files' actions and by saved commands.
local kindle = require("kindle")
local running = {}
local MOST = 2 * 1048576                    -- bytes of output; /tmp is small
-- o: ui, script, arguments, folder, answer, done(code, output). Returns a function that stops it, with everything it started.
function running.start(o)
    local base = kindle.here .. "/run." .. require("ffi").C.getpid()
    local script, output = base .. ".sh", base .. ".out"
    local text = kindle.read(o.script)      -- a copy: the drive must not be held open by the script itself
    if not text or not kindle.write(script, text) then o.done(-1, "The script could not be read."); return function() end end
    kindle.write(output, "")
    local argv = { "env", "INKTOP_ANSWER=" .. (o.answer or ""), "INKTOP_RUN=" .. kindle.here, "sh", "-c", 'exec "$@" > "$0" 2>&1', output, "sh", script }
    for _, a in ipairs(o.arguments or {}) do argv[#argv + 1] = a end
    local over, why = false, nil
    local pid
    pid = kindle.change(argv, function(code)
        over = true
        local said = kindle.read(output, 200000) or ""
        os.remove(script); os.remove(output)
        if why then code = -1; said = why .. (said ~= "" and "\n\n" .. said or "") end
        o.done(code, said)
    end, o.folder)
    if not pid then o.done(-1, "The script could not be started."); return function() end end
    local function stop(reason) if not over and not why then why = reason or "Stopped."; kindle.stop(pid) end end
    local function look()                   -- endless output would fill /tmp
        if over then return end
        local f = io.open(output, "rb"); local size = f and f:seek("end") or 0; if f then f:close() end
        if size > MOST then stop("Stopped: it wrote too much.") else o.ui.after(1000, look) end
    end
    o.ui.after(1000, look)
    return stop
end
function running.last_line(text) return text:match("([^\n]*%S[^\n]*)%s*$") end
return running
