-- HP bar above each unit; loseHP also does all kill bookkeeping.
local Defines = require "game.Defines"
local Util = require "game.util"

local HPBar = {}
HPBar.__index = HPBar

function HPBar.create(unit, fgName)
    local self = setmetatable({}, HPBar)
    self.unit = unit
    self.node = ax.Node:create()
    local isFlog = fgName:sub(1, 4) == "flog"

    Util.loadSheet("asset/Hero/hpBar/hpBar.plist")
    if isFlog then
        Util.loadSheet("asset/Hero/hpBar/flogBar.plist")
    end
    local bottomName = isFlog and "flog_bar_buttom.png" or "hp_bottom.png"
    local bottom = Util.sprite(bottomName)
    if not bottom then
        print("[HPBar] WARNING: bottom frame " .. bottomName
            .. " unresolved (sheet assets/Element/hpBar/"
            .. (isFlog and "flogBar.plist" or "hpBar.plist") .. ")")
    end
    if bottom then
        bottom:setAnchorPoint(ax.p(0, 0))
        bottom:setPosition(0, 0)
        self.node:addChild(bottom, -1)
        local s = bottom:getContentSize()
        self.bottomW = s.width
        self.bottomSprite = bottom
        self.bottomFrameName = bottomName
    else
        self.bottomW = 0
    end
    local fg = Util.sprite(fgName)
    if not fg then
        print("[HPBar] WARNING: fg frame " .. tostring(fgName)
            .. " unresolved (sheet assets/Element/hpBar/"
            .. (isFlog and "flogBar.plist" or "hpBar.plist") .. ")")
    end
    if fg then
        fg:setAnchorPoint(ax.p(0, 0))
        if unit._className == "Tower" or isFlog then
            fg:setPosition(1, 1)
        else
            fg:setPosition(15, 1)
        end
        self.node:addChild(fg, 1)
        self.fgSprite = fg
    end
    self.y = unit._height or 0

    self:place()

    local GL = unit._delegate
    if GL and GL.testing and GL.testingStay then
        self.node:setVisible(false)
    end
    return self
end

function HPBar:place()
    self.node:setPosition(-(self.bottomW or 0) / 2, self.y or 0)
end

function HPBar:setBottomFrame(frameName)
    local f = Util.frame(frameName)
    if f and self.bottomSprite then
        self.bottomSprite:setSpriteFrame(f)
        self.bottomFrameName = frameName

        local s = self.bottomSprite:getContentSize()
        self.bottomW = s.width

        self:place()
    end
end

local function awardEXP(unit, amount)
    if not unit or unit._level >= 6 then return end
    unit._exp = unit._exp + amount
    if unit.changeHPbar then unit:changeHPbar() end

    local GL = unit._delegate
    if GL and GL.hud and GL:isHudSubject(unit) then
        GL.hud:setEXPLose()
    end
end

local function awardCoin(unit, amount)
    if not unit then return end
    local GL = unit._delegate
    if GL and GL.hud and GL:isHudSubject(unit) then
        GL.hud:setCoin(amount)
    else
        unit:addCoin(amount)
    end
end

