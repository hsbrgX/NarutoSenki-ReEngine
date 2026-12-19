-- Shared low-level helpers: assets, sprite sheets, labels, math.
local Util = {}

local Paths = require "game.Paths"
local Platform = require "game.Platform"

local Translator = require "game.Translator"

local sfc = function() return ax.SpriteFrameCache:getInstance() end
local fu = function() return ax.FileUtils:getInstance() end

local texcache = function() return ax.Director:getInstance():getTextureCache() end

function Util.root()
    return re_assets_root()
end

function Util.path(rel)
    return re_assets_root() .. "/" .. rel
end

function Util.readText(rel)
    rel = Paths.normalize(rel)
    local f = io.open(Util.path(rel), "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

local function absPath(rel)
    if Platform.isAbsolutePath(rel) then return rel end
    return Util.path(rel)
end

local function existsRaw(p)
    local ok, res = pcall(function() return fu():isFileExist(p) end)
    return ok and res and true or false
end

function Util.fileExists(rel)
    if type(rel) ~= "string" then return false end
    rel = Paths.normalize(rel)
    if existsRaw(rel) then return true end
    local abs = absPath(rel)
    if abs ~= rel then return existsRaw(abs) end
    return false
end

local loadedSheets = {}
local failedSheets = {}

local sheetJournal = nil
local sheetJournalSeen = nil

function Util.beginSheetJournal()
    sheetJournal = {}
    sheetJournalSeen = {}
    return sheetJournal
end

function Util.endSheetJournal()
    local journal = sheetJournal
    sheetJournal, sheetJournalSeen = nil, nil
    return journal
end

local function journalSheet(relPlist)
    if sheetJournal and not sheetJournalSeen[relPlist] then
        sheetJournalSeen[relPlist] = true
        sheetJournal[#sheetJournal + 1] = relPlist
    end
end

local individualFrames = {}
local individualDirs = {}
local individualDirSeen = {}

local function offsetNumber(tok)
    if type(tok) ~= "string" then return nil end

    if not tok:find(".", 1, true) then tok = tok:gsub(",", ".", 1) end
    local v = tonumber(tok)
    if not v or v ~= v or v <= -10000 or v >= 10000 then return nil end
    return v
end
local function offsetInt(tok)
    local v = offsetNumber(tok)
    if not v or v ~= math.floor(v) or v < 0 or v > 99999 then
        return nil
    end
    return v
end
function Util.parseOffsetRules(text, path)
    local rules, bad = {}, {}
    if type(text) ~= "string" then return rules, bad end
    text = text:gsub("^\239\187\191", "")
    local lineNo = 0
    for rawLine in (text .. "\n"):gmatch("(.-)\n") do
        lineNo = lineNo + 1
        local line = rawLine:gsub("#.*$", "")
        local tok = {}
        for word in line:gmatch("%S+") do tok[#tok + 1] = word end
        if #tok > 0 then
            local rule, ok = {}, false
            if #tok == 5 then
                rule.from, rule.to = offsetInt(tok[2]), offsetInt(tok[3])
                rule.dx, rule.dy = offsetNumber(tok[4]),
                    offsetNumber(tok[5])
                rule.prefix = tok[1]:lower()
                ok = rule.from and rule.to and rule.dx and rule.dy
            elseif #tok == 4 then
                local a, b = tok[2]:match("^(%d+)%-(%d+)$")
                rule.from, rule.to = offsetInt(a), offsetInt(b)
                rule.dx, rule.dy = offsetNumber(tok[3]),
                    offsetNumber(tok[4])
                rule.prefix = tok[1]:lower()
                ok = rule.from and rule.to and rule.dx and rule.dy
            elseif #tok == 3 then
                rule.dx, rule.dy = offsetNumber(tok[2]),
                    offsetNumber(tok[3])
                local name = tok[1]:lower()
                if name:sub(-4) ~= ".png" then name = name .. ".png" end
                rule.exact = name
                ok = rule.dx and rule.dy
            end
            if ok and rule.prefix then
                rule.prefix = rule.prefix:gsub("%.png$", "")
                    :gsub("_+$", "")
                if rule.prefix == "" then ok = false end
                if ok and rule.from > rule.to then
                    rule.from, rule.to = rule.to, rule.from
                end
            end
            if ok then
                rules[#rules + 1] = rule
            else
                bad[#bad + 1] = string.format("%s:%d: %s",
                    path or "offset.txt", lineNo,
                    (line:match("^%s*(.-)%s*$") or ""))
            end
        end
    end
    return rules, bad
end

function Util.offsetShiftFor(rules, frameName)
    if not rules or #rules == 0 then return 0, 0, false end
    local lower = frameName:lower()
    local stem, number = lower:match("^(.-)_(%d+)%.png$")
    number = tonumber(number)
    local dx, dy, matched = 0, 0, false
    for _, rule in ipairs(rules) do
        local hit
        if rule.exact then
            hit = rule.exact == lower
        else
            hit = number and number >= rule.from
                and number <= rule.to and rule.prefix == stem
        end
        if hit then dx, dy, matched = rule.dx, rule.dy, true end
    end
    return dx, dy, matched
end

local offsetBadLogged = {}
local function loadOffsetRules(dir)
    local rel = dir .. "/offset.txt"
    local text = Util.readText(rel)
    if not text then return {}, {}, false end
    local rules, bad = Util.parseOffsetRules(text, rel)
    for i, line in ipairs(bad) do
        if i <= 10 and not offsetBadLogged[line] then
            offsetBadLogged[line] = true
            print("[ReEngine] WARNING offset.txt baris rusak "
                .. "diabaikan: " .. line)
        end
    end
    if #bad > 10 then
        local key = rel .. ":lebih:" .. #bad
        if not offsetBadLogged[key] then
            offsetBadLogged[key] = true
            print(string.format(
                "[ReEngine] WARNING offset.txt %s: %d baris rusak "
                .. "lainnya juga diabaikan", rel, #bad - 10))
        end
    end
    return rules, bad, true
end

local function fileFingerprint(rel)
    local f = io.open(Util.path(rel), "rb")
    if not f then return nil end
    local size, hash = 0, 5381
    while true do
        local chunk = f:read(8192)
        if not chunk then break end
        size = size + #chunk
        for i = 1, #chunk do
            hash = (hash * 33 + chunk:byte(i)) % 2147483647
        end
    end
    f:close()
    return size .. ":" .. hash
end

local function dropTexture(rel)
    local tc = texcache()
    if tc and tc.removeTextureForKey then
        pcall(function() tc:removeTextureForKey(rel) end)
        local abs = absPath(rel)
        if abs ~= rel then
            pcall(function() tc:removeTextureForKey(abs) end)
        end
    end
end

local function registerIndividualFile(dir, fileName, shiftX, shiftY, shiftMatched)
    local rel = dir .. "/" .. fileName
    local cache = sfc()
    local existing = cache:getSpriteFrame(fileName)
    local tracked = individualFrames[fileName]
    if existing and (not tracked or tracked.frame ~= existing) then

        if tracked then individualFrames[fileName] = nil end
        return "atlas"
    end
    local fingerprint = fileFingerprint(rel)
    if not fingerprint then return "fail" end

    shiftX, shiftY = shiftX or 0, shiftY or 0
    fingerprint = fingerprint .. "|" .. shiftX .. "," .. shiftY
    if tracked and existing and tracked.rel == rel
        and tracked.fingerprint == fingerprint then
        journalSheet(rel)
        return "same"
    end
    if tracked then

        if cache.removeSpriteFrameByName then
            pcall(function() cache:removeSpriteFrameByName(fileName) end)
        end
        dropTexture(tracked.rel)
        if tracked.rel ~= rel then dropTexture(rel) end
        individualFrames[fileName] = nil
    end
    local tc = texcache()
    local tex = tc:addImage(rel)
    if not tex then tex = tc:addImage(Util.path(rel)) end
    if not tex then return "fail" end
    local sz = tex:getContentSize()

    local frame, offsetInfo = nil, nil
    if tex.alphaBBox then
        local ok, bx, by, bw, bh, srcW, srcH =
            pcall(tex.alphaBBox, tex)
        if ok and bx and bw and bh and bw > 0 and bh > 0
            and srcW and srcH and bx >= 0 and by >= 0
            and bx + bw <= srcW and by + bh <= srcH then

            local offX = bx + bw / 2 - srcW / 2 + shiftX
            local offY = -(by + bh / 2 - srcH / 2) + shiftY
            frame = ax.SpriteFrame:createWithTexture(tex,
                ax.rect(bx, by, bw, bh), false,
                ax.p(offX, offY), ax.size(srcW, srcH))
            if frame and (bw < srcW or bh < srcH or shiftMatched) then
                offsetInfo = { name = fileName, srcW = srcW,
                    srcH = srcH, w = bw, h = bh,
                    offX = offX, offY = offY,
                    shiftMatched = shiftMatched }
            end
        end
    end
    if not frame then
        if shiftMatched then

            frame = ax.SpriteFrame:createWithTexture(tex,
                ax.rect(0, 0, sz.width, sz.height), false,
                ax.p(shiftX, shiftY),
                ax.size(sz.width, sz.height))
            if frame then
                offsetInfo = { name = fileName, srcW = sz.width,
                    srcH = sz.height, w = sz.width, h = sz.height,
                    offX = shiftX, offY = shiftY,
                    shiftMatched = true }
            end
        else
            frame = ax.SpriteFrame:createWithTexture(tex,
                ax.rect(0, 0, sz.width, sz.height))
        end
    end
    if not frame then return "fail" end
    cache:addSpriteFrame(frame, fileName)
    individualFrames[fileName] = { rel = rel, dir = dir,
        fingerprint = fingerprint, frame = frame }
    journalSheet(rel)
    return tracked and "refreshed" or "added", offsetInfo
end

local function atlasTextureName(dir, name)
    local text = Util.readText(dir .. "/" .. name .. ".plist")
    if not text then return nil end
    local tex = text:match("<key>textureFileName</key>%s*<string>([^<]+)</string>")
        or text:match("<key>realTextureFileName</key>%s*<string>([^<]+)</string>")
    return tex and (tex:match("([^/]+)$") or tex) or nil
end

function Util.loadIndividualFrames(dir, name)
    name = name or (dir:match("([^/]+)$") or dir)
    if not individualDirSeen[dir] then
        individualDirSeen[dir] = true
        individualDirs[#individualDirs + 1] = dir
    end
    local exclude = atlasTextureName(dir, name)
    local candidates, seen = {}, {}
    local function want(fileName)
        if fileName and fileName ~= exclude and not seen[fileName] then
            seen[fileName] = true
            candidates[#candidates + 1] = fileName
        end
    end
    local listed = 0
    if re_list_dir then
        local ok, entries = pcall(re_list_dir, Util.root() .. "/" .. dir)
        if ok and type(entries) == "table" then
            listed = #entries
            for _, entry in ipairs(entries) do
                if type(entry) == "string" then
                    entry = entry:gsub("/+$", "")
                    if entry:lower():sub(-4) == ".png" then want(entry) end
                end
            end
        end
    end
    if listed == 0 then

        local Xml = require "game.xml"

        local parsed = { actions = {} }
        if Util.fileExists(dir .. "/" .. name .. ".xml") then
            parsed = Xml.loadFile(Util.path(dir .. "/" .. name .. ".xml"))
        end
        for _, action in ipairs(parsed.actions or {}) do
            for _, item in ipairs(action.items or {}) do
                if item.kind == "frame" and item.name ~= ""
                    and not seen[item.name]
                    and Util.fileExists(dir .. "/" .. item.name) then
                    want(item.name)
                end
            end
        end
    end

    local offsetRules, offsetBad, offsetPresent =
        loadOffsetRules(dir)
    local tally = { added = 0, refreshed = 0, same = 0, atlas = 0,
        removed = 0, failed = 0, offset = 0, shifted = 0,
        offsetSegments = #offsetRules, offsetPresent = offsetPresent,
        offsetBad = #offsetBad }
    local cache = sfc()
    for frameName, tracked in pairs(individualFrames) do
        if tracked.dir == dir and not seen[frameName] then
            local f = io.open(Util.path(tracked.rel), "rb")
            if f then
                f:close()
                want(frameName)
            else
                if cache:getSpriteFrame(frameName) == tracked.frame
                    and cache.removeSpriteFrameByName then
                    pcall(function()
                        cache:removeSpriteFrameByName(frameName)
                    end)
                end
                dropTexture(tracked.rel)
                individualFrames[frameName] = nil
                tally.removed = tally.removed + 1
            end
        end
    end
    local biggestOffset, biggestTrim = nil, -1
    for _, fileName in ipairs(candidates) do
        local shX, shY, shHit =
            Util.offsetShiftFor(offsetRules, fileName)
        local ok, status, offsetInfo = pcall(
            registerIndividualFile, dir, fileName, shX, shY, shHit)
        if not ok then status, offsetInfo = "fail", nil end
        if status == "fail" then tally.failed = tally.failed + 1
        else tally[status] = tally[status] + 1 end
        if shHit and status ~= "fail" and status ~= "atlas" then
            tally.shiftedTotal = (tally.shiftedTotal or 0) + 1
        end
        if offsetInfo then
            tally.offset = tally.offset + 1
            if offsetInfo.shiftMatched then
                tally.shifted = tally.shifted + 1
            end
            local trim = offsetInfo.srcW * offsetInfo.srcH
                - offsetInfo.w * offsetInfo.h
            if trim > biggestTrim then
                biggestTrim, biggestOffset = trim, offsetInfo
            end
        end
    end
    local available = tally.added + tally.refreshed + tally.same
    if available > 0 and (tally.added > 0 or tally.refreshed > 0
        or tally.removed > 0 or tally.failed > 0) then
        local line = string.format(
            "[ReEngine] individual frames %s: %d PNG"
            .. " (added %d, refreshed %d, unchanged %d,"
            .. " atlas-wins %d, removed %d, failed %d",
            dir, available, tally.added, tally.refreshed, tally.same,
            tally.atlas, tally.removed, tally.failed)
        if tally.offset > 0 and biggestOffset then
            line = line .. string.format(
                ", offset otomatis %d frame; terbesar %s"
                .. " %dx%d -> %dx%d offset %.1f,%.1f",
                tally.offset, biggestOffset.name,
                biggestOffset.srcW, biggestOffset.srcH,
                biggestOffset.w, biggestOffset.h,
                biggestOffset.offX, biggestOffset.offY)
        end
        if offsetPresent then
            line = line .. string.format(
                ", offset.txt aktif: %d segmen (%d frame digeser%s)",
                #offsetRules, tally.shiftedTotal or 0,
                #offsetBad > 0 and ", baris rusak diabaikan" or "")
        end
        print(line .. ")")
    elseif tally.failed > 0 then
        print(string.format(
            "[ReEngine] WARNING individual frames %s: %d PNG"
            .. " could not be loaded", dir, tally.failed))
    elseif offsetPresent and available == 0 then
        print(string.format(
            "[ReEngine] individual frames %s: offset.txt aktif: "
            .. "%d segmen (0 frame individual terdaftar, "
            .. "atlas/plist menang atau PNG tidak ada)",
            dir, #offsetRules))
    end
    return available, tally
end

local RESERVED_HERO_DIRS = {
    AdditionalCharacter = true, Skills = true, Monster = true,
    Bullet = true, Flog = true, hpBar = true,
}
local function heroSheetDir(relPlist)
    local dir, folder, name = relPlist:match(
        "^(asset/Hero/AdditionalCharacter/([^/]+))/([^/]+)%.plist$")
    if not dir then
        dir, folder, name = relPlist:match(
            "^(asset/Hero/([^/]+))/([^/]+)%.plist$")
    end
    if dir and folder == name and not RESERVED_HERO_DIRS[folder] then
        return dir, name
    end
    return nil
end

local individualSheetLogged = {}

function Util.loadSheet(relPlist)

    relPlist = Paths.normalize(relPlist)

    local heroDir, heroName = heroSheetDir(relPlist)
    if loadedSheets[relPlist] then
        journalSheet(relPlist)
        if heroDir then Util.loadIndividualFrames(heroDir, heroName) end
        return true
    end
    local abs = absPath(relPlist)
    local tries = (abs == relPlist) and { relPlist } or { relPlist, abs }
    for _, p in ipairs(tries) do
        if existsRaw(p) then
            local ok = pcall(function() sfc():addSpriteFrames(p) end)
            if ok then
                loadedSheets[relPlist] = true
                journalSheet(relPlist)
                if heroDir then
                    Util.loadIndividualFrames(heroDir, heroName)
                end
                return true
            end
        end
    end

    if heroDir then
        local available = Util.loadIndividualFrames(heroDir, heroName)
        if available > 0 then
            if not individualSheetLogged[relPlist] then
                individualSheetLogged[relPlist] = true
                print(string.format(
                    "[ReEngine] loadSheet: %s tidak ada - mode PNG"
                    .. " individual (testing), %d frame dari %s/",
                    relPlist, available, heroDir))
            end
            return true
        end
    end

    local skillName = relPlist:match("^asset/Hero/Skills/([^/]+)_Skill%.plist$")
    if skillName then
        local dir = Paths.heroDir(skillName)
        local available = Util.loadIndividualFrames(dir, skillName)
        if available > 0 then
            if not individualSheetLogged[relPlist] then
                individualSheetLogged[relPlist] = true
                print(string.format(
                    "[ReEngine] loadSheet: %s tidak ada - frame skill"
                    .. " dari PNG individual di %s/",
                    relPlist, dir))
            end
            return true
        end
    end

    if not failedSheets[relPlist] then
        failedSheets[relPlist] = true
        print("[ReEngine] WARNING loadSheet: sheet not loaded: " .. relPlist)
    end
    return false
end

function Util.unloadSheet(relPlist)

    relPlist = Paths.normalize(relPlist)
    if not loadedSheets[relPlist] then return end
    local abs = absPath(relPlist)
    pcall(function() sfc():removeSpriteFramesFromFile(relPlist) end)
    if abs ~= relPlist then
        pcall(function() sfc():removeSpriteFramesFromFile(abs) end)
    end
    loadedSheets[relPlist] = nil
end

function Util.prepareSheet(relPlist)
    relPlist = Paths.normalize(relPlist)
    if relPlist:lower():sub(-4) == ".png" then

        local tc = texcache()
        local tex = nil
        if tc.getTextureForKey then
            local ok, found = pcall(function()
                return tc:getTextureForKey(relPlist)
            end)
            if ok then tex = found end
        end
        if not tex then tex = tc:addImage(relPlist) end
        if tex and tex.prepare then return tex:prepare() end
        return true, 0, "unsupported"
    end
    local cache = sfc()
    if not cache.prepareSheet then return true, 0, "unsupported" end
    local ok, ready, ms, state = pcall(cache.prepareSheet, cache, relPlist)
    if not ok then
        print("[ReEngine] WARNING prepareSheet raised for " .. relPlist
            .. ": " .. tostring(ready))
        return false, 0, "failed"
    end
    if not ready and state == "not-loaded" then

        local abs = absPath(relPlist)
        if abs ~= relPlist then
            local ok2, ready2, ms2, state2 = pcall(
                cache.prepareSheet, cache, abs)
            if ok2 and state2 ~= "not-loaded" then
                return ready2, ms2 or 0, state2
            end
        end
    end
    return ready and true or false, ms or 0, state or "failed"
end

function Util.prepareSheets(rels)
    local cache = sfc()
    if not cache.prepareSheets then return 0 end
    local paths = {}
    for _, rel in ipairs(rels or {}) do
        rel = Paths.normalize(rel)
        if rel:lower():sub(-4) ~= ".png" then
            paths[#paths + 1] = rel
        end
    end
    if #paths == 0 then return 0 end
    local ok, n = pcall(cache.prepareSheets, cache, paths)
    if not ok then
        print("[ReEngine] WARNING prepareSheets raised: "
            .. tostring(n))
        return 0
    end
    return n or #paths
end

-- Urgent background decode for one texture file: register it
-- (header only) and queue it on the decode workers ahead of
-- ordinary prefetch, marked prepared so its first draw is not
-- held by the per-frame upload budget. No frame names are
-- registered, so this is safe to speculate with (picked heroes
-- before the roster is fixed) where loadSheet would not be.
-- Returns true when the texture was queued.
function Util.prefetchTexture(relPath)
    if type(relPath) ~= "string" then return false end
    relPath = Paths.normalize(relPath)
    if not Util.fileExists(relPath) then return false end
    local tex = texcache():addImage(relPath)
    if not tex then tex = texcache():addImage(Util.path(relPath)) end
    if not tex or not tex.id then return false end
    if __rust and __rust.prefetch_textures then
        local ok, n = pcall(__rust.prefetch_textures, { tex.id })
        return ok and (n or 0) > 0
    end
    return false
end

-- Same for a sheet's texture: the plist textureFileName is
-- always the plist stem in this pack (.pvr.ccz or .png beside
-- the plist), and the texture cache is keyed by resolved path,
-- so this queues the exact texture loadSheet will later use.
function Util.prefetchSheetTexture(relPlist)
    relPlist = Paths.normalize(relPlist)
    local stem = relPlist:gsub("%.plist$", "")
    if stem == relPlist then return Util.prefetchTexture(relPlist) end
    for _, ext in ipairs({ ".pvr.ccz", ".png", ".pvr" }) do
        if Util.fileExists(stem .. ext) then
            return Util.prefetchTexture(stem .. ext)
        end
    end
    return false
end

local warnedMissingSummons = {}

local function summonFramesInCache(name, kind)

    local Xml = require "game.xml"
    local parsed = Xml.loadFile(Util.path(Paths.get("Hero",
        kind .. "/" .. name .. ".xml")))
    local used = (kind == "Bullet") and { 0, 7 } or { 0, 1, 2, 3, 4, 5, 6, 7 }
    if name == "Amaterasu" or name == "SusanoTama" then
        used = { 0, 6, 7 }
    end
    local seen, total, missing, firstMissing = {}, 0, 0, nil
    local missingNames = {}
    for _, idx in ipairs(used) do
        local action = (parsed.actions or {})[idx + 1]
        for _, item in ipairs(action and action.items or {}) do
            if item.kind == "frame" and item.name ~= ""
                and not seen[item.name] then
                seen[item.name] = true
                total = total + 1
                if Util.frame(item.name) == nil then
                    missing = missing + 1
                    firstMissing = firstMissing or item.name
                    missingNames[#missingNames + 1] = item.name
                end
            end
        end
    end
    if total > 0 then
        return missing == 0, missing, firstMissing, total, missingNames
    end

    local cache = sfc()
    if cache.hasFramePrefix then
        local ok, found = pcall(cache.hasFramePrefix, cache, name)
        if ok then return found and true or false end
    end
    return Util.frame(name .. "_01.png") ~= nil
        or Util.frame(name .. "_1.png") ~= nil
        or Util.frame(name .. ".png") ~= nil
end

function Util.loadSummonSheet(name, kind)
    local own = Paths.heroDir(name) .. "/" .. name .. ".plist"
    local shared = Paths.get("Hero", kind .. "/" .. name .. ".plist")
    local loaded = false

    local candidates = (kind == "Bullet")
        and { shared, own } or { own, shared }
    for _, rel in ipairs(candidates) do
        if Util.fileExists(rel) and Util.loadSheet(rel) then
            loaded = true
        end
    end

    local individual = 0
    if not loaded then
        individual = Util.loadIndividualFrames(Paths.heroDir(name), name)
    end
    local inCache, missing, firstMissing, total, missingNames =
        summonFramesInCache(name, kind)
    if not inCache and missingNames and #missingNames > 0 then
        local probeDirs = { Paths.get("Hero", kind) }
        for _, dir in ipairs(individualDirs) do
            probeDirs[#probeDirs + 1] = dir
        end
        for _, frameName in ipairs(missingNames) do
            for _, dir in ipairs(probeDirs) do
                if Util.fileExists(dir .. "/" .. frameName) then
                    local status = registerIndividualFile(dir, frameName)
                    if status == "added" or status == "refreshed"
                        or status == "same" then
                        individual = individual + 1
                    end
                    break
                end
            end
        end
        inCache, missing, firstMissing, total =
            summonFramesInCache(name, kind)
    end
    if inCache then
        if loaded then return "sheet" end
        return individual > 0 and "individual" or "caster"
    end
    if loaded and not (total and total > 0) then return "sheet" end
    local key = kind .. "/" .. name
    if not warnedMissingSummons[key] then
        warnedMissingSummons[key] = true
        if total and total > 0 then
            print(string.format(
                "[ReEngine] WARNING summon %s: %d of %d frame(s)"
                .. " its XML draws are not in the cache"
                .. " (first: %s) - those frames will draw nothing",
                key, missing, total, tostring(firstMissing)))
        else
            print("[ReEngine] WARNING summon " .. key
                .. ": no plist (" .. own .. " / " .. shared
                .. ") and no " .. name .. "_* frame in the cache"
                .. " - it will draw nothing")
        end
    end
    return "missing"
end

local folderFramesLoaded = {}

local function staticFrameList(moduleName)
    local ok, list = pcall(require, moduleName)
    if ok and type(list) == "table" then return list end
    return nil
end

-- Folder-frame registration as a resumable job: the returned
-- function registers entries until its millisecond budget is
-- spent and returns "more" while entries remain, so preload
-- can slice a folder across frames instead of paying hundreds
-- of header reads in one. loadFolderFrames below is the
-- synchronous wrapper for callers that need the frames now.
local function folderFramesJob(folders, moduleName, tag, kind, exclude)
    if type(folders) == "string" then folders = { folders } end
    local folderKey = table.concat(folders, "|")
    if folderFramesLoaded[folderKey] then
        return function() return nil end
    end
    local names, seen = {}, {}
    local function want(path)
        if not path then return end
        local frame = path:match("([^/]+)$") or path
        if seen[path] or (exclude and exclude[frame]) then return end
        seen[path] = true
        names[#names + 1] = { path = path, frame = frame }
    end
    local staticCount = 0
    local staticList = staticFrameList(moduleName)
    if staticList then
        for _, name in ipairs(staticList) do want(name) end
        staticCount = #names
    end
    local listedCount = 0
    if re_list_dir then
        for _, folder in ipairs(folders) do
            local ok, entries = pcall(re_list_dir, Util.root() .. "/" .. folder)
            if ok and type(entries) == "table" then
                listedCount = listedCount + #entries
                for _, entry in ipairs(entries) do
                    if type(entry) == "string" and entry:sub(-4) == ".png" then
                        want(folder .. "/" .. entry)
                    end
                end
            end
        end
    end
    local cache = sfc()
    local tc = nil
    local added, skipped, failed = 0, 0, 0
    local failNames = {}
    local firstError = nil
    local function tryEntry(entry)
        local group = entry.path:match("^asset/UI/([^/]+)/")
        local plainGroups = { HeroHalf = true, SelectButton = true,
            HeroHead = true, Ougis = true, Record = true }
        local qualified = group and plainGroups[group]
            and (group .. "/" .. entry.frame) or nil
        if cache:getSpriteFrame(entry.frame)
            and (not qualified or cache:getSpriteFrame(qualified)) then
            return "skip"
        end
        tc = tc or texcache()
        local tex = tc:addImage(entry.path)
        if not tex then tex = tc:addImage(Util.path(entry.path)) end
        if not tex then return "fail" end
        local sz = tex:getContentSize()
        local frame = ax.SpriteFrame:createWithTexture(tex,
            ax.rect(0, 0, sz.width, sz.height))
        if not frame then return "fail" end
        if not cache:getSpriteFrame(entry.frame) then
            cache:addSpriteFrame(frame, entry.frame)
        end
        if qualified and not cache:getSpriteFrame(qualified) then
            cache:addSpriteFrame(frame, qualified)
        end
        return "add"
    end
    local at = 0
    local finished = false
    return function(budgetMs)
        if finished then return nil end
        if folderFramesLoaded[folderKey] then
            finished = true
            return nil
        end
        local t0 = os.clock and os.clock() or 0
        local budget = (budgetMs or 0) / 1000
        while at < #names do
            at = at + 1
            local entry = names[at]
            local ok, res = pcall(tryEntry, entry)
            if not ok then
                failed = failed + 1
                failNames[#failNames + 1] = entry.frame
                if not firstError then firstError = tostring(res) end
            elseif res == "add" then
                added = added + 1
            elseif res == "skip" then
                skipped = skipped + 1
            else
                failed = failed + 1
                failNames[#failNames + 1] = entry.frame
            end
            -- Check the clock every few entries: header reads
            -- are sub-ms each, os.clock per entry would cost
            -- as much as the work it slices.
            if budget > 0 and at % 8 == 0 and os.clock
                and os.clock() - t0 >= budget then
                return "more"
            end
        end
        finished = true
        print(string.format(
            "[ReEngine] " .. tag .. ": candidates=%d (static=%d, listed=%d)"
            .. " added=%d skipped=%d failed=%d",
            #names, staticCount, listedCount, added, skipped, failed))
        if failed > 0 then
            print("[ReEngine] WARNING " .. tag .. ": " .. failed
                .. " frame(s) could not be loaded, first: "
                .. table.concat(failNames, ", "))
        end
        if firstError then
            print("[ReEngine] WARNING " .. tag .. ": first load error: "
                .. firstError)
        end
        if added == 0 and skipped == 0 then
            print("[ReEngine] WARNING " .. tag .. ": ZERO " .. kind .. " frames"
                .. " registered from " .. folderKey .. " under "
                .. Util.root() .. " - folder missing or unreadable")
        end
        if failed == 0 and #names > 0 then
            folderFramesLoaded[folderKey] = true
        end
        return nil
    end
end

local function loadFolderFrames(folders, moduleName, tag, kind, exclude)
    folderFramesJob(folders, moduleName, tag, kind, exclude)()
end

-- Chunked folder-frame jobs for the preload queue, keyed the
-- same as the synchronous loaders so whichever runs first
-- does the work and the other becomes a no-op.
function Util.folderFramesJob(name)
    if name == "select" then
        local exclude = nil
        local uiList = staticFrameList("game.UIFrames")
        if uiList then
            exclude = {}
            for _, n in ipairs(uiList) do exclude[n] = true end
        end
        return folderFramesJob({
            Paths.get("HeroHalf"), Paths.get("SelectButton"),
            Paths.get("SelectLayer"), Paths.get("Background"),
        }, "game.SelectFrames", "loadSelectFrames", "select", exclude)
    elseif name == "ui" then
        return folderFramesJob({
            Paths.get("HeroHead"), Paths.get("InBattle"),
            Paths.get("Background"),
        }, "game.UIFrames", "loadUIFrames", "ui", nil)
    elseif name == "menu" then
        return folderFramesJob({
            Paths.get("MainMenu"), Paths.get("Background"),
            Paths.get("Logo"), Paths.get("GameMode"),
        }, "game.MenuFrames", "loadMenuFrames", "menu", nil)
    elseif name == "ougis2" then
        return folderFramesJob(Paths.get("Ougis"),
            "game.Ougis2Frames", "loadOugis2Frames", "ougis", nil)
    elseif name == "record" then
        return folderFramesJob({
            Paths.get("Record"), Paths.get("SelectLayer"),
            Paths.get("Background"),
        }, "game.RecordFrames", "loadRecordFrames", "record", nil)
    elseif name == "report" then
        return folderFramesJob(Paths.get("Report"),
            "game.ReportFrames", "loadReportFrames", "report", nil)
    elseif name == "result" then
        return folderFramesJob({
            Paths.get("Report"), Paths.get("Logo"),
            Paths.get("MainMenu"), Paths.get("Background"),
        }, "game.ResultFrames", "loadResultFrames", "result", nil)
    end
    return function() return nil end
end

function Util.loadSelectFrames()

    local exclude = nil
    local uiList = staticFrameList("game.UIFrames")
    if uiList then
        exclude = {}
        for _, name in ipairs(uiList) do exclude[name] = true end
    end
    loadFolderFrames({
        Paths.get("HeroHalf"), Paths.get("SelectButton"),
        Paths.get("SelectLayer"), Paths.get("Background"),
    }, "game.SelectFrames", "loadSelectFrames", "select", exclude)
end

function Util.loadUIFrames()
    loadFolderFrames({
        Paths.get("HeroHead"), Paths.get("InBattle"),
        Paths.get("Background"),
    }, "game.UIFrames", "loadUIFrames", "ui", nil)
end

function Util.loadMenuFrames()
    loadFolderFrames({
        Paths.get("MainMenu"), Paths.get("Background"),
        Paths.get("Logo"), Paths.get("GameMode"),
    }, "game.MenuFrames", "loadMenuFrames", "menu", nil)
end

function Util.loadOugis2Frames()
    loadFolderFrames(Paths.get("Ougis"), "game.Ougis2Frames", "loadOugis2Frames", "ougis", nil)
end

function Util.loadRecordFrames()
    loadFolderFrames({
        Paths.get("Record"), Paths.get("SelectLayer"),
        Paths.get("Background"),
    }, "game.RecordFrames", "loadRecordFrames", "record", nil)
end

function Util.loadReportFrames()
    loadFolderFrames(Paths.get("Report"), "game.ReportFrames", "loadReportFrames", "report", nil)
end

function Util.loadResultFrames()
    loadFolderFrames({
        Paths.get("Report"), Paths.get("Logo"),
        Paths.get("MainMenu"), Paths.get("Background"),
    }, "game.ResultFrames", "loadResultFrames", "result", nil)
end

-- Boot preload set, as preload-queue steps with the category
-- text the logo screen shows. Everything a battle needs that
-- does not depend on the roster is here - standing UI/effect/
-- HP-bar/flog sheets, folder frames, effect audio - so battle
-- entry later only pays for the roster itself. Keys match the
-- battle-entry steps, so work done here is never repeated.
local function preloadSteps()
    local steps = {
        { key = "paths", name = "paths",
            cat = "Loading UI asset", est = 2, fn = function()
            local vok, verr = pcall(Paths.verify)
            if not vok then
                print("[ReEngine] WARNING paths: verify raised: " .. tostring(verr))
            end
        end },
    }
    local function sheet(rel, cat, phase)
        steps[#steps + 1] = {
            key = "sheet:" .. rel, name = "sheet " .. rel,
            cat = cat, heavy = true, est = 4, phase = phase,
            fn = function()
                Util.loadSheet(rel)
                Util.prefetchSheetTexture(rel)
            end,
        }
    end
    for _, rel in ipairs({
        "asset/UI/Plist/NamePlate.plist",
        "asset/UI/Plist/Ougis.plist",
        "asset/UI/Plist/Map.plist",
        "asset/UI/Plist/Gears.plist",
        "asset/Hero/hpBar/hpBar.plist",
        "asset/Hero/hpBar/flogBar.plist",
    }) do
        sheet(rel, "Loading UI asset")
    end
    for _, rel in ipairs({
        "asset/Effect/SkillEffect.plist",
        "asset/Effect/DamageEffect.plist",
        "asset/Effect/Shadows.plist",
    }) do
        sheet(rel, "Loading effect asset", "logo")
    end
    for _, rel in ipairs({
        "asset/Hero/Flog/KotetsuFlog.plist",
        "asset/Hero/Flog/IzumoFlog.plist",
        "asset/Hero/Flog/KakashiFlog.plist",
    }) do
        sheet(rel, "Loading character asset", "logo")
    end
    for _, name in ipairs({
        "record", "report", "ougis2", "select",
        "ui", "menu", "result",
    }) do
        local jobName = name
        local job = nil
        steps[#steps + 1] = {
            key = "frames:" .. jobName,
            name = jobName .. " frames",
            cat = "Loading UI asset", est = 3,
            -- Folder order decides which folder wins a shared
            -- frame name (first registration wins), so the
            -- boot order is load-bearing: record/report/
            -- ougis2/select behind the cards, ui/menu/result
            -- at the logo, exactly as the old sliced preload.
            phase = (jobName == "ui" or jobName == "menu"
                or jobName == "result") and "logo" or nil,
            fn = function()
                job = job or Util.folderFramesJob(jobName)
                return job(3)
            end,
        }
    end
    steps[#steps + 1] = {
        key = "effect voices", name = "effect voices",
        cat = "Loading audio asset", est = 2,
        fn = function()
            local KTools = require "game.KTools"
            KTools.prepareFileOGG("Effect")
            KTools.prepareFileOGG("Ougis")
            KTools.prepareFileOGG("Menu")
            KTools.prepareFileOGG("Intro")
        end,
    }
    return steps
end

function Util.bootPreloadSteps()
    return preloadSteps()
end

function Util.preloadBoot()
    for _, step in ipairs(preloadSteps()) do
        local ok, res = pcall(step.fn)
        while ok and res == "more" do
            ok, res = pcall(step.fn)
        end
        if not ok then
            print("[ReEngine] WARNING preload step " .. step.name .. " raised: " .. tostring(res))
        end
    end
    print("[ReEngine] boot preload: folder frames + standing sheets registered at the logo phase")
end

function Util.preloadBootSliced(node, onStep, onDone)
    local steps = preloadSteps()
    local actions = {}
    for i, step in ipairs(steps) do
        local idx, st = i, step
        actions[#actions + 1] = ax.DelayTime:create(0.016)
        actions[#actions + 1] = ax.CallFunc:create(function()
            local ok, res = pcall(st.fn)
            while ok and res == "more" do
                ok, res = pcall(st.fn)
            end
            if not ok then
                print("[ReEngine] WARNING preload step " .. st.name .. " raised: " .. tostring(res))
            end
            if onStep then pcall(onStep, idx, #steps, st.name) end
        end)
    end
    actions[#actions + 1] = ax.CallFunc:create(function()
        print("[ReEngine] boot preload: folder frames + standing sheets registered at the logo phase")
        if onDone then onDone() end
    end)
    node:runAction(ax.Sequence:create(actions))
end

function Util.scanMaps(force)

    if Util._mapList and not force then return Util._mapList end
    local dir = Paths.get("Maps")
    local stems, seen = {}, {}
    local function addStem(stem)
        if stem and stem ~= "" and not seen[stem] then
            seen[stem] = true
            stems[#stems + 1] = stem
        end
    end
    if re_list_dir then
        local ok, entries = pcall(re_list_dir, Util.root() .. "/" .. dir)
        if ok and type(entries) == "table" then
            for _, e in ipairs(entries) do
                if type(e) == "string" and e:sub(-4) == ".tmx" then
                    addStem(e:sub(1, -5))
                end
            end
        end
    end
    for i = 1, 64 do
        if Util.fileExists(dir .. "/" .. i .. ".tmx") then
            addStem(tostring(i))
        end
    end
    if #stems == 0 then
        for i = 1, 5 do addStem(tostring(i)) end
    end
    table.sort(stems, function(a, b)
        local na, nb = tonumber(a), tonumber(b)
        if na and nb then return na < nb end
        if na then return true end
        if nb then return false end
        return a < b
    end)
    local list = {}
    for i, stem in ipairs(stems) do
        local entry = { stem = stem, file = dir .. "/" .. stem .. ".tmx",
            label = tonumber(stem) and ("Map " .. stem) or stem }
        if Util.fileExists(dir .. "/Preview/" .. stem .. ".png") then
            entry.preview = dir .. "/Preview/" .. stem .. ".png"
        end
        if Util.fileExists(dir .. "/map_bg" .. stem .. ".png") then
            entry.bg = dir .. "/map_bg" .. stem .. ".png"
        end
        entry.preview = entry.preview or entry.bg
        list[i] = entry
    end
    Util._mapList = list
    local names = {}
    for _, e in ipairs(list) do names[#names + 1] = e.stem end
    print("[ReEngine] map scan: " .. #list .. " map(s): "
        .. table.concat(names, ", "))
    return list
end

function Util.frame(name)
    if not name then return nil end
    return sfc():getSpriteFrame(name)
end

function Util.sprite(frameName)
    local f = Util.frame(frameName)
    if f then return ax.Sprite:createWithSpriteFrame(f) end
    if not frameName then return nil end
    local rel = Paths.normalize(frameName)
    if existsRaw(rel) then return ax.Sprite:create(rel) end
    local abs = absPath(rel)
    if abs ~= rel and existsRaw(abs) then return ax.Sprite:create(abs) end
    return nil
end

function Util.imageSprite(relPath)
    if type(relPath) ~= "string" then return nil end
    relPath = Paths.normalize(relPath)
    if existsRaw(relPath) then return ax.Sprite:create(relPath) end
    local abs = absPath(relPath)
    if abs ~= relPath and existsRaw(abs) then return ax.Sprite:create(abs) end
    return nil
end

function Util.frameSize(name)
    local f = Util.frame(name)
    if not f then return 0, 0 end
    return Translator.frameOriginalSize(f)
end

function Util.bmLabel(text, font, scale)
    font = Paths.normalize(font or Paths.get("Font", "1.fnt"))
    local l = nil
    local ok = pcall(function()
        l = ax.Label:createWithBMFont(font, text or "")
    end)
    if (not ok or not l) and absPath(font) ~= font then
        pcall(function()
            l = ax.Label:createWithBMFont(absPath(font), text or "")
        end)
    end
    if l and scale then l:setScale(scale) end
    return l
end

function Util.label(text, size, color)
    local l = ax.Label:createWithSystemFont(text or "", "Arial", size or 12)
    if color then l:setTextColor(color) end
    return l
end

function Util.coverWidth(spr, winW)
    if not spr or not winW then return end
    local w = spr:getContentSize().width
    if w > 0 and winW > w then
        spr:setScaleX(winW / w)
    end
end

function Util.touchable(node, fn, onBegan)
    local listener = ax.EventListenerTouchOneByOne:create()
    listener:setSwallowTouches(true)
    listener:registerScriptHandler(function(touch)
        local loc = touch:getLocation()
        local p = node:convertToNodeSpace(loc)
        local s = node:getContentSize()
        if p.x >= 0 and p.y >= 0 and p.x <= s.width and p.y <= s.height then
            if onBegan then onBegan(node) end
            return true
        end
        return false
    end, ax.Handler.EVENT_TOUCH_BEGAN)
    listener:registerScriptHandler(function(touch)
        local loc = touch:getLocation()
        local p = node:convertToNodeSpace(loc)
        local s = node:getContentSize()
        if p.x >= 0 and p.y >= 0 and p.x <= s.width and p.y <= s.height then
            fn(node)
        end
    end, ax.Handler.EVENT_TOUCH_ENDED)
    node:getEventDispatcher():addEventListenerWithSceneGraphPriority(listener, node)
    return listener
end

function Util.clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function Util.random(x)
    return math.random(0, x - 1)
end

function Util.dist(x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    return math.sqrt(dx * dx + dy * dy)
end

function Util.normalize(x, y)
    local len = math.sqrt(x * x + y * y)
    if len == 0 then return 0, 0 end
    return x / len, y / len
end

function Util.winSize()
    local vs = ax.Director:getInstance():getVisibleSize()
    return vs.width, vs.height
end

return Util
