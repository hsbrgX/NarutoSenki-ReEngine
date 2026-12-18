-- Battle HUD: HP dial, EXP gauge, minimap, kill reports, ougis cut-in.
local Defines = require "game.Defines"
local Util = require "game.util"
local Audio = require "game.Audio"
local KTools = require "game.KTools"
local ReportText = require "game.ReportText"
local ModernUI = require "game.ModernUI"
local ButtonLayout = require "game.ButtonLayout"

local ST = Defines.actionState
local AB = Defines.abType
local GT = Defines.gearType
local W, H = Defines.W, Defines.H

local ActionButton = {}
ActionButton.__index = ActionButton

function ActionButton.create(hud, abType, iconFrame, x, y)
    local self = setmetatable({}, ActionButton)
    self._hud = hud
    self._abType = abType
    self.node = ax.Node:create()
    self.node:setPosition(x, y)
    self.x, self.y = x, y
    local spr = Util.sprite(iconFrame)
    if spr then
        spr:setAnchorPoint(ax.p(0, 0))
        spr:setPosition(0, 0)
        self.node:addChild(spr)
        local s = spr:getContentSize()
        self.width, self.height = s.width, s.height
        self.sprite = spr
    else
        self.width, self.height = 0, 0
    end
    self._clickTime = 0
    self._clickNum = 0
    self._isLock = false
    self._isDoubleSkill = false
    self._coldDown = 0
    self._cost = nil
    self._gearType = nil
    self._isColdChanged = false
    self.TimeCout = false
    self.markSprite = nil
    self.cdLabel = nil
    self.lockLabel = nil
    self._isOugisLocked = false

    self._levelLockSprite = nil

    self._origX, self._origY = x, y

    self._layoutScale = 1
    self._layoutOpacity = 1
    hud.node:addChild(self.node, 100)
    self:_installTouch()
    return self
end

function ActionButton:setDisplayFrame(frameName)
    local f = Util.frame(frameName)
    if f and self.sprite then
        self.sprite:setSpriteFrame(f)
        local s = self.sprite:getContentSize()
        self.width, self.height = s.width, s.height
    end
end

function ActionButton:click()
    if not self:isCanClick() then return false end
    local GL = self._hud._delegate
    GL:attackButtonClick(self._abType)
    if not self._isDoubleSkill then
        self:beganAnimation()
    end
    return true
end

function ActionButton:_installTouch()
    local listener = ax.EventListenerTouchOneByOne:create()
    listener:setSwallowTouches(true)
    local function inside(touch)
        local loc = touch:getLocation()
        local p = self.node:convertToNodeSpace(loc)
        return p.x >= 0 and p.y >= 0 and p.x <= self.width and p.y <= self.height
    end
    listener:registerScriptHandler(function(touch)
        if not inside(touch) then return false end
        if self:isCanClick() then
            local hud = self._hud
            local GL = hud._delegate
            if self._abType == AB.GearItem then
                local player = GL.currentPlayer
                if player and self._gearType then
                    player:useGear(self._gearType)
                end
                self:beganAnimation()
            elseif self._abType == AB.GearBtn then

            else
                GL:attackButtonClick(self._abType)

                if not self._isDoubleSkill then
                    self:beganAnimation()
                end
            end
        end
        return true
    end, ax.Handler.EVENT_TOUCH_BEGAN)
    listener:registerScriptHandler(function(_touch)
        if self._abType == AB.NAttack then
            self._hud._delegate:attackButtonRelease()
        end
    end, ax.Handler.EVENT_TOUCH_ENDED)
    listener:registerScriptHandler(function(_touch)
        if self._abType == AB.NAttack then
            self._hud._delegate:attackButtonRelease()
        end
    end, ax.Handler.EVENT_TOUCH_CANCELLED)

    self._touchListener = listener

    listener:retain()
    local function setRegistered(on)
        if on == self._touchRegistered then return end
        local dispatcher = self.node:getEventDispatcher()
        if on then
            dispatcher:addEventListenerWithFixedPriority(listener, -50)
        else
            dispatcher:removeEventListener(listener)
        end
        self._touchRegistered = on
    end
    self.node:registerScriptHandler(function(event)
        if event == "enter" then setRegistered(true)
        elseif event == "exit" then setRegistered(false)
        elseif event == "cleanup" then

            setRegistered(false)
            if not self._touchReleased then
                self._touchReleased = true
                listener:release()
            end
            self._touchListener = nil
        end
    end)

    if self.node:isRunning() then setRegistered(true) end
end

function ActionButton:isCanClick()
    local hud = self._hud
    local GL = hud._delegate
    local player = GL.currentPlayer
    if not player then return false end
    if hud._isAllButtonLocked then return false end
    local t = self._abType
    if t == AB.NAttack then
        return true
    end
    if self._isDoubleSkill then
        if self._clickNum == 0 then
            return GL:getSkillFinish() and not self.TimeCout and not hud.ougisLayer
        elseif self._clickNum == 1 then
            return GL:getSkillFinish() and not hud.ougisLayer
        end
        return false
    end
    if t == AB.Item1 then
        if hud.ougisLayer or self.TimeCout or self._isLock
            or player._actionState == ST.DEAD then
            return false
        end

        return hud:offCoin(50)
    elseif t == AB.GearBtn then
        if not self._isLock then GL:onGear() end
        return false
    elseif t == AB.GearItem then
        if hud.ougisLayer or self.TimeCout or self._isLock then return false end
        local GT = Defines.gearType
        if self._gearType == GT.gear06 then
            return player._actionState ~= ST.DEAD
        elseif self._gearType == GT.gear00 then
            return GL:getSkillFinish()
        elseif self._gearType == GT.gear03 then
            return true
        end
        return false
    elseif t == AB.OUGIS1 then

        if GL:getSkillFinish() and not hud.ougisLayer
            and hud:getOugisEnable(false) and not self._isLock then
            player:costCKR(15000)
            return true
        end
        return false
    elseif t == AB.OUGIS2 then
        if GL:getSkillFinish() and not hud.ougisLayer
            and hud:getOugisEnable(true) and not self._isLock then
            player:costCKR2(25000)
            return true
        end
        return false
    else

        return not self.TimeCout and GL:getSkillFinish()
            and not self._isLock and not hud.ougisLayer
    end
end

function ActionButton:_ensureMark(markFrame)
    if self.markSprite then return end
    local spr = Util.sprite(markFrame or "skill_freeze.png")
    if not spr then return end
    local pt = ax.ProgressTimer:create(spr)
    pt:setType(ax.PROGRESS_TIMER_TYPE_RADIAL)
    pt:setReverseDirection(true)

    pt:setAnchorPoint(ax.p(0, 0))
    pt:setPosition(self.x, self.y)
    pt:setScale(self._layoutScale or 1)
    pt:setOpacity(math.floor((self._layoutOpacity or 1) * 255 + 0.5))
    pt:setPercentage(0)
    self._hud.node:addChild(pt, 500)
    self.markSprite = pt

    if self._abType == AB.GearBtn and not self.gearSign then
        local gl = self._hud and self._hud._delegate
        if gl and not gl.testing and not gl.autoPlay then
            local sign = Util.sprite("gearsign.png")
            if sign then
                local ls = self._layoutScale or 1
                sign:setPosition(self.x + 17 * ls, self.y + 17 * ls)
                sign:setScale(ls)
                sign:setOpacity(math.floor((self._layoutOpacity or 1) * 255 + 0.5))
                self._hud.node:addChild(sign, 500)
                self.gearSign = sign
            end
        end
    end
end

function ActionButton:beganAnimation()
    if self._coldDown <= 0 then return end
    local hud = self._hud
    self._clickTime = hud._timeMs
    if self._isColdChanged then
        self._isColdChanged = false

        if self.markSprite then
            self.markSprite:stopAllActions()
        end
    end
    if self.markSprite then
        self.markSprite:stopAllActions()
        self.markSprite:setPercentage(99.999)
        self.markSprite:runAction(ax.ProgressTo:create(self._coldDown / 1000, 0))
    end
    self.TimeCout = true
    if self._abType ~= AB.Item1 then
        if self.cdLabel then
            self.cdLabel:removeFromParent()
            self.cdLabel = nil
        end
        local ls = self._layoutScale or 1
        local label = Util.bmLabel(tostring(math.floor(self._coldDown / 1000)), "asset/Font/1.fnt", 0.4 * ls)
        if label then
            label:setPosition(self.x + self.width * ls / 2, self.y + self.height * ls / 2)
            label:setOpacity(math.floor((self._layoutOpacity or 1) * 255 + 0.5))
            hud.node:addChild(label, 200)
            self.cdLabel = label
        end
    end
