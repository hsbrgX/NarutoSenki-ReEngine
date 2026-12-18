-- Base class of every fighting unit (hero, flog, tower, monster, bullet).
local Defines = require "game.Defines"
local Util = require "game.util"

local Translator = require "game.Translator"
local Audio = require "game.Audio"
local KTools = require "game.KTools"

local ST = Defines.actionState
local AB = Defines.abType
local GT = Defines.gearType

local ActionManager = {}
ActionManager.__index = ActionManager

local INT_EVENTS = Translator.INT_EVENTS

function ActionManager.new(delegate)
    local self = setmetatable({}, ActionManager)
    self._delegate = delegate
    self._className = "ActionManager"

    self.node = ax.Node:create()
    self.sprite = ax.Sprite:create()
    self.node:addChild(self.sprite, 0)
    self.x, self.y = 0, 0
    self.contentW, self.contentH = 0, 0

    self._timers = {}
    self._track = nil
    self._tweens = {}
    self._paused = false
    self._frozen = false
    self._removed = false

    self._actionState = ST.WALK
    self._deadNum = 0
    self._flogNum = 0
    self._killNum = 0
    self._assistNum = 0
    self._coin = 0
    self._slayer = nil
    self._sticker = nil
    self._mainTarget = nil
    self.isHurtingTower = false
    self._isFlipped = false
    self._isHitOne = false
    self._isCatchOne = false
    self._isHealling = false
    self._isVisable = true
    self._charNO = 0
    self._healBuffValue = 0
    self._dehealBuffValue = 0
    self._powerUPBuffValue = 0
    self._skillUPBuffValue = 0
    self._skillChangeBuffValue = 0
    self._heartEffect = nil
    self._healBuffEffect = nil
    self._powerBuffEffect = nil
    self._skillBuffEffect = nil
    self._dehealBuffEffect = nil
    self._healItemEffect = nil
    self._speedItemEffect = nil
    self._buffStartTime = 0
    self._debuffStartTime = 0
    self._knockLength = 0
    self._knockDiretion = false
    self._isAllAttackLocked = false
    self._isOnlySkillLocked = false
    self._isWudi = false
    self._isTaunt = false
    self._isBati = false
    self._isSuicide = false
    self._isSticking = false
    self._isPausing = false
    self._markPoint = { x = 0, y = 0 }
    self._startPoint = { x = 0, y = 0 }
    self._isAI = false
    self._isControled = false
    self._role = nil
    self._group = nil
    self._character = nil
    self._gearArray = nil
    self.rebornLabelTime = 0
    self.battleCondiction = 0
    self.isBaseDanger = false
    self._hpBar = nil
    self._shadow = nil
    self._originY = 0
    self._backY = 0
    self._DiretionY = 0
    self.lostBloodValue = 0
    self.gearCKRValue = 0
    self.gearRecoverValue = 0
    self.hearts = 0
    self.bamen = 0
    self.isAttackGainCKR = false
    self.isPofang = false
    self.isHujia = false
    self.isGearCD = false
    self._isCanGear00 = false
    self._isCanGear03 = false
    self._isCanGear06 = false
    self._walkSpeed = 0
    self._originSpeed = 0
    self._maxHP = 0
    self._hp = 0
    self._ckr = 0
    self._ckr2 = 0
    self._gardValue = 0
    self._exp = 0
    self._level = 1
    self._height = 0
    self._rebornTime = 5
    self._spawnPoint = { x = 0, y = 0 }
    self._master = nil
    self._controler = nil
    self._secmaster = nil
    self._nattackValue = 0
    self._nattackType = nil
    self._nattackRangeX = 0
    self._nattackRangeY = 0
    self._sattackValue = {}
    self._sattackType = {}
    self._sattackRangeX = {}
    self._sattackRangeY = {}
    self._sattackcoldDown = {}
    self._sattackisDouble = {}
    self._sattackCombatPoint = {}
    for i = 1, 5 do
        self._sattackValue[i] = 0
        self._sattackRangeX[i] = 0
        self._sattackRangeY[i] = 0
        self._sattackcoldDown[i] = 0
        self._sattackisDouble[i] = false
        self._sattackCombatPoint[i] = 0
    end
    self._attackValue = 0
    self._attackType = nil
    self._attackRangeX = 0
    self._attackRangeY = 0
    self._spcattackValue = {}
    self._spcattackType = {}
    self._spcattackRangeX = {}
    self._spcattackRangeY = {}
    self._spcattackcoldDown = {}
    for i = 1, 3 do
        self._spcattackValue[i] = 0
        self._spcattackRangeX[i] = 0
        self._spcattackRangeY[i] = 0
        self._spcattackcoldDown[i] = 0
    end
    self._tempAttackValue1 = nil
    self._tempcoldDown1 = 0
    self._tempAttackType = nil
    self._effectType = nil
    self._hurtFromLeft = false
    self._hurtFromRight = false
    self._damageArray = {}
    self.damageEffectCount = 0
    self._monsterArray = nil
    self._velocity = { x = 0, y = 0 }
    self._desiredPosition = { x = 0, y = 0 }
    self._isCanSkill1 = true
    self._isCanSkill2 = true
    self._isCanSkill3 = true
    self._isCanItem1 = true
    self._isCanOugis1 = false
    self._isCanOugis2 = false
    self.enemyCombatPoint = 0
    self.friendCombatPoint = 0

    self.idleArray = nil
    self.walkArray = nil
    self.hurtArray = nil
    self.airHurtArray = nil
    self.knockDownArray = nil
    self.floatArray = nil
    self.deadArray = nil
    self.nattackArray = nil
    self.skill1Array = nil
    self.skill2Array = nil
    self.skill3Array = nil
    self.skill4Array = nil
    self.skill5Array = nil
    self.skillSPC1Array = nil
    self.skillSPC2Array = nil
    self.skillSPC3Array = nil
    self.skillSPC4Array = nil
    self.skillSPC5Array = nil
    self._actions = {}
    self._acceptsAttack = false
    self._time = 0
    return self
end

function ActionManager:getPositionX() return self.x end
function ActionManager:getPositionY() return self.y end
function ActionManager:getPosition() return self.x, self.y end

function ActionManager:_syncZOrder()
    if self._zPinned then return end
    local GL = self._delegate
    if GL and GL._ougisPaused and GL.ougisChar == self then return end
    local gy, st = self.y, self._actionState
    if (st == ST.FLOAT or st == ST.JUMP or st == ST.AIRHURT)
        and self._originY and self._originY ~= 0 then
        gy = self._originY
    end
    local z = -math.floor(gy)
    if self.node:getLocalZOrder() ~= z then self.node:setLocalZOrder(z) end
end
function ActionManager:setPosition(x, y)
    self.x, self.y = x, y
    self.node:setPosition(x, y)
    self:_syncZOrder()
end
function ActionManager:getContentSize() return { width = self.contentW, height = self.contentH } end
function ActionManager:getCharacter() return self._character end
function ActionManager:getRole() return self._role end
function ActionManager:getGroup() return self._group end
function ActionManager:getHP() return self._hp end
function ActionManager:getMaxHP() return self._maxHP end
function ActionManager:getCKR() return self._ckr end
function ActionManager:getCKR2() return self._ckr2 end
function ActionManager:getLV() return self._level end
function ActionManager:getEXP() return self._exp end
function ActionManager:getHpPercent()
    if self._maxHP == 0 then return 0 end
    return self._hp / self._maxHP
end
function ActionManager:setFlipX(f)
    self.sprite:setFlippedX(f and true or false)
end
function ActionManager:setOpacity(o)
    self.sprite:setOpacity(o)
end
function ActionManager:getOpacity()
    return self.sprite:getOpacity()
end
function ActionManager:setVisible(v)
    self.node:setVisible(v and true or false)
end

