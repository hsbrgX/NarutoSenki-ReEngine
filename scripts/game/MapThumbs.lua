-- Map-select thumbnails generated from each map's own data.
local Util = require "game.util"
local ModernUI = require "game.ModernUI"
local Paths = require "game.Paths"
local Transitions = require "game.Transitions"

local MapThumbs = {}

MapThumbs.PREVIEW = { w = 688, h = 168, r = 0 }
MapThumbs.THUMB = { w = 60, h = 33, r = 4 }

local warned = {}

-- Entrance choreography: thumbs built in one burst stagger in;
-- the big preview settles in on entry and after an idle gap, so
-- rapid selection changes and the roulette stay calm.
local burstAt, burstIndex = -10, 0
local previewAt = -10

local function entrance(node, kind)
    local now = os.clock and os.clock() or 0
    local delay, dx, dy
    if kind == "preview" then
        if now - previewAt < 1.0 then
            previewAt = now
            return
        end
        previewAt = now
        delay, dx, dy = 0.05, 22, 0
    else
        if now - burstAt > 0.25 then burstIndex = 0 end
        burstAt = now
        delay = math.min(burstIndex * 0.035, 0.28)
        burstIndex = burstIndex + 1
        dx, dy = 0, -10
    end
    node._mapEntranceDelay = delay
    Transitions.tween(node, Transitions.DUR.stagger, function(e)
        Transitions.cascade(node)
        node:setOpacity(math.floor(255 * e + 0.5))
        node:setPosition(dx * (1 - e), dy * (1 - e))
    end, { delay = delay, ease = Transitions.easeOutQuart,
        onDone = function()
            node:setOpacity(255)
            node:setPosition(0, 0)
        end })
end

local function ask(entry, maps)

    if entry.mugenDef then
        if not re_mugen_thumb then return nil end
        local ok, state, a, b = pcall(re_mugen_thumb,
            entry.mugenDef,
            Util.root() .. "/save/cache/mugen_thumbs",
            entry.stem,
            MapThumbs.PREVIEW.w, MapThumbs.PREVIEW.h,
            MapThumbs.THUMB.w, MapThumbs.THUMB.h, MapThumbs.THUMB.r)
        if not ok then return "error", tostring(state) end
        return state, a, b
    end
    if not re_map_thumb then return nil end

    local bg = entry.bg or (maps[1] and maps[1].bg)
    local ok, state, a, b = pcall(re_map_thumb,
        Util.path(entry.file),
        bg and Util.path(bg) or "",
        Util.root() .. "/save/cache/map_thumbs",
        entry.stem,
        MapThumbs.PREVIEW.w, MapThumbs.PREVIEW.h, MapThumbs.PREVIEW.r,
        MapThumbs.THUMB.w, MapThumbs.THUMB.h, MapThumbs.THUMB.r)
    if not ok then return "error", tostring(state) end
    return state, a, b
end

function MapThumbs.picture(entry, maps, kind)
    local g = kind == "preview" and MapThumbs.PREVIEW or MapThumbs.THUMB
    local node = ax.Node:create()
    node:setContentSize(ax.size(g.w, g.h))
    if kind ~= "preview" then
        local backing = nil
        local rel = Paths.get("Panel", "stage_thumb.png")
        if Util.fileExists(rel) then
            local spr = Util.imageSprite(rel)
            if spr then
                local s = spr:getContentSize()
                if s.width > 0 and s.height > 0 then
                    spr:setScaleX((g.w + 4) / s.width)
                    spr:setScaleY((g.h + 4) / s.height)
                end
                spr:setAnchorPoint(ax.p(0, 0))
                backing = spr
            end
        end
        backing = backing or ModernUI.shape("button", g.w + 4, g.h + 4)
        backing:setPosition(-2, -2)
        node:addChild(backing, 0)
    end

    local shown = nil
    local function show(child)
        if shown then shown:removeFromParent() end
        shown = child
        if child then node:addChild(child, 1) end
    end
    local function mark(text, scale)
        local lab = Util.bmLabel(text, "asset/Font/1.fnt", scale)
        if lab then
            lab:setAnchorPoint(ax.p(0.5, 0.5))
            lab:setPosition(g.w / 2, g.h / 2)
        end
        return lab
    end
    local function fallback()

        local spr = entry.preview and Util.imageSprite(entry.preview) or nil
        if spr then
            local s = spr:getContentSize()
            if s.width > 0 and s.height > 0 then
                local cw, ch = s.width, s.width * g.h / g.w
                if ch > s.height then
                    ch = s.height
                    cw = s.height * g.w / g.h
                end
                spr:setTextureRect(ax.rect((s.width - cw) / 2,
                    (s.height - ch) / 2, cw, ch))
                spr:setScaleX(g.w / cw)
                spr:setScaleY(g.h / ch)
            end
            spr:setAnchorPoint(ax.p(0, 0))
            spr:setPosition(0, 0)
            show(spr)
        else
            show(mark("?", kind == "preview" and 0.9 or 0.4))
        end
        node._mapThumbState = "fallback"
    end

    local function poll()
        local state, a, b = ask(entry, maps)
        if state == "ready" then
            local spr = Util.imageSprite(kind == "preview" and a or b)
            if not spr then return fallback() end
            local s = spr:getContentSize()
            if s.width > 0 and s.height > 0 then

                spr:setScaleX(g.w / s.width)
                spr:setScaleY(g.h / s.height)
            end
            spr:setAnchorPoint(ax.p(0, 0))
            spr:setPosition(0, 0)
            show(spr)
            node._mapThumbState = "ready"
            node._mapThumbPath = kind == "preview" and a or b
        elseif state == "pending" then
            if node._mapThumbState ~= "pending" then
                node._mapThumbState = "pending"
                show(mark("...", kind == "preview" and 0.5 or 0.28))
            end

            node:runAction(ax.Sequence:create({
                ax.DelayTime:create(0.08),
                ax.CallFunc:create(poll),
            }))
        else
            if state == "error" and not warned[entry.stem] then
                warned[entry.stem] = true
                print("[ReEngine] WARNING map picture for " .. entry.stem
                    .. " could not be generated (" .. tostring(a)
                    .. ") - showing the old art instead")
            end
            fallback()
        end
    end
    poll()
    entrance(node, kind)
    return node
end

return MapThumbs