end

function ActionButton:resetFreeze()
    if self.markSprite then
        self.markSprite:stopAllActions()
        self.markSprite:setPercentage(0)
    end
    self.TimeCout = false
    if self.cdLabel then
        self.cdLabel:removeFromParent()
        self.cdLabel = nil
    end
end

function ActionButton:updateCDLabel()
    if not self.TimeCout then return end
    if self._hud.ougisLayer then return end
    local remaining = self._coldDown - (self._hud._timeMs - self._clickTime)
    if remaining <= 1000 then
        self.TimeCout = false

        if self._isDoubleSkill then self._clickNum = 0 end
        if self.cdLabel then
            self.cdLabel:removeFromParent()
            self.cdLabel = nil
        end
    elseif self.cdLabel then
        self.cdLabel:setString(tostring(math.ceil(remaining / 1000)))
    end
end

function ActionButton:setCD(cdMs)
    self._coldDown = tonumber(cdMs) or 0
    self._isColdChanged = true
    if self._coldDown > 0 then

        self:_ensureMark((self._abType == AB.GearItem or self._abType == AB.GearBtn)
            and "gear_freeze.png" or "skill_freeze.png")
    end
end

function ActionButton:setLock()
    self:_ensureMark("skill_freeze.png")
    if self.markSprite then self.markSprite:setPercentage(100) end
    self._isLock = true
end

function ActionButton:setBuffLockVisual(on)
    self._buffLockVisual = on and true or false
    if on and not self._buffLockSprite then
        local spr = Util.sprite("skill_freeze.png")
        if spr then
            spr:setAnchorPoint(ax.p(0, 0))
            spr:setPosition(self.x, self.y)
            spr:setScale(self._layoutScale or 1)
            spr:setOpacity(math.floor((self._layoutOpacity or 1) * 255 + 0.5))
            self._hud.node:addChild(spr, 501)
            self._buffLockSprite = spr
        end
    end
    if self._buffLockSprite then
        self._buffLockSprite:setVisible(self._buffLockVisual)
    end
end

function ActionButton:_relayoutDecorations()
    local ls = self._layoutScale or 1
    local op = math.floor((self._layoutOpacity or 1) * 255 + 0.5)
    local function place(node, x, y, scale)
        if not node then return end
        node:setPosition(x, y)
        if scale then node:setScale(scale) end
        node:setOpacity(op)
    end
    place(self.markSprite, self.x, self.y, ls)
    place(self._buffLockSprite, self.x, self.y, ls)
    place(self._levelLockSprite, self.x, self.y, ls)
    place(self._blinkMask, self.x, self.y, ls)
    place(self._progressClipper, self.x, self.y, ls)
    place(self._progressPoint,
        self.x + ((self._abType == AB.OUGIS2) and ls or 0), self.y, ls)
    place(self.gearSign, self.x + 17 * ls, self.y + 17 * ls, ls)
    local cx = self.x + self.width * ls / 2
    local cy = self.y + self.height * ls / 2

    if self.cdLabel then
        self.cdLabel:setPosition(cx, cy)
        self.cdLabel:setScale(0.4 * ls)
        self.cdLabel:setOpacity(op)
    end
    if self.lockLabel then
        self.lockLabel:setPosition(cx, cy)
        self.lockLabel:setScale(0.4 * ls)
        self.lockLabel:setOpacity(op)
    end
end

function ActionButton:unLock()
    if self.markSprite then self.markSprite:setPercentage(0) end
    self._isLock = false

    local player = self._hud._delegate.currentPlayer
    if player then
        if self._abType == AB.OUGIS1 and self._blinkMask then
            if player._ckr >= 15000 then self._blinkMask:setVisible(true) end
        elseif self._abType == AB.OUGIS2 and self._blinkMask then
            if player._ckr2 >= 25000 then self._blinkMask:setVisible(false) end
        end
    end
end

function ActionButton:setOugisMark()
    self._isOugisLocked = true
    local ls = self._layoutScale or 1
    if not self._levelLockSprite then
        local spr = Util.sprite("skill_freeze.png")
        if spr then
            spr:setAnchorPoint(ax.p(0, 0))
            spr:setPosition(self.x, self.y)
            spr:setScale(ls)
            spr:setOpacity(math.floor((self._layoutOpacity or 1) * 255 + 0.5))
            self._hud.node:addChild(spr, 502)
            self._levelLockSprite = spr
        end
    end
    if self._levelLockSprite then
        self._levelLockSprite:setVisible(true)
    end

    if not self.lockLabel then
        local text = (self._abType == AB.OUGIS1) and "LV2" or "LV4"
        local label = Util.bmLabel(text, "asset/Font/1.fnt", 0.4 * ls)
        if label then
            label:setPosition(self.x + self.width * ls / 2,
                self.y + self.height * ls / 2)
            label:setOpacity(math.floor((self._layoutOpacity or 1) * 255 + 0.5))
            self._hud.node:addChild(label, 200)
            self.lockLabel = label
        end
    else
        self.lockLabel:setVisible(true)
    end
end

function ActionButton:removeOugisMark()
    self._isOugisLocked = false

    if self._levelLockSprite then
        self._levelLockSprite:setVisible(false)
    end
    if self.lockLabel then
        self.lockLabel:removeFromParent()
        self.lockLabel = nil
    end

    if not self._progressMark then self:setProgressMark() end
end

function ActionButton:setProgressMark()

    if self._progressMark then return end

    local hud = self._hud
    local rot = (self._abType == AB.OUGIS1) and -50 or -85
    local stencil = Util.sprite("icon_bg1.png")
    if not stencil then

        print("[ReEngine] WARNING progress mark: icon_bg1.png stencil missing, gauge skipped")
        return
    end
    local clipper = ax.ClippingNode:create()
    stencil:setAnchorPoint(ax.p(0, 0))
    clipper:setStencil(stencil)
    clipper:setPosition(self.x, self.y)
    clipper:setScale(self._layoutScale or 1)
    if clipper.setCascadeOpacityEnabled then
        clipper:setCascadeOpacityEnabled(true)
    end
    clipper:setOpacity(math.floor((self._layoutOpacity or 1) * 255 + 0.5))
    hud.node:addChild(clipper, -50)
    self._progressClipper = clipper
    local mark = Util.sprite("icon_bg2.png")
    if mark then
        mark:setAnchorPoint(ax.p(0.5, 0.5))
        mark:setPosition(mark:getContentSize().width / 2, mark:getContentSize().height / 2)
        mark:setRotation(rot)
        clipper:addChild(mark)
        self._progressMark = mark
    end
    local blink = Util.sprite("icon_bg3.png")
    if blink then
        blink:setAnchorPoint(ax.p(0.5, 0.5))
        blink:setPosition(mark and mark:getContentSize().width / 2 or 0,
            mark and mark:getContentSize().height / 2 or 0)
        blink:setRotation(rot)
        blink:runAction(ax.RepeatForever:create(ax.FadeOut:create(0.2)))
        clipper:addChild(blink, 50)
        self._blinkSprite = blink
    end

    local pointFrame = (self._abType == AB.OUGIS1) and "icon_bg4.png" or "icon_bg5.png"
    local point = Util.sprite(pointFrame)
    if point then
        point:setAnchorPoint(ax.p(0, 0))
        point:setPosition(self.x + ((self._abType == AB.OUGIS2) and (self._layoutScale or 1) or 0), self.y)
        point:setScale(self._layoutScale or 1)
        point:setOpacity(math.floor((self._layoutOpacity or 1) * 255 + 0.5))
        hud.node:addChild(point, -25)
        self._progressPoint = point
    end

    local mask = Util.sprite("icon_bg6.png")
    if mask then
        mask:setAnchorPoint(ax.p(0, 0))
        mask:setPosition(self.x, self.y)
        mask:setScale(self._layoutScale or 1)
        mask:setVisible(false)
        mask:runAction(ax.RepeatForever:create(ax.FadeOut:create(0.5)))
        hud.node:addChild(mask, 200)
        self._blinkMask = mask
    end
    self._clipper = clipper
