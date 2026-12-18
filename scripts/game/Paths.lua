-- Maps logical asset folder names to their real paths in the pack.
local Paths = {}

-- The one table that knows where each asset folder physically lives.
Paths.DIR = {
    HOME         = "",
    Audio        = "asset/Audio",
    Effect       = "asset/Effect",
    Effects      = "asset/Effect",
    Hero         = "asset/Hero",
    Element      = "asset/Hero",
    Font         = "asset/Font",
    Fonts        = "asset/Font",
    Maps         = "asset/Maps",
    Tiles        = "asset/Maps",
    Tower        = "asset/Maps/Tower",
    UI           = "asset/UI",
    Background   = "asset/UI/Background",
    GameMode     = "asset/UI/GameMode",
    HeroHalf     = "asset/UI/HeroHalf",
    HeroHead     = "asset/UI/HeroHead",
    Ougis        = "asset/UI/Ougis",
    Ougis2       = "asset/UI/Ougis",
    InBattle     = "asset/UI/InBattle",
    Logo         = "asset/UI/Logo",
    MainMenu     = "asset/UI/MainMenu",
    Menu         = "asset/UI/MainMenu",
    Panel        = "asset/UI/Panel",
    Plist        = "asset/UI/Plist",
    Report       = "asset/UI/Report",
    SelectButton = "asset/UI/SelectButton",
    SelectLayer  = "asset/UI/SelectLayer",
    Select       = "asset/UI/SelectLayer",
    Record       = "asset/UI/Record",
    Result       = "asset/UI/Logo",
}

Paths.ORDER = {
    "HOME", "Audio", "Effect", "Hero", "Font", "Maps", "Tower",
    "UI", "Background", "GameMode", "HeroHalf", "HeroHead",
    "Ougis", "InBattle", "Logo", "MainMenu", "Plist",
    "Record", "Report", "SelectButton", "SelectLayer",
}

local function join(base, rest)
    if rest == nil or rest == "" then return base end
    if base == "" then return rest end
    return base .. "/" .. rest
end

function Paths.get(alias, rest)
    local base = Paths.DIR[alias]
    if base == nil then return rest end
    return join(base, rest)
end

function Paths.expand(s)
    if type(s) ~= "string" then return s end
    local alias, rest = s:match("^%$([%w_]+)(.*)$")
    if alias and Paths.DIR[alias] ~= nil then
        rest = (rest or ""):gsub("^/", "")
        if rest == "" then return Paths.DIR[alias] end
        return join(Paths.DIR[alias], rest)
    end
    return s
end

local LEGACY_FILES = {
    ["blue_bg.png"] = "asset/UI/Background/blue_bg.png",
    ["red_bg.png"] = "asset/UI/Background/red_bg.png",
    ["logo.png"] = "asset/UI/Logo/logo.png",
    ["push_start.png"] = "asset/UI/Logo/push_start.png",
    ["zakume.png"] = "asset/UI/Logo/zakume.png",

    ["xianzun.png"] = "asset/UI/Logo/xianzun.png",
    ["menu_bar2.png"] = "asset/UI/MainMenu/menu_bar2.png",
    ["menu_bar3.png"] = "asset/UI/MainMenu/menu_bar3.png",
    ["menu.txt"] = "asset/UI/MainMenu/menu.txt",
    ["credits.txt"] = "asset/UI/MainMenu/credits.txt",
    ["select.txt"] = "asset/UI/SelectLayer/select.txt",
    ["titles.txt"] = "asset/UI/titles.txt",
    ["names.txt"] = "asset/UI/Report/names.txt",
    ["labels.txt"] = "asset/UI/Record/labels.txt",
    ["Gears.plist"] = "asset/UI/Plist/Gears.plist",
    ["Map.plist"] = "asset/UI/Plist/Map.plist",
    ["NamePlate.plist"] = "asset/UI/Plist/NamePlate.plist",
    ["Ougis.plist"] = "asset/UI/Plist/Ougis.plist",
}

