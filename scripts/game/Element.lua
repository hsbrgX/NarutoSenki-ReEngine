-- Concrete unit classes: Hero, Flog, Tower, Monster, Bullet.
local ActionManager = require "game.ActionManager"
local Defines = require "game.Defines"
local Util = require "game.util"
local Xml = require "game.xml"
local KTools = require "game.KTools"

local Paths = require "game.Paths"

local ST = Defines.actionState
local AB = Defines.abType

local Element = {}

local function subclass(className)
    local cls = {}
    cls.__index = cls
    setmetatable(cls, { __index = ActionManager })
    function cls.create(delegate)
        local self = ActionManager.new(delegate)
        self._className = className
        return setmetatable(self, cls)
    end
    return cls
end

local Hero = subclass("Hero")
local Flog = subclass("Flog")
local Tower = subclass("Tower")
local Monster = subclass("Monster")
local Bullet = subclass("Bullet")
Element.Hero, Element.Flog, Element.Tower = Hero, Flog, Tower
Element.Monster, Element.Bullet = Monster, Bullet

local function actionList(parsed)
    if not parsed then return nil end
    return parsed.actions or parsed
end

local function itemsAt(parsed, idx0)
    local list = actionList(parsed)
    local a = list and list[idx0 + 1]
    return a and a.items or nil
end

local function dateAt(parsed, idx0)
    local list = actionList(parsed)
    local a = list and list[idx0 + 1]
    if not a then return nil end
    return Xml.readDate(a)
end

local function applyIdleDate(self, actions)
    local d = dateAt(actions, 0)
    if not d then return end
    self._maxHP = tonumber(d.attackValue) or 0
    self._hp = self._maxHP
    self._height = d.attackRangeY
    self._walkSpeed = d.coldDown
    self._originSpeed = d.coldDown
end

local function applyAttackDate(self, d, prefix, idx)
    if not d then return end
    if prefix == "n" then
        self._nattackType = d.attackType
        self._nattackValue = tonumber(d.attackValue) or 0
        self._baseNattackValue = self._nattackValue
        self._nattackRangeX = d.attackRangeX
        self._nattackRangeY = d.attackRangeY
    elseif prefix == "s" then
        self._sattackType[idx] = d.attackType
        self._sattackValue[idx] = tonumber(d.attackValue) or 0
        self._sattackRangeX[idx] = d.attackRangeX
        self._sattackRangeY[idx] = d.attackRangeY
        self._sattackcoldDown[idx] = d.coldDown
        self._sattackCombatPoint[idx] = d.combatPoint
    elseif prefix == "spc" then
        self._spcattackType[idx] = d.attackType
        self._spcattackValue[idx] = tonumber(d.attackValue) or 0
        self._spcattackRangeX[idx] = d.attackRangeX
        self._spcattackRangeY[idx] = d.attackRangeY
        self._spcattackcoldDown[idx] = d.coldDown
    end
end

local function assignArrays(self, actions, withSPC)
    self.idleArray = itemsAt(actions, 0)
    self.walkArray = itemsAt(actions, 1)
    self.hurtArray = itemsAt(actions, 2)
    self.airHurtArray = itemsAt(actions, 3)
    self.knockDownArray = itemsAt(actions, 4)
    self.floatArray = itemsAt(actions, 5)
    self.deadArray = itemsAt(actions, 6)
    self.nattackArray = itemsAt(actions, 7)
    self.skill1Array = itemsAt(actions, 8)
    self.skill2Array = itemsAt(actions, 9)
    self.skill3Array = itemsAt(actions, 10)
    self.skill4Array = itemsAt(actions, 11)
    self.skill5Array = itemsAt(actions, 12)
    if withSPC then
        self.skillSPC5Array = itemsAt(actions, 15)
        self.skillSPC4Array = itemsAt(actions, 16)
        self.skillSPC1Array = itemsAt(actions, 17)
        self.skillSPC2Array = itemsAt(actions, 18)
        self.skillSPC3Array = itemsAt(actions, 19)

        for i, idx in ipairs({ 17, 18, 19 }) do
            applyAttackDate(self, dateAt(actions, idx), "spc", i)
        end
    end
end