end

function ActionButton:updateProgressMark(ckr, isCKR2)
    if not self._progressMark then return end
    local mark = self._progressMark
    local blink = self._blinkSprite
    if not isCKR2 then
        if ckr < 15000 then
            mark:setRotation(-((ckr / 15000) * 50))
            if blink then blink:setRotation(0) end
            if self._blinkMask then self._blinkMask:setVisible(false) end
        elseif ckr < 30000 then
            mark:setRotation(-(((ckr - 15000) / 15000) * 70 + 50))
            if blink then blink:setRotation(-50) end

            if self._blinkMask and not self._isLock then
                self._blinkMask:setVisible(true)
                self._blinkMask:stopAllActions()
                self._blinkMask:runAction(ax.RepeatForever:create(ax.FadeOut:create(0.5)))
            end
            local other = self._hud.skill5Button
            if other and other._blinkMask and not other._isLock then
                other._blinkMask:stopAllActions()
                other._blinkMask:runAction(ax.RepeatForever:create(ax.FadeOut:create(0.5)))
            end
        elseif ckr < 45000 then
            mark:setRotation(-(((ckr - 30000) / 15000) * 60 + 120))
            if blink then blink:setRotation(-120) end
        else
            mark:setRotation(-180)
            if blink then blink:setRotation(-180) end
        end
    else
        if ckr < 25000 then
            mark:setRotation(-((ckr / 25000) * 85))
            if blink then blink:setRotation(0) end
            if self._blinkMask then self._blinkMask:setVisible(false) end
        elseif ckr < 50000 then
            mark:setRotation(-(((ckr - 25000) / 25000) * 90 + 90))
            if blink then blink:setRotation(-85) end

            if self._blinkMask and not self._isLock then
                self._blinkMask:setVisible(true)
                self._blinkMask:stopAllActions()
                self._blinkMask:runAction(ax.RepeatForever:create(ax.FadeOut:create(0.5)))
            end
            local other = self._hud.skill4Button
            if other and other._blinkMask and not other._isLock then
                other._blinkMask:stopAllActions()
                other._blinkMask:runAction(ax.RepeatForever:create(ax.FadeOut:create(0.5)))
            end
        else
            mark:setRotation(-180)
            if blink then blink:setRotation(-180) end
        end
    end
end

function ActionButton:setGearType(gear)
    self._gearType = gear

    if self.gearSign then
        self.gearSign:removeFromParent()
        self.gearSign = nil
    end
    local icon = Util.sprite(string.format("gear_%02d.png", gear))
    if icon then
        icon:setAnchorPoint(ax.p(0.5, 0.5))
        icon:setScale(0.85)
        icon:setPosition(18, 18)
        self.node:addChild(icon, 5)
        self.gearIcon = icon
    end
end

local JoyStick = {}
JoyStick.__index = JoyStick

function JoyStick.create(hud)
    local self = setmetatable({}, JoyStick)
    self._hud = hud
    self.node = ax.Node:create()
    local bg = Util.sprite("JoyStickBg.png")
    if bg then
        bg:setAnchorPoint(ax.p(0, 0))
        bg:setPosition(28, 16)
        self.node:addChild(bg)
        local s = bg:getContentSize()
        self.bgW, self.bgH = s.width, s.height
        self.bg = bg
    else
        self.bgW, self.bgH = 0, 0
    end
    local knob = Util.sprite("JoyStick.png")
    if knob then

        knob:setAnchorPoint(ax.p(0, 0))
        self.knob = knob
        local ks = knob:getContentSize()
        self.knobW, self.knobH = ks.width, ks.height
        if bg then
            bg:addChild(knob)
        else
            self.node:addChild(knob)
        end
    end
    self:_resetKnob()
    self:_installTouch()
    hud.node:addChild(self.node, 90)
    return self
end

function JoyStick:_center()

    if self._layoutCx then
        return self._layoutCx, self._layoutCy
    end

    return 32 + self.bgW / 2, 32 + self.bgH / 2
end

function JoyStick:_defaultPos()

    return (self.bgW - (self.knobW or 0)) / 2, (self.bgH - (self.knobH or 0)) / 2
end

function JoyStick:_resetKnob()
    if self.knob then
        local dx, dy = self:_defaultPos()
        self.knob:setPosition(dx, dy)
    end
end

local DIR_TABLE = {
    right = { 1, 0 }, bottomRight = { 1, -1 }, bottom = { 0, -1 },
    bottomLeft = { -1, -1 }, left = { -1, 0 }, topRight = { 1, 1 },
    top = { 0, 1 }, topLeft = { -1, 1 },
}

function JoyStick:_directionFromDegrees(degrees)
    if degrees >= -22.5 and degrees <= 22.5 then return DIR_TABLE.right end
    if degrees > 22.5 and degrees < 67.5 then return DIR_TABLE.bottomRight end
    if degrees >= 67.5 and degrees <= 112.5 then return DIR_TABLE.bottom end
    if degrees > 112.5 and degrees < 157.5 then return DIR_TABLE.bottomLeft end
    if degrees >= 157.5 or degrees <= -157.5 then return DIR_TABLE.left end
    if degrees < -22.5 and degrees > -67.5 then return DIR_TABLE.topRight end
    if degrees >= -112.5 and degrees <= -67.5 then return DIR_TABLE.top end
    if degrees < -112.5 and degrees > -157.5 then return DIR_TABLE.topLeft end
    return DIR_TABLE.right
end

local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

function JoyStick:_handleTouch(loc)
    local cx, cy = self:_center()
    local dx, dy = loc.x - cx, loc.y - cy
    local angle = atan2(dy, dx)
    local degrees = -angle * 180 / math.pi
    local dir = self:_directionFromDegrees(degrees)
    local nx, ny = Util.normalize(dir[1], dir[2])

    local dist = math.sqrt(dx * dx + dy * dy) / (self._layoutScale or 1)
    if self.knob then
        local kx, ky = self:_defaultPos()
        if dist < 27.5 then
            self.knob:setPosition(kx + dir[1] * dist, ky + dir[2] * dist)
        else
            self.knob:setPosition(kx + dir[1] * 26.5, ky + dir[2] * 26.5)
        end
    end
    if not self._hud._isAllButtonLocked then
        self._hud._delegate:JoyStickUpdate({ x = nx, y = ny })
    end
end

function JoyStick:_installTouch()
    local listener = ax.EventListenerTouchOneByOne:create()
    listener:setSwallowTouches(true)
    local function inQuadrant(touch)
        local loc = touch:getLocation()

        if self._layoutCx then
            local r = math.max(self.bgW, self.bgH) * 0.75
                * (self._layoutScale or 1)
            local dx, dy = loc.x - self._layoutCx, loc.y - self._layoutCy
            return dx * dx + dy * dy <= r * r
        end
        return not (loc.x > W / 2 or loc.y > H / 2)
    end
    listener:registerScriptHandler(function(touch)
        if not inQuadrant(touch) then return false end
        self:_handleTouch(touch:getLocation())
        return true
    end, ax.Handler.EVENT_TOUCH_BEGAN)
    listener:registerScriptHandler(function(touch)
        self:_handleTouch(touch:getLocation())
    end, ax.Handler.EVENT_TOUCH_MOVED)
    local function release()
        self:_resetKnob()
        self._hud._delegate:JoyStickRelease()
    end
    listener:registerScriptHandler(release, ax.Handler.EVENT_TOUCH_ENDED)
    listener:registerScriptHandler(release, ax.Handler.EVENT_TOUCH_CANCELLED)
    self.node:getEventDispatcher():addEventListenerWithSceneGraphPriority(listener, self.node)
end

local HudLayer = {}
HudLayer.__index = HudLayer
HudLayer.ActionButton = ActionButton
HudLayer.JoyStick = JoyStick

