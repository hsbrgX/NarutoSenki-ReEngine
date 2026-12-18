-- Hero AI: setAI dispatch and the per-hero AI functions.
local Element = require "game.Element"
local Defines = require "game.Defines"
local Util = require "game.util"

local ST = Defines.actionState
local AB = Defines.abType
local GT = Defines.gearType
local W = Defines.W

local Characters = {}

local function spOf(unit, target)
    local ty = (target._originY ~= 0) and target._originY or target.y
    return { x = target.x - unit.x, y = ty - unit.y }
end

local function canAct(unit)
    local st = unit._actionState
    return st == ST.IDLE or st == ST.WALK or st == ST.ATTACK
end

local function gp(target)
    return target._gardValue or 0
end

local function walkTo(unit, sp)
    local nx, ny = Util.normalize(sp.x, sp.y)
    unit:walk({ x = nx, y = ny })
end

local function skillReady(unit, idx, target)
    if not unit._isCanSkill1 and idx == 1 then return false end
    if idx == 1 and not unit._isCanSkill1 then return false end
    if idx == 2 and not unit._isCanSkill2 then return false end
    if idx == 3 and not unit._isCanSkill3 then return false end
    if target and (gp(target) >= 5000 or target._isBati) then return false end
    return true
end

local function ougisReady(unit, idx, target)
    if idx == 1 and not unit._isCanOugis1 then return false end
    if idx == 2 then
        if not unit._isCanOugis2 then return false end
        local GL = unit._delegate
        if not (GL and GL._isOugis2Game) then return false end
    end

    if unit._isControled then return false end
    if target and (gp(target) >= 5000 or target._isBati) then return false end
    return true
end

local function step(unit, target, sp, s)
    if s.cond and not s.cond(unit, target) then return false end
    if s.walk then
        local needWalk
        if s.walkYOnly then
            needWalk = math.abs(sp.y) > s.walk[2]
        else
            needWalk = math.abs(sp.x) > s.walk[1] or math.abs(sp.y) > s.walk[2]
        end
        if needWalk then
            if s.gear then unit:useGear(s.gear) end
            walkTo(unit, sp)
            return true
        end
    end
    if s.gear then unit:useGear(s.gear) end
    if not s.noSide then unit:changeSide(sp) end
    unit:attack(s.ab)
    return true
end

local function chain(unit, target, sp, steps)
    for _, s in ipairs(steps) do
        if step(unit, target, sp, s) then return true end
    end
    return false
end

local SK = function(idx)
    return function(u, t) return skillReady(u, idx, t) end
end
local OG = function(idx)
    return function(u, t) return ougisReady(u, idx, t) end
end

local function heroAI(unit, cfg)
    local GL = unit._delegate
    unit._mainTarget = nil
    local target = unit:findEnemy2("Hero")

    if cfg.gear06 and unit._isCanGear06 then
        local st = unit._actionState
        if (st == ST.FLOAT or st == ST.AIRHURT or st == ST.HURT or st == ST.KOCKDOWN)
            and unit:getHpPercent() < 0.5 and not unit._isBati and not unit._isWudi then
            unit:useGear(GT.gear06)
        end
    end

    if GL and not GL.testing and unit._coin >= 500 and not unit._isControled and cfg.buy then
        local count = unit._gearArray and #unit._gearArray or 0
        if count < 3 then
            unit:setGear(cfg.buy[count + 1])
        end
    end

    if cfg.preCombat and cfg.preCombat(unit) then return end

    local retri = unit:checkRetri()
    if retri and not (GL and GL.testing) then
        if target then
            unit:stepBack2()
        else
            if cfg.retreatGear00 then unit:useGear(GT.gear00) end
            unit:stepBack()
        end
        return
    end

    if unit.isBaseDanger and unit:checkBase() and not unit._isControled then
        local needReturn
        if unit._group == "Akatsuki" then
            needReturn = unit.x < 85 * 32
        else
            needReturn = unit.x > 11 * 32
        end
        if needReturn then
            unit:stepBack2()
            return
        end
    end

    if target and canAct(unit) then
        if not cfg.combatGate or cfg.combatGate(unit) then
            local sp = spOf(unit, target)
            if unit._skillChangeBuffValue ~= 0 and cfg.buffChain then
                if chain(unit, target, sp, cfg.buffChain) then return end
            end
            if cfg.zoneOnly then
                if math.abs(sp.x) < 128 then
                    if chain(unit, target, sp, cfg.closeChain or {}) then return end
                end
            else
                if cfg.opener and chain(unit, target, sp, cfg.opener) then return end

                if unit.enemyCombatPoint - unit.friendCombatPoint > (cfg.cpThreshold or 3000)
                    and not unit._isHealling and not unit._isControled
                    and unit._skillChangeBuffValue == 0 then
                    if math.abs(sp.x) < 160 then
                        unit:stepBack2()
                    else
                        unit:idle()
                    end
                    return
                end
                if cfg.midChain and chain(unit, target, sp, cfg.midChain) then return end
                if math.abs(sp.x) < 128 then
                    local wf = cfg.walkFar or { 96, 32 }
                    if math.abs(sp.x) > wf[1] or math.abs(sp.y) > wf[2] then
                        walkTo(unit, sp)
                        return
                    end
                    if cfg.spaceBack and cfg.spaceBack(unit, target, sp) then return end
                    if chain(unit, target, sp, cfg.closeChain or {}) then return end
                end
            end
        end
    end

    unit._mainTarget = nil
    local target2
    if cfg.skipFlogWhenLosing and unit.battleCondiction < 0 then
        target2 = unit:findEnemy2("Tower")
    else
        target2 = unit:findEnemy2("Flog")
        if not target2 then target2 = unit:findEnemy2("Tower") end
    end
    if target2 then
        local sp = spOf(unit, target2)
        if math.abs(sp.x) > 32 or math.abs(sp.y) > 32 then
            walkTo(unit, sp)
            return
        end
        if canAct(unit) then

            if target2._className == "Tower" then
                if cfg.towerClearChain
                    and chain(unit, target2, sp, cfg.towerClearChain) then return end
            elseif target2._className ~= "Flog" and cfg.clearChain
                and chain(unit, target2, sp, cfg.clearChain) then return end
            unit:changeSide(sp)
            unit:attack(AB.NAttack)
            return
        end
        return
    end

    if unit._isHealling and unit:getHpPercent() < 1 then
        unit:idle()
    elseif GL and GL.testing then

        if cfg.endAction and cfg.endAction(unit) then return end
        if cfg.endGear then unit:useGear(cfg.endGear) end
        if target then
            local sp = spOf(unit, target)
            local wf = cfg.walkFar or { 96, 32 }
            if math.abs(sp.x) > wf[1] or math.abs(sp.y) > wf[2] then
                walkTo(unit, sp)
            elseif canAct(unit) then
                unit:idle()
            end
        elseif canAct(unit) then
            unit:idle()
        end
    else
        if cfg.endAction and cfg.endAction(unit) then return end
        if cfg.endGear then unit:useGear(cfg.endGear) end
        unit:stepOn()
    end
