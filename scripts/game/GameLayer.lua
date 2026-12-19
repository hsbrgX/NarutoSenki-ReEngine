-- Owns the battle: units, camera, clock, ougis handshake, win/lose exit.
local Defines = require "game.Defines"
local Util = require "game.util"
local Audio = require "game.Audio"
local KTools = require "game.KTools"
local Element = require "game.Element"
local Paths = require "game.Paths"
local Platform = require "game.Platform"
local Cinematic = require "game.Cinematic"
local Transitions = require "game.Transitions"

local MugenStage = require "game.MugenStage"
require "game.Characters"

local ST = Defines.actionState
local AB = Defines.abType
local W, H = Defines.W, Defines.H

local GameLayer = {}
GameLayer.__index = GameLayer

function GameLayer.create()
    if ReEngineSetInBattle then ReEngineSetInBattle(true) end
    local self = setmetatable({}, GameLayer)
    GameLayer.lastInstance = self
    self.node = ax.Node:create()
    self._CharacterArray = {}
    self._KonohaFlogArray = {}
    self._AkatsukiFlogArray = {}
    self._TowerArray = {}
    self._allUnits = {}
    self.currentPlayer = nil
    self.controlChar = nil
    self.ougisChar = nil
    self._cineCaster = nil
    self._cineScale = nil
    self._cineSavedScale = nil
    self.hud = nil
    self.bgLayer = nil
    self.zhenying = 1
    self.randomMap = 0
    self.mapWidthPx = 3072
    self.mapHeightPx = 320
    self._isHardCoreGame = false
    self._isRandomChar = false
    self._isOugis2Game = false
    self._isShacking = false
    self._isAttackButtonRelease = true
    self._skillFinish = true
    self._isGuardian = false
    self._isSurrender = false
    self._isExiting = false
    self.kEXPBound = 25
    self.aEXPBound = 25
    self.totalKills = 0
    self.teamKills = { Konoha = 0, Akatsuki = 0 }
    self._minute = 0
    self._second = 0
    self.totalTM = 0
    self._playNum = 0
    self.mode = nil
    self.testing = false

    self.testingMugen = false
    self.testingGroundY = 112
    self.autoPlay = false
    self._timers = {}
    self._time = 0
    return self
end

function GameLayer:addChild(node, z)
    self.node:addChild(node, z or 0)
end

