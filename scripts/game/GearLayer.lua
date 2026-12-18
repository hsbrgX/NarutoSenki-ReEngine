-- Gear shop shown over a frozen battle snapshot.
local Defines = require "game.Defines"
local Audio = require "game.Audio"
local Util = require "game.util"
local Transitions = require "game.Transitions"
local UI = require "game.GearResultUI"

local W, H = Defines.W, Defines.H

local GearLayer = {}
GearLayer.__index = GearLayer

GearLayer.GEARS = {
    { name = "Swift Ninja Shoes", price = 500, desc = {
        "Briefly boosts move speed",
        "and grants stealth for 3s." } },
    { name = "Chakra Bracer", price = 1000, desc = {
        "Gain 25% more chakra",
        "from every source." } },
    { name = "Chakra Shuriken", price = 1000, desc = {
        "Each hit on an enemy grants",
        "15% bonus chakra.",
        "Works on guarding ninja." } },
    { name = "Ninja Tool Trap", price = 500, desc = {
        "Releases a kunai trap.",
        "When triggered, it knocks",
        "down and damages enemies." } },
    { name = "Military Ration Pill", price = 1000, desc = {
        "Normal attacks pierce armor",
        "and deal more damage." } },
    { name = "Ninjutsu Compendium", price = 1000, desc = {
        "Shortens skill cooldowns and",
        "raises crit rate and crit",
        "damage of all attacks." } },
    { name = "Substitution", price = 500, desc = {
        "Instantly recover from being",
        "hurt and enter stealth",
        "for 1.5s." } },
    { name = "Special Onigiri", price = 1000, desc = {
        "Increases the HP restored",
        "by ramen." } },
    { name = "Chain Ninja Armor", price = 1000, desc = {
        "+6000 max HP and take",
        "25% less damage." } },
}
local GEAR_NUM = #GearLayer.GEARS

function GearLayer.layoutFor(w, h)
    w, h = w or W, h or H
    local slashX = w * 0.635
    local gridX = 26
    local gridRight = slashX - 36
    local cardGap = 10
    local cardW = math.floor((gridRight - gridX - cardGap * 2) / 3)
    local cardH, pitchY = 58, 66
    local gridTop = 246
    local stageX = slashX + 48
    return {
        W = w, H = h, slashX = slashX,
        gridX = gridX, gridRight = gridRight,
        cardW = cardW, cardH = cardH, cardGap = cardGap,
        pitchX = cardW + cardGap, pitchY = pitchY,
        gridTop = gridTop,
        gridBottom = gridTop - (pitchY * 2 + cardH),
        stageX = stageX, stageW = w - stageX - 24,
    }
end

function GearLayer.cardPos(layout, i)
    local row = math.floor(i / 3)
    local col = i % 3
    return layout.gridX + col * layout.pitchX + row * 7,
        layout.gridTop - row * layout.pitchY - layout.cardH,
        row, col
end

function GearLayer.createScene(gameLayer, snapshot)
    local self = setmetatable({}, GearLayer)
    self.GL = gameLayer
    GearLayer.lastInstance = self
    self.player = gameLayer.currentPlayer
    self.currentGear = 0
    self._leaving = false
    self.layout = GearLayer.layoutFor(W, H)
    self.node = ax.Node:create()
    Audio.stopAllEffects()
    if snapshot then
        self._snapshot = snapshot
        self.node:addChild(snapshot, 0)
    end
    self:_build()

    self:_select(self:_firstUnowned() or 0, true)
    self:_playEntrance()
    local scene = ax.Scene:create()
    scene:addChild(self.node)
    scene:scheduleUpdateWithPriorityLua(
        function(dt) self:_tick(dt) end, 0)
    return scene
end

function GearLayer:_tick(_dt)
    if self.GL then self.GL:_refreshSnapshotFor(self) end
end

function GearLayer:_ownedSet()
    local owned = {}
    for _, g in ipairs(self.player._gearArray or {}) do
        owned[g] = true
    end
    return owned