local function killCredit(victim, lastSlayer)
    local cands = {}
    local contrib = victim._dmgContrib
    if contrib then
        for unit, rec in pairs(contrib) do
            if unit ~= victim and rec.dmg > 0 and unit._className == "Hero" then
                cands[#cands + 1] = { unit = unit, dmg = rec.dmg, seq = rec.seq }
            end
        end
    end
    local function pick(exclude)
        local best, bestDmg, bestSeq = nil, 0, -1
        for _, c in ipairs(cands) do
            if c.unit ~= exclude then
                if c.dmg > bestDmg
                    or (c.dmg == bestDmg and c.unit == lastSlayer)
                    or (c.dmg == bestDmg and best ~= lastSlayer and c.seq > bestSeq) then
                    best, bestDmg, bestSeq = c.unit, c.dmg, c.seq
                end
            end
        end
        return best
    end
    local killer = pick(nil)
    if not killer then return lastSlayer, nil end
    return killer, pick(killer)
end

-- All kill bookkeeping lives here: EXP, coins, counters, score, dead().
function HPBar:loseHP(percent)
    local unit = self.unit
    local GL = unit._delegate

    if unit._testingImmortal then
        unit._hp = unit._maxHP
        return
    end
    if percent < 0 then percent = 0 end

    if GL and GL._isHardCoreGame and not GL._isGuardian
        and unit._character == "Center" and GL.currentPlayer
        and unit._group ~= GL.currentPlayer._group and percent <= 0.8 then
        GL:initGard()
    end

    if self.fgSprite then
        self.fgSprite:stopAllActions()

        local visual = percent
        if visual > 1 then visual = 1 end
        self.fgSprite:runAction(ax.ScaleTo:create(0.2, visual, 1))
    end
    if GL and GL.hud and GL:isHudSubject(unit) then
        GL.hud:setHPLose(percent)
    end

    if percent > 0 then return end
    if unit._actionState == Defines.actionState.DEAD then return end

    local slayer = unit._slayer
    local currentSlayer = slayer
    if slayer then
        currentSlayer = slayer._secmaster or slayer._master or slayer
        if slayer._controler then currentSlayer = slayer._controler end
    end
    local hardCore = GL and GL._isHardCoreGame

    if unit._className == "Flog" then
        if currentSlayer then
            currentSlayer._flogNum = currentSlayer._flogNum + 1
            local exp = 10
            if currentSlayer._character == "Naruto" or currentSlayer._character == "SageNaruto" then
                exp = 12
            end
            awardEXP(currentSlayer, exp)
            local coin = 10
            if unit._maxHP == 10000 then coin = 30
            elseif unit._maxHP == 5000 then coin = 20 end
            awardCoin(currentSlayer, coin)
        end
    elseif unit._className == "Tower" then

        local rawKind = slayer and slayer._className
        if GL and GL.hud and currentSlayer
            and currentSlayer._className == "Hero"
            and rawKind ~= "Flog" and rawKind ~= "Monster" then
            GL.hud:setReport(currentSlayer._character, "Tower", currentSlayer)
        end
        local isCenter = unit._maxHP > 40000
        if currentSlayer then
            local exp = 500
            if currentSlayer._character == "Naruto" or currentSlayer._character == "SageNaruto" then
                exp = 625
            end
            awardEXP(currentSlayer, exp)
            local coin
            if hardCore then
                coin = isCenter and 1000 or 500
            else
                coin = 300
            end
            awardCoin(currentSlayer, coin)
        end
        if GL then
            for _, hero in ipairs(GL._CharacterArray or {}) do
                if hero ~= currentSlayer and currentSlayer and hero._group == currentSlayer._group
                    and (hero._role == "Player" or hero._role == "Com")
                    and hero._actionState ~= Defines.actionState.DEAD then
                    awardEXP(hero, 250)
                    local tcoin
                    if hardCore then
                        tcoin = isCenter and 850 or 350
                    else
                        tcoin = 150
                    end
                    awardCoin(hero, tcoin)
                end
            end
        end
    elseif unit._className == "Hero" then

        if unit._character == "Kakuzu" then
            local ST = Defines.actionState
            if unit._actionState == ST.O2ATTACK then return end
            local btn5 = GL and GL.hud and GL.hud.skill5Button
            local reviveAble = GL and GL._isOugis2Game
                and (unit._ckr2 or 0) >= 25000 and (unit.hearts or 0) > 0
                and (unit._role ~= "Player" or btn5 ~= nil)
            if reviveAble and not unit._isWudi
                and unit._actionState ~= ST.DEAD then
                unit._isSticking = false
                unit._sticker = nil
                if unit._actionState == ST.FLOAT or unit._actionState == ST.AIRHURT then
                    unit:setPosition(unit.x, unit._originY)
                    unit.node:setPosition(unit.x, unit._originY)
                    unit._originY = 0
                end
                if unit._role == "Player" then
                    btn5:unLock()
                    unit._actionState = ST.IDLE
                    if GL.setSkillFinish then GL:setSkillFinish(true) end
                    btn5:click()
                    btn5:setLock()
                elseif unit._isCanOugis2 then
                    unit._actionState = ST.IDLE
                    unit:attack(Defines.abType.OUGIS2)
                end
                unit.hearts = unit.hearts - 1
                if unit._heartEffect then
                    local f = Util.frame(string.format("Heart_Effect_%02d.png", unit.hearts))
                    if f then unit._heartEffect:setSpriteFrame(f) end
                end
                if unit.hearts < 1 and unit._role == "Player"
                    and GL.hud.skill4Button then
                    GL.hud.skill4Button:setLock()
                end
                return
            end
        end
        if currentSlayer then

            local killer, assister = killCredit(unit, currentSlayer)
            killer._killNum = killer._killNum + 1
            if assister then
                assister._assistNum = (assister._assistNum or 0) + 1
            end

            local assistName = assister and assister._character or nil
            unit._dmgContrib = nil

            if GL and GL.hud and GL:isHudSubject(killer) then
                GL.hud:refreshKillDeadLabels()
            end
            if GL and GL.hud then
                GL.hud:setReport(killer._character, unit._character, killer,
                    assistName)
            end
            if GL then
                GL.teamKills = GL.teamKills or { Konoha = 0, Akatsuki = 0 }
                GL.teamKills[killer._group] = (GL.teamKills[killer._group] or 0) + 1
                if GL.hud then GL.hud:updateTeamScore() end
                if killer._character ~= "Han" and killer._character ~= "Roshi" then
                    GL.totalKills = (GL.totalKills or 0) + 1
                end
            end
            local exp = 100
            if killer._character == "Naruto" or killer._character == "SageNaruto" then
                exp = 125
            end
            awardEXP(killer, exp)
            local coin
            if unit._character == "Han" or unit._character == "Roshi" then
                coin = 1000
            elseif hardCore then
                coin = 50 + (unit._level - 1) * 10
            else
                coin = 50
            end
            awardCoin(killer, coin)
            if GL then
                for _, hero in ipairs(GL._CharacterArray or {}) do
                    if hero ~= killer and hero._group == killer._group
                        and (hero._role == "Player" or hero._role == "Com")
                        and hero._actionState ~= Defines.actionState.DEAD then
                        awardEXP(hero, 25)
                        local tcoin
                        if unit._character == "Han" or unit._character == "Roshi" then
                            tcoin = 850
                        elseif hardCore then
                            tcoin = 50 + (unit._level - 1) * 10
                        else
                            tcoin = 25
                        end
                        awardCoin(hero, tcoin)
                    end
                end
            end
        end
    end

    local wasTower = unit._className == "Tower"
    unit:dead()
    if wasTower and GL and GL.checkTower then
        GL:checkTower()
    end
end

return HPBar