function ActionManager:schedule(name, interval, fn)
    for _, t in ipairs(self._timers) do
        if t.name == name then t.interval = interval return end
    end
    self._timers[#self._timers + 1] = { name = name, interval = interval, t = 0, fn = fn, once = false }
end

function ActionManager:scheduleOnce(name, delay, fn)
    for _, t in ipairs(self._timers) do
        if t.name == name then return end
    end
    self._timers[#self._timers + 1] = { name = name, interval = delay, t = 0, fn = fn, once = true }
end

function ActionManager:unschedule(name)
    for i = #self._timers, 1, -1 do
        if self._timers[i].name == name then table.remove(self._timers, i) end
    end
end

function ActionManager:unscheduleAllSelectors()
    self._timers = {}
end

function ActionManager:_updateTimers(dt)

    local list = {}
    for _, t in ipairs(self._timers) do list[#list + 1] = t end
    for _, t in ipairs(list) do
        if not self._removed then

            local alive = false
            for _, cur in ipairs(self._timers) do if cur == t then alive = true break end end
            if alive then
                t.t = t.t + dt
                if t.t >= t.interval then
                    if t.once then self:unschedule(t.name) else t.t = t.t - t.interval end
                    t.fn(self, dt)
                end
            end
        end
    end
end

function ActionManager:createAnimation(ationArray, fps, isRepeat, isReturn)
    local steps = {}
    local frames = {}
    local function flush()
        if #frames > 0 then
            local seg = {}
            for _, f in ipairs(frames) do seg[#seg + 1] = f end
            steps[#steps + 1] = { kind = "anim", frames = seg, fps = fps }
            frames = {}
        end
    end
    if ationArray then
        for _, item in ipairs(ationArray) do
            if item.kind == "frame" then
                frames[#frames + 1] = item.name
            else
                local key, value = item.key, item.value
                if key == "setDelay" then
                    flush()

                    Translator.applySetDelay(steps, value)
                elseif key == "setDetonation" then
                    flush()
                    steps[#steps + 1] = { kind = "call", fn = function(u) u:dealloc() end }
                elseif key == "setActionResume" then
                    flush()
                    steps[#steps + 1] = { kind = "call", fn = function(u) u:setActionResume() end }
                elseif key == "setActionResume2" then
                    flush()
                    steps[#steps + 1] = { kind = "call", fn = function(u) u:setActionResume2() end }
                elseif key == "setTransform" then
                    flush()
                    steps[#steps + 1] = { kind = "call", fn = function(u) u:setTransform() end }
                elseif key == "setOugis" then
                    flush()
                    steps[#steps + 1] = { kind = "call", fn = function(u) u:setOugis() end }
                elseif key == "setFlipped" then
                    flush()
                    steps[#steps + 1] = { kind = "call", fn = function(u) u:setCharFlip() end }
                elseif key == "setShadow" then

                    local lastFrame = frames[#frames]
                    flush()
                    steps[#steps + 1] = { kind = "call", fn = function(u) u:setShadow(lastFrame) end }
                elseif key == "setCharge" then
                    flush()
                    steps[#steps + 1] = { kind = "call", fn = function(u) u:getCollider() end }
                    steps[#steps + 1] = { kind = "event", key = key, value = value }
                elseif key == "setFont" then

                    flush()
                else
                    flush()
                    steps[#steps + 1] = { kind = "event", key = key, value = value }
                end
            end
        end
    end
    flush()
    return { steps = steps, isRepeat = isRepeat, isReturn = isReturn }
end

function ActionManager:_runProgram(prog)
    if not prog then self._track = nil return end
    self._track = { prog = prog, idx = 1, t = 0 }
    self:_advanceTrack(0)
end

-- Advances the compiled action program; events fire at their step time.
function ActionManager:_advanceTrack(dt)
    local track = self._track
    if not track or self._paused then return end
    local guard = 0
    local remain = dt
    local restartedAtZero = false
    while track do
        guard = guard + 1
        if guard > 256 then break end
        local step = track.prog.steps[track.idx]
        if not step then

            if track.prog.isRepeat then
                track.idx, track.t = 1, 0

                if remain <= 0 then
                    if restartedAtZero then break end
                    restartedAtZero = true
                end
            else
                self._track = nil
                if track.prog.isReturn then self:idle() end
                return
            end
        else
            if step.kind == "anim" then
                local dur = step.dur or (#step.frames / step.fps)
                track.t = track.t + remain

                local fi = Translator.frameIndex(track.t, step.fps,
                    #step.frames)
                if fi >= 1 then self:_setFrame(step.frames[fi]) end

                if track.t >= dur - 1e-9 then
                    remain = math.max(track.t - dur, 0)
                    track.idx = track.idx + 1
                    track.t = 0
                else
                    return
                end
            elseif step.kind == "delay" then
                track.t = track.t + remain
                if track.t >= step.dur - 1e-9 then
                    remain = math.max(track.t - step.dur, 0)
                    track.idx = track.idx + 1
                    track.t = 0
                else
                    return
                end
            else

                track.idx = track.idx + 1
                track.t = 0
                if step.kind == "event" then
                    self:_dispatchEvent(step.key, step.value)
                else
                    step.fn(self)
                end
                if self._track ~= track then return end

                if self._frozen then return end

            end
        end
        if self._removed then return end
    end
end

function ActionManager:_setFrame(frameName)
    if not frameName then return end
    local f = Util.frame(frameName)
    if f then
        self.sprite:setSpriteFrame(f)

        local w, h = Translator.frameContentSize(f)
        if w then self.contentW, self.contentH = w, h end
    end
end

-- Dispatches one XML event (setBullet, setDelay, ...) to its handler.
function ActionManager:_dispatchEvent(key, value)
    local handler = ActionManager.EVENT_HANDLERS[key]
    if handler then
        if INT_EVENTS[key] then
            handler(self, Translator.intEventValue(value))
        else
            handler(self, value)
        end
    end

end

local badTweenLogged = {}
local function badTween(self, tw)
    local key = tostring(self._character) .. "/" .. tostring(tw and tw.kind)
    if not badTweenLogged[key] then
        badTweenLogged[key] = true
        print("[ReEngine] WARNING tween ditolak (dur=" ..
            tostring(tw and tw.dur) .. "): " .. key)
    end
end
local tweenDurOk = Translator.tweenDurOk

function ActionManager:_addTween(tw)
    tw.t = 0
    tw.pe = 0
    tw.sx, tw.sy = self.x, self.y
    if not tweenDurOk(tw) then
        badTween(self, tw)
        return tw
    end
    self._tweens[#self._tweens + 1] = tw
    return tw
end

function ActionManager:_removeTween(tw)
    for i, t in ipairs(self._tweens) do
        if t == tw then table.remove(self._tweens, i) return end
    end
end

function ActionManager:_updateTweens(dt)
    if self._paused then return end
    local list = {}
    for _, tw in ipairs(self._tweens) do list[#list + 1] = tw end
    for _, tw in ipairs(list) do
        if not tweenDurOk(tw) then

            badTween(self, tw)
            self:_removeTween(tw)
        else
        tw.t = tw.t + dt
        local k = tw.dur > 0 and (tw.t / tw.dur) or 1
        if k > 1 then k = 1 end

        local dx, dy = Translator.tweenDelta(tw, k)
        self.x, self.y = self.x + dx, self.y + dy
        self.node:setPosition(self.x, self.y)

        if tw.kind ~= "jumpTo" then self:_syncZOrder() end
        if k >= 1 then
            self:_removeTween(tw)
            if tw == self._moveAction then self._moveAction = nil end
            if tw == self._jumpUPAction then self._jumpUPAction = nil end
            if tw.onDone then tw.onDone(self) end
        end
        if self._removed then return end
        end
    end
end

function ActionManager:_moveBy(dur, dx, dy, onDone)
    return self:_addTween({ kind = "moveBy", dur = dur, dx = dx, dy = dy, onDone = onDone })
end

function ActionManager:_moveTo(dur, tx, ty, onDone)
    return self:_addTween({ kind = "moveTo", dur = dur, tx = tx, ty = ty, onDone = onDone })
end

function ActionManager:stopAllActions()
    self._track = nil
    self._tweens = {}
    self._moveAction = nil
    self._jumpUPAction = nil
end

function ActionManager:pauseTarget()
    self._paused = true
end

function ActionManager:resumeTarget()
    self._paused = false
end

function ActionManager:resumePauseStuff()
    self:resumeTarget()
end

function ActionManager:pauseSchedulerAndActions()
    self._frozen = true
end

function ActionManager:resumeSchedulerAndActions()
    self._frozen = false
end

function ActionManager:_syncAttachments()

    local hw = self.contentW / 2
    if self._healBuffEffect then
        self._healBuffEffect.node:setPosition(self._isFlipped and 2 or -2, 0)
    end
    if self._powerBuffEffect then
        self._powerBuffEffect.node:setPosition(self._isFlipped and 2 or -2, 0)
    end
    if self._skillBuffEffect then
        self._skillBuffEffect.node:setPosition(0, self._skillBuffEffect._baseY or 0)
    end
    if self._dehealBuffEffect then
        self._dehealBuffEffect.node:setPosition(0, 0)
    end
    if self._heartEffect then

        self._heartEffect:setPositionX(self._isFlipped and 22 or -22)
    end

    if self._hpBar then
        self._hpBar:place()
    end

    if self._shadow then
        local sy = self.y
        if self._actionState == ST.FLOAT or self._actionState == ST.JUMP or self._actionState == ST.AIRHURT then
            sy = self._originY
        end
        self._shadow:setPosition(self.x, sy)
    end
end

function ActionManager:update(dt)
    if self._removed then return end
    if self._frozen then return end
    self._time = self._time + dt

    self:_updateTimers(dt)
    if self._removed then return end

    self:_syncAttachments()

    self:_advanceTrack(dt)
    if self._removed then return end
    self:_updateTweens(dt)
    if self._removed then return end

    local W = Defines.W
    if not self._isControled and self._actionState ~= ST.DEAD
        and (self._role == "Player" or self._role == "Com")
        and self._character ~= "Roshi" and self._character ~= "Han" then
        if (self._group == "Konoha" and self.x <= 352)
            or (self._group == "Akatsuki" and self.x >= 2720) then
            self._isHealling = true
            if self:getHpPercent() < 1 then
                self:scheduleOnce("setRestore", 1.0, function(u) u:setRestore() end)
            end
        else
            self._isHealling = false
        end
    end

    if self._actionState == ST.WALK then
        local GL = self._delegate
        local mapW = GL and GL.mapWidthPx or 3072
        local dx = self._velocity.x * dt
        local dy = self._velocity.y * dt
        local nx, ny = self.x + dx, self.y + dy

        if self._role == "Player" and not self._isAI and not self._isWudi and not self._isBati and GL then
            for _, tower in ipairs(GL._TowerArray or {}) do
                if tower._actionState ~= ST.DEAD then
                    local tx, ty = tower.x, tower.y
                    if nx > tx - 48 and nx < tx - 48 + 96 and ny > ty - 32 and ny < ty - 32 + 64 then
                        local push = (ny > ty) and self._walkSpeed or -self._walkSpeed
                        self._velocity.x, self._velocity.y = 0, push * W / 1280
                        nx, ny = self.x, self.y + self._velocity.y * dt
                    end
                end
            end
        end
        if nx < 0 then nx = 0 end
        if nx > mapW then nx = mapW end
        if ny < 0 then ny = 0 end
        if ny > 32 * 5.5 then ny = 32 * 5.5 end
        self:setPosition(nx, ny)
        if GL and (self._role == "Player" or self._role == "Com") then
            GL:postUpdateMap(self)
        end
    end
end

function ActionManager:setRestore()

    if not self._hpBar then return end
    local hp = math.min(self._hp + 800, self._maxHP)
    self._hp = hp
    self._hpBar:loseHP(hp / self._maxHP)
    self:_makeItemEffect("hp_restore", "_healItemEffect")
end

function ActionManager:setRestore2()
    if self.bamen and self.bamen >= 3 then
        local dmg = 0
        if self.bamen >= 8 then dmg = 1000
        elseif self.bamen >= 5 then dmg = 200
        elseif self.bamen >= 4 then dmg = 150
        else dmg = 100 end
        self._hp = self._hp - dmg
        if self._hp < 100 then self._hp = 100 end
        if self._hpBar then self._hpBar:loseHP(self._hp / self._maxHP) end
    end
    local GL = self._delegate
    local mapW = GL and GL.mapWidthPx or 3072
    if (self._group == "Akatsuki" and self.x <= 2 * 32)
        or (self._group == "Konoha" and self.x >= mapW - 2 * 32) then
        self._hp = self._hp - 1000
        if self._hp < 100 then self._hp = 100 end
        if self._hpBar then self._hpBar:loseHP(self._hp / self._maxHP) end
    end
    if self._actionState == ST.IDLE and self._hp < self._maxHP then
        self._hp = math.min(self._hp + 300, self._maxHP)
        if self._hpBar then self._hpBar:loseHP(self._hp / self._maxHP) end
    end
end

function ActionManager:idle()

    if self._actionState == ST.DEAD or self._actionState == ST.IDLE then return end
    self._backY = 0
    self._hurtFromLeft = false
    self._hurtFromRight = false
    self._isHitOne = false
    self._isCatchOne = false
    self._isSticking = false
    self._knockLength = 0
    self._originY = 0
    self._sticker = nil
    self._knockDiretion = false
    self:unschedule("stopMove")
    if self._role == "Player" and not self._isAllAttackLocked
        and not self._isOnlySkillLocked then
        local GL = self._delegate
        if GL and GL.setSkillFinish then GL:setSkillFinish(true) end
    end
    self._actionState = ST.IDLE

    local GL = self._delegate
    if GL and GL._cineCaster == self then GL:_endCinematic() end
    self:stopAllActions()
    self:_runProgram(self._actions.idle)

    local GL = self._delegate
    if self._role == "Player" and GL and not GL._isAttackButtonRelease
        and not self._isAllAttackLocked and not self._isAI then
        if GL.setSkillFinish then GL:setSkillFinish(true) end
        self:attack(AB.NAttack)
    end
end

function ActionManager:_buffNattackRunning()
    return self._lockedNattackProg ~= nil and self._track ~= nil
        and self._track.prog == self._lockedNattackProg
end

function ActionManager:walk(direction)

    local GL0 = self._delegate
    if GL0 and GL0.testingMugen then
        local dx = direction and direction.x or 0
        if math.abs(dx) < 0.08 then
            self._velocity.x, self._velocity.y = 0, 0
            if self._actionState == ST.WALK then self:idle() end
            return
        end
        direction = { x = dx > 0 and 1 or -1, y = 0 }
    end
    local st = self._actionState

    if not (st == ST.IDLE or st == ST.WALK
        or (st == ST.ATTACK and self._role ~= "Player")) then
        return
    end
    if st == ST.ATTACK and (self._isOnlySkillLocked
            or self:_buffNattackRunning())
        and (self._character == "Suigetsu" or self._character == "Jugo"
            or self._character == "Hiruzen" or self._character == "Kisame") then

        if self._role ~= "Player" then return end
    elseif st == ST.IDLE or st == ST.ATTACK then
        self:stopAllActions()
        self:_runProgram(self._actions.walk)
    end
    self._actionState = ST.WALK
    self._isFlipped = (direction.x <= 0)
    self:setFlipX(self._isFlipped)
    self._velocity.x = direction.x * self._walkSpeed * Defines.W / 1280
    self._velocity.y = direction.y * self._walkSpeed * Defines.W / 1280

    if self._monsterArray then
        for _, mon in ipairs(self._monsterArray) do
            if mon._character == "ItachiSusano" or mon._character == "SasukeSusano"
                or mon._character == "Parents" then
                mon._isFlipped = self._isFlipped
                mon:setFlipX(self._isFlipped)
            end
        end
    end
end

function ActionManager:setCharFlip()
    self._isFlipped = not self._isFlipped
    self:setFlipX(self._isFlipped)
end

function ActionManager:attack(attackType)
    if self._actionState == ST.DEAD then return end

    if attackType ~= AB.NAttack
        and (self._isOnlySkillLocked or self._isAllAttackLocked) then
        return
    end

    if attackType == AB.NAttack and self._role == "Player" then
        local GL = self._delegate
        if GL and GL.getSkillFinish and not GL:getSkillFinish()
            and not self._isOnlySkillLocked then
            return
        end
    end
    if attackType == AB.NAttack then
        self:nAttack()
    elseif attackType == AB.SKILL1 or attackType == AB.SKILL2 or attackType == AB.SKILL3 then
        self:sAttack(attackType)
    elseif attackType == AB.OUGIS1 or attackType == AB.OUGIS2 then
        self:oAttack(attackType)
    end
end

function ActionManager:nAttack()
    local st = self._actionState

    if not (st == ST.IDLE or st == ST.WALK) then return end

    if self._isAllAttackLocked and not self._isOnlySkillLocked then return end
    self._attackType = self._nattackType
    self._attackValue = self._nattackValue
    self._attackRangeX = self._nattackRangeX
    self._attackRangeY = self._nattackRangeY

    if self._role == "Player" then
        local GL = self._delegate
        if GL and GL.setSkillFinish then GL:setSkillFinish(false) end
    end
    self._actionState = ST.ATTACK
    if self._role ~= "Bullet" then self:stopAllActions() end

    self._lockedNattackProg = self._isOnlySkillLocked
        and self._actions.nattack or nil
    self:_runProgram(self._actions.nattack)

end

function ActionManager:_restoreVisibilityOnAttack()
    if self._isVisable then return end
    if self._character == "Konan" or self._character == "Deidara" then
        self:unschedule("disableBuff")
    end
    self:setOpacity(255)
    self:setVisible(true)
    if self._hpBar then self._hpBar.node:setVisible(true) end
    if self._shadow then self._shadow:setVisible(true) end
    self._isVisable = true
end

function ActionManager:sAttack(attackType)
    local st = self._actionState
    if not (st == ST.IDLE or st == ST.WALK or st == ST.ATTACK) then return end
    if self._isAllAttackLocked then return end
    local idx = attackType - 3
    if idx == 2 and not self._isCanSkill2 then return end
    if idx == 3 and not self._isCanSkill3 then return end

    self:_restoreVisibilityOnAttack()
    self._attackType = self._sattackType[idx]
    self._attackValue = self._sattackValue[idx]
    self._attackRangeX = self._sattackRangeX[idx]
    self._attackRangeY = self._sattackRangeY[idx]
    local cd = self._sattackcoldDown[idx]
    if idx == 1 then
        self._isCanSkill1 = false
        self:scheduleOnce("enableSkill1", cd, function(u) u:enableSkill1() end)
    elseif idx == 2 then
        self._isCanSkill2 = false
        self:scheduleOnce("enableSkill2", cd, function(u) u:enableSkill2() end)
    else
        self._isCanSkill3 = false
        self:scheduleOnce("enableSkill3", cd, function(u) u:enableSkill3() end)
    end
    self._actionState = ST.SATTACK

    if self._role == "Player" then
        local GL = self._delegate
        if GL and GL.setSkillFinish then GL:setSkillFinish(false) end
    end
    self:stopAllActions()
    self:_runProgram(self._actions["skill" .. idx])
end

function ActionManager:oAttack(attackType)
    local st = self._actionState
    if not (st == ST.IDLE or st == ST.WALK or st == ST.ATTACK) then return end
    if self._isAllAttackLocked then return end
    local idx = (attackType == AB.OUGIS1) and 4 or 5

    if self._role == "Player" then
        local GL = self._delegate
        if GL and GL.setSkillFinish then GL:setSkillFinish(false) end
    end
    self:_restoreVisibilityOnAttack()
    self._attackType = self._sattackType[idx]
    self._attackValue = self._sattackValue[idx]
    self._attackRangeX = self._sattackRangeX[idx]
    self._attackRangeY = self._sattackRangeY[idx]

    if self._role ~= "Player" or self._isAI then
        if idx == 4 then
            self:costCKR(15000)
            if self._ckr < 15000 then self._isCanOugis1 = false end
        else
            self:costCKR2(25000)
            if self._ckr2 < 25000 then self._isCanOugis2 = false end
        end
    end
    self._actionState = (idx == 4) and ST.OATTACK or ST.O2ATTACK
    self:stopAllActions()

    self:_runProgram(self._actions["skill" .. idx])
end

function ActionManager:enableSkill1() self._isCanSkill1 = true end
function ActionManager:enableSkill2() self._isCanSkill2 = true end
function ActionManager:enableSkill3() self._isCanSkill3 = true end
function ActionManager:enableItem1() self._isCanItem1 = true end

function ActionManager:costCKR(v)
    self._ckr = self._ckr - v
    if self._ckr < 0 then self._ckr = 0 end
end

function ActionManager:costCKR2(v)
    self._ckr2 = self._ckr2 - v
    if self._ckr2 < 0 then self._ckr2 = 0 end
end

function ActionManager:getOugisEnable()
    if self._ckr >= 15000 then return 1 end
    if self._ckr2 >= 25000 then return 2 end
    return 0
end

function ActionManager:_gainPattern(boundValue)

    local GL = self._delegate
    if self._level >= 2 and not self._isControled then
        self._ckr = math.min(self._ckr + boundValue, 45000)
        if self._ckr >= 15000 then self._isCanOugis1 = true end
        if self._role == "Player" and GL and GL.hud then
            GL.hud:updateProgressMark(self)
        end
    end
    if self._level >= 4 and not self._isControled then
        self._ckr2 = math.min(self._ckr2 + boundValue, 50000)
        if self._ckr2 >= 25000 then self._isCanOugis2 = true end
        if self._role == "Player" and GL and GL.hud then
            GL.hud:updateProgressMark(self)
        end
    end
end

function ActionManager:setDamage(effectType, attackValue, isFlipped)

    if self._className == "Tower" and self._hpBar then
        self._hpBar.node:setVisible(true)
        self:unschedule("disableHpBar")
        self:scheduleOnce("disableHpBar", 2.0, function(u)
            if u._hpBar then u._hpBar.node:setVisible(false) end
        end)
    end

    local attacker = self._slayer
    if not attacker then return 0 end
    local currentAttacker = attacker._master or attacker

    local critical
    if attacker.isGearCD or (attacker._master and attacker._master.isGearCD) then
        critical = Util.random(60) + 10
    else
        critical = Util.random(50)
    end

    local realValue
    local isBizhong = (attacker._character == "Hiruzen" and attacker._actionState == ST.O2ATTACK)
    if (attacker._character == "Hidan" and attacker._skillChangeBuffValue ~= 0)
        or isBizhong
        or ((attacker._master ~= nil or attacker._actionState == ST.ATTACK) and attacker.isPofang) then
        realValue = attackValue + critical
    elseif attackValue - self._gardValue <= 0 then
        realValue = critical
    else
        realValue = attackValue - self._gardValue + critical
        local jianshang = 0
        if self.isHujia then jianshang = jianshang + 0.25 end
        if self._character == "Kakuzu" and self._skillChangeBuffValue ~= 0 then
            jianshang = jianshang + 0.25
        end
        if self._character == "Chiyo" and self._monsterArray then
            for _, mon in ipairs(self._monsterArray) do
                if mon._character == "Parents" and mon._skillChangeBuffValue == 0
                    and mon._actionState ~= ST.SATTACK and (mon.x - self.x) <= 48 then
                    jianshang = jianshang + 0.25
                    break
                end
            end
        end
        realValue = realValue - realValue * jianshang
        if realValue < 0 then realValue = 0 end
        realValue = math.floor(realValue)
    end

    self._hp = self._hp - realValue
    if self._hp < 0 then self._hp = 0 end

    if realValue > 0 and self._className == "Hero" then
        local credit = attacker._secmaster or attacker._master or attacker
        if attacker._controler then credit = attacker._controler end
        if credit and credit ~= self then
            self._dmgContrib = self._dmgContrib or {}
            local rec = self._dmgContrib[credit]
            if not rec then
                rec = { dmg = 0, seq = 0 }
                self._dmgContrib[credit] = rec
            end
            rec.dmg = rec.dmg + realValue
            self._contribSeq = (self._contribSeq or 0) + 1
            rec.seq = self._contribSeq
        end
    end

    if self._role == "Clone" then
        local pct = 0
        if self._character == "Naruto" then pct = 15
        elseif self._character == "SageNaruto" then pct = 25
        elseif self._character == "RikudoNaruto" then pct = 35 end
        local boundValue = math.floor(realValue * pct / 100)
        if Defines.Cheats > 10 then boundValue = math.floor(boundValue / 2) end
        if currentAttacker.isAttackGainCKR then
            boundValue = boundValue - math.floor(boundValue * 25 / 100)
            if boundValue < 0 then boundValue = 0 end
        end
        if self._master then
            self._master:_gainPattern(boundValue)
        end
    else
        local boundValue = realValue
        if self._level == 5 then
            boundValue = realValue + math.floor(realValue * 5 / 100)
        elseif self._level == 6 then
            boundValue = realValue + math.floor(realValue * 10 / 100)
        end
        boundValue = boundValue + math.floor(realValue * self.gearCKRValue / 100)
        if Defines.Cheats > 10 then boundValue = math.floor(boundValue / 2) end
        if currentAttacker.isAttackGainCKR then
            boundValue = boundValue - math.floor(boundValue * 25 / 100)
            if boundValue < 0 then boundValue = 0 end
        end
        local isGainable = not (self._character == "Tsunade" and self._skillChangeBuffValue ~= 0)
            and not (attacker._character == "Hinata" and (attacker._skillUPBuffValue or 0) ~= 0)
        if isGainable then
            self:_gainPattern(boundValue)
        end

        if self._role == "Player" or self._role == "Com" then
            local gainValue = 0
            if attacker._character == "Kisame" and attacker._skillChangeBuffValue ~= 0 then
                gainValue = currentAttacker.isAttackGainCKR
                    and math.floor(realValue * 80 / 100) or math.floor(realValue * 65 / 100)
            elseif currentAttacker.isAttackGainCKR then
                gainValue = math.floor(realValue * 15 / 100)
            end
            if gainValue ~= 0 then
                currentAttacker:_gainPattern(gainValue)
            end
        end
    end

    local GL = self._delegate
    local player = GL and GL.currentPlayer
    if self._role == "Player"
        or (self._role ~= "Tower" and player and math.abs(self.x - player.x) < Defines.W / 2) then
        local isDisplay = attacker._role == "Player" or self._role == "Player"
            or (attacker._master and attacker._master._role == "Player")
        if isDisplay then
            local color = "white"
            if critical > 40 then color = "red"
            elseif critical > 20 then color = "yellow" end
            self:setDamgeDisplay(realValue, color)
        end
        if self._className == "Flog" and attacker._className ~= "Flog" then
            if effectType == "a_hit" then self:setDamgeEffect(effectType) end
        elseif attacker._className ~= "Flog" then
            self:setDamgeEffect(effectType)
        end
    end
    return realValue
end

function ActionManager:setDamgeDisplay(value, colorType)
    local GL = self._delegate
    if not GL then return end

    if GL._cineCaster then return end

    if GL._shotSaved then return end

    if GL.testing and GL.testingStay and self == GL.testingDummy then return end
    if #self._damageArray >= 6 then return end
    local label = Util.bmLabel(tostring(math.floor(value)), "asset/Font/" .. (colorType or "white") .. ".fnt")
    if not label then return end
    local isFlog = self._className == "Flog"
    label:setScale(isFlog and 0.6 or 0.8)
    local rx = Util.random(16)
    local ry = isFlog and Util.random(4) or Util.random(16)
    label:setPosition(self.x + rx, self.y + self._height + ry)
    GL:addChild(label, Defines.currentNumberTag)
    self._damageArray[#self._damageArray + 1] = label
    local owner = self
    label:runAction(ax.Sequence:create({
        ax.ScaleBy:create(0.2, 0.5),
        ax.Spawn:create({
            ax.FadeOut:create(0.4),
            ax.MoveBy:create(0.4, ax.p(0, 12)),
        }),
        ax.CallFunc:create(function()
            label:removeFromParent()
            if owner._damageArray[1] == label then
                table.remove(owner._damageArray, 1)
            else
                for i, l in ipairs(owner._damageArray) do
                    if l == label then table.remove(owner._damageArray, i) break end
                end
            end
        end),
    }))
end

function ActionManager:setCoinDisplay(num)
    local GL = self._delegate
    if not GL then return end

    if GL._cineCaster or GL._shotSaved then return end
    local node = ax.Node:create()
    local coinSprite = Util.sprite("coin.png")
    if coinSprite then node:addChild(coinSprite) end
    local label = Util.bmLabel("+" .. tostring(math.floor(num)), "asset/Font/yellow.fnt", 0.3)
    if label then
        label:setAnchorPoint(ax.p(0, 0.5))
        label:setPosition(10, 0)
        node:addChild(label)
    end
    node:setPosition(self.x, self.y + self._height / 2)
    GL:addChild(node, 5000)

    GL._coinPopups = GL._coinPopups or {}
    GL._coinPopups[#GL._coinPopups + 1] = node
    node:runAction(ax.Sequence:create({
        ax.Spawn:create({
            ax.FadeOut:create(0.8),
            ax.MoveBy:create(0.5, ax.p(0, 12)),
        }),
        ax.CallFunc:create(function()
            node:removeFromParent()
            for i, n in ipairs(GL._coinPopups or {}) do
                if n == node then table.remove(GL._coinPopups, i) break end
            end
        end),
    }))
end

function ActionManager:addCoin(num)
    self._coin = self._coin + (tonumber(num) or 0)
end

function ActionManager:minusCoin(num)
    num = tonumber(num) or 0
    if self._coin > num then
        self._coin = self._coin - num
    else
        self._coin = 0
    end
end

function ActionManager:setDamgeEffect(effectType)
    local GL = self._delegate
    if not GL then return end

    if GL.testing and GL.testingStay and self == GL.testingDummy then return end
    local player = GL.currentPlayer
    local near = (self._role == "Player")
    if not near and player then
        near = math.abs(self.x - player.x) < Defines.W / 2
    end
    if not near then return end
    if self.damageEffectCount >= 2 then return end
    local Effect = require "game.Effect"
    local eff = Effect.create(effectType, self)
    if not eff then return end
    self.damageEffectCount = self.damageEffectCount + 1
    if self._className == "Flog" then
        GL.damageEffectBatch:addChild(eff.node, -math.floor(self.y))
    else
        GL.damageEffectBatch:addChild(eff.node, 5000)
    end
end

function ActionManager:setSkillEffect(effectName)
    local GL = self._delegate
    if not GL then return end

    if self._role ~= "Player" then
        local p = GL.currentPlayer
        if not (p and math.abs(self.x - p.x) < Defines.W / 2) then return end
    end
    local Effect = require "game.Effect"
    local eff = Effect.create(effectName, self)
    if not eff then return end

    if effectName == "Bagua" or effectName == "Kujiyose" then
        GL:addChild(eff.node, -500)
    elseif effectName == "DarkFlame" then
        GL:addChild(eff.node, -math.floor(self.y))
    else
        GL.skillEffectBatch:addChild(eff.node, -math.floor(self.y))
    end
end

function ActionManager:_makeItemEffect(name, slot)
    local Effect = require "game.Effect"
    local eff = Effect.create(name, self)
    if not eff then return end
    self[slot] = eff
    eff.node:setPosition((self.contentW or 0) / 2 + (self._isFlipped and 16 or -16),
        self._height or 0)
    self.node:addChild(eff.node)
end

function ActionManager:disableEffect()
    if self._healItemEffect then
        self._healItemEffect:removeEffect()
        self._healItemEffect = nil
    end
    if self._speedItemEffect then
        self._speedItemEffect:removeEffect()
        self._speedItemEffect = nil
    end
end

function ActionManager:hurt()
    local st = self._actionState
    if st == ST.SATTACK or st == ST.JUMP or st == ST.OATTACK or st == ST.O2ATTACK
        or st == ST.FLOAT or st == ST.DEAD or st == ST.KOCKDOWN or st == ST.AIRHURT then
        return false
    end
    if self._isSticking or self._isCatchOne or self._isBati then return false end

    if self._character == "Chiyo" and self._monsterArray then
        for _, mon in ipairs(self._monsterArray) do
            if mon._character == "Parents" and mon._actionState ~= ST.DEAD
                and mon._actionState ~= ST.SATTACK and (mon.x - self.x) <= 48 then
                return false
            end
        end
    end
    local GL = self._delegate
    if GL then
        for _, hero in ipairs(GL._CharacterArray or {}) do
            if hero ~= self and hero._character == "Chiyo" and hero._group == self._group
                and hero._actionState ~= ST.DEAD and hero._buffStartTime > 0
                and math.abs(hero.x - self.x) < Defines.W / 2 then
                return false
            end
        end
    end
    if self._role == "Player" then
        if GL and GL.setSkillFinish then GL:setSkillFinish(false) end
    end
    self._actionState = ST.HURT
    self:stopAllActions()
    self:_runProgram(self._actions.hurt)
    return true
end

function ActionManager:hardHurt(delayTime, isHurtAction, isCatch, isStick, isStun)
    local st = self._actionState

    if st == ST.O2ATTACK or st == ST.DEAD or st == ST.AIRHURT then
        return false
    end
    if not isStick and (st == ST.JUMP or st == ST.FLOAT or st == ST.KOCKDOWN) then
        return false
    end
    if self._isSticking or self._isCatchOne or self._isBati then
        return false
    end
    if st == ST.FLOAT or st == ST.JUMP then

        self:setPosition(self.x, self._originY)
        self.node:setPosition(self.x, self._originY)
    end
    if self._isControled and not isCatch then return false end
    self._actionState = ST.HURT
    self:stopAllActions()
    if isStick then
        self._sticker = self._slayer
        self._isSticking = true
    end
    if isCatch then
        self._isCatchOne = true
        self:setVisible(false)
        if self._shadow then self._shadow:setVisible(false) end
    end

    local steps = {}
    if isHurtAction then
        if self._actions.hurt then
            for _, s in ipairs(self._actions.hurt.steps) do steps[#steps + 1] = s end
        end
    else
        local frameName
        if self._slayer and self._slayer._character == "Kakuzu" then
            frameName = string.format("%s_AirHurt_02.png", self._character)
        else
            frameName = string.format("%s_Hurt_02.png", self._character)
        end
        steps[#steps + 1] = { kind = "anim", frames = { frameName }, fps = 10 }
    end
    if isStun then
        steps[#steps + 1] = { kind = "call", fn = function(u) u:setSkillEffect("stun") end }
    end
    steps[#steps + 1] = { kind = "delay", dur = (delayTime or 0) / 1000 }
    steps[#steps + 1] = { kind = "call", fn = function(u) u:idle() end }
    self:_runProgram({ steps = steps, isRepeat = false, isReturn = false })
    return true
end

function ActionManager:airHurt()
    local st = self._actionState
    if st ~= ST.FLOAT and st ~= ST.AIRHURT then return end
    self._actionState = ST.AIRHURT

    self._track = nil
    self:_runProgram(self._actions.airHurt)
    self:pauseTarget()
    self:scheduleOnce("resumePauseStuff", 0.2, function(u) u:resumePauseStuff() end)
end

function ActionManager:floatUP(height, isCancelSkill)
    local st = self._actionState
    if st == ST.SATTACK and not isCancelSkill then return end
    if st == ST.JUMP or st == ST.FLOAT or st == ST.O2ATTACK or st == ST.OATTACK
        or st == ST.AIRHURT or st == ST.DEAD
        or self._isSticking or self._isCatchOne or self._isBati then
        return
    end
    local GL = self._delegate

    if GL then
        for _, hero in ipairs(GL._CharacterArray or {}) do
            if hero ~= self and hero._character == "Chiyo" and hero._group == self._group
                and hero._actionState ~= ST.DEAD and hero._buffStartTime > 0
                and math.abs(hero.x - self.x) <= Defines.W / 2 then
                return
            end
        end
    end

    if self._character == "Chiyo" and self._monsterArray then
        for _, mon in ipairs(self._monsterArray) do
            if mon._character == "Parents" and mon._skillChangeBuffValue == 0
                and mon._actionState ~= ST.SATTACK and mon._actionState ~= ST.DEAD
                and (mon.x - self.x) <= 48 then
                if mon._isCanSkill3 then mon:attack(AB.SKILL3) end
                return
            end
        end
    end
    if self._role == "Player" and GL and GL.setSkillFinish then
        GL:setSkillFinish(false)
    end
    self._actionState = ST.FLOAT
    self:stopAllActions()
    self._originY = self.y

    local dir = self._isFlipped and 1 or -1
    local dur, dist, h
    if height == 64 then
        dur, dist, h = 0.8, 64, 64
    elseif height == 128 then
        dur, dist, h = 1.0, 128, 64
    else
        dur, dist, h = 0.3, 8, 16
    end

    dist = dist * (Defines.KNOCKBACK_SCALE or 1)
    self:_addTween({
        kind = "jumpTo", dur = dur, tx = self.x + dir * dist, ty = self.y, height = h,
        onDone = function(u) u:knockDown() end,
    })
    if self._actions.float then
        self:_runProgram(self._actions.float)
    end
end

function ActionManager:absorb(targetPos, isImmediate)
    local st = self._actionState
    if not (st == ST.IDLE or st == ST.WALK or st == ST.ATTACK) then return end
    if self._isBati or self._isSticking then return end
    self._actionState = ST.HURT
    self:stopAllActions()
    local tx, ty
    if isImmediate then
        tx, ty = targetPos.x, targetPos.y
    else
        tx = self.x + (self.x >= targetPos.x and 16 or -16)
        ty = self.y + (self.y >= targetPos.y and 8 or -8)
    end
    self:_runProgram(self._actions.hurt)
    self:_moveTo(0.2, tx, ty, function(u) u:idle() end)
end

function ActionManager:knockDown()
    if self._actionState == ST.KOCKDOWN or self._actionState == ST.DEAD then return end
    self._actionState = ST.KOCKDOWN
    self:stopAllActions()
    self:_runProgram(self._actions.knockDown)
end

function ActionManager:reCatched()
    self._isVisable = true
    self:setVisible(true)
    if self._shadow then self._shadow:setVisible(true) end
end

function ActionManager:checkActionFinish()
    if self._actionState == ST.FLOAT or self._actionState == ST.AIRHURT then
        self:scheduleOnce("checkActionFinish", 0.1, function(u) u:checkActionFinish() end)
    elseif self._actionState == ST.DEAD then

        if self._track == nil and #self._tweens == 0 then
            self:unschedule("checkActionFinish")
            self:_playDeadSequence()
        end

    else
        self:dead()
    end
end

function ActionManager:setHitBox()
    local ax_, ay_ = self._anchorX or 0.5, self._anchorY or 0.5
    return {
        x = self.x - ax_ * self.contentW, y = self.y - ay_ * self.contentH,
        w = self.contentW, h = self.contentH,
    }
end

function ActionManager:setHalfBox()
    return {
        x = self._isFlipped and (self.x - self.contentW / 2) or self.x,
        y = self.y + self.contentH / 2,
        w = self.contentW / 2, h = self.contentH / 2,
    }
end

local function rectsIntersect(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w
        and a.y < b.y + b.h and b.y < a.y + a.h
end

function ActionManager:disableShack()
    local GL = self._delegate
    if GL then GL._isShacking = false end
    if self._role == "Tower" then
        self._isHitOne = false
    end
end

-- Hit resolution: decides whether an incoming attack lands and its effect.
function ActionManager:acceptAttack(Attacker)

    if self._character == "Tobi" and self._skillChangeBuffValue ~= 0
        and (self._actionState == ST.IDLE or self._actionState == ST.WALK
            or self._actionState == ST.ATTACK) then
        if self:getOpacity() == 255 then
            self:scheduleOnce("disableBuff", 0.2, function(u) u:disableBuff(0) end)
        end
        self:setOpacity(150)
        return
    end

    local isBizhong = (Attacker._character == "Hiruzen" and Attacker._actionState == ST.O2ATTACK)
    if self._group == Attacker._group or not self._isVisable
        or (self._isWudi and not isBizhong)
        or self._actionState == ST.DEAD then
        return
    end

    local GL = self._delegate

    if self._role == "Tower" then
        local isHit = false
        if Attacker._attackType == "nAttack"
            and Attacker._effectType ~= "f_hit" and Attacker._effectType ~= "c_hit"
            and Attacker._effectType ~= "o_hit" and Attacker._effectType ~= "b_hit"
            and Attacker._effectType ~= "bc_hit" then
            if rectsIntersect(self:setHitBox(), Attacker:setHalfBox()) then
                isHit = true
            end
        elseif Attacker._effectType == "n_hit" then
            local distanceX = Attacker.x - self.x
            local tempRange1 = Attacker._attackRangeX + Attacker.contentW / 2 + self.contentW / 2
            local isHitX = false
            if not Attacker._isFlipped and distanceX < 0 and -distanceX < tempRange1 then
                self._hurtFromLeft = true
                isHitX = true
            elseif Attacker._isFlipped and distanceX > 0 and distanceX < tempRange1 then
                self._hurtFromRight = true
                isHitX = true
            end
            if isHitX and math.abs(self.y - Attacker.y) <= Attacker._attackRangeY then
                isHit = true
            end
        end
        if isHit then
            self._slayer = Attacker
            self:setDamage(Attacker._effectType, Attacker._attackValue, Attacker._isFlipped)
            if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end
            if not self._isHitOne then
                self._isHitOne = true

                local owner = self
                self.sprite:runAction(ax.Sequence:create({
                    ax.MoveBy:create(0.025, ax.p(2, 0)),
                    ax.MoveBy:create(0.05, ax.p(-4, 0)),
                    ax.MoveBy:create(0.025, ax.p(2, 0)),
                    ax.DelayTime:create(0.5),
                    ax.CallFunc:create(function() owner:disableShack() end),
                }))
            end
        end
        return
    end

    if Attacker._role == "Bullet" then
        if rectsIntersect(self:setHitBox(), Attacker:setHitBox()) then

            if self._character == "Hidan" and self._skillChangeBuffValue ~= 0 then
                local isCounter = false
                if self._monsterArray then
                    for _, mon in ipairs(self._monsterArray) do
                        if math.abs(mon.x - self.x) < 40 and math.abs(mon.y - self.y) < 15 then
                            isCounter = true
                            break
                        end
                    end
                end
                if isCounter then
                    if Attacker._master and Attacker._master._actionState ~= ST.DEAD then
                        Attacker._master._slayer = self
                        Attacker._master:setDamage(Attacker._effectType, Attacker._attackValue, Attacker._isFlipped)
                        if Attacker._master._hpBar then
                            Attacker._master._hpBar:loseHP(Attacker._master:getHpPercent())
                        end
                    end
                    if GL then
                        for _, hero in ipairs(GL._CharacterArray or {}) do
                            if hero._group ~= self._group
                                and (hero._role == "Player" or hero._role == "Com")
                                and hero._actionState ~= ST.DEAD then
                                hero._slayer = self
                                hero:setDamage(Attacker._effectType, math.floor(Attacker._attackValue / 2), Attacker._isFlipped)
                                if hero._hpBar then hero._hpBar:loseHP(hero:getHpPercent()) end
                            end
                        end
                    end
                    return
                end
            end

            self._slayer = Attacker
            self:setDamage(Attacker._effectType, Attacker._attackValue, Attacker._isFlipped)
            if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end

            if Attacker._character == "HiraishinKunai" or Attacker._character == "Shintenshin" then
                if (self._role == "Player" or self._role == "Com")
                    and self._character ~= "Roshi" and self._character ~= "Han"
                    and self._actionState ~= ST.DEAD then
                    Attacker:stopAllActions()
                    Attacker:dealloc()
                    if Attacker._character == "Shintenshin" and not Attacker._isCatchOne then
                        Attacker._isCatchOne = true
                        if Attacker._master then
                            self._isControled = true
                            self._controler = Attacker._master
                            if Attacker._master._actionState == ST.O2ATTACK then
                                Attacker._master:stopAllActions()
                                Attacker._master:_runProgram(Attacker._master._actions.spc1)
                                Attacker._master:scheduleOnce("resumeAction", 15, function(u) u:resumeAction() end)
                                Attacker._master._isBati = true
                                Attacker._master._isWudi = false
                            end
                            if self._controler._role == "Player" and GL then
                                GL.controlChar = self
                            end
                            if self._role == "Player" then
                                self:doAI()
                                if GL and GL.hud then GL.hud._isAllButtonLocked = true end
                            end
                            self:changeGroup()
                        end
                    end
                end
            end
        end
        return
    end

    local distanceX = Attacker.x - self.x
    local tempRange1 = Attacker._attackRangeX + Attacker.contentW / 2 + self.contentW / 2
    local isHitX = false
    if Attacker._attackType == "aAttack" then
        if math.abs(distanceX) <= tempRange1 then isHitX = true end
    else
        if not Attacker._isFlipped and distanceX < 0 and -distanceX < tempRange1 then
            self._hurtFromLeft = true
            isHitX = true
        elseif Attacker._isFlipped and distanceX > 0 and distanceX < tempRange1 then
            self._hurtFromRight = true
            isHitX = true
        end
    end
    if not isHitX then return end

    local attackerPosY = (Attacker._actionState == ST.JUMP) and Attacker._originY or Attacker.y
    local currentPosY = self.y
    if self._actionState == ST.FLOAT or self._actionState == ST.JUMP or self._actionState == ST.AIRHURT then
        currentPosY = self._originY
    end
    if math.abs(currentPosY - attackerPosY) > Attacker._attackRangeY then return end

    local hitType = Attacker._effectType
    Attacker._isHitOne = true
    self._slayer = Attacker

    local function syncFlip()
        if self._isFlipped == Attacker._isFlipped then
            self._isFlipped = not self._isFlipped
            self:setFlipX(self._isFlipped)
        end
    end
    local function ougisGate()
        return self._actionState ~= ST.OATTACK
            or Attacker._actionState == ST.OATTACK or Attacker._actionState == ST.O2ATTACK
    end

    if self._role == "Flog" then
        if hitType == "o_hit" then
            self._knockLength = 48
            self._knockDiretion = Attacker._isFlipped
            self:hurt()
        elseif hitType == "ac_hit" then
            self:airHurt()
        elseif hitType == "f_hit" or hitType == "bf_hit" then
            syncFlip()
            self:floatUP(64, true)
        elseif hitType == "f2_hit" then
            syncFlip()
            self:floatUP(128, true)
        elseif hitType == "b_hit" then
            syncFlip()
            self:floatUP(16, false)
        elseif hitType == "ab_hit" then
            self:absorb({ x = Attacker.x, y = Attacker.y }, true)
        elseif hitType == "s_hit" then
            self:absorb({ x = Attacker.x, y = Attacker.y }, false)
        end
    elseif self._role == "Player" or self._role == "Com" or self._role == "Clone" then
        if hitType == "l_hit" then
            if not self._isBati then self._knockLength = 32 end
            self:hurt()
        elseif hitType == "c_hit" or hitType == "bc_hit" then
            if not self._isBati then self._knockLength = 1 end
            if Attacker._character == "Kakuzu" and self._sticker then
                local stHero = self._sticker
                if stHero._character == "Kakuzu" and stHero.hearts <= 4 then
                    Attacker.hearts = Attacker.hearts + 1
                    if Attacker._heartEffect then
                        local f = Util.frame(string.format("Heart_Effect_%02d.png", Attacker.hearts))
                        if f then Attacker._heartEffect:setSpriteFrame(f) end
                    end
                end
            end

            if Attacker._role == "Player" and Attacker.hearts > 0 then
                local count = 0
                for _, mon in ipairs(Attacker._monsterArray or {}) do
                    if mon._character ~= "Traps" then count = count + 1 end
                end

                if count < 3 and Attacker._level >= 2 and GL and GL.hud and GL.hud.skill4Button then
                    GL.hud.skill4Button:unLock()
                end
            end
            self:hurt()
        elseif hitType == "ts_hit" then
            if not self._isBati then self._knockLength = 1 end
            if self:hurt() then
                if not Attacker._isCatchOne or Attacker._character == "FakeMinato" then
                    Attacker._isCatchOne = true
                    local master = Attacker._master or Attacker
                    local dir = Attacker._isFlipped and -1 or 1
                    if Attacker._character == "FakeMinato" then
                        self:setPosition(master.x + dir * 64, master.y + 2)
                    else
                        self:setPosition(master.x + dir * 48, master.y)
                    end
                    self.node:setLocalZOrder(-math.floor(self.y))
                    if GL then GL:postUpdateMap(self) end
                end
            end
        elseif hitType == "sl_hit" then
            if not self._isBati then self._knockLength = 1 end
            self:hurt()
            if self._walkSpeed == 224 then
                self._walkSpeed = 112
                self:schedule("disableDebuff", 3.0, function(u) u:disableDebuff() end)
            end
        elseif hitType == "ac_hit" then
            if self._actionState == ST.FLOAT or self._actionState == ST.AIRHURT then
                self:airHurt()
            else
                if not self._isBati then self._knockLength = 1 end
                self:hurt()
            end
        elseif hitType == "o_hit" then
            if not self._isBati then
                self._knockLength = 48
                self._knockDiretion = Attacker._isFlipped
            end
            if ougisGate() then
                self:hardHurt(500, true, false, false, false)
            end
        elseif hitType == "o2_hit" then
            if not self._isBati then
                self._knockLength = 1
                self._knockDiretion = Attacker._isFlipped
            end
            self:hardHurt(1000, true, false, false, true)
        elseif hitType == "ob_hit" then
            if not self._isBati then
                self._knockLength = 1
                self._knockDiretion = Attacker._isFlipped
            end
            self:hardHurt(2000, true, false, false, true)
            if self._dehealBuffEffect then
                self._dehealBuffValue = self._dehealBuffValue + 1000
            else
                self._dehealBuffValue = 1000
                self._debuffStartTime = self._time
                self:setBuffEffect("dhBuff")
                self:schedule("dehealBuff", 1.0, function(u) u:dehealBuff() end)
            end
            self:scheduleOnce("disableBuff", 5, function(u) u:disableBuff(0) end)
        elseif hitType == "ct_hit" then
            self:_acceptCatch(Attacker)
        elseif hitType == "f_hit" or hitType == "bf_hit" then
            syncFlip()
            if ougisGate() then self:floatUP(64, true) end
        elseif hitType == "f2_hit" then
            syncFlip()
            if ougisGate() then self:floatUP(128, true) end
        elseif hitType == "b_hit" then
            syncFlip()
            if ougisGate() then self:floatUP(16, false) end
        elseif hitType == "ab_hit" then
            self:absorb({ x = Attacker.x, y = Attacker.y }, true)
        elseif hitType == "s_hit" then
            self:absorb({ x = Attacker.x, y = Attacker.y }, false)
        end

    end

    if self._character == "Kakuzu" and self._skillChangeBuffValue ~= 0
        and not Attacker._master and Attacker._actionState ~= ST.DEAD then
        Attacker._slayer = self
        Attacker:setDamage(Attacker._effectType, math.floor(Attacker._attackValue / 2), Attacker._isFlipped)
        if Attacker._hpBar then Attacker._hpBar:loseHP(Attacker:getHpPercent()) end
    end

    self:setDamage(Attacker._effectType, Attacker._attackValue, Attacker._isFlipped)
    if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end
end

function ActionManager:_acceptCatch(Attacker)
    local gate = (self._actionState ~= ST.OATTACK
        or Attacker._actionState == ST.OATTACK or Attacker._actionState == ST.O2ATTACK)
        and (not Attacker._isCatchOne or Attacker._character == "Shenwei")
    if not gate then return end
    local master = Attacker._master
    local an = Attacker._character
    if master then
        if an == "Kuroari" or an == "Shenwei" or an == "Sabaku" or an == "Shenwei2" then
            if self:hardHurt(3000, false, true, false, false) then
                Attacker._isCatchOne = true
                self:scheduleOnce("reCatched", 2.9, function(u) u:reCatched() end)
            end
        elseif an == "SandBall" then
            if self:hardHurt(1000, false, true, false, false) then
                Attacker._isCatchOne = true
                self:scheduleOnce("reCatched", 0.9, function(u) u:reCatched() end)
            end
        elseif master._character == "Shikamaru" then
            local ok = false
            if an == "KageHand" then
                ok = self:hardHurt(6000, false, false, true, false)
                if ok then
                    Attacker:stopAllActions()
                    Attacker:schedule("getSticker", 0.1, function(u) u:getSticker() end)
                    self:schedule("lostBlood", 1.0, function(u) u:lostBlood() end)
                    self.lostBloodValue = 400
                    self:scheduleOnce("removeLostBlood", 6.0, function(u) u:removeLostBlood() end)
                end
            elseif an == "QuanRen" or an == "KageBom" then
                ok = self:hardHurt(3000, false, false, true, false)
            end
            if ok then
                Attacker._isCatchOne = true
                self:setPosition(Attacker.x, Attacker.y + 1)
            end
        elseif master._character == "Itachi" or master._character == "Chiyo" then
            local dur = (master._character == "Chiyo") and 2000 or 3000
            if self:hardHurt(dur, false, false, true, false) then
                Attacker._isCatchOne = true
                self:setPosition(Attacker.x + 2, Attacker.y - 2)
            end
        end
    else
        if an == "Lee" or an == "RockLee" then
            if self:hardHurt(1000, false, true, false, false) then
                self:scheduleOnce("reCatched", 1.1, function(u) u:reCatched() end)
            end
        elseif an == "Kakuzu" then
            if not self._isBati then self._knockLength = 1 end
            if self:hardHurt(1500, false, false, true, true) then
                self:setPosition(Attacker.x + (Attacker._isFlipped and -28 or 28), Attacker.y - 1)
                self._isFlipped = not Attacker._isFlipped
                self:setFlipX(self._isFlipped)
            end
        elseif an == "Tobi" then
            if not self._isBati then self._knockLength = 1 end
            self:hardHurt(1000, true, false, false, false)
        end
    end
end

function ActionManager:getSticker()
    local GL = self._delegate
    local found = false
    if GL then
        for _, hero in ipairs(GL._CharacterArray or {}) do
            if hero._sticker == self and hero._isSticking then
                found = true
                break
            end
        end
    end
    if not found then
        self:dealloc()
    end
end

function ActionManager:lostBlood()
    local GL = self._delegate
    if GL then
        for _, hero in ipairs(GL._CharacterArray or {}) do
            if hero._character == "Shikamaru" then
                self._slayer = hero
                break
            end
        end
    end
    self:setDamage("c_hit", self.lostBloodValue, self._isFlipped)
    if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end
end

function ActionManager:removeLostBlood()
    self.lostBloodValue = 0
    self:unschedule("lostBlood")
end

function ActionManager:_soundPlayable()
    if self._role == "Player" then return true end
    local GL = self._delegate
    if not GL then return false end
    local p = GL.currentPlayer
    if p and math.abs(self.x - p.x) < Defines.W / 2 then return true end
    local c = GL.controlChar
    if c and math.abs(self.x - c.x) < Defines.W / 2 then return true end
    return false
end

function ActionManager:setSound(value)
    if not KTools.isVoice() then return end
    if self:_soundPlayable() then
        Audio.playEffect(value)
    end
end

function ActionManager:setDSound(value)
    if not KTools.isVoice() then return end
    if self._isHitOne and self:_soundPlayable() then
        Audio.playEffect(value)
    end
end

function ActionManager:setMove(value)

    local GL = self._delegate
    local mapW = GL and GL.mapWidthPx or 3072
    local dx = Translator.setMoveDelta(self, value, mapW, ST.HURT,
        Defines.KNOCKBACK_SCALE)
    if dx then self:_moveBy(0.1, dx, 0) end
end

function ActionManager:setCharge(value)
    local GL = self._delegate
    local mapW = GL and GL.mapWidthPx or 3072
    if (self.x < 32 and self._isFlipped) or (self.x > mapW - 32 and not self._isFlipped) then
        return
    end
    local len = value * Defines.W / 1280
    self._moveAction = self:_moveBy(0.1, self._isFlipped and -len or len, 0)
end

function ActionManager:setChargeB(value)
    local GL = self._delegate
    local mapW = GL and GL.mapWidthPx or 3072
    if (self.x < 32 and self._isFlipped) or (self.x > mapW - 32 and not self._isFlipped) then
        return
    end
    local delay = (self._actionState == ST.OATTACK or self._actionState == ST.O2ATTACK) and 0.4 or 0.1
    local len = value * Defines.W / 1280
    self._moveAction = self:_moveBy(delay, self._isFlipped and -len or len, 0)
end

function ActionManager:getCollider()
    self:schedule("stopMove", 0, function(u) u:stopMove() end)
end

function ActionManager:stopMove()
    local GL = self._delegate
    local mapW = GL and GL.mapWidthPx or 3072
    local stop = false
    if self.x <= 32 or self.x >= mapW - 32 then
        stop = true
    else
        for _, hero in ipairs(GL and GL._CharacterArray or {}) do
            if hero._group ~= self._group and hero.node:isVisible()
                and hero._actionState ~= ST.DEAD and hero._actionState ~= ST.JUMP
                and not hero._isWudi
                and math.abs(hero.x - self.x) <= self._attackRangeX + hero.contentW / 2
                and math.abs(hero.y - self.y) <= self._attackRangeY then
                stop = true
                break
            end
        end
    end
    if stop then
        if self._moveAction then
            self:_removeTween(self._moveAction)
            self._moveAction = nil
        end
        self:unschedule("stopMove")
    end
end

function ActionManager:setJump(value)
    local st = self._actionState
    if st == ST.FLOAT or st == ST.AIRHURT or st == ST.HURT or st == ST.DEAD then
        return
    end
    self._actionState = ST.JUMP
    local jumpDirection = (value ~= 0)
    self._originY = self.y
    local dx
    if not jumpDirection then
        dx = self._isFlipped and 64 or -64
    else
        dx = self._isFlipped and -64 or 64
    end
    self._jumpUPAction = self:_addTween({
        kind = "jumpTo", dur = 0.8, tx = self.x + dx, ty = self.y, height = 64,
    })
end

function ActionManager:stopJump(value)
    if self._actionState == ST.JUMP then
        self:pauseTarget()
        self:scheduleOnce("resumePauseStuff", (value or 0) / 100, function(u) u:resumePauseStuff() end)
    end
end

function ActionManager:setAttackBox(value)
    self._effectType = value
    local GL = self._delegate

    if (self._character == "Sasuke" or self._character == "ImmortalSasuke"
        or self._character == "DevaPath") and self._actionState == ST.HURT then
        self._hp = math.min(self._hp + 260, self._maxHP)
        if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end

        if GL and GL:isHudSubject(self) then GL:setHPLose(self:getHpPercent()) end
        self._attackType = self._spcattackType[1]
        self._attackValue = self._spcattackValue[1]
        self._attackRangeX = self._spcattackRangeX[1]
        self._attackRangeY = self._spcattackRangeY[1]
    end
    if GL then GL:broadcastAcceptAttack(self) end
    if self._role == "Player" then
        if (self._actionState == ST.OATTACK or self._actionState == ST.O2ATTACK)
            and self._isHitOne and GL and not GL._isShacking then
            GL._isShacking = true
            if GL.shakeScreen then GL:shakeScreen() end
            self:scheduleOnce("disableShack", 0.05, function(u) u:disableShack() end)
        end

        local buffProg = self:_buffNattackRunning()
        if GL and GL._isAttackButtonRelease and self._actionState == ST.ATTACK
            and not self._isOnlySkillLocked and not buffProg
            and not self._isAI then
            self:idle()
        end
    end
end

function ActionManager:setShadow(frameName)
    local GL = self._delegate
    if not GL or not frameName then return end
    local sprite = Util.sprite(frameName)
    if not sprite then return end
    sprite:setAnchorPoint(ax.p(0.5, 0))

    sprite:setFlippedX(self._isFlipped)
    if self._group == "Konoha" then
        sprite:setColor(ax.c3b(0, 255, 0))
    else
        sprite:setColor(ax.c3b(255, 0, 0))
    end
    sprite:setOpacity(180)
    sprite:setPosition(self.x, self.y)
    sprite:setVisible(false)
    GL.shadowBatch:addChild(sprite, -math.floor(self.y) - 1)
    sprite:runAction(ax.Sequence:create({
        ax.DelayTime:create(0.1),
        ax.CallFunc:create(function() sprite:setVisible(true) end),
        ax.DelayTime:create(0.1),
        ax.CallFunc:create(function() sprite:removeFromParent() end),
    }))
end

function ActionManager:setOugis()
    local GL = self._delegate
    if GL then GL:setOugis(self) end
end

function ActionManager:setCinematic(value)
    local GL = self._delegate
    if not GL then return end
    if self._track and self._track.prog and self._track.prog.isRepeat then return end
    GL:_beginCinematic(self, value)
end

local function ensureMonsterArray(unit)
    if not unit._monsterArray then unit._monsterArray = {} end
    return unit._monsterArray
end

local function arrayAdd(unit, mon)
    local arr = ensureMonsterArray(unit)
    arr[#arr + 1] = mon
end

local function arrayRemove(unit, mon)
    if not unit or not unit._monsterArray then return end
    for i, m in ipairs(unit._monsterArray) do
        if m == mon then table.remove(unit._monsterArray, i) return end
    end
end
ActionManager._arrayAdd = arrayAdd
ActionManager._arrayRemove = arrayRemove

function ActionManager:_spawnMonster(name)
    local Element = require "game.Element"
    local mon = Element.Monster.create(self._delegate)

    local GL = self._delegate
    if GL and GL._registerUnit then GL:_registerUnit(mon) end
    mon:setID(name, "Mon", self._group)

    if self._master and self._secmaster then
        mon._master = self
        mon._secmaster = self._secmaster
    elseif self._master then
        mon._master = self._master
        mon._secmaster = self
    else
        mon._master = self
    end
    mon._isFlipped = self._isFlipped
    mon:setFlipX(self._isFlipped)
    local y = (self._originY ~= 0) and self._originY or self.y
    mon:setPosition(self.x + (self._isFlipped and -32 or 32), y)
    mon:idle()
    return mon
end

function ActionManager:_placeMonster(mon, zOverride)

    if zOverride then mon._zPinned = true end
    local GL = self._delegate
    if GL then
        GL:addChild(mon.node, zOverride or -math.floor(mon.y))
    end
end

function ActionManager:setMon(monsterType, directAttack)

    directAttack = Translator.summonEnding(self._role, directAttack)
        == "attack"
    local name = monsterType
    if name == "SmallSlug" and self._monsterArray and #self._monsterArray >= 3 then
        return
    end
    local mon = self:_spawnMonster(name)
    local dir = self._isFlipped and -1 or 1
    local function pos(dx, dy)
        mon:setPosition(self.x + dir * dx, self.y + (dy or 0))
    end
    local function toArray() arrayAdd(self, mon) end
    local function fx(n) mon:setSkillEffect(n) end
    local function goAttack()
        local prog = mon._actions and mon._actions.nattack
        if not prog or not prog.steps or #prog.steps == 0 then
            print(string.format(
                "[ReEngine] setMonGo: monster '%s' has no nAttack program; left idle without AI",
                tostring(name)))
            if mon._actionState ~= ST.IDLE and mon._actionState ~= ST.DEAD then
                mon:idle()
            end
            return
        end
        mon:attack(AB.NAttack)
    end
    local function aiOrGo()
        if directAttack then goAttack() else mon:doAI() end
    end

    if name == "FakeDeidara" or name == "FakeKisame" or name == "DeidaraBom"
        or name == "ChuiDi" or name == "SakuraBom" or name == "Shoryu"
        or name == "Stream" or name == "FakeMinato" or name == "LeeBom" then
        pos(0, 0)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "FakeItachi" then
        pos(0, -4)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "Tenmu" then
        mon:setPosition(self.x, self._originY)
        mon.sprite:setAnchorPoint(ax.p(0.5, -0.1))
        mon:attack(AB.NAttack)
    elseif name == "Kaiten" then
        mon.sprite:setAnchorPoint(ax.p(0.5, 0.25))
        mon:attack(AB.NAttack)
    elseif name == "Crash" or name == "Crash2" then
        mon.sprite:setAnchorPoint(ax.p(0.5, 0.25))
        mon:attack(AB.NAttack)
    elseif name == "SansyoRed" then
        pos(240, -32)
        mon:attack(AB.NAttack)
    elseif name == "SansyoGreen" then
        pos(144, -31)
        mon:attack(AB.NAttack)
    elseif name == "SansyoBlue" then
        pos(48, -30)
        mon:attack(AB.NAttack)
    elseif name == "SmallSlug" then
        fx("smk")
        toArray()
        aiOrGo()
    elseif name == "Kuroari" then
        fx("smk")
        toArray()
        aiOrGo()
    elseif name == "Mine" then
        fx("smk")
        toArray()
        aiOrGo()
        local GL = self._delegate
        if GL and GL.currentPlayer and self._group ~= GL.currentPlayer._group then
            mon:setVisible(false)
        end
    elseif name == "PaperRain" or name == "Steam" then
        mon:setPosition(self.x + dir * 16, self._originY)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "FireRain" then
        mon:setPosition(self.x + dir * 75, self._originY - 1)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "Tuji" or name == "Tuji2" or name == "Suiji" then
        pos(64, -24)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "ThunderWave" then
        pos(0, -1)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "Jibaku" or name == "JibakuEX" or name == "Shenwei" then
        pos(96, 0)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "Bikyu" then
        mon.isPofang = true
        mon:setPosition(self.x + dir * (16 + self.contentW), self.y - 32)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "Qilin" then
        pos(4, -6)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "SuiRyuDan" or name == "TodonPillar" or name == "Yataikuzu"
        or name == "Yominuma" or name == "Dogs" or name == "SandHand"
        or name == "KageFeng" or name == "Sanbao" or name == "SandBall"
        or name == "Sabaku" or name == "SandWave" or name == "Tsukuyomi"
        or name == "Shark"

        or name == "SabakuH" or name == "SandBallH" then
        pos(48, -4)
        mon:attack(AB.NAttack)
    elseif name == "Suijin" or name == "BugPillar" then
        pos(64, 1)
        mon:attack(AB.NAttack)
    elseif name == "Kage" then
        self._isCatchOne = true
        mon:setPosition(self.x + dir * (self.contentW / 2 - 4), self.y)
        mon.sprite:setAnchorPoint(self._isFlipped and ax.p(1, 0) or ax.p(0, 0))
        self:stopAllActions()
        toArray()
        mon:attack(AB.NAttack)
        mon:doAI()
    elseif name == "KageHand" then
        mon:setPosition(self.x + dir * self.contentW, self.y)
        self:stopAllActions()
        arrayAdd(self._master or self, mon)
        mon:attack(AB.NAttack)
    elseif name == "KageHands" then
        arrayAdd(self._master or self, mon)
        mon.sprite:setAnchorPoint(ax.p(0.5, 0.15))
        mon:attack(AB.NAttack)
    elseif name == "QuanRen" then
        mon:setPosition(self.x + dir * 64, self._originY)
        toArray()
        mon:attack(AB.NAttack)
    elseif name == "ItachiSusano" or name == "SasukeSusano" then
        toArray()

    elseif name == "HiraishinMark" then
        toArray()
        self._isCanSkill1 = true
    elseif name == "CircleMark" then

        mon:setPosition(self.x, self.y)
        mon.sprite:setAnchorPoint(ax.p(0.5, 0.5))
        mon._anchorX, mon._anchorY = 0.5, 0.5
        mon:attack(AB.NAttack)
        toArray()
        local GL = self._delegate
        if self._role == "Player" and GL and GL.hud and GL.hud.skill1Button then
            GL.hud.skill1Button:setLock()
        end
    elseif name == "InkDragon" then
        pos(128, 0)
        mon:attack(AB.NAttack)
        mon:setDirectMove(156, 2.0, false)
    elseif name == "BugTomado" then
        mon:attack(AB.NAttack)
        mon:setDirectMove(128, 2.0, false)
    elseif name == "Kubi" then
        mon:attack(AB.NAttack)
        mon:setDirectMove(128, 0.8, true)
    elseif name == "FudonSRK" or name == "FudonSRK2" then
        pos(48, 0)
        mon:attack(AB.NAttack)
        local t = self._mainTarget
        if t and ((self._isFlipped and t.x < self.x) or (not self._isFlipped and t.x > self.x)) then
            mon._mainTarget = t
            mon:doAI()
        else

            mon._actionState = ST.WALK
            mon:walk({ x = self._isFlipped and -1 or 1, y = 0 })
        end
    elseif name == "Shark2" then
        mon:attack(AB.NAttack)
        mon:setEaseIn(224, 3.0)
    elseif name == "WaterBullet" or name == "BoneBullet" or name == "WaterBom" then
        mon:attack(AB.NAttack)
        mon:setEaseIn(224, 1.0)
    elseif name == "Hasan" then
        mon.sprite:setAnchorPoint(ax.p(0.5, 0.28))
        pos(24, 0)
        mon:setEaseIn(224, 1.0)
    elseif name == "Wave" then
        mon.sprite:setAnchorPoint(ax.p(0.5, 0.1))
        pos(24, 0)
        mon:setEaseIn(224, 1.0)
    elseif name == "InkBird" or name == "FakeTobirama" or name == "TamaBomb" or name == "Shenwei2" then
        toArray()
        mon:attack(AB.NAttack)
    else
        toArray()
        aiOrGo()
    end

    if name == "ItachiSusano" or name == "SasukeSusano" then

        if name == "ItachiSusano" then
            mon.node:setPosition(-10, -40)
        else
            mon.node:setPosition(-5.5, -6)
        end
        mon.sprite:setAnchorPoint(ax.p(0.5, 0))
        mon._zPinned = true
        self.node:addChild(mon.node, -1000)
        mon.x, mon.y = self.x, self.y
    elseif name == "CircleMark" or name == "Yominuma" then
        self:_placeMonster(mon, -5000)
    else
        self:_placeMonster(mon)
    end
    return mon
end

function ActionManager:setMonGo(monsterType)
    return self:setMon(monsterType, true)
end

function ActionManager:setMonPer()
    local name
    if self._character == "Deidara" then
        name = "Spider"
    elseif self._character == "Sai" then
        name = "Mouse"
        self:setSound("asset/Audio/Sai/ink_mouse.mp3")
    else
        return
    end
    local mon = self:_spawnMonster(name)
    arrayAdd(self, mon)
    mon:doAI()
    self:_placeMonster(mon)
end

function ActionManager:setMonAttack(skillNum)
    if not self._monsterArray then return end
    for _, mon in ipairs(self._monsterArray) do
        if mon._character ~= "Traps" then
            if self._character == "Kiba" then
                mon:attack(AB.SKILL1)
            elseif self._character == "Kankuro" then
                if mon._character == "Karasu" then

                    if skillNum == 2 then mon:attack(AB.SKILL2) end
                end
            elseif self._character == "Chiyo" then
                if mon._character == "Parents" then
                    if skillNum == 1 and mon._skillChangeBuffValue == 0 then
                        mon:attack(AB.SKILL1)
                    elseif skillNum == 2 then
                        mon:attack(AB.SKILL2)
                    end
                end
            elseif self._character == "Itachi" or self._character == "ImmortalSasuke" then
                if self._actionState == ST.ATTACK then
                    mon:attack(AB.NAttack)
                end
            end
        end
    end
end

function ActionManager:setBullet(bulletType)
    local Element = require "game.Element"
    local bullet = Element.Bullet.create(self._delegate)

    local GL = self._delegate
    if GL and GL._registerUnit then GL:_registerUnit(bullet) end
    bullet:setID(bulletType, "Bullet", self._group)
    bullet._master = self._master or self
    bullet._isFlipped = self._isFlipped
    bullet:setFlipX(self._isFlipped)
    bullet:idle()
    local dir = self._isFlipped and -1 or 1
    local name = bulletType
    if name == "PaperSrk" then
        bullet.sprite:setScale(0.8)
        bullet:setPosition(self.x + dir * 32, self.y + 52)
        bullet:attack(AB.NAttack)
        bullet:setDirectMove(192, 2.0, false)
    elseif name == "PaperSpear" then
        bullet.sprite:setScale(0.8)
        bullet:setPosition(self.x + dir * 68, self.y + 42)
        bullet:attack(AB.NAttack)
        bullet:setDirectMove(192, 2.0, false)
    elseif name == "HugeSRK" then
        bullet.sprite:setScale(0.8)
        bullet:setPosition(Translator.namedBulletSpawn(self, dir, 76))
        if self._skillUPBuffValue ~= 0 then
            bullet._nattackValue = bullet._nattackValue + self._skillUPBuffValue
        end
        bullet:scheduleOnce("setAttack", 0.5, function(u) u:setAttack() end)
        self:scheduleOnce("setBulletGroup", 0.2, function(u) u:setBulletGroup() end)
        bullet:setEaseIn(224, 5.0)
    elseif name == "FlyKnife" or name == "TentenSRK" then
        bullet.sprite:setScale(0.8)
        bullet:setPosition(Translator.namedBulletSpawn(self, dir, 32))
        bullet:setEaseIn(224, 2.0)
        bullet:attack(AB.NAttack)
    elseif name == "HiraishinKunai" or name == "Shintenshin" then
        arrayAdd(self, bullet)
        if name == "HiraishinKunai" then

            bullet.sprite:setScale(0.8)
            bullet:setPosition(Translator.namedBulletSpawn(self, dir, 42))
        else
            bullet:setPosition(self.x + dir * 42, self.y)
        end
        bullet._originY = self.y
        bullet:setEaseIn(196, 2.0)
        bullet:attack(AB.NAttack)
    else

        bullet:setPosition(Translator.genericBulletSpawn(self, dir))
        bullet:attack(AB.NAttack)
        bullet:setDirectMove(192, 2.0, false)
    end

    bullet._zPinned = true
    local GL = self._delegate
    if GL then GL:addChild(bullet.node, -math.floor(self.y)) end
    return bullet
end

function ActionManager:setBulletGroup()
    local Element = require "game.Element"
    local dir = self._isFlipped and -1 or 1
    for _, dy in ipairs({ 23, -23 }) do
        local bullet = Element.Bullet.create(self._delegate)
        bullet:setID("HugeSRK", "Bullet", self._group)
        bullet._master = self._master or self
        bullet._isFlipped = self._isFlipped
        bullet:setFlipX(self._isFlipped)
        bullet:idle()
        bullet.sprite:setScale(0.8)
        bullet:setPosition(Translator.namedBulletSpawn(self, dir, 76, dy))
        if self._skillUPBuffValue ~= 0 then
            bullet._nattackValue = bullet._nattackValue + self._skillUPBuffValue
        end
        bullet:scheduleOnce("setAttack", 0.5, function(u) u:setAttack() end)
        bullet:setEaseIn(352, 5.0)
        bullet._zPinned = true
        local GL = self._delegate
        if GL and GL._registerUnit then GL:_registerUnit(bullet) end
        if GL then GL:addChild(bullet.node, Defines.currentSkillTag) end
    end
end

function ActionManager:removeSelf()
    self:dealloc()
end

function ActionManager:_revealInvisibleEnemies()
    local GL = self._delegate
    if not GL then return end
    for _, hero in ipairs(GL._CharacterArray or {}) do
        if hero._group ~= self._group
            and (hero._role == "Player" or hero._role == "Com")
            and hero._actionState ~= ST.HURT and hero._actionState ~= ST.DEAD
            and (hero.x - self.x) < Defines.W / 2
            and not hero._isVisable then
            if hero._character == "Konan" or hero._character == "Deidara" then
                hero:unschedule("disableBuff")
            end
            hero:setOpacity(255)
            hero:setVisible(true)
            if hero._hpBar then hero._hpBar.node:setVisible(true) end
            if hero._shadow then hero._shadow:setVisible(true) end
            hero._isVisable = true
        end
    end
end

function ActionManager:setTrap(trapType)
    local Element = require "game.Element"
    local GL = self._delegate
    if not GL then return end
    local function spawnTrapBullet(name, x, y, withIdle, lifetime)
        local trap = Element.Bullet.create(GL)
        if GL._registerUnit then GL:_registerUnit(trap) end
        trap:setID(name, "Mon", self._group)
        trap._master = self
        trap.sprite:setAnchorPoint(ax.p(0.5, 0))
        trap:setPosition(x, y)
        if withIdle then trap:idle() end
        trap:attack(AB.NAttack)
        if lifetime then
            trap:scheduleOnce("removeSelf", lifetime, function(u) u:removeSelf() end)
        end
        GL:addChild(trap.node, -math.floor(y))
        return trap
    end
    if trapType == "Amaterasu" then
        self:_revealInvisibleEnemies()
        if self._character == "ImmortalSasuke" then

            local tx, ty = self.x, self.y
            if self._mainTarget then tx, ty = self._mainTarget.x, self._mainTarget.y end
            spawnTrapBullet("Amaterasu", tx, ty + 32, true, 4.0)
            for i = 0, 2 do
                spawnTrapBullet("Amaterasu", tx + (i - 1) * 60, ty, true, 4.0)
            end
            spawnTrapBullet("Amaterasu", tx, ty - 32, true, 4.0)
            return
        end

        local fx = self._isFlipped and -1 or 1
        for i = 0, 2 do
            spawnTrapBullet("Amaterasu", self.x + fx * 112, self.y + (48 - i * 24), true, 2.5)
        end
        for i = 0, 1 do
            spawnTrapBullet("Amaterasu", self.x + fx * 80, self.y + (32 - i * 24), true, 2.5)
        end
        spawnTrapBullet("Amaterasu", self.x + fx * 48, self.y + 22, true, 2.5)
    elseif trapType == "Kusuri" then

        local fx = self._isFlipped and -1 or 1
        spawnTrapBullet("Kusuri", self.x + fx * 24, self.y - 24, false, nil)
        spawnTrapBullet("Kusuri", self.x - fx * 24, self.y - 24, false, nil)
        spawnTrapBullet("Kusuri", self.x, self.y + 24, false, nil)
    elseif trapType == "KageBom" then

        for _, hero in ipairs(GL._CharacterArray or {}) do
            if hero._group ~= self._group
                and (hero._role == "Player" or hero._role == "Com")
                and hero._actionState ~= ST.DEAD
                and hero._isVisable and not hero._isSticking
                and math.abs(hero.x - self.x) <= Defines.W / 2 then
                local trap = Element.Monster.create(GL)
                if GL._registerUnit then GL:_registerUnit(trap) end
                trap:setID("KageBom", "Mon", self._group)
                trap._master = self
                trap:setPosition(hero.x, hero.y)
                trap:idle()
                trap:attack(AB.NAttack)
                GL:addChild(trap.node, -math.floor(hero.y))
            end
        end
    end
end

function ActionManager:setClone(cloneTime)
    local Element = require "game.Element"
    local GL = self._delegate
    local summoner = self._character
    local cloneName, role = nil, "Clone"
    local toMonsterArray = false

    if summoner == "Nagato" then
        cloneName, role = "DevaPath", "Clone"
        self._skillChangeBuffValue = 100
        if self._role == "Player" and GL and GL.hud and GL.hud.skill5Button then
            GL.hud.skill5Button:setLock()
        end
    elseif summoner == "Kakuzu" then

        local have = {}
        local countMon = 0
        if self._monsterArray then
            for _, mon in ipairs(self._monsterArray) do
                if mon._character == "MaskRaidon" or mon._character == "MaskFudon"
                    or mon._character == "MaskKadon" then
                    have[mon._character] = true
                    countMon = countMon + 1
                end
            end
        end
        if self.hearts <= 0 then return end
        if have.MaskRaidon and have.MaskFudon and have.MaskKadon then return end
        if not have.MaskRaidon then cloneName = "MaskRaidon"
        elseif not have.MaskFudon then cloneName = "MaskFudon"
        else cloneName = "MaskKadon" end
        role = "Kuilei"
        toMonsterArray = true
        self.hearts = self.hearts - 1
        if self._heartEffect then
            local f = Util.frame(string.format("Heart_Effect_%02d.png", self.hearts))
            if f then self._heartEffect:setSpriteFrame(f) end
        end
        if (self.hearts < 1 or countMon >= 2) and self._role == "Player"
            and GL and GL.hud and GL.hud.skill4Button then
            GL.hud.skill4Button:setLock()
        end
    elseif summoner == "Kankuro" then
        role = "Kuilei"
        toMonsterArray = true
        if cloneTime == 0 then
            cloneName = "Karasu"
        elseif cloneTime == 1 then
            cloneName = "Sanshouuo"
            if self._role == "Player" and GL and GL.hud and GL.hud.skill4Button then
                GL.hud.skill4Button:setLock()
            end
        else
            cloneName = "Saso"
            if self._role == "Player" and GL and GL.hud and GL.hud.skill5Button then
                GL.hud.skill5Button:setLock()
            end
        end
    elseif summoner == "Chiyo" then
        cloneName, role = "Parents", "Kuilei"

        toMonsterArray = true
    elseif summoner == "Kiba" then
        if self._monsterArray then
            for _, mon in ipairs(self._monsterArray) do
                if mon._character == "Akamaru" and mon._actionState ~= ST.DEAD and (mon._hp or 0) > 0 then return end
            end
        end
        cloneName, role = "Akamaru", "Clone"

        toMonsterArray = true
    elseif summoner == "DevaPath" then
        cloneName = (cloneTime == 0) and "AnimalPath" or "AsuraPath"
        role = "Summon"
    elseif summoner == "Tsunade" then
        cloneName, role = "Slug", "Summon"
    elseif summoner == "Kakashi" then
        cloneName, role = "DogWall", "Summon"
    elseif summoner == "Deidara" then
        cloneName, role = "Centipede", "Summon"
    elseif summoner == "Naruto" then
        cloneName, role = "Naruto", "Clone"
    elseif summoner == "SageNaruto" then
        cloneName, role = "SageNaruto", "Clone"
    elseif summoner == "RikudoNaruto" then
        if cloneTime == 9 then
            cloneName, role = "Kurama", "Clone"
        else
            cloneName, role = "RikudoNaruto", "Clone"
        end
    else
        return
    end

    local clone = Element.Hero.create(GL)
    clone:setID(cloneName, role, self._group)

    if self._master and self._secmaster then
        clone._master = self
        clone._secmaster = self._secmaster
    elseif self._master then
        clone._master = self._master
        clone._secmaster = self
    else
        clone._master = self
    end

    if summoner == "Nagato" or summoner == "Kakuzu" or summoner == "Kankuro"
        or summoner == "Chiyo" or summoner == "Kiba" or summoner == "DevaPath"
        or summoner == "Tsunade" or summoner == "Kakashi" or summoner == "Deidara"
        or cloneName == "Kurama" then
        clone._isBati = true
    end
    clone._isFlipped = self._isFlipped
    clone:setFlipX(self._isFlipped)
    local dir = self._isFlipped and -1 or 1
    if summoner == "Kakashi" then
        clone:setPosition(self.x + dir * 56, self.y)
        clone.sprite:setAnchorPoint(ax.p(0.5, 0.1))
    elseif summoner == "Chiyo" then

        clone:setPosition(self.x, self.y - 3)
    else
        clone:setPosition(self.x + dir * 32, self.y - 1)
    end

    clone._maxHP = self._maxHP
    if summoner == "Naruto" or summoner == "SageNaruto"
        or (summoner == "RikudoNaruto" and cloneTime == 10) then
        clone._hp = self._hp
    else
        clone._hp = clone._maxHP
    end
    clone._exp = self._exp
    clone._level = self._level
    clone._nattackValue = self._nattackValue
    clone._gardValue = self._gardValue
    clone.isPofang = self.isPofang
    clone.isHujia = self.isHujia
    if summoner == "Kakashi" then
        clone._nattackValue = 1060
    end
    if cloneName == "Kurama" then
        clone._gardValue = clone._gardValue + 5000
        clone._walkSpeed = 320

        clone._originSpeed = 320
        clone.isPofang = true
        clone._nattackValue = 1060
    end
    if (summoner == "SageNaruto" or summoner == "RikudoNaruto")
        and cloneName == summoner then

        clone.skill1Array = clone.skillSPC1Array
        clone._actions.skill1 = clone:createAnimation(clone.skill1Array, 10.0, false, true)
        clone._sattackType[1] = clone._spcattackType[1]
        clone._sattackValue[1] = clone._spcattackValue[1]
        clone._sattackRangeX[1] = clone._spcattackRangeX[1]
        clone._sattackRangeY[1] = clone._spcattackRangeY[1]
        clone._sattackcoldDown[1] = clone._spcattackcoldDown[1]
    end
    clone:setSkillEffect("smk")

    clone:idle()

    if toMonsterArray then arrayAdd(self, clone) end
    if GL then GL:addCharacter(clone) end
    clone:doAI()

    if summoner == "Naruto" or summoner == "SageNaruto" or summoner == "Kakashi"
        or summoner == "RikudoNaruto" or summoner == "Tsunade" or summoner == "Deidara" then
        if cloneTime then
            clone:scheduleOnce("removeClone", cloneTime, function(u) u:removeClone() end)
        end
    end
    return clone
end

function ActionManager:removeClone()
    self:dead()
end

function ActionManager:setBuffEffect(buffName)
    local Effect = require "game.Effect"
    if self._skillBuffEffect then
        self._skillBuffEffect:removeEffect()
        self._skillBuffEffect = nil
    end
    if self._healBuffEffect then
        self._healBuffEffect:removeEffect()
        self._healBuffEffect = nil
    end
    if buffName == "hBuff" then
        local eff = Effect.create("hBuff", self)
        self._healBuffEffect = eff
        eff.node:setPosition(0, 0)
        self.node:addChild(eff.node)
    elseif buffName == "hsBuff" then
        local eff = Effect.create("hsBuff", self)
        eff._baseY = 14
        eff.node:setPosition(0, 14)
        self._skillBuffEffect = eff
        self.node:addChild(eff.node)
    elseif buffName == "tBuff" or buffName == "dcBuff" or buffName == "jdBuff" or buffName == "bmBuff" then
        local eff = Effect.create(buffName, self)
        eff.node:setPosition(0, 0)
        self._skillBuffEffect = eff
        self.node:addChild(eff.node)
    elseif buffName == "dhBuff" then
        local eff = Effect.create("dhBuff", self)
        eff.node:setPosition(0, 0)
        self._dehealBuffEffect = eff
        self.node:addChild(eff.node)
    end
end

function ActionManager:removeBuffEffect(which)
    if which == "hBuff" then
        if self._healBuffEffect then self._healBuffEffect:removeEffect() self._healBuffEffect = nil end
    elseif which == "sBuff" then
        if self._skillBuffEffect then self._skillBuffEffect:removeEffect() self._skillBuffEffect = nil end
    elseif which == "dhBuff" then
        if self._dehealBuffEffect then self._dehealBuffEffect:removeEffect() self._dehealBuffEffect = nil end
    elseif which == "all" then
        if self._healBuffEffect then
            self._healBuffEffect:removeEffect() self._healBuffEffect = nil
            self._healBuffValue = 0
            self._buffStartTime = 0
        end
        if self._powerBuffEffect then self._powerBuffEffect:removeEffect() self._powerBuffEffect = nil end
        if self._skillBuffEffect then self._skillBuffEffect:removeEffect() self._skillBuffEffect = nil end
        if self._dehealBuffEffect then
            self._dehealBuffEffect:removeEffect() self._dehealBuffEffect = nil
            self._dehealBuffValue = 0
            self._debuffStartTime = 0
        end
    end
end

function ActionManager:setBuff(buffValue)
    local duration = self._attackRangeY
    local buffType = self._attackType
    local GL = self._delegate
    self._buffStartTime = self._time
    if buffType == "hBuff" then
        self._healBuffValue = buffValue
        self:schedule("healBuff", 1.0, function(u) u:healBuff() end)
        self:setBuffEffect("hBuff")
    elseif buffType == "sBuff" or buffType == "rsBuff" or buffType == "hsBuff" or buffType == "dcBuff" then
        self._skillUPBuffValue = buffValue
        self:scheduleOnce("disableBuff", duration, function(u) u:disableBuff(0) end)

        self:setBuffEffect(buffType)
        self._sattackValue[1] = self._sattackValue[1] + buffValue
        self._sattackValue[2] = self._sattackValue[2] + buffValue
        self._sattackValue[3] = self._sattackValue[3] + buffValue
        if buffType == "hsBuff" then

            self:_revealInvisibleEnemies()
            if self._character == "Neji" then self._isBati = true end
        end
    elseif buffType == "cBuff" then
        self._skillChangeBuffValue = buffValue
        local ch = self._character
        local resumeExcluded = ch == "Kankuro" or ch == "Chiyo" or ch == "Roshi" or ch == "Han"
            or ch == "Hiruzen" or ch == "Suigetsu" or ch == "Jugo" or ch == "Kisame"
            or ch == "Parents" or ch == "Lee" or ch == "RockLee"
        if ch == "Shino" or ch == "Sai" or ch == "Deidara" then
            if buffValue == 17 then
                self:scheduleOnce("resumeAction", duration, function(u) u:resumeAction() end)
            elseif buffValue == 18 then

                self:unschedule("resumeAction")
                self._actions.nattack = self:createAnimation(self.nattackArray, 10.0, false, true)
                self:scheduleOnce("resumeAction", duration, function(u) u:resumeAction() end)
            end
        elseif ch == "Kiba" then
            if buffValue == 18 then
                self:scheduleOnce("resumeAction", duration, function(u) u:resumeAction() end)
            end
        elseif (ch == "Sasuke" or ch == "ImmortalSasuke") and buffValue == 18 then

            self:unschedule("resumeAction")
            self:unschedule("disableBuff")
            self._isTaunt = false
            self._actions.hurt = self:createAnimation(self.hurtArray, 10.0, false, true)
            self:disableBuff(0)
            self:scheduleOnce("resumeAction", duration, function(u) u:resumeAction() end)
        elseif ch == "Minato" then
            if buffValue == 18 then
                self:scheduleOnce("resumeAction", duration, function(u) u:resumeAction() end)
            end
        elseif not resumeExcluded then
            self:scheduleOnce("resumeAction", duration, function(u) u:resumeAction() end)
        end

        self:changeAction()
    elseif buffType == "tBuff" then
        self._skillChangeBuffValue = buffValue
        self:scheduleOnce("resumeAction", duration, function(u) u:resumeAction() end)
        self:scheduleOnce("disableBuff", duration, function(u) u:disableBuff(0) end)
        self:setBuffEffect("tBuff")
        self:changeAction()
    elseif buffType == "stBuff" then

        local GL2 = self._delegate
        local playerGroup = GL2 and GL2.currentPlayer and GL2.currentPlayer._group
        if self._group == playerGroup or self._role == "Player" then
            self:setOpacity(150)
        else
            self:setVisible(false)
        end
        if self._hpBar then self._hpBar.node:setVisible(false) end
        if self._shadow then self._shadow:setVisible(false) end
        self._isVisable = false
        self:scheduleOnce("disableBuff", duration, function(u) u:disableBuff(0) end)
    elseif buffType == "GroupHeal" or buffType == "GroupBuff" then
        if self._healBuffValue == 0 then
            self._healBuffValue = buffValue
        else
            self._healBuffValue = self._healBuffValue + buffValue
        end
        self:schedule("healBuff", 1.0, function(u) u:healBuff() end)
    end
    if self._role == "Player" and GL and GL.hud then
        GL.hud:setBuffDisplay(buffType, duration)
    end
end

function ActionManager:disableBuff(_delay)
    if self._skillUPBuffValue ~= 0 then
        self._sattackValue[1] = self._sattackValue[1] - self._skillUPBuffValue
        self._sattackValue[2] = self._sattackValue[2] - self._skillUPBuffValue
        self._sattackValue[3] = self._sattackValue[3] - self._skillUPBuffValue
        self._skillUPBuffValue = 0
        if self._character == "Neji" then self._isBati = false end
        self:removeBuffEffect("sBuff")
    elseif self._skillBuffEffect then
        self:removeBuffEffect("sBuff")
    elseif not self._isVisable and self._actionState ~= ST.HURT then

        self._isVisable = true
        self:setVisible(true)
        self:setOpacity(255)
        if self._hpBar then self._hpBar.node:setVisible(true) end
        if self._shadow then self._shadow:setVisible(true) end
    elseif self._character == "Tobi" and self._skillChangeBuffValue ~= 0 then
        self:setOpacity(255)
    end
end

function ActionManager:healBuff()
    local GL = self._delegate
    local elapsed = (self._time - self._buffStartTime) * 1000
    local cap = (self._character == "Tsunade") and 15000 or 10000
    if elapsed > cap then
        self:unschedule("healBuff")
        self._healBuffValue = 0
        self:removeBuffEffect("hBuff")
        return
    end
    if self._character == "Karin" then
        if GL then
            for _, hero in ipairs(GL._CharacterArray or {}) do

                if (hero._role == "Player" or hero._role == "Com")
                    and hero._group == self._group and hero._actionState ~= ST.DEAD
                    and math.abs(hero.x - self.x) <= 128 + self.contentW / 2
                    and math.abs(hero.y - self.y) <= 128 then
                    hero._hp = math.min(hero._hp + self._healBuffValue, hero._maxHP)
                    if hero._hpBar then hero._hpBar:loseHP(hero:getHpPercent()) end
                    if hero._role == "Player" and GL:isHudSubject(hero) then
                        GL:setHPLose(hero:getHpPercent())
                    end
                    if hero._isVisable then hero:setSkillEffect("Kagura") end
                end
            end
        end
    elseif self._character == "Chiyo" then
        if GL then
            for _, hero in ipairs(GL._CharacterArray or {}) do
                if hero ~= self and hero._group == self._group and hero._actionState ~= ST.DEAD
                    and math.abs(hero.x - self.x) < Defines.W / 2 then
                    hero:_gainPattern(self._healBuffValue)
                    hero:setSkillEffect("Hupo")
                end
            end
        end
    elseif self._character == "Slug" then
        if GL then
            local arr = (self._group == "Konoha") and GL._KonohaFlogArray or GL._AkatsukiFlogArray
            for _, flog in ipairs(arr or {}) do
                if flog._actionState ~= ST.DEAD
                    and math.abs(flog.x - self.x) <= 128 + self.contentW / 2
                    and math.abs(flog.y - self.y) <= 128 then
                    flog._hp = math.min(flog._hp + self._healBuffValue, flog._maxHP)
                    if flog._hpBar then flog._hpBar:loseHP(flog:getHpPercent()) end
                end
            end
        end
    elseif self._character == "Sakura" or self._character == "Tsunade" then
        self._hp = math.min(self._hp + self._healBuffValue, self._maxHP)
        if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end
    end
end

function ActionManager:dehealBuff()
    local elapsed = (self._time - self._debuffStartTime) * 1000
    if self._debuffStartTime == 0 then self._debuffStartTime = self._time end
    if elapsed > 10000 then
        self:unschedule("dehealBuff")
        self._walkSpeed = self._originSpeed ~= 0 and self._originSpeed or self._walkSpeed
        self:removeBuffEffect("dhBuff")
        self._dehealBuffValue = 0
        return
    end
    local GL = self._delegate
    if GL then
        for _, hero in ipairs(GL._CharacterArray or {}) do
            if hero._character == "Asuma" then
                self._slayer = hero
                break
            end
        end
    end
    self:setDamage("c_hit", self._dehealBuffValue, self._isFlipped)
    if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end
end

function ActionManager:disableDebuff()
    if self._dehealBuffValue ~= 0 or self._dehealBuffEffect then
        self._walkSpeed = self._originSpeed ~= 0 and self._originSpeed or self._walkSpeed
        self:removeBuffEffect("dhBuff")
        self._dehealBuffValue = 0
        self:unschedule("dehealBuff")
        self:unschedule("disableDebuff")
    elseif self._walkSpeed ~= self._originSpeed and self._originSpeed ~= 0 then
        self._walkSpeed = self._originSpeed
        self:unschedule("disableDebuff")
    end
end

function ActionManager:_swap(slot, spcIdx, fps, isRepeat, isReturn)
    local arr = self["skillSPC" .. spcIdx .. "Array"]
    if arr then
        self._actions[slot] = self:createAnimation(arr, fps, isRepeat, isReturn)
    end
end

function ActionManager:_restoreSlot(slot)
    if self._baseActions and self._baseActions[slot] then
        self._actions[slot] = self._baseActions[slot]
    end
end

function ActionManager:_lockSkillButtons(lock45)
    local GL = self._delegate
    if self._role == "Player" and GL and GL.hud then
        if GL.hud.skill4Button then
            if lock45 then GL.hud.skill4Button:setLock() else GL.hud.skill4Button:unLock() end
        end
        if GL.hud.skill5Button then
            if lock45 then GL.hud.skill5Button:setLock() else GL.hud.skill5Button:unLock() end
        end
        for _, btn in ipairs({ GL.hud.skill1Button, GL.hud.skill2Button,
            GL.hud.skill3Button }) do
            if btn and btn.setBuffLockVisual then
                btn:setBuffLockVisual(lock45 and true or false)
            end
        end
    end
end

function ActionManager:_forceVisibleEnemies()
    self:_revealInvisibleEnemies()
end

function ActionManager:changeAction()
    local ch = self._character
    local value = self._skillChangeBuffValue
    if ch == "Tenten" or ch == "Shino" then
        self:_swap("nattack", 1, 10.0, false, true)
    elseif ch == "Choji" then
        self._isBati = true
        self:_swap("nattack", 3, 10.0, false, true)
        self:_swap("idle", 4, 5.0, true, false)
        self:_swap("walk", 2, 5.0, true, false)
        self._tempAttackType = self._nattackType
        self._nattackType = self._spcattackType[3]
        self._nattackValue = self._nattackValue + 460
        self._nattackRangeX, self._nattackRangeY = 32, 48
        self._isOnlySkillLocked = true
        self._gardValue = self._gardValue + 5000
        if self._hpBar then self._hpBar.y = 108 end
        self:_lockSkillButtons(true)
    elseif ch == "Sakura" then
        self:_swap("nattack", 1, 10.0, false, true)
        self._nattackValue = self._nattackValue + 400
    elseif ch == "Kakuzu" then
        self:setBuffEffect("jdBuff")
    elseif ch == "Sai" or ch == "Deidara" then
        if value == 17 then
            self:_swap("nattack", 1, 10.0, false, true)
        elseif value == 18 then
            self._isAllAttackLocked = true
            self._isBati = true
            self._walkSpeed = 320

            self._originSpeed = 320
            self:_swap("idle", 2, 5.0, true, false)
            self:_swap("walk", 3, 5.0, true, false)
            if self._hpBar then self._hpBar.y = 120 end
            self:_lockSkillButtons(true)
            self:schedule("setMonPer", 0.5, function(u) u:setMonPer() end)
        end
    elseif ch == "Naruto" then
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)
        self:_swap("knockDown", 4, 10.0, false, true)
        self._walkSpeed = 320
        self._originSpeed = 320
        self._isOnlySkillLocked = true
        self._tempAttackValue1 = self._nattackValue
        self._nattackValue = 960
        self._nattackRangeX = self._spcattackRangeX[3]
        self._nattackRangeY = self._spcattackRangeY[3]
        self._nattackType = self._spcattackType[3]
        self._gardValue = self._gardValue + 5000
        self._isBati = true
        self:_lockSkillButtons(true)
    elseif ch == "SageNaruto" or ch == "RikudoNaruto" then
        self._gardValue = self._gardValue + 5000
        self._isBati = true

        self.isPofang = true
        self._walkSpeed = 320
        self._originSpeed = 320
        self:_swap("idle", 4, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)

        self._isOnlySkillLocked = true
        self:_lockSkillButtons(true)
        if ch == "RikudoNaruto" then
            self._tempAttackValue1 = self._nattackValue
            self._nattackValue = 560
        end
    elseif ch == "Konan" then
        self._isBati = true
        self._walkSpeed = 320
        self._originSpeed = 320
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)

        self._isAllAttackLocked = true
        if self._hpBar then self._hpBar.y = 90 end
        self:_lockSkillButtons(true)
    elseif ch == "Kiba" then
        if value == 17 then

            self._isBati = false
            self._kibaAwakened = true
            if self._role == "Player" then
                local GL = self._delegate
                if GL and GL.hud then
                    if GL.hud.skill1Button then GL.hud.skill1Button:setLock() end
                    if GL.hud.skill2Button then GL.hud.skill2Button:unLock() end
                    if GL.hud.skill3Button then GL.hud.skill3Button:unLock() end
                end
            end
            self:_swap("idle", 1, 5.0, true, false)
            self:_swap("walk", 2, 10.0, true, false)
            self:_swap("nattack", 3, 10.0, false, true)
            if self._hpBar then self._hpBar.y = 65 end
            self._skillChangeBuffValue = 0
        elseif value == 18 then
            if self._monsterArray then
                for _, mon in ipairs(self._monsterArray) do
                    if mon._character == "Akamaru" then
                        mon:attack(AB.SKILL2)
                    end
                end
            end
            self._powerUPBuffValue = 360
            self._nattackValue = self._nattackValue + 360
            self:_swap("nattack", 4, 10.0, false, true)
        end
    elseif ch == "Akamaru" then
        self._powerUPBuffValue = 360
        self._nattackValue = self._nattackValue + 360
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)
    elseif ch == "Sasuke" then
        if value == 17 then
            self._isTaunt = true
            self:_swap("hurt", 5, 10.0, false, true)
            self:_forceVisibleEnemies()
        elseif value == 18 then
            self:_swap("idle", 1, 5.0, true, false)
            self:_swap("walk", 2, 10.0, true, false)
            self:_swap("nattack", 3, 10.0, false, true)
            self:_swap("knockDown", 4, 10.0, false, true)
            self._walkSpeed = 320

            self._tempAttackValue1 = self._nattackValue
            self._nattackValue = 560
            self._nattackRangeX = self._spcattackRangeX[3]
            self._nattackRangeY = self._spcattackRangeY[3]
            self._tempAttackType = self._nattackType
            self._nattackType = self._spcattackType[3]
            self._gardValue = self._gardValue + 5000
            self._isBati = true

            self._isOnlySkillLocked = true
            self:_lockSkillButtons(true)
        end
    elseif ch == "ImmortalSasuke" then
        if value == 17 then
            self._isTaunt = true
            self:_swap("hurt", 1, 10.0, false, true)

            self:_forceVisibleEnemies()
        elseif value == 18 then
            self:_swap("idle", 4, 5.0, true, false)
            self:_swap("walk", 3, 10.0, true, false)
            self:_swap("nattack", 2, 10.0, false, true)
            self._walkSpeed = 112

            self._originSpeed = 112

            self._tempAttackValue1 = self._nattackValue
            self._nattackValue = 1160
            self._nattackRangeX, self._nattackRangeY = 156, 64
            self._gardValue = self._gardValue + 5000
            self._isBati = true
            self._isOnlySkillLocked = true
            self:_lockSkillButtons(true)
        end
    elseif ch == "Tobi" then
        self:_swap("walk", 1, 10.0, true, false)
        self._walkSpeed = 320
        self._originSpeed = 320
        self:_forceVisibleEnemies()
    elseif ch == "Gaara" then
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)
        self._gardValue = self._gardValue + 5000
        self._isBati = true
        self._isOnlySkillLocked = true
        if self._hpBar then self._hpBar.y = 134 end
        self:_lockSkillButtons(true)
    elseif ch == "Itachi" then
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)
        self:_swap("knockDown", 4, 10.0, false, true)
        self._walkSpeed = 112
        self._originSpeed = 112

        self._tempAttackValue1 = self._nattackValue
        self._nattackValue = 560
        self._nattackRangeX, self._nattackRangeY = 128, 64
        self._gardValue = self._gardValue + 5000
        self._isBati = true
        self._isOnlySkillLocked = true
        self:_lockSkillButtons(true)
    elseif ch == "Kakashi" then

        self._tempAttackValue1 = self._sattackValue[1]
        self._sattackValue[1] = self._spcattackValue[1]
        self:_swap("skill1", 1, 10.0, false, true)
        self:_swap("skill2", 2, 10.0, false, true)
        self:_swap("idle", 3, 5.0, true, false)
        if self._role == "Player" then
            local GL = self._delegate
            if GL and GL.hud then
                if GL.hud.skill1Button then
                    GL.hud.skill1Button:setDisplayFrame("Kakashi_skill1_1.png")
                end
                if GL.hud.skill2Button then
                    GL.hud.skill2Button:setDisplayFrame("Kakashi_skill2_1.png")
                end
            end
        end
        self:_forceVisibleEnemies()
    elseif ch == "Hiruzen" then
        self._isBati = true
        self._nattackRangeX, self._nattackRangeY = 16, 48

        self._tempAttackValue1 = self._nattackValue
        self._nattackValue = 560
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)

        self._isOnlySkillLocked = true
        self:_lockSkillButtons(true)
    elseif ch == "Suigetsu" then

        self._tempAttackValue1 = self._nattackValue
        self._nattackValue = 1960
        self._nattackRangeX, self._nattackRangeY = 16, 48
        self._isBati = true
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)
        self._isOnlySkillLocked = true
        self:_lockSkillButtons(true)
    elseif ch == "Kisame" then

        self._tempAttackValue1 = self._nattackValue
        self._nattackValue = 660
        self._nattackRangeX, self._nattackRangeY = 32, 48
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)
        self._walkSpeed = 112
        self._originSpeed = 112

        self._isOnlySkillLocked = true
        self:_lockSkillButtons(true)
    elseif ch == "Jugo" then

        self._tempAttackValue1 = self._nattackValue
        self._nattackValue = 1960
        self._nattackRangeX, self._nattackRangeY = 16, 48
        self._isBati = true
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)
        self._walkSpeed = 320
        self._originSpeed = 320
        self._isOnlySkillLocked = true
        self:_lockSkillButtons(true)
    elseif ch == "Parents" then

        self._tempAttackValue1 = self._nattackValue
        self._nattackValue = 2460
        self._nattackRangeX, self._nattackRangeY = 16, 48
        self:_swap("walk", 1, 10.0, true, false)
        self:_swap("nattack", 2, 10.0, false, true)
        self._walkSpeed = 460

        self._isOnlySkillLocked = true
        local GL = self._delegate
        if self._master and self._master._role == "Player"
            and GL and GL.hud and GL.hud.skill2Button then
            GL.hud.skill2Button:setLock()
        end
    elseif ch == "Kankuro" or ch == "Chiyo" then

        if self._role == "Player" then
            local GL = self._delegate
            if GL and GL.hud then
                if GL.hud.skill1Button then GL.hud.skill1Button:setLock() end
                if GL.hud.skill2Button then GL.hud.skill2Button:unLock() end
                if ch == "Chiyo" and GL.hud.skill3Button then
                    GL.hud.skill3Button:unLock()
                end
            end
        end
    elseif ch == "Minato" then
        if value == 17 then
            self:_swap("skill1", 1, 10.0, false, true)

            if self._role == "Player" then
                local GL = self._delegate
                local btn = GL and GL.hud and GL.hud.skill1Button
                if btn then
                    btn:setDisplayFrame(self._character .. "_skill1_1.png")
                    if btn._clickNum < 2 then
                        btn._clickNum = btn._clickNum + 1
                    end
                end
            end
        elseif value == 18 then
            self._nattackValue = self._nattackValue + 200
            self._nattackRangeX, self._nattackRangeY = 16, 48
            self:_swap("nattack", 3, 10.0, false, true)
        end
    elseif ch == "Lee" or ch == "RockLee" then
        self:_changeActionBamen()
    elseif ch == "Tsunade" then

        self._tempAttackValue1 = self._nattackValue
        self._nattackValue = self._nattackValue + 250
        self._isOnlySkillLocked = true
        self._nattackRangeX, self._nattackRangeY = 32, 48
        self._tempAttackType = self._nattackType
        self._nattackType = self._spcattackType[3]
        self._isBati = true
        self._healBuffValue = 3000
        self:schedule("healBuff", 1.0, function(u) u:healBuff() end)
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)
        self:_lockSkillButtons(true)
    elseif ch == "Roshi" or ch == "Han" then
        self._nattackValue = self._nattackValue + 700
        self._nattackRangeX, self._nattackRangeY = 0, 48
        self._tempAttackType = self._nattackType
        self._nattackType = self._spcattackType[2]
        self._isBati = true
        self.isPofang = true
        if self._hpBar then self._hpBar.y = 120 end
        self:_swap("walk", 1, 10.0, true, false)
        self:_swap("nattack", 2, 10.0, false, true)
        self:_swap("idle", 3, 5.0, true, false)
    elseif ch == "Hidan" then
        self._isBati = true
        self._isTaunt = true
        self._isOnlySkillLocked = true
        self:_swap("idle", 1, 5.0, true, false)
        self:_swap("walk", 2, 10.0, true, false)
        self:_swap("nattack", 3, 10.0, false, true)
        self:_lockSkillButtons(true)
    end
end

function ActionManager:_changeActionBamen()
    if self.bamen == 0 and not self._heartEffect then
        local spr = Util.sprite("Bamen_Effect_00.png")
        if spr then
            spr:setPosition(self.contentW / 2 + 40, 60)
            self.node:addChild(spr, 10)
            self._heartEffect = spr
        end
    end
    if self.bamen < 5 then
        self.bamen = self.bamen + 1
        if self._heartEffect then
            local f = Util.frame(string.format("Bamen_Effect_%02d.png", self.bamen - 1))
            if f then self._heartEffect:setSpriteFrame(f) end
        end
    else
        return
    end
    local GL = self._delegate
    if self.bamen == 1 then
        self._nattackValue = self._nattackValue + 30
        if self._role == "Player" and GL and GL.hud and GL.hud.skill4Button then
            GL.hud.skill4Button:unLock()
        end
    elseif self.bamen == 2 then
        self._sattackValue[2] = self._sattackValue[2] + 100
    elseif self.bamen == 3 then
        if not self._skillBuffEffect then
            self:setBuffEffect("bmBuff")
        end
        self:setTransform()
        if self._role == "Player" and GL and GL.hud then
            if GL.hud.skill3Button then GL.hud.skill3Button:unLock() end
            if GL.hud.skill5Button then GL.hud.skill5Button:unLock() end
        end
    elseif self.bamen == 4 then
        self._sattackValue[2] = self._sattackValue[2] + 100
        self._sattackValue[3] = self._sattackValue[3] + 100
    elseif self.bamen == 5 then
        self:_swap("walk", 1, 10.0, true, false)
        self._walkSpeed = 320
        self._originSpeed = 320
        self._sattackValue[2] = self._sattackValue[2] + 100
        self._sattackValue[3] = self._sattackValue[3] + 100
        self._nattackValue = self._nattackValue + 60
    end
end

function ActionManager:_bamenStepDown()
    if not (self._character == "Lee" or self._character == "RockLee") then return end
    if self.bamen <= 0 then return end
    local GL = self._delegate
    if self.bamen == 5 then
        self._walkSpeed = 224
        self._originSpeed = 224
        self:_restoreSlot("walk")
        self._sattackValue[3] = self._sattackValue[3] - 100
        self._sattackValue[2] = self._sattackValue[2] - 100
        self._nattackValue = self._nattackValue - 60
    elseif self.bamen == 4 then
        self._sattackValue[3] = self._sattackValue[3] - 100
        self._sattackValue[2] = self._sattackValue[2] - 100
    elseif self.bamen == 3 then
        self:setTransform()
        if self._role == "Player" and GL and GL.hud and GL.hud.skill3Button then
            GL.hud.skill3Button:setLock()
        end
        if self._skillBuffEffect then
            self._skillBuffEffect:removeEffect()
            self._skillBuffEffect = nil
        end
    elseif self.bamen == 2 then
        self._sattackValue[2] = self._sattackValue[2] - 100
    elseif self.bamen == 1 then
        if self._role == "Player" and GL and GL.hud and GL.hud.skill4Button then
            GL.hud.skill4Button:setLock()
        end
        self._nattackValue = self._nattackValue - 30
    end
    self.bamen = self.bamen - 1
    if self.bamen == 0 then
        if self._heartEffect then
            self._heartEffect:removeFromParent()
            self._heartEffect = nil
        end
    elseif self._heartEffect then
        local f = Util.frame(string.format("Bamen_Effect_%02d.png", self.bamen - 1))
        if f then self._heartEffect:setSpriteFrame(f) end
    end
end

function ActionManager:changeAction2()
    if self._character ~= "Minato" then return end
    self._attackValue = self._spcattackValue[2]
    self._attackType = self._spcattackType[2]
    self._attackRangeX = self._spcattackRangeX[2]
    self._attackRangeY = self._spcattackRangeY[2]
    self:_swap("skill2", 2, 10.0, false, true)
end

function ActionManager:setActionResume2()
    if self._character ~= "Minato" then return end
    self:_restoreSlot("skill2")
end

function ActionManager:_revertTransform(fromResume)
    local ch = self._character
    local wasLocked = self._isOnlySkillLocked or self._isAllAttackLocked

    local kibaDismount = ch == "Kiba" and not fromResume and self._kibaAwakened
    if kibaDismount then self._kibaAwakened = false end
    for _, slot in ipairs({ "idle", "walk", "nattack", "hurt", "skill1", "skill2" }) do
        if not (ch == "Kiba" and self._kibaAwakened
            and (slot == "idle" or slot == "walk")) then
            self:_restoreSlot(slot)
        end
    end

    local knockHandled = false
    local function forceSwappedKnockDown()
        if fromResume and self._actionState ~= ST.DEAD then
            self._actionState = ST.WALK
            self:knockDown()
        end
        self:_restoreSlot("knockDown")
        knockHandled = true
    end

    if ch == "Choji" then
        self._nattackValue = self._nattackValue - 460
        self._gardValue = self._gardValue - 5000
        if self._tempAttackType then self._nattackType = self._tempAttackType end
        if self._hpBar then self._hpBar.y = self._height end
    elseif ch == "Sakura" then
        self._nattackValue = self._nattackValue - 400
    elseif ch == "Naruto" then
        if self._tempAttackValue1 then
            self._nattackValue = self._tempAttackValue1
            self._tempAttackValue1 = nil
        end
        if self._tempAttackType then self._nattackType = self._tempAttackType end
        self._nattackRangeX, self._nattackRangeY = 16, 48
        self._gardValue = self._gardValue - 5000

        forceSwappedKnockDown()
    elseif ch == "SageNaruto" or ch == "RikudoNaruto" then
        if not (ch == "SageNaruto" and self._level == 6) then
            self._gardValue = self._gardValue - 5000
        end

        self.isPofang = false
        if ch == "RikudoNaruto" then
            if self._tempAttackValue1 then
                self._nattackValue = self._tempAttackValue1
                self._tempAttackValue1 = nil
            else
                self._nattackValue = self._baseNattackValue or self._nattackValue
            end
        end

        self._isOnlySkillLocked = false
        self:_lockSkillButtons(false)
        if ch == "SageNaruto" and self._level == 6 and fromResume then

            if self._actionState ~= ST.DEAD then
                self:_swap("knockDown", 5, 10.0, false, true)
                self._actionState = ST.WALK
                self:knockDown()
            end
            self:_restoreSlot("knockDown")
            knockHandled = true
        elseif fromResume then

            if self._actionState ~= ST.DEAD then
                self._actionState = ST.WALK
                self:idle()
            end
            knockHandled = true
        end
    elseif ch == "Sasuke" then
        if self._skillChangeBuffValue == 18 then

            if self._tempAttackValue1 then
                self._nattackValue = self._tempAttackValue1
                self._tempAttackValue1 = nil
            else
                self._nattackValue = self._baseNattackValue or self._nattackValue
            end
            self._nattackRangeX, self._nattackRangeY = 16, 48
            self._gardValue = self._gardValue - 5000
            if self._tempAttackType then self._nattackType = self._tempAttackType end

            forceSwappedKnockDown()
        end
        self._isTaunt = false
    elseif ch == "ImmortalSasuke" then
        if self._skillChangeBuffValue == 18 then

            if self._tempAttackValue1 then
                self._nattackValue = self._tempAttackValue1
                self._tempAttackValue1 = nil
            else
                self._nattackValue = self._baseNattackValue or self._nattackValue
            end
            self._nattackRangeX, self._nattackRangeY = 16, 48
            self._gardValue = self._gardValue - 5000

            local GL = self._delegate
            if fromResume and GL and self._monsterArray then
                local mons = {}
                for _, mon in ipairs(self._monsterArray) do mons[#mons + 1] = mon end
                for _, mon in ipairs(mons) do GL:removeUnit(mon) end
                self._monsterArray = {}
            end
        end
        self._isTaunt = false
    elseif ch == "Gaara" or ch == "Itachi" then
        self._gardValue = self._gardValue - 5000
        if ch == "Gaara" and self._hpBar then self._hpBar.y = self._height end
        if ch == "Itachi" then

            if self._tempAttackValue1 then
                self._nattackValue = self._tempAttackValue1
                self._tempAttackValue1 = nil
            else
                self._nattackValue = self._baseNattackValue or self._nattackValue
            end
            self._nattackRangeX, self._nattackRangeY = 16, 48

            forceSwappedKnockDown()
            local GL = self._delegate
            if GL and self._monsterArray then
                local mons = {}
                for _, mon in ipairs(self._monsterArray) do mons[#mons + 1] = mon end
                for _, mon in ipairs(mons) do GL:removeUnit(mon) end
                self._monsterArray = {}
            end
        end
    elseif ch == "Hiruzen" or ch == "Suigetsu" or ch == "Kisame" or ch == "Jugo" then

        if self._tempAttackValue1 then
            self._nattackValue = self._tempAttackValue1
            self._tempAttackValue1 = nil
        else
            self._nattackValue = self._baseNattackValue or self._nattackValue
        end
        if ch == "Kisame" then

            self._nattackRangeX, self._nattackRangeY = 16, 48
        end
    elseif ch == "Parents" then

        if self._tempAttackValue1 then
            self._nattackValue = self._tempAttackValue1
            self._tempAttackValue1 = nil
        else
            self._nattackValue = self._baseNattackValue or self._nattackValue
        end

        local GL = self._delegate
        if self._master and self._master._role == "Player"
            and GL and GL.hud and GL.hud.skill2Button then
            GL.hud.skill2Button:unLock()
        end
    elseif ch == "Kankuro" or ch == "Chiyo" then

        local GL = self._delegate
        if self._role == "Player" and GL and GL.hud then
            if GL.hud.skill1Button then GL.hud.skill1Button:unLock() end
            if GL.hud.skill2Button then GL.hud.skill2Button:setLock() end
            if ch == "Chiyo" and GL.hud.skill3Button then
                GL.hud.skill3Button:setLock()
            end
        end
    elseif ch == "Kakuzu" then

        self:removeBuffEffect("sBuff")
    elseif ch == "Kakashi" then

        if self._tempAttackValue1 then
            self._sattackValue[1] = self._tempAttackValue1
            self._tempAttackValue1 = nil
        end
        if self._role == "Player" then
            local GL = self._delegate
            if GL and GL.hud then
                if GL.hud.skill1Button then
                    GL.hud.skill1Button:setDisplayFrame("Kakashi_skill1.png")
                end
                if GL.hud.skill2Button then
                    GL.hud.skill2Button:setDisplayFrame("Kakashi_skill2.png")
                end
            end
        end
    elseif ch == "Konan" then
        if self._hpBar then self._hpBar.y = self._height end
    elseif ch == "Kiba" or ch == "Akamaru" then
        if self._powerUPBuffValue ~= 0 then
            self._nattackValue = self._nattackValue - self._powerUPBuffValue
            self._powerUPBuffValue = 0
        end
        if ch == "Kiba" and kibaDismount then

            local GL = self._delegate
            if self._role == "Player" and GL and GL.hud then
                if GL.hud.skill1Button then GL.hud.skill1Button:unLock() end
                if GL.hud.skill2Button then GL.hud.skill2Button:setLock() end
                if GL.hud.skill3Button then GL.hud.skill3Button:setLock() end
            end
        elseif ch == "Kiba" and self._kibaAwakened then
            self:_swap("nattack", 3, 10.0, false, true)
        end
    elseif ch == "Minato" then
        if self._skillChangeBuffValue == 18 then
            self._nattackValue = self._nattackValue - 200
        end
    elseif ch == "Tsunade" then

        if self._tempAttackValue1 then
            self._nattackValue = self._tempAttackValue1
            self._tempAttackValue1 = nil
        else
            self._nattackValue = self._nattackValue - 250
        end
        self._nattackRangeX, self._nattackRangeY = 16, 48
        if self._tempAttackType then self._nattackType = self._tempAttackType end
        self:unschedule("healBuff")
        self._healBuffValue = 0
    elseif ch == "Roshi" or ch == "Han" then
        self._nattackValue = self._nattackValue - 700
        if self._tempAttackType then self._nattackType = self._tempAttackType end
        self.isPofang = false
        if self._hpBar then self._hpBar.y = self._height end
    elseif ch == "Sai" or ch == "Deidara" then
        self:unschedule("setMonPer")
        if self._hpBar then self._hpBar.y = self._height end
    elseif ch == "Hidan" then
        self._isTaunt = false

        local GL = self._delegate
        if GL and self._monsterArray then
            local mons = {}
            for _, mon in ipairs(self._monsterArray) do mons[#mons + 1] = mon end
            for _, mon in ipairs(mons) do GL:removeUnit(mon) end
            self._monsterArray = {}
        end

        if self._role == "Player" and GL and GL.hud and GL.hud.skill1Button then
            GL.hud.skill1Button:unLock()
        end
    elseif ch == "Ino" then
        if self._isBati then

            local GL = self._delegate
            if GL then
                for _, hero in ipairs(GL._CharacterArray or {}) do
                    if hero._isControled then
                        hero._isControled = false
                        hero:changeGroup()
                        if hero._role == "Player" then
                            hero._isAI = false
                            hero:unschedule("setAI")
                            if GL.hud then GL.hud._isAllButtonLocked = false end
                        end
                        if self._role == "Player" then
                            GL.controlChar = nil
                        end
                        if fromResume and self._actionState ~= ST.DEAD then
                            self:idle()
                        end
                        hero._controler = nil
                    end
                end
            end
        end
    end
    if not knockHandled then self:_restoreSlot("knockDown") end

    self._walkSpeed = 224

    self._originSpeed = 224
    self._isBati = false
    self._isOnlySkillLocked = false
    self._isAllAttackLocked = false
    self:_lockSkillButtons(false)
    self._skillChangeBuffValue = 0

    if kibaDismount then self._isBati = true end

    if fromResume and wasLocked
        and (self._actionState == ST.IDLE or self._actionState == ST.WALK) then
        self._actionState = ST.WALK
        self:idle()
    end
end

function ActionManager:resumeAction()
    self:_revertTransform(true)
end

function ActionManager:setActionResume()
    self:_revertTransform(false)
end

function ActionManager:setTransform()
    local map = {
        Naruto = "SageNaruto",
        SageNaruto = "RikudoNaruto",
        Jiraiya = "SageJiraiya",
        Sasuke = "ImmortalSasuke",
        Lee = "RockLee",
        RockLee = "Lee",
    }
    local newName = map[self._character]
    if not newName then return end
    self._acceptsAttack = false
    self:unschedule("dehealBuff")
    if self._character == "Lee" or self._character == "RockLee" then
        self:removeBuffEffect("dhBuff")
    else
        if self._skillUPBuffValue ~= 0 then self:disableBuff(0) end
        self:removeBuffEffect("all")
    end
    local savedMaxHP, savedHP, savedNattack = self._maxHP, self._hp, self._nattackValue
    local role, group = self._role, self._group
    local keepName = self._character
    self:setID(newName, role, group)
    if keepName == "Lee" or keepName == "RockLee" then
        self._character = keepName
    end
    self._maxHP = savedMaxHP
    self._hp = savedHP
    self._nattackValue = savedNattack
    self._acceptsAttack = true
    if self._hpBar then
        self._hpBar.y = self._height
        self._hpBar:loseHP(self:getHpPercent())
    end
    if self.isGearCD then
        self._sattackcoldDown[1] = self._sattackcoldDown[1] - 5
        self._sattackcoldDown[2] = self._sattackcoldDown[2] - 5
        self._sattackcoldDown[3] = self._sattackcoldDown[3] - 5
    end
    local GL = self._delegate

    if GL and GL.hud and GL:isHudSubject(self)
        and keepName ~= "Lee" and keepName ~= "RockLee" then
        GL.hud:refreshPlayerButtons(self)
    end
    self:idle()
end

function ActionManager:setCommand(commandType)
    local GL = self._delegate
    if commandType == "addHP" then

        if self._hpBar then
            self._hp = self._maxHP
            self._hpBar.y = self._height
            self._hpBar:loseHP(self:getHpPercent())
        end
    elseif commandType == "setInvincible" then
        self._isWudi = true
    elseif commandType == "reInvincible" then

        if not self._detonationGhost then
            self._isWudi = false
        end
    elseif commandType == "setGainCKR" then
        self:_gainPattern(1500)
    elseif commandType == "setInvisible" then
        self:setVisible(false)
        self._isVisable = false
    elseif commandType == "reInvisible" then
        self:setVisible(true)
        self._isVisable = true
    elseif commandType == "setTransport2" then

        local tsX, tsY = self.x, self.y
        if self._monsterArray and self._actionState ~= ST.ATTACK then
            for _, mon in ipairs(self._monsterArray) do
                if mon._character == "HiraishinMark" then
                    tsX, tsY = mon.x, mon.y
                    mon:attack(AB.NAttack)
                end
            end
        end
        self:setPosition(tsX, tsY)
        self.node:setLocalZOrder(-math.floor(tsY))
        if GL then GL:postUpdateMap(self) end
    elseif commandType == "setTransport" then
        local target = self._mainTarget
        if target then
            self._isFlipped = target._isFlipped
            self:setFlipX(self._isFlipped)
        end
        if self._character == "Sakura" then
            self._originY = (self.y == 0) and 0.1 or self.y
            self:setPosition(self.x, self.y + 64)

            self.node:setLocalZOrder(-math.floor(self._originY))
            return
        end
        if self._markPoint.x ~= 0 then
            self._startPoint = { x = self.x, y = self.y }
            self:setPosition(self._markPoint.x, self._markPoint.y)
            self._markPoint = { x = 0, y = 0 }
        elseif self._startPoint.x ~= 0 then
            self:setPosition(self._startPoint.x, self._startPoint.y)
            self._startPoint = { x = 0, y = 0 }
        end
        if GL then GL:postUpdateMap(self) end
        if self._character ~= "Yominuma" then
            self.node:setLocalZOrder(-math.floor(self.y))
        end
    elseif commandType == "reTransport" then
        local groundY = self._originY
        self._originY = 0
        self:setPosition(self.x, groundY)
    elseif commandType == "setDead" then
        self._isSuicide = true

        if self._character == "Deidara" and self._className == "Hero"
            and not self._detonationDead then
            self._detonationDead = true
            self._detonationGhost = true
            self._isWudi = true
            self:scheduleOnce("detonationDead", 4.0, function(u)
                if not u._detonationDead then return end
                u._detonationDead = nil
                u._detonationGhost = nil
                u._isWudi = false
                if u._actionState ~= ST.DEAD then u:dead() end
            end)
        else
            self:dead()
        end
    elseif commandType == "findTarget" then

        if not self:findEnemy("Hero") then
            if not self:findEnemy("Flog")
                or self._character == "RikudoNaruto" or self._character == "SageNaruto" then
                self._mainTarget = nil
            end
        end
        local target = self._mainTarget
        if target then
            local ty = (target._originY ~= 0) and target._originY or target.y
            local ch = self._character
            if ch == "Dogs" or ch == "Yominuma" or ch == "SandBall" or ch == "Sabaku"
                or ch == "Yataikuzu" or ch == "Lee" or ch == "RockLee" then
                self._markPoint = { x = target.x, y = ty }
            elseif ch == "Tsukuyomi" then

                self._markPoint = { x = target.x,
                    y = (target._originY ~= 0) and target._originY or (target.y + 2) }
            elseif ch == "KageFeng" then
                self._markPoint = { x = target.x, y = ty - 6 }
            else
                self._markPoint = { x = target.x + (target._isFlipped and 32 or -32), y = ty }
            end
        end
    elseif commandType == "setRevive" then
        if GL then
            for _, hero in ipairs(GL._CharacterArray or {}) do

                if hero._group == self._group and hero._actionState == ST.DEAD and hero.rebornSprite
                    and (hero._role == "Player" or hero._role == "Com") then
                    hero:unschedule("reborn")
                    hero:reborn(0.1)
                end
            end
        end
    elseif commandType == "setTrade" then
        if GL then
            for _, hero in ipairs(GL._CharacterArray or {}) do
                if hero._actionState == ST.DEAD and hero.rebornSprite and hero.hearts > 0
                    and hero._character ~= "Kakuzu"
                    and (hero._role == "Player" or hero._role == "Com")
                    and math.abs(hero.x - self.x) <= 48 and math.abs(hero.y - self.y) <= 48 then
                    hero.hearts = hero.hearts - 1
                    if hero._group ~= self._group then
                        self._maxHP = self._maxHP + 100
                        self._nattackValue = self._nattackValue + 5
                        if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end
                    end
                    if self._role == "Player" then
                        local coin = 50
                        if GL._isHardCoreGame then
                            coin = 50 + (hero._level - 1) * 10
                        end

                        if GL.hud then GL.hud:setCoin(coin) end
                        self:setCoinDisplay(coin)
                    end
                end
            end
        end
    elseif commandType == "addExtern" then
        if self._character == "Tenten" and GL then
            local frames = {}
            for i = 1, 10 do
                local f = Util.frame(string.format("Tenten_Extern_0%d.png", i))
                if f then frames[#frames + 1] = f end
            end
            if #frames > 0 then
                local spr = ax.Sprite:createWithSpriteFrame(frames[1])
                spr:setAnchorPoint(ax.p(0.5, 0))
                spr:setPosition(self.x, self.y)
                GL:addChild(spr, -math.floor(self._originY))
                local anim = ax.Animation:createWithSpriteFrames(frames, 0.1)
                spr:runAction(ax.Sequence:create({
                    ax.Animate:create(anim),
                    ax.CallFunc:create(function() spr:removeFromParent() end),
                }))
            end
        end
    elseif commandType == "pauseJump" then
        if self._jumpUPAction then

            local tw = self._jumpUPAction
            self:_removeTween(tw)
            tw.t = 0
            tw.pe = 0
            tw.sx, tw.sy = self.x, self.y
            self._tweens[#self._tweens + 1] = tw
        end
    elseif commandType == "setCounter" then

        local near = false
        if self._monsterArray then
            for _, mon in ipairs(self._monsterArray) do
                if math.abs(mon.x - self.x) < 40 and math.abs(mon.y - self.y) < 15 then
                    near = true
                    break
                end
            end
        end
        if near and GL then
            for _, hero in ipairs(GL._CharacterArray or {}) do
                if hero._group ~= self._group
                    and (hero._role == "Player" or hero._role == "Com")
                    and hero._actionState ~= ST.DEAD
                    and hero._hpBar then
                    hero._slayer = self
                    hero:setDamage("c_hit", math.min(hero._hp, 2000), false)
                    hero._hpBar:loseHP(hero:getHpPercent())
                    if GL:isHudSubject(hero) then GL:setHPLose(hero:getHpPercent()) end
                end
            end
        elseif self._hpBar then
            self._slayer = self
            self:setDamage("c_hit", math.min(self._hp, 2000), false)
            self._hpBar:loseHP(self:getHpPercent())
            if GL and GL:isHudSubject(self) then GL:setHPLose(self:getHpPercent()) end
        end
        self:setActionResume()
    end

end

function ActionManager:changeGroup()
    if self._group == "Konoha" then
        self._group = "Akatsuki"
    else
        self._group = "Konoha"
    end
    local GL = self._delegate
    if GL then GL:recolorAllBars() end
end

function ActionManager:setItem(itemType)
    if self._isControled then return end
    if itemType ~= AB.Item1 then return end
    local GL = self._delegate

    if self._character == "Kankuro" or self._character == "Chiyo"
        or self._character == "Kiba" or self._character == "Kakuzu" then
        if self._monsterArray then
            for _, mon in ipairs(self._monsterArray) do
                if mon._character ~= "Traps" then
                    mon:setItem(itemType)
                end
            end
        end
    end
    if self._role == "Player" and self._isAI then
        if GL and GL.hud then
            if not GL.hud:offCoin(50) then return end
        end
    elseif self._role ~= "Player" then
        self:minusCoin(50)
    end

    self._isCanItem1 = false
    self:scheduleOnce("enableItem1", 5.0, function(u) u:enableItem1() end)
    local heal = 3000 + self.gearRecoverValue
    self._hp = math.min(self._hp + heal, self._maxHP)
    if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end
    if not self._isHealling and not self._healItemEffect then
        self:_makeItemEffect("hp_restore", "_healItemEffect")
    end
end

local GEAR_PRICES = { [0] = 500, [1] = 1000, [2] = 1000, [3] = 500, [4] = 1000, [5] = 1000, [6] = 500, [7] = 1000, [8] = 1000 }

function ActionManager:setGear(gear)
    local price = GEAR_PRICES[gear]
    if not price then return false end
    if self._gearArray and #self._gearArray > 2 then return false end
    if self._coin < price then return false end
    local GL = self._delegate
    if self._role == "Player" then
        if GL and GL.hud then
            if not GL.hud:offCoin(price) then return false end
        end
    else
        self:minusCoin(price)
    end
    if not self._gearArray then self._gearArray = {} end
    self._gearArray[#self._gearArray + 1] = gear
    if gear == GT.gear00 then
        self._isCanGear00 = true
    elseif gear == GT.gear01 then
        self.gearCKRValue = 25
    elseif gear == GT.gear02 then
        self.isAttackGainCKR = true
    elseif gear == GT.gear03 then
        self._isCanGear03 = true
    elseif gear == GT.gear04 then
        self._nattackValue = self._nattackValue + 160
        if self._tempAttackValue1 then
            self._tempAttackValue1 = self._tempAttackValue1 + 160
        end
        self.isPofang = true
    elseif gear == GT.gear05 then
        self.isGearCD = true
        self._sattackcoldDown[1] = self._sattackcoldDown[1] - 5
        self._sattackcoldDown[2] = self._sattackcoldDown[2] - 5
        self._sattackcoldDown[3] = self._sattackcoldDown[3] - 5
        if self._role == "Player" and GL and GL.hud then
            GL.hud:refreshSkillCDs(self)
        end
    elseif gear == GT.gear06 then
        self._isCanGear06 = true
    elseif gear == GT.gear07 then
        self.gearRecoverValue = 3000
        if self._role == "Player" and GL and GL.hud and GL.hud.item1Button then
            GL.hud.item1Button:setCD(3000)
            GL.hud.item1Button._isColdChanged = true
        end
    elseif gear == GT.gear08 then
        self._maxHP = self._maxHP + 6000
        self.isHujia = true

        if self._hpBar then self._hpBar:loseHP(self:getHpPercent()) end
    end

    if GL and GL.hud and GL:isHudSubject(self) then
        GL.hud:updateGears()
    end
    return true
end

function ActionManager:useGear(gear)

    if self._isControled then return end
    local st = self._actionState
    if gear == GT.gear00 then
        if not self._isCanGear00 then return end
        if not (st == ST.IDLE or st == ST.WALK or st == ST.ATTACK) then return end
        if self._walkSpeed ~= 224 then return end
        self._isCanGear00 = false
        self._walkSpeed = 320
        self:_makeItemEffect("speedUp", "_speedItemEffect")
        self:scheduleOnce("enableGear00", 15.0, function(u) u:enableGear00() end)
        self:_applyStealth()
        if KTools.isVoice() then Audio.playEffect("asset/Audio/Effect/suzou_effect.mp3") end
        self:schedule("disableGear1", 3.0, function(u) u:disableGear1() end)
    elseif gear == GT.gear03 then
        if not self._isCanGear03 then return end
        self._isCanGear03 = false
        self:setMon("Traps")
        self:scheduleOnce("enableGear03", 15.0, function(u) u:enableGear03() end)
    elseif gear == GT.gear06 then
        if not self._isCanGear06 then return end
        if self._isWudi or self._isBati then return end
        if not (st == ST.IDLE or st == ST.WALK or st == ST.FLOAT or st == ST.AIRHURT
            or st == ST.HURT or st == ST.KOCKDOWN) then return end
        self._isCanGear06 = false

        self._isSticking = false
        if st == ST.FLOAT or st == ST.AIRHURT then
            self:setPosition(self.x, self._originY)

            self._originY = 0
        end
        self:idle()
        self:setSkillEffect("tishen")
        if KTools.isVoice() then Audio.playEffect("asset/Audio/Effect/poof2.mp3") end
        self:_applyStealth()
        self:scheduleOnce("disableGear2", 1.0, function(u) u:disableGear2() end)
        self:scheduleOnce("enableGear06", 15.0, function(u) u:enableGear06() end)
    end
end

function ActionManager:_applyStealth()
    local GL = self._delegate
    local playerGroup = GL and GL.currentPlayer and GL.currentPlayer._group
    if self._group == playerGroup or self._role == "Player" then
        self:setOpacity(150)
    else
        self:setVisible(false)
    end
    if self._hpBar then self._hpBar.node:setVisible(false) end
    if self._shadow then self._shadow:setVisible(false) end
    self._isVisable = false
end

function ActionManager:disableGear1()

    if not self._isVisable and self._actionState ~= ST.HURT then
        self._isVisable = true
        self:setVisible(true)
        self:setOpacity(255)
        if self._hpBar then self._hpBar.node:setVisible(true) end
        if self._shadow then self._shadow:setVisible(true) end
    else
        self:unschedule("disableGear1")
        if self._walkSpeed == 320 then self._walkSpeed = 224 end
    end
end

function ActionManager:disableGear2()
    if not self._isVisable then
        self._isVisable = true
        self:setVisible(true)
        self:setOpacity(255)
        if self._hpBar then self._hpBar.node:setVisible(true) end
        if self._shadow then self._shadow:setVisible(true) end
    end
end

function ActionManager:enableGear00() self._isCanGear00 = true end
function ActionManager:enableGear03() self._isCanGear03 = true end
function ActionManager:enableGear06() self._isCanGear06 = true end

function ActionManager:dead()
    if self._actionState == ST.DEAD then return end
    local GL = self._delegate

    if GL and GL._cineCaster == self then GL:_endCinematic() end
    self._acceptsAttack = false

    self._markPoint = { x = 0, y = 0 }
    self._startPoint = { x = 0, y = 0 }

    self._detonationDead = nil
    self._detonationGhost = nil

    self._isWudi = false

    if self._isControled then
        self._isControled = false
        self:changeGroup()
        local ctrl = self._controler
        if ctrl and ctrl._role == "Player" and GL then
            GL.controlChar = nil
        end
        if self._role == "Player" then
            self._isAI = false
            if GL and GL.hud then GL.hud._isAllButtonLocked = false end
        end
        if ctrl and ctrl._actionState ~= ST.DEAD then
            ctrl:unschedule("resumeAction")
            ctrl:idle()
            ctrl._isBati = false
        end
        self._controler = nil
    end
    if self._skillChangeBuffValue ~= 0 then
        if self._character == "Minato" then

            self:setActionResume2()
        else
            self:setActionResume()
        end
    end
    if self._skillUPBuffValue ~= 0 then
        self:disableBuff(0)
    end
    self:removeBuffEffect("all")
    self:unschedule("healBuff")
    self:unschedule("dehealBuff")
    if self._isSuicide then

        self._isSuicide = false
        self.rebornLabelTime = 3
    else
        self.rebornLabelTime = 0
        self._deadNum = self._deadNum + 1

        if GL and GL.hud and GL:isHudSubject(self) then
            GL.hud:refreshKillDeadLabels()
        end
    end
    if self._hpBar then
        self._hpBar.node:removeFromParent()
        self._hpBar = nil
    end
    if self.hearts < 1 then
        self.hearts = self.hearts + 1
    end

    if self._character == "Kakuzu" and self._heartEffect then
        local f = Util.frame(string.format("Heart_Effect_%02d.png", self.hearts))
        if f then self._heartEffect:setSpriteFrame(f) end
    end

    if self._character == "Kakuzu" and self._role == "Player" and self._level >= 2 and GL and GL.hud and GL.hud.skill4Button then
        GL.hud.skill4Button:unLock()
    end
    self:_bamenStepDown()
    if self._actionState == ST.FLOAT or self._actionState == ST.AIRHURT then
        self._actionState = ST.DEAD
        self:unschedule("removeClone")
        self:schedule("checkActionFinish", 0, function(u) u:checkActionFinish() end)
        return
    end
    if self._actionState == ST.JUMP then
        self:setPosition(self.x, self._originY)
        self._originY = 0
        self.node:setLocalZOrder(-math.floor(self.y))
    end
    self:_playDeadSequence()
end

function ActionManager:_playDeadSequence()
    self:stopAllActions()
    self._actionState = ST.DEAD
    if self._role == "Clone" or self._role == "Summon" then
        self:setSkillEffect("smk")
        self:dealloc()
        return
    end

    if self._actions.dead then
        local prog = self._actions.dead
        local steps = {}
        for _, s in ipairs(prog.steps) do steps[#steps + 1] = s end
        steps[#steps + 1] = { kind = "call", fn = function(u) u:dealloc() end }
        self:_runProgram({ steps = steps, isRepeat = false, isReturn = false })
    else
        self:dealloc()
    end
end

function ActionManager:dealloc() end
function ActionManager:setAI(_dt) end
function ActionManager:reborn(_dt) end

function ActionManager:doAI()
    self._isAI = true
    self:schedule("setAI", 0.1, function(u, dt) u:setAI(dt) end)
end

function ActionManager:findEnemy(enemyType, searchRange, masterRange)
    local GL = self._delegate
    if not GL then return nil end
    local list
    if enemyType == "Hero" then
        list = GL._CharacterArray
    elseif enemyType == "Flog" then
        list = (self._group == "Konoha") and GL._AkatsukiFlogArray or GL._KonohaFlogArray
    elseif enemyType == "Tower" then
        list = GL._TowerArray
    else
        return nil
    end
    local range = searchRange or (Defines.W / 2)
    local best, bestDist = nil, nil
    for _, target in ipairs(list or {}) do
        if target._group ~= self._group
            and target._actionState ~= ST.DEAD
            and target._isVisable and not target._isWudi
            and target._role ~= "Kuilei"
            and not ((self._actionState == ST.OATTACK or self._actionState == ST.O2ATTACK
                or (self._master and (self._master._actionState == ST.OATTACK
                    or self._master._actionState == ST.O2ATTACK)))
                and (target._role == "Clone" or target._role == "Summon" or target._className == "Monster")) then
            local spx = target.x - self.x
            if math.abs(spx) < range then
                if target._isTaunt then
                    self._mainTarget = target
                    return target
                end
                local d = Util.dist(self.x, self.y, target.x, target.y)
                if not bestDist or d < bestDist then
                    best, bestDist = target, d
                end
            end
        end
    end
    self._mainTarget = best
    return best
end

function ActionManager:findEnemy2(enemyType)
    local GL = self._delegate
    if not GL then return nil end
    local list
    if enemyType == "Hero" then
        list = GL._CharacterArray
    elseif enemyType == "Flog" then
        list = (self._group == "Konoha") and GL._AkatsukiFlogArray or GL._KonohaFlogArray
    elseif enemyType == "Tower" then
        list = GL._TowerArray
    else
        return nil
    end
    local friendCP, enemyCP = 0, 0
    local best, bestDist = nil, nil
    local mapW = GL.mapWidthPx or 3072
    for _, target in ipairs(list or {}) do
        local spx = target.x - self.x
        if target._group == self._group then
            if math.abs(spx) < 3 * 32 and target._role ~= "Clone" and target._role ~= "Summon"
                and target._character ~= "Roshi" and target._character ~= "Han"
                and target._actionState ~= ST.DEAD then
                local base = (target._isCanSkill1 and self._sattackCombatPoint[1] or 0)
                    + (target._isCanSkill2 and self._sattackCombatPoint[2] or 0)
                    + (target._isCanSkill2 and self._sattackCombatPoint[3] or 0)
                friendCP = friendCP + base + target._hp
                    + math.floor(target._ckr / 15000) * target._sattackCombatPoint[4]
                    + math.floor(target._ckr2 / 25000) * target._sattackCombatPoint[5]
            end
        else
            if math.abs(spx) < Defines.W / 2 and target._role ~= "Clone" and target._role ~= "Summon"
                and target._character ~= "Roshi" and target._character ~= "Han"
                and target._actionState ~= ST.DEAD then
                local base = (target._isCanSkill1 and self._sattackCombatPoint[1] or 0)
                    + (target._isCanSkill2 and self._sattackCombatPoint[2] or 0)
                    + (target._isCanSkill2 and self._sattackCombatPoint[3] or 0)
                enemyCP = enemyCP + base + target._hp
                    + math.floor(target._ckr / 15000) * target._sattackCombatPoint[4]
                    + math.floor(target._ckr2 / 25000) * target._sattackCombatPoint[5]
            end
            if not target._isWudi and target._actionState ~= ST.DEAD
                and target.x > 3 * 32 and target.x < mapW - 3 * 32 then
                local d = Util.dist(self.x, self.y, target.x, target.y)
                if not bestDist or d < bestDist then
                    best, bestDist = target, d
                end
            end
        end
    end
    self.friendCombatPoint = friendCP
    self.enemyCombatPoint = enemyCP
    self._mainTarget = best
    return best
end

function ActionManager:findTargetEnemy(enemyType, isTowerDected)
    local GL = self._delegate
    if not GL then return false end
    local list
    if enemyType == "Hero" then
        list = GL._CharacterArray
    elseif enemyType == "Flog" then
        list = (self._group == "Konoha") and GL._AkatsukiFlogArray or GL._KonohaFlogArray
    else
        return false
    end
    for _, target in ipairs(list or {}) do
        if target._group ~= self._group and target._actionState ~= ST.DEAD then
            local inBase
            if GL.zhenying and GL.zhenying > 0 then
                inBase = target.x >= 81 * 32
            else
                inBase = target.x <= 14 * 32
            end
            if inBase then
                if target.isHurtingTower then
                    if self._character == "Choji" or self._character == "Sakura" then
                        return true
                    end
                    self._mainTarget = target
                end
            end
        end
    end
    if isTowerDected then return false end
    return false
end

function ActionManager:checkBase()
    local GL = self._delegate
    if not GL then return false end
    local function scan(list)
        for _, target in ipairs(list or {}) do
            if target._group ~= self._group and target._actionState ~= ST.DEAD then
                if (self._group == "Konoha" and target.x <= 11 * 32)
                    or (self._group == "Akatsuki" and target.x >= 85 * 32) then
                    self._mainTarget = target
                    return true
                end
            end
        end
        return false
    end
    if scan(GL._CharacterArray) then return true end
    local enemyFlogs = (self._group == "Konoha") and GL._AkatsukiFlogArray or GL._KonohaFlogArray
    if scan(enemyFlogs) then return true end
    return false
end

function ActionManager:stepOn()
    if self._group == "Konoha" then
        self:walk({ x = 1, y = 0 })
    else
        self:walk({ x = -1, y = 0 })
    end
end

function ActionManager:stepBack()
    if self._isControled then return false end
    local GL = self._delegate
    local mapW = GL and GL.mapWidthPx or 3072
    if self.x < 2 * 32 or self.x > mapW - 2 * 32 then return false end
    if self._group == "Konoha" then
        self:walk({ x = -1, y = 0 })
    else
        self:walk({ x = 1, y = 0 })
    end
    return true
end

function ActionManager:stepBack2()
    if self._isControled then return false end
    if self._backY == 0 then
        math.randomseed(os.time())
        local randomDirection = Util.random(10)
        local target
        if randomDirection > 5 then
            target = self.y + 96
        else
            target = self.y - 96
        end
        if target < 16 then target = 16 end
        if target > 32 * 5 then target = 32 * 5 end
        self._backY = target
    end
    local dy = 0
    if self.y < self._backY - 4 then dy = 1
    elseif self.y > self._backY + 4 then dy = -1 end
    local dx = (self._group == "Konoha") and -1 or 1
    local nx, ny = Util.normalize(dx, dy)
    self:walk({ x = nx, y = ny })
    return true
end

function ActionManager:checkRetri()
    local GL = self._delegate
    local hardCore = GL and GL._isHardCoreGame

    if self._isCanItem1 and self._coin >= 50 then
        local missing = self._maxHP - self._hp
        local gearCount = self._gearArray and #self._gearArray or 0
        local useIt = false
        if hardCore then
            if self.battleCondiction >= 0 then
                if (missing >= 3000 + self.gearRecoverValue and gearCount > 1 and not self._isHealling)
                    or (self._hp < 5000 and gearCount > 0)
                    or self._hp < 1500 then
                    useIt = true
                end
            else
                if (missing >= 3000 + self.gearRecoverValue and not self._isHealling and gearCount > 0)
                    or self._hp < 3000 then
                    useIt = true
                end
            end
        else
            if (self._group == "Konoha" and self._hp < 1500)
                or (self._group == "Akatsuki" and self._hp < 500) then
                useIt = true
            end
        end
        if useIt then
            self:setItem(AB.Item1)
        end
    end
    if self.battleCondiction >= 0 then
        if (self._group == "Konoha" and self.x >= 60 * 32)
            or (self._group == "Akatsuki" and self.x <= 36 * 32) then
            return false
        end
    end
    if self._hp < 1500 and not self._isControled then
        return true
    end
    return false
end

function ActionManager:changeSide(sp)
    self._isFlipped = (sp.x <= 0)
    self:setFlipX(self._isFlipped)
    if self._monsterArray then
        for _, mon in ipairs(self._monsterArray) do
            if mon._character == "ItachiSusano" or mon._character == "SasukeSusano"
                or mon._character == "Parents" then
                mon._isFlipped = self._isFlipped
                mon:setFlipX(self._isFlipped)
            end
        end
    end
end

ActionManager.EVENT_HANDLERS = {
    setSound = function(u, v) u:setSound(v) end,
    setDSound = function(u, v) u:setDSound(v) end,
    setMove = function(u, v) u:setMove(v) end,
    setCharge = function(u, v) u:setCharge(v) end,
    setChargeB = function(u, v) u:setChargeB(v) end,
    setJump = function(u, v) u:setJump(v) end,
    stopJump = function(u, v) u:stopJump(v) end,
    setAttackBox = function(u, v) u:setAttackBox(v) end,
    setSkillEffect = function(u, v) u:setSkillEffect(v) end,
    setMon = function(u, v) u:setMon(v) end,

    setMonGo = function(u, v) u:setMonGo(v) end,
    setMonAttack = function(u, v) u:setMonAttack(v) end,
    setClone = function(u, v) u:setClone(v) end,
    setBullet = function(u, v) u:setBullet(v) end,
    setTrap = function(u, v) u:setTrap(v) end,
    setBuff = function(u, v) u:setBuff(v) end,
    setCommand = function(u, v) u:setCommand(v) end,

    setCinematic = function(u, v) u:setCinematic(v) end,
}

return ActionManager
