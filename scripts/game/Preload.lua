-- Background preload queue: the one place asset work is
-- time-sliced across frames, from boot to battle entry.
--
-- Why: battle work itself is small (host-measured ~140 ms for
-- 3v3) but it used to run one heavy step per frame behind a
-- separate loading screen with a 1.75 s minimum show. Now the
-- work is spread over time the player already spends looking at
-- other screens, packed by measured cost instead of step count:
--
--   logo    boot set (standing sheets, folder frames, audio),
--           progress shown bottom-right on the logo screen
--   idle    menu / character / map select: generic battle
--           sheets and, for heroes the player has picked or the
--           roster already fixed, texture decode + XML warm
--   cover   battle entry behind the cloud cover: whatever is
--           left (hero sheet registration, hero build, map),
--           then straight into the cloud reveal - no loading
--           screen, no minimum show
--
-- Registration vs decode are split on purpose. Registering a
-- hero sheet (plist parse, ~8 ms host) puts its frame names in
-- the shared cache, and frame names collide across heroes, so
-- speculative registration of unpicked heroes would change
-- which sheet wins a name. Decode has no such side effect: the
-- texture cache is keyed by path, so picked heroes' textures
-- are urgent-decoded on the background workers (prefetch +
-- prepared flag) while the player is still selecting, and
-- registration at battle entry then finds pixels ready.
--
-- Budgets are per-frame work caps, adapted to the frame time
-- the game is actually getting: a long frame (scroll, touch,
-- transition) shrinks the next budget instead of stacking
-- preload on top of it. A single atomic step (one sheet
-- registration) can exceed the budget; it then runs alone in
-- its frame, predicted by its cost estimate so it never stacks
-- behind other work in the same frame.
local Util = require "game.util"
local Paths = require "game.Paths"
local KTools = require "game.KTools"
local Xml = require "game.xml"

local Preload = {}

-- Per-name extras a hero can summon/transform into; their
-- sheets and voices belong to that hero's battle set.
Preload.PER_NAME_EXTRAS = {
    Jiraiya = { chars = { "SageJiraiya" }, ogg = { "SageJiraiya" } },
    SageJiraiya = { chars = { "Jiraiya" } },
    Kankuro = { chars = { "Karasu", "Sanshouuo", "Saso" } },
    Chiyo = { chars = { "Parents" } },
    Kakuzu = { chars = { "MaskRaidon", "MaskFudon", "MaskKadon" } },
    Naruto = { chars = { "RikudoNaruto", "SageNaruto", "Kurama" },
        ogg = { "SageNaruto", "RikudoNaruto" } },
    Lee = { chars = { "RockLee" } },
    Tsunade = { chars = { "Slug" } },
    Kakashi = { chars = { "DogWall" } },
    Deidara = { chars = { "Centipede" } },
    Sasuke = { chars = { "ImmortalSasuke" },
        ogg = { "ImmortalSasuke" } },
    Kiba = { chars = { "Akamaru" } },
}

-- Work budget per frame by mode (ms). logo: a loading screen,
-- half the 16.7 ms frame for work, half for the spinner.
-- idle: gameplay-adjacent screens stay untouched-feeling.
-- cover: behind full cloud cover, only the cloud animation
-- shares the frame, so most of it can be work.
Preload.BUDGET = { logo = 8, idle = 3, cover = 12, off = 0 }

local queue = {}        -- pending steps
local queuedByKey = {}  -- key -> step (dedup + priority boost)
local doneKeys = {}     -- key -> true, whole session
local tags = {}         -- tag -> { total, done, cat, waiters }
local seq = 0
local mode = "idle"
local started = false
local schedulerDriven = false
local dtEma = 1 / 60
local deferFrames = 0

local stats = {
    done = 0, total = 0, workMs = 0, frames = 0,
    worstStepName = "-", worstStepMs = 0,
    worstFrameMs = 0, over20Frames = 0,
}

local function nowMs()
    return (os.clock and os.clock() or 0) * 1000
end

local function tagState(tag)
    if not tag then return nil end
    local t = tags[tag]
    if not t then
        t = { total = 0, done = 0, cat = nil, waiters = {} }
        tags[tag] = t
    end
    return t
