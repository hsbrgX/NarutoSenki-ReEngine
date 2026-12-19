-- Pause menu over a battle snapshot.
local Defines = require "game.Defines"
local Audio = require "game.Audio"
local Util = require "game.util"
local Paths = require "game.Paths"
local TitleText = require "game.TitleText"
local ModernUI = require "game.ModernUI"
local Transitions = require "game.Transitions"

local W, H = Defines.W, Defines.H

local PauseLayer = {}
PauseLayer.__index = PauseLayer

PauseLayer.TEXT_PATH = "asset/UI/pause.txt"
PauseLayer.DEFAULT_FONT = Paths.get("Font", "Morika.ttf")

PauseLayer.DEFAULTS = {
    resume = "Resume",
    backToCharSelection = "Back to Char Selection",
    backToMapSelection = "Back to Map Selection",
    backToGameMode = "Back to Game Mode",
    backToMenu = "Back To Menu",
}

local LAYOUT = {
    buttonW = 248, buttonH = 38,
    pitch = 47, topY = 47,
    pitch4 = 44, topY4 = 66,
    pitch5 = 42, topY5 = 84,
}
PauseLayer.LAYOUT = LAYOUT

function PauseLayer.layoutFor(count)
    local pitch = count >= 5 and LAYOUT.pitch5
        or (count >= 4 and LAYOUT.pitch4 or LAYOUT.pitch)
    local topY = count >= 5 and LAYOUT.topY5
        or (count >= 4 and LAYOUT.topY4 or LAYOUT.topY)
    local ys = {}
    for i = 1, count do ys[i] = topY - (i - 1) * pitch end
    return { pitch = pitch, topY = topY, ys = ys,
        buttonW = LAYOUT.buttonW, buttonH = LAYOUT.buttonH }
end