end

local function defaultSpaceBack(skills)
    return function(unit, target, sp)
        if math.abs(sp.x) < 32 then
            for _, idx in ipairs(skills) do
                if skillReady(unit, idx, target) then
                    unit:stepBack()
                    return true
                end
            end
        end
        return false
    end
end

local N = { ab = AB.NAttack }
local function S1(c) return { ab = AB.SKILL1, cond = c or SK(1) } end
local function S2(c) return { ab = AB.SKILL2, cond = c or SK(2) } end
local function S3(c) return { ab = AB.SKILL3, cond = c or SK(3) } end
local function O1(c) return { ab = AB.OUGIS1, cond = c or OG(1) } end
local function O2(c) return { ab = AB.OUGIS2, cond = c or OG(2) } end
local function G00(s) s.gear = GT.gear00 return s end
local function G03(s) s.gear = GT.gear03 return s end
local function WK(s, x, y) s.walk = { x, y } return s end

local HERO_CFG = {}

HERO_CFG.Naruto = {
    buy = { 3, 7, 2 },
    opener = { O2(), S2() },
    spaceBack = defaultSpaceBack({ 1, 4, 3 }),
    closeChain = { O1(), G03({ ab = AB.SKILL1, cond = function(u) return u._isCanGear03 end }),
        S3(), S1(), N },
    clearChain = { S2() },
}
HERO_CFG.SageNaruto = {
    buy = { 3, 7, 2 },
    opener = { O2(), S2(), S3() },
    spaceBack = defaultSpaceBack({ 1 }),
    closeChain = { O1(), G03({ ab = AB.SKILL1, cond = function(u) return u._isCanGear03 end }),
        S1(), N },
    clearChain = { S2() },
}
HERO_CFG.RikudoNaruto = {
    buy = { 3, 7, 2 },
    retreatGear00 = true,
    opener = { O2(), S2(), S3(), S1() },
    closeChain = { O1(), N },
    clearChain = { S2() },
}
HERO_CFG.Sakura = {
    buy = { 0, 4, 8 },
    combatGate = function(u) return u.battleCondiction >= 0 or u._isCanOugis1 or u._isCanOugis2 end,
    retreatGear00 = true,
    endGear = GT.gear00,
    skipFlogWhenLosing = true,
    opener = {
        G00(WK(O2(), 48, 16)), G00(WK(O1(), 48, 16)),
    },
    closeChain = {
        { ab = AB.SKILL1, noSide = true, cond = function(u, t)
            return u._isCanSkill1 and u:getHpPercent() < 0.9 end },
        S2(),
        { ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u:getHpPercent() > 0.5 end },
        N,
    },
    clearChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return u._isCanSkill1 and u:getHpPercent() < 0.9 end },
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 2, t) end },
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Tower" and skillReady(u, 3, t) end },
    },
}
HERO_CFG.Asuma = {
    buy = { 6, 5, 2 }, gear06 = true,

    midChain = {
        { ab = AB.OUGIS2, cond = function(u, t)
            local sp = spOf(u, t)
            return ougisReady(u, 2, t) and not t._isBati
                and t._actionState ~= ST.KOCKDOWN and not t._isSticking
                and math.abs(sp.x) > 32 and not u._isCanSkill2 end },
    },
    closeChain = {
        S1(), N,
    },
    opener = {
        WK(O1(), 96, 32), WK(S3(), 96, 32), WK(S2(), 96, 32),
    },
    clearChain = { S2(), S1() },
}
HERO_CFG.Kakashi = {
    buy = { 6, 5, 2 }, gear06 = true,
    opener = { S3(), S2() },
    walkFar = { 64, 32 },
    closeChain = {
        { ab = AB.OUGIS2, cond = function(u, t)
            return ougisReady(u, 2, t) and not t._isBati
                and t._actionState ~= ST.KOCKDOWN and not t._isSticking end },
        O1(), S1(), N,
    },
    clearChain = { S3(), S1() },
}
HERO_CFG.Konan = {
    buy = { 3, 5, 2 },
    opener = {
        S1(), WK(O2(), 48, 16),
        { ab = AB.SKILL3, cond = function(u, t)
            return not u._isVisable and skillReady(u, 3, t) end },
        { ab = AB.SKILL2, cond = function(u, t)
            return not u._isVisable and skillReady(u, 2, t) end },
    },
    closeChain = { O1(), S2(), G03({ ab = AB.NAttack, cond = function(u) return u._isCanGear03 end }), N },
    clearChain = { G03({ ab = AB.SKILL1, cond = function(u) return u._isCanGear03 end }), O1(), S2() },
}
HERO_CFG.Deidara = {
    buy = { 0, 1, 5 },
    combatGate = function(u) return u.battleCondiction >= 0 or u._isCanSkill3 or u._isCanOugis1 or u._isBati end,
    retreatGear00 = true,
    endGear = GT.gear00,
    buffChain = { S1(), N },
    opener = {
        G00(WK(O2(), 48, 16)), O1(), G00(WK(S3(), 64, 16)), S2(),
    },
    closeChain = { S1(), N },
    clearChain = { O2(), S1(), S2() },

    towerClearChain = {
        { ab = AB.OUGIS2, cond = function(u, t)
            return ougisReady(u, 2, t) and u.isBaseDanger end },
    },
}
HERO_CFG.Ino = {
    buy = { 6, 5, 1 }, gear06 = true,
    opener = { WK(O2(), 96, 16), WK(S2(), 96, 16), WK(S3(), 96, 16) },
    closeChain = { O1(), S1(), N },
    clearChain = { S1() },
}
HERO_CFG.Sai = {
    buy = { 6, 5, 1 }, gear06 = true,
    buffChain = { S1(), N },
    opener = { WK(O2(), 48, 16), WK(S3(), 64, 16), S2(), O1() },
    closeChain = { S1(), N },
    clearChain = { S1(), S2() },
}
HERO_CFG.Tenten = {
    buy = { 0, 5, 2 },
    retreatGear00 = true,
    endGear = GT.gear00,
    opener = {
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and u._skillChangeBuffValue == 0 end },
        G00(WK(O2(), 48, 16)), G00(WK(O1(), 48, 16)),
    },
    walkFar = { 96, 16 },
    closeChain = { S2(), S3(), N },
    clearChain = { S1(), S3(), S2() },
}
HERO_CFG.Itachi = {
    buy = { 6, 2, 5 }, gear06 = true,
    opener = { WK(O2(), 48, 32), WK(O1(), 48, 32) },
    walkFar = { 196, 64 },
    closeChain = { S3(), S2(), S1(), N },
    clearChain = { S3(), S2(), S1() },
}
HERO_CFG.Jiraiya = {
    buy = { 6, 1, 2 }, gear06 = true,
    opener = { O2(), S2() },
    closeChain = { O1(), S3(), S1(), N },
    clearChain = {
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 3, t) end },
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 1, t) end },
    },
}
HERO_CFG.SageJiraiya = {
    buy = { 6, 1, 2 }, gear06 = true,
    opener = { S2() },
    closeChain = { O2(), O1(), S3(), S1(), N },
    clearChain = HERO_CFG.Jiraiya.clearChain,
}
HERO_CFG.Suigetsu = {
    buy = { 0, 5, 1 },
    retreatGear00 = true,
    opener = { G00(O2()), G00(O1()) },
    closeChain = {
        { ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u._skillChangeBuffValue == 0 end },
        S2(), S1(), N,
    },
    clearChain = { S1(), S2() },
}
HERO_CFG.Tsunade = {
    buy = { 3, 2, 4 },
    opener = { O2(), S3() },
    closeChain = { G03(O1()), S2(), S1(), N },
    clearChain = {
        G03({ ab = AB.SKILL1, cond = function(u) return u._isCanGear03 end }),
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 1, t) end },
    },
}
HERO_CFG.Sasuke = {
    buy = { 6, 1, 2 }, gear06 = true,
    opener = { O2(), { ab = AB.SKILL3, cond = function(u, t)
        return skillReady(u, 3, t) and not u._isTaunt end } },
    closeChain = { O1(), S2(), S1(), N },
    clearChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 1, t) end },
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 2, t) end },
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 3, t) end },
    },
}
HERO_CFG.ImmortalSasuke = {
    buy = { 6, 1, 2 }, gear06 = true,
    opener = { O1(), O2(), { ab = AB.SKILL3, cond = function(u, t)
        return skillReady(u, 3, t) and not u._isTaunt end } },
    closeChain = { S2(), S1(), N },
    clearChain = HERO_CFG.Sasuke.clearChain,
}
HERO_CFG.Shikamaru = {
    buy = { 0, 7, 8 },
    retreatGear00 = true,
    endGear = GT.gear00,
    opener = { O2(), S2(), G00(O1()) },
    closeChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return u._level >= 2 and skillReady(u, 1, t) end },
        G00({ ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and not t._isBati and not t._isSticking end }),
        N,
    },
    clearChain = {
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 2, t) end },
    },
}
HERO_CFG.Gaara = {
    buy = { 6, 2, 5 }, gear06 = true,

    walkFar = { 32, 32 },
    opener = { O2(), O1(), S3(), S2() },
    closeChain = { S1(), N },
    clearChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 1, t) end },
    },
}
HERO_CFG.Tobirama = {
    buy = { 6, 1, 7 }, gear06 = true,
    opener = { O2(),
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and not t._isBati end },
        WK(S2(), 64, 16) },
    closeChain = { O1(), S3(), N },
    clearChain = {
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 3, t) end },
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 2, t) end },
    },
}
HERO_CFG.Choji = {
    buy = { 6, 1, 4 }, gear06 = true,
    opener = { S1(), WK(S3(), 96, 32) },
    closeChain = {
        O1(),
        { ab = AB.SKILL2, cond = function(u, t)
            return skillReady(u, 2, t) and u._skillUPBuffValue ~= 0 end },
        O2(), N,
    },
    clearChain = { S2(), O1(), O2() },
}
HERO_CFG.Karin = {
    buy = { 6, 1, 7 }, gear06 = true,
    opener = {
        O2(),
        { ab = AB.OUGIS1, cond = function(u, t)
            return ougisReady(u, 1, t) and u:getHpPercent() < 0.9
                and u._buffStartTime == 0 and not u._isHealling end },
        S3(),
    },
    closeChain = { S2(), S1(), N },
    clearChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 1, t) end },
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 2, t) end },
    },
}
HERO_CFG.Lee = {
    buy = { 6, 7, 2 }, gear06 = true,
    zoneOnly = true,
    closeChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and u.bamen < 5 end },
        O1(), S2(), N,
    },
    clearChain = {
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 2, t) end },
    },
}
HERO_CFG.RockLee = {
    buy = { 6, 7, 2 }, gear06 = true,

    opener = {
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and u.bamen < 5 end },
        { ab = AB.OUGIS2, cond = function(u, t)
            return ougisReady(u, 2, t) and u.bamen >= 3 end },
    },
    walkFar = { 46, 32 },
    closeChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and u.bamen < 5 end },
        O1(), S2(),
        { ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u.bamen >= 3 end },
        N,
    },
    clearChain = {
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 2, t) end },
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Flog" and u.bamen >= 3 and u.isBaseDanger
                and skillReady(u, 3, t) end },
    },
}
HERO_CFG.Jugo = {
    buy = { 6, 1, 2 }, gear06 = true,
    opener = {
        { ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u._skillChangeBuffValue == 0 end },
    },
    closeChain = {
        { ab = AB.OUGIS2, cond = function(u, t)
            return ougisReady(u, 2, t) and u._skillChangeBuffValue == 0 end },
        { ab = AB.OUGIS1, cond = function(u, t)
            return ougisReady(u, 1, t) and u._skillChangeBuffValue == 0 end },
        { ab = AB.SKILL2, cond = function(u, t)
            return skillReady(u, 2, t) and u._skillChangeBuffValue == 0 end },
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and u._skillChangeBuffValue == 0 end },
        N,
    },
    clearChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and u._skillChangeBuffValue == 0
                and skillReady(u, 1, t) end },
    },
}
HERO_CFG.Kisame = {
    buy = { 0, 1, 5 },
    retreatGear00 = true,
    endGear = GT.gear00,
    opener = {
        G00(WK({ ab = AB.OUGIS2, cond = function(u, t)
            return ougisReady(u, 2, t) and not t._isSticking
                and u._skillChangeBuffValue == 0 end }, 48, 16)),
        G00(WK(O1(), 48, 16)),
    },
    closeChain = {
        { ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u._skillChangeBuffValue == 0 end },
        WK(S2(), 96, 32),
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and u._skillChangeBuffValue == 0 end },
        N,
    },
    clearChain = {
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 2, t) end },
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 1, t) end },
    },
}
HERO_CFG.Tobi = {
    buy = { 3, 2, 5 },
    opener = {
        { ab = AB.OUGIS2, cond = function(u, t)
            return ougisReady(u, 2, t) and u._skillChangeBuffValue == 0 end },
        { ab = AB.OUGIS1, cond = function(u, t)
            return ougisReady(u, 1, t) and u._skillChangeBuffValue == 0 end },
        { ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u._skillChangeBuffValue == 0 end },
    },
    closeChain = {
        { ab = AB.SKILL2, cond = function(u, t)
            return skillReady(u, 2, t) and (t:getHpPercent() < 0.5 or u._skillChangeBuffValue == 0) end },
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and (t:getHpPercent() < 0.5 or u._skillChangeBuffValue == 0) end },
        N,
    },
    spaceBack = function(unit, target, sp)
        if math.abs(sp.x) < 32 and unit._isCanSkill2 and target:getHpPercent() < 0.5 then
            unit:stepBack()
            return true
        end
        return false
    end,
    clearChain = {
        G03({ ab = AB.SKILL1, cond = function(u) return u._isCanGear03 end }),
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 2, t) end },
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 1, t) end },
    },
}
HERO_CFG.Shino = {
    buy = { 0, 1, 2 },
    retreatGear00 = true,
    endGear = GT.gear00,
    buffChain = { S1(), N },
    opener = { G00(O2()), G00(O1()), S2(), G00(S3()) },
    closeChain = { S1(), N },
    clearChain = {
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 3, t) end },
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 2, t) end },
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 1, t) end },
    },
}
HERO_CFG.Hiruzen = {
    buy = { 0, 2, 8 },
    retreatGear00 = true,
    endGear = GT.gear00,
    opener = { G00(O2()), G00(O1()),
        { ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u._skillChangeBuffValue == 0 end } },
    closeChain = { S1(), S2(), N },
    clearChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 1, t) end },
        S2(),
    },
}
HERO_CFG.Hinata = {
    buy = { 0, 1, 2 },
    retreatGear00 = true,
    endGear = GT.gear00,
    opener = { G00(O2()), G00(O1()), S1() },
    closeChain = {
        G00({ ab = AB.SKILL2, cond = function(u, t)
            return skillReady(u, 2, t) and u._skillUPBuffValue ~= 0 end }),
        G00({ ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u._skillUPBuffValue ~= 0 end }),
        N,
    },
    clearChain = {
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 2, t)
                and u._skillUPBuffValue ~= 0 end },
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 3, t)
                and u._skillUPBuffValue ~= 0 end },
    },
}
HERO_CFG.Neji = {
    buy = { 0, 1, 7 },
    retreatGear00 = true,
    endGear = GT.gear00,

    combatGate = function(u)
        local t = u._mainTarget or u:findEnemy2("Hero")
        if not t then return false end
        local sp = spOf(u, t)
        return math.abs(sp.x) < 128 or u._isCanGear00
    end,
    opener = { G00(O2()), G00(O1()) },
    closeChain = {
        S1(),
        { ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u._isBati end },
        S2(), N,
    },
    clearChain = {
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 2, t) end },
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and skillReady(u, 3, t) end },
    },
}
HERO_CFG.Kiba = {
    buy = { 0, 4, 8 },
    combatGate = function(u) return u.battleCondiction >= 0 or u._isCanOugis1 or u._isCanOugis2 end,
    retreatGear00 = true,
    opener = {
        O2(), O1(),
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and u._isBati end },
    },
    closeChain = {
        { ab = AB.SKILL3, cond = function(u, t)
            return skillReady(u, 3, t) and u._powerUPBuffValue == 0 and not u._isBati
                and u:getHpPercent() > 0.5 end },
        N,
    },
    clearChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and u._isBati end },
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Tower" and skillReady(u, 3, t)
                and u._powerUPBuffValue == 0 and not u._isBati end },
    },
}
HERO_CFG.Hidan = {
    buy = { 6, 1, 7 }, gear06 = true,
    cpThreshold = 3000,
    preCombat = function(u)

        local circle
        for _, m in ipairs(u._monsterArray or {}) do
            if m._character == "CircleMark" and m._actionState ~= ST.DEAD then
                circle = m break
            end
        end
        if not circle then
            if u._isBati then u:idle() return true end
            return false
        end
        local sp = spOf(u, circle)
        if math.abs(sp.x) > 8 or math.abs(sp.y) > 8 then
            walkTo(u, sp)
            return true
        end
        if not u._isBati then return false end
        local GL = u._delegate
        if GL then
            for _, e in ipairs(GL._CharacterArray or {}) do
                if e._group ~= u._group and e._actionState ~= ST.DEAD
                    and (e._role == "Player" or e._role == "Com")
                    and (e._hp or 0) < 2000 then
                    u:attack(AB.NAttack)
                    return true
                end
            end
        end
        u:idle()
        return true
    end,
    opener = {
        { ab = AB.SKILL1, cond = function(u, t)

            local GL = u._delegate
            return skillReady(u, 1, t) and not HERO_CFG.Hidan._found(u)
                and u._isCanOugis2 and (u._ckr2 or 0) >= 25000
                and GL and GL._isOugis2Game
                and not u._isControled and not u._isBati end },
        O2(), S2(),
    },
    closeChain = {
        { ab = AB.OUGIS1, cond = function(u, t)
            return ougisReady(u, 1, t) and not u._isBati end },
        { ab = AB.SKILL3, cond = function(u, t)
            return u._isCanSkill3 and not u._isBati end },
        N,
    },
    clearChain = {
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and not u._isBati
                and u._isCanSkill3 end },
        { ab = AB.SKILL2, cond = function(u, t)
            return t._className == "Flog" and u.isBaseDanger and not u._isBati
                and skillReady(u, 2, t) end },
    },
    _found = function(u)
        if u._monsterArray then
            for _, mon in ipairs(u._monsterArray) do
                if mon._actionState ~= ST.DEAD then return true end
            end
        end
        return false
    end,
}