function HudLayer.create(gameLayer)
    local self = setmetatable({}, HudLayer)
    self.node = ax.Node:create()
    self._delegate = gameLayer
    self._timeMs = 0
    self._cdTick = 0
    self._isAllButtonLocked = false
    self.ougisLayer = nil
    self._reportList = nil
    self._reportNodes = {}
    self._buffs = {}
    self._buffTick = 0
    self._icons = {}
    return self
end

function HudLayer:_addToBatch(node, z)

    if not self.uiBatch then
        self.uiBatch = ax.Node:create()
        self.node:addChild(self.uiBatch, 0)
    end
    self.uiBatch:addChild(node, z or 0)
end

function HudLayer:initHud(player)
    if self._hudBuilt then return end
    self._hudBuilt = true
    local GL = self._delegate
    local char = player._character

    local bg = Util.sprite("status_bar_bg.png")
    if bg then
        bg:setAnchorPoint(ax.p(0, 0))
        local s = bg:getContentSize()
        bg:setPosition(0, H - s.height)
        self:_addToBatch(bg, 0)

        self.statusBarBg = bg
    end

    local dial = Util.sprite("status_hpbar.png")
    if dial then
        dial:setPosition(53, H - 54)
        self.node:addChild(dial, 40)
        self.hpDial = dial
    end
    self.hpLabel = Util.bmLabel(tostring(math.floor(player._hp)), "asset/Font/1.fnt", 0.35)
    if self.hpLabel then
        self.hpLabel:setAnchorPoint(ax.p(0, 0))

        self.hpLabel:setPosition(3, H - 54)
        self.node:addChild(self.hpLabel, 5000)
    end

    local expSpr = Util.sprite("status_ckrbar.png")
    if expSpr then
        local pt = ax.ProgressTimer:create(expSpr)
        pt:setType(ax.PROGRESS_TIMER_TYPE_RADIAL)
        pt:setReverseDirection(true)
        pt:setPosition(54, H - 54)

        pt:setPercentage(0)
        self.node:addChild(pt, 50)
        self.expTimer = pt
    end
    self.expLabel = Util.bmLabel("0%", "asset/Font/1.fnt", 0.35)
    if self.expLabel then
        self.expLabel:setAnchorPoint(ax.p(0.5, 0))
        self.expLabel:setPosition(94, H - 54)
        self.node:addChild(self.expLabel, 5000)
    end
    local hpMark = Util.sprite("status_hpMark.png")
    if hpMark then
        hpMark:setAnchorPoint(ax.p(0, 0))
        hpMark:setPosition(54, H - 105)
        self.node:addChild(hpMark, 45)
        self.hpMark = hpMark
    end

    local function frameW(name)
        local w, _ = Util.frameSize(name)
        return w
    end
    self.attackButton = ActionButton.create(self, AB.NAttack, "n_attack.png", W - 60, 8)
    local s1w = frameW(char .. "_skill1.png")
    self.skill1Button = ActionButton.create(self, AB.SKILL1, char .. "_skill1.png", W - s1w - 64, 2)
    self.skill2Button = ActionButton.create(self, AB.SKILL2, char .. "_skill2.png", W - 95, 50)
    local atkH = self.attackButton.height
    self.skill3Button = ActionButton.create(self, AB.SKILL3, char .. "_skill3.png", W - 44, 8 + atkH + 8)
    local s4w = frameW(char .. "_skill4.png")
    local s4x = self.skill1Button.x - s4w - 8
    self.skill4Button = ActionButton.create(self, AB.OUGIS1, char .. "_skill4.png", s4x, 2)
    local s5w = frameW(char .. "_skill5.png")
    local s5x = s4x - s5w - 8
    self.skill5Button = ActionButton.create(self, AB.OUGIS2, char .. "_skill5.png", s5x, 2)

    local origSkill2 = { x = self.skill2Button.x, y = self.skill2Button.y }
    local origSkill3 = { x = self.skill3Button.x, y = self.skill3Button.y }
    local origSkill5 = { x = self.skill5Button.x, y = self.skill5Button.y }
    self._buttonLayout = ButtonLayout.load()
    ButtonLayout.applyToButton(self.attackButton, self._buttonLayout.attack, W, H)
    ButtonLayout.applyToButton(self.skill1Button, self._buttonLayout.skill1, W, H)
    ButtonLayout.applyToButton(self.skill2Button, self._buttonLayout.skill2, W, H)
    ButtonLayout.applyToButton(self.skill3Button, self._buttonLayout.skill3, W, H)
    ButtonLayout.applyToButton(self.skill4Button, self._buttonLayout.skill4, W, H)
    ButtonLayout.applyToButton(self.skill5Button, self._buttonLayout.skill5, W, H)
    self.skill1Button:setCD(player._sattackcoldDown[1] * 1000)
    if player._sattackisDouble[1] then
        self.skill1Button._isDoubleSkill = true
    end
    self.skill2Button:setCD(player._sattackcoldDown[2] * 1000)
    self.skill3Button:setCD(player._sattackcoldDown[3] * 1000)

    if char == "Kankuro" or char == "Chiyo" or char == "Kiba" then
        self.skill2Button:setLock()
    end
    if char == "Kiba" or char == "Chiyo" or char == "Lee" then
        self.skill3Button:setLock()
    end
    if player._level < 2 then
        self.skill4Button:setOugisMark()
    else
        self.skill4Button:setProgressMark()
    end
    if player._level < 4 then
        self.skill5Button:setOugisMark()
    else
        self.skill5Button:setProgressMark()
    end

    self.item1Button = ActionButton.create(self, AB.Item1, "item1.png", 8,
        origSkill3.y + self.skill3Button.height)
    self.item1Button:setCD(GL._isHardCoreGame and 5000 or 3000)
    self.item1Button._cost = "50"
    self.item2Button = ActionButton.create(self, AB.GearItem, "item2.png", W - 44,
        origSkill3.y + self.skill3Button.height + 8)
    self.item2Button:setCD(15000)
    self.item2Button.node:setVisible(false)
    self.item2Button._isLock = true
    local i3w = frameW("item3.png")
    self.item3Button = ActionButton.create(self, AB.GearItem, "item3.png", origSkill5.x - i3w - 8, 2)
    self.item3Button:setCD(15000)
    self.item3Button.node:setVisible(false)
    self.item3Button._isLock = true
    local i4w = frameW("item4.png")
    self.item4Button = ActionButton.create(self, AB.GearItem, "item4.png",
        origSkill2.x - i4w - 8, origSkill2.y)
    self.item4Button:setCD(15000)
    self.item4Button.node:setVisible(false)
    self.item4Button._isLock = true

    self:initGearButton(player)
    local pauseItem = Util.sprite("minimap_bg.png")
    if pauseItem then
        pauseItem:setAnchorPoint(ax.p(1, 1))
        pauseItem:setPosition(W, H)
        self.node:addChild(pauseItem, 100)
        Util.touchable(pauseItem, function()
            self._delegate:onPause()
        end)
        self.pauseButton = pauseItem
    end

    local killIcon = Util.sprite("kill_icon.png")
    if killIcon then
        killIcon:setAnchorPoint(ax.p(0, 1))
        killIcon:setPosition(W - 114, H - 46)
        self.node:addChild(killIcon, 5000)
        self.killIcon = killIcon
        local s = killIcon:getContentSize()
        self.killLabel = Util.bmLabel("0", "asset/Font/1.fnt", 0.26)
        if self.killLabel then
            self.killLabel:setAnchorPoint(ax.p(0, 1))
            self.killLabel:setPosition(W - 114 + s.width / 2 + 5, H - 56)
            self.node:addChild(self.killLabel, 5001)
        end
    end
    local deadIcon = Util.sprite("dead_icon.png")
    if deadIcon then
        deadIcon:setAnchorPoint(ax.p(0, 1))
        deadIcon:setPosition(W - 114 + 26, H - 47)
        self.node:addChild(deadIcon, 5000)
        self.deadIcon = deadIcon
        local s = deadIcon:getContentSize()
        self.deadLabel = Util.bmLabel("0", "asset/Font/1.fnt", 0.26)
        if self.deadLabel then
            self.deadLabel:setAnchorPoint(ax.p(0, 1))
            self.deadLabel:setPosition(W - 114 + 26 + s.width / 2 + 5, H - 56)
            self.node:addChild(self.deadLabel, 5001)
        end
    end

    local zhenying = GL.zhenying
    if zhenying > 0 then
        self.konoLabel = Util.bmLabel("0", "asset/Font/blue.fnt", 0.35)
        if self.konoLabel then
            self.konoLabel:setAnchorPoint(ax.p(1, 1))
            self.konoLabel:setPosition(W - 42, H - 46)
            self.node:addChild(self.konoLabel, 5000)
        end
        self.akaLabel = Util.bmLabel("0", "asset/Font/red.fnt", 0.35)
        if self.akaLabel then
            self.akaLabel:setAnchorPoint(ax.p(0, 1))
            self.akaLabel:setPosition(W - 32, H - 46)
            self.node:addChild(self.akaLabel, 5000)
        end
    else
        self.akaLabel = Util.bmLabel("0", "asset/Font/red.fnt", 0.35)
        if self.akaLabel then
            self.akaLabel:setAnchorPoint(ax.p(1, 1))
            self.akaLabel:setPosition(W - 42, H - 46)
            self.node:addChild(self.akaLabel, 5000)
        end
        self.konoLabel = Util.bmLabel("0", "asset/Font/blue.fnt", 0.35)
        if self.konoLabel then
            self.konoLabel:setAnchorPoint(ax.p(0, 1))
            self.konoLabel:setPosition(W - 32, H - 46)
            self.node:addChild(self.konoLabel, 5000)
        end
    end
    local sep = Util.bmLabel(":", "asset/Font/1.fnt", 0.5)
    if sep then
        sep:setAnchorPoint(ax.p(0.5, 1))
        sep:setPosition(W - 37, H - 44)
        self.node:addChild(sep, 5000)
        self.scoreSep = sep
    end

    self.coinLabel = Util.bmLabel("50", "asset/Font/arial.fnt", 1.0)
    if self.coinLabel then
        self.coinLabel:setAnchorPoint(ax.p(0, 0))
        self.coinLabel:setPosition(121, H - 61)
        self.node:addChild(self.coinLabel, 5000)
    end

    self.gameClockChip, self.gameClock =
        ModernUI.chippedText("00:00", 0.4, "00:00")
    if self.gameClockChip then
        self.gameClockChip:setPosition(W - 37, H - 79)
        self.node:addChild(self.gameClockChip, 5000)
    end

    self.miniLayer = ax.Node:create()
    self.miniLayer:setPosition(W - 112, H - 38)
    self.node:addChild(self.miniLayer, 500)
    if self._delegate and self._delegate.endless then

        self.miniLayer:setVisible(false)
        if self.pauseButton then self.pauseButton:setVisible(false) end
        if self.gameClockChip then self.gameClockChip:setVisible(false) end
        for _, n in ipairs({ self.killIcon, self.killLabel, self.deadIcon,
            self.deadLabel, self.konoLabel, self.akaLabel, self.scoreSep }) do
            if n then n:setPositionY(n:getPositionY() + 40) end
        end

        local pauseTap = ax.Node:create()
        pauseTap:setAnchorPoint(ax.p(1, 1))
        pauseTap:setPosition(W, H)
        pauseTap:setContentSize(ax.size(121, 36))
        self.node:addChild(pauseTap, 6001)
        Util.touchable(pauseTap, function() self._delegate:onPause() end)
        self.endlessPause = pauseTap
        local mins = self._delegate.endlessMinutes
        local txt = mins and string.format("%02d:00", mins) or "ENDLESS"

        self.endlessClockChip, self.endlessClock =
            ModernUI.chippedText(txt, 0.5, mins and "00:00" or nil)
        if self.endlessClockChip then
            self.endlessClockChip:setPosition(W / 2,
                H - 3 - self.endlessClockChip:getContentSize().height / 2)
            self.node:addChild(self.endlessClockChip, 6000)
        end
    end
    for _, tower in ipairs(GL._TowerArray or {}) do
        self:addTowerIcon(tower)
    end
    for _, hero in ipairs(GL._CharacterArray or {}) do
        self:addMapIcon(hero)
    end

    self.joyStick = JoyStick.create(self)
    if self._buttonLayout then
        ButtonLayout.applyToJoystick(self.joyStick,
            self._buttonLayout.analog, W, H)
    end

    self:updateGears()
    if GL.testing then
        self:_initTestingControls()
    end
    if GL.autoPlay then
        self:_initAutoPlayControls()
    end