end

function GearLayer:_firstUnowned()
    local owned = self:_ownedSet()
    for i = 0, GEAR_NUM - 1 do
        if not owned[i] then return i end
    end
    return nil
end

function GearLayer:_build()
    local L = self.layout
    local node = self.node
    self._scrim = UI.scrim(node, W, H, 1)
    UI.halftone(node, W - 190, 6, 180, 92,
        { 0.90, 0.02, 0.10, 0.55 }, 2)
    UI.halftone(node, 4, H - 74, 150, 66,
        { 1, 1, 1, 0.20 }, 2, true)
    self._slash = UI.slashBand(node, L.slashX, H / 2,
        H * 1.45, 15, 14, UI.RED, 3)

    local title, _, slash = UI.title(node, "GEAR SHOP",
        28, H - 6, 36, UI.FONT_BRUSH, 10)
    self._title = title
    self._titleSlash = slash

    self:_buildGrid()
    self:_buildStage()

    self._backBtn = UI.ribbonButton(node, 24, 14, 104, 32,
        "< BACK", function() self:_close() end,
        { color = UI.PANEL_SOFT, size = 16, slant = 12, z = 30 })
end

function GearLayer:_buildGrid()
    local L = self.layout

    local clipper = ax.ClippingNode:create()
    local stencil = ax.DrawNode:create()
    stencil:drawSolidRect(ax.p(0, 0),
        ax.p(L.gridRight - L.gridX + 24, L.gridTop - L.gridBottom + 14),
        ax.c4f(1, 1, 1, 1))

    stencil:setAnchorPoint(ax.p(0, 0))
    stencil:setContentSize(ax.size(
        L.gridRight - L.gridX + 24, L.gridTop - L.gridBottom + 14))
    clipper:setStencil(stencil)
    clipper:setPosition(L.gridX - 12, L.gridBottom - 7)
    self.node:addChild(clipper, 10)
    self._clipper = clipper
    self.listNode = ax.Node:create()
    self.listNode:setPosition(12 - L.gridX, 7 - L.gridBottom)
    clipper:addChild(self.listNode)
    self._listRestY = self.listNode:getPositionY()
    self._scrollY = 0
    self:_refreshList()
    self:_installDrag(clipper)
end

function GearLayer:_refreshList()
    if self._cards then
        for _, c in pairs(self._cards) do c:removeFromParent() end
    end
    self._cards = {}
    self._cardBg = {}
    local L = self.layout
    local owned = self:_ownedSet()
    for i = 0, GEAR_NUM - 1 do
        local gear = GearLayer.GEARS[i + 1]
        local x, y = GearLayer.cardPos(L, i)
        local card = UI.holder(self.listNode, x, y,
            L.cardW + 10, L.cardH, 1)
        local selected = (i == self.currentGear)
        local bg = UI.ribbon(card, 0, 0, L.cardW, L.cardH, 10,
            selected and UI.RED or UI.PANEL, 0)
        self._cardBg[i] = bg
        local icon = Util.sprite(string.format("gear_%02d.png", i))
        if icon then
            icon:setAnchorPoint(ax.p(0.5, 0.5))
            icon:setPosition(24, L.cardH / 2)
            icon:setScale(1.05)
            if owned[i] then icon:setColor(ax.c3b(150, 150, 150)) end
            card:addChild(icon, 1)
        end
        local name = UI.fitLabel(gear.name:upper(), 13,
            L.cardW - 46, UI.WHITE)
        UI.place(card, name, 46, L.cardH - 17, 0, 0.5, 1)
        local price = UI.label(tostring(gear.price), 16, UI.GOLD)
        UI.place(card, price, 46, 16, 0, 0.5, 1)
        local coinWord = UI.label("COIN", 10, UI.DIM)
        local pw = price and price:getContentSize().width or 30
        UI.place(card, coinWord, 50 + pw, 15, 0, 0.5, 1)
        if owned[i] then
            local so = Util.sprite("gear_so.png")
            if so then
                so:setAnchorPoint(ax.p(0.5, 0.5))
                so:setPosition(L.cardW - 16, L.cardH - 13)
                so:setScale(0.62)
                so:setRotation(-8)
                card:addChild(so, 2)
            end
        end
        self._cards[i] = card
    end