HERO_CFG.Minato = {
    buy = { 6, 5, 2 }, gear06 = true,
    preCombat = function(u)

        u._isMark = false
        local markBehind = nil
        if u._monsterArray then
            for _, mon in ipairs(u._monsterArray) do
                if mon._character == "HiraishinMark" and mon._actionState ~= ST.DEAD then
                    u._isMark = true
                    if (u._group == "Konoha" and mon.x < u.x)
                        or (u._group == "Akatsuki" and mon.x > u.x) then
                        markBehind = mon
                    end
                end
            end
        end

        if u:getHpPercent() < 0.3 and u._isCanSkill1 and markBehind then
            u:attack(AB.SKILL1)
            return true
        end
        return false
    end,
    opener = {
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and not u._isMark end },
        WK(O2(), 64, 16), WK(O1(), 64, 16),
        { ab = AB.SKILL2, walk = { 0, 16 }, walkYOnly = true, cond = SK(2) },
    },
    midChain = { S3() },

    closeChain = { S2(), N },
    clearChain = {
        { ab = AB.SKILL3, cond = function(u, t)
            return t._className == "Flog" and skillReady(u, 3, t) end },
    },
    endAction = function(u)
        if u._isCanSkill1 then
            u:attack(AB.SKILL1)
            return true
        end
        return false
    end,
}
HERO_CFG.Kakuzu = {
    buy = { 3, 8, 4 }, cpThreshold = 5000,
    preCombat = function(u)

        local have = 0
        if u._monsterArray then
            for _, mon in ipairs(u._monsterArray) do
                if mon._character == "MaskRaidon" or mon._character == "MaskFudon"
                    or mon._character == "MaskKadon" then
                    have = have + 1
                end
            end
        end
        u._isSummonAble = (u.hearts > 0 and have < 3)

        if canAct(u) and u:getHpPercent() > 0.3 and not u._isControled and u._isCanSkill1 then
            local GL = u._delegate
            local best, bestD = nil, nil
            for _, hero in ipairs(GL and GL._CharacterArray or {}) do
                if (hero._role == "Player" or hero._role == "Com")
                    and hero._actionState == ST.DEAD
                    and math.abs(hero.x - u.x) < W / 2 then
                    local d = math.abs(hero.x - u.x)
                    if not bestD or d < bestD then best, bestD = hero, d end
                end
            end
            if best then
                local sp = spOf(u, best)
                if math.abs(sp.x) > 32 or math.abs(sp.y) > 32 then
                    walkTo(u, sp)
                else
                    u:changeSide(sp)
                    u:attack(AB.SKILL1)
                end
                return true
            end
        end
        return false
    end,
    opener = {
        S3(),
        { ab = AB.OUGIS1, cond = function(u, t)
            return ougisReady(u, 1, t) and u._isSummonAble end },
        G03(WK(S2(), 96, 32)),
    },
    closeChain = { N },
    clearChain = {
        { ab = AB.OUGIS1, cond = function(u, t)
            return ougisReady(u, 1, t) and not u._isSummonAble end },
    },
}
HERO_CFG.Kankuro = {
    buy = { 6, 4, 8 }, gear06 = true, cpThreshold = 5000,
    preCombat = function(u)
        u._found1, u._found2, u._found3 = false, false, false
        if u._monsterArray then
            for _, mon in ipairs(u._monsterArray) do
                if mon._actionState ~= ST.DEAD then
                    if mon._character == "Karasu" then u._found1 = true end
                    if mon._character == "Sanshouuo" then u._found2 = true end
                    if mon._character == "Saso" then u._found3 = true end
                end
            end
        end
        return false
    end,
    opener = {
        S3(),
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and not u._found1 end },
        { ab = AB.OUGIS1, cond = function(u, t)
            return ougisReady(u, 1, t) and not u._found2 end },
        { ab = AB.OUGIS2, cond = function(u, t)
            return ougisReady(u, 2, t) and not u._found3 end },
    },
    closeChain = { N },
    clearChain = {
        { ab = AB.OUGIS1, cond = function(u, t)
            return ougisReady(u, 1, t) and not u._found2 end },
        { ab = AB.OUGIS2, cond = function(u, t)
            return ougisReady(u, 2, t) and not u._found3 end },
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and not u._found1 end },
    },
}
HERO_CFG.Chiyo = {
    buy = { 6, 7, 4 }, gear06 = true, cpThreshold = 5000,
    preCombat = function(u)
        u._found1 = false
        if u._monsterArray then
            for _, mon in ipairs(u._monsterArray) do
                if mon._character == "Parents" and mon._actionState ~= ST.DEAD then
                    u._found1 = true
                end
            end
        end
        return false
    end,
    opener = {
        WK({ ab = AB.OUGIS1, cond = function(u, t)
            return ougisReady(u, 1, t) and u._buffStartTime == 0 end }, 48, 16),
    },
    closeChain = {
        O2(),
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and not u._found1 and not u._isControled end },
        N,
    },
    clearChain = {
        { ab = AB.SKILL1, cond = function(u, t)
            return skillReady(u, 1, t) and not u._found1 end },
    },
}