end

function HudLayer:initGearButton(player)
    if self.gearButton then
        self.gearButton:removeFromParent()
        self.gearButton = nil
    end
    local btn = Util.sprite("HeroHead/" .. player._character .. ".png")
    if btn then
        local s = btn:getContentSize()
        btn:setAnchorPoint(ax.p(0, 0))
        btn:setPosition(0, H - s.height)
        self.node:addChild(btn, 100)
        Util.touchable(btn, function()

            if self._delegate and self._delegate.autoPlay then return end
            self._delegate:onGear()
        end)
        self.gearButton = btn

        if self._delegate and self._delegate.testing then
            self:_applyTestingStrip()
        end
    end
end

function HudLayer:update(dt)
    self._timeMs = self._timeMs + dt * 1000
    self._cdTick = self._cdTick + dt
    if self._cdTick >= 1.0 then
        self._cdTick = self._cdTick - 1.0
        for _, btn in ipairs({ self.skill1Button, self.skill2Button, self.skill3Button,
            self.skill4Button, self.skill5Button, self.item1Button, self.item2Button,
            self.item3Button, self.item4Button }) do
            if btn then btn:updateCDLabel() end
        end
        self:_tickBuffs()
    end
end

function HudLayer:refreshKillDeadLabels()
    local player = self._delegate and self._delegate.currentPlayer
    if not player then return end
    if self.deadLabel then
        self.deadLabel:setString(tostring(player._deadNum))
    end
    if self.killLabel then
        self.killLabel:setString(tostring(player._killNum))
    end
end

function HudLayer:setHPLose(percent)
    local player = self._delegate.currentPlayer
    if self.hpDial then
        self.hpDial:stopAllActions()
        self.hpDial:runAction(ax.RotateTo:create(0.2, -((1 - percent) * 180)))
    end
    if self.hpLabel and player then
        self.hpLabel:setString(tostring(math.floor(player._hp)))
    end
    self:refreshKillDeadLabels()
end

function HudLayer:setEXPLose()
    local player = self._delegate.currentPlayer
    if not player then return end
    local exp, lv = player._exp, player._level
    local percent
    if exp >= 2500 then
        percent = 100
    else
        percent = (exp - (lv - 1) * 500) / 500 * 100
        if percent > 100 then percent = 100 end
        if percent < 0 then percent = 0 end
    end
    if self.expTimer then
        self.expTimer:setPercentage((1 + percent / 100) * 50)
    end
    if self.expLabel then
        if exp >= 2500 then
            self.expLabel:setString("Max")
        else
            self.expLabel:setString(string.format("%d%%", math.floor(percent)))
        end
    end
end

function HudLayer:setCoin(amount)
    local player = self._delegate.currentPlayer
    if player then player:addCoin(amount) end
    if self.coinLabel and player then
        self.coinLabel:setString(tostring(math.floor(player._coin)))
    end
end

function HudLayer:offCoin(amount)
    local player = self._delegate.currentPlayer
    if not player then return false end
    if player._coin - amount < 0 then return false end
    player:minusCoin(amount)
    if self.coinLabel then
        self.coinLabel:setString(tostring(math.floor(player._coin)))
    end
    return true
end

function HudLayer:setGameClock(minute, second)
    if self.gameClock then
        self.gameClock:setString(string.format("%02d:%02d", minute, second))
    end
end

function HudLayer:updateTeamScore()
    local GL = self._delegate

    local mine = (GL.zhenying or 1) > 0 and "Konoha" or "Akatsuki"
    local theirs = mine == "Konoha" and "Akatsuki" or "Konoha"
    if self.konoLabel then
        self.konoLabel:setString(tostring(GL.teamKills[mine] or 0))
    end
    if self.akaLabel then
        self.akaLabel:setString(tostring(GL.teamKills[theirs] or 0))
    end
end

