-- Seamless battle entry: no loading screen. The cloud cover
-- from map confirm stays up, remaining battle work runs
-- behind it through the preload queue (cover budget), and the
-- clouds reveal the battle as soon as the work is done. Most
-- of the work is already finished by then - standing sheets
-- and folder frames at the logo, picked heroes' texture
-- decode during character/map select - so what is left here
-- is roster sheet registration, hero build and the map,
-- packed by measured cost instead of one step per frame.
local Defines = require "game.Defines"
local KTools = require "game.KTools"
local Audio = require "game.Audio"
local Util = require "game.util"
local Paths = require "game.Paths"
local Transitions = require "game.Transitions"
local Xml = require "game.xml"
local CharacterCheck = require "game.CharacterCheck"
local Preload = require "game.Preload"

local MugenStage = require "game.MugenStage"

local LoadLayer = {}
LoadLayer.__index = LoadLayer

local ENTRY = {
    -- Cover budget: behind full cloud cover only the cloud
    -- animation shares the frame (see game.Preload).
    budgetMs = Preload.BUDGET.cover,
    battleFade = 0.85,
    startAt = 0.35,
}
LoadLayer.ENTRY = ENTRY

local PER_NAME_EXTRAS = Preload.PER_NAME_EXTRAS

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

local battleSeq = 0

function LoadLayer.start(opts)

    if __rust and __rust.set_at_main_menu then
        __rust.set_at_main_menu(false)
    end
    local self = setmetatable({ heros = opts.heros, isHardCore = opts.isHardCore,
        isRandomChar = opts.isRandomChar, mode = opts.mode,
        stageName = opts.stageName, _tipSeed = opts.tipSeed }, LoadLayer)
    LoadLayer.lastInstance = self
    self._seamless = true
    Audio.stopMusic()

    self._sheetJournal = Util.beginSheetJournal()
    self._summonTally = { sheet = 0, caster = 0, individual = 0,
        missing = 0 }
    self._steps = {}
    self._skippedSteps = 0
    self._frames = 0
    self._elapsed = 0
    self._workMs = 0
    self._worst = { name = "-", ms = 0 }
    battleSeq = battleSeq + 1
    self._tag = "battle" .. battleSeq

    -- The only visual: the cloud cover itself, already closed
    -- by the map-confirm animation. No bars, tip, spinner or
    -- text - the player goes from map confirm to battle.
    self.node = ax.Node:create()
    self._clouds = Transitions.cloudLayer(self.node, 1, 0)

    print("[ReEngine] battle engine: lua (mode "
        .. tostring(self.mode and self.mode.kind)
        .. (Defines.stageId
            and (", mugen stage " .. tostring(Defines.stageName)
                .. (Defines.stageFloorStem
                    and (", lantai TMX stem "
                        .. Defines.stageFloorStem) or ""))
            or "") .. ")")

    -- Remaining work queues at cover priority. Step-list
    -- construction is itself chunked into steps (summon XML
    -- scan per hero): building the whole list synchronously
    -- was the worst frame of the old loading entry.
    Preload.start()
    local mugenStep = MugenStage.loadStep(self)
    if mugenStep then
        mugenStep.cat = mugenStep.cat or "Loading map asset"
        mugenStep.heavy = true
        mugenStep.est = mugenStep.est or 8
        self:_enqueue(mugenStep)
    end
    -- Sprite-mode check parses each hero plist+XML; one step
    -- per hero so it cannot stack into a single long frame.
    local seenMode = {}
    for _, hero in ipairs(self.heros or {}) do
        local name = hero.character
        if name and not seenMode[name] then
            seenMode[name] = true
            self:_enqueue({
                name = "sprite mode " .. name,
                cat = "Loading character asset",
                heavy = true, est = 4,
                fn = function() self:_logSpriteMode(name) end,
            })
        end
    end
    for _, step in ipairs(self:_preloadSteps()) do
        self:_enqueue(step)
    end

    local scene = ax.Scene:create()
    scene:addChild(self.node)
    self._scene = scene
    self.node:scheduleUpdateWithPriorityLua(function(dt)
        self:_tick(dt or 0)
    end, 0)
    Preload.setMode("cover")
    Preload.whenDone(self._tag, function()
        self:_finishLoading()
    end)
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