local function findEnemyMR(unit, enemyType, searchRange)

    local GL = unit._delegate
    if not GL then return nil end
    local center = unit._master or unit
    local list
    if enemyType == "Hero" then
        list = GL._CharacterArray
    elseif enemyType == "Flog" then
        list = (unit._group == "Konoha") and GL._AkatsukiFlogArray or GL._KonohaFlogArray
    elseif enemyType == "Tower" then
        list = GL._TowerArray
    else
        return nil
    end
    local range = searchRange or (W / 2 - 32)
    local best, bestDist = nil, nil
    for _, target in ipairs(list or {}) do
        if target._group ~= unit._group and target._actionState ~= ST.DEAD
            and target._isVisable and not target._isWudi and target._role ~= "Kuilei"
            and not ((unit._actionState == ST.OATTACK or unit._actionState == ST.O2ATTACK
                or (unit._master and (unit._master._actionState == ST.OATTACK
                    or unit._master._actionState == ST.O2ATTACK)))
                and (target._role == "Clone" or target._role == "Summon"
                    or target._className == "Monster"))
            and math.abs(target.x - center.x) < range then
            if target._isTaunt then
                unit._mainTarget = target
                return target
            end
            local d = Util.dist(center.x, center.y, target.x, target.y)
            if not bestDist or d < bestDist then
                best, bestDist = target, d
            end
        end
    end
    unit._mainTarget = best
    return best
