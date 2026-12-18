-- Shared Persona-style visuals for the gear shop and battle result.
local Util = require "game.util"
local MenuText = require "game.MenuText"
local Transitions = require "game.Transitions"
local Paths = require "game.Paths"

local UI = {}

UI.RED = { 0.90, 0.02, 0.10, 1 }
UI.RED_DIM = { 0.55, 0.02, 0.07, 1 }
UI.PANEL = { 0.08, 0.08, 0.11, 0.92 }
UI.PANEL_SOFT = { 0.13, 0.13, 0.17, 0.88 }
UI.GOLD = { 1, 0.82, 0.24, 1 }
UI.WHITE = { 1, 1, 1, 1 }
UI.DIM = { 0.78, 0.78, 0.82, 1 }

UI.TEXT_WHITE = nil
local function textColor(c)
    return ax.c4b(math.floor(c[1] * 255 + 0.5),
        math.floor(c[2] * 255 + 0.5),
        math.floor(c[3] * 255 + 0.5),
        math.floor((c[4] or 1) * 255 + 0.5))
end
UI.textColor = textColor

local function c4f(c)
    return ax.c4f(c[1], c[2], c[3], c[4] or 1)
end
UI.c4f = c4f

function UI.holder(parent, x, y, w, h, z)
    local node = ax.Node:create()
    node:setAnchorPoint(ax.p(0, 0))
    node:setPosition(x, y)
    node:setContentSize(ax.size(w, h))
    if parent then parent:addChild(node, z or 0) end
    return node
end

function UI.rect(parent, x, y, w, h, color, z)
    local d = ax.DrawNode:create()
    d:drawSolidRect(ax.p(0, 0), ax.p(w, h), c4f(color))
    d:setPosition(x, y)
    d:setContentSize(ax.size(w, h))
    if parent then parent:addChild(d, z or 0) end
    return d
end

function UI.ribbon(parent, x, y, w, h, slant, color, z)
    slant = slant or 12
    local d = ax.DrawNode:create()

    if math.abs(slant) >= 0.5 and h > 0 then
        local a = (color[4] or 1) * 0.42
        if a > 0.01 then
            local fringe = c4f({ color[1], color[2], color[3], a })
            d:setLineWidth(1.7)
            d:drawLine(ax.p(0, 0), ax.p(slant, h), fringe)
            d:drawLine(ax.p(w, 0), ax.p(w + slant, h), fringe)
        end
    end

    local rows = math.max(1, math.ceil(math.abs(slant) / 0.34),
        math.ceil(h / 3))
    if rows > 72 then rows = 72 end
    for i = 0, rows - 1 do
        local y0 = i * h / rows
        local y1 = (i + 1) * h / rows
        local off = slant * (y0 + y1) / 2 / h
        d:drawSolidRect(ax.p(off, y0), ax.p(off + w, y1), c4f(color))
    end
    d:setPosition(x, y)
    d:setContentSize(ax.size(w + slant, h))
    if parent then parent:addChild(d, z or 0) end
    return d
end

function UI.ribbonCenterX(w, slant)
    return w / 2 + (slant or 12) / 2
end

function UI.halftone(parent, x, y, w, h, color, z, flip)
    local d = ax.DrawNode:create()
    local gap = 13
    local cols = math.floor(w / gap)
    local rows = math.floor(h / gap)
    for r = 0, rows - 1 do
        for c = 0, cols - 1 do
            local t = flip and (c / math.max(1, cols - 1))
                or (1 - c / math.max(1, cols - 1))
            local rad = 0.6 + 1.7 * t * (r / math.max(1, rows - 1))
            if rad > 0.75 then
                local cx = c * gap + gap / 2 + (r % 2) * gap / 2
                local cy = r * gap + gap / 2
                d:drawSolidRect(ax.p(cx - rad, cy - rad),
                    ax.p(cx + rad, cy + rad), c4f(color))
            end
        end
    end
    d:setPosition(x, y)
    if parent then parent:addChild(d, z or 0) end
    return d
end

