-- Screens for the character checker and adder tools.
local Defines = require "game.Defines"
local Util = require "game.util"
local CharacterCheck = require "game.CharacterCheck"
local ModernUI = require "game.ModernUI"
local Transitions = require "game.Transitions"

local W, H = Defines.W, Defines.H

local CharacterTools = {}

local function label(text, scale)
    return Util.bmLabel(text, "asset/Font/1.fnt", scale or 0.3)
end

local function button(parent, overlay, cx, cy, w, h, text, fn, opts)
    local holder = ModernUI.button(parent, cx, cy, w, h, text, fn, opts)
    if overlay then
        overlay.buttons[text] = { x = cx, y = cy, w = w, h = h, node = holder }
    end
    return holder
end
CharacterTools.button = button

local function shell(parent, title)
    local overlay = { buttons = {}, node = ax.Node:create() }
    parent:addChild(overlay.node, 2000)
    local dim = ax.LayerColor:create(ax.c4b(0, 0, 0, 190))
    dim:setContentSize(ax.size(W, H))
    overlay.node:addChild(dim, 0)
    Util.touchable(dim, function() end)
    local pw = math.min(W - 32, 600)
    local ph = H - 36
    overlay.x, overlay.y, overlay.w, overlay.h =
        (W - pw) / 2, (H - ph) / 2, pw, ph
    local bg = ModernUI.panel(pw, ph)
    bg:setPosition(overlay.x, overlay.y)
    overlay.node:addChild(bg, 1)
    local t = label(title, 0.45)
    if t then
        t:setAnchorPoint(ax.p(0.5, 1))
        t:setPosition(W / 2, overlay.y + ph - 8)
        overlay.node:addChild(t, 5)
    end
    overlay.title = title
    function overlay.close()

        Transitions.dismiss(overlay.node)
        if CharacterTools.lastOverlay == overlay then
            CharacterTools.lastOverlay = nil
        end
    end
    CharacterTools.lastOverlay = overlay

    Transitions.popupIn(overlay.node)
    return overlay
end