function HudLayer:getOugisEnable(isCKR2)
    local player = self._delegate and self._delegate.currentPlayer
    if not player then return false end
    if not isCKR2 then
        return player._ckr >= 15000
    end
    return player._ckr2 >= 25000
end

function HudLayer:updateProgressMark(player)

    local GL = self._delegate
    if not (GL and GL.testing) then
        if self.skill4Button then
            self.skill4Button:updateProgressMark(player._ckr, false)
        end
        if self.skill5Button then
            self.skill5Button:updateProgressMark(player._ckr2, true)
        end
    end
    self:setEXPLose()
end

function HudLayer:removeOugisMark(which)
    if which == 1 and self.skill4Button then
        self.skill4Button:removeOugisMark()
    elseif which == 2 and self.skill5Button then
        self.skill5Button:removeOugisMark()
    end
end

function HudLayer:refreshSkillCDs(player)
    if self.skill1Button then self.skill1Button:setCD(player._sattackcoldDown[1] * 1000) end
    if self.skill2Button then self.skill2Button:setCD(player._sattackcoldDown[2] * 1000) end
    if self.skill3Button then self.skill3Button:setCD(player._sattackcoldDown[3] * 1000) end
end

function HudLayer:refreshPlayerButtons(player)
    local char = player._character
    if self.skill1Button then self.skill1Button:setDisplayFrame(char .. "_skill1.png") end
    if self.skill2Button then self.skill2Button:setDisplayFrame(char .. "_skill2.png") end
    if self.skill3Button then self.skill3Button:setDisplayFrame(char .. "_skill3.png") end
    if self.skill4Button then self.skill4Button:setDisplayFrame(char .. "_skill4.png") end
    if self.skill5Button then self.skill5Button:setDisplayFrame(char .. "_skill5.png") end
    self:refreshSkillCDs(player)
    self:initGearButton(player)
end

function HudLayer:reapplyButtonLayout()
    if not self._hudBuilt then return false end
    self._buttonLayout = ButtonLayout.load()
    local layout = self._buttonLayout
    local function apply(btn, entry)
        if not btn then return end
        if entry then
            ButtonLayout.applyToButton(btn, entry, W, H)
        else
            ButtonLayout.resetButton(btn, btn._origX, btn._origY)
        end
        btn:_relayoutDecorations()
    end
    apply(self.attackButton, layout.attack)
    apply(self.skill1Button, layout.skill1)
    apply(self.skill2Button, layout.skill2)
    apply(self.skill3Button, layout.skill3)
    apply(self.skill4Button, layout.skill4)
    apply(self.skill5Button, layout.skill5)
    if self.joyStick then
        if layout.analog then
            ButtonLayout.applyToJoystick(self.joyStick, layout.analog, W, H)
        else
            ButtonLayout.resetJoystick(self.joyStick)
        end
    end
    return true
end

function HudLayer:updateGears()
    local player = self._delegate.currentPlayer
    if not player then return end

    if not self.gearSlots then
        self.gearSlots = {}
        local slotPos = { { 0, H - 92 }, { 35, H - 112 }, { 70, H - 92 } }
        for i = 1, 3 do
            local btn = ActionButton.create(self, AB.GearBtn, "gearbg.png",
                slotPos[i][1], slotPos[i][2])
            btn:setCD(15000)

            btn.node:setLocalZOrder(200)
            self.gearSlots[i] = btn
        end
    end
    local owned = player._gearArray or {}
    for i = 1, 3 do
        local btn = self.gearSlots[i]
        local g = owned[i]

        if btn and g ~= nil and btn._gearType ~= g then
            btn:setGearType(g)
        end
    end
    local function mapItem(btn, gear)
        if not btn then return end
        local has = false
        for _, g in ipairs(owned) do if g == gear then has = true break end end
        btn.node:setVisible(has)
        btn._isLock = not has
        if has then btn:setGearType(gear) end
    end
    mapItem(self.item2Button, GT.gear06)
    mapItem(self.item3Button, GT.gear00)
    mapItem(self.item4Button, GT.gear03)

    if self._delegate.autoPlay then self:_hideSpectatorButtons() end
end

function HudLayer:addTowerIcon(tower)
    if not self.miniLayer then return end
    local player = self._delegate.currentPlayer
    local frame = "tower_icon1.png"
    if player and tower._group ~= player._group then
        frame = "tower_icon2.png"
    end
    local spr = Util.sprite(frame)
    if not spr then return end
    spr:setAnchorPoint(ax.p(0.5, 0.5))
    spr:setPosition(math.floor(tower.x / 32), math.floor(tower.y / 32) * 5)
    self.miniLayer:addChild(spr, 500)
    tower._miniIcon = spr
end

function HudLayer:setTowerState(tower)
    if tower._miniIcon then
        local f = Util.frame("tower_icon3.png")
        if f then tower._miniIcon:setSpriteFrame(f) end
    end
end

function HudLayer:addMapIcon(unit)
    if not self.miniLayer then return end
    if unit._miniIcon then return end
    local player = self._delegate.currentPlayer
    local frame
    if unit._character == "Roshi" or unit._character == "Han" then
        frame = "guardian_icon.png"
    elseif unit._role == "Player" then
        frame = "player_icon.png"
    elseif player and unit._group == player._group then
        frame = "com_icon.png"
    else
        frame = "enemy_icon.png"
    end
    local spr = Util.sprite(frame)
    if not spr then return end
    spr:setAnchorPoint(ax.p(0.5, 0))
    self.miniLayer:addChild(spr, 500)
    unit._miniIcon = spr
    self:updateMapIcon(unit)
end

function HudLayer:updateMapIcon(unit)
    local spr = unit._miniIcon
    if not spr then return end
    spr:setPosition(math.floor(unit.x / 32), math.floor(unit.y / 32) * 5)
    local hidden = unit._actionState == ST.DEAD or not unit._isVisable
    spr:setVisible(not hidden)
end

function HudLayer:removeMapIcon(unit)
    if unit._miniIcon then
        unit._miniIcon:removeFromParent()
        unit._miniIcon = nil
    end
end