-- Queue one battle-entry step: cover priority, tagged so
-- completion enters the battle, timed for the entry log.
-- Keyed steps already done in an earlier phase (standing
-- sheets at the logo, voices during select) are skipped -
-- that skip is the seamless win, counted in the log.
function LoadLayer:_enqueue(step)
    step.prio = step.prio or 0
    step.tag = self._tag
    local fn = step.fn
    step.fn = function()
        local t0 = os.clock and os.clock() or 0
        local res = fn()
        local ms = ((os.clock and os.clock() or 0) - t0) * 1000
        self._workMs = self._workMs + ms
        if ms > self._worst.ms then
            self._worst = { name = step.name, ms = ms }
        end
        return res
    end
    self._steps[#self._steps + 1] = step
    if not Preload.enqueue(step) then
        self._skippedSteps = self._skippedSteps + 1
    end
end

function LoadLayer:_logSpriteMode(name)
    local entry = self:_individualHero(name)
    if entry then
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
end

function LoadLayer:_finishLoading()
    if self._done then return end
    self._done = true
    Preload.setMode("idle")
    self:_enterBattle()
end

-- Per-hero sprite-mode entry (individual/mixed PNG heroes),
-- computed one hero at a time so battle entry can slice the
-- plist+XML parsing across frames.
function LoadLayer:_individualHero(name)
    self._individualHeroCache = self._individualHeroCache or {}
    local hit = self._individualHeroCache[name]
    if hit ~= nil then return hit or nil end
    local ok, mode, count, offsetSegments = pcall(
        CharacterCheck.spriteMode, name)
    local entry = nil
    if ok and (mode == "individual" or mode == "campuran") then
        entry = { name = name, mode = mode, count = count or 0,
            offsetSegments = offsetSegments }
    end
    self._individualHeroCache[name] = entry or false
    return entry
end

function LoadLayer:_individualHeroes()
    local out, seen = {}, {}
    for _, hero in ipairs(self.heros or {}) do
        local name = hero.character
        if name and not seen[name] then
            seen[name] = true
            local entry = self:_individualHero(name)
            if entry then out[#out + 1] = entry end
        end
    end
    return out
end

local summonScanCache = setmetatable({}, { __mode = "k" })

-- Budgeted preload steps, so loading shows real progress without
-- hitching. Each step carries the category text shown bottom-right
-- and a heavy flag: heavy steps (sheet registration/decode, hero
-- build, map) run alone in a frame, light steps share the budget.
-- Everything the battle can touch is preloaded up front here:
-- character/skill/summon sheets, UI + pause/result frames, effect
-- and HP-bar sheets, gear/nameplate/ougis sheets, and audio
-- folders; the battle build then appends map/hero/tower/backdrop
-- and the per-sheet decode sweep (see _buildBattleScene).
-- Remaining battle-entry steps. Keyed steps (standing
-- sheets, folder frames, voices) dedup against the logo /
-- idle preload phases and are skipped when already done;
-- roster sheet registration always runs here, in roster
-- order, because frame names collide across heroes and the
-- battle roster must win its own names. Cost estimates feed
-- the cover-budget packing (host-measured: hero sheet ~8 ms,
-- skill sheet ~2 ms, summon ~4 ms).
function LoadLayer:_preloadSteps()
    local steps = {}

    local seenStep = {}
    local function step(name, fn, key, cat, heavy, est)
        if key then
            if seenStep[key] then return end
            seenStep[key] = true
        end
        steps[#steps + 1] = { name = name, fn = fn, key = key,
            cat = cat or "Loading battle asset",
            heavy = heavy, est = est }
    end
    local function sheet(name, rel, cat, est)
        step(name, function()
            Util.loadSheet(rel)
            Util.prefetchSheetTexture(rel)
        end, "sheet:" .. rel,
            cat or "Loading character asset", true, est or 10)
    end
    local seenHero, uniqueNames = {}, {}
    for _, hero in ipairs(self.heros or {}) do
        local name = hero.character
        if name and not seenHero[name] then
            seenHero[name] = true
            uniqueNames[#uniqueNames + 1] = name
            if name ~= "Kiba" and name ~= "Kakuzu" then
                sheet("skill sheet " .. name,
                    "asset/Hero/Skills/" .. name .. "_Skill.plist",
                    "Loading skill asset", 3)
            end
            step("voices " .. name, function()
                KTools.prepareFileOGG(name)
            end, "voices:" .. name, "Loading audio asset", false, 1)
            sheet("sheet " .. name, Paths.heroDir(name)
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
                    end, "voices:" .. o, "Loading audio asset",
                        false, 1)
                end
            end
        end
    end
    if self.isHardCore then
        for _, name in ipairs({ "Roshi", "Han" }) do
            local n = name
            step("voices " .. n, function()
                KTools.prepareFileOGG(n)
            end, "voices:" .. n, "Loading audio asset", false, 1)
            sheet("sheet " .. n, Paths.heroDir(n)
                .. "/" .. n .. ".plist")
        end
    end

    local noFlogs = self.mode and (self.mode.kind == "testing"
        or self.mode.endless)
    if not noFlogs then
        for _, rel in ipairs(FLOG_SHEETS) do
            sheet("flog sheet "
                .. (rel:match("([^/]+)%.plist$") or rel), rel,
                nil, 4)
        end
    end

    -- Summon discovery is chunked: one scan step per hero,
    -- each enqueueing its summon steps (which scan their own
    -- XML for transitive summons). All at cover priority 0,
    -- ahead of the battle-scene step at priority 1, so every
    -- summon sheet is registered before heroes are built -
    -- without paying the whole scan in the confirm frame.
    self._seenSummons = {}
    for _, name in ipairs(uniqueNames) do
        local n = name
        step("summon scan " .. n, function()
            self:_scanSummons(Paths.heroDir(n)
                .. "/" .. n .. ".xml")
        end, nil, "Loading summon asset", false, 3)
    end
    -- UI / effect / standing sheets the battle, pause and
    -- result screens draw; normally already done at the logo.
    for _, rel in ipairs({
        "asset/Effect/SkillEffect.plist",
        "asset/Effect/DamageEffect.plist",
        "asset/Effect/Shadows.plist",
    }) do
        sheet("effect sheet " .. rel, rel,
            "Loading effect asset", 4)
    end
    for _, rel in ipairs({
        "asset/Hero/hpBar/hpBar.plist",
        "asset/Hero/hpBar/flogBar.plist",
        "asset/UI/Plist/NamePlate.plist",
        "asset/UI/Plist/Ougis.plist",
        "asset/UI/Plist/Map.plist",
        "asset/UI/Plist/Gears.plist",
    }) do
        sheet("ui sheet " .. rel, rel, "Loading UI asset", 4)
    end
    for _, name in ipairs({ "ui", "menu", "result" }) do
        local jobName = name
        local job = nil
        step(jobName .. " frames", function()
            job = job or Util.folderFramesJob(jobName)
            return job(3)
        end, "frames:" .. jobName, "Loading UI asset",
            false, 3)
    end
    step("effect voices", function()
        KTools.prepareFileOGG("Effect")
        KTools.prepareFileOGG("Ougis")
        KTools.prepareFileOGG("Menu")
        KTools.prepareFileOGG("Intro")
    end, "effect voices", "Loading audio asset", false, 2)
    local battleScene = { name = "battle scene",
        cat = "Loading battle asset", heavy = true, est = 6,
        prio = 1,
        fn = function() self:_buildBattleScene() end }
    steps[#steps + 1] = battleScene
    return steps
end

function LoadLayer:_scanSummons(rel)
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
    for _, e in ipairs(found) do
        local key = e.kind .. "/" .. e.name
        if not self._seenSummons[key] then
            self._seenSummons[key] = true
            local kind, name = e.kind, e.name
            self:_enqueue({
                name = "summon " .. key,
                key = "summon:" .. key,
                cat = "Loading summon asset",
                heavy = true, est = 4,
                fn = function()
                    local status = Util.loadSummonSheet(name, kind)
                    local tally = self._summonTally
                    if tally and tally[status] then
                        tally[status] = tally[status] + 1
                    end
                    self:_scanSummons(Paths.get("Hero",
                        kind .. "/" .. name .. ".xml"))
                end,
            })
        end
    end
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
    -- Battle build steps get categories/heavy flags here; the
    -- step list itself comes from GameLayer:initHerosSteps.
    -- Priority 1: after every priority-0 registration/scan
    -- step, in build order among themselves.
    local catOf = {
        map = "Loading map asset", towers = "Loading map asset",
        effects = "Loading effect asset",
        ["hp bars"] = "Loading UI asset",
    }
    local estOf = { map = 6, towers = 4, effects = 2,
        ["hp bars"] = 2, kaichang = 1 }
    for _, s in ipairs(game:initHerosSteps(self.heros)) do
        s.cat = catOf[s.name] or "Loading character asset"
        s.heavy = s.name ~= "kaichang"
        s.est = estOf[s.name] or 6
        s.prio = 1
        self:_enqueue(s)
    end
    self:_enqueue({ name = "backdrop",
        cat = "Loading map asset", heavy = true, est = 4,
        prio = 1,
        fn = function() bgLayer:initBg() end })
    if game.testing then
        self:_enqueue({ name = "testing arena",
            cat = "Loading battle asset", heavy = true, est = 2,
            prio = 1,
            fn = function() self:_setupTesting(game, hud) end })
    end

    self._prepareStats = { sheets = 0, decoded = 0, ready = 0,
        unsupported = 0, failed = 0, ms = 0 }
    self._prepareAt = 0
    -- Final decode guarantee, sliced: one sheet per chunk.
    -- Sheets urgent-decoded during select are already pending
    -- or on the GPU and just get marked prepared; only a
    -- rushed entry pays a synchronous decode here, behind the
    -- clouds. Summary at priority 2 runs after every chunk.
    self:_enqueue(self:_prepareSweepStep())
    self:_enqueue({ name = "prepare summary",
        cat = "Loading battle asset", est = 1, prio = 2,
        fn = function() self:_prepareSummary() end })
end

function LoadLayer:_prepareSweepStep()
    local step = { name = "prepare sheets",
        cat = "Loading character asset", heavy = true,
        est = 5, prio = 1 }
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
            return "more"
        end
        return nil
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
    self._frames = self._frames + 1
    -- The director scheduler normally pumps the preload queue
    -- (it survives scene changes); pump here only as fallback.
    if not Preload.schedulerDriven() then
        Preload.pump(dt)
    end
end

function LoadLayer:_enterBattle()
    local game, scene = self._game, self._battleScene
    local pst = Preload.stats()
    print(string.format(
        "[ReEngine] battle load: %d steps (%d already preloaded),"
        .. " %.0f ms of work over %d frames behind clouds"
        .. " (cover budget %.0f ms/frame, worst preload frame"
        .. " %.0f ms, worst step %s %.0f ms), cover %.2f s",
        #self._steps, self._skippedSteps, self._workMs,
        self._frames, ENTRY.budgetMs, pst.worstFrameMs,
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