function GameLayer:_registerUnit(unit)
    for _, u in ipairs(self._allUnits) do
        if u == unit then return end
    end
    self._allUnits[#self._allUnits + 1] = unit

    if self._ougisPaused and unit.pauseSchedulerAndActions then
        unit:pauseSchedulerAndActions()
    end
end

function GameLayer:addCharacter(unit)
    self._CharacterArray[#self._CharacterArray + 1] = unit
    self:_registerUnit(unit)
    self:addChild(unit.node, -math.floor(unit.y))
    if self.hud then self.hud:addMapIcon(unit) end
end

function GameLayer:removeUnit(unit)
    if unit._removed then return end
    unit._removed = true
    unit:unscheduleAllSelectors()
    unit:stopAllActions()
    local function removeFrom(list)
        if not list then return end
        for i, u in ipairs(list) do
            if u == unit then table.remove(list, i) return end
        end
    end
    removeFrom(self._CharacterArray)
    removeFrom(self._KonohaFlogArray)
    removeFrom(self._AkatsukiFlogArray)
    removeFrom(self._TowerArray)
    removeFrom(self._allUnits)
    if unit._master then
        local AM = require "game.ActionManager"
        AM._arrayRemove(unit._master, unit)
    end
    if unit._shadow then
        unit._shadow:removeFromParent()
        unit._shadow = nil
    end
    if unit._hpBar then
        unit._hpBar.node:removeFromParent()
        unit._hpBar = nil
    end
    unit.node:removeFromParent()
    if self.hud then self.hud:removeMapIcon(unit) end
end

function GameLayer:broadcastAcceptAttack(attacker)
    local snapshot = {}
    for _, u in ipairs(self._allUnits) do snapshot[#snapshot + 1] = u end
    for _, u in ipairs(snapshot) do
        if not u._removed and u._acceptsAttack and u ~= attacker then
            u:acceptAttack(attacker)
        end
    end
end

function GameLayer:postUpdateMap(unit)
    if self.hud then self.hud:updateMapIcon(unit) end
end

function GameLayer:recolorAllBars()
    for _, u in ipairs(self._allUnits) do

        if u.setHPbar and u._hpBar and u._actionState ~= ST.DEAD
            and u._role ~= "Clone" and u._role ~= "Summon" and u._role ~= "Kuilei" then
            local percent = u:getHpPercent()
            u:setHPbar()
            if u._hpBar then u._hpBar:loseHP(percent) end
        end
    end
end

function GameLayer:schedule(name, interval, fn)
    for _, t in ipairs(self._timers) do
        if t.name == name then t.interval = interval return end
    end
    self._timers[#self._timers + 1] = { name = name, interval = interval, t = 0, fn = fn, once = false }
end

function GameLayer:scheduleOnce(name, delay, fn)
    for _, t in ipairs(self._timers) do
        if t.name == name then return end
    end
    self._timers[#self._timers + 1] = { name = name, interval = delay, t = 0, fn = fn, once = true }
end

function GameLayer:unschedule(name)
    for i = #self._timers, 1, -1 do
        if self._timers[i].name == name then table.remove(self._timers, i) end
    end
end

function GameLayer:_updateTimers(dt)
    local list = {}
    for _, t in ipairs(self._timers) do list[#list + 1] = t end
    for _, t in ipairs(list) do
        local alive = false
        for _, cur in ipairs(self._timers) do if cur == t then alive = true break end end
        if alive then
            t.t = t.t + dt
            if t.t >= t.interval then
                if t.once then self:unschedule(t.name) else t.t = t.t - t.interval end
                t.fn(self, dt)
            end
        end
    end
end

-- Per-frame battle update: units, timers, camera and win/lose checks.
function GameLayer:update(dt)

    if self._ougisPaused then return end
    self._time = self._time + dt
    self:_updateTimers(dt)
    local units = {}
    for _, u in ipairs(self._allUnits) do units[#units + 1] = u end
    for _, u in ipairs(units) do
        if not u._removed then u:update(dt) end
    end

    if self.testingMugen then self:_testingMugenClamp() end

    if self._cineCaster then
        local c = self._cineCaster
        if c._removed or c._track ~= c._cineTrack then
            self:_endCinematic()
        end
    end
    self:updateViewPoint(dt)

    if self._mugenNodes then MugenStage.tick(self, dt) end
    if self.hud and self.hud.update then self.hud:update(dt) end
    if self.testing then self:_testingUpkeep() end

    if self._shotSaved then
        require("game.ScreenshotHUD").sweep(self)
    end
end

function GameLayer:initEffects()
    Util.loadSheet("asset/Effect/SkillEffect.plist")
    Util.loadSheet("asset/Effect/DamageEffect.plist")
    Util.loadSheet("asset/Effect/Shadows.plist")
    self.skillEffectBatch = ax.Node:create()
    self.node:addChild(self.skillEffectBatch, Defines.currentSkillTag)
    self.damageEffectBatch = ax.Node:create()
    self.node:addChild(self.damageEffectBatch, Defines.currentDamageTag)
    self.shadowBatch = ax.Node:create()
    self.node:addChild(self.shadowBatch, Defines.currentShadowTag)
end

local function parseTMX(relPath)
    local text = Util.readText(relPath)
    if not text then return nil end
    local map = { objects = {}, meta = {} }
    local mw, mh, tw, th = text:match('<map[^>]*width="(%d+)"[^>]*height="(%d+)"[^>]*tilewidth="(%d+)"[^>]*tileheight="(%d+)"')
    map.width = tonumber(mw) or 96
    map.height = tonumber(mh) or 10
    map.tileW = tonumber(tw) or 32
    map.tileH = tonumber(th) or 32
    map.widthPx = map.width * map.tileW
    map.heightPx = map.height * map.tileH

    map.props = {}
    do
        local cut = #text + 1
        for _, tag in ipairs({ "<tileset", "<layer", "<objectgroup" }) do
            local p = text:find(tag, 1, true)
            if p and p < cut then cut = p end
        end
        local body = text:sub(1, cut - 1):match("<properties>(.-)</properties>")
        if body then
            for tag in body:gmatch("<property[^>]*>") do
                local k = tag:match('name="([^"]+)"')
                local v = tag:match('value="([^"]*)"')
                if k and v then map.props[k] = v end
            end
        end
    end
    for groupName, body in text:gmatch('<objectgroup[^>]*name="([^"]+)"[^>]*>(.-)</objectgroup>') do
        local list = {}
        for obj in body:gmatch('<object[^>]*>') do
            local name = obj:match('name="([^"]*)"')
            local x = tonumber(obj:match('x="([%d%.%-]+)"')) or 0
            local y = tonumber(obj:match('y="([%d%.%-]+)"')) or 0
            local w = tonumber(obj:match('width="([%d%.%-]+)"')) or 0
            local h = tonumber(obj:match('height="([%d%.%-]+)"')) or 0

            local cy = map.heightPx - y - h
            list[#list + 1] = { name = name or "", x = x, y = cy, w = w, h = h }
        end
        if groupName == "object" then map.objects = list end
        if groupName == "meta" then map.meta = list end
    end
    return map
end

local function setTmxLayerVisible(tmx, name, visible)
    if not (tmx and tmx.getLayer) then return false end
    local ok, layer = pcall(function() return tmx:getLayer(name) end)
    if not ok or not layer then return false end
    if layer.setVisible then
        layer:setVisible(visible)
    else
        layer.visible = visible
    end
    return true
end

function GameLayer:initTileMap()

    local maps = Util.scanMaps()
    local mapIndex = Defines.mapIndex or 0
    local entry = nil
    if MugenStage.active() then

        self.randomMap = 0
        if MugenStage.floorActive() then
            for _, e in ipairs(maps) do
                if e.stem == Defines.stageFloorStem then
                    entry = e
                    break
                end
            end
        end
        entry = entry or maps[1]
    elseif mapIndex >= 1 and mapIndex <= #maps then
        self.randomMap = mapIndex - 1
    elseif self._isHardCoreGame and #maps > 1 then
        self.randomMap = Util.random(#maps - 1) + 1
    else
        self.randomMap = 0
    end
    entry = entry or maps[self.randomMap + 1]
    self._mapStem = entry and entry.stem or nil
    local filePath = (entry and entry.file) or Defines.S_MAP[self.randomMap]
    self._map = parseTMX(filePath)
    if self._map then
        self.mapWidthPx = self._map.widthPx
        self.mapHeightPx = self._map.heightPx
    end

    local ok, tmx = pcall(function()
        return ax.FastTMXTiledMap:create(filePath)
    end)
    if not (ok and tmx) and type(filePath) == "string"
        and not Platform.isAbsolutePath(filePath) then

        local ok2, tmx2 = pcall(function()
            return ax.FastTMXTiledMap:create(Util.path(filePath))
        end)
        if ok2 and tmx2 then
            tmx, ok = tmx2, true
            print("[GameLayer] FastTMXTiledMap loaded via absolute path for "
                .. tostring(filePath))
        end
    end
    if ok and tmx then
        self.node:addChild(tmx, Defines.currentMapTag)
        self.currentMapNode = tmx
        if MugenStage.floorActive() then

            local floorOk = setTmxLayerVisible(tmx, "floor", true)
            local bgOk = setTmxLayerVisible(tmx, "background", false)
            if floorOk or bgOk then
                print("[GameLayer] lantai TMX stem "
                    .. tostring(Defines.stageFloorStem)
                    .. ": layer floor tampil di atas elemen statis"
                    .. " stage, elemen anim di atas lantai,"
                    .. " layer background + map_bg sembunyi"
                    .. (floorOk and "" or " (layer floor tidak ada!)")
                    .. (bgOk and "" or " (layer background tidak ada)"))
            else

                tmx:setVisible(false)
                print("[GameLayer] WARNING lantai TMX stem "
                    .. tostring(Defines.stageFloorStem)
                    .. ": layer floor/background tidak terjangkau,"
                    .. " visual TMX disembunyikan seluruhnya")
            end
        elseif MugenStage.active() then

            tmx:setVisible(false)
        end
    else
        print("[GameLayer] FastTMXTiledMap failed for " .. tostring(filePath)
            .. ": " .. tostring(tmx))
    end
end

function GameLayer:initHerosSteps(heros)
    local steps = {}
    local function step(name, fn)
        steps[#steps + 1] = { name = name, fn = fn }
    end
    step("map", function() self:initTileMap() end)
    step("effects", function() self:initEffects() end)
    step("hp bars", function()
        Util.loadSheet("asset/Hero/hpBar/hpBar.plist")

        Util.loadSheet("asset/Hero/hpBar/flogBar.plist")
        self._isOugis2Game = true
    end)
    for i0, info in ipairs(heros) do
        local seat, entry = i0, info
        step("hero " .. tostring(info.character), function()
            local i0, info = seat, entry
            local objects = self._map and self._map.objects or {}
            local cheats4v4 = Defines.Cheats > 10
            local i = i0 - 1
            local hero = Element.Hero.create(self)
            hero:setID(info.character, info.role, info.group)
            local spawn
            if cheats4v4 and (i == 0 or i == 7) then
                spawn = (i == 0) and { x = 432, y = 80 } or { x = 2608, y = 80 }
            else
                local idx = i
                if not cheats4v4 then
                    if info.group == "Akatsuki" and idx <= 2 then idx = idx + 3 end
                    if info.group == "Konoha" and idx > 2 then idx = idx - 3 end

                    local base = (info.group == "Konoha") and 0 or 3
                    if idx < base or idx > base + 2 then
                        idx = base + (idx % 3)
                    end
                else
                    idx = i - 1
                end
                local obj = objects[idx + 1] or { x = 352, y = 160 }
                spawn = { x = obj.x, y = obj.y }
            end
            hero._spawnPoint = { x = spawn.x, y = spawn.y }
            hero:setPosition(spawn.x, spawn.y)
            hero._charNO = i + 1
            if info.group == "Akatsuki" then
                hero._isFlipped = true
                hero:setFlipX(true)
            end
            if i == 0 then
                self.currentPlayer = hero
                self.zhenying = (info.group == "Akatsuki") and 0 or 1
            end
            hero:setHPbar()

            hero:setShadows()
            self:addCharacter(hero)
            hero:schedule("setRestore2", 1.0, function(u) u:setRestore2() end)
            hero:idle()
        end)
    end
    if not self.testing and not self.endless then
        step("towers", function() self:initTower() end)
    end
    step("kaichang", function()
        self:scheduleOnce("onKaichang", 0.5, function(g) g:onKaichang() end)
    end)
    return steps
end

function GameLayer:initHeros(heros)
    for _, step in ipairs(self:initHerosSteps(heros)) do step.fn() end
end

local function towerSheet(theme)
    return Paths.get("Tower", string.format("Tower%02d.plist", theme))
end

function GameLayer:initTower()

    local ownTheme = self.randomMap + 1
    local theme = ownTheme
    local prop = self._map and self._map.props and tonumber(self._map.props.towerTheme)
    if prop then
        prop = math.floor(prop)
        local cand = (prop <= 1) and 1 or prop
        if Util.fileExists(towerSheet(cand)) then
            theme = cand
        else
            print("[ReEngine] towerTheme " .. prop .. ": " .. towerSheet(cand)
                .. " not found, ignoring the map property")
        end
    end
    if theme == ownTheme and not Util.fileExists(towerSheet(ownTheme)) then
        theme = 1
        print("[ReEngine] tower sheet " .. towerSheet(ownTheme) .. " not found; "
            .. "falling back to " .. towerSheet(1) .. " (custom map)")
    end

    self._towerTheme = theme
    if not Util.loadSheet(towerSheet(theme)) then

        Util.loadSheet(Paths.get("Tower", string.format("Tower%02d/Tower.plist", theme)))
        Util.loadSheet(Paths.get("Tower", "Tower.plist"))
    end
    local meta = self._map and self._map.meta or {}
    for i0, obj in ipairs(meta) do
        local i = i0 - 1
        local group = (obj.name:sub(1, 6) == "Konoha") and "Konoha" or "Akatsuki"
        local isCenter = obj.name:find("Center") ~= nil
        local tower = Element.Tower.create(self)
        tower:setID(isCenter and "Center" or "Tower", "Tower", group)
        tower._towerOrder = isCenter and 0 or (tonumber(obj.name:match("Tower(%d)")) or 1)
        local cx = obj.x + obj.w / 2
        local cy = obj.y + obj.h / 2
        tower:setPosition(cx, cy)
        tower._charNO = i + 1
        if group == "Akatsuki" then
            tower._isFlipped = true
            tower:setFlipX(true)
        end
        if i == 1 or i == 4 then
            tower._maxHP = (Defines.Cheats > 10) and 80000 or 50000
            tower._hp = tower._maxHP
        end
        tower:setHPbar()
        tower:idle()
        self._TowerArray[#self._TowerArray + 1] = tower
        self:_registerUnit(tower)
        self:addChild(tower.node, -math.floor(cy))
        if self.hud then self.hud:addTowerIcon(tower) end
    end
end

function GameLayer:onKaichang()
    if self.hud then self.hud:onKaichang() end
    if KTools.isVoice() then
        Audio.playEffect(self._isHardCoreGame and "asset/Audio/Menu/battle_start1.ogg" or "asset/Audio/Menu/battle_start.ogg")
    end
    self:scheduleOnce("onGameStart", 0.75, function(g) g:onGameStart() end)
end

function GameLayer:onGameStart()
    if self.hud then
        self.hud:initHud(self.currentPlayer)
        self.hud:onGameStart()

        if not self._shotSaved then
            Transitions.hudIn(self.hud.node)
        end
    end

    for _, hero in ipairs(self._CharacterArray) do
        if hero._role == "Com" then

            if not (self.testing and hero == self.testingDummy and self.testingStay) then
                hero:doAI()
            end
        end
    end
    self:schedule("updateGameTime", 1.0, function(g) g:updateGameTime() end)
    self:schedule("checkBackgroundMusic", 2.0, function(g) g:checkBackgroundMusic() end)
    if not self.testing and not self.endless then
        self:schedule("addFlog", 15.0, function(g) g:addFlog() end)
        self:initFlogs()
    end

    if self.autoPlay then self:_setKeepScreenOn(true) end
end

function GameLayer:updateGameTime()
    self._second = self._second + 1
    self.totalTM = self.totalTM + 1
    if self._second >= 60 then
        self._second = self._second - 60
        self._minute = self._minute + 1
    end
    if self.hud then
        self.hud:setGameClock(self._minute, self._second)
    end
    if self.endless and self.endlessMinutes then
        local remain = self.endlessMinutes * 60 - self.totalTM
        if self.hud and self.hud.setEndlessClock then
            self.hud:setEndlessClock(math.max(0, remain))
        end
        if remain <= 0 and not self._gameOverFired then
            local tk = self.teamKills or { Konoha = 0, Akatsuki = 0 }
            local pg = self.zhenying > 0 and "Konoha" or "Akatsuki"
            local eg = pg == "Konoha" and "Akatsuki" or "Konoha"
            self:onGameOver((tk[pg] or 0) >= (tk[eg] or 0))
        end
    end
end

function GameLayer:checkBackgroundMusic()
    if not KTools.isBGM() then return end
    if Audio.isMusicPlaying() then return end

    local stageMusic, stageVol = MugenStage.music()
    if stageMusic then
        Audio.playMusic(stageMusic, true, 0.7 * (stageVol or 1))
        return
    end
    if not self._isHardCoreGame then
        Audio.playMusic("asset/Audio/Music/Battle1.mp3", false)
    else
        local track
        if self._playNum == 0 then
            track = 2 + self.randomMap * 3
        elseif self._playNum == 1 then
            track = 3 + self.randomMap * 3
        else
            track = 1 + self.randomMap * 3
        end
        Audio.playMusic(string.format("asset/Audio/Music/Battle%d.mp3", track), false)
        self._playNum = self._playNum + 1
        if self._playNum > 2 then self._playNum = 0 end
    end
end

local FLOG_LANES = { 176, 154.67, 133.33, 80, 58.67, 37.33 }

function GameLayer:_spawnFlog(group, name, x, laneY)
    local flog = Element.Flog.create(self)
    flog:setID(name, "Flog", group)
    flog._mainPosY = laneY
    flog:setPosition(x, laneY)
    if group == "Akatsuki" then
        flog._isFlipped = true
        flog:setFlipX(true)
    end
    flog:setHPbar()
    flog:idle()
    if group == "Konoha" then
        self._KonohaFlogArray[#self._KonohaFlogArray + 1] = flog
    else
        self._AkatsukiFlogArray[#self._AkatsukiFlogArray + 1] = flog
    end
    self:_registerUnit(flog)
    self:addChild(flog.node, -math.floor(laneY))
    flog:doAI()
    return flog
end

function GameLayer:_flogNames()

    local kName = "KotetsuFlog"
    local aName = "KotetsuFlog"
    if self.aEXPBound >= 100 then kName = "KakashiFlog"
    elseif self.aEXPBound >= 50 then kName = "IzumoFlog" end
    if self.kEXPBound >= 100 then aName = "KakashiFlog"
    elseif self.kEXPBound >= 50 then aName = "IzumoFlog" end
    return kName, aName
end

function GameLayer:initFlogs()
    self:addFlog()
end

function GameLayer:addFlog()
    local kName, aName = self:_flogNames()
    for i = 1, 6 do
        self:_spawnFlog("Konoha", kName, 416, FLOG_LANES[i])
        self:_spawnFlog("Akatsuki", aName, 2656, FLOG_LANES[i])
    end
end

function GameLayer:checkTower()
    if self.endless then return end
    local kCount, aCount = 0, 0
    for _, tower in ipairs(self._TowerArray) do
        if tower._actionState ~= ST.DEAD then
            if tower._group == "Konoha" then kCount = kCount + 1
            else aCount = aCount + 1 end
        end
    end

    if aCount == 2 then self.kEXPBound = 50 end
    if aCount == 1 then self.kEXPBound = 100 end
    if kCount == 2 then self.aEXPBound = 50 end
    if kCount == 1 then self.aEXPBound = 100 end

    for _, hero in ipairs(self._CharacterArray) do
        if hero._role == "Com" then
            if hero._group == "Konoha" then
                hero.battleCondiction = kCount - aCount
                hero.isBaseDanger = (kCount == 1)
            else
                hero.battleCondiction = aCount - kCount
                if self._isHardCoreGame then
                    hero.isBaseDanger = (aCount == 1)
                end
            end
        end
    end
    if kCount == 0 or aCount == 0 then
        local playerGroup = self.zhenying > 0 and "Konoha" or "Akatsuki"
        local win = (playerGroup == "Konoha" and aCount == 0) or (playerGroup == "Akatsuki" and kCount == 0)
        self:onGameOver(win)
    end
end

function GameLayer:initGard()
    if self._isGuardian then return end
    self._isGuardian = true
    local name = (Util.random(2) == 0) and "Roshi" or "Han"
    local playerGroup = self.zhenying > 0 and "Konoha" or "Akatsuki"
    local group = (playerGroup == "Konoha") and "Akatsuki" or "Konoha"
    local x = (playerGroup == "Konoha") and 2800 or 272
    local gard = Element.Hero.create(self)
    gard:setID(name, "Com", group)
    gard._spawnPoint = { x = x, y = 80 }
    gard:setPosition(x, 80)
    gard._level = 6
    gard._charNO = 7
    if group == "Akatsuki" then
        gard._isFlipped = true
        gard:setFlipX(true)
    end
    gard:setHPbar()
    gard:setShadows()
    gard:setSkillEffect("smk")
    self:addCharacter(gard)
    gard:idle()
    gard:doAI()
    return gard
end

function GameLayer:onGameOver(isWin)
    if Defines.CError == 1 then return end
    if self._gameOverFired then return end
    self._gameOverFired = true
    if ReEngineSetInBattle then ReEngineSetInBattle(false) end

    self:_endCinematic(true)

    MugenStage.endBattle()
    print("[ReEngine] game over scene opened (win=" .. tostring(isWin) .. ")")
    self:_setKeepScreenOn(false)
    local GameOver = require "game.GameOver"
    local scene = GameOver.createScene(self, isWin, self:_makeSnapshot())
    ax.Director:getInstance():pushScene(scene)
end

function GameLayer:onEnterSurrender()
    if self._isSurrender then
        self:onGameOver(false)
    end
end

-- Pause "Back To Menu" during a running battle counts as a
-- defeat: the result screen shows DEFEAT instead of a clean
-- exit, even a few seconds in. Deliberately not _isSurrender,
-- whose long-battle kill comparison could flip it to victory.
-- Other pause exits (char/map/game-mode) stay clean.
function GameLayer:onBackToMenuDefeat()
    if self._gameOverFired then return false end
    self._backToMenuDefeat = true
    print("[ReEngine] pause back to menu during battle: defeat result")
    self:onGameOver(false)
    return true
end

function GameLayer:_testingMugenClamp()
    local gy = self.testingGroundY or 112
    for _, u in ipairs(self._allUnits or {}) do
        local role = u._role
        if not u._removed and (role == "Player" or role == "Com"
            or role == "Mon" or role == "Clone"
            or role == "Summon") then
            local st = u._actionState
            if st == ST.FLOAT or st == ST.JUMP
                or st == ST.AIRHURT then
                u._originY = gy
                if u.y < gy then u:setPosition(u.x, gy) end
            elseif u.y ~= gy then
                u:setPosition(u.x, gy)
            end

            if self._mugenArenaL and u.x < self._mugenArenaL then
                u:setPosition(self._mugenArenaL, u.y)
            end
            if self._mugenArenaR and u.x > self._mugenArenaR then
                u:setPosition(self._mugenArenaR, u.y)
            end
            if u._velocity then u._velocity.y = 0 end

            if u._syncAttachments then u:_syncAttachments() end
        end
    end
end

-- Camera follow; MUGEN stages clamp it to the covered stage rect.
function GameLayer:updateViewPoint(dt)

    if Cinematic.viewPoint(self) then return end

    if self.testing then
        local centerX = (self.mapWidthPx or 3072) / 2
        if self.testingMugen then

            local p, d = self.currentPlayer, self.testingDummy
            if not self._mugenBounds then
                self._mugenBounds = MugenStage.bounds()

                local gyTrue = MugenStage.groundY()
                if gyTrue then
                    if gyTrue < -40 then gyTrue = -40 end
                    if gyTrue > 280 then gyTrue = 280 end
                    self.testingGroundY = gyTrue
                end
            end
            local b = self._mugenBounds
            if not b then

                local halfW = self.testingStageHalfW
                if not halfW or halfW < W / 2 then
                    halfW = W * 0.7
                end
                b = { covL = -halfW, covR = halfW, covB = -400,
                    covT = 720, camL = -100000, camR = 100000,
                    tension = 0, vFollow = 0, floorTension = 0,
                    camUpMax = 0, playerL = -100000,
                    playerR = 100000, screenEdge = 45,
                    zoomOutRatio = 0 }
                self._mugenBounds = b
            end
            local gy = self.testingGroundY or 40

            local zoomMin = W / math.max(8, b.covR - b.covL)
            if b.covT > gy then
                zoomMin = math.max(zoomMin,
                    (H - gy) / (b.covT - gy))
            end
            if b.covB < gy then
                zoomMin = math.max(zoomMin, gy / (gy - b.covB))
            end
            zoomMin = math.max(zoomMin * 1.02,
                b.zoomOutRatio or 0)
            local zoomMax = math.max(1.18, zoomMin * 1.2)
            local edge = math.max(45, b.screenEdge or 0)
            if edge > W / 4 then edge = W / 4 end

            local bc = (b.camL + b.camR) / 2
            if bc < b.covL then bc = b.covL end
            if bc > b.covR then bc = b.covR end

            local feasL = math.max(b.covL + W / (2 * zoomMin),
                b.camL)
            local feasR = math.min(b.covR - W / (2 * zoomMin),
                b.camR)
            if feasL <= feasR then
                if bc < feasL then bc = feasL end
                if bc > feasR then bc = feasR end
            else
                bc = (b.covL + b.covR) / 2
            end
            local arenaHalf = (W / 2 - edge) / zoomMin
            local arenaL = centerX + bc - arenaHalf
            local arenaR = centerX + bc + arenaHalf
            local hardL = centerX
                + math.max(b.covL + 16, b.playerL)
            local hardR = centerX
                + math.min(b.covR - 16, b.playerR)
            if hardR - hardL >= 200 then
                if arenaL < hardL then arenaL = hardL end
                if arenaR > hardR then arenaR = hardR end
                if arenaL > centerX - 80 then
                    arenaL = math.max(hardL, centerX - 80)
                end
                if arenaR < centerX + 80 then
                    arenaR = math.min(hardR, centerX + 80)
                end
            end
            self._mugenArenaL, self._mugenArenaR = arenaL, arenaR
            self._mugenZoomMin = zoomMin
            for _, u in ipairs({ p, d }) do
                if u then
                    if u.x < arenaL then
                        u:setPosition(arenaL, u.y)
                    end
                    if u.x > arenaR then
                        u:setPosition(arenaR, u.y)
                    end
                end
            end
            local focus, sep = centerX, 128
            if p and d then
                focus = (p.x + d.x) / 2
                sep = math.abs(d.x - p.x)
            elseif p then
                focus = p.x
            end
            local target = 420 / (sep + 260)
            if target > zoomMax then target = zoomMax end
            if target < zoomMin then target = zoomMin end

            do
                local eL = math.max(
                    centerX + b.covL + W / (2 * target),
                    centerX + b.camL)
                local eR = math.min(
                    centerX + b.covR - W / (2 * target),
                    centerX + b.camR)
                if eL > eR then
                    eL = centerX + b.covL + W / (2 * target)
                    eR = centerX + b.covR - W / (2 * target)
                    if eL > eR then eL, eR = focus, focus end
                end
                local fEst = focus
                if fEst < eL then fEst = eL end
                if fEst > eR then fEst = eR end
                local maxDist = 0
                if p then
                    maxDist = math.max(maxDist,
                        math.abs(p.x - fEst))
                end
                if d then
                    maxDist = math.max(maxDist,
                        math.abs(d.x - fEst))
                end
                if maxDist > 0 then
                    local sFit = (W / 2 - edge) / maxDist
                    if target > sFit then
                        target = math.max(zoomMin, sFit)
                    end
                end
            end
            local step = dt and dt > 0 and dt or 0
            local k = 1 - math.exp(-3.0 * step)
            local s = self._mugenZoomScale
                or math.min(zoomMax, math.max(1, zoomMin))
            s = s + (target - s) * k
            if s < zoomMin then s = zoomMin end
            if s > zoomMax then s = zoomMax end
            self._mugenZoomScale = s

            local covFL = centerX + b.covL + W / (2 * s)
            local covFR = centerX + b.covR - W / (2 * s)
            if covFL > covFR then
                covFL = centerX + (b.covL + b.covR) / 2
                covFR = covFL
            end
            local fL = math.max(covFL, centerX + b.camL)
            local fR = math.min(covFR, centerX + b.camR)
            if fL > fR then fL, fR = covFL, covFR end

            local fx0 = self._mugenFocusX
            if fx0 and (b.tension or 0) > 0 then
                local dead = math.min(b.tension,
                    math.max(0, (W / 2 - edge) / s - sep / 2))
                if math.abs(focus - fx0) <= dead then
                    focus = fx0
                end
            end
            if focus < fL then focus = fL end
            if focus > fR then focus = fR end
            local fx = fx0 or focus
            fx = fx + (focus - fx) * (1 - math.exp(-5.0 * step))
            if fx < fL then fx = fL end
            if fx > fR then fx = fR end
            self._mugenFocusX = fx

            local height = 0
            if p then height = math.max(height, p.y - gy) end
            if d then height = math.max(height, d.y - gy) end
            local upTarget = 0
            if height > (b.floorTension or 0) then
                upTarget = (b.vFollow or 0)
                    * (height - b.floorTension)
            end
            local upMax = math.min(b.camUpMax or 0,
                math.max(0, b.covT - (gy + (H - gy) / s)))
            if upTarget > upMax then upTarget = upMax end
            local up = self._mugenCamUp or 0
            up = up + (upTarget - up)
                * (1 - math.exp(-5.0 * step))
            if up < 0 then up = 0 end
            if up > upMax then up = upMax end
            self._mugenCamUp = up
            local pivotY = gy - up * s
            self._mugenPivotY = pivotY
            self.node:setScale(s)
            self.node:setPosition(W / 2 - fx * s, pivotY - gy * s)
            return
        end
        local arenaL = centerX - W / 2 + 20
        local arenaR = centerX + W / 2 - 20
        for _, u in ipairs({ self.currentPlayer, self.testingDummy }) do
            if u then
                if u.x < arenaL then u:setPosition(arenaL, u.y) end
                if u.x > arenaR then u:setPosition(arenaR, u.y) end
            end
        end
        self.node:setPosition(W / 2 - centerX, 0)
        return
    end
    local focus = self.ougisChar or self.controlChar or self.currentPlayer
    if not focus then return end
    local x = focus.x
    local half = W / 2
    if x < half then x = half end
    if x > self.mapWidthPx - half then x = self.mapWidthPx - half end
    self.node:setPosition(half - x, 0)

end

function GameLayer:shakeScreen()
    local nx, ny = self.node:getPosition()
    self.node:runAction(ax.Sequence:create({
        ax.MoveBy:create(0.0125, ax.p(6, 0)),
        ax.MoveBy:create(0.0125, ax.p(-12, 0)),
        ax.MoveBy:create(0.0125, ax.p(6, 0)),
        ax.MoveBy:create(0.0125, ax.p(0, 0)),
    }))
end

function GameLayer:getSkillFinish()
    return self._skillFinish
end

function GameLayer:setSkillFinish(v)
    self._skillFinish = v
end

function GameLayer:attackButtonClick(attackType)

    if self.autoPlay then return end

    if self._cineCaster then return end
    if attackType == AB.NAttack then
        self._isAttackButtonRelease = false
    end
    if not self.currentPlayer then return end
    if attackType == AB.Item1 then
        self.currentPlayer:setItem(attackType)
    else
        self.currentPlayer:attack(attackType)
    end

    -- Skill04/05 vibration is always active (no settings
    -- toggle since Build113); the runtime queues the buzz
    -- unconditionally, this trigger is the only gate.
    if (attackType == AB.OUGIS1 or attackType == AB.OUGIS2)
        and ReEngineVibrate then
        ReEngineVibrate(70)
    end
end

function GameLayer:attackButtonRelease()
    self._isAttackButtonRelease = true
end

function GameLayer:JoyStickUpdate(direction)
    if self.autoPlay then return end
    if self.ougisChar then return end

    if self._cineCaster then return end

    local player = self.currentPlayer
    if player then
        if self.testingMugen then

            if math.abs(direction.x or 0) < 0.25 then
                if player._actionState == ST.WALK then
                    player:idle()
                end
                return
            end
            direction = { x = direction.x, y = 0 }
        end
        player:walk(direction)
    end
end

function GameLayer:JoyStickRelease()
    if self.autoPlay then return end
    local player = self.currentPlayer
    if player and player._actionState == ST.WALK then
        player:idle()
    end
end

function GameLayer:clearDoubleClick()
    if self.hud and self.hud.skill1Button then
        local btn = self.hud.skill1Button
        if btn._isDoubleSkill and btn._clickNum >= 1 then
            btn:resetFreeze()
            btn:beganAnimation()
        end
    end
end

function GameLayer:setOugis(sender)
    if self.hud and self.hud.ougisLayer then return end
    self.ougisChar = sender

    for _, u in ipairs(self._allUnits) do
        u:pauseSchedulerAndActions()
    end
    self._ougisPaused = true
    self:updateViewPoint(0)

    if not self.testingMugen then
        local blend = ax.LayerColor:create(ax.c4b(0, 0, 0, 200))

        if self._cineCaster then
            Cinematic.syncBlend(self, blend)
        else
            blend:setPosition(-self.node:getPositionX(), 0)
        end
        self.node:addChild(blend, Defines.currentCutTag)
        self._ougisBlend = blend
    end
    sender.node:setLocalZOrder(2000)
    if KTools.isVoice() then
        Audio.playEffect(string.format("asset/Audio/Ougis/%s_ougis.mp3", sender._character))
    end
    if self.hud then
        self.hud:setOugis(sender, sender._group)
    end
end

function GameLayer:removeOugis()
    local sender = self.ougisChar
    if sender then
        sender.node:setLocalZOrder(-math.floor(sender.y))
    end
    if self._ougisBlend then
        self._ougisBlend:removeFromParent()
        self._ougisBlend = nil
    end
    if self._ougisPaused then
        for _, u in ipairs(self._allUnits) do
            u:resumeSchedulerAndActions()
        end
        self._ougisPaused = false
    end
    self.ougisChar = nil
end

function GameLayer:_beginCinematic(caster, rawValue)
    Cinematic.begin(self, caster, rawValue)
end

function GameLayer:_endCinematic(snap)
    Cinematic.endCinematic(self, snap)
end

-- Freezes the battle into a snapshot for pause/gear overlays.
function GameLayer:_makeSnapshot()
    if not (ax.RenderTexture and self.bgLayer and self.bgLayer.node) then
        return nil
    end
    local ok, snap = pcall(function()
        local rt = ax.RenderTexture:create(W, H)
        if not rt then return nil end
        rt:begin()
        self.bgLayer.node:visit()
        self.node:visit()
        rt:endToLua()

        pcall(function()
            local renderer = ax.Director:getInstance():getRenderer()
            if renderer and renderer.render then renderer:render() end
            if self._snapshotRT then self._snapshotRT:release() end
            rt:retain()
            self._snapshotRT = rt
        end)
        local spr = rt:getSprite()
        if spr then
            spr:setAnchorPoint(ax.p(0, 0))
            spr:setPosition(0, 0)

            pcall(function() spr._isSnapshotSprite = true end)
        end
        return spr
    end)
    if ok then return snap end
    return nil
end

function GameLayer:_armSnapshotRefresh()
    if self._recreatedListener then return end
    local ok, listener = pcall(function()
        return ax.EventListenerCustom:create("event_renderer_recreated",
            function() self._snapshotStale = true end)
    end)
    if ok and listener then
        self._recreatedListener = listener
        ax.Director:getInstance():getEventDispatcher()
            :addEventListenerWithFixedPriority(listener, 1)
    end
end

function GameLayer:_refreshSnapshotFor(layer)
    if not self._snapshotStale then return end
    self._snapshotStale = false
    local spr = self:_makeSnapshot()
    if spr and layer._snapshot ~= spr then
        if layer._snapshot then layer._snapshot:removeFromParent() end
        layer._snapshot = spr
        layer.node:addChild(spr, 0)
        print("[ReEngine] snapshot refreshed after renderer recreation")
    end
end

function GameLayer:onPause()

    print("[ReEngine] pause opened")
    local PauseLayer = require "game.PauseLayer"
    ax.Director:getInstance():pushScene(PauseLayer.createScene(self, self:_makeSnapshot()))
end

function GameLayer:onGear()

    if self._cineCaster then return end

    print("[ReEngine] gear opened")
    local GearLayer = require "game.GearLayer"
    ax.Director:getInstance():pushScene(GearLayer.createScene(self, self:_makeSnapshot()))
end

function GameLayer:setCoin(amount)
    if self.hud then self.hud:setCoin(amount) end
end

function GameLayer:setHPLose(percent)
    if self.hud then self.hud:setHPLose(percent) end
end

function GameLayer:isHudSubject(unit)
    return unit ~= nil and (unit._role == "Player" or unit == self.currentPlayer)
end

function GameLayer:_setKeepScreenOn(on)
    if self._keepScreenOn == on then return end
    self._keepScreenOn = on
    if re_set_keep_screen_on then re_set_keep_screen_on(on) end
end

function GameLayer:_testingUpkeep()
    local p = self.currentPlayer
    if not p then return end
    p._isCanSkill1, p._isCanSkill2, p._isCanSkill3 = true, true, true
    p._ckr = 45000
    p._ckr2 = 50000
    p._isCanOugis1, p._isCanOugis2 = true, true
    if self.hud then self.hud:updateProgressMark(p) end

    if self.hud then
        for _, btn in ipairs({ self.hud.skill1Button, self.hud.skill2Button,
            self.hud.skill3Button, self.hud.skill4Button, self.hud.skill5Button }) do
            if btn and btn.TimeCout then btn:resetFreeze() end
        end
    end

    if self.testingStay then
        for _, u in ipairs(self._allUnits) do
            if u._hpBar and u._hpBar.node:isVisible() then
                u._hpBar.node:setVisible(false)
            end
        end
    end

    local dummy = self.testingDummy
    if dummy and self.testingStay and dummy._actionState ~= ST.DEAD then
        local sx = (self.mapWidthPx or 3072) / 2 + 64
        local sy = self.testingMugen and (self.testingGroundY or 112)
            or 112
        local dx, dy = sx - dummy.x, sy - dummy.y
        if math.abs(dx) > 4 or math.abs(dy) > 4 then
            if dummy._actionState == ST.IDLE or dummy._actionState == ST.WALK then
                local len = math.sqrt(dx * dx + dy * dy)
                dummy:walk({ x = dx / len, y = dy / len })
            end
        elseif dummy._actionState == ST.WALK then
            dummy:idle()
        end
    end

    if dummy and dummy._actionState ~= ST.DEAD
        and (dummy._actionState == ST.IDLE
            or dummy._actionState == ST.WALK) then
        local faceLeft = p.x < dummy.x
        if dummy._isFlipped ~= faceLeft then
            dummy._isFlipped = faceLeft
            dummy:setFlipX(faceLeft)
        end
    end
end

function GameLayer:_leaveBattle()
    if ReEngineSetInBattle then ReEngineSetInBattle(false) end

    self:_endCinematic(true)
    self:_setKeepScreenOn(false)
    MugenStage.endBattle()
    self._started = false

    if self.hud and self.hud.clearReports then
        self.hud:clearReports()
    end
    for _, unit in ipairs(self._allUnits) do
        unit._acceptsAttack = false
        unit:unscheduleAllSelectors()
        unit:stopAllActions()
    end

    Audio.stopMusic()
    if self._snapshotRT then
        pcall(function() self._snapshotRT:release() end)
        self._snapshotRT = nil
    end
    self._isSurrender = false
    self._isExiting = true
end

local function leaveTo(scene, fromBlack)
    if fromBlack then
        ax.Director:getInstance():replaceScene(scene)
        Transitions.reveal(scene, 0.40)
    else
        Transitions.replace(scene, Transitions.DUR.exit)
    end
end

function GameLayer:onLeftToMenu(fromBlack)
    self:_leaveBattle()
    local StartMenu = require "game.StartMenu"
    leaveTo(StartMenu.createScene(), fromBlack)
end

function GameLayer:onLeftToSelect(fromBlack)
    local mode = nil
    if type(self.mode) == "table" then
        mode = {}
        for k, v in pairs(self.mode) do mode[k] = v end
    end
    self:_leaveBattle()
    print("[ReEngine] back to char selection: kind="
        .. tostring(mode and mode.kind)
        .. " teamSize=" .. tostring(mode and mode.teamSize)
        .. " endless=" .. tostring(mode and mode.endless))
    local NetworkLayer = require "game.NetworkLayer"
    leaveTo(NetworkLayer.createScene(mode), fromBlack)
end

function GameLayer.createScene()
    local scene = ax.Scene:create()
    local game = GameLayer.create()
    local BGLayer = require "game.BGLayer"
    local bg = BGLayer.create(game)
    game.bgLayer = bg
    local HudLayer = require "game.HudLayer"
    local hud = HudLayer.create(game)
    game.hud = hud
    scene:addChild(bg.node, Defines.BgTag)
    scene:addChild(game.node, Defines.GlTag)
    scene:addChild(hud.node, Defines.HudTag)

    MugenStage.attach(game, bg)
    game:_armSnapshotRefresh()

    game._scene = scene
    scene:scheduleUpdateWithPriorityLua(function(dt)
        if game._started then game:update(dt) end
    end, 0)
    return scene, game, hud, bg
end

return GameLayer
