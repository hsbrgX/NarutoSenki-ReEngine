-- Stage names from asset/Maps/names.txt, keyed by TMX file stem.
local Util = require "game.util"
local Paths = require "game.Paths"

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

function MapNames.label(text, scale, maxW, ttfColor)
    text = tostring(text or "")
    scale = scale or 0.42
    local lab, used = nil, nil
    if not text:find("[^\32-\126]") then
        lab = Util.bmLabel(text, "asset/Font/1.fnt", scale)
        if lab then used = "asset/Font/1.fnt" end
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
        if lab and ttfColor then lab:setTextColor(ttfColor) end
    end
    if not lab then return nil end
    lab._stageFont = used
    if maxW and maxW > 0 then
        local cur = lab.getScaleX and lab:getScaleX() or 1
        local w = lab:getContentSize().width * cur
        if w > maxW and w > 0 then lab:setScale(cur * maxW / w) end
    end
    return lab
end

return MapNames
