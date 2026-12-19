-- Battle result screen.
local Defines = require "game.Defines"
local KTools = require "game.KTools"
local Audio = require "game.Audio"
local Util = require "game.util"
local Stats = require "game.Stats"
local Transitions = require "game.Transitions"
local UI = require "game.GearResultUI"

local W, H = Defines.W, Defines.H

local FLIP_HALF = {
    Konan = true, Karin = true, Suigetsu = true, Hidan = true,
    Tobirama = true, Tsunade = true, Kankuro = true, SageJiraiya = true,
    Minato = true, Tobi = true, Lee = true, RockLee = true,
    Hinata = true, Asuma = true, Chiyo = true, Kisame = true,
}
local NORMALIZE = {
    SageNaruto = "Naruto", RikudoNaruto = "Naruto",
    SageJiraiya = "Jiraiya", ImmortalSasuke = "Sasuke", RockLee = "Lee",
}

local GameOver = {}
GameOver.__index = GameOver

function GameOver.orderTeams(shown, playerGroup)
    local our, enemy = {}, {}
    for _, hero in ipairs(shown or {}) do
        if hero._group == playerGroup then
            our[#our + 1] = hero
        else
            enemy[#enemy + 1] = hero
        end
    end
    return our, enemy
end

function GameOver.mvpOf(team)
    local best, bestKey = nil, nil
    for _, hero in ipairs(team or {}) do
        local key = (hero._killNum or 0) * 10000
            + (hero._assistNum or 0) * 100
            - (hero._deadNum or 0)
        if bestKey == nil or key > bestKey then
            best, bestKey = hero, key
        end
    end
    return best
end

function GameOver.layoutFor(nOur, nEnemy, w, h)
    w, h = w or W, h or H
    nOur, nEnemy = math.max(0, nOur or 0), math.max(0, nEnemy or 0)
    local slashX = w * 0.665
    local reportX = 26
    local reportRight = slashX - 34
    local headerH, dividerH = 17, 13
    local areaTop, areaBottom = 256, 50
    local rows = math.max(1, nOur + nEnemy)
    local avail = areaTop - areaBottom - headerH * 2 - dividerH
    local pitch = avail / rows
    if pitch > 36 then pitch = 36 end
    if pitch < 15 then pitch = 15 end
    local used = headerH * 2 + dividerH + pitch * rows
    local top = areaTop - math.max(0,
        (areaTop - areaBottom - used) / 2)
    local fontSize = pitch >= 25 and 15
        or (pitch >= 19 and 13 or 11)
    return {
        W = w, H = h, slashX = slashX,
        reportX = reportX, reportRight = reportRight,
        reportW = reportRight - reportX,
        headerH = headerH, dividerH = dividerH,
        pitch = pitch, fontSize = fontSize,
        avatarScale = math.max(0.45, (pitch - 2) / 26),
        top = top,
        ourHeaderY = top - headerH / 2,
        ourFirstRowY = top - headerH - pitch / 2,
        dividerY = top - headerH - pitch * nOur - dividerH / 2,
        enemyHeaderY = top - headerH - pitch * nOur
            - dividerH - headerH / 2,
        enemyFirstRowY = top - headerH - pitch * nOur
            - dividerH - headerH - pitch / 2,
        stageX = slashX + 38,
        stageW = w - slashX - 38 - 22,
    }
end

-- Name sits right of the small icon with a safe gap. The icon
-- grows with the row pitch (1v1 rows are tall), so a fixed x
-- slid under it there; 40 stays the floor so 3v3/5v5 rows keep
-- their established position.
function GameOver.nameXFor(layout, avatarW)
    local avatarRight = 2 + (avatarW or 32) * layout.avatarScale
    return math.max(40, avatarRight + 8), avatarRight
end

function GameOver.rowY(layout, isOur, i)
    local first = isOur and layout.ourFirstRowY
        or layout.enemyFirstRowY
    return first - (i - 1) * layout.pitch
end

function GameOver.createScene(gameLayer, isWin, snapshot)
    local self = setmetatable({}, GameOver)
    self.GL = gameLayer
    GameOver.lastInstance = self
    self.isWin = isWin
    self.node = ax.Node:create()

    Audio.stopAllEffects()
    Audio.stopMusic()

    Stats.recordBattle(gameLayer, isWin)
    for _, entry in ipairs({
        { "loadMenuFrames", Util.loadMenuFrames },
        { "loadResultFrames", Util.loadResultFrames },
    }) do
        local ok, err = pcall(entry[2])
        if not ok then
            print("[ReEngine] WARNING " .. entry[1]
                .. " raised: " .. tostring(err))
        end
    end
    if snapshot then
        self._snapshot = snapshot
        self.node:addChild(snapshot, 0)
    end
    self:_listResult()
    self:_playEntrance()
    local scene = ax.Scene:create()
    scene:addChild(self.node)
    scene:scheduleUpdateWithPriorityLua(
        function(dt) self:_tick(dt) end, 0)
    return scene
end

function GameOver:_tick(_dt)
    if self.GL then self.GL:_refreshSnapshotFor(self) end
end

function GameOver:_modeText(nOur, nEnemy)
    local GL = self.GL
    local vs = string.format("%d VS %d", nOur, nEnemy)
    if GL._isHardCoreGame then return "HARDCORE  " .. vs end
    if GL.testing then return "TESTER MODE" end
    if GL.autoPlay and GL.endless then
        return "WATCH ENDLESS  " .. vs
    end
    if GL.autoPlay then return "WATCH MODE  " .. vs end
    if GL.endless then return "ENDLESS  " .. vs end
    return vs
end

function GameOver:_listResult()
    local GL = self.GL
    local player = GL.currentPlayer
    Audio.playEffect(GL._isHardCoreGame
        and "asset/Audio/Menu/battle_over1.ogg"
        or "asset/Audio/Menu/battle_over.ogg")
    local totalSecond = (GL._minute or 0) * 60 + (GL._second or 0)
    self._entrance = {}

    local is4v4 = (Defines.Cheats > 10)
    local shown = {}
    for _, hero in ipairs(GL._CharacterArray or {}) do
        local skip = hero._role == "Clone"
            or hero._role == "Summon" or hero._role == "Kuilei"
            or hero._character == "Han"
            or hero._character == "Roshi"
        if is4v4 and hero._role ~= "Player" then skip = true end
        if not skip then
            if hero._isControled then
                hero._isControled = false
                if hero.changeGroup then hero:changeGroup() end
            end
            shown[#shown + 1] = hero
        end
    end
    local playerGroup = player and player._group or "Konoha"
    local our, enemy = GameOver.orderTeams(shown, playerGroup)
    self._ourTeam, self._enemyTeam = our, enemy
    self._playerGroup = playerGroup
    self._mvp = GameOver.mvpOf(our)
    local L = GameOver.layoutFor(#our, #enemy, W, H)
    self.layout = L

    local isWin = self.isWin
    if totalSecond > 900 and GL._isSurrender and player then
        local mine = (GL.teamKills or {})[player._group] or 0
        local theirs = (GL.teamKills or {})[
            player._group == "Konoha" and "Akatsuki"
            or "Konoha"] or 0
        if mine > theirs then isWin = true end
    end
    self.isWin = isWin

    local resultScore = 0
    if player then
        local killDead = player._killNum - player._deadNum
        local minutes = totalSecond / 60
        if GL._isHardCoreGame then
            if totalSecond > 900 then
                resultScore = ((killDead / minutes) / 3) * 100
            else
                resultScore = ((killDead
                    - (minutes - 15) * 3) / 45) * 100
            end
        else
            if totalSecond > 600 then
                resultScore = ((killDead / minutes) / 4) * 100
            else
                resultScore = ((killDead
                    - (minutes - 10) * 4) / 40) * 100
            end
        end
    end
    self._resultScore = resultScore

    local rankFrame
    if isWin and Defines.adResult == 1 then
        if GL._isHardCoreGame and GL._isRandomChar then
            if resultScore >= 140 then rankFrame = "result_SSSR.png"
            elseif resultScore >= 120 then rankFrame = "result_SSR.png"
            elseif resultScore >= 100 then rankFrame = "result_SR.png" end
        end
        if not rankFrame then
            if resultScore >= 140 then rankFrame = "result_SSS.png"
            elseif resultScore >= 120 then rankFrame = "result_SS.png"
            elseif resultScore >= 100 then rankFrame = "result_S.png"
            elseif resultScore >= 80 then rankFrame = "result_A.png"
            elseif resultScore >= 60 then rankFrame = "result_B.png"
            else rankFrame = "result_C.png" end
        end
    end
    -- Defeat gets no rank art: the Persona DEFEAT title at the
    -- top already says it, so the old result_Defeat.png word
    -- under the portrait is gone (coin reward stays).
    self._rankFrame = rankFrame

    local coinBase, coinBonus = 0, 0
    if Defines.Cheats <= 10 and player then
        if isWin then
            coinBase = player._killNum * 75
                + (GL._isHardCoreGame and 200 or 100)
        else
            coinBase = player._killNum * 50
        end
        coinBonus = (Defines.adResult == 1 and isWin) and 500 or 0
        KTools.setCoin(KTools.getCoin() + coinBase + coinBonus)
        local function norm(name) return NORMALIZE[name] or name end
        local pName = norm(player._character)
        if isWin then
            local bonds = tonumber(
                KTools.getCharRecord(pName).column1) or 0
            local gain = 1
            if resultScore >= 140 then gain = 3
            elseif resultScore >= 120 then gain = 2 end
            KTools.setCharRecord(pName, bonds + gain, nil)
            if GL._isRandomChar and resultScore >= 120 then
                for _, hero in ipairs(GL._CharacterArray) do
                    if hero ~= player
                        and hero._group == player._group
                        and hero._role == "Com"
                        and hero._character ~= "Han"
                        and hero._character ~= "Roshi" then
                        local hName = hero._character
                        local hb = tonumber(
                            KTools.getCharRecord(hName).column1) or 0
                        KTools.setCharRecord(hName,
                            hb + (resultScore >= 140 and 2 or 1), nil)
                    end
                end
            end
            local timeStr = string.format("%02d:%02d:%02d",
                math.floor(totalSecond / 3600),
                math.floor(totalSecond / 60) % 60,
                totalSecond % 60)
            local best = KTools.getCharRecord(pName).column3 or ""
            if best == "" or timeStr < best then
                KTools.setCharRecord(pName, nil, timeStr)
            end
        end
    end
    self._coinReward = coinBase + coinBonus
    self._coinBonus = coinBonus
    if isWin and Defines.adResult == 1 and GL._isHardCoreGame
        and player then
        self.detailRecord = string.format("%02d:%02d,%d,%d,%d",
            math.floor(totalSecond / 60), totalSecond % 60,
            player._killNum or 0, player._deadNum or 0,
            player._flogNum or 0)
    end

    self:_buildChrome(isWin, totalSecond)
    self:_buildReport(our, enemy, player)
    self:_buildStage(isWin, rankFrame, resultScore, totalSecond)

    self._backBtn = UI.ribbonButton(self.node, 24, 14, 168, 32,
        "BACK TO MENU", function() self:_confirmExit() end,
        { color = UI.RED, size = 16, slant = 12, z = 30 })
    self._entrance[#self._entrance + 1] =
        { node = self._backBtn, delay = 0.55, dx = -44 }
    GL._isSurrender = false
end

function GameOver:_buildChrome(isWin, totalSecond)
    local L = self.layout
    local node = self.node
    self._scrim = UI.scrim(node, W, H, 1)
    UI.halftone(node, W - 190, 6, 180, 92,
        { 0.90, 0.02, 0.10, 0.55 }, 2)
    UI.halftone(node, 4, H - 74, 150, 66,
        { 1, 1, 1, 0.20 }, 2, true)
    self._slash = UI.slashBand(node, L.slashX, H / 2,
        H * 1.45, 15, 14, UI.RED, 3)
    self._entrance[#self._entrance + 1] =
        { node = self._slash, delay = 0.04, dy = 90 }

    local title, _, slash = UI.title(node,
        isWin and "VICTORY" or "DEFEAT",
        28, H - 4, 44, UI.FONT_TITLE, 10)
    self._title = title
    self._titleSlash = slash
    self._entrance[#self._entrance + 1] =
        { node = title, delay = 0.06, dx = -70 }

    local sub = UI.label(
        self:_modeText(#self._ourTeam, #self._enemyTeam),
        14, { 1, 0.45, 0.50, 1 })
    UI.place(node, sub, W - 24, H - 46, 1, 0.5, 10)
    self._entrance[#self._entrance + 1] =
        { node = sub, delay = 0.20, dx = 40 }

    local clock = UI.label(string.format("%02d:%02d:%02d",
        math.floor(totalSecond / 3600),
        math.floor(totalSecond / 60) % 60, totalSecond % 60),
        15, UI.DIM)
    UI.place(node, clock, W - 24, H - 24, 1, 0.5, 10)
    self._entrance[#self._entrance + 1] =
        { node = clock, delay = 0.30, dx = 40 }
end

local COLS = {
    { key = "_killNum", head = "KILL", at = 0.54 },
    { key = "_deadNum", head = "DEAD", at = 0.64 },
    { key = "_flogNum", head = "FROG", at = 0.74 },
    { key = "_assistNum", head = "+", at = 0.80 },
}

function GameOver:_buildReport(our, enemy, player)
    local L = self.layout
    local node = self.node
    self._rowInfo = {}
    local function header(team, groupName, y, isOur, delay)
        local holder = UI.holder(node, L.reportX, y - L.headerH / 2,
            L.reportW, L.headerH, 10)
        local name = UI.label(groupName:upper(), 14,
            isOur and { 1, 0.45, 0.50, 1 } or UI.DIM)
        UI.place(holder, name, 2, L.headerH / 2, 0, 0.5, 1)
        for _, col in ipairs(COLS) do
            local head = UI.label(col.head, 10,
                { 0.65, 0.65, 0.70, 1 })
            UI.place(holder, head, L.reportW * col.at,
                L.headerH / 2, 0.5, 0.5, 1)
        end
        local kills = 0
        for _, hero in ipairs(team) do
            kills = kills + (hero._killNum or 0)
        end
        local total = UI.label(tostring(kills), 15, UI.GOLD)
        UI.place(holder, total, L.reportW - 2,
            L.headerH / 2, 1, 0.5, 1)
        self._entrance[#self._entrance + 1] =
            { node = holder, delay = delay, dx = -46 }
        return total, kills
    end
    local function rows(team, isOur, delay0)
        for i, hero in ipairs(team) do
            local cy = GameOver.rowY(L, isOur, i)
            local holder = UI.holder(node, L.reportX,
                cy - L.pitch / 2, L.reportW, L.pitch, 10)
            local isMvp = isOur and hero == self._mvp
            if isMvp then
                UI.ribbon(holder, -8, 1, L.reportW + 4,
                    L.pitch - 2, 9, UI.RED, 0)
            elseif i % 2 == 0 then
                UI.ribbon(holder, -8, 1, L.reportW + 4,
                    L.pitch - 2, 9,
                    { 1, 1, 1, 0.07 }, 0)
            end
            if hero == player then

                local mark = UI.rect(holder, -14,
                    L.pitch / 2 - 6, 4, 12, UI.GOLD, 1)
                mark:setRotation(14)
            end
            local avatar = Util.sprite(hero._character .. "_small.png")
                or Util.sprite("error_small.png")
            local avatarW = 32
            if avatar then
                avatarW = avatar:getContentSize().width or avatarW
                avatar:setAnchorPoint(ax.p(0, 0.5))
                avatar:setScale(L.avatarScale)
                avatar:setPosition(2, L.pitch / 2)
                if not isOur then
                    avatar:setColor(ax.c3b(190, 190, 200))
                end
                holder:addChild(avatar, 1)
            end
            local nameX, avatarRight =
                GameOver.nameXFor(L, avatarW)
            local nameColor = isMvp and UI.WHITE
                or (isOur and { 0.94, 0.94, 0.96, 1 }
                    or { 0.78, 0.78, 0.84, 1 })
            local name = UI.fitLabel(
                (hero._character or "?"):upper(), L.fontSize,
                math.min(L.reportW * 0.34,
                    L.reportW * COLS[1].at - nameX - 10),
                nameColor)
            UI.place(holder, name, nameX, L.pitch / 2, 0, 0.5, 1)
            for _, col in ipairs(COLS) do
                local lab = UI.label(
                    tostring(hero[col.key] or 0), L.fontSize,
                    col.key == "_killNum" and UI.GOLD or nameColor)
                UI.place(holder, lab, L.reportW * col.at,
                    L.pitch / 2, 0.5, 0.5, 1)
            end

            local gearRight = L.reportW - (isMvp and 40 or 2)
            local gearSize = math.min(15, L.pitch - 2)
            local gearCount = #(hero._gearArray or {})
            for gi, g in ipairs(hero._gearArray or {}) do
                local spr = Util.sprite(
                    string.format("gear_%02d.png", g))
                if spr then
                    spr:setAnchorPoint(ax.p(0.5, 0.5))
                    spr:setScale(gearSize / 34)
                    spr:setPosition(
                        gearRight - (gearCount - gi)
                            * (gearSize + 3) - gearSize / 2,
                        L.pitch / 2)
                    holder:addChild(spr, 1)
                end
            end
            if isMvp then
                local tag = UI.label("MVP",
                    math.max(12, L.fontSize + 2), UI.GOLD,
                    UI.FONT_TITLE)
                UI.place(holder, tag, L.reportW - 2,
                    L.pitch / 2, 1, 0.5, 2)
            end
            self._rowInfo[#self._rowInfo + 1] = {
                hero = hero, y = cy, isOur = isOur,
                holder = holder, isMvp = isMvp,
                nameX = nameX, avatarRight = avatarRight,
            }
            self._entrance[#self._entrance + 1] = {
                node = holder,
                delay = delay0 + (i - 1) * 0.055, dx = -58,
            }
        end
    end

    local ourTotal, ourKills = header(our, self._playerGroup,
        L.ourHeaderY, true, 0.24)
    rows(our, true, 0.30)

    local divider = UI.holder(node, L.reportX,
        L.dividerY - L.dividerH / 2, L.reportW, L.dividerH, 10)
    local line = UI.ribbon(divider, -8, L.dividerH / 2 - 2,
        L.reportW + 4, 4, 6, UI.RED, 0)
    self._divider = divider
    self._dividerLine = line
    self._entrance[#self._entrance + 1] =
        { node = divider, delay = 0.30 + #our * 0.055, dx = -58 }

    local enemyGroup = self._playerGroup == "Konoha"
        and "Akatsuki" or "Konoha"
    local enemyTotal, enemyKills = header(enemy, enemyGroup,
        L.enemyHeaderY, false, 0.36 + #our * 0.055)
    rows(enemy, false, 0.42 + #our * 0.055)

    self._countUps = {
        { label = ourTotal, to = ourKills, delay = 0.45 },
        { label = enemyTotal, to = enemyKills, delay = 0.55 },
    }
end

function GameOver:_buildStage(isWin, rankFrame, resultScore,
        totalSecond)
    local L = self.layout
    local GL = self.GL
    local player = GL.currentPlayer
    local stage = UI.holder(self.node, L.stageX, 0, L.stageW, H, 10)
    self._stage = stage

    if player then
        local half = Util.sprite(
            "HeroHalf/" .. player._character .. ".png")
        if half then
            local hs = half:getContentSize()
            local scale = math.min(1.05,
                L.stageW / math.max(1, hs.width),
                196 / math.max(1, hs.height))
            half:setAnchorPoint(ax.p(0.5, 0))
            half:setScale(scale)
            half:setPosition(L.stageW / 2, 92)
            if FLIP_HALF[player._character] then
                half:setFlippedX(true)
            end
            if not isWin then
                half:setColor(ax.c3b(150, 150, 165))
            end
            stage:addChild(half, 1)
            self._half = half
        end
    end

    if rankFrame then
        local holder = UI.holder(stage, 0, 52, L.stageW, 40, 2)
        holder:setAnchorPoint(ax.p(0.5, 0.5))
        holder:setPosition(L.stageW / 2, 72)
        if isWin then
            local word = UI.label("RANK", 17, UI.GOLD,
                UI.FONT_TITLE)
            UI.place(holder, word, -34, 0, 1, 0.5, 1)
        end
        local rank = Util.sprite(rankFrame)
        if rank then
            local rs = rank:getContentSize()
            local scale = 36 / math.max(1, rs.height)
            rank:setAnchorPoint(ax.p(0, 0.5))
            rank:setScale(scale)
            rank:setPosition(isWin and -28 or -rs.width * scale / 2, 0)
            holder:addChild(rank, 1)
        end
        self._rankHolder = holder
    end
    if isWin and Defines.adResult == 1 and GL._isHardCoreGame
        and player then
        local finnalScore = resultScore + (player._flogNum / 100)
        local pts = UI.label(
            string.format("%0.2f Pts", finnalScore), 14, UI.GOLD)
        UI.place(stage, pts, L.stageW / 2, 44, 0.5, 0.5, 2)
    end

    if Defines.Cheats <= 10 and player then
        local coin = UI.label("+0 COIN", 19, UI.GOLD)
        UI.place(stage, coin, L.stageW / 2, 26, 0.5, 0.5, 2)
        self._coinLabel = coin
        if self._coinBonus > 0 then
            local extra = UI.label(
                "(+" .. UI.comma(self._coinBonus) .. " EXTRA)",
                11, UI.DIM)
            UI.place(stage, extra, L.stageW / 2, 10, 0.5, 0.5, 2)
        end
    end
    local _ = totalSecond
end

function GameOver:_playEntrance()
    Transitions.fadeGroup({ self._scrim }, Transitions.DUR.result)
    UI.sweep(self._titleSlash, 0.22, 0.45)
    for _, piece in ipairs(self._entrance or {}) do
        UI.enter(piece.node, piece.delay, piece.dx or 0,
            piece.dy or 0, 0.42)
    end
    UI.enter(self._stage, 0.28, 76, 0, 0.48)
    if self._rankHolder then
        UI.pop(self._rankHolder, 0.62, 1.6, 0.38)
    end
    for _, c in ipairs(self._countUps or {}) do
        UI.countTo(c.label, 0, c.to, 0.65, nil, c.delay)
    end
    if self._coinLabel then
        local reward = self._coinReward or 0
        UI.countTo(self._coinLabel, 0, reward, 0.8,
            function(n) return "+" .. UI.comma(n) .. " COIN" end,
            0.55)
    end
end

function GameOver:_confirmExit()
    if self._exitLayer or self._leaving then return end
    local layer = ax.Node:create()
    self._exitLayer = layer
    self.node:addChild(layer, 500)
    local dim = ax.LayerColor:create(ax.c4b(0, 0, 0, 170))
    dim:setContentSize(ax.size(W, H))
    dim:setPosition(0, 0)
    layer:addChild(dim, 0)
    Util.touchable(dim, function() end)

    local panelW, panelH = 320, 132
    local panel = UI.holder(layer, W / 2, H / 2, panelW, panelH, 1)
    panel:setAnchorPoint(ax.p(0.5, 0.5))
    UI.ribbon(panel, 0, 0, panelW - 18, panelH, 18, UI.PANEL, 0)
    UI.ribbon(panel, 0, panelH - 6, panelW - 18, 6, 4, UI.RED, 1)
    local title = UI.label("BACK TO MENU?", 26, UI.WHITE,
        UI.FONT_TITLE)
    UI.place(panel, title, panelW / 2, panelH - 38, 0.5, 0.5, 2)

    UI.ribbonButton(panel, 26, 22, 118, 36, "YES", function()
        if self._leaving then return end
        self._leaving = true
        Audio.playEffect("asset/Audio/Menu/confirm.ogg")
        self.GL._isExiting = true

        UI.confirmSweep(self.node, W, H, function()
            Transitions.cover(self.node,
                Transitions.DUR.popCover + 0.06, function()
                    ax.Director:getInstance():popScene()
                    self.GL:onLeftToMenu(true)
                end)
        end)
    end, { color = UI.RED, size = 17, slant = 12, z = 2 })
    UI.ribbonButton(panel, panelW - 162, 22, 118, 36, "NO",
        function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")
            Transitions.dismiss(layer)
            self._exitLayer = nil
        end, { color = UI.PANEL_SOFT, size = 17, slant = 12, z = 2 })

    Transitions.cascade(layer)

    layer:setOpacity(0)
    Transitions.fadeIn(layer, Transitions.DUR.popupIn,
        { final = 255 })
    UI.pop(panel, 0, 1.12, 0.30)
end

return GameOver