function PauseLayer.buttonKeys(isTester)
    local keys = { "resume", "backToCharSelection" }
    if isTester then keys[#keys + 1] = "backToMapSelection" end
    keys[#keys + 1] = "backToGameMode"
    keys[#keys + 1] = "backToMenu"
    return keys
end

local function trim(s)
    return (s or ""):match("^%s*(.-)%s*$") or ""
end

function PauseLayer.parseText(text)
    local values = {}
    for line in ((text or "") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        local body = trim(line)
        if body ~= "" and body:sub(1, 1) ~= "#" then
            local key, value = body:match("^([^=]+)=(.*)$")
            if key then
                key, value = trim(key), trim(value)
                if key ~= "" and value ~= "" then
                    values[key] = value:gsub("\\n", "\n")
                end
            end
        end
    end
    return values
end

local function numberIn(values, key, fallback)
    local n = tonumber(values[key])
    if n and n >= 8 and n <= 40 then return n end
    return fallback
end

local function colorIn(values, key, fallback)
    local raw = trim(values[key] or ""):lower()
    local named = {
        white = { 255, 255, 255, 255 },
        black = { 0, 0, 0, 255 },
        gold = { 255, 220, 80, 255 },
    }
    if named[raw] then return named[raw] end
    local parts = {}
    for p in raw:gmatch("[^,]+") do parts[#parts + 1] = tonumber(trim(p)) end
    if #parts >= 3 and parts[1] and parts[2] and parts[3] then
        local out = {}
        for i = 1, 4 do
            local n = math.floor((parts[i] or 255) + 0.5)
            out[i] = n < 0 and 0 or (n > 255 and 255 or n)
        end
        return out
    end
    return fallback
end

function PauseLayer.loadText()
    local text = nil
    pcall(function() text = Util.readText(PauseLayer.TEXT_PATH) end)
    local values = PauseLayer.parseText(text)
    local spec = {
        values = values,
        titleSize = numberIn(values, "titleSize", 20),
        buttonSize = numberIn(values, "buttonSize", 20),
        color = colorIn(values, "color", { 255, 240, 214, 255 }),
    }
    function spec.text(key)
        if values[key] then return values[key] end
        if key == "title" then return TitleText.text("pause") end
        return PauseLayer.DEFAULTS[key] or key
    end

    local seen, candidates = {}, {}
    if values.font then candidates[#candidates + 1] = values.font end
    for _, path in ipairs({ PauseLayer.DEFAULT_FONT,
            Paths.get("Font", "Menu.ttf"),
            Paths.get("Font", "report.ttf") }) do
        candidates[#candidates + 1] = path
    end
    for _, path in ipairs(candidates) do
        if type(path) == "string" and path ~= "" then
            local norm = Paths.normalize(path)
            if norm and not seen[norm] then
                seen[norm] = true
                if Util.fileExists(norm) then spec.font = norm break end
            end
        end
    end
    if values.font and spec.font ~= Paths.normalize(values.font) then
        print("[ReEngine] pause font: " .. tostring(values.font)
            .. " not found, using " .. tostring(spec.font or "1.fnt"))
    end
    return spec
end

local function tryTtf(text, font, size)
    local label = nil
    pcall(function()
        label = ax.Label:createWithTTF(text or "", font, size)
    end)
    return label
end

local function toSDF(label)
    if not label or not label.getTTFConfig or not label.setTTFConfig then return end
    pcall(function()
        local cfg = label:getTTFConfig()
        if type(cfg) ~= "table" then return end
        cfg.distanceFieldEnabled = true
        cfg.outlineSize = 0
        label:setTTFConfig(cfg)
    end)
end

local function pauseLabel(spec, key, size, color, maxW, outline)
    local text = spec.text(key)
    local label, used = nil, nil
    if spec.font then
        label = tryTtf(text, spec.font, size)
        if not label and Util.path(spec.font) ~= spec.font then
            label = tryTtf(text, Util.path(spec.font), size)
        end
        if label then used = spec.font end
    end
    if label then
        toSDF(label)
        label:setTextColor(ax.c4b(color[1], color[2], color[3],
            color[4] or 255))
        if outline and label.enableOutline then
            pcall(function()
                label:enableOutline(ax.c4b(0, 0, 0, 255), 1)
            end)
        end
    else

        label = Util.bmLabel(text, "asset/Font/1.fnt", size * 0.028)
        if label then used = "asset/Font/1.fnt" end
    end
    if not label then return nil end
    local base = label:getScaleX() or 1
    if maxW and maxW > 0 then
        local w = label:getContentSize().width * base
        if w > maxW and w > 0 then label:setScale(base * maxW / w) end
    end
    label._pauseKey = key
    label._pauseText = text
    label._pauseFont = used
    label._pauseSize = size
    label._pauseSeatY = (used and used:lower():find("morika", 1, true))
        and -0.10 * size * ((label:getScaleX() or 1) / base) or 0
    return label
end
PauseLayer._label = pauseLabel

function PauseLayer.createScene(gameLayer, snapshot)
    local self = setmetatable({}, PauseLayer)
    self.GL = gameLayer
    PauseLayer.lastInstance = self
    self.node = ax.Node:create()

    self._spec = PauseLayer.loadText()
    Audio.stopAllEffects()
    Audio.pauseMusic()

    for _, entry in ipairs({
        { "loadMenuFrames", Util.loadMenuFrames },
        { "loadResultFrames", Util.loadResultFrames },
    }) do
        local ok, err = pcall(entry[2])
        if not ok then
            print("[ReEngine] WARNING " .. entry[1] .. " raised: " .. tostring(err))
        end
    end

    if snapshot then
        self._snapshot = snapshot
        self.node:addChild(snapshot, 0)
    end
    local blend = ax.LayerColor:create(ax.c4b(0, 0, 0, 150))
    blend:setContentSize(ax.size(W, H))
    self.node:addChild(blend, 1)
    local bar2 = Util.imageSprite("menu_bar2.png") or Util.sprite("menu_bar2.png")
    if bar2 then
        bar2:setAnchorPoint(ax.p(0, 0))
        bar2:setPosition(0, 0)
        Util.coverWidth(bar2, W)
        self.node:addChild(bar2, 2)
    end
    local bar3 = Util.imageSprite("menu_bar3.png") or Util.sprite("menu_bar3.png")
    if bar3 then
        local s = bar3:getContentSize()
        bar3:setAnchorPoint(ax.p(0, 0))
        bar3:setPosition(0, H - s.height)
        Util.coverWidth(bar3, W)
        self.node:addChild(bar3, 2)
    end

    local spec = self._spec
    local title = pauseLabel(spec, "title", spec.titleSize,
        spec.color, W - 24)
    if not title then title = Util.sprite("pause_title.png") end
    if title then
        title:setAnchorPoint(ax.p(0, 0.5))
        title:setPosition(TitleText.titleX(),
            H - 15 + (title._pauseSeatY or 0))
        self.node:addChild(title, 3)
        self._titleLabel = title
    end

    local bw = math.min(LAYOUT.buttonW, W - 32)
    local keys = PauseLayer.buttonKeys(self:_isTester())
    local layout = PauseLayer.layoutFor(#keys)
    self._buttons = {}
    local actions = {
        resume = function() self:_onResume() end,
        backToCharSelection = function() self:_onBackToSelect() end,
        backToMapSelection = function() self:_onBackToMap() end,
        backToGameMode = function() self:_onBackToGameMode() end,
        backToMenu = function() self:_onBackToMenu() end,
    }
    local fields = {
        resume = "_resumeBtn",
        backToCharSelection = "_selectBtn",
        backToMapSelection = "_mapBtn",
        backToGameMode = "_gameModeBtn",
        backToMenu = "_menuBtn",
    }
    for row, key in ipairs(keys) do
        local lab = pauseLabel(spec, key, spec.buttonSize,
            spec.color, bw - 20)
        local holder = ModernUI.button(self.node, W / 2,
            H / 2 + layout.ys[row], bw, LAYOUT.buttonH,
            spec.text(key), actions[key],
            { label = lab, labelY = lab and lab._pauseSeatY or 0 })
        holder._pauseKey = key
        self._buttons[#self._buttons + 1] = holder
        self[fields[key]] = holder
    end

    self._bars = { top = { bar3, title }, bottom = bar2 }
    Transitions.fadeGroup(Transitions.uiOf(self), Transitions.DUR.snapshot)

    Transitions.slideBarsIn(self._bars)
    local scene = ax.Scene:create()
    scene:addChild(self.node)

    scene:scheduleUpdateWithPriorityLua(function(dt) self:_tick(dt) end, 0)
    return scene
end

function PauseLayer:_isTester()
    local gl = self.GL
    return gl ~= nil and (gl.testing
        or Defines.isTester(gl.mode)) and true or false
end
PauseLayer._isTesting = PauseLayer._isTester

function PauseLayer:_tick(_dt)
    if self.GL then self.GL:_refreshSnapshotFor(self) end
end

function PauseLayer:_onResume()
    if self._leaving then return end
    self._leaving = true
    print("[ReEngine] pause resumed")

    Audio.resumeMusic()

    Transitions.slideBarsOut(self._bars,
        { dur = Transitions.DUR.snapshotOut })
    Transitions.fadeGroup(Transitions.uiOf(self),
        Transitions.DUR.snapshotOut, { out = true, onDone = function()
            ax.Director:getInstance():popScene()
            if self.GL and self.GL.hud then
                Transitions.hudIn(self.GL.hud.node)
            end
        end })
end

function PauseLayer:_leaveThroughBlack(land)
    if self._leaving or not self.GL then return end
    self._leaving = true
    Audio.playEffect("asset/Audio/Menu/cancel.ogg")
    Transitions.slideBarsOut(self._bars,
        { dur = Transitions.DUR.popCover + 0.06 })
    Transitions.cover(self.node, Transitions.DUR.popCover + 0.06,
        function()
            ax.Director:getInstance():popScene()
            land(self.GL)
        end)
end

function PauseLayer:_onBackToSelect()
    self:_leaveThroughBlack(function(gl) gl:onLeftToSelect(true) end)
end

local function landClean(gl, scene)
    if gl._leaveBattle then gl:_leaveBattle() end
    ax.Director:getInstance():replaceScene(scene)
    Transitions.reveal(scene, 0.40)
end

local function copyTable(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

function PauseLayer:_onBackToMap()
    local gl = self.GL
    if not gl or not gl._heros or #gl._heros == 0 then
        self:_onBackToSelect()
        return
    end
    local mode = copyTable(gl.mode) or { kind = "testing" }
    local heros = {}
    for i, h in ipairs(gl._heros) do heros[i] = copyTable(h) end
    print("[ReEngine] pause: back to map selection (Tester, "
        .. #heros .. " hero dibawa)")
    self:_leaveThroughBlack(function(g)
        local NetworkLayer = require "game.NetworkLayer"
        landClean(g, NetworkLayer.createScene(mode,
            { openMap = true, pendingHeros = heros }))
    end)
end

function PauseLayer:_onBackToGameMode()
    local kind = self.GL and type(self.GL.mode) == "table"
        and self.GL.mode.kind or nil
    local openMode = kind == "autoplay" and "watch" or "free"
    print("[ReEngine] pause: back to game mode (" .. openMode .. ")")
    self:_leaveThroughBlack(function(gl)
        local StartMenu = require "game.StartMenu"
        landClean(gl, StartMenu.createScene(
            { openMode = openMode }))
    end)
end

function PauseLayer:_onBackToMenu()
    -- Back To Menu mid-battle is a defeat, not a clean exit:
    -- pop the pause scene, then the battle opens its DEFEAT
    -- result screen (its own BACK TO MENU button exits clean).
    -- Only a battle that never started falls back to the menu.
    local gl = self.GL
    if gl and gl._started and not gl._gameOverFired
        and gl.onBackToMenuDefeat then
        print("[ReEngine] pause: back to menu (defeat result)")
        self:_leaveThroughBlack(function(g)
            g:onBackToMenuDefeat()
        end)
        return
    end
    print("[ReEngine] pause: back to menu")
    self:_leaveThroughBlack(function(g)
        local StartMenu = require "game.StartMenu"
        landClean(g, StartMenu.createScene())
    end)
end

return PauseLayer
