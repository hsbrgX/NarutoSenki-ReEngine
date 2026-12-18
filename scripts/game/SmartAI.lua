-- Alternative COM hero brain; tuning lives at the top of this file.
local Defines = require "game.Defines"

local AB = Defines.abType
local ST = Defines.actionState
local GT = Defines.gearType

local SmartAI = {}

SmartAI.ENABLED = true

SmartAI.TUNING = {

    RETREAT_HP = 0.25,

    RETREAT_CP_MARGIN = -1000,

    IDLE_HEAL_HP = 0.25,

    IDLE_HEAL_FAR = 320,

    IDLE_HEAL_ENEMY_RANGE = 320,

    WEAK_TARGET_HP = 0.35,
    WEAK_RANGE_FACTOR = 1.6,

    OUGIS_MIN_RANGE_X = 96,
    OUGIS_MIN_RANGE_Y = 48,
    SKILL_MIN_RANGE_X = 64,
    SKILL_MIN_RANGE_Y = 40,

    OUGIS_MIN_GAP_TICKS = 10,

    BUY_ORDER = { 3, 7, 2 },
    BUY_MIN_COIN = 500,

    HEAL_HP = 0.35,

    HEAL_COST = 50,

    HERO_NEARBY = 320,
}

local function unitState(unit)
    local st = unit._smartAI
    if not st then
        st = { tick = 0, lastCast = {} }
        unit._smartAI = st
    end
    return st
end

local function slotRange(unit, idx, minX, minY)
    local rx = unit._sattackRangeX and unit._sattackRangeX[idx] or 0
    local ry = unit._sattackRangeY and unit._sattackRangeY[idx] or 0
    if rx < minX then rx = minX end
    if ry < minY then ry = minY end
    return rx, ry
end

local function inRange(sp, rx, ry)
    return math.abs(sp.x) <= rx and math.abs(sp.y) <= ry
end

local function cast(unit, st, ab, sp, H)
    local before = unit._actionState
    unit:changeSide(sp)
    unit:attack(ab)
    if unit._actionState ~= before then
        st.lastCast[ab] = st.tick
    end
end

local function gapOk(unit, st, ab, minGapTicks)
    local last = st.lastCast[ab]
    if not last then return true end
    return (st.tick - last) >= minGapTicks
end

local function skillGapTicks(unit, idx)
    local cd = unit._sattackcoldDown and unit._sattackcoldDown[idx] or 0

    return math.max(0, math.ceil(cd * 10) - 1)
end

local function orderedTower(unit)
    local GL = unit._delegate
    local best, bestOrder = nil, -1
    for _, t in ipairs(GL and GL._TowerArray or {}) do
        if t._group ~= unit._group and t._actionState ~= ST.DEAD then
            local order = t._towerOrder or 1
            if order > bestOrder then best, bestOrder = t, order end
        end
    end
    return best
end

local function pickHeroTarget(unit, H)
    local GL = unit._delegate

    if unit.isBaseDanger and unit:checkBase() and unit._mainTarget then
        return unit._mainTarget
    end

    local nearest = unit:findEnemy2("Hero")

    local taunt = unit:findEnemy("Hero")
    if taunt and taunt._isTaunt then return taunt end
    if not nearest then return nil end
    if not GL then return nearest end
    local T = SmartAI.TUNING
    local spN = H.spOf(unit, nearest)
    local distN = math.sqrt(spN.x * spN.x + spN.y * spN.y)
    local best, bestPct = nearest, nil
    for _, t in ipairs(GL._CharacterArray or {}) do
        if t._group ~= unit._group and t._actionState ~= ST.DEAD
            and not t._isWudi and t.x > 3 * 32
            and t.x < (GL.mapWidthPx or 3072) - 3 * 32 then
            local pct = t:getHpPercent()
            if pct <= T.WEAK_TARGET_HP then
                local sp = H.spOf(unit, t)
                local d = math.sqrt(sp.x * sp.x + sp.y * sp.y)
                if d <= distN * T.WEAK_RANGE_FACTOR
                    and (not bestPct or pct < bestPct) then
                    best, bestPct = t, pct
                end
            end
        end
    end
    return best
end

local Characters_
local function heroCfg(unit)
    if not Characters_ then Characters_ = require "game.Characters" end
    return Characters_.HERO_CFG and Characters_.HERO_CFG[unit._character]
end

local function summonAlive(unit, name)
    for _, m in ipairs(unit._monsterArray or {}) do
        if m._character == name and m._actionState ~= ST.DEAD then
            return true
        end
    end
    return false
end