local function wrap(lines, width)
    local out = {}
    for _, line in ipairs(lines) do
        local rest = line
        local first = true
        while #rest > width do
            local cut = width
            while cut > 20 and rest:sub(cut, cut) ~= " " do cut = cut - 1 end
            if cut <= 20 then cut = width end
            out[#out + 1] = rest:sub(1, cut)
            rest = "    " .. rest:sub(cut + 1):gsub("^%s+", "")
            first = false
        end
        out[#out + 1] = rest
        local _ = first
    end
    return out
end

function CharacterTools.showReport(parent, title, lines, buttons)
    local overlay = shell(parent, title)
    local wrapped = wrap(lines, 74)
    overlay.lines = wrapped
    local perPage = 13
    local pages = math.max(1, math.ceil(#wrapped / perPage))
    local page = 1
    local content = ax.Node:create()
    overlay.node:addChild(content, 3)
    local pageLabel = nil

    local function draw()
        content:removeAllChildren()
        local top = overlay.y + overlay.h - 42
        for i = 1, perPage do
            local text = wrapped[(page - 1) * perPage + i]
            if text and text ~= "" then
                local lab = label(text, 0.3)
                if lab then
                    lab:setAnchorPoint(ax.p(0, 1))
                    lab:setPosition(overlay.x + 14, top - (i - 1) * 15)
                    content:addChild(lab, 1)
                end
            end
        end
        if pageLabel then
            pageLabel:setString(string.format("%d / %d", page, pages))
        end
        overlay.page = page
        Transitions.fadeIn(content, Transitions.DUR.page)
    end

    local footerY = overlay.y + 16
    local all = {}
    for _, b in ipairs(buttons or {}) do all[#all + 1] = b end
    local bw = 132
    local total = #all * bw + math.max(0, #all - 1) * 12
    local cx = W / 2 - total / 2 + bw / 2
    for _, b in ipairs(all) do
        local entry = b
        button(overlay.node, overlay, cx, footerY, bw, 24, entry.label,
            function()
                if not entry.keepOpen then overlay.close() end
                if entry.fn then entry.fn() end
            end, { primary = entry.primary })
        cx = cx + bw + 12
    end
    if pages > 1 then
        button(overlay.node, overlay, overlay.x + 40, footerY, 64, 24, "< PREV",
            function()
                page = page > 1 and page - 1 or pages
                draw()
            end)
        button(overlay.node, overlay, overlay.x + overlay.w - 40, footerY,
            64, 24, "NEXT >",
            function()
                page = page < pages and page + 1 or 1
                draw()
            end)
        pageLabel = label("1 / " .. pages, 0.3)
        if pageLabel then
            pageLabel:setAnchorPoint(ax.p(1, 1))
            pageLabel:setPosition(overlay.x + overlay.w - 10,
                overlay.y + overlay.h - 8)
            overlay.node:addChild(pageLabel, 5)
        end
    end
    draw()
    return overlay
end

function CharacterTools.showChecker(parent, gridNames, extraNames, knownRoster)

    local roster = knownRoster or CharacterCheck.roster(gridNames, extraNames)
    local overlay = shell(parent, "VALIDATION CHECKER")
    overlay.roster = roster
    local perPage = 24
    local pages = math.max(1, math.ceil(#roster / perPage))
    local page = 1
    local content = ax.Node:create()
    overlay.node:addChild(content, 3)

    local function backToList()
        CharacterTools.showChecker(parent, gridNames, extraNames, roster)
    end
    local function showOne(entry)
        local result = CharacterCheck.check(entry.name, entry.kind)
        CharacterCheck.writeReport({ result })
        local lines = CharacterCheck.lines(result)
        lines[#lines + 1] = ""
        lines[#lines + 1] = string.format(
            "%d ERROR, %d WARNING. Laporan tersimpan di save/validation.txt.",
            result.errors, result.warnings)
        CharacterTools.showReport(parent,
            "CHECK: " .. entry.name:upper(), lines, {
                { label = "BACK", fn = backToList },
                { label = "CLOSE" },
            })
    end
    local function showAll()
        local results, errors, warnings = CharacterCheck.checkAll(roster)
        local lines = { string.format(
            "%d karakter dicek: %d ERROR, %d WARNING.",
            #results, errors, warnings),
            "Rincian lengkapnya di save/validation.txt.", "" }
        for _, r in ipairs(results) do

            local mode = (r.mode == "individual" or r.mode == "campuran")
                and (" [" .. r.mode .. "]") or ""
            if r.errors == 0 and r.warnings == 0 then
                lines[#lines + 1] = r.name .. ": bersih" .. mode
            else
                lines[#lines + 1] = string.format("%s: %d ERROR, %d WARNING%s",
                    r.name, r.errors, r.warnings, mode)
            end
        end
        CharacterTools.showReport(parent, "CHECK ALL", lines, {
            { label = "BACK", fn = backToList },
            { label = "CLOSE" },
        })
    end

    local function draw()
        content:removeAllChildren()
        overlay.buttons = overlay.footerButtons or {}
        local cols, bh = 4, 24
        local bw = (overlay.w - 28 - (cols - 1) * 8) / cols
        local top = overlay.y + overlay.h - 56
        for i = 1, perPage do
            local entry = roster[(page - 1) * perPage + i]
            if entry then
                local col = (i - 1) % cols
                local row = math.floor((i - 1) / cols)
                local cx = overlay.x + 14 + bw / 2 + col * (bw + 8)
                local cy = top - row * (bh + 7)
                local e = entry
                button(content, overlay, cx, cy, bw, bh,
                    #e.name > 17 and e.name:sub(1, 17) or e.name,
                    function()
                        overlay.close()
                        showOne(e)
                    end)
            end
        end
        overlay.page = page
        Transitions.fadeIn(content, Transitions.DUR.page)
    end

    local footerY = overlay.y + 16
    button(overlay.node, overlay, W / 2 - 74, footerY, 136, 24, "CHECK ALL",
        function()
            overlay.close()
            showAll()
        end, { primary = true })
    button(overlay.node, overlay, W / 2 + 74, footerY, 136, 24, "CLOSE",
        function() overlay.close() end)
    if pages > 1 then
        button(overlay.node, overlay, overlay.x + 40, footerY, 64, 24, "< PREV",
            function()
                page = page > 1 and page - 1 or pages
                draw()
            end)
        button(overlay.node, overlay, overlay.x + overlay.w - 40, footerY,
            64, 24, "NEXT >",
            function()
                page = page < pages and page + 1 or 1
                draw()
            end)
    end
    overlay.footerButtons = overlay.buttons
    draw()
    return overlay
end

return CharacterTools
