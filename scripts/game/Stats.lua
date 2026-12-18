-- Statistics / Hall of Fame report screen.
local Audio = require "game.Audio"
local Util = require "game.util"
local Defines = require "game.Defines"
local TitleText = require "game.TitleText"
local KTools = require "game.KTools"
local Transitions = require "game.Transitions"

local W, H = Defines.W, Defines.H

local Stats = {}

local KEYS = { "playtime", "battles", "wins", "losses",
    "kills", "deaths", "assists", "flogkills" }

local function filePath()
    return Util.path("save/stats.txt")
end

function Stats.load()
    local totals = {}
    for _, k in ipairs(KEYS) do totals[k] = 0 end
    local f = io.open(filePath(), "rb")
    if f then
        local text = f:read("*a")
        f:close()
        for line in (text or ""):gmatch("[^\r\n]+") do
            local k, v = line:match("^([%w_]+)=(%d+)$")
            if k and totals[k] ~= nil then totals[k] = tonumber(v) or 0 end
        end
    end
    return totals
end

function Stats.save(totals)
    local lines = {}
    for _, k in ipairs(KEYS) do
        lines[#lines + 1] = k .. "=" .. tostring(math.floor(totals[k] or 0))
    end
    local f = io.open(filePath(), "wb")
    if f then
        f:write(table.concat(lines, "\n") .. "\n")
        f:close()
    end
end

function Stats.recordBattle(gameLayer, isWin)
    if not gameLayer or gameLayer._statsRecorded then return end
    gameLayer._statsRecorded = true
    local subject = gameLayer.currentPlayer
    local totals = Stats.load()
    totals.playtime = totals.playtime
        + (gameLayer._minute or 0) * 60 + (gameLayer._second or 0)
    totals.battles = totals.battles + 1
    if isWin then totals.wins = totals.wins + 1
    else totals.losses = totals.losses + 1 end
    if subject then
        totals.kills = totals.kills + (subject._killNum or 0)
        totals.deaths = totals.deaths + (subject._deadNum or 0)
        totals.assists = totals.assists + (subject._assistNum or 0)
        totals.flogkills = totals.flogkills + (subject._flogNum or 0)
    end
    Stats.save(totals)
    print(string.format(
        "[ReEngine] stats recorded: battles=%d wins=%d losses=%d kills=%d deaths=%d playtime=%d",
        totals.battles, totals.wins, totals.losses,
        totals.kills, totals.deaths, totals.playtime))
end

function Stats.formatTime(seconds)
    seconds = math.floor(seconds or 0)
    return string.format("%d:%02d:%02d",
        math.floor(seconds / 3600),
        math.floor(seconds / 60) % 60,
        seconds % 60)
end

function Stats.createScene()
    local totals = Stats.load()
    local node = ax.Node:create()
    local bg = Util.imageSprite("blue_bg.png") or Util.sprite("blue_bg.png")
    if bg then
        bg:setAnchorPoint(ax.p(0, 0))
        bg:setPosition(0, 0)
        node:addChild(bg, -5)
    end
    local bar2 = Util.imageSprite("menu_bar2.png") or Util.sprite("menu_bar2.png")
    if bar2 then
        bar2:setAnchorPoint(ax.p(0, 0))
        bar2:setPosition(0, 0)
        Util.coverWidth(bar2, W)
        node:addChild(bar2, 2)
    end
    local bar3 = Util.imageSprite("menu_bar3.png") or Util.sprite("menu_bar3.png")
    if bar3 then
        local s = bar3:getContentSize()
        bar3:setAnchorPoint(ax.p(0, 0))
        bar3:setPosition(0, H - s.height)
        Util.coverWidth(bar3, W)
        node:addChild(bar3, 2)
    end
    local title = TitleText.label("statistics")
        or Util.bmLabel(TitleText.text("statistics"), "asset/Font/1.fnt", 0.55)
    if title then
        title:setAnchorPoint(ax.p(0, 0))
        local s = title:getContentSize()
        title:setPosition(TitleText.titleX(), H - s.height - 2)
        node:addChild(title, 3)
    end
    Stats._bars = { top = { bar3, title }, bottom = bar2 }
    local rows = {
        { "Total Playtime", Stats.formatTime(totals.playtime) },
        { "Battles", tostring(totals.battles) },
        { "Wins", tostring(totals.wins) },
        { "Losses", tostring(totals.losses) },
        { "Kills", tostring(totals.kills) },
        { "Deaths", tostring(totals.deaths) },
        { "Assists", tostring(totals.assists) },
        { "Frog Kills", tostring(totals.flogkills) },
    }
    local body = ax.Node:create()
    node:addChild(body, 3)
    local rowNodes = {}
    for i, row in ipairs(rows) do
        local rowNode = ax.Node:create()
        body:addChild(rowNode, 3)
        rowNodes[#rowNodes + 1] = rowNode
        local y = H - 62 - (i - 1) * 24
        local nameLabel = Util.bmLabel(row[1], "asset/Font/1.fnt", 0.42)
        if nameLabel then
            nameLabel:setAnchorPoint(ax.p(0, 0.5))
            nameLabel:setPosition(W / 2 - 170, y)
            rowNode:addChild(nameLabel, 3)
        end
        local valueLabel = Util.bmLabel(row[2], "asset/Font/1.fnt", 0.42)
        if valueLabel then
            valueLabel:setAnchorPoint(ax.p(1, 0.5))
            valueLabel:setPosition(W / 2 + 170, y)
            rowNode:addChild(valueLabel, 3)
        end
    end
    local ret = Util.sprite("return_btn.png")
    if ret then
        ret:setAnchorPoint(ax.p(0.5, 0.5))
        ret:setPosition(W - 35, 140)
        node:addChild(ret, 5)
        Util.touchable(ret, function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")

            Transitions.slideBarsOut(
                Stats._bars,
                { dur = Transitions.DUR.popCover })
            Transitions.pop(node)
        end)
    end

    Transitions.slideBarsIn(Stats._bars,
        { delay = Transitions.DUR.push / 2 })
    for i, rowNode in ipairs(rowNodes) do
        Transitions.fadeIn(rowNode, Transitions.DUR.content,
            { delay = Transitions.DUR.push / 2 + 0.10
                + (i - 1) * 0.055, dy = 8 })
    end
    local scene = ax.Scene:create()
    scene:addChild(node)
    return scene
end

return Stats
