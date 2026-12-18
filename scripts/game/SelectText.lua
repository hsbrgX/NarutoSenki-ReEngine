-- TTF character names for character-select previews.
local Paths = require "game.Paths"
local Util = require "game.util"

local SelectText = {}

SelectText.DEFAULT_FONT = Paths.get("Font", "LeviBrush.ttf")
SelectText.FALLBACK_FONTS = {
    Paths.get("Font", "Menu.ttf"),
    Paths.get("Font", "report.ttf"),
}
SelectText.FONT_SIZE = 36
SelectText.MAX_WIDTH = 200
SelectText.Y = 22
SelectText.COLOR = { 255, 255, 255, 255 }
SelectText.OUTLINE_COLOR = { 0, 0, 0, 255 }
SelectText.OUTLINE_SIZE = 0
SelectText.GLOW_RADIUS = 2
SelectText.BRUSH = "asset/UI/MainMenu/brush.png"
SelectText.BRUSH_H = 42
SelectText.BRUSH_PAD_X = 18
SelectText.BRUSH_WIPE = 0.25
SelectText.BRUSH_Y_OFFSET = 4
SelectText.BRUSH_COLOR = { 0, 0, 0, 255 }

local DEFAULTS = {
    font = SelectText.DEFAULT_FONT,
    fontSize = tostring(SelectText.FONT_SIZE),
    color = "255,255,255",
    glowRadius = tostring(SelectText.GLOW_RADIUS),
    brush = SelectText.BRUSH,
    brushColor = "0,0,0",
    brushH = tostring(SelectText.BRUSH_H),
    brushPadX = tostring(SelectText.BRUSH_PAD_X),
    brushWipe = tostring(SelectText.BRUSH_WIPE),
    brushYOffset = tostring(SelectText.BRUSH_Y_OFFSET),
    maxWidth = tostring(SelectText.MAX_WIDTH),
    y = tostring(SelectText.Y),
}

local DEFAULT_NAMES = {
    Naruto = "Naruto", Sakura = "Sakura", Sai = "Sai",
    Kakashi = "Kakashi", Shikamaru = "Shikamaru", Ino = "Ino",
    Choji = "Choji", Asuma = "Asuma", Kiba = "Kiba",
    Hinata = "Hinata", Shino = "Shino", Neji = "Neji",
    Tenten = "Tenten", Lee = "Rock Lee",
    Tobirama = "Tobirama", Hiruzen = "Hiruzen", Minato = "Minato",
    Jiraiya = "Jiraiya", Tsunade = "Tsunade",
    Deidara = "Deidara",
    Kakuzu = "Kakuzu", Hidan = "Hidan", Tobi = "Tobi",
    Konan = "Konan", Itachi = "Itachi",
    Kisame = "Kisame", Sasuke = "Sasuke", Karin = "Karin",
    Suigetsu = "Suigetsu", Jugo = "Jugo", Gaara = "Gaara",
    Kankuro = "Kankuro", Chiyo = "Chiyo",
}

local values = nil
local loaded = false
local resolvedFont = nil
local fontResolved = false

local function trim(s)
    return (s or ""):match("^%s*(.-)%s*$") or ""
end

function SelectText.loadFromText(text)
    values = {}
    local count = 0
    for line in (text or ""):gmatch("[^\r\n]+") do
        line = trim(line)
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local k, v = line:match("^([^=]+)=(.+)$")
            if k and v then
                k, v = trim(k), trim(v)
                if k ~= "" and v ~= "" then
                    values[k] = v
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

function SelectText.load()
    if loaded then return values end
    loaded = true
    local text = Util.readText("asset/UI/SelectLayer/select.txt")
    if not text then
        print("[ReEngine] select text: select.txt not found, using built-in names")
        values = {}
        return values
    end
    local _, count = SelectText.loadFromText(text)
    print(string.format("[ReEngine] select text: %d entries from select.txt", count))
    return values
end

local function get(key)
    if not loaded then SelectText.load() end
    return (values and values[key]) or DEFAULTS[key]
end

local function getNumber(key, fallback, minValue, maxValue)
    local n = tonumber(get(key))
    if not n then return fallback end
    if minValue and n < minValue then return fallback end
    if maxValue and n > maxValue then return fallback end
    return n
end

function SelectText.displayName(internal)
    if not loaded then SelectText.load() end
    return (values and values[internal]) or DEFAULT_NAMES[internal] or internal
end

function SelectText.font()
    return get("font")
end

function SelectText.fontSize()
    return getNumber("fontSize", SelectText.FONT_SIZE, 8, 72)
end

function SelectText.maxWidth()
    return getNumber("maxWidth", SelectText.MAX_WIDTH, 40, 712)
end

function SelectText.y()
    return getNumber("y", SelectText.Y, 0, 160)
end

function SelectText.outlineSize()
    return getNumber("outlineSize", SelectText.OUTLINE_SIZE, 0, 8)
end

function SelectText.glowRadius()
    return getNumber("glowRadius", SelectText.GLOW_RADIUS, 0, 8)
end

function SelectText.brush()
    return get("brush")
end

function SelectText.brushH()
    return getNumber("brushH", SelectText.BRUSH_H, 8, 120)
