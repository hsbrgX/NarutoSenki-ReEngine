-- Shared screen-transition vocabulary (fade, cover, popup, clouds).
local Defines = require "game.Defines"
local Util = require "game.util"
local Paths = require "game.Paths"

local W, H = Defines.W, Defines.H

local Transitions = {}

Transitions.DUR = {

    scene = 0.72,
    push = 0.62,
    popCover = 0.26,
    popReveal = 0.38,
    rebuild = 0.48,
    exit = 0.82,
    popupIn = 0.28,
    popupOut = 0.22,
    overlayIn = 0.40,
    overlayOut = 0.28,
    snapshot = 0.38,
    snapshotOut = 0.26,
    result = 0.55,
    content = 0.45,
    page = 0.24,
    preview = 0.26,
    hud = 0.16,
    bars = 0.58,
    barsOut = 0.30,
    cloudCover = 0.55,
    cloudReveal = 0.85,
    slashSettle = 0.34,
    slashRelease = 0.28,
    stagger = 0.38,
}

local function clamp01(v)
    if v < 0 then return 0 end
    if v > 1 then return 1 end
    return v
end

function Transitions.easeOut(p) return 1 - (1 - p) ^ 3 end
function Transitions.easeIn(p) return p * p end
function Transitions.easeInOut(p) return p * p * (3 - 2 * p) end

function Transitions.easeOutQuart(p) return 1 - (1 - p) ^ 4 end

function Transitions.easeOutBack(p, s)
    s = s or 1.2
    local q = p - 1
    return 1 + (s + 1) * q * q * q + s * q * q
end

function Transitions.cascade(node)
    if not node then return end
    if node.setCascadeOpacityEnabled then
        node:setCascadeOpacityEnabled(true)
    end
    for _, child in ipairs(node:getChildren() or {}) do
        Transitions.cascade(child)
    end
end

function Transitions.tween(node, dur, apply, opts)
    opts = opts or {}
    local ease = opts.ease or Transitions.easeOut
    local state = { t = -(opts.delay or 0), done = false, dur = dur }
    local function at(t)
        local p = clamp01(dur > 0 and t / dur or 1)
        apply(ease(p), p)
    end
    at(math.max(0, state.t))
    if not node then
        state.done = true
        if opts.onDone then opts.onDone() end
        return state
    end
    local ticker = ax.Node:create()
    node:addChild(ticker)
    state.ticker = ticker
    ticker:scheduleUpdateWithPriorityLua(function(dt)
        if state.done then return end
        state.t = state.t + (dt or 0)
        if state.t < 0 then return end
        if state.t >= dur then
            state.t = dur
            state.done = true
            at(dur)
            ticker:removeFromParent()
            if opts.onDone then opts.onDone() end
            return
        end
        at(state.t)
    end, 0)
    return state
end

function Transitions.fadeIn(node, dur, opts)
    if not node then return nil end
    opts = opts or {}

    local final = opts.final or node._transitionFinal or node:getOpacity()
    node._transitionFinal = final
    local x, y = node:getPositionX(), node:getPositionY()
    local dy = opts.dy or 0
    return Transitions.tween(node, dur or Transitions.DUR.content,
        function(e)
            Transitions.cascade(node)
            node:setOpacity(math.floor(final * e + 0.5))
            if dy ~= 0 then node:setPosition(x, y - dy * (1 - e)) end
        end, { delay = opts.delay, ease = opts.ease,
            onDone = opts.onDone })
end

function Transitions.hudIn(node, opts)
    if not node then return nil end
    if node._hudTween then node._hudTween.done = true end
    opts = opts or {}
    opts.ease = Transitions.easeInOut
    node._hudTween = Transitions.fadeIn(node, Transitions.DUR.hud, opts)
    return node._hudTween
end