-- Compiles XML action programs into timed step lists (anim/delay/event);
-- action indices are positional, exactly as the original reads them.
local function compileActions(self, fpsTable)
    local A = {}
    A.idle = self:createAnimation(self.idleArray, fpsTable.idle, true, false)
    A.walk = self:createAnimation(self.walkArray, fpsTable.walk, true, false)
    A.hurt = self:createAnimation(self.hurtArray, 10.0, false, fpsTable.hurtReturn)
    A.airHurt = self:createAnimation(self.airHurtArray, 10.0, false, false)
    A.knockDown = self:createAnimation(self.knockDownArray, 10.0, false, fpsTable.knockReturn)
    A.float = self:createAnimation(self.floatArray, 10.0, false, false)
    A.dead = self:createAnimation(self.deadArray, 10.0, false, false)
    A.nattack = self:createAnimation(self.nattackArray, 10.0, false, fpsTable.nattackReturn)

    if fpsTable.monster then
        self._actions = A
        self._baseActions = {}
        for k, v in pairs(A) do self._baseActions[k] = v end
        return
    end
    A.skill1 = self:createAnimation(self.skill1Array, 10.0, false, true)
    A.skill2 = self:createAnimation(self.skill2Array, 10.0, false, true)
    A.skill3 = self:createAnimation(self.skill3Array, 10.0, false, true)
    A.skill4 = self:createAnimation(self.skill4Array, 10.0, false, true)
    A.skill5 = self:createAnimation(self.skill5Array, 10.0, false, true)
    A.spc1 = self:createAnimation(self.skillSPC1Array, 10.0, false, false)
    A.spc2 = self:createAnimation(self.skillSPC2Array, 10.0, false, false)
    A.spc3 = self:createAnimation(self.skillSPC3Array, 10.0, false, false)
    A.spc4 = self:createAnimation(self.skillSPC4Array, 10.0, false, false)
    A.spc5 = self:createAnimation(self.skillSPC5Array, 10.0, false, false)
    self._actions = A
    self._baseActions = {}
    for k, v in pairs(A) do self._baseActions[k] = v end
end

local function setShadowSprite(self)
    local GL = self._delegate
    if not GL or not GL.shadowBatch then return end
    local spr = Util.sprite("shadows.png")
    if not spr then return end
    spr:setAnchorPoint(ax.p(0.5, 0.5))
    spr:setPosition(self.x, self.y)
    GL.shadowBatch:addChild(spr)
    self._shadow = spr
end

function Hero:setShadows()
    if self._shadow then return end
    setShadowSprite(self)
end

function Hero:setID(name, role, group)
    self._character = name
    self._role = role
    self._group = group
    self._anchorX, self._anchorY = 0.5, 0
    self.sprite:setAnchorPoint(ax.p(0.5, 0))

    local dir = Paths.heroDir(name)
    Util.loadSheet(dir .. "/" .. name .. ".plist")
    local actions = Xml.loadFile(Util.path(dir .. "/" .. name .. ".xml"))
    applyIdleDate(self, actions)

    if self._level == 1 and not self._coinInitialized then
        self._coin = 50
        self._gearArray = {}
        self._coinInitialized = true
    end
    assignArrays(self, actions, true)
    applyAttackDate(self, dateAt(actions, 7), "n")
    for i = 1, 5 do
        applyAttackDate(self, dateAt(actions, 7 + i), "s", i)
    end
    if name == "Minato" then
        self._sattackisDouble[1] = true
    end
    if name == "Kiba" then
        self._isBati = true
    end
    if name == "Kakuzu" and not self._heartEffect then
        local spr = Util.sprite("Heart_Effect_00.png")
        if spr then

            local w = 62
            local f = Util.frame("Kakuzu_Walk_01.png")
            if f then
                local r = f:getRect()
                if r and r.width and r.width > 0 then w = r.width end
            end
            spr:setPosition(w + 40, 70)
            self.node:addChild(spr, 10)
            self._heartEffect = spr
        end
    end
    self:initAction()
    self._acceptsAttack = true

end

function Hero:initAction()
    compileActions(self, { idle = 5.0, walk = 10.0, hurtReturn = true, knockReturn = true, nattackReturn = true })
end