end

function GearLayer:_installDrag(clipper)
    local L = self.layout
    local startY, moved, startScroll = nil, 0, 0
    local function inView(touch)
        local p = clipper:convertToNodeSpace(touch:getLocation())
        return p.x >= 0 and p.y >= 0
            and p.x <= L.gridRight - L.gridX + 24
            and p.y <= L.gridTop - L.gridBottom + 14
    end
    local listener = ax.EventListenerTouchOneByOne:create()
    listener:setSwallowTouches(true)
    listener:registerScriptHandler(function(touch)
        if self._leaving or not inView(touch) then return false end
        startY = touch:getLocation().y
        moved = 0
        startScroll = self._scrollY
        if self._snapTween then self._snapTween.done = true end
        return true
    end, ax.Handler.EVENT_TOUCH_BEGAN)
    listener:registerScriptHandler(function(touch)
        if startY == nil then return end
        local y = touch:getLocation().y
        moved = math.max(moved, math.abs(y - startY))

        local target = startScroll + (y - startY)
        if target > 34 then target = 34 + (target - 34) * 0.35 end
        if target < -34 then target = -34 + (target + 34) * 0.35 end
        self._scrollY = target
        self.listNode:setPositionY(self._listRestY + target)
    end, ax.Handler.EVENT_TOUCH_MOVED)
    local function release(touch)
        if startY == nil then return end
        local wasTap = moved < 7
        startY = nil

        local from = self._scrollY
        if from ~= 0 then
            self._snapTween = Transitions.tween(self.listNode,
                0.28, function(e)
                    self._scrollY = from * (1 - e)
                    self.listNode:setPositionY(
                        self._listRestY + self._scrollY)
                end)
        end
        if wasTap and touch then
            local p = self.listNode:convertToNodeSpace(
                touch:getLocation())
            for i = 0, GEAR_NUM - 1 do
                local x, y = GearLayer.cardPos(L, i)
                if p.x >= x and p.x <= x + L.cardW + 10
                    and p.y >= y and p.y <= y + L.cardH then
                    self:_select(i)
                    break
                end
            end
        end
    end
    listener:registerScriptHandler(release,
        ax.Handler.EVENT_TOUCH_ENDED)
    listener:registerScriptHandler(function() release(nil) end,
        ax.Handler.EVENT_TOUCH_CANCELLED)
    clipper:getEventDispatcher()
        :addEventListenerWithSceneGraphPriority(listener, clipper)
end

function GearLayer:_buildStage()
    local L = self.layout
    local stage = UI.holder(self.node, L.stageX, 0,
        L.stageW, H, 10)
    self._stage = stage

    local eq = UI.label("EQUIPPED", 14, { 1, 0.45, 0.50, 1 })
    UI.place(stage, eq, 2, H - 24, 0, 0.5, 1)
    self._ownedNode = UI.holder(stage, 0, H - 66, L.stageW, 38, 1)
    self:_updatePlayerGear()

    self._detailNode = UI.holder(stage, 0, 96, L.stageW, 140, 1)

    self._buyBtn = UI.ribbonButton(stage, 2, 52,
        math.min(L.stageW - 16, 190), 38, "BUY",
        function() self:_onBuy() end,
        { color = UI.RED, size = 19, slant = 14, z = 5 })

    local coinWord = UI.label("COIN", 15, UI.GOLD)
    UI.place(stage, coinWord, 4, 30, 0, 0.5, 1)
    self.coinLabel = UI.label(UI.comma(self.player._coin), 21, UI.GOLD)
    local cw = coinWord and coinWord:getContentSize().width or 40
    UI.place(stage, self.coinLabel, 10 + cw, 30, 0, 0.5, 1)