function UI.slashBand(parent, cx, cy, length, thick, angle, color, z)
    local d = ax.DrawNode:create()
    d:drawSolidRect(ax.p(-thick / 2, -length / 2),
        ax.p(thick / 2, length / 2), c4f(color))
    d:setAnchorPoint(ax.p(0.5, 0.5))
    d:setPosition(cx, cy)

    d:setRotation(-(angle or 14))
    if parent then parent:addChild(d, z or 0) end
    return d
end

function UI.scrim(parent, W, H, z)
    local node = UI.holder(parent, 0, 0, W, H, z or 1)
    local dim = ax.LayerColor:create(ax.c4b(4, 2, 6, 172))
    dim:setContentSize(ax.size(W, H))
    dim:setPosition(0, 0)
    node:addChild(dim, 0)

    local grad = ax.DrawNode:create()
    local gw = W * 0.62
    for i = 0, 31 do
        local a = 0.24 * (1 - i / 32) ^ 1.6
        grad:drawSolidRect(ax.p(gw * i / 32, 0),
            ax.p(gw * (i + 1) / 32, H), ax.c4f(0.35, 0.01, 0.04, a))
    end
    node:addChild(grad, 1)
    return node
end

UI.FONT_BRUSH = Paths.get("Font", "LeviBrush.ttf")
UI.FONT_TITLE = Paths.get("Font", "Minaisgone.ttf")

function UI.label(text, size, color, fontPath)
    local lab = MenuText.ttfLabel(text or "", size or 14, fontPath)
    if lab and color then lab:setTextColor(textColor(color)) end
    return lab
end

function UI.fitLabel(text, size, maxW, color, fontPath)
    local s = size
    local lab = UI.label(text, s, color, fontPath)
    while lab and s > 8
        and lab:getContentSize().width > maxW do
        s = s - 1
        lab = UI.label(text, s, color, fontPath)
    end
    return lab, s
end

function UI.place(parent, lab, x, y, anchorX, anchorY, z)
    if not lab then return nil end
    lab:setAnchorPoint(ax.p(anchorX or 0, anchorY or 0.5))
    lab:setPosition(x, y)
    if parent then parent:addChild(lab, z or 0) end
    return lab
end

function UI.title(parent, text, x, topY, size, fontPath, z)
    local holder = UI.holder(parent, x, topY - size - 16,
        320, size + 16, z or 10)
    local lab = UI.label(text, size, UI.WHITE, fontPath)
    UI.place(holder, lab, 0, size + 14, 0, 1, 1)
    local w = lab and lab:getContentSize().width or 160
    local slash = ax.DrawNode:create()
    slash:drawSolidRect(ax.p(0, -2.5), ax.p(w * 0.92, 2.5),
        c4f(UI.RED))
    slash:setAnchorPoint(ax.p(0, 0.5))
    slash:setPosition(2, 4)
    slash:setRotation(-3)
    holder:addChild(slash, 0)
    return holder, lab, slash
end

function UI.enter(node, delay, dx, dy, dur)
    if not node then return nil end
    local final = node._transitionFinal or node:getOpacity()
    node._transitionFinal = final
    local x, y = node:getPositionX(), node:getPositionY()
    return Transitions.tween(node, dur or 0.38, function(e)
        Transitions.cascade(node)
        node:setOpacity(math.floor(final * e + 0.5))
        node:setPosition(x + (dx or 0) * (1 - e),
            y + (dy or 0) * (1 - e))
    end, { delay = delay or 0 })
end

function UI.sweep(node, delay, dur)
    if not node then return nil end
    return Transitions.tween(node, dur or 0.42, function(e)
        node:setScaleX(math.max(0.001, e))
    end, { delay = delay or 0 })
end

function UI.pop(node, delay, from, dur)
    if not node then return nil end
    from = from or 1.35
    return Transitions.tween(node, dur or 0.34, function(e)
        local s = from + (1 - from) * e
        node:setScale(s)
    end, { delay = delay or 0 })
end

function UI.countTo(label, from, to, dur, format, delay)
    if not label then return nil end
    format = format or function(n) return tostring(math.floor(n)) end
    return Transitions.tween(label, dur or 0.7, function(e)
        label:setString(format(from + (to - from) * e))
    end, { delay = delay or 0 })
end