function HudLayer:onKaichang()
    local frames = {}
    for i = 1, 8 do
        local f = Util.frame(string.format("gameStart_%03d.png", i))
        if f then frames[#frames + 1] = f end
    end
    if #frames == 0 then return end
    local spr = ax.Sprite:createWithSpriteFrame(frames[1])
    spr:setAnchorPoint(ax.p(0.5, 0.5))
    spr:setPosition(W / 2 + 32, H / 2)
    self.node:addChild(spr, 5000)
    local anim = ax.Animation:createWithSpriteFrames(frames, 0.1)
    spr:runAction(ax.Animate:create(anim))
    self._kaichang = spr
end

function HudLayer:setEndlessClock(remain)
    if self.endlessClock then
        self.endlessClock:setString(string.format("%02d:%02d",
            math.floor(remain / 60), remain % 60))
    end
end

function HudLayer:onGameStart()
    if self._kaichang then
        self._kaichang:removeFromParent()
        self._kaichang = nil
    end
end

function HudLayer:setReport(name1, name2, slayerUnit, assistName)
    local function clean(n)
        if type(n) ~= "string" then return n end
        return (n:gsub("Flog$", ""))
    end
    name1, name2, assistName = clean(name1), clean(name2), clean(assistName)
    print("[ReEngine] report: " .. tostring(name1) .. " -> " .. tostring(name2))
    local entry = { name1 = name1, name2 = name2,
        kills = slayerUnit and slayerUnit._killNum or 0, displayed = false,
        assist = assistName }
    if not self._reportList then
        self._reportList = { entry }
        entry.displayed = true
        self:_createReport(entry, 1.0)
    else
        self._reportList[#self._reportList + 1] = entry
    end
end

function HudLayer:_setReportCache()
    if not self._reportList then return end
    for _, entry in ipairs(self._reportList) do
        if not entry.displayed then
            entry.displayed = true
            self:_createReport(entry, 1.1)
            if entry.name2 ~= "Tower" then
                local num2 = 0
                for _, e in ipairs(self._reportList) do
                    if e ~= entry and e.displayed
                        and e.name1 == entry.name1 and e.name2 ~= "Tower" then
                        num2 = num2 + 1
                    end
                end
                if num2 >= 1 then
                    self:_createSPCReport(entry.kills, num2)
                end
            end
            return
        end
    end
    self._reportList = nil
end

function HudLayer:_createReport(entry, scale)
    local parts = {}
    local function addAvatar(frameName)
        local spr = Util.sprite(frameName)
        if spr then parts[#parts + 1] = spr end
        return spr
    end
    local function addText(text)
        local label = ReportText.ttfLabel(text)
        if label then parts[#parts + 1] = label end
        return label
    end
    addAvatar(entry.name1 .. "_rp.png")
    addText(ReportText.displayName(entry.name1))

    if entry.name2 == "Tower" then
        addText(" " .. ReportText.destroyText() .. " ")

        addText(ReportText.displayName(entry.name2))
    else
        addText(" " .. ReportText.slainText() .. " ")
        addText(ReportText.displayName(entry.name2))
        addAvatar(entry.name2 .. "_rp.png")
    end
    local totalW = 0
    for _, spr in ipairs(parts) do
        totalW = totalW + spr:getContentSize().width
    end
    local node = ax.Node:create()
    node:setPosition(W / 2 - totalW / 2, H - 80)
    node:setScale(scale or 1.0)
    local x = 0
    local killerAvatarH = 0
    for i, spr in ipairs(parts) do
        spr:setAnchorPoint(ax.p(0, 0.5))
        spr:setPosition(x, 0)
        node:addChild(spr)
        if i == 1 then killerAvatarH = spr:getContentSize().height end
        x = x + spr:getContentSize().width
    end

    if entry.name2 ~= "Tower" and entry.assist then
        local aspr = Util.sprite(entry.assist .. "_rp.png")
        if aspr then
            local gap = 4
            aspr:setAnchorPoint(ax.p(0, 0.5))
            aspr:setPosition(0,
                -(killerAvatarH / 2 + gap + aspr:getContentSize().height / 2))
            node:addChild(aspr)
        end
    end
    self.node:addChild(node, 500)
    self._reportNodes[node] = true
    local grow = ax.ScaleBy:create(0.2, 1.0)
    node:runAction(ax.Sequence:create({
        grow, grow:reverse(),
        ax.DelayTime:create(2.0),
        ax.CallFunc:create(function()
            self._reportNodes[node] = nil
            node:removeFromParent()
            self:_setReportCache()
        end),
    }))
end

function HudLayer:clearReports()
    self._reportList = nil
    for node in pairs(self._reportNodes or {}) do
        node:stopAllActions()
        if node.unscheduleUpdate then node:unscheduleUpdate() end
    end
    self._reportNodes = {}
end

local MONSTERKILL_SHAKE = {
    duration = 1.15,
    hold = 0.75,
    ampX = 7,
    ampY = 5,
    rot = 4,
    scale = 0.07,
}
HudLayer.MONSTERKILL_SHAKE = MONSTERKILL_SHAKE

function HudLayer:_createSPCReport(kills, num)
    local frame, sound
    if num == 1 then
        if kills < 10 then frame, sound = "DoubleKill_rpf.png", "kill2_1.mp3"
        elseif kills < 20 then frame, sound = "KillingSpree_rpf.png", "kill2_2.mp3"
        elseif kills < 30 then frame, sound = "Unstoppable_rpf.png", "kill2_3.mp3"
        else frame, sound = "Godlike_rpf.png", "kill2_4.mp3" end
    elseif num == 2 then
        if kills < 10 then frame, sound = "TripeKill_rpf.png", "kill3_1.mp3"
        elseif kills < 20 then frame, sound = "Domination_rpf.png", "kill3_2.mp3"
        elseif kills < 30 then frame, sound = "Rampage_rpf.png", "kill3_3.mp3"
        else frame, sound = "Holyshit_rpf.png", "kill3_4.mp3" end
    else
        frame, sound = "MonsterKill_rpf.png", "kill4.mp3"
    end
    local spr = Util.sprite(frame)
    if not spr then return end
    spr._spcFrame, spr._spcNum = frame, num
    self._spcSprite = spr
    if num == 1 then
        spr:setPosition(W / 2, H - 115)
        spr:runAction(ax.Spawn:create({
            ax.FadeIn:create(0.8),
            ax.MoveBy:create(0.8, ax.p(0, 10)),
        }))
    elseif num >= 3 then

        local S = MONSTERKILL_SHAKE
        local homeX, homeY = W / 2, H - 105
        spr:setPosition(homeX, homeY)
        spr:setScale(2.0)
        local t = 0
        local function roll() return math.random() * 2 - 1 end
        spr:scheduleUpdateWithPriorityLua(function(dt)
            t = t + (dt or 0)
            local entrance = t >= 0.8 and 1.0 or (2.0 - t / 0.8)
            if t >= S.duration then
                spr:setPosition(homeX, homeY)
                spr:setRotation(0)
                spr:setScale(1.0)
                spr:unscheduleUpdate()
                return
            end

            local k = 1
            if t > S.hold then
                local p = (t - S.hold) / (S.duration - S.hold)
                k = (1 - p) * (1 - p) * (1 + 2 * p)
            end
            spr:setPosition(homeX + roll() * S.ampX * k,
                homeY + roll() * S.ampY * k)
            spr:setRotation(roll() * S.rot * k)
            spr:setScale(entrance * (1 + roll() * S.scale * k))
        end, 0)
    else
        spr:setPosition(W / 2, H - 105)
        spr:setScale(2.0)
        spr:runAction(ax.ScaleTo:create(0.8, 1.0))
    end
    self.node:addChild(spr, 500)
    self._reportNodes[spr] = true
    spr:runAction(ax.Sequence:create({
        ax.DelayTime:create(1.6),
        ax.CallFunc:create(function()
            self._reportNodes[spr] = nil
            spr:removeFromParent()
        end),
    }))
    if KTools.isVoice() then
        Audio.playEffect("asset/Audio/Menu/" .. sound)
    end
end

function HudLayer:setBuffDisplay(buffName, duration)

    if self._delegate and self._delegate.testing then return end
    local player = self._delegate.currentPlayer
    if not player then return end
    local frame = string.format("%s_%s.png", player._character, buffName)
    local spr = Util.sprite(frame)
    if not spr then return end
    local idx = #self._buffs + 1
    local baseY = self.item1Button and (self.item1Button.y + 76) or 76
    spr:setAnchorPoint(ax.p(0, 0))
    spr:setPosition(8, baseY - 28 * (idx - 1))
    self.node:addChild(spr, 500)
    local label = Util.bmLabel(tostring(math.floor(duration)), "asset/Font/1.fnt", 0.35)
    if label then
        label:setPosition(5, 5)
        spr:addChild(label)
    end
    self._buffs[idx] = { sprite = spr, label = label, remain = duration, stayTime = duration }
end

function HudLayer:_tickBuffs()
    for i = #self._buffs, 1, -1 do
        local b = self._buffs[i]
        b.remain = b.remain - 1
        if b.label then
            b.label:setString(tostring(math.max(0, math.floor(b.remain))))
        end
        if b.remain <= 0 then
            b.sprite:removeFromParent()
            table.remove(self._buffs, i)
        elseif b.remain == 3 then

            b.sprite:runAction(ax.RepeatForever:create(ax.FadeOut:create(0.5)))
        end
    end
end

function HudLayer:setOugis(character, group)
    if self.ougisLayer then return end
    local GL = self._delegate

    local children = self.node:getChildren()
    for _, child in ipairs(children) do
        child:pause()
    end
    local layer = ax.Node:create()
    layer:setPosition(0, 0)
    self.ougisLayer = layer
    local zhenying = GL.zhenying
    local ownGroup
    if zhenying > 0 then
        ownGroup = (group == "Konoha")
    else
        ownGroup = (group == "Akatsuki")
    end
    local function travel(node, fromX, fromY, toX, toY, dur)
        node:setPosition(fromX, fromY)
        node:runAction(ax.MoveTo:create(dur or 0.3, ax.p(toX, toY)))
        layer:addChild(node)
        return node
    end
    if ownGroup then
        local bgSpr = Util.sprite("CutBg.png")
        if bgSpr then
            bgSpr:setAnchorPoint(ax.p(0, 0))
            travel(bgSpr, -48, 0, 0, 0)
        end
        local lineFrames = {}
        for i = 1, 8 do
            local f = Util.frame(string.format("CutLine_%02d.png", i))
            if f then lineFrames[#lineFrames + 1] = f end
        end
        if #lineFrames > 0 then
            local line = ax.Sprite:createWithSpriteFrame(lineFrames[1])
            line:setAnchorPoint(ax.p(0, 0))
            local anim = ax.Animation:createWithSpriteFrames(lineFrames, 0.1)
            line:runAction(ax.Animate:create(anim))
            travel(line, -48, 0, 0, 0)
        end
        local up = Util.sprite("CutLineUP.png")
        if up then
            up:setAnchorPoint(ax.p(0, 0))
            travel(up, -48, 2, -1, 1)
        end
        local cutIn = Util.sprite("Ougis/" .. character._character .. ".png")
        if cutIn then
            cutIn:setAnchorPoint(ax.p(0, 0))
            travel(cutIn, -200, 10, 0, 10)
        end
        local down = Util.sprite("CutLineDown.png")
        if down then
            down:setAnchorPoint(ax.p(0, 0))
            travel(down, -48, 0, 0, 0)
        end
    else
        local bgSpr = Util.sprite("CutBg2.png")
        if bgSpr then
            bgSpr:setAnchorPoint(ax.p(1, 0.5))
            bgSpr:setFlippedX(true)
            local s = bgSpr:getContentSize()
            travel(bgSpr, W + 48, H / 2, W, H / 2)
            local cutIn = Util.sprite("Ougis/" .. character._character .. ".png")
            if cutIn then
                cutIn:setAnchorPoint(ax.p(1, 0))
                travel(cutIn, W + 200, H / 2 + 10 - s.height / 2, W, H / 2 + 10 - s.height / 2)
            end
        end
    end

    local parent = self.node:getParent()
    if parent then
        parent:addChild(layer, Defines.GlTag)
    else
        self.node:addChild(layer, -100)
    end

    local seq = ax.Sequence:create({
        ax.DelayTime:create(1.0),
        ax.CallFunc:create(function() self:removeOugis() end),
    })
    layer:runAction(seq)
end

function HudLayer:removeOugis()
    if self.ougisLayer then
        self.ougisLayer:removeFromParent()
        self.ougisLayer = nil
    end
    local children = self.node:getChildren()
    for _, child in ipairs(children) do
        child:resume()
    end
    self._delegate:removeOugis()
end

function HudLayer:_applyTestingStrip()
    local function hide(node) if node then node:setVisible(false) end end
    hide(self.statusBarBg)
    hide(self.hpDial)
    hide(self.hpMark)
    hide(self.expTimer)
    hide(self.pauseButton)
    hide(self.gearButton)
    hide(self.hpLabel)
    hide(self.expLabel)
    hide(self.coinLabel)
    hide(self.killLabel)
    hide(self.deadLabel)
    hide(self.konoLabel)
    hide(self.akaLabel)
    hide(self.scoreSep)
    hide(self.killIcon)
    hide(self.deadIcon)
    hide(self.gameClockChip)
    hide(self.miniLayer)

    for _, slot in ipairs(self.gearSlots or {}) do
        if slot.node then slot.node:setVisible(false) end
        if slot.markSprite then slot.markSprite:setVisible(false) end

        if slot.gearSign then slot.gearSign:setVisible(false) end
        slot._isLock = true
    end
    for _, btn in ipairs({ self.item1Button, self.item2Button,
        self.item3Button, self.item4Button }) do
        if btn then
            if btn.node then btn.node:setVisible(false) end
            if btn.markSprite then btn.markSprite:setVisible(false) end
            btn._isLock = true
        end
    end

    for _, btn in ipairs({ self.skill4Button, self.skill5Button }) do
        if btn then
            hide(btn._progressClipper)
            hide(btn._progressPoint)
            hide(btn._blinkMask)

            if btn._isOugisLocked then
                if btn._levelLockSprite then
                    btn._levelLockSprite:setVisible(true)
                end
                if btn.lockLabel then btn.lockLabel:setVisible(true) end
            end
        end
    end
end

function HudLayer:_initTestingControls()
    local GL = self._delegate
    self:_applyTestingStrip()

    local news = Util.sprite("news_btn.png")
    if news then
        news:setPosition(W - 24, H - 24)
        self.node:addChild(news, 6000)
        self._newsButton = news
        Util.touchable(news, function()
            Audio.playEffect("asset/Audio/Menu/confirm.ogg")
            GL.testingStay = not GL.testingStay
            if self._npcLabel then
                self._npcLabel:setString(GL.testingStay
                    and "NPC Mode: Stay" or "NPC Mode: AI")
            end
            self:_applyTestingStay()
        end)
    end

    local label = Util.bmLabel(GL.testingStay
        and "NPC Mode: Stay" or "NPC Mode: AI", "asset/Font/1.fnt", 0.45)
    if label then
        label:setAnchorPoint(ax.p(1, 0.5))
        label:setPosition(W - 50, H - 24)
        self.node:addChild(label, 6000)
        self._npcLabel = label
    end

    local ret = Util.sprite("return_btn.png")
    if ret then
        ret:setPosition(W - 42, H - 64)
        self.node:addChild(ret, 6000)
        self._returnButton = ret
        Util.touchable(ret, function() GL:onPause() end)
    end
    self:_applyTestingStay()
end

function HudLayer:_hideSpectatorButtons()
    for _, btn in ipairs({ self.attackButton, self.skill1Button,
        self.skill2Button, self.skill3Button, self.skill4Button,
        self.skill5Button, self.item1Button, self.item2Button,
        self.item3Button, self.item4Button }) do
        if btn then
            btn.node:setVisible(false)
            if btn.markSprite then btn.markSprite:setVisible(false) end
            if btn._buffLockSprite then btn._buffLockSprite:setVisible(false) end
            if btn._levelLockSprite then btn._levelLockSprite:setVisible(false) end
            if btn.lockLabel then btn.lockLabel:setVisible(false) end
            if btn._progressClipper then btn._progressClipper:setVisible(false) end
            if btn._progressPoint then btn._progressPoint:setVisible(false) end
            if btn._blinkMask then btn._blinkMask:setVisible(false) end
        end
    end
end

function HudLayer:_initAutoPlayControls()
    for _, btn in ipairs({ self.attackButton, self.skill1Button,
        self.skill2Button, self.skill3Button, self.skill4Button,
        self.skill5Button, self.item1Button, self.item2Button,
        self.item3Button, self.item4Button }) do
        if btn then btn._isLock = true end
    end
    for _, slot in ipairs(self.gearSlots or {}) do
        slot._isLock = true
    end
    if self.joyStick and self.joyStick.node then
        self.joyStick.node:setVisible(false)
    end
    self:_hideSpectatorButtons()
end

function HudLayer:_applyTestingStay()
    local GL = self._delegate
    local dummy = GL.testingDummy
    if not dummy then return end
    if GL.testingStay then
        dummy:unschedule("setAI")
        dummy._isAI = false
        dummy._testingImmortal = true

        for _, u in ipairs(GL._allUnits or {}) do
            if u._hpBar then u._hpBar.node:setVisible(false) end
        end
    else

        for _, u in ipairs(GL._allUnits or {}) do
            if u._hpBar then u._hpBar.node:setVisible(true) end
        end
        local player = GL.currentPlayer
        if player then
            player._hp = player._maxHP
            if player._hpBar then player._hpBar:loseHP(1.0) end
        end
        dummy._testingImmortal = false
        dummy._hp = dummy._maxHP
        if dummy._hpBar then dummy._hpBar:loseHP(1.0) end
        dummy:doAI()
    end

end

ReEngineApplyButtonLayout = function()
    local GameLayer = package.loaded["game.GameLayer"]
    local game = GameLayer and GameLayer.lastInstance
    if game and game.hud and game.hud.reapplyButtonLayout then
        local ok, applied = pcall(function()
            return game.hud:reapplyButtonLayout()
        end)
        if ok then return applied and true or false end
        print("[ReEngine] WARNING ReEngineApplyButtonLayout: "
            .. tostring(applied))
    end
    return false
end

return HudLayer