end

local function searchChain(unit, types, masterRange)
    for _, t in ipairs(types) do
        local target
        if masterRange then
            target = findEnemyMR(unit, t)
        else
            target = unit:findEnemy(t)
        end
        if target then return target end
    end
    unit._mainTarget = nil
    return nil
end

local function followMaster(unit, threshold)
    local master = unit._master
    if not master then return false end
    local dx = master.x - unit.x
    local dy = master.y - unit.y
    if math.abs(dx) > threshold then
        local nx, ny = Util.normalize(dx, dy)
        unit:walk({ x = nx, y = ny })
        return true
    end
    return false
end

local function engage(unit, target, farX, farY, fn)
    local sp = spOf(unit, target)
    if math.abs(sp.x) > farX or math.abs(sp.y) > farY then
        walkTo(unit, sp)
        return
    end
    fn(sp)
end

local function orderMasterSkill2(unit, target)

    if not target or target._className ~= "Hero" then return end
    local master = unit._master
    if master and master._isCanSkill2 and gp(target) < 5000
        and (master._isControled or master._isAI) and canAct(master) then
        master:attack(AB.SKILL2)
    end
end

local AI = {}

function AI.DevaPath(unit)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Hero", "Flog", "Tower" })
    if not target then unit:stepOn() return end
    if target._className == "Hero" then
        local sp = spOf(unit, target)
        if math.abs(sp.x) > 256 or math.abs(sp.y) > 16 then
            walkTo(unit, sp)
            return
        end
        engage(unit, target, 32, 32, function(s)
            local hasAnimal, hasAsura = false, false
            if unit._monsterArray then
                for _, mon in ipairs(unit._monsterArray) do
                    if mon._character == "AnimalPath" then hasAnimal = true end
                    if mon._character == "AsuraPath" then hasAsura = true end
                end
            end
            unit:changeSide(s)
            if not hasAnimal and unit._isCanSkill1 then
                unit:attack(AB.SKILL1)
                unit:scheduleOnce("enableSkill1", unit._sattackcoldDown[1], function(u) u:enableSkill1() end)
            elseif not hasAsura and unit._isCanSkill2 then
                unit:attack(AB.SKILL2)
                unit:scheduleOnce("enableSkill2", unit._sattackcoldDown[2], function(u) u:enableSkill2() end)
            else
                unit:attack(AB.NAttack)
            end
        end)
    else
        engage(unit, target, 32, 32, function(s)
            unit:changeSide(s)
            unit:attack(AB.NAttack)
        end)
    end
