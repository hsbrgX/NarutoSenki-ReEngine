-- Named visual effects spawned by combat code.
local Util = require "game.util"
local Audio = require "game.Audio"
local KTools = require "game.KTools"

local Effect = {}
Effect.__index = Effect

local HIT_RED = { first = "red_damge_01.png", prefix = "red_damge_", count = 4, fps = 14, scale = 0.8, anchor = { 0.5, 0 }, pos = "at" }
local DEFS = {
    n_hit = { first = "red_damge_01.png", prefix = "red_damge_", count = 4, fps = 14, scale = 0.6, anchor = { 0.5, 0 }, pos = "atRand" },
    b_hit = { first = "red_damge_01.png", prefix = "red_damge_", count = 4, fps = 14, scale = 0.6, anchor = { 0.5, 0 }, pos = "atRand" },
    l_hit = HIT_RED, f_hit = HIT_RED, f2_hit = HIT_RED, c_hit = HIT_RED,
    o_hit = HIT_RED, o2_hit = HIT_RED, ob_hit = HIT_RED, ab_hit = HIT_RED,
    ac_hit = HIT_RED, ct_hit = HIT_RED, ts_hit = HIT_RED, s_hit = HIT_RED,
    bl_hit = { first = "blue_damge_01.png", prefix = "blue_damge_", count = 4, fps = 14, scale = 0.6, anchor = { 0.5, 0.5 }, pos = "mid", rotate = true },
    bc_hit = { first = "blue_damge_01.png", prefix = "blue_damge_", count = 4, fps = 14, scale = 0.6, anchor = { 0.5, 0.5 }, pos = "mid", rotate = true },
    bf_hit = { first = "blue_damge_01.png", prefix = "blue_damge_", count = 4, fps = 14, scale = 0.6, anchor = { 0.5, 0.5 }, pos = "mid", rotate = true },
    sl_hit = { first = "blue_damge_01.png", prefix = "blue_damge_", count = 4, fps = 14, scale = 0.6, anchor = { 0.5, 0.5 }, pos = "mid", rotate = true },
    a_hit = { first = "bottom_damage_01.png", prefix = "bottom_damage_", count = 6, fps = 20, anchor = { 0.5, 0 }, pos = "aHit" },
    Kagura = { first = "Kagura_01.png", prefix = "Kagura_", count = 9, fps = 10, anchor = { 0.5, 0.5 }, pos = "at" },
    Hupo = { first = "Hupo_01.png", prefix = "Hupo_", count = 7, fps = 10, anchor = { 0.5, 0.5 }, pos = "at" },
    hp_restore = { first = "hp_restore_01.png", prefix = "hp_restore_", count = 5, fps = 5, anchor = { 0.5, 0.5 }, pos = "at", onDone = "disableEffect" },
    speedUp = { first = "speedUp_01.png", prefix = "speedUp_", count = 5, fps = 5, anchor = { 0.5, 0.5 }, pos = "at", onDone = "disableEffect" },
    smk = { first = "smk_01.png", prefix = "smk_", count = 5, fps = 10, anchor = { 0.5, 0 }, pos = "at", sound = "asset/Audio/Effect/poof.mp3" },
    tishen = { first = "tishen_01.png", prefix = "tishen_", count = 6, fps = 10, anchor = { 0.5, 0 }, pos = "at" },
    stun = { first = "smk_01.png", prefix = "stun_", count = 5, fps = 5, anchor = { 0.5, 0 }, pos = "top" },
    DarkFlame = { first = "DarkFlame_Effect_01.png", prefix = "DarkFlame_Effect_", count = 5, fps = 10, repeatAnim = true, lifeTime = 2.8, anchor = { 0.5, 0.5 }, pos = "at" },
    Bagua = { first = "Bagua_01.png", prefix = "Bagua_", count = 24, fps = 10, anchor = { 0.5, 0 }, pos = "bagua" },
    Kujiyose = { first = "Kujiyose.png", still = true, lifeTime = 0.3, anchor = { 0.5, 0 }, pos = "kujiyose" },
    kazi = { first = "kazi.png", still = true, anchor = { 0.5, 0.5 }, pos = "sideMid", action = "kazi" },
    Hiraishin = { first = "HiraishinEffect_01.png", prefix = "HiraishinEffect_", count = 4, fps = 10, anchor = { 0.5, 0 }, pos = "at" },
    Hiraishin2 = { first = "Hiraishin2Effect_01.png", prefix = "Hiraishin2Effect_", count = 4, fps = 10, anchor = { 0.5, 0 }, pos = "at" },
    hBuff = { first = "hBuff_Effect_01.png", prefix = "hBuff_Effect_", count = 4, fps = 5, repeatAnim = true, anchor = { 0.5, 0 } },
    hsBuff = { first = "hsBuff_Effect_01.png", prefix = "hsBuff_Effect_", count = 13, fps = 10, repeatAnim = true, anchor = { 0.5, 0 } },
    tBuff = { first = "tBuff_Effect_01.png", prefix = "tBuff_Effect_", count = 13, fps = 10, repeatAnim = true, anchor = { 0.5, 0 } },
    dcBuff = { first = "dcBuff_Effect_01.png", prefix = "dcBuff_Effect_", count = 11, fps = 10, repeatAnim = true, anchor = { 0.5, 0 } },
    jdBuff = { first = "jdBuff_Effect_01.png", prefix = "jdBuff_Effect_", count = 9, fps = 10, repeatAnim = true, anchor = { 0.5, 0 } },
    bmBuff = { first = "bmBuff_Effect_01.png", prefix = "bmBuff_Effect_", count = 9, fps = 10, repeatAnim = true, anchor = { 0.5, 0 } },
}
for _, n in ipairs({ "sharingan", "sharingan2", "sharingan3", "sharingan4" }) do
    DEFS[n] = { first = n .. ".png", still = true, anchor = { 0.5, 0.5 }, pos = "sideTop", action = "sharingan" }
