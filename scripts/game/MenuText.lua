-- TTF text for the main menu, driven by menu.txt.
local Paths = require "game.Paths"
local Util = require "game.util"

local MenuText = {}

MenuText.ITEMS = { "freeBattle", "watchMode", "setting", "credits", "exit" }

MenuText.MENU_FONT = Paths.get("Font", "Korean_Calligraphy.ttf")
MenuText.DEFAULT_FONT = Paths.get("Font", "report.ttf")
MenuText.FONT_SIZE = 21
MenuText.TIP_SIZE = 10

MenuText.TIP_FONT = Paths.get("Font", "report.ttf")
MenuText.GLOW_RADIUS = 2

MenuText.BRUSH_WIPE = 0.25
MenuText.HL_MOVE = 0.15
MenuText.SEL_NUDGE = 8

MenuText.BRUSH_H = 24
MenuText.BRUSH_PAD_X = 14
MenuText.BRUSH_COLOR = { 0, 0, 0, 255 }

MenuText.RED = { 136 / 255, 56 / 255, 56 / 255, 1.0 }
MenuText.BLUE = { 53 / 255, 77 / 255, 128 / 255, 1.0 }

local DEFAULTS = {
    ["font"] = MenuText.MENU_FONT,
    ["fontSize"] = tostring(MenuText.FONT_SIZE),
    ["tipSize"] = tostring(MenuText.TIP_SIZE),

    ["tipfont"] = MenuText.TIP_FONT,

    ["brushWipe"] = tostring(MenuText.BRUSH_WIPE),
    ["hlMove"] = tostring(MenuText.HL_MOVE),
    ["selNudge"] = tostring(MenuText.SEL_NUDGE),
    ["glowRadius"] = tostring(MenuText.GLOW_RADIUS),

    ["brushH"] = tostring(MenuText.BRUSH_H),
    ["brushColor"] = "0,0,0",
    ["brushPadX"] = tostring(MenuText.BRUSH_PAD_X),

    ["itemX"] = "48",
    ["brush"] = "asset/UI/MainMenu/brush.png",
    ["label.freeBattle"] = "FREE BATTLE",
    ["label.watchMode"] = "WATCH MODE",
    ["label.setting"] = "SETTING",
    ["label.credits"] = "CREDITS",
    ["label.exit"] = "EXIT",
    ["tip.freeBattle"] = "Free to fight with anyone in Free Battle",
    ["tip.watchMode"] = "Watch CPU vs CPU battle",
    ["tip.setting"] = "Adjust filter, volume, vibration and buttons",
    ["tip.credits"] = "See who has contributed to developing this game",
    ["tip.exit"] = "Exit from this game",
    ["bg.freeBattle"] = "asset/UI/Background/freebattle.png",
    ["bg.watchMode"] = "asset/UI/Background/watchmode.png",

    ["bg.setting"] = "asset/UI/Background/settings.png",
    ["bg.credits"] = "asset/UI/Background/credits.png",
    ["bg.exit"] = "asset/UI/Background/exit.png",
}

local PLACEHOLDER = {
    freeBattle = "red",
    watchMode = "red",
    setting = "red",
    credits = "blue",
    exit = "blue",
}

local values = nil
local loaded = false
local resolvedFont = nil
local fontResolved = false
local resolvedTipFont = nil
local tipFontResolved = false

function MenuText.loadFromText(text)
    values = {}
    local count = 0
    for line in (text or ""):gmatch("[^\r\n]+") do
        line = line:match("^%s*(.-)%s*$")
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local k, v = line:match("^([^=]+)=(.+)$")
            if k and v then
                k = k:match("^%s*(.-)%s*$")
                v = v:match("^%s*(.-)%s*$")
                if k ~= "" and v ~= "" then
                    values[k] = v
                    count = count + 1
                end
            end
        end
    end
    loaded = true
    fontResolved = false
    resolvedFont = nil
    tipFontResolved = false
    resolvedTipFont = nil
    return values, count
end

function MenuText.load()
    if loaded then return values end
    loaded = true
    local text = Util.readText("asset/UI/MainMenu/menu.txt")
    if not text then
        print("[ReEngine] menu text: menu.txt not found, using built-in text")
        values = {}
        return values
    end
    local _, count = MenuText.loadFromText(text)
    print(string.format("[ReEngine] menu text: %d entries from menu.txt", count))
    return values
end

local function get(key)
    if not loaded then MenuText.load() end
    return (values and values[key]) or DEFAULTS[key]
end

local function getNumber(key, fallback)
    local n = tonumber(get(key))
    if n and n > 0 then return n end
    return fallback
end

function MenuText.label(id)
    return get("label." .. id)
end

function MenuText.tip(id)
    return get("tip." .. id)
end

function MenuText.bg(id)
    return get("bg." .. id)
end

function MenuText.placeholder(id)
    return PLACEHOLDER[id] or "blue"
