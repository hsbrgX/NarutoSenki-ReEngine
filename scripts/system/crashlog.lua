-- Session/crash logging; must be required before any other module.
local CrashLog = {}

local unpack = table.unpack or unpack
local function pack(...)
    return { n = select("#", ...), ... }
end

local native_log = rawget(_G, "relog")
local native_err = rawget(_G, "re_write_lua_error")
local native_print = print

function CrashLog.print_native(...)
    return native_print(...)
end
print_native = CrashLog.print_native

if native_log then
    print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do
            parts[#parts + 1] = tostring(select(i, ...))
        end
        native_log(table.concat(parts, " "))
    end
end

local function report(message, traceback)
    if native_err then
        native_err(tostring(message), traceback or "")
    else
        native_print("LUA ERROR: " .. tostring(message))
        if traceback then native_print(traceback) end
    end
end

local function handler(err)
    return debug.traceback(tostring(err), 2)
end

function CrashLog.run(fn, ...)
    local args = pack(...)
    local results = pack(xpcall(function() return fn(unpack(args, 1, args.n)) end, handler))
    if results[1] then
        return true, unpack(results, 2, results.n)
    end

    local text = tostring(results[2])
    local msg, tb = text:match("^(.-)\n(stack traceback:.*)$")

    CrashLog.lastError = msg or text
    report(msg or text, tb or text)
    return false
end

function CrashLog.guard(fn)
    return function(...)
        local ok = CrashLog.run(fn, ...)
        return ok
    end
end

function CrashLog.log(...)
    if native_log then
        local parts = {}
        for i = 1, select("#", ...) do
            parts[#parts + 1] = tostring(select(i, ...))
        end
        native_log(table.concat(parts, " "))
    else
        native_print(...)
    end
end

_G.CrashLog = CrashLog
return CrashLog