end

local function buildFrames(prefix, count)
    local frames = {}
    for i = 1, count - 1 do
        local f = Util.frame(string.format("%s%02d.png", prefix, i))
        if f then frames[#frames + 1] = f end
    end
    return frames
end

function Effect.create(name, at)
    local def = DEFS[name]
    local self = setmetatable({}, Effect)
    self.name = name
    self.at = at
    local first = def and def.first or (name .. ".png")
    local sprite = Util.sprite(first)
    if not sprite then
        sprite = ax.Sprite:create()
    end
    self.node = sprite
    if def and def.anchor then sprite:setAnchorPoint(ax.p(def.anchor[1], def.anchor[2])) end
    if def and def.scale then sprite:setScale(def.scale) end
    if def and def.rotate then sprite:setRotation(Util.random(30) + 10) end

    if at and def then
        local x, y = at:getPositionX(), at:getPositionY()
        if def.pos == "at" then
            sprite:setPosition(x, y)
        elseif def.pos == "atRand" then
            sprite:setPosition(x + Util.random(4), y + Util.random(16))
        elseif def.pos == "mid" then
            sprite:setPosition(x, y + (at._height or 0) / 2)
        elseif def.pos == "top" then
            sprite:setPosition(x, y + (at._height or 0) - 2)
        elseif def.pos == "aHit" then
            sprite:setPosition(x + 16, y)
        elseif def.pos == "bagua" then
            sprite:setPosition(x + 2, y - 52)
        elseif def.pos == "kujiyose" then
            sprite:setPosition(x, y - (at._height or 0) / 2)
        elseif def.pos == "sideMid" then
            sprite:setPosition(x + (at._isFlipped and -32 or 32), y + (at._height or 0) / 2)
        elseif def.pos == "sideTop" then
            sprite:setPosition(x + (at._isFlipped and -32 or 32), y + (at._height or 0))
        end
    end

    if def and def.sound and KTools.isVoice() then
        Audio.playEffect(def.sound)
    end

    if name == "dhBuff" then

        for _, off in ipairs({ { 10, 0 }, { -10, 18 }, { 10, 34 } }) do
            local child = Util.sprite("FireEffect_01.png")
            if child then
                child:setPosition(off[1], off[2])
                local frames = buildFrames("FireEffect_", 5)
                if #frames > 0 then
                    local anim = ax.Animation:createWithSpriteFrames(frames, 1 / 10)
                    child:runAction(ax.RepeatForever:create(ax.Animate:create(anim)))
                end
                sprite:addChild(child)
            end
        end
        return self
    end

    if def and def.prefix then
        local frames = buildFrames(def.prefix, def.count)
        if #frames > 0 then
            local anim = ax.Animation:createWithSpriteFrames(frames, 1 / def.fps)
            local animate = ax.Animate:create(anim)
            if def.repeatAnim then
                sprite:runAction(ax.RepeatForever:create(animate))
            else

                local onEnd
                if def.onDone == "disableEffect" then
                    onEnd = function()
                        local at = self.at
                        if at and at.disableEffect then at:disableEffect() end
                    end
                else
                    onEnd = function() self:removeEffect() end
                end
                local seq = { animate, ax.CallFunc:create(onEnd) }
                sprite:runAction(ax.Sequence:create(seq))
            end
        else
            sprite:runAction(ax.Sequence:create({
                ax.DelayTime:create(0.3),
                ax.CallFunc:create(function() self:removeEffect() end),
            }))
        end
    elseif def and def.action == "kazi" then
        local scale = ax.ScaleBy:create(0.1, 1.2)
        sprite:runAction(ax.Sequence:create({
            scale, scale:reverse(),
            ax.CallFunc:create(function() self:removeEffect() end),
        }))
    elseif def and def.action == "sharingan" then
        sprite:runAction(ax.Sequence:create({
            ax.RotateBy:create(0.3, 180, 180),
            ax.ScaleBy:create(0.2, 1.6),
            ax.CallFunc:create(function() self:removeEffect() end),
        }))
    elseif def and def.lifeTime then
        sprite:runAction(ax.Sequence:create({
            ax.DelayTime:create(def.lifeTime),
            ax.CallFunc:create(function() self:removeEffect() end),
        }))
    end
    if def and def.repeatAnim and def.lifeTime then
        sprite:runAction(ax.Sequence:create({
            ax.DelayTime:create(def.lifeTime),
            ax.CallFunc:create(function() self:removeEffect() end),
        }))
    end
    return self
end

function Effect:removeEffect()
    local at = self.at
    if at and at.damageEffectCount and at.damageEffectCount > 0 then
        at.damageEffectCount = at.damageEffectCount - 1
    end
    if self.node then
        self.node:stopAllActions()
        self.node:removeFromParent()
        self.node = nil
    end
end

return Effect
