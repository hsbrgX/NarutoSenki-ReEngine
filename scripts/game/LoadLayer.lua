-- Loading flow from the selected map to a ready battle.
local Defines = require "game.Defines"
local KTools = require "game.KTools"
local Audio = require "game.Audio"
local Util = require "game.util"
local Paths = require "game.Paths"
local Transitions = require "game.Transitions"
local MenuText = require "game.MenuText"
local Xml = require "game.xml"
local CharacterCheck = require "game.CharacterCheck"

local MugenStage = require "game.MugenStage"

local W, H = Defines.W, Defines.H

local LoadLayer = {}
LoadLayer.__index = LoadLayer

local ENTRY = {
    budgetMs = 12,

    minShow = 1.75,
    bowOut = 0.25,
    battleFade = 0.85,

    startAt = 0.35,
}
LoadLayer.ENTRY = ENTRY

local PER_NAME_EXTRAS = {
    Jiraiya = { chars = { "SageJiraiya" }, ogg = { "SageJiraiya" } },

    SageJiraiya = { chars = { "Jiraiya" } },

    Kankuro = { chars = { "Karasu", "Sanshouuo", "Saso" } },
    Chiyo = { chars = { "Parents" } },
    Kakuzu = { chars = { "MaskRaidon", "MaskFudon", "MaskKadon" } },
    Naruto = { chars = { "RikudoNaruto", "SageNaruto", "Kurama" }, ogg = { "SageNaruto", "RikudoNaruto" } },
    Lee = { chars = { "RockLee" } },
    Tsunade = { chars = { "Slug" } },
    Kakashi = { chars = { "DogWall" } },
    Deidara = { chars = { "Centipede" } },
    Sasuke = { chars = { "ImmortalSasuke" }, ogg = { "ImmortalSasuke" } },
    Kiba = { chars = { "Akamaru" } },
}

local FLOG_SHEETS = {
    "asset/Hero/Flog/KotetsuFlog.plist",
    "asset/Hero/Flog/IzumoFlog.plist", "asset/Hero/Flog/KakashiFlog.plist",
}

LoadLayer.TIPS_PATH = "asset/UI/tips.txt"
local lastTip = nil

