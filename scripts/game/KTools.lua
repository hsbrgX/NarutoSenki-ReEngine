-- Persistent record store and user settings.
local Util = require "game.util"
local Platform = require "game.Platform"
local Paths = require "game.Paths"

local KTools = {}

local ud = nil
local function userDefault()
    if ud then return ud end
    local ok, inst = pcall(function() return ax.UserDefault:getInstance() end)
    if ok and inst then ud = inst end
    return ud
end

function KTools.getBool(key, defaultValue)
    local u = userDefault()
    if u then
        local ok, v = pcall(function() return u:getBoolForKey(key, defaultValue) end)
        if ok then return v end
    end
    return defaultValue
end

function KTools.setBool(key, value)
    local u = userDefault()
    if u then pcall(function() u:setBoolForKey(key, value); u:flush() end) end
end

function KTools.getString(key, defaultValue)
    local u = userDefault()
    if u then
        local ok, v = pcall(function() return u:getStringForKey(key, defaultValue) end)
        if ok then return v end
    end
    return defaultValue
end

function KTools.setString(key, value)
    local u = userDefault()
    if u then pcall(function() u:setStringForKey(key, value); u:flush() end) end
end

-- Writes default settings only for keys that are not set yet.
function KTools.initSaveDefaults()
    if not KTools.getBool("isHavingSave", false) then
        KTools.setBool("isHavingSave", true)
    end
end

function KTools.isVoice()
    return true
end

function KTools.isBGM()
    return true
end

local store = nil

local function storePath()
    return Util.root() .. "/save/record.txt"
end

-- Loads the persistent record store; a missing/corrupt file starts empty.
local function loadStore()
    if store then return store end
    store = { coin = 0, chars = {} }
    local f = io.open(storePath(), "rb")
    if f then
        local text = f:read("*a")
        f:close()
        for line in (text or ""):gmatch("[^\r\n]+") do
            local k, v = line:match("^([^=]*)=(.*)$")
            if k == "coin" then
                store.coin = tonumber(v) or 0
            elseif k and k:sub(1, 5) == "char:" then
                local name, field = k:sub(6):match("^(.-)%.(%w+)$")
                if name and field then
                    store.chars[name] = store.chars[name] or {}
                    store.chars[name][field] = v
                end
            end
        end
    end
    return store
end

local function saveStore()
    local s = loadStore()
    Platform.mkdir(Util.root() .. "/save")
    local f = io.open(storePath(), "wb")
    if not f then return end
    f:write("coin=" .. tostring(s.coin) .. "\n")
    local names = {}
    for name in pairs(s.chars) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local c = s.chars[name]
        if c.column1 then f:write("char:" .. name .. ".column1=" .. c.column1 .. "\n") end
        if c.column3 then f:write("char:" .. name .. ".column3=" .. c.column3 .. "\n") end
    end
    f:close()
end

function KTools.getCoin()
    return loadStore().coin
end

function KTools.setCoin(value)
    loadStore().coin = math.floor(tonumber(value) or 0)
    saveStore()
end

function KTools.getCharRecord(name)
    local c = loadStore().chars[name]
    if not c then return {} end
    return { column1 = c.column1, column3 = c.column3 }
end

function KTools.setCharRecord(name, column1, column3)
    local s = loadStore()
    s.chars[name] = s.chars[name] or {}
    if column1 ~= nil then s.chars[name].column1 = tostring(column1) end
    if column3 ~= nil then s.chars[name].column3 = tostring(column3) end
    saveStore()
end

function KTools.initDB()
    loadStore()
    saveStore()
end

local oggFolders = {}
function KTools.prepareFileOGG(name)
    if oggFolders[name] then return end
    oggFolders[name] = true
    if re_list_dir then

        pcall(function() re_list_dir(Util.path(Paths.get("Audio", name))) end)
    end
end

return KTools