end

function AI.AsuraPath(unit)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Hero", "Flog", "Tower" })
    if not target then unit:stepOn() return end
    if target._className == "Hero" then
        local sp = spOf(unit, target)
        if math.abs(sp.x) > 256 or math.abs(sp.y) > 32 then
            walkTo(unit, sp)
            return
        end
        if not unit._isCanSkill1 and (math.abs(sp.x) > 32 or math.abs(sp.y) > 32) then
            walkTo(unit, sp)
            return
        end
        if unit._isCanSkill1 and math.abs(sp.x) < 64
            and unit.x > 64 and unit.x < 95 * 32 - 64 then
            unit:stepBack()
            return
        end
        unit:changeSide(sp)
        if unit._isCanSkill1 then
            unit:attack(AB.SKILL1)
        else
            unit:attack(AB.NAttack)
        end
    else
        engage(unit, target, 32, 32, function(s)
            unit:changeSide(s)
            unit:attack(AB.NAttack)
        end)
    end
end

function AI.AnimalPath(unit)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Flog", "Tower", "Hero" })
    if not target then unit:stepOn() return end
    if target._className == "Hero" then
        local sp = spOf(unit, target)
        if math.abs(sp.x) > 256 or math.abs(sp.y) > 32 then
            walkTo(unit, sp)
            return
        end
        engage(unit, target, 32, 32, function(s)
            unit:changeSide(s)
            if unit._isCanSkill1 then
                unit:attack(AB.SKILL1)
                unit:scheduleOnce("enableSkill1", 10.0, function(u) u:enableSkill1() end)
            else
                unit:attack(AB.NAttack)
            end
        end)
    else
        engage(unit, target, 32, 32, function(s)
            unit:changeSide(s)
            if target._className ~= "Tower" and unit._isCanSkill1 then
                unit:attack(AB.SKILL1)
                unit:scheduleOnce("enableSkill1", unit._sattackcoldDown[1], function(u) u:enableSkill1() end)
            else
                unit:attack(AB.NAttack)
            end
        end)
    end
end

function AI.Akamaru(unit)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Hero", "Flog", "Tower" }, true)
    if not target then
        followMaster(unit, W / 2 - 64)
        return
    end
    engage(unit, target, 48, 32, function(s)
        orderMasterSkill2(unit, target)
        unit:changeSide(s)
        unit:attack(AB.NAttack)
    end)
end

function AI.Karasu(unit)
    local master = unit._master
    local masterOk = master and (canAct(master)
        or master._actionState == ST.SATTACK or master._actionState == ST.OATTACK
        or master._actionState == ST.O2ATTACK)
    if not canAct(unit) then return end

    local target = searchChain(unit, { "Hero", "Flog" }, true)
    if not target then
        followMaster(unit, W / 2 - 64)
        return
    end
    if not masterOk then return end

    if followMaster(unit, W / 2 - 48) then return end

    local fx, fy = 32, 32
    if target._className == "Hero" then fy = 16 end
    engage(unit, target, fx, fy, function(s)
        orderMasterSkill2(unit, target)
        unit:changeSide(s)
        unit:attack(AB.NAttack)
    end)
end

function AI.Saso(unit)
    if not canAct(unit) then return end

    if followMaster(unit, 64) then return end

    local target = searchChain(unit, { "Hero", "Flog" }, true)
    if not target then
        followMaster(unit, 64)
        return
    end
    engage(unit, target, 48, 16, function(s)
        unit:changeSide(s)
        if gp(target) < 5000 and unit._isCanSkill1 then
            unit:attack(AB.SKILL1)
            unit:scheduleOnce("enableSkill1", unit._sattackcoldDown[1], function(u) u:enableSkill1() end)
        else
            unit:attack(AB.NAttack)
        end
    end)
end

function AI.Parents(unit)

    local master = unit._master
    if not master then return end
    local buff = unit._skillChangeBuffValue or 0

    local target = findEnemyMR(unit, "Hero")
    if not target then target = findEnemyMR(unit, "Flog", 48) end
    if not target then target = findEnemyMR(unit, "Tower", 48) end
    if not target then unit._mainTarget = nil end
    local st = unit._actionState
    local actable = st == ST.IDLE or st == ST.WALK or st == ST.ATTACK

    if math.abs(master.x - unit.x) > 9 and buff == 0 and actable then
        local nx, ny = Util.normalize(master.x - unit.x, master.y - unit.y)
        unit:walk({ x = nx, y = ny })
        return
    end
    if target then

        local uy = (unit._originY ~= 0) and unit._originY or unit.y
        local sp = { x = target.x - unit.x,
            y = ((target._originY ~= 0) and target._originY or target.y) - uy }
        if target._role == "Flog" or target._role == "Tower" then

            if math.abs(sp.x) <= 48 and math.abs(sp.y) <= 32
                and actable and buff == 0 then
                unit:changeSide(sp)
                unit:attack(AB.NAttack)
            end
            return
        end

        if actable and canAct(master) then
            if master._isCanSkill3 and gp(target) < 5000
                and (master._isControled or master._isAI) and buff == 0 then
                unit:changeSide(sp)
                master:attack(AB.SKILL3)
            elseif math.abs(sp.x) > 48 or math.abs(sp.y) > 32 then

                if buff ~= 0 and st ~= ST.ATTACK then
                    walkTo(unit, sp)
                    return
                end
            else
                if master._isCanSkill2 and gp(target) < 5000
                    and (master._isControled or master._isAI) and buff == 0 then
                    unit:changeSide(sp)
                    master:attack(AB.SKILL2)
                else
                    unit:changeSide(sp)
                    unit:attack(AB.NAttack)
                end
            end
        end
        return
    end

    if math.abs(master.x - unit.x) > 9
        and (st == ST.IDLE or st == ST.WALK) then
        local nx, ny = Util.normalize(master.x - unit.x, master.y - unit.y)
        unit:walk({ x = nx, y = ny })
        return
    end
    if st == ST.WALK then unit:idle() end
end