function LoadLayer.parseTips(text)
    local tips = {}
    for line in ((text or "") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        local body = line:match("^%s*(.-)%s*$") or ""
        if body ~= "" and body:sub(1, 1) ~= "#" then
            tips[#tips + 1] = body
        end
    end
    return tips
end

function LoadLayer.pickTip(tips, seed)
    if not tips or #tips == 0 then return nil end
    if #tips == 1 then lastTip = tips[1] return tips[1] end
    local t = seed or ((os.time and os.time() or 0) * 1000
        + math.floor((os.clock and os.clock() or 0) * 1000))

    local h = (t % 2147483647) * 48271 % 2147483647
    h = (h + math.floor(t / 97)) * 69621 % 2147483647
    local i = h % #tips + 1
    if tips[i] == lastTip then i = i % #tips + 1 end
    lastTip = tips[i]
    return lastTip
end

function LoadLayer.loadTip(seed)
    local ok, text = pcall(Util.readText, LoadLayer.TIPS_PATH)
    if not ok then return nil end
    return LoadLayer.pickTip(LoadLayer.parseTips(text), seed)
end

function LoadLayer.start(opts)

    if __rust and __rust.set_at_main_menu then
        __rust.set_at_main_menu(false)
    end
    local self = setmetatable({ heros = opts.heros, isHardCore = opts.isHardCore,
        isRandomChar = opts.isRandomChar, mode = opts.mode,
        stageName = opts.stageName, _tipSeed = opts.tipSeed }, LoadLayer)
    LoadLayer.lastInstance = self
    Audio.stopMusic()

    self._sheetJournal = Util.beginSheetJournal()
    self._summonTally = { sheet = 0, caster = 0, individual = 0,
        missing = 0 }
    self.node = ax.Node:create()
    self:_initVisuals()

    for _, entry in ipairs(self:_individualHeroes()) do
        local offsetNote = entry.offsetSegments
            and string.format(", offset.txt aktif: %d segmen",
                entry.offsetSegments) or ""
        if entry.mode == "individual" then
            print(string.format(
                "[ReEngine] sprite %s: mode PNG individual (testing),"
                .. " %d file PNG di folder karakter, tanpa plist,"
                .. " offset otomatis aktif%s",
                entry.name, entry.count, offsetNote))
        else
            print(string.format(
                "[ReEngine] sprite %s: mode campuran, atlas utama +"
                .. " %d PNG individual di folder karakter,"
                .. " offset otomatis aktif untuk PNG individualnya%s",
                entry.name, entry.count, offsetNote))
        end
    end

    print("[ReEngine] battle engine: lua (mode "
        .. tostring(self.mode and self.mode.kind)
        .. (Defines.stageId
            and (", mugen stage " .. tostring(Defines.stageName)
                .. (Defines.stageFloorStem
                    and (", lantai TMX stem "
                        .. Defines.stageFloorStem) or ""))
            or "") .. ")")
    self._steps = self:_preloadSteps()

    local mugenStep = MugenStage.loadStep(self)
    if mugenStep then
        table.insert(self._steps, 1, mugenStep)
    end
    self._stepAt = 0
    self._frames = 0
    self._workMs = 0
    self._worst = { name = "-", ms = 0 }
    self._stepLog = {}
    local scene = ax.Scene:create()
    scene:addChild(self.node)
    self._scene = scene
    self.node:scheduleUpdateWithPriorityLua(function(dt)
        self:_tick(dt or 0)
    end, 0)
    local director = ax.Director:getInstance()
    local running = director:getRunningScene()
    if opts.fromClouds or opts.fromBlack or not running then
        director:replaceScene(scene)
    else
        Transitions.cloudCover(running,
            Transitions.DUR.cloudCover, function()
                director:replaceScene(scene)
            end)
    end
    return self
end

function LoadLayer:_initVisuals()
    local node = self.node
    self._clouds = Transitions.cloudLayer(node, 1, 0)

    self._stageName = self.stageName

    local chrome = ax.Node:create()
    node:addChild(chrome, 1)
    self._chrome = chrome

    local bar2 = Util.imageSprite("menu_bar2.png") or Util.sprite("menu_bar2.png")
    local barH = 25
    if bar2 then
        bar2:setAnchorPoint(ax.p(0, 0))
        bar2:setPosition(0, 0)
        Util.coverWidth(bar2, W)
        node:addChild(bar2, 2)
        barH = bar2:getContentSize().height * bar2:getScaleY()
    end
    local bar3 = Util.imageSprite("menu_bar3.png") or Util.sprite("menu_bar3.png")
    if bar3 then
        local bs = bar3:getContentSize()
        bar3:setAnchorPoint(ax.p(0, 0))
        bar3:setPosition(0, H - bs.height)
        Util.coverWidth(bar3, W)
        node:addChild(bar3, 2)
    end
    self._tip = LoadLayer.loadTip(self._tipSeed)
    if self._tip then
        local lab = MenuText.ttfLabel("Tip: " .. self._tip, 11,
            MenuText.resolveTipFont())
        if lab then
            lab:setAnchorPoint(ax.p(0.5, 0.5))
            lab:setPosition(W / 2, barH / 2)
            lab:setTextColor(ax.c4b(240, 240, 240, 255))

            local w = lab:getContentSize().width
            if w > W - 36 then lab:setScale((W - 36) / w) end
            node:addChild(lab, 3)
            self._tipLabel = lab
        end
    end
    self._barH = barH

    local function hairline(y)
        local d = ax.DrawNode:create()
        d:drawSolidRect(ax.p(0, 0), ax.p(W, 1),
            ax.c4f(0.91, 0.75, 0.38, 0.38))
        d:setPosition(0, y)
        node:addChild(d, 2)
        return d
    end
    local topH = bar3 and bar3:getContentSize().height or 30
    self._bars = { top = { bar3, hairline(H - topH) },
        bottom = { bar2, hairline(barH), self._tipLabel } }
    Transitions.slideBarsIn(self._bars)
end

function LoadLayer:_finishLoading()
    if self._done then return end
    self._done = true
    local dur = ENTRY.bowOut
    Transitions.slideBarsOut(self._bars, { dur = dur })
    Transitions.fadeOut(self._chrome, dur, { onDone = function()
        self:_enterBattle()
    end })
end

function LoadLayer:_individualHeroes()
    if self._individualHeroesCache then
        return self._individualHeroesCache
    end
    local out, seen = {}, {}
    for _, hero in ipairs(self.heros or {}) do
        local name = hero.character
        if name and not seen[name] then
            seen[name] = true
            local ok, mode, count, offsetSegments = pcall(
                CharacterCheck.spriteMode, name)
            if ok and (mode == "individual" or mode == "campuran") then
                out[#out + 1] = { name = name, mode = mode,
                    count = count or 0,
                    offsetSegments = offsetSegments }
            end
        end
    end
    self._individualHeroesCache = out
    return out
end

local summonScanCache = setmetatable({}, { __mode = "k" })

-- Budgeted preload steps, so loading shows real progress without hitching.
function LoadLayer:_preloadSteps()
    local steps = {}

    local seenStep = {}
    local function step(name, fn, key)
        key = key or name
        if seenStep[key] then return end
        seenStep[key] = true
        steps[#steps + 1] = { name = name, fn = fn }
    end
    local function sheet(name, rel)
        step(name, function() Util.loadSheet(rel) end,
            "sheet:" .. rel)
    end
    local seenHero, uniqueNames = {}, {}
    for _, hero in ipairs(self.heros or {}) do
        local name = hero.character
        if name and not seenHero[name] then
            seenHero[name] = true
            uniqueNames[#uniqueNames + 1] = name
            if name ~= "Kiba" and name ~= "Kakuzu" then
                sheet("skill sheet " .. name,
                    "asset/Hero/Skills/" .. name .. "_Skill.plist")
            end
            step("sheet " .. name, function()
                KTools.prepareFileOGG(name)
                Util.loadSheet(Paths.heroDir(name)
                    .. "/" .. name .. ".plist")
            end, "sheet:" .. Paths.heroDir(name)
                .. "/" .. name .. ".plist")
            local extras = PER_NAME_EXTRAS[name]
            if extras then
                for _, extra in ipairs(extras.chars or {}) do
                    local e = extra
                    sheet("sheet " .. e, Paths.heroDir(e)
                        .. "/" .. e .. ".plist")
                end
                for _, ogg in ipairs(extras.ogg or {}) do
                    local o = ogg
                    step("voices " .. o, function()
                        KTools.prepareFileOGG(o)
                    end, "voices:" .. o)
                end
            end
        end
    end
    if self.isHardCore then
        for _, name in ipairs({ "Roshi", "Han" }) do
            local n = name
            step("sheet " .. n, function()
                Util.loadSheet(Paths.heroDir(n)
                    .. "/" .. n .. ".plist")
                KTools.prepareFileOGG(n)
            end, "sheet:" .. Paths.heroDir(n)
                .. "/" .. n .. ".plist")
        end
    end

    local noFlogs = self.mode and (self.mode.kind == "testing"
        or self.mode.endless)
    if not noFlogs then
        for _, rel in ipairs(FLOG_SHEETS) do
            sheet("flog sheet "
                .. (rel:match("([^/]+)%.plist$") or rel), rel)
        end
    end

    do
        local seen, queue = {}, {}
        local function scanXml(rel)
            local parsed = Xml.loadFile(Util.path(rel))
            local found = summonScanCache[parsed]
            if not found then
                found = {}
                for _, action in ipairs(parsed.actions or {}) do
                    for _, item in ipairs(action.items or {}) do
                        if item.kind == "event" and item.value
                            and item.value ~= "" then
                            if item.key == "setMon"
                                or item.key == "setMonGo" then
                                found[#found + 1] = { kind = "Monster",
                                    name = item.value }
                            elseif item.key == "setBullet" then
                                found[#found + 1] = { kind = "Bullet",
                                    name = item.value }
                            end
                        end
                    end
                end
                summonScanCache[parsed] = found
            end
            for _, e in ipairs(found) do queue[#queue + 1] = e end
        end
        for _, name in ipairs(uniqueNames) do
            scanXml(Paths.heroDir(name) .. "/" .. name .. ".xml")
        end
        local qi = 1
        while qi <= #queue do
            local e = queue[qi]; qi = qi + 1
            local key = e.kind .. "/" .. e.name
            if not seen[key] then
                seen[key] = true
                local kind, name = e.kind, e.name
                step("summon " .. key, function()

                    local status = Util.loadSummonSheet(name, kind)
                    local tally = self._summonTally
                    if tally and tally[status] then
                        tally[status] = tally[status] + 1
                    end
                    Xml.loadFile(Util.path(Paths.get("Hero",
                        kind .. "/" .. name .. ".xml")))
                end, "summon:" .. key)
                scanXml(Paths.get("Hero",
                    kind .. "/" .. name .. ".xml"))
            end
        end
    end
    step("effect voices", function()
        KTools.prepareFileOGG("Effect")
        KTools.prepareFileOGG("Ougis")
    end)
    step("battle scene", function() self:_buildBattleScene() end)
    return steps
end

-- Builds the battle scene once preload finishes; battle starts on enter.
function LoadLayer:_buildBattleScene()
    local GameLayer = require "game.GameLayer"
    local scene, game, hud, bgLayer = GameLayer.createScene()
    self._battleScene, self._game = scene, game
    game._isHardCoreGame = self.isHardCore
    game._isRandomChar = self.isRandomChar
    game.mode = self.mode

    game._heros = self.heros
    if self.mode and self.mode.kind == "testing" then
        game.testing = true
        game.testingStay = true

        if MugenStage.active() then
            game.testingMugen = true
            local gy = MugenStage.groundY() or 16
            if gy < 8 then gy = 8 end
            if gy > 80 then gy = 80 end
            game.testingGroundY = gy

            game.testingStageHalfW = MugenStage.halfWidth()
            print(string.format(
                "[ReEngine] Tester MUGEN: %s 1:1,"
                .. " gerak maju-mundur satu garis, kaki di"
                .. " garis tanah stage %.0f px dari bawah",
                tostring(Defines.stageName), gy))
        end
    end

    if self.mode and self.mode.kind == "autoplay" then
        game.autoPlay = true
    end
    if self.mode and self.mode.endless then
        game.endless = true
        game.endlessMinutes = self.mode.endlessMinutes
        game.endlessRespawn = self.mode.endlessRespawn
    end
    for _, s in ipairs(game:initHerosSteps(self.heros)) do
        self._steps[#self._steps + 1] = s
    end
    self._steps[#self._steps + 1] = { name = "backdrop",
        fn = function() bgLayer:initBg() end }
    if game.testing then
        self._steps[#self._steps + 1] = { name = "testing arena",
            fn = function() self:_setupTesting(game, hud) end }
    end

    self._prepareStats = { sheets = 0, decoded = 0, ready = 0,
        unsupported = 0, failed = 0, ms = 0 }
    self._prepareAt = 0
    self._steps[#self._steps + 1] = { name = "prepare batch",
        fn = function()
            local n = Util.prepareSheets(self._sheetJournal)
            if n > 0 then
                print("[ReEngine] prepare batch: " .. n
                    .. " sheet(s) decoded in parallel")
            end
        end }
    self._steps[#self._steps + 1] = self:_prepareSweepStep()
    self._steps[#self._steps + 1] = { name = "prepare summary",
        fn = function() self:_prepareSummary() end }
end

function LoadLayer:_prepareSweepStep()
    local step = { name = "prepare sheets" }
    step.fn = function()
        local journal = self._sheetJournal or {}
        self._prepareAt = (self._prepareAt or 0) + 1
        local rel = journal[self._prepareAt]
        if rel then
            step.name = "prepare " .. (rel:match("([^/]+)$") or rel)
            local ready, ms, state = Util.prepareSheet(rel)
            local stats = self._prepareStats
            stats.sheets = stats.sheets + 1
            stats.ms = stats.ms + (ms or 0)
            if state == "decoded" then
                stats.decoded = stats.decoded + 1
            elseif state == "unsupported" then
                stats.unsupported = stats.unsupported + 1
            elseif ready then
                stats.ready = stats.ready + 1
            else
                stats.failed = stats.failed + 1
                print("[ReEngine] WARNING prepare sheet " .. rel
                    .. ": " .. tostring(state))
            end
        end
        if self._prepareAt < #journal then
            table.insert(self._steps, self._stepAt + 2,
                self:_prepareSweepStep())
        end
    end
    return step
end

function LoadLayer:_prepareSummary()
    Util.endSheetJournal()
    local tally = self._summonTally or {}
    local summons = (tally.sheet or 0) + (tally.caster or 0)
        + (tally.individual or 0) + (tally.missing or 0)
    if summons > 0 then
        print(string.format(
            "[ReEngine] summon sheets: %d summon(s), %d own plist,"
            .. " %d frames in caster sheet, %d PNG individual,"
            .. " %d missing",
            summons, tally.sheet or 0, tally.caster or 0,
            tally.individual or 0, tally.missing or 0))
    end
    local stats = self._prepareStats or {}
    if (stats.unsupported or 0) > 0
        and stats.unsupported == stats.sheets then

        print(string.format(
            "[ReEngine] prepare sheets: %d sheet(s)"
            .. " (runtime decodes on load, nothing to force)",
            stats.sheets or 0))
    else
        print(string.format(
            "[ReEngine] prepare sheets: %d sheet(s),"
            .. " %d decoded now (%.0f ms), %d already ready,"
            .. " %d failed",
            stats.sheets or 0, stats.decoded or 0, stats.ms or 0,
            stats.ready or 0, stats.failed or 0))
    end
end

function LoadLayer:_tick(dt)
    self._elapsed = (self._elapsed or 0) + dt
    if self._done then return end
    if self._workDone then

        if self._elapsed >= ENTRY.minShow then
            self:_finishLoading()
        end
        return
    end
    self._frames = self._frames + 1
    if self._frames < 2 then return end

    local now = os.clock or function() return 0 end
    local frameStart = now()
    local ran = 0
    while self._stepAt < #self._steps do
        local s = self._steps[self._stepAt + 1]
        local t0 = now()
        local ok, err = pcall(s.fn)
        local ms = (now() - t0) * 1000
        ran = ran + 1
        self._stepAt = self._stepAt + 1
        self._workMs = self._workMs + ms
        self._stepLog[#self._stepLog + 1] = { name = s.name, ms = ms }
        if ms > self._worst.ms then self._worst = { name = s.name, ms = ms } end
        if not ok then

            print("[ReEngine] WARNING battle load step '" .. s.name
                .. "' raised: " .. tostring(err))
        end
        if (now() - frameStart) * 1000 >= ENTRY.budgetMs
            or (not os.clock and ran >= 1) then break end
    end
    if self._stepAt >= #self._steps then
        self._workDone = true
        self._workDoneAt = self._elapsed
        if self._elapsed >= ENTRY.minShow then

            self:_finishLoading()
        end
    end
end

function LoadLayer:_enterBattle()
    local game, scene = self._game, self._battleScene
    print(string.format(
        "[ReEngine] battle load: %d steps, %.0f ms of work over %d frames"
        .. " (worst step %s %.0f ms), shown %.2f s",
        #self._steps, self._workMs, self._frames,
        self._worst.name, self._worst.ms, self._elapsed or 0))
    if not game or not scene then
        print("[ReEngine] WARNING battle load: no battle scene was built")
        return
    end

    game:updateViewPoint(0)

    for _, unit in ipairs(game._allUnits or {}) do
        if unit._syncAttachments then unit:_syncAttachments() end
    end
    ax.Director:getInstance():replaceScene(scene)

    MugenStage.beginBattle()
    self._entry = { t = 0, started = false }
    local state = Transitions.cloudReveal(scene,
        ENTRY.battleFade, {
        onProgress = function(_e, p)
            self._entry.t = p * ENTRY.battleFade
            if not self._entry.started
                and self._entry.t >= ENTRY.startAt then
                self._entry.started = true
                self._entry.startedAt = self._entry.t
                game._started = true

                game:checkBackgroundMusic()
            end
        end,
        onDone = function()
            game._entryClouds = nil
            if not game._started then game._started = true end
        end,
    })
    game._entryClouds = state
    self._entryState = state
end

function LoadLayer:_setupTesting(game, hud)
    local player, dummy
    for _, hero in ipairs(game._CharacterArray) do
        if hero._role == "Player" then player = hero else dummy = hero end
    end
    if not player or not dummy then return end
    local centerX = (game.mapWidthPx or 3072) / 2

    local groundY = game.testingMugen
        and (game.testingGroundY or 112) or 112
    player:setPosition(centerX - 64, groundY)
    player._originY = groundY
    player._isFlipped = false
    if player.sprite then player.sprite:setFlippedX(false) end
    dummy:setPosition(centerX + 64, groundY)
    dummy._originY = groundY
    dummy._isFlipped = true
    if dummy.sprite then dummy.sprite:setFlippedX(true) end
    game.testingDummy = dummy

    player._spawnPoint = { x = centerX - 64, y = groundY }
    dummy._spawnPoint = { x = centerX + 64, y = groundY }

    player._exp = 2500
    for _ = 1, 5 do player:changeHPbar() end
    player._ckr = 45000
    player._ckr2 = 50000
    player._isCanOugis1 = true
    player._isCanOugis2 = true

    dummy._exp = 2500
    for _ = 1, 5 do dummy:changeHPbar() end
    dummy._ckr = 45000
    dummy._ckr2 = 50000
    dummy._isCanOugis1 = true
    dummy._isCanOugis2 = true
    game.testingExit = function()

        if game.hud and game.hud.clearReports then
            game.hud:clearReports()
        end
        local StartMenu = require "game.StartMenu"

        Transitions.replace(StartMenu.createScene(), Transitions.DUR.exit)
    end
end

return LoadLayer