function Transitions.fadeOut(node, dur, opts)
    if not node then
        if opts and opts.onDone then opts.onDone() end
        return nil
    end
    opts = opts or {}
    local from = node:getOpacity()
    return Transitions.tween(node, dur or Transitions.DUR.popupOut,
        function(e)
            Transitions.cascade(node)
            node:setOpacity(math.floor(from * (1 - e) + 0.5))
        end, { delay = opts.delay, ease = Transitions.easeIn,
            onDone = opts.onDone })
end

function Transitions.fadeGroup(nodes, dur, opts)
    opts = opts or {}
    local pieces = {}
    for _, n in ipairs(nodes or {}) do
        if n then
            n._transitionFinal = n._transitionFinal or n:getOpacity()
            pieces[#pieces + 1] = { node = n,
                final = opts.out and n:getOpacity() or n._transitionFinal }
        end
    end
    if #pieces == 0 then
        if opts.onDone then opts.onDone() end
        return nil
    end
    local out = opts.out
    return Transitions.tween(pieces[1].node, dur or Transitions.DUR.snapshot,
        function(e)
            for _, q in ipairs(pieces) do
                Transitions.cascade(q.node)
                q.node:setOpacity(math.floor(
                    q.final * (out and (1 - e) or e) + 0.5))
            end
        end, { delay = opts.delay,
            ease = out and Transitions.easeIn or nil,
            onDone = opts.onDone })
end