function AI.Sanshouuo(unit)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Hero", "Flog", "Tower" }, true)
    if not target then
        followMaster(unit, W / 2 - 64)
        return
    end

    if followMaster(unit, W / 2 - 64) then return end
    local sp = spOf(unit, target)
    if math.abs(sp.x) > 96 or math.abs(sp.y) > 32 then
        walkTo(unit, sp)
        return
    end
    if not unit._isCanSkill1 and (math.abs(sp.x) > 32 or math.abs(sp.y) > 32) then
        walkTo(unit, sp)
        return
    end
    unit:changeSide(sp)
    if gp(target) < 5000 and unit._isCanSkill1 then
        unit:attack(AB.SKILL1)
        unit:scheduleOnce("enableSkill1", unit._sattackcoldDown[1], function(u) u:enableSkill1() end)
    else
        unit:attack(AB.NAttack)
    end
end

function AI.NarutoClone(unit)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Flog", "Hero", "Tower" })
    if not target then unit:stepOn() return end
    engage(unit, target, 32, 32, function(s)
        unit:changeSide(s)
        unit:attack(AB.NAttack)
    end)
end

function AI.Kurama(unit)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Hero", "Flog", "Tower" })
    if not target then unit:stepOn() return end
    engage(unit, target, 156, 48, function(s)
        unit:changeSide(s)
        unit:attack(AB.NAttack)
    end)
end

local function sageCloneAI(unit, withStepBack)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Hero", "Flog", "Tower" })
    if not target then unit:stepOn() return end
    if target._className == "Hero" then
        local sp = spOf(unit, target)
        if math.abs(sp.x) > 128 or math.abs(sp.y) > 16 then
            walkTo(unit, sp)
            return
        end
        if not unit._isCanSkill1 and (math.abs(sp.x) > 48 or math.abs(sp.y) > 8) then
            walkTo(unit, sp)
            return
        end
        if withStepBack and unit._isCanSkill1 and math.abs(sp.x) < 32 then
            unit:stepBack()
            return
        end
        unit:changeSide(sp)
        if gp(target) < 5000 and unit._isCanSkill1 then
            unit:attack(AB.SKILL1)
        else
            unit:attack(AB.NAttack)
        end
    else
        engage(unit, target, 32, 32, function(s)
            unit:changeSide(s)
            unit:attack(AB.NAttack)
        end)
    end
end

function AI.Mask(unit)
    if not canAct(unit) then return end

    local target
    if unit._character == "MaskRaidon" then
        target = searchChain(unit, { "Flog", "Hero", "Tower" })
    else
        target = searchChain(unit, { "Hero", "Flog", "Tower" })
    end
    if not target then unit:stepOn() return end

    if target._className == "Tower" then
        engage(unit, target, 32, 32, function(s)
            unit:changeSide(s)
            unit:attack(AB.NAttack)
        end)
        return
    end
    local sp = spOf(unit, target)
    if math.abs(sp.x) > 96 or math.abs(sp.y) > 16 then
        walkTo(unit, sp)
        return
    end
    if not unit._isCanSkill1 and (math.abs(sp.x) > 48 or math.abs(sp.y) > 16) then
        walkTo(unit, sp)
        return
    end
    unit:changeSide(sp)
    if gp(target) < 5000 and unit._isCanSkill1 then
        unit:attack(AB.SKILL1)
    else
        unit:attack(AB.NAttack)
    end
end

function AI.Slug(unit)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Flog", "Tower" })
    if not target then unit:stepOn() return end
    engage(unit, target, 32, 32, function(s)
        unit:changeSide(s)
        if unit._isCanSkill1 then
            unit:attack(AB.SKILL1)
            unit:scheduleOnce("enableSkill1", unit._sattackcoldDown[1], function(u) u:enableSkill1() end)
        elseif unit._isCanSkill2 then
            unit:attack(AB.SKILL2)
            unit:scheduleOnce("enableSkill2", unit._sattackcoldDown[2], function(u) u:enableSkill2() end)
        else
            unit:attack(AB.NAttack)
        end
    end)
end

function AI.Centipede(unit)
    if not canAct(unit) then return end
    local target = searchChain(unit, { "Flog", "Tower" })
    if not target then unit:stepOn() return end
    engage(unit, target, 32, 32, function(s)
        unit:changeSide(s)
        unit:attack(AB.NAttack)
    end)
end

function AI.DogWall(unit)
    unit:attack(AB.NAttack)
end

function AI.Guardian(unit)
    if not canAct(unit) then return end
    local GL = unit._delegate
    unit._mainTarget = nil
    local found = unit:findTargetEnemy("Hero", true)
    if not unit._mainTarget then unit:findTargetEnemy("Flog", true) end
    if not unit._mainTarget then unit:findTargetEnemy("Flog", false) end
    if not unit._mainTarget then unit:findTargetEnemy("Hero", false) end
    local target = unit._mainTarget
    if not target then

        local dx = unit._spawnPoint.x - unit.x
        local dy = unit._spawnPoint.y - unit.y
        if math.abs(dx) > 32 or math.abs(dy) > 32 then
            local nx, ny = Util.normalize(dx, dy)
            unit:walk({ x = nx, y = ny })
        else
            unit:idle()
        end
        return
    end
    local sp = spOf(unit, target)
    if math.abs(sp.x) > 128 or math.abs(sp.y) > 16 then
        walkTo(unit, sp)
        return
    end
    if math.abs(sp.x) > 32 or math.abs(sp.y) > 32 then
        walkTo(unit, sp)
        return
    end

    local centerHP = 1
    if GL then
        for _, tower in ipairs(GL._TowerArray or {}) do
            if tower._character == "Center" and tower._group == unit._group then
                centerHP = tower:getHpPercent()
            end
        end
    end
    unit:changeSide(sp)
    if (unit:getHpPercent() < 0.5 or centerHP < 0.5)
        and unit._skillChangeBuffValue == 0 and unit._isCanSkill1 then
        unit:attack(AB.SKILL1)
        unit:scheduleOnce("enableSkill1", unit._sattackcoldDown[1], function(u) u:enableSkill1() end)
    elseif unit._skillChangeBuffValue ~= 0 and unit._isCanSkill2 then
        unit:attack(AB.SKILL2)
        unit:scheduleOnce("enableSkill2", unit._sattackcoldDown[2], function(u) u:enableSkill2() end)
    else
        unit:attack(AB.NAttack)
    end
end

function AI.Pain(_unit) end
function AI.Nagato(_unit) end
function AI.Orochimaru(_unit) end

