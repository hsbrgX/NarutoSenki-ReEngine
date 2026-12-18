-- The one place scripts distinguish Windows from Android/Unix.
local Platform = {}

function Platform.detect(separator, rootPath, osEnv)
    if separator == "\\" then return true end
    if separator == "/" then return false end
    if type(rootPath) == "string"
        and (rootPath:match("^%a:[/\\]") or rootPath:sub(1, 2) == "\\\\") then
        return true
    end
    return osEnv == "Windows_NT"
end

local cachedWindows = nil

function Platform.isWindows()
    if cachedWindows ~= nil then return cachedWindows end
    local separator = nil
    if package and type(package.config) == "string" then
        separator = package.config:sub(1, 1)
    end
    local rootPath = nil
    if re_assets_root then
        local ok, value = pcall(re_assets_root)
        if ok then rootPath = value end
    end
    local osEnv = nil
    if os.getenv then
        local ok, value = pcall(os.getenv, "OS")
        if ok then osEnv = value end
    end
    cachedWindows = Platform.detect(separator, rootPath, osEnv)
    return cachedWindows
end

function Platform.isAbsolutePath(path)
    if type(path) ~= "string" then return false end
    local first = path:sub(1, 1)
    if first == "/" or first == "\\" then return true end
    return path:match("^%a:[/\\]") ~= nil
end

local function windowsPath(path)
    local win = path:gsub("/", "\\"):gsub('"', "")
    while #win > 3 and win:sub(-1) == "\\" do
        win = win:sub(1, -2)
    end
    return win
end

function Platform.mkdirCommand(path, isWindows)
    if type(path) ~= "string" or path == "" then return nil end
    if isWindows == nil then isWindows = Platform.isWindows() end
    if isWindows then
        return 'mkdir "' .. windowsPath(path) .. '" 2>nul'
    end
    return 'mkdir -p "' .. path .. '"'
end

function Platform.existsCommand(path)
    if type(path) ~= "string" or path == "" then return nil end
    return 'if exist "' .. windowsPath(path)
        .. '" (exit /b 0) else (exit /b 1)'
end

local function commandSucceeded(...)
    local first = ...
    return first == true or first == 0
end

function Platform.mkdir(path, isWindows)
    local command = Platform.mkdirCommand(path, isWindows)
    if not command then return false end
    local ok, result, kind, code = pcall(os.execute, command)
    if not ok then return false end
    return commandSucceeded(result, kind, code)
end

function Platform.exists(path, isWindows)
    if type(path) ~= "string" or path == "" then return false end
    local file = io.open(path, "rb")
    if file then file:close() return true end
    if ax and ax.FileUtils and ax.FileUtils.getInstance then
        local ok, found = pcall(function()
            local fu = ax.FileUtils:getInstance()
            if fu and type(fu.isDirectoryExist) == "function"
                and fu:isDirectoryExist(path) then
                return true
            end
            if fu and type(fu.isFileExist) == "function"
                and fu:isFileExist(path) then
                return true
            end
            return false
        end)
        if ok and found then return true end
    end
    if isWindows == nil then isWindows = Platform.isWindows() end
    if isWindows then
        local ok, result, kind, code = pcall(os.execute,
            Platform.existsCommand(path))
        if not ok then return false end
        return commandSucceeded(result, kind, code)
    end
    return os.rename(path, path) and true or false
end

return Platform
