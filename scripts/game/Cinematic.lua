-- Opt-in ougis cinematic, enabled per program by a setCinematic XML event.
local Defines = require "game.Defines"
local W, H = Defines.W, Defines.H

local Cinematic = {}

Cinematic.ZOOM_TIME = 0.3
Cinematic.EASE_RATE = 2.0
Cinematic.ACTION_TAG = 4101
Cinematic.MIN_SCALE = 0.40
Cinematic.MAX_SCALE = 0.95

Cinematic.FALLBACK_SCALE = 0.75

function Cinematic.parseScale(value)
    if value == nil or value == "" then return nil end
    local v = tonumber(value)
    if not v or v <= 0 then return nil end
    if v > 1 then v = v / 100 end
    if v < Cinematic.MIN_SCALE then v = Cinematic.MIN_SCALE end
    if v > Cinematic.MAX_SCALE then v = Cinematic.MAX_SCALE end
    return v
end

function Cinematic.syncBlend(gl, blend)
    blend = blend or gl._ougisBlend
    if not blend or not gl.node then return end
    local s = gl._cineScale or Cinematic.FALLBACK_SCALE
    blend:setScale(1 / s)
    blend:setPosition(-gl.node:getPositionX() / s, -gl.node:getPositionY() / s)
end

function Cinematic.viewPoint(gl)

    if gl._cineCaster then
        local s = gl.node:getScaleX()
        local focus = gl._cineCaster
        local fx = focus.x
        local halfW = (W / 2) / s
        if fx < halfW then fx = halfW end
        if fx > gl.mapWidthPx - halfW then fx = gl.mapWidthPx - halfW end
        gl.node:setPosition(W / 2 - fx * s, (H - (gl.mapHeightPx or 320) * s) / 2)
        return true
    end

    if gl._cineReturning then
        local s = gl.node:getScaleX()
        local from = gl._cineReturnFrom or 1
        local to = gl._cineReturnTo or 1
        local t = 0
        if from ~= to then t = math.min(1, math.max(0, (from - s) / (from - to))) end
        local fxN
        if gl.testing then
            fxN = (gl.mapWidthPx or 3072) / 2
        else
            local focus = gl.ougisChar or gl.controlChar or gl.currentPlayer
            if not focus then return true end
            fxN = focus.x
            local half = W / 2
            if fxN < half then fxN = half end
            if fxN > gl.mapWidthPx - half then fxN = gl.mapWidthPx - half end
        end
        local fxC = gl._cineReturnFocusX or fxN
        local fx = fxC + (fxN - fxC) * t
        local yCine = (H - (gl.mapHeightPx or 320) * s) / 2
        gl.node:setPosition(W / 2 - fx * s, yCine * (1 - t))
        return true
    end
    return false
end

function Cinematic.begin(gl, caster, rawValue)
    if not caster then return end
    if not gl.hud or not gl.hud.node then return end
    local scale = Cinematic.parseScale(rawValue) or Cinematic.FALLBACK_SCALE

    if gl._cineCaster then
        if gl._cineCaster == caster
            and math.abs((gl._cineScale or 0) - scale) < 0.001 then
            return
        end
        gl._cineCaster = caster
        gl._cineScale = scale
        caster._cineTrack = caster._track
        if gl.node then
            gl.node:stopActionByTag(Cinematic.ACTION_TAG)
            local zoom = ax.ScaleTo:create(Cinematic.ZOOM_TIME, scale)
            local ease = ax.EaseOut:create(zoom, Cinematic.EASE_RATE)
            local seq = ax.Sequence:create({
                ease,
                ax.CallFunc:create(function()
                    gl:updateViewPoint(0)
                    Cinematic.syncBlend(gl)
                end),
            })
            seq:setTag(Cinematic.ACTION_TAG)
            gl.node:runAction(seq)
        end
        gl:updateViewPoint(0)
        print("[ReEngine] ougis cinematic retarget (" .. tostring(caster._character) .. ", " .. scale .. ")")
        return
    end

    if gl._cineReturning then
        if gl.node then gl.node:stopActionByTag(Cinematic.ACTION_TAG) end
        gl._cineReturning = nil
        gl._cineReturnFrom = nil
        gl._cineReturnTo = nil
        gl._cineReturnFocusX = nil
    else
        gl._cineSavedScale = gl.node:getScaleX()
    end
    gl._cineCaster = caster
    gl._cineScale = scale
    caster._cineTrack = caster._track

    gl.hud.node:setVisible(false)

    for _, u in ipairs(gl._allUnits) do
        if u._damageArray then
            for _, label in ipairs(u._damageArray) do
                if label then label:setVisible(false) end
            end
        end
    end

    if gl.node then
        local zoom = ax.ScaleTo:create(Cinematic.ZOOM_TIME, scale)
        local ease = ax.EaseOut:create(zoom, Cinematic.EASE_RATE)
        local seq = ax.Sequence:create({
            ease,
            ax.CallFunc:create(function()
                gl:updateViewPoint(0)
                Cinematic.syncBlend(gl)
            end),
        })
        seq:setTag(Cinematic.ACTION_TAG)
        gl.node:runAction(seq)
    end
    gl:updateViewPoint(0)
    print("[ReEngine] ougis cinematic on (" .. tostring(caster._character) .. ")")
end

function Cinematic.endCinematic(gl, snap)
    local caster = gl._cineCaster
    if not caster and not gl._cineReturning then return end
    gl._cineCaster = nil
    gl._cineScale = nil
    if gl.node then gl.node:stopActionByTag(Cinematic.ACTION_TAG) end
    if gl.hud and gl.hud.node then
        gl.hud.node:setVisible(true)
    end
    local saved = gl._cineSavedScale or 1
    local from = (gl.node and gl.node:getScaleX()) or saved

    if snap or not gl.node or math.abs(from - saved) < 0.001 then
        if gl.node then gl.node:setScale(saved) end
        gl._cineReturning = nil
        gl._cineReturnFrom = nil
        gl._cineReturnTo = nil
        gl._cineReturnFocusX = nil
        gl._cineSavedScale = nil
        gl:updateViewPoint(0)
    else
        gl._cineReturnFrom = from
        gl._cineReturnTo = saved

        local halfW = (W / 2) / from
        local fxC = caster and caster.x or 0
        if fxC < halfW then fxC = halfW end
        if fxC > gl.mapWidthPx - halfW then fxC = gl.mapWidthPx - halfW end
        gl._cineReturnFocusX = fxC
        gl._cineReturning = true
        local zoom = ax.ScaleTo:create(Cinematic.ZOOM_TIME, saved)
        local ease = ax.EaseOut:create(zoom, Cinematic.EASE_RATE)
        local seq = ax.Sequence:create({
            ease,
            ax.CallFunc:create(function()
                if gl._cineReturning then
                    gl._cineReturning = nil
                    gl._cineReturnFrom = nil
                    gl._cineReturnTo = nil
                    gl._cineReturnFocusX = nil
                    gl._cineSavedScale = nil
                    gl:updateViewPoint(0)
                end
            end),
        })
        seq:setTag(Cinematic.ACTION_TAG)
        gl.node:runAction(seq)
        gl:updateViewPoint(0)
    end
    if caster then print("[ReEngine] ougis cinematic off") end
end

return Cinematic