function Hero:setHPbar()
    local HPBar = require "game.HPBar"
    if self._hpBar then
        self._hpBar.node:removeFromParent()
        self._hpBar = nil
    end
    local GL = self._delegate
    local playerGroup = GL and GL.currentPlayer and GL.currentPlayer._group
    local fg
    if self._group ~= playerGroup then
        fg = "hp_bar_r.png"
    elseif self._role == "Player" then
        fg = "hp_bar.png"
    else
        fg = "hp_bar_b.png"
    end
    local bar = HPBar.create(self, fg)
    self._hpBar = bar
    bar.y = self._height
    self.node:addChild(bar.node)
    bar:loseHP(self:getHpPercent())

    self:changeHPbar()
end

function Hero:changeHPbar()
    local thresholds = { 500, 1000, 1500, 2000, 2500 }
    if self._level < 6 and self._exp >= thresholds[self._level] then
    self._level = self._level + 1
    local lv = self._level
    local hpGain = ({ [2] = 500, [3] = 1000, [4] = 2000, [5] = 2500, [6] = 3000 })[lv] or 0
    local atkGain = ({ [2] = 9, [3] = 18, [4] = 27, [5] = 36, [6] = 45 })[lv] or 0
    local rebornGain = ({ [2] = 1, [3] = 2, [4] = 3, [5] = 4, [6] = 5 })[lv] or 0
    self._maxHP = self._maxHP + hpGain
    self._nattackValue = self._nattackValue + atkGain
    self._rebornTime = self._rebornTime + rebornGain
    local GL = self._delegate
    if lv == 2 then

        self._ckr = self._ckr + 15001
        self._isCanOugis1 = true
        if self._role == "Player" and GL and GL.hud then
            GL.hud:removeOugisMark(1)
            GL.hud:updateProgressMark(self)
        end

        if self._role == "Player" and self._character == "Kakuzu" and self.hearts < 1 and GL and GL.hud and GL.hud.skill4Button then
            GL.hud.skill4Button:setLock()
        end
        if self._role == "Player" and self._character == "Lee" and self.bamen < 1 and GL and GL.hud and GL.hud.skill4Button then
            GL.hud.skill4Button:setLock()
        end
    elseif lv == 4 then
        self._ckr2 = self._ckr2 + 25001
        self._isCanOugis2 = true
        if self._role == "Player" and GL and GL.hud then
            GL.hud:removeOugisMark(2)
            GL.hud:updateProgressMark(self)
        end

        if self._role == "Player" and self._character == "Kakuzu" and GL and GL.hud and GL.hud.skill5Button then
            GL.hud.skill5Button:setLock()
        end
        if self._role == "Player" and self._character == "Lee" and self.bamen < 3 and GL and GL.hud and GL.hud.skill5Button then
            GL.hud.skill5Button:setLock()
        end
    end
    end

    if self._hpBar then
        local want = string.format("hp_bottom%d.png", self._level)
        if self._hpBar.bottomFrameName ~= want then
            self._hpBar:setBottomFrame(want)
            self._hpBar:loseHP(self:getHpPercent())
        end
    end
end

