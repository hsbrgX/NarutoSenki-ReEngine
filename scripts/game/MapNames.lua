-- Stage names from asset/Maps/names.txt, keyed by TMX file stem.
local Util = require "game.util"
local Paths = require "game.Paths"
local ModernUI = require "game.ModernUI"
local Transitions = require "game.Transitions"

local MapNames = {}

local BUILT_IN = {
    ["1"] = "Hidden Leaf Forest",
    ["2"] = "Hall of Pillars",
    ["3"] = "Rocky Canyon",
    ["4"] = "Crimson Cavern",
    ["5"] = "Snow-Covered Ruins",
}

local HEADER = [[
# names.txt - nama stage di layar Select Stage.
#
# Satu baris per map:  nama file TMX (tanpa .tmx) = Nama Stage
# Contoh:              6 = Reruntuhan Kuno
#                      SawahCustom = Sawah di Pagi Hari
#
# Bagian kiri adalah nama file map-nya di folder ini (1.tmx
# ditulis 1, SawahCustom.tmx ditulis SawahCustom), jadi nama
# tidak akan tertukar walau map ditambah atau dihapus. Bagian
# kanan bebas diganti apa saja; file dibaca ulang tiap layar
# Select Stage dibuka, tidak perlu restart game.
#
# Map baru yang belum ada di sini barisnya ditambahkan sendiri
# di bawah saat Select Stage dibuka - tinggal ganti namanya.
# Baris yang dihapus akan ditulis lagi dengan nama bawaan.
# Baris berawalan # adalah komentar.

]]

function MapNames.path()
    return Paths.get("Maps", "names.txt")
end

local function trim(s)
    return (s or ""):match("^%s*(.-)%s*$") or ""
end

function MapNames.defaultName(stem)
    if BUILT_IN[stem] then return BUILT_IN[stem] end
    if tonumber(stem) then return "Map " .. stem end
    local s = stem:gsub("[_%-]+", " ")
        :gsub("(%l)(%u)", "%1 %2")
        :gsub("(%a)(%d)", "%1 %2")
        :gsub("%s+", " ")
    s = trim(s)
    return s ~= "" and s or stem
end

function MapNames.parse(text)
    local names, seen = {}, {}
    for line in ((text or "") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        local body = trim(line)
        if body ~= "" and body:sub(1, 1) ~= "#" then
            local key, value = body:match("^([^=]+)=(.*)$")
            if key then
                key = trim(key):gsub("%.tmx$", "")
                value = trim(value)
                if key ~= "" then
                    seen[key] = true
                    if value ~= "" then names[key] = value end
                end
            end
        end
    end
    return names, seen
end

local function appendText(text)
    local ok, done = pcall(function()
        local f = io.open(Util.path(MapNames.path()), "ab")
        if not f then return false end
        f:write(text)
        f:close()
        return true
    end)
    return ok and done or false
end

function MapNames.apply(maps)
    local text = nil
    pcall(function() text = Util.readText(MapNames.path()) end)
    local names, seen = MapNames.parse(text)
    local missing = {}
    for _, e in ipairs(maps or {}) do
        e.label = names[e.stem] or MapNames.defaultName(e.stem)
        if not seen[e.stem] then missing[#missing + 1] = e end
    end
    if #missing == 0 then return maps end

    local out = {}
    if text == nil then
        out[#out + 1] = HEADER
    elseif text ~= "" and text:sub(-1) ~= "\n" then

        out[#out + 1] = "\n"
    end
    for _, e in ipairs(missing) do
        out[#out + 1] = e.stem .. " = " .. e.label .. "\n"
    end
    if appendText(table.concat(out)) then
        print(string.format(
            "[ReEngine] map names: %d line(s) added to %s",
            #missing, MapNames.path()))
    end
    return maps
end

local function makeLabel(text, scale, color, forceTint)
    local lab, used = nil, nil
    if not text:find("[^\32-\126]") then
        lab = Util.bmLabel(text, "asset/Font/1.fnt", scale)
        if lab then
            used = "asset/Font/1.fnt"
            if color and forceTint and lab.setColor then
                lab:setColor(ax.c3b(color[1], color[2], color[3]))
            end
        end
    end
    if not lab then
        local size = math.max(9, math.floor(scale * 38 + 0.5))
        for _, font in ipairs({ Paths.get("Font", "Menu.ttf"),
                                Paths.get("Font", "report.ttf") }) do
            if Util.fileExists(font) then
                pcall(function()
                    lab = ax.Label:createWithTTF(text, font, size)
                end)
                if not lab then
                    pcall(function()
                        lab = ax.Label:createWithTTF(text, Util.path(font), size)
                    end)
                end
                if lab then used = font break end
            end
        end
        if lab and color then
            lab:setTextColor(ax.c4b(color[1], color[2], color[3],
                color[4] or 255))
        end
    end
    return lab, used
end

local function colorOf(c4)
    if not c4 then return nil end
    return { c4.r or c4[1], c4.g or c4[2], c4.b or c4[3],
        c4.a or c4[4] or 255 }
end

local lastLabelAt = -10

-- Stage name as stacked display text: dark and red copies offset
-- behind the main label, settling in on entry (not on every
-- rapid selection change).
function MapNames.label(text, scale, maxW, ttfColor)
    text = tostring(text or "")
    scale = (scale or 0.42) * 1.12
    local main, used = makeLabel(text, scale, colorOf(ttfColor))
    if not main then return nil end
    local fit = 1
    if maxW and maxW > 0 then
        local cur = main.getScaleX and main:getScaleX() or 1
        local w = main:getContentSize().width * cur
        if w > maxW and w > 0 then fit = maxW / w end
    end
    local layers = {}
    for _, spec in ipairs({
        { color = { 10, 12, 24, 255 }, dx = 3.5, dy = -3.5, alpha = 130 },
        { color = { 232, 5, 26, 255 }, dx = 1.8, dy = -1.8, alpha = 175 },
    }) do
        local copy = makeLabel(text, scale, spec.color, true)
        if copy then
            if fit ~= 1 then
                local cur = copy.getScaleX and copy:getScaleX() or 1
                copy:setScale(cur * fit)
            end
            copy:setOpacity(spec.alpha)
            layers[#layers + 1] = { node = copy,
                dx = spec.dx, dy = spec.dy }
        end
    end
    if fit ~= 1 then
        local cur = main.getScaleX and main:getScaleX() or 1
        main:setScale(cur * fit)
    end
    layers[#layers + 1] = { node = main, dx = 0, dy = 0 }
    local size = main:getContentSize()
    local ms = main.getScaleX and math.abs(main:getScaleX()) or 1
    local holder = ModernUI.stacked(layers,
        size.width * ms, size.height * ms)
    holder._stageFont = used
    holder._text = text
    holder._stacked = true
    local now = os.clock and os.clock() or 0
    if now - lastLabelAt > 0.9 then
        for i, layer in ipairs(holder._stackedLayers) do
            local node, x, y = layer.node, layer.x, layer.y
            local alpha = node:getOpacity()
            Transitions.tween(node, 0.30, function(e)
                node:setOpacity(math.floor(alpha * e + 0.5))
                node:setPosition(x - 14 * (1 - e),
                    y - 5 * (1 - e))
            end, { delay = (i - 1) * 0.04,
                ease = Transitions.easeOutQuart,
                onDone = function()
                    node:setOpacity(alpha)
                    node:setPosition(x, y)
                end })
        end
    end
    lastLabelAt = now
    return holder
end

return MapNames