function UI.shake(node)
    if not node or node._shaking then return end
    node._shaking = true
    local x = node:getPositionX()
    Transitions.tween(node, 0.32, function(e, raw)
        local amp = 5 * (1 - raw)
        node:setPositionX(x + math.sin(raw * math.pi * 4) * amp)
    end, { ease = function(p) return p end,
        onDone = function()
            node:setPositionX(x)
            node._shaking = false
        end })
end

function UI.confirmSweep(parent, W, H, onDone)
    local band = UI.slashBand(parent, -60, H / 2, H * 1.7, 46,
        14, UI.RED, 900)
    Transitions.cascade(band)
    return Transitions.tween(band, 0.30, function(e)
        band:setPositionX(-60 + (W + 120) * e)
        band:setOpacity(math.floor(235 * (1 - e * e) + 0.5))
    end, { ease = Transitions.easeInOut, onDone = onDone })
end

function UI.ribbonButton(parent, x, y, w, h, text, fn, opts)
    opts = opts or {}
    local slant = opts.slant or 14
    local holder = UI.holder(parent, x, y, w + slant, h, opts.z or 20)
    local inner = ax.Node:create()
    inner:setAnchorPoint(ax.p(0.5, 0.5))
    inner:setPosition((w + slant) / 2, h / 2)
    holder:addChild(inner, 0)
    local bgHolder = UI.holder(inner, -(w + slant) / 2, -h / 2,
        w + slant, h, 0)
    local bg = UI.ribbon(bgHolder, 0, 0, w, h, slant,
        opts.color or UI.RED, 0)
    local lab = UI.fitLabel(text, opts.size or 16, w - 18,
        opts.textColor or UI.WHITE, opts.font)
    UI.place(inner, lab, 0, 0, 0.5, 0.5, 1)
    holder._label = lab
    holder._bg = bg
    holder._enabled = true
    holder._color = opts.color or UI.RED

    local function redrawBg(color)
        if holder._bg then holder._bg:removeFromParent() end
        holder._bg = UI.ribbon(bgHolder, 0, 0, w, h, slant, color, 0)
    end
    function holder:_setColor(color)
        self._color = color
        redrawBg(color)
    end
    function holder:_setLabel(newText, color, size)
        if self._label then self._label:removeFromParent() end
        self._label = UI.fitLabel(newText, size or opts.size or 16,
            w - 18, color or opts.textColor or UI.WHITE, opts.font)
        UI.place(inner, self._label, 0, 0, 0.5, 0.5, 1)
    end
    function holder:_setEnabled(on)
        self._enabled = on and true or false
        Transitions.cascade(holder)
        holder:setOpacity(on and 255 or 150)
    end

    local down = false
    local function inside(touch)
        local p = holder:convertToNodeSpace(touch:getLocation())
        return p.x >= 0 and p.y >= 0
            and p.x <= w + slant and p.y <= h
    end
    local function setDown(v)
        if down == v then return end
        down = v
        inner:setScale(v and 0.96 or 1)
    end
    local listener = ax.EventListenerTouchOneByOne:create()
    listener:setSwallowTouches(true)
    listener:registerScriptHandler(function(touch)
        if not inside(touch) then return false end
        setDown(true)
        return true
    end, ax.Handler.EVENT_TOUCH_BEGAN)
    listener:registerScriptHandler(function(touch)
        setDown(inside(touch))
    end, ax.Handler.EVENT_TOUCH_MOVED)
    listener:registerScriptHandler(function(touch)
        local hit = inside(touch)
        setDown(false)
        if hit and fn then fn(holder) end
    end, ax.Handler.EVENT_TOUCH_ENDED)
    listener:registerScriptHandler(function()
        setDown(false)
    end, ax.Handler.EVENT_TOUCH_CANCELLED)
    holder:getEventDispatcher()
        :addEventListenerWithSceneGraphPriority(listener, holder)
    return holder
end

function UI.comma(n)
    local s = tostring(math.floor(n or 0))
    local sign = ""
    if s:sub(1, 1) == "-" then sign, s = "-", s:sub(2) end
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return sign .. (out:gsub("^,", ""))
end

return UI