end

function GearLayer:_updatePlayerGear()
    local L = self.layout
    if not self._ownedNode then return end
    for _, child in ipairs(self._ownedNode:getChildren() or {}) do
        child:removeFromParent()
    end
    local slotW = math.min(54, (L.stageW - 16) / 3)
    for s = 1, 3 do
        local x = (s - 1) * (slotW + 8)
        UI.ribbon(self._ownedNode, x, 0, slotW, 38, 8, UI.PANEL, 0)
        local g = (self.player._gearArray or {})[s]
        if g ~= nil then
            local spr = Util.sprite(string.format("gear_%02d.png", g))
            if spr then
                spr:setAnchorPoint(ax.p(0.5, 0.5))
                spr:setPosition(x + slotW / 2 + 4, 19)
                spr:setScale(0.92)
                self._ownedNode:addChild(spr, 1)
                if self._popSlot == s then
                    UI.pop(spr, 0.05, 1.7, 0.36)
                end
            end
        end
    end
    self._popSlot = nil
end

function GearLayer:_refreshDetail(animate)
    local L = self.layout
    local gear = GearLayer.GEARS[self.currentGear + 1]
    local owned = self:_ownedSet()[self.currentGear]
    local old = self._detailInner
    local inner = UI.holder(self._detailNode, 0, 0, L.stageW, 140, 1)
    self._detailInner = inner

    local icon = Util.sprite(
        string.format("gear_%02d.png", self.currentGear))
    if icon then
        icon:setAnchorPoint(ax.p(0.5, 0.5))
        icon:setPosition(26, 112)
        icon:setScale(1.55)
        inner:addChild(icon, 1)
    end
    local name = UI.fitLabel(gear.name:upper(), 20,
        L.stageW - 58, UI.WHITE)
    UI.place(inner, name, 56, 112, 0, 0.5, 1)
    local y = 80
    for _, line in ipairs(gear.desc) do
        local lab = UI.fitLabel(line, 14, L.stageW - 6,
            { 0.92, 0.92, 0.95, 1 })
        UI.place(inner, lab, 4, y, 0, 0.5, 1)
        y = y - 18
    end
    local price = UI.label(tostring(gear.price) .. " COIN",
        17, UI.GOLD)
    UI.place(inner, price, 4, 14, 0, 0.5, 1)
    self._detailPrice = price

    if old then
        if animate then

            Transitions.tween(old, 0.20, function(e)
                Transitions.cascade(old)
                old:setOpacity(math.floor(255 * (1 - e) + 0.5))
                old:setPositionX(46 * e)
            end, { ease = Transitions.easeIn,
                onDone = function() old:removeFromParent() end })
            UI.enter(inner, 0.06, -38, 0, 0.30)
        else
            old:removeFromParent()
        end
    end

    local slotsFull = #(self.player._gearArray or {}) >= 3
    if owned then
        self._buyBtn:_setLabel("EQUIPPED")
        self._buyBtn:_setColor(UI.PANEL_SOFT)
        self._buyState = "owned"
    elseif slotsFull then
        self._buyBtn:_setLabel("SLOTS FULL")
        self._buyBtn:_setColor(UI.PANEL_SOFT)
        self._buyState = "full"
    elseif self.player._coin < gear.price then
        self._buyBtn:_setLabel("BUY")
        self._buyBtn:_setColor(UI.RED_DIM)
        self._buyState = "poor"
    else
        self._buyBtn:_setLabel("BUY")
        self._buyBtn:_setColor(UI.RED)
        self._buyState = "ready"
    end
end