local function fight(unit, st, target, H, allowOugis)
    local T = SmartAI.TUNING
    local sp = H.spOf(unit, target)
    local skillsLocked = unit._isOnlySkillLocked or unit._isAllAttackLocked
    local flogTarget = target._className == "Flog"

    local hidanOugis2Ok = false
    if unit._character == "Hidan" then
        local GL = unit._delegate
        hidanOugis2Ok = unit._isCanOugis2
            and (unit._ckr2 or 0) >= 25000
            and GL and GL._isOugis2Game
            and not unit._isControled and not unit._isBati
    end
    if unit._character == "Hidan" and allowOugis and not skillsLocked
        and not unit._isAllAttackLocked and H.canAct(unit) then
        local circle
        for _, m in ipairs(unit._monsterArray or {}) do
            if m._character == "CircleMark" and m._actionState ~= ST.DEAD then
                circle = m break
            end
        end
        local ougis2Activatable = hidanOugis2Ok
        if not circle then
            if ougis2Activatable and H.skillReady(unit, 1, target)
                and gapOk(unit, st, AB.SKILL1, skillGapTicks(unit, 1)) then
                cast(unit, st, AB.SKILL1, sp, H)
                return true
            end

        else
            local csp = H.spOf(unit, circle)
            if math.abs(csp.x) > 8 or math.abs(csp.y) > 8 then
                H.walkTo(unit, csp)
                return true
            end

            if H.ougisReady(unit, 2, target)
                and gapOk(unit, st, AB.OUGIS2, T.OUGIS_MIN_GAP_TICKS) then

                cast(unit, st, AB.OUGIS2, sp, H)
                return true
            end

            if unit._actionState == ST.WALK then unit:idle() end
            return true
        end
    end

    if unit._character == "Chiyo" and allowOugis and not skillsLocked
        and not unit._isAllAttackLocked and H.canAct(unit)
        and not summonAlive(unit, "Parents")
        and H.skillReady(unit, 1, target)
        and gapOk(unit, st, AB.SKILL1, skillGapTicks(unit, 1)) then
        cast(unit, st, AB.SKILL1, sp, H)
        return true
    end

    if not flogTarget and not unit._isAllAttackLocked and H.canAct(unit) then

        local cands = {}
        if allowOugis and not skillsLocked then
            if H.ougisReady(unit, 2, target)
                and gapOk(unit, st, AB.OUGIS2, T.OUGIS_MIN_GAP_TICKS) then
                local rx, ry = slotRange(unit, 5, T.OUGIS_MIN_RANGE_X, T.OUGIS_MIN_RANGE_Y)
                cands[#cands + 1] = { ab = AB.OUGIS2, rx = rx, ry = ry }
            end
            if H.ougisReady(unit, 1, target)
                and gapOk(unit, st, AB.OUGIS1, T.OUGIS_MIN_GAP_TICKS) then
                local rx, ry = slotRange(unit, 4, T.OUGIS_MIN_RANGE_X, T.OUGIS_MIN_RANGE_Y)
                cands[#cands + 1] = { ab = AB.OUGIS1, rx = rx, ry = ry }
            end
        end
        if not skillsLocked then
            local skills = {}
            for idx = 1, 3 do

                local summonOut = idx == 1 and (
                    (unit._character == "Hidan" and summonAlive(unit, "CircleMark"))
                    or (unit._character == "Chiyo" and summonAlive(unit, "Parents")))

                if idx == 1 and unit._character == "Hidan"
                    and not hidanOugis2Ok then
                    summonOut = true
                end
                if not summonOut and H.skillReady(unit, idx, target)
                    and gapOk(unit, st, AB.SKILL1 + idx - 1, skillGapTicks(unit, idx)) then
                    local rx, ry = slotRange(unit, idx, T.SKILL_MIN_RANGE_X, T.SKILL_MIN_RANGE_Y)
                    skills[#skills + 1] = { ab = AB.SKILL1 + idx - 1, rx = rx, ry = ry }
                end
            end
            table.sort(skills, function(a, b) return a.rx > b.rx end)
            for _, s in ipairs(skills) do cands[#cands + 1] = s end
        end

        for _, c in ipairs(cands) do
            if inRange(sp, c.rx, c.ry) then
                cast(unit, st, c.ab, sp, H)
                return true
            end
        end

        if #cands > 0 then
            H.walkTo(unit, sp)
            return true
        end
    end

    if allowOugis and unit._isCanGear03
        and not unit._isAllAttackLocked and H.canAct(unit)
        and math.abs(sp.x) < 128 then
        unit:useGear(GT.gear03)
        return true
    end

    local mrx = (unit._nattackRangeX or 48)
        + (unit.contentW or 0) / 2 + (target.contentW or 0) / 2
    local mry = unit._nattackRangeY or 32
    if not unit._isAllAttackLocked and H.canAct(unit)
        and inRange(sp, mrx, mry) then
        cast(unit, st, AB.NAttack, sp, H)
        return true
    end

    if unit._actionState == ST.IDLE or unit._actionState == ST.WALK then
        H.walkTo(unit, sp)
        return true
    end
    return false
end

local function hidanDiscipline(unit, H)
    if unit._character ~= "Hidan" then return false end
    local circle
    for _, m in ipairs(unit._monsterArray or {}) do
        if m._character == "CircleMark" and m._actionState ~= ST.DEAD then
            circle = m break
        end
    end
    if not circle then

        if unit._isBati then unit:idle() return true end
        return false
    end
    local sp = H.spOf(unit, circle)
    if math.abs(sp.x) > 8 or math.abs(sp.y) > 8 then
        H.walkTo(unit, sp)
        return true
    end

    if not unit._isBati then return false end

    local GL = unit._delegate
    if GL then
        for _, e in ipairs(GL._CharacterArray or {}) do
            if e._group ~= unit._group and e._actionState ~= ST.DEAD
                and (e._role == "Player" or e._role == "Com")
                and (e._hp or 0) < 2000 then
                unit:attack(AB.NAttack)
                return true
            end
        end
    end
    unit:idle()
    return true
end

function SmartAI.run(unit, H)
    local T = SmartAI.TUNING
    local st = unitState(unit)
    st.tick = st.tick + 1
    if unit._actionState == ST.DEAD then return end
    local GL = unit._delegate

    if hidanDiscipline(unit, H) then return end

    if unit._isCanGear06 then
        local s = unit._actionState
        if (s == ST.FLOAT or s == ST.AIRHURT or s == ST.HURT or s == ST.KOCKDOWN)
            and unit:getHpPercent() < 0.5
            and not unit._isBati and not unit._isWudi then
            unit:useGear(GT.gear06)
        end
    end

    if GL and not GL.testing and not unit._isControled and unit._coin >= T.BUY_MIN_COIN then
        local count = unit._gearArray and #unit._gearArray or 0
        if count < 3 then
            local cfg = heroCfg(unit)
            local list = (cfg and cfg.buy) or T.BUY_ORDER
            if list[count + 1] then unit:setGear(list[count + 1]) end
        end
    end

    unit:checkRetri()

    if unit._isCanItem1 and not unit._isHealling
        and unit._coin >= T.HEAL_COST
        and unit:getHpPercent() <= T.HEAL_HP then
        unit:setItem(AB.Item1)
    end

    local target = pickHeroTarget(unit, H)
    if target then unit._mainTarget = target end

    if unit:getHpPercent() <= T.IDLE_HEAL_HP and not unit._isHealling
        and not unit._isControled
        and (unit._actionState == ST.IDLE or unit._actionState == ST.WALK) then
        local mapW = GL and GL.mapWidthPx or 3072
        local baseDist
        if unit._group == "Konoha" then
            baseDist = unit.x - 352
        elseif unit._group == "Akatsuki" then
            baseDist = (mapW - 352) - unit.x
        else
            baseDist = 0
        end
        if baseDist > T.IDLE_HEAL_FAR then
            local enemyNear = false
            local function distTo(e)
                local sp = H.spOf(unit, e)
                return math.sqrt(sp.x * sp.x + sp.y * sp.y)
            end
            if target and distTo(target) <= T.IDLE_HEAL_ENEMY_RANGE then
                enemyNear = true
            end
            if not enemyNear then
                local flog = unit:findEnemy("Flog") or unit:findEnemy2("Flog")
                if flog and distTo(flog) <= T.IDLE_HEAL_ENEMY_RANGE then
                    enemyNear = true
                end
            end
            if not enemyNear then
                unit:idle()
                return
            end
        end
    end

    if unit:getHpPercent() < T.RETREAT_HP and not unit._isHealling
        and not unit._isControled
        and not (GL and GL.testing) then
        local deficit = (unit.enemyCombatPoint or 0) - (unit.friendCombatPoint or 0)
        if deficit > T.RETREAT_CP_MARGIN then
            if target then
                local sp = H.spOf(unit, target)
                if math.abs(sp.x) < 200 then unit:stepBack2() else unit:stepBack() end
            else

                local cfg = heroCfg(unit)
                if cfg and cfg.retreatGear00 and unit._isCanGear00 then
                    unit:useGear(GT.gear00)
                end
                unit:stepBack()
            end
            return
        end
    end

    if target then

        local spT = H.spOf(unit, target)
        local dHero = math.sqrt(spT.x * spT.x + spT.y * spT.y)
        if dHero > T.HERO_NEARBY
            and not (unit.isBaseDanger and unit:checkBase()
                and unit._mainTarget == target) then
            local savedMT = unit._mainTarget
            local localT = orderedTower(unit)
            if localT then
                local spL = H.spOf(unit, localT)
                local dLocal = math.sqrt(spL.x * spL.x + spL.y * spL.y)
                if dLocal < dHero then
                    unit._mainTarget = localT
                    fight(unit, st, localT, H, false)
                    return
                end
            end
            unit._mainTarget = savedMT or target
        end
        fight(unit, st, target, H, true)
        return
    end

    local target2 = unit:findEnemy("Flog") or unit:findEnemy2("Flog")
        or orderedTower(unit)
    if target2 then
        unit._mainTarget = target2
        fight(unit, st, target2, H, false)
        return
    end

    if unit._isHealling and unit:getHpPercent() < 1 then
        unit:idle()
    else

        local cfg = heroCfg(unit)
        if cfg and cfg.endGear then unit:useGear(cfg.endGear) end
        if GL and (GL.testing or GL.endless) then

            local st = unit._actionState
            if st == ST.IDLE or st == ST.WALK or st == ST.ATTACK then
                unit:idle()
            end
        else
            unit:stepOn()
        end
    end
end

return SmartAI
