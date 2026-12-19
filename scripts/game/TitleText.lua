-- Editable TTF screen titles and mode labels (titles.txt).
local Paths = require "game.Paths"
local Util = require "game.util"

local TitleText = {}

TitleText.DEFAULT_FONT = Paths.get("Font", "Minaisgone.ttf")
TitleText.FALLBACK_FONTS = {
    Paths.get("Font", "Menu.ttf"),
    Paths.get("Font", "report.ttf"),
}
TitleText.TITLE_SIZE = 20
TitleText.MODE_SIZE = 20
TitleText.POPUP_SIZE = 22
TitleText.TITLE_X = 12

local DEFAULTS = {
    font = TitleText.DEFAULT_FONT,
    titleSize = tostring(TitleText.TITLE_SIZE),
    modeSize = tostring(TitleText.MODE_SIZE),
    popupSize = tostring(TitleText.POPUP_SIZE),
    titleX = tostring(TitleText.TITLE_X),
    color = "255,255,255",
    modeColor = "255,255,255",
    popupColor = "255,220,80",
    confirmColor = "205,95,95",

    mainMenu = "MAIN MENU",
    training = "TRAINING",
    staff = "STAFF",
    pause = "PAUSE",
    record = "RECORD",
    result = "RESULT",
    loading = "JOIN THE BATTLE",
    statistics = "STATISTICS",
    confirm = "Do you confirm?",
    selectMode = "Select\n  Mode",
    selectMap = "SELECT MAP",

    selectStage = "Select\n  Stage",
    selectCharacter = "Select\n  Character",
    watchTeamSize = "WATCH MODE - TEAM SIZE",

    ["mode.vs1"] = "1 VS 1",
    ["mode.vs2"] = "2 VS 2",
    ["mode.vs3"] = "3 VS 3",
    ["mode.vs4"] = "4 VS 4",
    ["mode.vs5"] = "5 VS 5",
    ["mode.testing"] = "TESTER",
    ["mode.hardcore"] = "HARDCORE",
    ["mode.watch"] = "WATCH MODE",
    ["mode.endless"] = "ENDLESS",
    ["mode.min5"] = "5 MIN",
    ["mode.min10"] = "10 MIN",
    ["mode.min20"] = "20 MIN",
    ["mode.min30"] = "30 MIN",
    ["mode.unlimited"] = "UNLIMITED",
    ["mode.start"] = "START",
    ["mode.next"] = "NEXT",
    ["mode.back"] = "BACK",
    ["mode.respawnDefault"] = "RESPAWN DEFAULT",
    ["mode.respawn5"] = "RESPAWN 5 SEC",
    ["mode.respawnInstant"] = "INSTANT RESPAWN",
    ["mode.cancel"] = "CANCEL",

    selectEndless = "ENDLESS {vs}",
    selectWatch = "WATCH MODE {vs}",
    selectWatchEndless = "WATCH ENDLESS {vs}",
    selectTesting = "TESTER MODE",
    selectHardcore = "HARDCORE MODE",
}

local values = nil
local loaded = false
local resolvedFont = nil
local fontResolved = false

local function trim(s)
    return (s or ""):match("^%s*(.-)%s*$") or ""
end

function TitleText.loadFromText(text)
    values = {}
    local count = 0
    for line in (text or ""):gmatch("[^\r\n]+") do
        line = trim(line)
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local k, v = line:match("^([^=]+)=(.+)$")
            if k and v then
                k, v = trim(k), trim(v)
                if k ~= "" and v ~= "" then
                    values[k] = v:gsub("\\n", "\n")
                    count = count + 1
                end
            end
        end
    end
    loaded = true
    resolvedFont = nil
    fontResolved = false
    return values, count
end

function TitleText.load()
    if loaded then return values end
    loaded = true
    local text = Util.readText("asset/UI/titles.txt")
    if not text then
        print("[ReEngine] title text: titles.txt not found, using built-in titles")
        values = {}
        return values
    end
    local _, count = TitleText.loadFromText(text)
    print(string.format("[ReEngine] title text: %d entries from titles.txt", count))
    return values
end