end

function MenuText.font()
    return get("font")
end

function MenuText.fontSize()
    return getNumber("fontSize", MenuText.FONT_SIZE)
end

function MenuText.tipSize()
    return getNumber("tipSize", MenuText.TIP_SIZE)
end

function MenuText.tipFont()
    return get("tipfont")
end

function MenuText.resolveTipFont()
    if tipFontResolved then return resolvedTipFont end
    tipFontResolved = true
    local cand = Paths.normalize(MenuText.tipFont())
    if cand and Util.fileExists(cand) then
        resolvedTipFont = cand
        print("[ReEngine] menu tip font: " .. cand)
        return resolvedTipFont
    end
    resolvedTipFont = MenuText.resolveFont()
    if resolvedTipFont then
        print("[ReEngine] menu tip font: " .. resolvedTipFont
            .. " (tipfont missing, menu font)")
    else
        print("[ReEngine] menu tip font: no TTF found, bitmap fallback")
    end
    return resolvedTipFont
end

local function getSeconds(key, fallback)
    local n = tonumber(get(key))
    if n and n >= 0 then return n end
    return fallback
end

function MenuText.brushWipe()
    return getSeconds("brushWipe", MenuText.BRUSH_WIPE)
end

function MenuText.hlMove()
    return getSeconds("hlMove", MenuText.HL_MOVE)
end

function MenuText.selNudge()
    local n = tonumber(get("selNudge"))
    if n and n >= 0 then return n end
    return MenuText.SEL_NUDGE
end

function MenuText.glowRadius()
    local r = tonumber(get("glowRadius"))
    if r and r > 0 then return r end
    return MenuText.GLOW_RADIUS
end

function MenuText.brushH()
    return getNumber("brushH", MenuText.BRUSH_H)
end

function MenuText.brushPadX()
    return getNumber("brushPadX", MenuText.BRUSH_PAD_X)
end

local function clampByte(n)
    n = math.floor((tonumber(n) or 0) + 0.5)
    if n < 0 then return 0 end
    if n > 255 then return 255 end
    return n
end

function MenuText.brushColor()
    local raw = (get("brushColor") or ""):lower()
    raw = raw:match("^%s*(.-)%s*$") or ""
    local named = {
        white = { 255, 255, 255, 255 },
        black = { 0, 0, 0, 255 },
    }
    if named[raw] then return named[raw] end
    local parts = {}
    for p in raw:gmatch("[^,]+") do
        parts[#parts + 1] = tonumber(p)
    end
    if #parts >= 3 and parts[1] and parts[2] and parts[3] then
        return {
            clampByte(parts[1]), clampByte(parts[2]),
            clampByte(parts[3]),
            parts[4] and clampByte(parts[4]) or 255,
        }
    end
    return { 0, 0, 0, 255 }
end

function MenuText.itemX()
    return getNumber("itemX", 48)
end

function MenuText.brush()
    return get("brush")
end

function MenuText.resolveFont()
    if fontResolved then return resolvedFont end
    fontResolved = true
    for _, cand in ipairs({ MenuText.font(), Paths.get("Font", "Menu.ttf"), MenuText.DEFAULT_FONT }) do
        local norm = Paths.normalize(cand)
        if norm and Util.fileExists(norm) then
            resolvedFont = norm
            print("[ReEngine] menu font: " .. norm)
            return resolvedFont
        end
    end
    resolvedFont = nil
    print("[ReEngine] menu font: no TTF found, bitmap fallback")
    return nil
end

function MenuText.bgColor(spec)
    if spec == "red" then return MenuText.RED end
    if spec == "blue" then return MenuText.BLUE end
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

function MenuText.ttfLabel(text, size, fontPath)
    size = size or MenuText.fontSize()
    local seen, cands = {}, {}
    local function addCand(f)
        if type(f) ~= "string" or f == "" then return end
        local n = Paths.normalize(f)
        if n and not seen[n] then
            seen[n] = true
            cands[#cands + 1] = n
        end
    end
    if fontPath then addCand(fontPath) end
    addCand(MenuText.resolveFont())
    addCand(MenuText.DEFAULT_FONT)
    local label = nil
    for _, norm in ipairs(cands) do
        label = tryTtf(text or "", norm, size)
        if not label and Util.path(norm) ~= norm then
            label = tryTtf(text or "", Util.path(norm), size)
        end
        if label then break end
    end
    if label then
        toSDF(label)
        label:setTextColor(ax.c4b(255, 255, 255, 255))
        return label
    end
    return Util.bmLabel(text or "", "asset/Font/1.fnt", 0.6)
end

function MenuText.setGlow(label)
    if not label or not label.enableGlow then return end
    pcall(function()
        label:enableGlow(ax.c4b(255, 255, 255, 255), MenuText.glowRadius())
    end)
end

return MenuText
