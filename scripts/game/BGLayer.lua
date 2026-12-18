-- A single non-scrolling background sprite.
local Util = require "game.util"
local Defines = require "game.Defines"
local Paths = require "game.Paths"
local MugenStage = require "game.MugenStage"

local BGLayer = {}
BGLayer.__index = BGLayer

function BGLayer.create(gameLayer)
    local self = setmetatable({}, BGLayer)
    self.node = ax.Node:create()
    self._delegate = gameLayer
    return self
end

function BGLayer:initBg()

    if MugenStage.active() then return end
    local GL = self._delegate

    local maps = Util.scanMaps()
    local entry = maps[(GL.randomMap or 0) + 1]
    local name = (entry and entry.bg)
        or (maps[1] and maps[1].bg)
        or Paths.get("Maps", string.format("map_bg%d.png", (GL.randomMap or 0) + 1))
    local spr = Util.imageSprite(name) or Util.sprite(name)
    if spr then
        spr:setAnchorPoint(ax.p(0, 0))
        spr:setPosition(0, 192)

        Util.coverWidth(spr, Defines.W)
        self.node:addChild(spr)
    end
end

return BGLayer