local function get(key)
    if not loaded then TitleText.load() end
    return (values and values[key]) or DEFAULTS[key]
end

function TitleText.text(key)
    return get(key) or key
end

function TitleText.titleX()
    local n = tonumber(get("titleX"))
    if n and n >= 0 and n <= 160 then return n end
    return TitleText.TITLE_X
end

local function getNumber(key, fallback)
    local n = tonumber(get(key))
    if n and n >= 8 and n <= 72 then return n end
    return fallback
end

local function clampByte(n)
    n = math.floor((tonumber(n) or 0) + 0.5)
    if n < 0 then return 0 end
    if n > 255 then return 255 end
    return n
end

local function parseColor(raw, fallback)
    raw = trim(raw or ""):lower()
    local named = {
        white = { 255, 255, 255, 255 },
        black = { 0, 0, 0, 255 },
        gold = { 255, 220, 80, 255 },
    }
    if named[raw] then return named[raw] end
    local parts = {}
    for p in raw:gmatch("[^,]+") do
        parts[#parts + 1] = tonumber(trim(p))
    end
    if #parts >= 3 and parts[1] and parts[2] and parts[3] then
        return {
            clampByte(parts[1]), clampByte(parts[2]),
            clampByte(parts[3]),
            parts[4] and clampByte(parts[4]) or 255,
        }
    end
    return fallback
end

local function style(kind)
    if kind == "mode" then
        return getNumber("modeSize", TitleText.MODE_SIZE),
            parseColor(get("modeColor"), { 255, 255, 255, 255 })
    elseif kind == "popup" then
        return getNumber("popupSize", TitleText.POPUP_SIZE),
            parseColor(get("popupColor"), { 255, 220, 80, 255 })
    elseif kind == "confirm" then
        return getNumber("popupSize", TitleText.POPUP_SIZE),
            parseColor(get("confirmColor"), { 205, 95, 95, 255 })
    end
    return getNumber("titleSize", TitleText.TITLE_SIZE),
        parseColor(get("color"), { 255, 255, 255, 255 })
end

function TitleText.resolveFont()
    if fontResolved then return resolvedFont end
    fontResolved = true
    local seen, candidates = {}, {}
    local function addCandidate(path)
        if type(path) ~= "string" or path == "" then return end
        local norm = Paths.normalize(path)
        if norm and not seen[norm] then
            seen[norm] = true
            candidates[#candidates + 1] = norm
        end
    end
    addCandidate(get("font"))
    addCandidate(TitleText.DEFAULT_FONT)
    for _, path in ipairs(TitleText.FALLBACK_FONTS) do
        addCandidate(path)
    end
    for _, path in ipairs(candidates) do
        if Util.fileExists(path) then
            resolvedFont = path
            print("[ReEngine] title font: " .. path)
            return resolvedFont
        end
    end
    resolvedFont = nil
    print("[ReEngine] title font: no TTF found, PNG/bitmap fallback")
    return nil
end

local function tryTtf(text, font, size)
    local label = nil
    pcall(function()
        label = ax.Label:createWithTTF(text or "", font, size)
    end)
    return label
end

local function toSDF(label)
    if not label or not label.getTTFConfig or not label.setTTFConfig then return end
    pcall(function()
        local cfg = label:getTTFConfig()
        if type(cfg) ~= "table" then return end
        cfg.distanceFieldEnabled = true
        cfg.outlineSize = 0
        label:setTTFConfig(cfg)
    end)
end

function TitleText.labelText(text, kind)
    local font = TitleText.resolveFont()
    if not font then return nil end
    local size, color = style(kind)
    local label = tryTtf(text, font, size)
    if not label and Util.path(font) ~= font then
        label = tryTtf(text, Util.path(font), size)
    end
    if not label then return nil end
    toSDF(label)
    label:setTextColor(ax.c4b(color[1], color[2], color[3], color[4]))
    label._titleKind = kind or "title"
    label._titleText = text
    return label
end

function TitleText.label(key, kind)
    local label = TitleText.labelText(TitleText.text(key), kind)
    if label then label._titleKey = key end
    return label
end

function TitleText.selectTitle(mode)
    mode = mode or {}
    local kind = mode.kind
    if kind == "testing" then return TitleText.text("selectTesting") end
    if kind == "hardcore" then return TitleText.text("selectHardcore") end
    if kind == "vs" or kind == "autoplay" then
        local n = math.floor(tonumber(mode.teamSize) or 3)
        if n < 1 then n = 1 end
        if n > 5 then n = 5 end
        local vs = TitleText.text("mode.vs" .. n)
        local key = nil
        if kind == "vs" and mode.endless then
            key = "selectEndless"
        elseif kind == "autoplay" and mode.endless then
            key = "selectWatchEndless"
        elseif kind == "autoplay" then
            key = "selectWatch"
        end
        if not key then return vs end
        local template = TitleText.text(key)
        if not template:find("{vs}", 1, true) then

            return template .. " " .. vs
        end
        return (template:gsub("{vs}", function() return vs end))
    end
    return TitleText.text("training")
end

local function brushFont()
    for _, path in ipairs({ Paths.get("Font", "LeviBrush.ttf"),
            TitleText.resolveFont() }) do
        if path and Util.fileExists(path) then return path end
    end
    return nil
end

local function brushLabelText(text, size, color)
    local font = brushFont()
    if not font then return nil end
    local label = tryTtf(text, font, size or 30)
    if not label and Util.path(font) ~= font then
        label = tryTtf(text, Util.path(font), size or 30)
    end
    if not label then return nil end
    toSDF(label)
    local c = color or { 255, 255, 255, 255 }
    label:setTextColor(ax.c4b(c[1], c[2], c[3], c[4] or 255))
    return label
end

function TitleText.brushLabel(key, size, color)
    local label = brushLabelText(TitleText.text(key), size, color)
    if label then label._titleKey = key end
    return label
end

-- Storm-style two-line select title: first word on top, the rest
-- below and shifted right ("Select" / "  Mode"). Normalised here
-- so an older one-line titles.txt entry ("SELECT MODE",
-- "Select Stage") still stacks instead of running on one line.
function TitleText.stackedText(key)
    local raw = TitleText.text(key):gsub("%s+", " ")
    raw = trim(raw)
    local first, rest = raw:match("^(%S+)%s+(.+)$")
    if not first then return raw end
    local function titleCase(word)
        if word == word:upper() and word ~= word:lower() then
            return word:sub(1, 1):upper() .. word:sub(2):lower()
        end
        return word
    end
    local lines = {}
    for word in (first .. " " .. rest):gmatch("%S+") do
        lines[#lines + 1] = titleCase(word)
    end
    first = lines[1]
    table.remove(lines, 1)
    return first .. "\n  " .. table.concat(lines, " ")
end

-- Two brush labels in one container so the line pitch and the
-- second line's shift are exact, whatever the font's own line
-- height is. Origin is bottom-left like a label's; callers seat
-- it with the same anchor/position calls as a single label.
function TitleText.stackedTitle(key, size, color)
    size = size or 30
    local text = TitleText.stackedText(key)
    local line1, line2 = text:match("^([^\n]+)\n(.+)$")
    if not line1 then
        local label = brushLabelText(text, size, color)
        if label then label._titleKey = key end
        return label
    end
    local top = brushLabelText(line1, size, color)
    local bottom = brushLabelText(trim(line2), size, color)
    if not top or not bottom then return nil end
    local pitch = size * 0.92
    local indent = size * 0.45
    local height = pitch + size
    local function lineWidth(label)
        local ok, s = pcall(function()
            return label:getContentSize()
        end)
        return (ok and s and s.width) or 0
    end
    local width = math.max(lineWidth(top),
        indent + lineWidth(bottom))
    local node = ax.Node:create()
    node:setContentSize(ax.size(width, height))
    top:setAnchorPoint(ax.p(0, 1))
    top:setPosition(0, height)
    node:addChild(top, 1)
    bottom:setAnchorPoint(ax.p(0, 1))
    bottom:setPosition(indent, height - pitch)
    node:addChild(bottom, 1)
    node._titleKey = key
    node._stackedText = text
    node._stackedLines = { top, bottom }
    node._stackedWidth = width
    node._stackedHeight = height
    return node
end

return TitleText