local function legacyGroup(group, file)
    local name = file:match("([^/]+)$") or file
    if group == "Ougis2" then
        return "asset/UI/Ougis/" .. name:gsub("_CutIn%.png$", ".png")
    end
    if group == "Select" then
        if name:sub(-9) == "_half.png" then
            return "asset/UI/HeroHalf/" .. name:gsub("_half%.png$", ".png")
        end
        if name:sub(-11) == "_select.png" then
            return "asset/UI/SelectButton/" .. name:gsub("_select%.png$", ".png")
        end
        if name:sub(-9) == "_font.png" or name:find("_label", 1, true) then
            return "asset/UI/Record/labels.txt"
        end
        if name == "team_bg.png" then return "asset/UI/Background/" .. file end
        return "asset/UI/SelectLayer/" .. file
    end
    if group == "UI" then
        if name:sub(-11) == "_avator.png" then
            return "asset/UI/HeroHead/" .. name:gsub("_avator%.png$", ".png")
        end
        if name:sub(-10) == "_small.png" then return "asset/UI/Report/" .. file end
        if name:find("_bg", 1, true) or name == "gearbg.png" then
            return "asset/UI/Background/" .. file
        end
        return "asset/UI/InBattle/" .. file
    end
    if group == "Menu" then
        if name == "cloud.png" then return "asset/UI/Logo/" .. file end
        if name == "fb.png" or name == "ms.png" or name == "cd.png"
            or name == "ex.png"
            or name == "freebattle.png" or name == "watchmode.png"
            or name == "settings.png" or name == "credits.png"
            or name == "exit.png"
            or (name:find("_bg", 1, true) and name ~= "confirm_bg.png") then
            return "asset/UI/Background/" .. file
        end
        if name:find("_title.png", 1, true)
            and name ~= "confirm_title.png" and name ~= "hcmode_title.png" then
            return "asset/UI/Logo/" .. file
        end
        return "asset/UI/MainMenu/" .. file
    end
    if group == "Record" then
        if name:find("_full", 1, true) then
            return "asset/UI/Record/"
                .. name:gsub("_full2%.png$", "2.png"):gsub("_full%.png$", ".png")
        end
        if name:find("_label", 1, true) or name == "fenglabel.png" then
            return "asset/UI/Record/labels.txt"
        end
        if name:find("_bg", 1, true) then return "asset/UI/Background/" .. file end
        return "asset/UI/SelectLayer/" .. file
    end
    if group == "Result" then
        if name:sub(-10) == "_small.png" then return "asset/UI/Report/" .. file end
        if name:find("_bg", 1, true) then return "asset/UI/Background/" .. file end
        if name:sub(1, 7) == "result_" or name:sub(1, 6) == "small_" then
            return "asset/UI/Logo/" .. file
        end
        return "asset/UI/MainMenu/" .. file
    end
    return nil
end

function Paths.normalize(rel)
    if type(rel) ~= "string" then return rel end
    if rel:sub(1, 1) == "$" then return Paths.expand(rel) end
    if LEGACY_FILES[rel] then return LEGACY_FILES[rel] end
    local group, file = rel:match("^assets/([%w]+)/(.+)$")
    if not group then group, file = rel:match("^Asset/([%w]+)/(.+)$") end
    if group then
        local moved = legacyGroup(group, file)
        if moved then return moved end
    end

    local first, alias, rest = rel:match("^([^/]+)/([%w_]+)/(.+)$")
    if alias and alias ~= "HOME" and Paths.DIR[alias] ~= nil
        and Paths.DIR[first] == nil then
        return join(Paths.DIR[alias], rest)
    end
    local a2, r2 = rel:match("^([%w_]+)/(.+)$")
    if a2 and a2 ~= "HOME" and Paths.DIR[a2] ~= nil then
        return join(Paths.DIR[a2], r2)
    end
    return rel