local DISPATCH = {
    Sakura = function(u) heroAI(u, HERO_CFG.Sakura) end,
    MaskRaidon = AI.Mask, MaskFudon = AI.Mask, MaskKadon = AI.Mask,
    Slug = AI.Slug,
    Centipede = AI.Centipede,
    Nagato = AI.Nagato,
    Asuma = function(u) heroAI(u, HERO_CFG.Asuma) end,
    DevaPath = AI.DevaPath,
    AsuraPath = AI.AsuraPath,
    AnimalPath = AI.AnimalPath,
    Sai = function(u) heroAI(u, HERO_CFG.Sai) end,
    Tenten = function(u) heroAI(u, HERO_CFG.Tenten) end,
    Suigetsu = function(u) heroAI(u, HERO_CFG.Suigetsu) end,
    Konan = function(u) heroAI(u, HERO_CFG.Konan) end,
    Jiraiya = function(u) heroAI(u, HERO_CFG.Jiraiya) end,
    Shikamaru = function(u) heroAI(u, HERO_CFG.Shikamaru) end,
    Sasuke = function(u) heroAI(u, HERO_CFG.Sasuke) end,
    ImmortalSasuke = function(u) heroAI(u, HERO_CFG.ImmortalSasuke) end,
    Deidara = function(u) heroAI(u, HERO_CFG.Deidara) end,
    Minato = function(u) heroAI(u, HERO_CFG.Minato) end,
    DogWall = AI.DogWall,
    Kakashi = function(u) heroAI(u, HERO_CFG.Kakashi) end,
    Tobi = function(u) heroAI(u, HERO_CFG.Tobi) end,
    Hinata = function(u) heroAI(u, HERO_CFG.Hinata) end,
    Neji = function(u) heroAI(u, HERO_CFG.Neji) end,
    Choji = function(u) heroAI(u, HERO_CFG.Choji) end,
    Itachi = function(u) heroAI(u, HERO_CFG.Itachi) end,
    Kurama = AI.Kurama,
    Gaara = function(u) heroAI(u, HERO_CFG.Gaara) end,
    Tobirama = function(u) heroAI(u, HERO_CFG.Tobirama) end,
    Akamaru = AI.Akamaru,
    Karasu = AI.Karasu,
    Saso = AI.Saso,
    Parents = AI.Parents,
    Sanshouuo = AI.Sanshouuo,
    Kankuro = function(u) heroAI(u, HERO_CFG.Kankuro) end,
    Chiyo = function(u) heroAI(u, HERO_CFG.Chiyo) end,
    Kiba = function(u) heroAI(u, HERO_CFG.Kiba) end,
    SageJiraiya = function(u) heroAI(u, HERO_CFG.SageJiraiya) end,
    Karin = function(u) heroAI(u, HERO_CFG.Karin) end,
    Lee = function(u) heroAI(u, HERO_CFG.Lee) end,
    RockLee = function(u) heroAI(u, HERO_CFG.RockLee) end,
    Tsunade = function(u) heroAI(u, HERO_CFG.Tsunade) end,
    Jugo = function(u) heroAI(u, HERO_CFG.Jugo) end,
    Kisame = function(u) heroAI(u, HERO_CFG.Kisame) end,
    Ino = function(u) heroAI(u, HERO_CFG.Ino) end,
    Hidan = function(u) heroAI(u, HERO_CFG.Hidan) end,
    Shino = function(u) heroAI(u, HERO_CFG.Shino) end,
    Hiruzen = function(u) heroAI(u, HERO_CFG.Hiruzen) end,
    Kakuzu = function(u) heroAI(u, HERO_CFG.Kakuzu) end,
    Roshi = AI.Guardian,
    Han = AI.Guardian,
}

local CUSTOM_AI = {}

local function loadCustomAI(name)
    local cached = CUSTOM_AI[name]
    if cached ~= nil then return cached or nil end
    local ok, fn = pcall(require, "game.CustomAI." .. name)
    if ok and type(fn) == "function" then
        CUSTOM_AI[name] = fn
        return fn
    end
    CUSTOM_AI[name] = false
    return nil
end

local AI_HELPERS = {
    spOf = spOf,
    canAct = canAct,
    walkTo = walkTo,
    skillReady = skillReady,
    ougisReady = ougisReady,
    chain = chain,
    heroAI = heroAI,
    S1 = S1, S2 = S2, S3 = S3, O1 = O1, O2 = O2,
    G00 = G00, G03 = G03, WK = WK, N = N,
    AB = AB,
}

local SMART_AI = nil
local function loadSmartAI()
    if SMART_AI ~= nil then return SMART_AI or nil end
    local ok, mod = pcall(require, "game.SmartAI")
    if ok and type(mod) == "table" and type(mod.run) == "function" then
        SMART_AI = mod
    else
        SMART_AI = false
    end
    return SMART_AI or nil
end

local function smartAIActive()
    local mod = loadSmartAI()
    return mod ~= nil and mod.ENABLED ~= false
end

local SMART_ELIGIBLE = {}
for _, n in ipairs({
    "Sakura", "Asuma", "Sai", "Tenten", "Suigetsu", "Konan",
    "Jiraiya", "Shikamaru", "Sasuke", "ImmortalSasuke", "Deidara",
    "Minato", "Kakashi", "Tobi", "Hinata", "Neji", "Choji",
    "Itachi", "Gaara", "Tobirama", "Kankuro", "Chiyo", "Kiba",
    "SageJiraiya", "Karin", "Lee", "RockLee", "Tsunade", "Jugo",
    "Kisame", "Ino", "Hidan", "Shino", "Hiruzen", "Kakuzu",
}) do SMART_ELIGIBLE[n] = true end

local Hero = Element.Hero
-- AI dispatch by name (clone roles first, no default case), then SmartAI
-- or a custom AI file when one applies.
function Hero:setAI(_dt)
    local name = self._character

    if name == "Naruto" then
        if self._role == "Clone" then
            AI.NarutoClone(self)
        elseif smartAIActive() then
            loadSmartAI().run(self, AI_HELPERS)
        else
            heroAI(self, HERO_CFG.Naruto)
        end
        return
    end
    if name == "SageNaruto" then
        if self._role == "Clone" then
            sageCloneAI(self, true)
        elseif smartAIActive() then
            loadSmartAI().run(self, AI_HELPERS)
        else
            heroAI(self, HERO_CFG.SageNaruto)
        end
        return
    end
    if name == "RikudoNaruto" then
        if self._role == "Clone" then
            sageCloneAI(self, false)
        elseif smartAIActive() then
            loadSmartAI().run(self, AI_HELPERS)
        else
            heroAI(self, HERO_CFG.RikudoNaruto)
        end
        return
    end
    local fn = DISPATCH[name]
    if fn then
        if smartAIActive() and SMART_ELIGIBLE[name] then
            loadSmartAI().run(self, AI_HELPERS)
        else
            fn(self, AI_HELPERS)
        end
        return
    end

    local custom = loadCustomAI(name)
    if custom then
        custom(self, AI_HELPERS)
    elseif smartAIActive() then
        loadSmartAI().run(self, AI_HELPERS)
    else
        local def = loadCustomAI("_Default")
        if def then def(self, AI_HELPERS) end
    end
end

Characters.HERO_CFG = HERO_CFG
Characters.AI_HELPERS = AI_HELPERS
return Characters
