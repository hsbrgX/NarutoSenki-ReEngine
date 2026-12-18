-- Original-game semantics for XML programs: delay, tween and spawn math.
local Translator = {}

Translator.INT_EVENTS = {
    setMove = true, setCharge = true, setChargeB = true,
    setClone = true, setBuff = true, setMonAttack = true,
    stopJump = true,
}

function Translator.intEventValue(value)
    return math.floor(tonumber(value) or 0)
end

-- A negative setDelay cuts time from the last timed step before it
-- (walking back over instant events), like a negative CCDelayTime
-- inside the original CCSequence; positive adds a delay step.
function Translator.applySetDelay(steps, value)
    local dur = (tonumber(value) or 0) / 100
    if dur < 0 then
        local cut = -dur
        for i = #steps, 1, -1 do
            if cut <= 0 then break end
            local step = steps[i]
            if step.kind == "anim" or step.kind == "delay" then
                local base = step.dur
                    or (#step.frames / step.fps)
                local newDur = math.max(base - cut, 0.001)
                cut = cut - (base - newDur)
                step.dur = newDur
            end
        end
    elseif dur > 0 then
        steps[#steps + 1] = { kind = "delay", dur = dur }
    end
end

-- Frame shown at time t, indexed by the segment's original duration;
-- the 1e-9 only absorbs float error at exact 0.1s boundaries.
function Translator.frameIndex(t, fps, frameCount)
    local fi = math.floor(t * fps + 1e-9) + 1
    if fi > frameCount then fi = frameCount end
    return fi
end

function Translator.tweenDurOk(tw)
    return type(tw) == "table" and type(tw.dur) == "number"
        and tw.dur == tw.dur
end

-- Only this frame's slice of the tween, so stacked movement survives.
function Translator.tweenDelta(tw, k)
    if tw.kind == "moveBy" then
        local px, py = tw.px or tw.sx, tw.py or tw.sy
        local nx, ny = tw.sx + tw.dx * k, tw.sy + tw.dy * k
        tw.px, tw.py = nx, ny
        return nx - px, ny - py
    elseif tw.kind == "moveTo" then
        local e = tw.rate and (k ^ tw.rate) or k
        local pe = tw.pe or 0
        tw.pe = e
        return (tw.tx - tw.sx) * (e - pe), (tw.ty - tw.sy) * (e - pe)
    elseif tw.kind == "jumpTo" then
        local pk = tw.pe or 0
        tw.pe = k
        return (tw.tx - tw.sx) * (k - pk),
            (tw.ty - tw.sy) * (k - pk)
                + tw.height * 4 * (k * (1 - k) - pk * (1 - pk))
    end
    return 0, 0
end

function Translator.setMoveDelta(unit, value, mapW, hurtState, knockScale)
    local moveLength
    if unit._knockLength ~= 0 then
        if unit._knockLength == 1 then return nil end
        moveLength = unit._knockLength * (knockScale or 1)
    else
        moveLength = value
    end
    if not (unit.x > 32 and unit.x < mapW - 32) then return nil end
    if unit._actionState == hurtState then
        if unit._knockDiretion or unit._hurtFromRight then
            return -moveLength
        end
        return moveLength
    end
    return unit._isFlipped and -moveLength or moveLength
end

-- Generic setBullet spawn: 32px in front, at content-height/2.
function Translator.genericBulletSpawn(caster, dir)
    return caster.x + dir * 32, caster.y + caster.contentH / 2
end

-- Named setBullet spawn uses stat height/2, not content height.
function Translator.namedBulletSpawn(caster, dir, dx, dy)
    return caster.x + dir * dx, caster.y + caster._height / 2 + (dy or 0)
end

function Translator.summonEnding(casterRole, directAttack)
    if directAttack or casterRole == "Bullet" then return "attack" end
    return "ai"
end

function Translator.frameOriginalSize(frame)
    local s = frame:getOriginalSize()
    return s.width, s.height
end

function Translator.frameContentSize(frame)
    local s = frame:getOriginalSize()
    if s and s.width and s.width > 0 then
        return s.width, s.height
    end
    local r = frame:getRect()
    if r then return r.width, r.height end
    return nil
end

return Translator
