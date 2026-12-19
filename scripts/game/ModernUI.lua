-- Skin for the screens this rebuild added (panels and buttons).
local Util = require "game.util"
local Paths = require "game.Paths"

local ModernUI = {}

local SS = 4

local STYLES = {
    panel                  = { pad = 9, cap = 23 },
    button                 = { pad = 5, cap = 15 },
    button_pressed         = { pad = 5, cap = 15 },
    button_primary         = { pad = 5, cap = 15 },
    button_primary_pressed = { pad = 5, cap = 15 },
    frame                  = { pad = 5, cap = 15 },
}

local warned = {}

local styleCache = {}
local function stylePath(name)
    local hit = styleCache[name]
    if hit then return hit.rel end
    local rel = Paths.get("Panel", name .. ".png")
    if Util.fileExists(rel) then return rel end
    if not warned[name] then
        warned[name] = true
        print("[ReEngine] WARNING modern UI art missing: " .. rel
            .. " - drawing the old square box instead")
    end
    return nil
end

local function squareBox(w, h, fill)
    local bg = ax.DrawNode:create()
    if fill then
        bg:drawSolidRect(ax.p(0, 0), ax.p(w, h), fill)
    end
    bg:drawRect(ax.p(0, 0), ax.p(w, h), ax.c4f(1.0, 0.85, 0.2, 1.0))
    return bg
end

function ModernUI.shape(name, w, h)
    local st = STYLES[name]
    local rel = st and stylePath(name)
    if not rel then
        return squareBox(w, h, name ~= "frame"
            and ax.c4f(0.08, 0.08, 0.12, 1.0) or nil)
    end
    local hit = styleCache[name]
    if not hit then
        local probe = Util.imageSprite(rel)
        if not probe then return squareBox(w, h, ax.c4f(0.08, 0.08, 0.12, 1.0)) end
        hit = { rel = rel, src = probe:getContentSize().width / SS }
        styleCache[name] = hit
    end
    local src = hit.src
    local pad, cap = st.pad, st.cap
    local tw, th = w + 2 * pad, h + 2 * pad
    local function segs(dst)
        return {
            { 0, cap, 0, cap },
            { cap, src - cap, cap, dst - cap },
            { src - cap, src, dst - cap, dst },
        }
    end
    local node = ax.Node:create()
    node:setContentSize(ax.size(w, h))
    for _, xs in ipairs(segs(tw)) do
        for _, ys in ipairs(segs(th)) do
            local dw, dh = xs[4] - xs[3], ys[4] - ys[3]
            if dw > 0 and dh > 0 then
                local spr = Util.imageSprite(rel)
                if spr then

                    spr:setTextureRect(ax.rect(xs[1] * SS, ys[1] * SS,
                        (xs[2] - xs[1]) * SS, (ys[2] - ys[1]) * SS))
                    spr:setAnchorPoint(ax.p(0, 0))
                    spr:setScaleX(dw / ((xs[2] - xs[1]) * SS))
                    spr:setScaleY(dh / ((ys[2] - ys[1]) * SS))
                    spr:setPosition(xs[3] - pad, th - ys[4] - pad)
                    node:addChild(spr, 0)
                end
            end
        end
    end
    return node
end

function ModernUI.panel(w, h)
    return ModernUI.shape("panel", w, h)
end

function ModernUI.frame(w, h)
    return ModernUI.shape("frame", w, h)
end

function ModernUI.chippedText(text, scale, measure)
    scale = scale or 0.4
    local lab = Util.bmLabel(measure or text, "asset/Font/1.fnt", scale)
    if not lab then return nil end
    local s = lab:getContentSize()
    local boxH = s.height * scale

    local glyphH = boxH * 36 / 45
    local w, h = s.width * scale + 18, glyphH + 7
    if measure and measure ~= text then lab:setString(text) end
    local holder = ax.Node:create()
    holder:setAnchorPoint(ax.p(0.5, 0.5))
    holder:setContentSize(ax.size(w, h))
    local chip = ModernUI.shape("button", w, h)
    chip:setPosition(0, 0)
    holder:addChild(chip, 0)
    lab:setAnchorPoint(ax.p(0.5, 0.5))
    lab:setPosition(w / 2, h / 2)
    holder:addChild(lab, 1)
    return holder, lab
end

function ModernUI.button(parent, cx, cy, w, h, text, fn, opts)
    opts = opts or {}
    local holder = ax.Node:create()
    holder:setAnchorPoint(ax.p(0.5, 0.5))
    holder:setPosition(cx, cy)
    holder:setContentSize(ax.size(w, h))
    parent:addChild(holder, 5)

    local inner = ax.Node:create()
    inner:setPosition(w / 2, h / 2)
    holder:addChild(inner, 0)
    local normal = ModernUI.shape(
        opts.primary and "button_primary" or "button", w, h)
    normal:setPosition(-w / 2, -h / 2)
    inner:addChild(normal, 0)
    local pressed = nil
    local lab = opts.label
        or Util.bmLabel(text, "asset/Font/1.fnt", opts.scale or 0.3)
    holder._label = lab
    if lab then
        lab:setAnchorPoint(ax.p(0.5, 0.5))
        lab:setPosition(0, opts.labelY or 0)

        inner:addChild(lab, 1)
    end

    local down = false
    local function setDown(v)
        if down == v then return end
        down = v
        if v and not pressed then
            pressed = ModernUI.shape(opts.primary
                and "button_primary_pressed" or "button_pressed", w, h)
            pressed:setPosition(-w / 2, -h / 2)
            inner:addChild(pressed, 0)
        end
        normal:setVisible(not v)
        if pressed then pressed:setVisible(v) end
        inner:setScale(v and 0.97 or 1)
    end
    local function inside(touch)
        local p = holder:convertToNodeSpace(touch:getLocation())
        return p.x >= 0 and p.y >= 0 and p.x <= w and p.y <= h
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

-- Stacked display text: shadow copies offset diagonally behind
-- the main label, Storm-style. Layers are back-to-front tables
-- { node, dx, dy }; the holder is sized to the main (last) layer.
function ModernUI.stacked(layers, w, h)
    local holder = ax.Node:create()
    holder:setContentSize(ax.size(w, h))
    holder._stackedLayers = {}
    for i, layer in ipairs(layers or {}) do
        local node = layer.node
        if node then
            node:setAnchorPoint(ax.p(0.5, 0.5))
            node:setPosition(w / 2 + (layer.dx or 0),
                h / 2 + (layer.dy or 0))
            holder:addChild(node, i)
            holder._stackedLayers[#holder._stackedLayers + 1] = {
                node = node, dx = layer.dx or 0, dy = layer.dy or 0,
                x = w / 2 + (layer.dx or 0),
                y = h / 2 + (layer.dy or 0),
            }
        end
    end
    return holder
end

-- Small press affordance chevron for full-width bars.
function ModernUI.chevron(parent, cx, cy, size, color, z)
    size = size or 9
    local c = color or { 1, 1, 1, 0.85 }
    local node = ax.DrawNode:create()
    for _, rot in ipairs({ 42, -42 }) do
        local bar = ax.DrawNode:create()
        bar:drawSolidRect(ax.p(-size / 2, -1.4),
            ax.p(size / 2, 1.4), ax.c4f(c[1], c[2], c[3], c[4] or 1))
        bar:setRotation(rot)
        bar:setPosition(rot > 0 and -size * 0.18 or -size * 0.18,
            rot > 0 and size * 0.32 or -size * 0.32)
        node:addChild(bar, 0)
    end
    node:setPosition(cx, cy)
    if parent then parent:addChild(node, z or 2) end
    return node
end

return ModernUI