end

-- step: { key, name, cat, fn, heavy, est, prio, tag }
-- fn may return "more" to be re-queued at the front (chunked
-- work like folder frames). Same key enqueued twice runs once;
-- re-enqueueing a queued step with a better (lower) prio
-- boosts it. Returns true when the step is (now) pending.
function Preload.enqueue(step)
    if not step or not step.fn then return false end
    -- Only explicitly keyed steps dedup: battle-entry steps
    -- (hero build, map) repeat every battle under the same
    -- name and must run again.
    local key = step.key
    if key and doneKeys[key] then return false end
    if key and queuedByKey[key] then
        local q = queuedByKey[key]
        if (step.prio or 5) < (q.prio or 5) then
            q.prio = step.prio
        end
        return true
    end
    seq = seq + 1
    step.seq = seq
    step.prio = step.prio or 5
    step.key = key
    queue[#queue + 1] = step
    if key then queuedByKey[key] = step end
    stats.total = stats.total + 1
    local t = tagState(step.tag)
    if t then t.total = t.total + 1 end
    return true
end

function Preload.isDone(key)
    return key ~= nil and doneKeys[key] == true
end

-- Register a sheet and urgent-decode its texture in the
-- background. Key scheme shared with the boot set and battle
-- entry, so whichever phase gets there first does the work.
function Preload.enqueueSheet(rel, cat, prio, tag)
    return Preload.enqueue({
        key = "sheet:" .. rel,
        name = "sheet " .. rel,
        cat = cat or "Loading character asset",
        heavy = true, est = 8, prio = prio, tag = tag,
        fn = function()
            Util.loadSheet(rel)
            Util.prefetchSheetTexture(rel)
        end,
    })
end

function Preload.setMode(m)
    if Preload.BUDGET[m] ~= nil then mode = m end
end

function Preload.mode()
    return mode
end

-- done, total, current category for a tag (logo progress).
function Preload.progress(tag)
    local t = tags[tag]
    if not t then return 0, 0, nil end
    return t.done, t.total, t.cat
end

function Preload.whenDone(tag, fn)
    local t = tagState(tag)
    if t.done >= t.total and t.total > 0 then
        fn()
        return
    end
    t.waiters[#t.waiters + 1] = fn
end

function Preload.stats()
    return {
        done = stats.done, total = stats.total,
        queued = #queue, workMs = stats.workMs,
        frames = stats.frames,
        worstStepName = stats.worstStepName,
        worstStepMs = stats.worstStepMs,
        worstFrameMs = stats.worstFrameMs,
        over20Frames = stats.over20Frames,
        mode = mode,
    }
end

local function finishStep(step, ms)
    stats.done = stats.done + 1
    stats.workMs = stats.workMs + ms
    if ms > stats.worstStepMs then
        stats.worstStepName, stats.worstStepMs = step.name, ms
    end
    if step.key then
        doneKeys[step.key] = true
        queuedByKey[step.key] = nil
    end
    local t = tagState(step.tag)
    if t then
        t.done = t.done + 1
        t.cat = step.cat or t.cat
        if t.done >= t.total and #t.waiters > 0 then
            local waiters = t.waiters
            t.waiters = {}
            for _, fn in ipairs(waiters) do
                local ok, err = pcall(fn)
                if not ok then
                    print("[ReEngine] WARNING preload waiter raised: "
                        .. tostring(err))
                end
            end
        end
    end
end

local function budgetMs()
    local base = Preload.BUDGET[mode] or 0
    if base <= 0 then return 0 end
    -- Adapt to the frame time actually being delivered: when
    -- frames already run long, preload backs off instead of
    -- making the hitch worse. Behind cloud cover the floor is
    -- higher - nothing interactive is on screen.
    local dtMs = dtEma * 1000
    if mode == "cover" then
        if dtMs > 25 then return math.max(8, base * 0.7) end
        return base
    end
    if dtMs > 20 then return base * 0.4 end
    if dtMs > 17.5 then return base * 0.7 end
    return base
end

local function pickNext()
    local best, bestAt = nil, nil
    for i, s in ipairs(queue) do
        if not best or s.prio < best.prio
            or (s.prio == best.prio and s.seq < best.seq) then
            best, bestAt = s, i
        end
    end
    return best, bestAt
end

-- Roster watch (read-only): heroes picked in character select
-- or already fixed for the pending battle get their textures
-- decoded and XML parsed while the player is still in the
-- menus. Character select itself is not touched; this only
-- observes the picks it already recorded. Registration waits
-- for battle entry (frame-name collisions, see header).
local watchedNames = {}
local function watchRoster()
    local nl = package.loaded["game.NetworkLayer"]
    local inst = nl and nl.lastInstance
    if not inst then return end
    local function consider(name, prio)
        if type(name) ~= "string" or name == "" then return end
        if watchedNames[name] and watchedNames[name] <= prio then
            return
        end
        watchedNames[name] = prio
        Preload.enqueueHeroDecode(name, prio)
    end
    for _, name in ipairs(inst._playerPicks or {}) do
        consider(name, 2)
    end
    for _, name in ipairs(inst._cpuPicks or {}) do
        consider(name, 2)
    end
    consider(inst._playerSelect, 2)
    consider(inst._com1Select, 2)
    consider(inst._com2Select, 2)
    for _, hero in ipairs(inst._pendingHeros or {}) do
        consider(hero.character, 1)
    end
end

-- One frame of preload work. Driven by the director scheduler
-- (survives scene changes); also callable directly as a
-- fallback where the scheduler binding is unavailable.
function Preload.pump(dt)
    dt = dt or 0
    if dt > 0 and dt < 0.25 then
        dtEma = dtEma * 0.85 + dt * 0.15
    end
    if mode == "off" then return end
    watchRoster()
    local budget = budgetMs()
    if budget <= 0 or #queue == 0 then return end
    stats.frames = stats.frames + 1
    local frameStart = nowMs()
    local ran = 0
    while #queue > 0 do
        local step, at = pickNext()
        local elapsed = nowMs() - frameStart
        if ran > 0 then
            if elapsed >= budget then break end
            -- Never stack a predicted-heavy step behind work
            -- already done this frame; it gets a fresh frame.
            local est = step.est or (step.heavy and 6 or 1)
            if step.heavy and elapsed + est > budget * 1.5 then
                break
            end
        elseif mode == "idle" and step.heavy
            and dtEma * 1000 > 22 and deferFrames < 30 then
            -- Frames are already hitching (scroll/touch): let
            -- this one go, but never starve the queue.
            deferFrames = deferFrames + 1
            break
        end
        deferFrames = 0
        table.remove(queue, at)
        local t = tagState(step.tag)
        if t then t.cat = step.cat or t.cat end
        local t0 = nowMs()
        local ok, res = pcall(step.fn)
        local ms = nowMs() - t0
        ran = ran + 1
        if not ok then
            print("[ReEngine] WARNING preload step '" .. step.name
                .. "' raised: " .. tostring(res))
            finishStep(step, ms)
        elseif res == "more" then
            stats.workMs = stats.workMs + ms
            if ms > stats.worstStepMs then
                stats.worstStepName, stats.worstStepMs =
                    step.name, ms
            end
            seq = seq + 1
            step.seq = seq
            queue[#queue + 1] = step
            -- Continuations keep their place in line only
            -- within their priority; other same-prio steps
            -- interleave so one folder cannot monopolize.
            if nowMs() - frameStart >= budget then break end
        else
            finishStep(step, ms)
        end
    end
    local frameMs = nowMs() - frameStart
    if frameMs > stats.worstFrameMs then
        stats.worstFrameMs = frameMs
    end
    if frameMs > 20 then
        stats.over20Frames = stats.over20Frames + 1
    end
end

-- Texture decode + XML/voice warm for one hero (no sheet
-- registration). Summon/bullet textures found in the hero XML
-- ride along; extras (transforms, mounts) too.
function Preload.enqueueHeroDecode(name, prio)
    local extras = Preload.PER_NAME_EXTRAS[name]
    local rels = { Paths.heroDir(name) .. "/" .. name .. ".plist" }
    if name ~= "Kiba" and name ~= "Kakuzu" then
        rels[#rels + 1] =
            "asset/Hero/Skills/" .. name .. "_Skill.plist"
    end
    for _, extra in ipairs(extras and extras.chars or {}) do
        rels[#rels + 1] =
            Paths.heroDir(extra) .. "/" .. extra .. ".plist"
    end
    return Preload.enqueue({
        key = "decode:" .. name,
        name = "decode " .. name,
        cat = "Loading character asset",
        est = 2, prio = prio or 2,
        fn = function()
            for _, rel in ipairs(rels) do
                Util.prefetchSheetTexture(rel)
            end
            KTools.prepareFileOGG(name)
            for _, ogg in ipairs(extras and extras.ogg or {}) do
                KTools.prepareFileOGG(ogg)
            end
            local parsed = Xml.loadFile(Util.path(
                Paths.heroDir(name) .. "/" .. name .. ".xml"))
            local seen = {}
            for _, action in ipairs(parsed.actions or {}) do
                for _, item in ipairs(action.items or {}) do
                    if item.kind == "event" and item.value
                        and item.value ~= ""
                        and (item.key == "setMon"
                            or item.key == "setMonGo"
                            or item.key == "setBullet") then
                        local kind = item.key == "setBullet"
                            and "Bullet" or "Monster"
                        local key = kind .. "/" .. item.value
                        if not seen[key] then
                            seen[key] = true
                            Util.prefetchSheetTexture(
                                Paths.heroDir(item.value) .. "/"
                                .. item.value .. ".plist")
                            Util.prefetchSheetTexture(Paths.get(
                                "Hero", key .. ".plist"))
                            Xml.loadFile(Util.path(Paths.get(
                                "Hero", key .. ".xml")))
                        end
                    end
                end
            end
        end,
    })
end

-- Generic battle set that does not depend on the roster:
-- standing sheets are in the boot set; this is the rest -
-- tower sheets and map backdrops decode, roster voices.
-- Enqueued once, worked off during menu/select idle.
function Preload.enqueueGeneric()
    -- Tower sheets decode only: all five define tower.png /
    -- htower.png, so registering them all would let the last
    -- theme win over the map's own. Registration stays at
    -- battle entry, for the chosen theme only.
    for i = 1, 5 do
        local rel = string.format(
            "asset/Maps/Tower/Tower%02d.plist", i)
        Preload.enqueue({
            key = "decode:tower" .. i,
            name = "decode tower " .. i,
            cat = "Loading map asset", est = 2, prio = 4,
            fn = function() Util.prefetchSheetTexture(rel) end,
        })
    end
    Preload.enqueue({
        key = "decode:map-backdrops",
        name = "decode map backdrops",
        cat = "Loading map asset", est = 2, prio = 4,
        fn = function()
            for i = 1, 6 do
                Util.prefetchTexture(
                    "asset/Maps/map_bg" .. i .. ".png")
            end
        end,
    })
    local CharacterList = require "game.CharacterList"
    for _, name in ipairs(CharacterList.RANDOM_POOL) do
        local n = name
        Preload.enqueue({
            key = "voices:" .. n,
            name = "voices " .. n,
            cat = "Loading audio asset", est = 1, prio = 5,
            fn = function() KTools.prepareFileOGG(n) end,
        })
    end
end

-- Start the per-frame pump on the director scheduler so it
-- survives every scene change. Returns true when the
-- scheduler drives it; callers fall back to pumping manually.
function Preload.start()
    if started then return schedulerDriven end
    started = true
    local ok = pcall(function()
        local scheduler = ax.Director:getInstance():getScheduler()
        assert(scheduler and scheduler.scheduleScriptFunc)
        Preload._schedulerEntry = scheduler:scheduleScriptFunc(
            function(dt) Preload.pump(dt) end, 0, false)
    end)
    schedulerDriven = ok and true or false
    if not schedulerDriven then
        print("[ReEngine] preload: director scheduler unavailable,"
            .. " manual pump fallback")
    end
    return schedulerDriven
end

function Preload.schedulerDriven()
    return schedulerDriven
end

return Preload