end

function SelectText.brushPadX()
    return getNumber("brushPadX", SelectText.BRUSH_PAD_X, 0, 80)
end

function SelectText.brushWipe()
    return getNumber("brushWipe", SelectText.BRUSH_WIPE, 0, 3)
end

function SelectText.brushYOffset()
    return getNumber("brushYOffset", SelectText.BRUSH_Y_OFFSET, -40, 40)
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
        gold = { 255, 214, 120, 255 },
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

function SelectText.color()
    return parseColor(get("color"), SelectText.COLOR)
end

function SelectText.outlineColor()
    return parseColor(get("outlineColor"), SelectText.OUTLINE_COLOR)
end

function SelectText.brushColor()
    return parseColor(get("brushColor"), SelectText.BRUSH_COLOR)
end

function SelectText.resolveFont()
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
    addCandidate(SelectText.font())
    addCandidate(SelectText.DEFAULT_FONT)
    for _, path in ipairs(SelectText.FALLBACK_FONTS) do
        addCandidate(path)
    end
    for _, path in ipairs(candidates) do
        if Util.fileExists(path) then
            resolvedFont = path
            print("[ReEngine] select name font: " .. path)
            return resolvedFont
        end
    end
    resolvedFont = nil
    print("[ReEngine] select name font: no TTF found, PNG plate fallback")
    return nil
end

local function tryTtf(text, font, size)
    local label = nil
    pcall(function()
        label = ax.Label:createWithTTF(text or "", font, size)
    end)
    return label
end

local function createLabel(text, size)
    local font = SelectText.resolveFont()
    if not font then return nil end
    local label = tryTtf(text, font, size)
    if not label and Util.path(font) ~= font then
        label = tryTtf(text, Util.path(font), size)
    end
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

function SelectText.labelFor(internal)
    local text = SelectText.displayName(internal)
    local size = SelectText.fontSize()
    local label = createLabel(text, size)
    if not label then return nil end

    local maxWidth = SelectText.maxWidth()
    local width = label:getContentSize().width
    if width > maxWidth and width > 0 then
        local fitted = math.max(16, math.floor(size * maxWidth / width))
        if fitted < size then
            local smaller = createLabel(text, fitted)
            if smaller then
                label, size = smaller, fitted
                width = label:getContentSize().width
            end
        end
        if width > maxWidth and width > 0 and label.setScale then
            label:setScale(maxWidth / width)
        end
    end

    toSDF(label)
    local color = SelectText.color()
    label:setTextColor(ax.c4b(color[1], color[2], color[3], color[4]))

    if label.enableGlow then
        pcall(function()
            label:enableGlow(ax.c4b(255, 255, 255, 255),
                SelectText.glowRadius())
        end)
    end
    label._selectInternalName = internal
    label._selectDisplayName = text
    label._selectFontSize = size
    return label
end

function SelectText.brushFor(label, animate)
    if not label then return nil end
    local spec = SelectText.brush()
    local spr = Util.imageSprite(spec) or Util.sprite(spec)
    if not spr then return nil end
    spr:setAnchorPoint(ax.p(0.5, 0.5))

    local node, timer = spr, nil
    local ok, created = pcall(function()
        local t = ax.ProgressTimer:create(spr)
        t:setType(ax.PROGRESS_TIMER_TYPE_BAR)
        t:setMidpoint(ax.p(0, 0))
        t:setBarChangeRate(ax.p(1, 0))
        t:setReverseDirection(false)
        return t
    end)
    if ok and created then
        node, timer = created, created
    else
        print("[ReEngine] WARNING select brush wipe unavailable, plain sprite")
    end
    node:setAnchorPoint(ax.p(0.5, 0.5))

    local labelSize = label:getContentSize()
    local scaleX, scaleY = 1, 1
    if label.getScaleX then
        local okX, sx = pcall(function() return label:getScaleX() end)
        if okX and sx then scaleX = math.abs(sx) end
    end
    if label.getScaleY then
        local okY, sy = pcall(function() return label:getScaleY() end)
        if okY and sy then scaleY = math.abs(sy) end
    end
    local width = (labelSize.width or 0) * scaleX
        + 2 * SelectText.brushPadX()
    local height = SelectText.brushH()
    local sprSize = spr:getContentSize()
    if sprSize.width > 0 and sprSize.height > 0 then
        node:setScaleX(width / sprSize.width)
        node:setScaleY(height / sprSize.height)
        if node.setContentSize then
            node:setContentSize(ax.size(sprSize.width, sprSize.height))
        end
    end
    local bc = SelectText.brushColor()
    spr:setColor(ax.c4b(bc[1], bc[2], bc[3], 255))
    spr:setOpacity(bc[4])
    node._selectBrush = true
    node._brushSprite = spr
    node._brushWidth = width
    node._brushHeight = height
    node._brushLabelHeight = (labelSize.height or 0) * scaleY

    if timer then
        local wipe = SelectText.brushWipe()
        if animate and wipe > 0 then
            timer:setPercentage(0)
            timer:runAction(ax.ProgressTo:create(wipe, 100))
        else
            timer:setPercentage(100)
        end
    end
    return node
end

return SelectText