function Transitions.uiOf(layer)
    local out = {}
    for _, child in ipairs((layer.node and layer.node:getChildren()) or {}) do
        if child ~= layer._snapshot then out[#out + 1] = child end
    end
    return out
end

function Transitions.black(parent, alpha, z)
    local sheet = ax.LayerColor:create(ax.c4b(0, 0, 0, alpha or 255))
    sheet:setContentSize(ax.size(W, H))
    sheet:setPosition(0, 0)
    sheet:setOpacity(alpha or 255)
    if parent then parent:addChild(sheet, z or 99990) end
    Util.touchable(sheet, function() end)
    return sheet
end

function Transitions.cover(parent, dur, onDone)
    local sheet = Transitions.black(parent, 0)
    local state = Transitions.tween(sheet, dur or Transitions.DUR.popCover,
        function(e) sheet:setOpacity(math.floor(255 * e + 0.5)) end,
        { ease = Transitions.easeInOut, onDone = onDone })
    state.sheet = sheet
    return state
end

function Transitions.reveal(parent, dur, opts)
    opts = opts or {}
    local sheet = Transitions.black(parent, 255, opts.z)
    local state = Transitions.tween(sheet, dur or Transitions.DUR.popReveal,
        function(e, p)
            sheet:setOpacity(math.floor(255 * (1 - e) + 0.5))
            if opts.onProgress then opts.onProgress(e, p) end
        end, { ease = opts.ease or Transitions.easeInOut,
            onDone = function()
                sheet:removeFromParent()
                if opts.onDone then opts.onDone() end
            end })
    state.sheet = sheet
    return state
end

function Transitions.replace(scene, dur)
    ax.Director:getInstance():replaceScene(
        ax.TransitionFade:create(dur or Transitions.DUR.scene, scene,
            ax.c3b(0, 0, 0)))
end

function Transitions.push(scene, dur)
    ax.Director:getInstance():pushScene(
        ax.TransitionFade:create(dur or Transitions.DUR.push, scene,
            ax.c3b(0, 0, 0)))
end

function Transitions.pop(node, opts)
    opts = opts or {}
    if opts.guard and opts.guard() then return nil end
    return Transitions.cover(node, opts.cover or Transitions.DUR.popCover,
        function()
            local director = ax.Director:getInstance()
            director:popScene()
            local under = director:getRunningScene()
            if opts.onPopped then opts.onPopped(under) end
            if under then
                Transitions.reveal(under,
                    opts.reveal or Transitions.DUR.popReveal,
                    { onDone = opts.onDone })
            elseif opts.onDone then
                opts.onDone()
            end
        end)
end

function Transitions.popupIn(node, dur)

    return Transitions.fadeIn(node, dur or Transitions.DUR.popupIn,
        { dy = 8 })
end

function Transitions.dismiss(node, dur, onDone)
    if not node then
        if onDone then onDone() end
        return nil
    end
    local shield = ax.LayerColor:create(ax.c4b(0, 0, 0, 0))
    shield:setContentSize(ax.size(W, H))
    shield:setPosition(0, 0)
    shield:setOpacity(0)
    node:addChild(shield, 99990)
    Util.touchable(shield, function() end)
    return Transitions.fadeOut(node, dur or Transitions.DUR.popupOut, {
        onDone = function()
            node:removeFromParent()
            if onDone then onDone() end
        end })
end

local function barNodes(v)
    if not v then return {} end
    local ok, isNode = pcall(function() return v.getPositionX ~= nil end)
    if ok and isNode then return { v } end

    local keys = {}
    for k in pairs(v) do if type(k) == "number" then keys[#keys + 1] = k end end
    table.sort(keys)
    local out = {}
    for _, k in ipairs(keys) do
        if v[k] then out[#out + 1] = v[k] end
    end
    return out
end

local function barGroup(nodes, edge)
    if #nodes == 0 then return nil end
    local pieces, travel = {}, 0
    for _, n in ipairs(nodes) do
        if not n._barHome then
            n._barHome = { x = n:getPositionX(), y = n:getPositionY() }
        end
        local home = n._barHome
        local h, anchorY = 0, 0
        pcall(function()
            local s = n:getContentSize()
            h = (s and s.height or 0) * math.abs(n:getScaleY() or 1)
            local a = n:getAnchorPoint()
            anchorY = (a and a.y) or 0
        end)

        local need = edge == "top"
            and (H - (home.y - anchorY * h))
            or ((home.y + (1 - anchorY) * h) - 0)
        travel = math.max(travel, need + 2)
        pieces[#pieces + 1] = { node = n, home = home }
    end
    return { pieces = pieces, travel = travel,
        sign = edge == "top" and 1 or -1 }
end

local function slideBars(bars, opts, arriving)
    opts = opts or {}
    bars = bars or {}
    local groups = {}
    local states = {}
    for _, edge in ipairs({ "top", "bottom" }) do
        local g = barGroup(barNodes(bars[edge]), edge)
        if g then groups[#groups + 1] = { edge = edge, g = g } end
    end
    if #groups == 0 then
        if opts.onDone then opts.onDone() end
        return states
    end
    local left = #groups
    for _, item in ipairs(groups) do
        local g = item.g
        for _, q in ipairs(g.pieces) do
            if q.node._barTween then q.node._barTween.done = true end
        end
        local state = Transitions.tween(g.pieces[1].node,
            opts.dur or (arriving and Transitions.DUR.bars
                or Transitions.DUR.barsOut),
            function(e)
                local off = g.travel * (arriving and (1 - e) or e)
                for _, q in ipairs(g.pieces) do
                    q.node:setPosition(q.home.x,
                        q.home.y + g.sign * off)
                end
            end, { delay = opts.delay,
                ease = arriving and Transitions.easeOutQuart
                    or Transitions.easeIn,
                onDone = function()
                    left = left - 1
                    if left == 0 and opts.onDone then opts.onDone() end
                end })
        state.travel = g.travel
        for _, q in ipairs(g.pieces) do q.node._barTween = state end
        states[item.edge] = state
    end
    return states
end

function Transitions.slideBarsIn(bars, opts)
    return slideBars(bars, opts, true)
end

function Transitions.slideBarsOut(bars, opts)
    return slideBars(bars, opts, false)
end

Transitions.CLOUD_LAYOUT = {
    puffW = 216, puffH = 136,
    stepX = 116, stepY = 68,
    sheet = { 236, 243, 250 },
}
Transitions.CLOUD_PUFF = "asset/UI/cloud_puff.png"

function Transitions.cloudLayout(w, h, p)
    local L = Transitions.CLOUD_LAYOUT
    local e = Transitions.easeInOut(clamp01(p))
    local pieces = {}
    local cols = math.max(2, math.ceil(w / L.stepX) + 1)
    local rows = math.max(2, math.ceil(h / L.stepY) + 1)
    local i = 0
    for r = 0, rows - 1 do
        for c = 0, cols - 1 do
            i = i + 1

            local hx = (c - 0.5) * L.stepX
                + (r % 2 == 1 and L.stepX / 2 or 0)
            local hy = (r - 0.5) * L.stepY

            local dx, dy = hx - w / 2, hy - h / 2
            local len = math.sqrt(dx * dx + dy * dy)
            if len < 1 then dx, dy, len = 0, 1, 1 end
            dx, dy = dx / len, dy / len

            local travel = math.max(w, h)
            if dx > 0.01 then
                travel = math.min(travel, (w + 110 - hx) / dx)
            elseif dx < -0.01 then
                travel = math.min(travel, (-110 - hx) / dx)
            end
            if dy > 0.01 then
                travel = math.min(travel, (h + 75 - hy) / dy)
            elseif dy < -0.01 then
                travel = math.min(travel, (-75 - hy) / dy)
            end

            local vary = ((i * 37) % 10) / 10
            pieces[#pieces + 1] = {
                x = hx + dx * travel * (1 - e),
                y = hy + dy * travel * (1 - e),
                homeX = hx, homeY = hy,
                outX = dx, outY = dy, travel = travel,
                scale = 0.88 + vary * 0.34,
                flip = (i % 2 == 0),

                delay = math.min(0.35, len / math.max(w, h) * 0.35),
            }
        end
    end
    return {
        pieces = pieces, p = clamp01(p),

        sheetAlpha = math.floor(255
            * clamp01((clamp01(p) - 0.55) / 0.45) + 0.5),
    }
end

local function cloudSprite()
    local rel = Transitions.CLOUD_PUFF
    local spr = nil
    if Util.fileExists(rel) then spr = Util.imageSprite(rel) end
    if not spr then spr = Util.sprite("cloud.png") end
    if not spr then
        spr = Util.imageSprite(Paths.get("Logo", "cloud.png"))
    end
    return spr
end

function Transitions.cloudLayer(parent, p, z)
    local L = Transitions.CLOUD_LAYOUT
    local node = ax.Node:create()
    node:setPosition(0, 0)
    if parent then parent:addChild(node, z or 99980) end
    local sheet = ax.LayerColor:create(
        ax.c4b(L.sheet[1], L.sheet[2], L.sheet[3], 255))
    sheet:setContentSize(ax.size(W, H))
    sheet:setPosition(0, 0)
    node:addChild(sheet, 0)
    Util.touchable(sheet, function() end)
    local state = { node = node, sheet = sheet, puffs = {},
        p = clamp01(p or 1) }
    local layout = Transitions.cloudLayout(W, H, state.p)
    for i, piece in ipairs(layout.pieces) do
        local spr = cloudSprite()
        if spr then
            local s = spr:getContentSize()
            if s.width > 0 and s.height > 0 then
                spr:setScaleX(L.puffW * piece.scale / s.width)
                spr:setScaleY(L.puffH * piece.scale / s.height)
            end
            spr:setAnchorPoint(ax.p(0.5, 0.5))
            if spr.setFlippedX then spr:setFlippedX(piece.flip) end
            node:addChild(spr, 1)
            state.puffs[i] = spr
        end
    end
    Transitions.cloudApply(state, state.p)
    return state
end

function Transitions.cloudApply(state, p)
    if not state then return end
    p = clamp01(p)
    state.p = p
    local layout = Transitions.cloudLayout(W, H, 1)
    for i, piece in ipairs(layout.pieces) do
        local spr = state.puffs[i]
        if spr then
            local local_p = clamp01(
                (p - piece.delay) / (1 - piece.delay))
            local e = Transitions.easeInOut(local_p)
            spr:setPosition(
                piece.homeX + piece.outX * piece.travel * (1 - e),
                piece.homeY + piece.outY * piece.travel * (1 - e))
            spr:setOpacity(255)
        end
    end
    if state.sheet then
        state.sheet:setOpacity(math.floor(255
            * clamp01((p - 0.55) / 0.45) + 0.5))
    end
    state.layout = layout
end

function Transitions.cloudCover(parent, dur, onDone)
    local state = Transitions.cloudLayer(parent, 0)
    local tween = Transitions.tween(state.node,
        dur or Transitions.DUR.cloudCover,
        function(_e, p) Transitions.cloudApply(state, p) end,
        { ease = function(p) return p end, onDone = onDone })
    state.tween = tween
    return state
end

function Transitions.cloudReveal(parent, dur, opts)
    opts = opts or {}
    local state = opts.state
        or Transitions.cloudLayer(parent, 1, opts.z)
    local tween = Transitions.tween(state.node,
        dur or Transitions.DUR.cloudReveal,
        function(e, p)
            Transitions.cloudApply(state, 1 - p)
            if opts.onProgress then opts.onProgress(e, p) end
        end, { ease = function(p) return p end,
            onDone = function()
                state.node:removeFromParent()
                if opts.onDone then opts.onDone() end
            end })
    state.tween = tween
    return state
end

-- Persona slash divider shared by the overlay screens. The band
-- that sweeps in settles and stays as the overlay border itself;
-- it is never swept through and then redrawn by the next screen.
Transitions.SLASH = {
    angle = 18, thick = 26,
    color = { 0.91, 0.02, 0.10 },
}

function Transitions.slashBand(parent, x, opts)
    opts = opts or {}
    local S = Transitions.SLASH
    local thick = opts.thick or S.thick
    local c = opts.color or S.color
    local band = ax.DrawNode:create()
    band:drawSolidRect(ax.p(-thick / 2, -H * 0.78),
        ax.p(thick / 2, H * 0.78),
        ax.c4f(c[1], c[2], c[3], opts.alpha or 1))
    band:setRotation(opts.angle or S.angle)
    band:setPosition(x, H / 2)
    if parent then parent:addChild(band, opts.z or 1) end
    band._slashDivider = true
    return band
end

-- Sweeps a slash in from the left and settles it at opts.x, where
-- it remains as the border. The returned state owns the band:
-- moveTo re-seats the same band on the next screen's divider,
-- release sweeps it back out, fadeOut crossfades it into the
-- divider the next scene already carries.
function Transitions.slashSettle(parent, opts)
    opts = opts or {}
    local targetX = opts.x or W * 0.545
    local fromX = opts.fromX or -70
    local band = opts.band
        or Transitions.slashBand(parent, fromX, opts)
    if opts.band and parent and band:getParent() ~= parent then
        band:removeFromParent()
        parent:addChild(band, opts.z or 1)
    end
    local state = { band = band, x = targetX, settled = false }
    local function slide(toX, dur, ease, onDone)
        if state.tween then state.tween.done = true end
        local startX = band:getPositionX()
        state.x = toX
        state.tween = Transitions.tween(band, dur, function(e)
            band:setPosition(startX + (toX - startX) * e, H / 2)
        end, { ease = ease, onDone = onDone })
        return state.tween
    end
    function state.moveTo(toX, dur, onDone)
        return slide(toX, dur or 0.22,
            function(p) return Transitions.easeOutBack(p, 1.1) end,
            onDone)
    end
    function state.release(onDone)
        return slide(-90, Transitions.DUR.slashRelease,
            Transitions.easeIn, function()
                band:removeFromParent()
                if onDone then onDone() end
            end)
    end
    function state.fadeOut(dur, onDone)
        Transitions.cascade(band)
        local from = band:getOpacity()
        return Transitions.tween(band, dur or 0.45, function(e)
            band:setOpacity(math.floor(from * (1 - e) + 0.5))
        end, { ease = Transitions.easeInOut, onDone = function()
            band:removeFromParent()
            if onDone then onDone() end
        end })
    end
    band:setPosition(fromX, H / 2)
    slide(targetX, opts.dur or Transitions.DUR.slashSettle,
        function(p) return Transitions.easeOutBack(p, 1.1) end,
        function()
            state.settled = true
            if opts.onSettled then opts.onSettled(state) end
        end)
    return state
end

-- Settings-style running halftone: red dots drifting right on a
-- fixed grid, only right of the slash divider. One DrawNode per
-- row so each row starts clear of the diagonal.
Transitions.DOTS = {
    spacing = 14, size = 2.2, speed = 6,
    color = { 0.55, 0.05, 0.10 }, alpha = 0.35,
}

function Transitions.runningDots(parent, opts)
    opts = opts or {}
    local D = Transitions.DOTS
    local spacing = opts.spacing or D.spacing
    local size = opts.size or D.size
    local speed = opts.speed or D.speed
    local c = opts.color or D.color
    local alpha = opts.alpha or D.alpha
    local slashX = opts.slashX or W * 0.545
    local tan = math.tan((opts.angle or Transitions.SLASH.angle)
        * math.pi / 180)
    local node = ax.Node:create()
    node:setPosition(0, 0)
    if parent then parent:addChild(node, opts.z or 1) end
    node._runningDots = true
    local rows = {}
    local y0, y1 = opts.y0 or 6, opts.y1 or (H - 6)
    for y = y0, y1, spacing do
        local startX = slashX + tan * (y - H / 2) + 16
        if opts.x0 then startX = math.max(startX, opts.x0) end
        local row = ax.DrawNode:create()
        local x = startX
        while x < W + spacing do
            row:drawSolidRect(ax.p(x, y), ax.p(x + size, y + size),
                ax.c4f(c[1], c[2], c[3], alpha))
            x = x + spacing
        end
        node:addChild(row, 0)
        rows[#rows + 1] = row
    end
    local state = { node = node, rows = rows, t = 0 }
    node:scheduleUpdateWithPriorityLua(function(dt)
        if not node:getParent() then return end
        state.t = state.t + (dt or 0)
        local off = (state.t * speed) % spacing
        for _, row in ipairs(rows) do row:setPositionX(off) end
        if opts.onTick then opts.onTick(node, dt) end
    end, 0)
    node._dotsState = state
    return node, state
end

-- Staggered rise-and-fade entrance for a group of overlay pieces.
function Transitions.staggerIn(nodes, opts)
    opts = opts or {}
    local dur = opts.dur or Transitions.DUR.stagger
    local step = opts.step or 0.05
    local dy = opts.dy or 14
    for i, node in ipairs(nodes or {}) do
        if node then
            local x, y = node:getPositionX(), node:getPositionY()
            local final = node:getOpacity()
            node._transitionFinal = final
            Transitions.tween(node, dur, function(e)
                Transitions.cascade(node)
                node:setOpacity(math.floor(final * e + 0.5))
                node:setPosition(x, y - dy * (1 - e))
            end, { delay = (opts.delay or 0) + (i - 1) * step,
                ease = Transitions.easeOutQuart })
        end
    end
end

-- Soft confirm pulse with no travelling line, for screens that
-- used to sweep a red band across on every locked pick.
function Transitions.confirmPulse(parent, opts)
    opts = opts or {}
    local sheet = ax.LayerColor:create(ax.c4b(255, 255, 255, 0))
    sheet:setContentSize(ax.size(W, H))
    sheet:setPosition(0, 0)
    if parent then parent:addChild(sheet, opts.z or 900) end
    local peak = opts.alpha or 36
    return Transitions.tween(sheet, opts.dur or 0.24, function(e, p)
        local a = p < 0.35 and (p / 0.35) or (1 - (p - 0.35) / 0.65)
        sheet:setOpacity(math.floor(peak * a + 0.5))
    end, { ease = function(p) return p end, onDone = function()
        sheet:removeFromParent()
        if opts.onDone then opts.onDone() end
    end })
end

return Transitions
