-- TTF display names for battle kill reports.
local Paths = require "game.Paths"
local Util = require "game.util"

local ReportText = {}

ReportText.FONT_SIZE = 20
ReportText.FONT = Paths.get("Font", "report.ttf")

local names = nil
local loaded = false

function ReportText.loadFromText(text)
    names = {}
    local count = 0
    for line in (text or ""):gmatch("[^\r\n]+") do
        line = line:match("^%s*(.-)%s*$")
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local k, v = line:match("^([^=]+)=(.+)$")
            if k and v then
                k = k:match("^%s*(.-)%s*$")
                v = v:match("^%s*(.-)%s*$")
                if k ~= "" and v ~= "" then
                    names[k] = v
                    count = count + 1
                end
            end
        end
    end
    loaded = true
    return names, count
end

function ReportText.load()
    if loaded then return names end
    loaded = true
    local text = Util.readText("asset/UI/Report/names.txt")
    if not text then
        print("[ReEngine] report names: names.txt not found, using internal names")
        names = {}
        return names
    end
    local _, count = ReportText.loadFromText(text)
    print(string.format("[ReEngine] report names: %d entries from names.txt", count))
    return names
end

function ReportText.displayName(internal)
    if not loaded then ReportText.load() end
    return (names and names[internal]) or internal
end

function ReportText.slainText()
    if not loaded then ReportText.load() end
    return (names and names["slain"]) or "has slain"
end

function ReportText.destroyText()
    if not loaded then ReportText.load() end
    return (names and names["destroy"]) or "has destroyed"
end

function ReportText.ttfLabel(text, size)
    local label = nil
    local ok = pcall(function()
        label = ax.Label:createWithTTF(text or "", ReportText.FONT,
            size or ReportText.FONT_SIZE)
    end)
    if (not ok or not label) and Util.path(ReportText.FONT) ~= ReportText.FONT then
        pcall(function()
            label = ax.Label:createWithTTF(text or "", Util.path(ReportText.FONT),
                size or ReportText.FONT_SIZE)
        end)
    end
    if not label then return nil end
    label:setTextColor(ax.c4b(255, 255, 255, 255))
    if label.enableOutline then
        pcall(function()
            label:enableOutline(ax.c4b(153, 102, 34, 255), 1)
        end)
    end
    return label
end

return ReportText