end

local function fileUtils()
    if not (ax and ax.FileUtils and ax.FileUtils.getInstance) then
        return nil
    end

    local ok, fu = pcall(function() return ax.FileUtils:getInstance() end)
    if ok then return fu end
    return nil
end

function Paths.install()
    local fu = fileUtils()
    if not fu or type(fu.addSearchPath) ~= "function"
        or type(fu.fullPathForFilename) ~= "function" then
        print("[ReEngine] paths: FileUtils search-path surface unavailable - resolver-only mode")
        return false
    end
    local root = re_assets_root()
    local existing = {}
    if type(fu.getSearchPaths) == "function" then
        local ok, paths = pcall(function() return fu:getSearchPaths() end)
        if ok and type(paths) == "table" then
            for _, p in ipairs(paths) do
                if type(p) == "string" then
                    existing[(p:gsub("/$", ""))] = true
                end
            end
        end
    end
    local added, seenTop = {}, {}
    for _, alias in ipairs(Paths.ORDER) do
        local phys = Paths.DIR[alias]
        if phys and phys ~= "" then
            local top = phys:match("^([^/]+)")
            if top and not seenTop[top] then
                seenTop[top] = true
                local abs = root .. "/" .. top
                if not existing[abs] then
                    fu:addSearchPath(abs, false)
                    added[#added + 1] = abs
                end
            end
        end
    end
    if type(fu.purgeCachedEntries) == "function" then
        pcall(function() fu:purgeCachedEntries() end)
    end
    if #added > 0 then
        print("[ReEngine] paths: search fallback registered: "
            .. table.concat(added, ", "))
    else
        print("[ReEngine] paths: search fallbacks already registered")
    end
    return true
end

local function dirExists(abs)
    local fu = fileUtils()
    if fu and type(fu.isDirectoryExist) == "function" then
        local ok, res = pcall(function() return fu:isDirectoryExist(abs) end)
        if ok then return res and true or false end
    end
    if re_list_dir then
        local ok, entries = pcall(re_list_dir, abs)
        if ok and type(entries) == "table" then return #entries > 0 end
    end
    return false
end

function Paths.verify()
    local root = re_assets_root()
    local missing = 0
    for _, alias in ipairs(Paths.ORDER) do
        local phys = Paths.DIR[alias]
        local shown = (phys == "") and "." or phys
        local abs = (phys == "") and root or (root .. "/" .. phys)
        local ok = dirExists(abs)
        if not ok then missing = missing + 1 end
        print(string.format("[ReEngine] paths: %s -> %s %s",
            alias, shown, ok and "OK" or "MISSING"))
        if not ok then
            print("[ReEngine] WARNING paths: alias " .. alias
                .. " points at " .. shown
                .. ", which does not exist under " .. root)
        end
    end
    print(string.format("[ReEngine] paths: %d aliases checked, %d missing",
        #Paths.ORDER, missing))
    return missing
end

local heroDirCache = {}

local function fileThere(rel)
    if not re_assets_root then return false end
    local f = io.open(re_assets_root() .. "/" .. rel, "rb")
    if f then f:close() return true end
    return false
end

function Paths.heroDir(name)
    if type(name) ~= "string" or name == "" then
        return Paths.get("Hero")
    end
    if heroDirCache[name] then return heroDirCache[name] end
    local top = Paths.get("Hero", name)
    local sub = Paths.get("Hero", "AdditionalCharacter/" .. name)
    local found = nil
    for _, dir in ipairs({ top, sub }) do
        if fileThere(dir .. "/" .. name .. ".xml")
            or fileThere(dir .. "/" .. name .. ".plist") then
            found = dir
            break
        end
    end
    if found then heroDirCache[name] = found end
    return found or top
end

function Paths.forgetHeroDirs()
    heroDirCache = {}
end

return Paths