function GearLayer:_select(i, silent)
    if i == nil then return end
    local changed = (i ~= self.currentGear) or silent
    self.currentGear = i
    if not silent then
        Audio.playEffect(Defines.SELECT_SOUND)
    end

    local L = self.layout
    for j = 0, GEAR_NUM - 1 do
        local card = self._cards and self._cards[j]
        if card then
            if self._cardBg[j] then
                self._cardBg[j]:removeFromParent()
            end
            self._cardBg[j] = UI.ribbon(card, 0, 0,
                L.cardW, L.cardH, 10,
                j == i and UI.RED or UI.PANEL, 0)
            if j == i and changed and not silent then

                local x, y = GearLayer.cardPos(L, j)
                card:setAnchorPoint(ax.p(0.5, 0.5))
                card:setPosition(x + (L.cardW + 10) / 2,
                    y + L.cardH / 2)
                UI.pop(card, 0, 1.06, 0.22)
                Transitions.tween(card, 0.24, function() end,
                    { onDone = function()
                        card:setAnchorPoint(ax.p(0, 0))
                        card:setPosition(x, y)
                        card:setScale(1)
                    end })
            end
        end
    end
    self:_refreshDetail(changed and not silent)
end

function GearLayer:_onBuy()
    if self._leaving then return end
    if self._buyState ~= "ready" then
        Audio.playEffect("asset/Audio/Menu/cancel.ogg")
        UI.shake(self._buyBtn)
        if self._detailPrice then UI.shake(self._detailPrice) end
        return
    end
    local coinBefore = self.player._coin
    local ok = self.player:setGear(self.currentGear)
    if not ok then
        Audio.playEffect("asset/Audio/Menu/cancel.ogg")
        UI.shake(self._buyBtn)
        return
    end
    Audio.playEffect("asset/Audio/Menu/confirm.ogg")

    local sweep = UI.ribbon(self._stage, -30, 52,
        30, 38, 14, { 1, 1, 1, 0.85 }, 6)
    Transitions.tween(sweep, 0.34, function(e)
        Transitions.cascade(sweep)
        sweep:setPositionX(-30 + (self.layout.stageW + 40) * e)
        sweep:setOpacity(math.floor(220 * (1 - e) + 0.5))
    end, { ease = Transitions.easeInOut,
        onDone = function() sweep:removeFromParent() end })
    UI.countTo(self.coinLabel, coinBefore, self.player._coin,
        0.55, function(n) return UI.comma(n) end)
    self._popSlot = #(self.player._gearArray or {})
    self:_updatePlayerGear()
    self:_refreshList()
    local nextGear = self:_firstUnowned()
    if nextGear ~= nil then
        self:_select(nextGear, true)
    else
        self:_refreshDetail(true)
    end
    if self.GL.hud then self.GL.hud:updateGears() end
end

function GearLayer:_playEntrance()

    Transitions.fadeGroup({ self._scrim }, Transitions.DUR.snapshot)
    UI.enter(self._title, 0.05, -56, 0, 0.42)
    UI.sweep(self._titleSlash, 0.16, 0.42)
    UI.enter(self._slash, 0.04, 0, 90, 0.46)
    for i = 0, GEAR_NUM - 1 do
        local card = self._cards and self._cards[i]
        if card then
            UI.enter(card, 0.10 + i * 0.045, -64, 0, 0.40)
        end
    end
    UI.enter(self._stage, 0.22, 72, 0, 0.44)
    UI.enter(self._backBtn, 0.34, -40, 0, 0.36)
end

function GearLayer:_close()
    if self._leaving then return end
    self._leaving = true
    Audio.playEffect("asset/Audio/Menu/cancel.ogg")
    if self.GL.hud then self.GL.hud:updateGears() end

    UI.confirmSweep(self.node, W, H, function()
        Transitions.fadeGroup(Transitions.uiOf(self),
            Transitions.DUR.snapshotOut, { out = true,
                onDone = function()
                    ax.Director:getInstance():popScene()
                    if self.GL.hud then
                        Transitions.hudIn(self.GL.hud.node)
                    end
                    if self.GL._nativeResume then
                        self.GL:_nativeResume()
                    end
                end })
    end)
end

return GearLayer