function Hero:dealloc()
    if self._removed then return end
    local GL = self._delegate

    if self._character ~= "Minato" and self._monsterArray then
        local list = {}
        for _, mon in ipairs(self._monsterArray) do list[#list + 1] = mon end
        for _, mon in ipairs(list) do
            if GL then GL:removeUnit(mon) end
        end
        self._monsterArray = {}
    end
    local role = self._role
    if role == "Clone" or role == "Kuilei" or role == "Summon" then

        local master = self._master
        if self._character == "DevaPath" and master then
            master._skillChangeBuffValue = 0
        end

        if master and master._role == "Player" and GL and GL.hud then
            local ch = self._character
            if (ch == "MaskFudon" or ch == "MaskRaidon" or ch == "MaskKadon")
                and master.hearts and master.hearts > 0
                and GL.hud.skill4Button then
                GL.hud.skill4Button:unLock()
            elseif ch == "Sanshouuo" and GL.hud.skill4Button then
                GL.hud.skill4Button:unLock()
            elseif ch == "Saso" and GL.hud.skill5Button then
                GL.hud.skill5Button:unLock()
            elseif ch == "DevaPath" and GL.hud.skill5Button then
                GL.hud.skill5Button:unLock()
            end
        end
        if master and (self._character == "Akamaru" or self._character == "Karasu"
            or self._character == "Parents") then
            master:setActionResume()
        end
        if GL then GL:removeUnit(self) end
        return
    end

    if self._character == "Roshi" or self._character == "Han" then
        if GL then GL:removeUnit(self) end
        return
    end

    if self._character == "Shikamaru" or self._character == "Choji" then

        if GL then
            for _, hero in ipairs(GL._CharacterArray or {}) do
                if hero._isSticking and hero._actionState ~= ST.DEAD then
                    hero:removeLostBlood()
                    hero:idle()
                end
            end
        end
    elseif self._character == "Kiba" then
        self._kibaAwakened = false
        self._isBati = true
        if self._restoreSlot then
            self:_restoreSlot("idle") self:_restoreSlot("walk") self:_restoreSlot("nattack")
        end
        if self._role == "Player" and GL and GL.hud then
            if GL.hud.skill1Button then GL.hud.skill1Button:unLock() end
            if GL.hud.skill2Button then GL.hud.skill2Button:setLock() end
            if GL.hud.skill3Button then GL.hud.skill3Button:setLock() end
        end
    elseif self._character == "Hidan" then

        if self._role == "Player" and GL and GL.hud and GL.hud.skill1Button then
            GL.hud.skill1Button:unLock()
        end
    end

    if self._hpBar then
        self._hpBar.node:removeFromParent()
        self._hpBar = nil
    end
    local delay
    if GL and GL.endless and GL.endlessRespawn ~= nil then
        delay = GL.endlessRespawn
    elseif self.rebornLabelTime == 3 then
        delay = 3.0
    else
        delay = self._rebornTime
    end

    local skull = Util.sprite("skull.png")
    local skullW = 0
    if skull then
        local ss = skull:getContentSize()
        skullW = ss.width or 0
        skull:setPosition(self.x, self.y + (self.contentH or 0) / 2)
        if GL then GL:addChild(skull, 5000) end
        self.rebornSprite = skull
    end
    local label = Util.bmLabel(tostring(math.floor(delay)), "asset/Font/1.fnt", 0.3)
    if label then
        label:setPosition(self.x + skullW, self.y + (self.contentH or 0) / 2)
        if GL then GL:addChild(label, 5001) end
        self.rebornLabel = label
    end
    self.rebornLabelTime = delay
    self:schedule("countDown", 1.0, function(u) u:countDown() end)
    self:scheduleOnce("reborn", delay, function(u) u:reborn(0) end)
end

function Hero:countDown()
    self.rebornLabelTime = self.rebornLabelTime - 1
    if self.rebornLabel then
        if self.rebornLabelTime >= 0 then
            self.rebornLabel:setString(tostring(math.floor(self.rebornLabelTime)))
        end
    end
end

function Hero:reborn(_dt)
    local GL = self._delegate
    self:unschedule("countDown")
    if self.rebornSprite then
        self.rebornSprite:removeFromParent()
        self.rebornSprite = nil
    end
    if self.rebornLabel then
        self.rebornLabel:removeFromParent()
        self.rebornLabel = nil
    end
    self:setPosition(self._spawnPoint.x, self._spawnPoint.y)
    self.node:setLocalZOrder(-math.floor(self.y))
    self._acceptsAttack = true

    self._dmgContrib = nil
    self:setOpacity(255)
    self:setVisible(true)
    if self._shadow then self._shadow:setVisible(true) end
    self._hp = self._maxHP
    self:setHPbar()
    self._actionState = ST.HURT
    self:idle()
    if self._level < 4 and GL then
        local bonus = (self._group == "Konoha") and GL.kEXPBound or GL.aEXPBound
        self._exp = self._exp + (bonus or 0)
        self:changeHPbar()

        if GL.hud and GL:isHudSubject(self) then GL.hud:setEXPLose() end
    end
    if self._role ~= "Player" then

        if not (GL and GL.testing and self == GL.testingDummy
            and GL.testingStay) then
            local cerror = 0
            if cerror ~= 1 then
                self:doAI()
            end
        end
    end
end

function Flog:setID(name, role, group)
    self._character = name
    self._role = role or "Flog"
    self._group = group
    self._anchorX, self._anchorY = 0.5, 0
    self.sprite:setAnchorPoint(ax.p(0.5, 0))
    Util.loadSheet(Paths.get("Hero", string.format("Flog/%s.plist", name)))
    local actions = Xml.loadFile(Util.path(Paths.get("Hero", string.format("Flog/%s.xml", name))))
    applyIdleDate(self, actions)
    self._killNum = 0
    self._coin = 50
    self._coinInitialized = true
    assignArrays(self, actions, false)
    applyAttackDate(self, dateAt(actions, 7), "n")
    for i = 1, 5 do
        applyAttackDate(self, dateAt(actions, 7 + i), "s", i)
    end
    self:initAction()
    self._acceptsAttack = true

    self._randomPosX = 0
    self._randomPosY = 0
end

function Flog:initAction()
    compileActions(self, { idle = 5.0, walk = 10.0, hurtReturn = true, knockReturn = true, nattackReturn = true })
end

function Flog:setHPbar()
    local HPBar = require "game.HPBar"
    if self._hpBar then
        self._hpBar.node:removeFromParent()
        self._hpBar = nil
    end
    local GL = self._delegate
    local playerGroup = GL and GL.currentPlayer and GL.currentPlayer._group
    local fg = (self._group ~= playerGroup) and "flog_bar_r.png" or "flog_bar.png"
    local bar = HPBar.create(self, fg)
    self._hpBar = bar
    bar.y = self._height
    self.node:addChild(bar.node)
    bar:loseHP(self:getHpPercent())
end

function Flog:setAI(_dt)
    local st = self._actionState
    if not (st == ST.IDLE or st == ST.WALK or st == ST.ATTACK) then return end
    if self._randomPosY == 0 then
        self._randomPosY = Util.random(8) + 4
        self._randomPosX = Util.random(32) + 20
    end
    local target = self._mainTarget
    if target and (target._actionState == ST.DEAD or target._isWudi
        or not target._isVisable or target._group == self._group) then
        target = nil
        self._mainTarget = nil
    end
    if not target then
        target = self:findEnemy("Flog")
        if not target then target = self:findEnemy("Hero", 64) end
        if not target then target = self:findEnemy("Tower") end
    end
    if target then
        local spx = target.x - self.x
        local spy = target.y - self.y
        if math.abs(spx) > self._randomPosX or math.abs(spy) > self._randomPosY then
            if target._className == "Hero" and math.abs(spx) > 64 then
                self._mainTarget = nil
                return
            end
            local nx, ny = Util.normalize(spx, spy)
            self:walk({ x = nx, y = ny })
        else
            if self._actionState ~= ST.ATTACK then
                self:changeSide({ x = spx })
                self:attack(AB.NAttack)
            end
        end
    else
        local laneY = self._mainPosY or self.y
        if math.abs(self.y - laneY) > 8 then
            local dirY = (laneY > self.y) and 1 or -1
            local dx = (self._group == "Konoha") and 1 or -1
            local nx, ny = Util.normalize(dx, dirY)
            self:walk({ x = nx, y = ny })
        else
            self:walk({ x = (self._group == "Konoha") and 1 or -1, y = 0 })
        end
    end
end

function Flog:dealloc()
    if self._removed then return end
    self:unschedule("setAI")
    self._actionState = ST.DEAD
    self:stopAllActions()
    local GL = self._delegate
    if GL then GL:removeUnit(self) end
end

function Tower:setID(name, role, group)
    self._character = name
    self._role = role or "Tower"
    self._group = group
    self._anchorX, self._anchorY = 0.5, 0.5
    self.sprite:setAnchorPoint(ax.p(0.5, 0.5))

    local path = Paths.get("Tower",
        (name == "Center") and "CenterDate.xml" or "TowerDate.xml")
    local actions = Xml.loadFile(Util.path(path))
    applyIdleDate(self, actions)
    self._coin = 50
    self._coinInitialized = true
    assignArrays(self, actions, false)
    self:initAction()
    self._acceptsAttack = true
end

function Tower:initAction()
    compileActions(self, { idle = 5.0, walk = 10.0, hurtReturn = false, knockReturn = false, nattackReturn = false })
end

function Tower:setHPbar()
    local HPBar = require "game.HPBar"
    if self._hpBar then
        self._hpBar.node:removeFromParent()
        self._hpBar = nil
    end
    local GL = self._delegate
    local playerGroup = GL and GL.currentPlayer and GL.currentPlayer._group
    local fg = (self._group ~= playerGroup) and "hp_bar_r.png" or "hp_bar.png"
    local bar = HPBar.create(self, fg)
    self._hpBar = bar
    bar.y = self._height
    self.node:addChild(bar.node)
    bar.node:setVisible(false)
    bar:loseHP(self:getHpPercent())
end

function Tower:dealloc()
    if self._removed then return end
    self._actionState = ST.DEAD
    local GL = self._delegate
    if GL then GL:removeUnit(self) end
end

function Monster:setID(name, role, group)
    self._character = name
    self._role = role or "Mon"
    self._group = group
    self._anchorX, self._anchorY = 0.5, 0
    self.sprite:setAnchorPoint(ax.p(0.5, 0))

    Util.loadSummonSheet(name, "Monster")
    local actions = Xml.loadFile(Util.path(Paths.get("Hero", string.format("Monster/%s.xml", name))))
    applyIdleDate(self, actions)
    self._coin = 50
    self._coinInitialized = true
    assignArrays(self, actions, true)
    applyAttackDate(self, dateAt(actions, 7), "n")
    for i = 1, 5 do
        applyAttackDate(self, dateAt(actions, 7 + i), "s", i)
    end
    self:initAction()

end

function Monster:initAction()
    local noReturn = self._character == "Kage" or self._character == "KageHand"
        or self._character == "FudonSRK" or self._character == "FudonSRK2"
        or self._character == "Kubi"
    compileActions(self, {
        idle = 5.0, walk = 10.0, hurtReturn = false, knockReturn = false,
        nattackReturn = not noReturn, monster = true,
    })
end

function Monster:setHPbar()
    local HPBar = require "game.HPBar"
    if self._hpBar then
        self._hpBar.node:removeFromParent()
        self._hpBar = nil
    end
    local GL = self._delegate
    local playerGroup = GL and GL.currentPlayer and GL.currentPlayer._group
    local fg = (self._group ~= playerGroup) and "hp_bar_r.png" or "hp_bar_b.png"
    local bar = HPBar.create(self, fg)
    self._hpBar = bar
    bar.y = self._height
    self.node:addChild(bar.node)
    bar:loseHP(self:getHpPercent())
    self:changeHPbar()
end

function Monster:changeHPbar()
    local thresholds = { 500, 1000, 1500, 2000, 2500 }
    if self._level < 6 and self._exp >= thresholds[self._level] then
        self._level = self._level + 1
        local lv = self._level
        local hpGain = ({ [2] = 1000, [3] = 1500, [4] = 2000, [5] = 2500, [6] = 3000 })[lv] or 0
        local atkGain = ({ [2] = 9, [3] = 18, [4] = 27, [5] = 36, [6] = 48 })[lv] or 0
        self._maxHP = self._maxHP + hpGain
        self._nattackValue = self._nattackValue + atkGain
    end

    if self._hpBar then
        local want = string.format("hp_bottom%d.png", self._level)
        if self._hpBar.bottomFrameName ~= want then
            self._hpBar:setBottomFrame(want)
            self._hpBar:loseHP(self:getHpPercent())
        end
    end
end

function Monster:setAI(_dt)
    local name = self._character
    local GL = self._delegate

    if name == "Kage" then
        if GL then
            for _, hero in ipairs(GL._CharacterArray or {}) do
                if hero._group ~= self._group and hero._actionState ~= ST.DEAD
                    and hero._actionState ~= ST.O2ATTACK and not hero._isWudi
                    and not hero._isBati and hero._isVisable then
                    local edge = math.abs(hero.x - self.x) - self.contentW / 2 - hero.contentW / 2
                    local dy = math.abs(hero.y - self.y)
                    if math.abs(edge) < 32 and dy < 48 and not self._monsterArray then
                        self:setMon("KageHand")
                        self:unschedule("setAI")
                        return
                    end
                end
            end
        end
        return
    end

    if name == "Mouse" then
        if not self:findEnemy("Hero") then self._mainTarget = nil end
    elseif name == "Spider" or name == "ClayBird" then
        if not self:findEnemy("Hero") then
            if not self:findEnemy("Tower") then self._mainTarget = nil end
        end
    elseif name == "FudonSRK" or name == "FudonSRK2" then

    else
        if not self:findEnemy("Hero") then
            if not self:findEnemy("Flog") then self._mainTarget = nil end
        end
    end
    local target = self._mainTarget
    if target then

        local ty = (target._originY ~= 0) and target._originY or target.y
        local sy = (self._originY ~= 0) and self._originY or self.y
        local spx = target.x - self.x
        local spy = ty - sy
        if name == "FudonSRK" or name == "FudonSRK2" then
            if math.abs(spx) > 48 or math.abs(spy) > 32 then

                self._actionState = ST.WALK
                local nx, ny = Util.normalize(spx, spy)
                self:walk({ x = nx, y = ny })
            else
                if target._role == "Player" or target._role == "Com" then
                    self:stopAllActions()
                    self:dealloc()
                end
            end
        elseif name == "Traps" then

            if math.abs(spx) <= 32 and math.abs(spy) <= 32 then
                self:attack(AB.NAttack)
            end
        else
            if math.abs(spx) > 32 or math.abs(spy) > 16 then
                if name ~= "Dogs" and name ~= "Mine" and name ~= "Traps"
                    and name ~= "Yominuma" and name ~= "Tsukuyomi" then
                    local nx, ny = Util.normalize(spx, spy)
                    self:walk({ x = nx, y = ny })
                end
            else
                if name == "Mine" then

                    if target._role == "Player" or target._role == "Com" then
                        self:attack(AB.NAttack)
                        self:unschedule("setAI")
                    end
                else
                    self:changeSide({ x = spx })
                    self:attack(AB.NAttack)
                    if name ~= "SmallSlug" then
                        self:unschedule("setAI")
                    end
                end
            end
        end
    else
        if name == "Rocket" or name == "Spider" or name == "ClayBird" then
            self:stepOn()
        else
            self:idle()
        end
    end
end

function Monster:setDirectMove(length, delay, isReverse)
    local dir = self._isFlipped and -1 or 1
    local tx = self.x + dir * length
    if isReverse then
        local sx = self.x
        self:_moveTo(delay, tx, self.y, function(u)
            u:_moveTo(delay, sx, u.y, function(u2) u2:dealloc() end)
        end)
    else
        self:_moveTo(delay, tx, self.y, function(u) u:dealloc() end)
    end
end

function Monster:setEaseIn(length, rate)
    local dir = self._isFlipped and -1 or 1
    local tw = self:_addTween({
        kind = "moveTo", dur = 1.0, tx = self.x + dir * length, ty = self.y,
        rate = rate, onDone = function(u) u:dealloc() end,
    })
    return tw
end

function Monster:setDirectMoveBy(target, delay)
    local dx, dy = 16, 0
    if target then
        dx = (target.x >= self.x) and 16 or -16
        dy = (target.y >= self.y) and 16 or -16
    end
    self._directMoveBy = self:_moveBy(0.1, dx, dy)

    local tw = self._directMoveBy
    tw.onDone = function(u)
        if not u._removed then
            u._directMoveBy = u:_moveBy(0.1, dx, dy)
            u._directMoveBy.onDone = tw.onDone
        end
    end
    self:scheduleOnce("dealloc", delay, function(u) u:dealloc() end)
end

function Monster:setResume()
    if self._secmaster then
        self._secmaster:dealloc()
    elseif self._master and self._master._character == "Shikamaru" then
        self._master:idle()
    end
end

function Monster:dealloc()

    self:unschedule("setAI")
    if self._removed then return end
    local name = self._character
    local GL = self._delegate
    if name == "FudonSRK" or name == "FudonSRK2" then

        self._actionState = ST.DEAD
        self:stopAllActions()
        if self._actions.dead then
            local steps = {}
            for _, s in ipairs(self._actions.dead.steps) do steps[#steps + 1] = s end
            steps[#steps + 1] = { kind = "call", fn = function(u) if GL then GL:removeUnit(u) end end }
            self:_runProgram({ steps = steps, isRepeat = false, isReturn = false })
        else
            if GL then GL:removeUnit(self) end
        end
        return
    end
    if name == "HiraishinMark" then
        local master = self._master
        if master then
            master._isCanSkill1 = false
            master:setActionResume()
            master:scheduleOnce("enableSkill1", self._sattackcoldDown[1] or 0, function(u) u:enableSkill1() end)
            if master._role == "Player" and GL and GL.hud and GL.hud.skill1Button then
                GL.hud.skill1Button:setDisplayFrame("Minato_skill1.png")
                GL.hud.skill1Button._clickNum = GL.hud.skill1Button._clickNum + 1
                if GL.clearDoubleClick then GL:clearDoubleClick() end
            end

            if master._monsterArray then
                local marks = {}
                for _, mon in ipairs(master._monsterArray) do
                    if mon._character == "HiraishinMark" then marks[#marks + 1] = mon end
                end
                for _, mon in ipairs(marks) do
                    if mon ~= self and GL then GL:removeUnit(mon) end
                end
            end
        end
        if GL then GL:removeUnit(self) end
        return
    end
    if name == "KageHand" or name == "Kage" then
        self._actionState = ST.DEAD
        self:stopAllActions()
        if self._actions.dead then
            local steps = {}
            for _, s in ipairs(self._actions.dead.steps) do steps[#steps + 1] = s end
            steps[#steps + 1] = { kind = "call", fn = function(u)
                if GL then GL:removeUnit(u) end
                u:setResume()
            end }
            self:_runProgram({ steps = steps, isRepeat = false, isReturn = false })
        else
            if GL then GL:removeUnit(self) end
            self:setResume()
        end
        return
    end
    if GL then GL:removeUnit(self) end
end

function Bullet:setID(name, role, group)
    self._character = name
    self._role = role or "Bullet"
    self._group = group

    self._anchorX, self._anchorY = 0.5, 0.5

    Util.loadSummonSheet(name, "Bullet")
    local actions = Xml.loadFile(Util.path(Paths.get("Hero", string.format("Bullet/%s.xml", name))))

    self.idleArray = itemsAt(actions, 0)
    self.nattackArray = itemsAt(actions, 7)
    applyAttackDate(self, dateAt(actions, 7), "n")
    if name == "Amaterasu" or name == "SusanoTama" then
        self.deadArray = itemsAt(actions, 6)
    end
    self:initAction()
end

function Bullet:initAction()
    local A = {}
    A.idle = self:createAnimation(self.idleArray, 5.0, true, false)
    A.nattack = self:createAnimation(self.nattackArray, 10.0, true, false)
    if self.deadArray then
        A.dead = self:createAnimation(self.deadArray, 10.0, false, false)
    end
    self._actions = A
    self._baseActions = {}
    for k, v in pairs(A) do self._baseActions[k] = v end
end

function Bullet:setAttack()
    self:attack(AB.NAttack)
end

function Bullet:setDirectMove(length, delay, isReverse)
    local dir = self._isFlipped and -1 or 1
    local tx = self.x + dir * length
    if isReverse then
        local sx = self.x
        self:_moveTo(delay, tx, self.y, function(u)
            u:_moveTo(delay, sx, u.y, function(u2) u2:dealloc() end)
        end)
    else
        self:_moveTo(delay, tx, self.y, function(u) u:dealloc() end)
    end
end

function Bullet:setEaseIn(length, rate)
    local dir = self._isFlipped and -1 or 1
    return self:_addTween({
        kind = "moveTo", dur = 1.0, tx = self.x + dir * length, ty = self.y,
        rate = rate, onDone = function(u) u:dealloc() end,
    })
end

function Bullet:dealloc()
    if self._removed then return end
    local GL = self._delegate
    self:stopAllActions()
    if self._character == "Amaterasu" then
        if self._actions.dead then
            local steps = {}
            for _, s in ipairs(self._actions.dead.steps) do steps[#steps + 1] = s end
            steps[#steps + 1] = { kind = "call", fn = function(u) if GL then GL:removeUnit(u) end end }
            self:_runProgram({ steps = steps, isRepeat = false, isReturn = false })
        else
            if GL then GL:removeUnit(self) end
        end
        return
    end
    if self._character == "HiraishinKunai" then
        local master = self._master
        if master then
            if master._actionState == ST.SATTACK then
                master._actionState = ST.ATTACK
            end
            master._markPoint = { x = self.x, y = self._originY }
            master:changeAction2()
            master._isCanSkill2 = true
            master:sAttack(AB.SKILL2)
            ActionManager._arrayRemove(master, self)
        end
        if GL then GL:removeUnit(self) end
        return
    end
    if GL then GL:removeUnit(self) end
end

return Element
