-- Checks whether a character folder is complete and reports problems in plain words.
local Paths = require "game.Paths"
local Xml = require "game.xml"

local CharacterCheck = {}

CharacterCheck.SUPPORT = {
    Akamaru = "Kiba", Centipede = "Deidara", DogWall = "Kakashi",
    Karasu = "Kankuro", Sanshouuo = "Kankuro", Saso = "Kankuro",
    Parents = "Chiyo", Slug = "Tsunade", Kurama = "RikudoNaruto",
    MaskFudon = "Kakuzu", MaskKadon = "Kakuzu", MaskRaidon = "Kakuzu",
    DevaPath = "Pain", AsuraPath = "Pain", AnimalPath = "Pain",
    Han = "HardCore", Roshi = "HardCore",
}

CharacterCheck.TRANSFORM = {
    SageNaruto = "Naruto", RikudoNaruto = "Naruto",
    SageJiraiya = "Jiraiya", ImmortalSasuke = "Sasuke",
    RockLee = "Lee",
}

CharacterCheck.RESERVED = {
    AdditionalCharacter = true, Skills = true, Monster = true,
    Bullet = true, Flog = true, hpBar = true,
}

local EVENTS = {}
for _, k in ipairs({

    "setSound", "setDSound", "setMove", "setCharge", "setChargeB",
    "setJump", "stopJump", "setAttackBox", "setSkillEffect",
    "setMon", "setMonGo", "setMonAttack", "setClone", "setBullet",
    "setTrap", "setBuff", "setCommand", "setCinematic",

    "setDelay", "setDetonation", "setActionResume",
    "setActionResume2", "setTransform", "setOugis", "setFlipped",
    "setShadow", "setFont",
}) do EVENTS[k] = true end
CharacterCheck.EVENTS = EVENTS

local COMMANDS = {}
for _, k in ipairs({
    "addHP", "setInvincible", "reInvincible", "setGainCKR",
    "setInvisible", "reInvisible", "setTransport", "setTransport2",
    "reTransport", "setDead", "findTarget", "setRevive",
    "setTrade", "addExtern", "pauseJump", "setCounter",
}) do COMMANDS[k] = true end

local CLONES = {
    Nagato = { "DevaPath" }, Kiba = { "Akamaru" },
    Kakuzu = { "MaskRaidon", "MaskFudon", "MaskKadon" },
    Kankuro = { "Karasu", "Sanshouuo", "Saso" },
    Chiyo = { "Parents" }, DevaPath = { "AnimalPath", "AsuraPath" },
    Tsunade = { "Slug" }, Kakashi = { "DogWall" },
    Deidara = { "Centipede" }, Naruto = { "Naruto" },
    SageNaruto = { "SageNaruto" },
    RikudoNaruto = { "RikudoNaruto", "Kurama" },
}

local TRAPS = {
    Amaterasu = "Bullet/Amaterasu.xml", Kusuri = "Bullet/Kusuri.xml",
    KageBom = "Monster/KageBom.xml",
}
local TRANSFORM_FROM = {
    Naruto = true, SageNaruto = true, Jiraiya = true,
    Sasuke = true, Lee = true, RockLee = true,
}

local ACTION_NAMES = {
    "Idle", "Walk", "Hurt", "AirHurt", "KnockDown", "Float",
    "Dead", "nAttack", "skill01", "skill02", "skill03",
    "skill04", "skill05",
}

local function root()
    return re_assets_root and re_assets_root() or "."
end

local pass = nil

local function withPass(fn)
    if pass then return fn() end
    pass = { reads = {}, probes = {}, listings = {}, sets = {} }
    local out = { pcall(fn) }
    pass = nil
    if not out[1] then error(out[2], 0) end
    return table.unpack(out, 2)
end

local function readText(rel)
    if pass and pass.reads[rel] ~= nil then
        return pass.reads[rel] or nil
    end
    local f = io.open(root() .. "/" .. rel, "rb")
    local s = nil
    if f then
        s = f:read("*a")
        f:close()
    end
    if pass then pass.reads[rel] = s or false end
    return s
end

local function exists(rel)
    if pass and pass.probes[rel] ~= nil then return pass.probes[rel] end
    local found = nil
    if pass then

        local dir, name = rel:match("^(.*)/([^/]+)$")
        if dir then
            if pass.sets[dir] == nil then
                local entries = CharacterCheck.listDir(dir)
                if #entries == 0 then
                    pass.sets[dir] = false
                else
                    local set = {}
                    for _, entry in ipairs(entries) do
                        set[entry:lower()] = true
                    end
                    pass.sets[dir] = set
                end
            end
            if pass.sets[dir] then
                found = pass.sets[dir][name:lower()] or false
            end
        end
    end
    if found == nil then
        local f = io.open(root() .. "/" .. rel, "rb")
        found = f ~= nil
        if f then f:close() end
    end
    if pass then pass.probes[rel] = found end
    return found
end
CharacterCheck.exists = exists

function CharacterCheck.listDir(rel)
    if pass and pass.listings[rel] then return pass.listings[rel] end
    if not re_list_dir then return {} end
    local ok, entries = pcall(re_list_dir, root() .. "/" .. rel)
    if not (ok and type(entries) == "table") then return {} end

    local out = {}
    for _, entry in ipairs(entries) do
        if type(entry) == "string" then
            out[#out + 1] = (entry:gsub("/+$", ""))
        end
    end
    if pass then pass.listings[rel] = out end
    return out
end

function CharacterCheck.kindOf(name)
    if CharacterCheck.TRANSFORM[name] then return "transform" end
    if CharacterCheck.SUPPORT[name] then return "support" end
    return "playable"
end

local function plistFrames(rel, into)
    local text = readText(rel)
    if not text then return false end
    for frame in text:gmatch("<key>([^<]+%.png)</key>") do
        into[frame] = true
    end
    return true
end

local function plistTexture(rel)
    local text = readText(rel)
    if not text then return nil end
    local tex = text:match("<key>textureFileName</key>%s*<string>([^<]+)</string>")
        or text:match("<key>realTextureFileName</key>%s*<string>([^<]+)</string>")
    return tex and (tex:match("([^/]+)$") or tex) or nil
end

local function individualSet(dir, parsed, exclude)
    local set = {}
    for _, entry in ipairs(CharacterCheck.listDir(dir)) do
        if entry:lower():sub(-4) == ".png" and entry ~= exclude then
            set[entry] = true
        end
    end
    if parsed then
        for _, action in ipairs(parsed.actions) do
            for _, item in ipairs(action.items) do
                if item.kind == "frame" and item.name ~= ""
                    and item.name ~= exclude and not set[item.name]
                    and exists(dir .. "/" .. item.name) then
                    set[item.name] = true
                end
            end
        end
    end
    local count = 0
    for _ in pairs(set) do count = count + 1 end
    return set, count
end

local function shortList(names, max)
    table.sort(names)
    if #names <= max then return table.concat(names, ", ") end
    local head = {}
    for i = 1, max do head[i] = names[i] end
    return table.concat(head, ", ")
        .. string.format(", dan %d lagi", #names - max)
end

local function offsetInfo(dir)
    local text = readText(dir .. "/offset.txt")
    if not text then return false, 0, {} end
    text = text:gsub("^\239\187\191", "")
    local function num(tok)
        if type(tok) ~= "string" then return nil end
        if not tok:find(".", 1, true) then
            tok = tok:gsub(",", ".", 1)
        end
        local v = tonumber(tok)
        if not v or v ~= v or v <= -10000 or v >= 10000 then
            return nil
        end
        return v
    end
    local function int(tok)
        local v = num(tok)
        if not v or v ~= math.floor(v) or v < 0 or v > 99999 then
            return nil
        end
        return v
    end
    local segments, bad, lineNo = 0, {}, 0
    for rawLine in (text .. "\n"):gmatch("(.-)\n") do
        lineNo = lineNo + 1
        local line = rawLine:gsub("#.*$", "")
        local tok = {}
        for word in line:gmatch("%S+") do tok[#tok + 1] = word end
        if #tok > 0 then
            local ok = false
            if #tok == 5 then
                ok = int(tok[2]) and int(tok[3])
                    and num(tok[4]) and num(tok[5])
                    and tok[1]:lower():gsub("%.png$", "")
                        :gsub("_+$", "") ~= ""
            elseif #tok == 4 then
                local a, b = tok[2]:match("^(%d+)%-(%d+)$")
                ok = int(a) and int(b) and num(tok[3])
                    and num(tok[4])
                    and tok[1]:lower():gsub("%.png$", "")
                        :gsub("_+$", "") ~= ""
            elseif #tok == 3 then
                ok = num(tok[2]) and num(tok[3])
            end
            if ok then
                segments = segments + 1
            else
                bad[#bad + 1] = string.format("%s/offset.txt:%d: %s",
                    dir, lineNo, (line:match("^%s*(.-)%s*$") or ""))
            end
        end
    end
    return true, segments, bad
end
CharacterCheck.offsetInfo = function(name)
    if not pass then
        return withPass(function()
            return CharacterCheck.offsetInfo(name)
        end)
    end
    return offsetInfo(Paths.heroDir(name))
end

function CharacterCheck.check(name, kind)
    if not pass then
        return withPass(function() return CharacterCheck.check(name, kind) end)
    end
    kind = kind or CharacterCheck.kindOf(name)
    local dir = Paths.heroDir(name)
    local issues = {}
    local function err(text)
        issues[#issues + 1] = { level = "ERROR", text = text }
    end
    local function warn(text)
        issues[#issues + 1] = { level = "WARNING", text = text }
    end

    local xmlRel = dir .. "/" .. name .. ".xml"
    local xmlText = readText(xmlRel)
    local parsed = nil
    if not xmlText then
        err("XML tidak ada: " .. xmlRel
            .. " - karakter ini tidak bisa masuk battle sama sekali")
    else
        parsed = Xml.parse(xmlText)
        if #parsed.actions == 0 then
            err("XML ada tapi tidak ada satu pun <action> yang terbaca: "
                .. xmlRel)
            parsed = nil
        elseif #parsed.actions < 13 then
            err(string.format(
                "XML cuma punya %d action, game membaca 13 pertama "
                .. "(Idle sampai skill05) - sisanya dianggap kosong",
                #parsed.actions))
        end
    end

    if parsed then
        local idle = Xml.readDate(parsed.actions[1])
        if (tonumber(idle.attackValue) or 0) <= 0 then
            err("HP di <date> Idle kosong atau 0 - karakter lahir langsung mati")
        end
        if idle.attackRangeY <= 0 then
            warn("tinggi badan (attackRangeY di Idle) 0 - HP bar dan efek akan salah tempat")
        elseif idle.attackRangeY < 50 or idle.attackRangeY > 100 then

            warn(string.format(
                "tinggi badan (attackRangeY di Idle) %d, di luar wajar 50-100 "
                .. "- HP bar akan melintang di badan atau melayang; "
                .. "cek urutan <date> Idle", idle.attackRangeY))
        end
        if idle.coldDown <= 0 then
            warn("kecepatan jalan (coldDown di Idle) 0 - karakter/monster "
                .. "ini akan merayap; cek urutan <date> Idle")
        end
        for i = 1, math.min(13, #parsed.actions) do
            local hasFrame = false
            for _, item in ipairs(parsed.actions[i].items) do
                if item.kind == "frame" then hasFrame = true break end
            end

            if not hasFrame and (kind ~= "support" or i == 1) then
                if i <= 8 then
                    err("action " .. ACTION_NAMES[i]
                        .. " tidak punya frame - badan hilang saat itu")
                else
                    warn("action " .. ACTION_NAMES[i]
                        .. " kosong (normal kalau memang diisi buff/transform, "
                        .. "selain itu skill-nya tidak bergerak)")
                end
            end
        end
    end

    local frames = {}
    local ownPlist = dir .. "/" .. name .. ".plist"
    local ownAtlas = plistFrames(ownPlist, frames)
    local ownTex = nil
    if ownAtlas then
        ownTex = plistTexture(ownPlist)
        if ownTex and not exists(dir .. "/" .. ownTex) then
            err("tekstur yang disebut plist tidak ada: " .. dir .. "/" .. ownTex)
        end
    end
    local individual, individualCount =
        individualSet(dir, parsed, ownTex)
    if not ownAtlas and individualCount == 0 then
        err("plist sprite tidak ada: " .. ownPlist
            .. " (dan tidak ada PNG individual di foldernya)")
    end
    local skillPlist = Paths.get("Hero", "Skills/" .. name .. "_Skill.plist")
    if not plistFrames(skillPlist, frames) and kind == "playable"
        and individualCount == 0 then

        warn("sheet skill tidak ada: " .. skillPlist
            .. " (tidak apa-apa kalau semua frame sudah di plist utama, seperti Kiba)")
    end
    local ownIndividual = {}
    for frame in pairs(individual) do ownIndividual[frame] = true end
    local base = CharacterCheck.TRANSFORM[name]
    if base then
        local baseDir = Paths.heroDir(base)
        plistFrames(baseDir .. "/" .. base .. ".plist", frames)
        plistFrames(Paths.get("Hero", "Skills/" .. base .. "_Skill.plist"), frames)

        local baseSet = individualSet(baseDir, nil,
            plistTexture(baseDir .. "/" .. base .. ".plist"))
        for frame in pairs(baseSet) do individual[frame] = true end
    end

    local spriteMode = "atlas"
    if not ownAtlas then
        spriteMode = individualCount > 0 and "individual" or "tanpa-sprite"
    else
        for frame in pairs(ownIndividual) do
            if not frames[frame] then spriteMode = "campuran" break end
        end
    end

    local offsetPresent, offsetSegments, offsetBad =
        offsetInfo(dir)
    for i, line in ipairs(offsetBad) do
        if i <= 3 then
            warn("offset.txt baris rusak diabaikan game: " .. line)
        end
    end
    if #offsetBad > 3 then
        warn(string.format(
            "offset.txt: %d baris rusak lainnya juga diabaikan",
            #offsetBad - 3))
    end

    if parsed then
        local missingFrames, seenFrame = {}, {}
        local unknownEvents, unknownCommands = {}, {}
        local missingRefs, missingSounds = {}, {}
        local cloneUsed, transformUsed = false, false
        for _, action in ipairs(parsed.actions) do
            for _, item in ipairs(action.items) do
                if item.kind == "frame" then
                    if not frames[item.name] and not individual[item.name]
                        and not seenFrame[item.name] then
                        seenFrame[item.name] = true
                        missingFrames[#missingFrames + 1] = item.name
                    end
                elseif item.kind == "event" then
                    local key, value = item.key, item.value or ""
                    if not EVENTS[key] then
                        unknownEvents[key] = (unknownEvents[key] or 0) + 1
                    elseif key == "setCommand" and not COMMANDS[value] then
                        unknownCommands[value] = true
                    elseif key == "setMon" or key == "setMonGo" then
                        if not exists(Paths.get("Hero", "Monster/" .. value .. ".xml")) then
                            missingRefs[key .. " " .. value
                                .. " (asset/Hero/Monster/" .. value .. ".xml)"] = true
                        end
                    elseif key == "setBullet" then
                        if not exists(Paths.get("Hero", "Bullet/" .. value .. ".xml")) then
                            missingRefs["setBullet " .. value
                                .. " (asset/Hero/Bullet/" .. value .. ".xml)"] = true
                        end
                    elseif key == "setTrap" then
                        if not TRAPS[value] then
                            missingRefs["setTrap " .. value
                                .. " (setTrap cuma kenal Amaterasu, Kusuri, KageBom)"] = true
                        elseif not exists(Paths.get("Hero", TRAPS[value])) then
                            missingRefs["setTrap " .. value
                                .. " (asset/Hero/" .. TRAPS[value] .. ")"] = true
                        end
                    elseif key == "setClone" then
                        cloneUsed = true
                    elseif key == "setTransform" then
                        transformUsed = true
                    elseif key == "setSound" or key == "setDSound" then
                        if value ~= "" and not exists(Paths.normalize(value)) then
                            missingSounds[value] = true
                        end
                    end
                end
            end
        end
        if #missingFrames > 0 then
            if individualCount > 0 then
                err(string.format(
                    "%d frame di XML tidak ada di plist maupun sebagai "
                    .. "PNG individual di %s/: %s",
                    #missingFrames, dir, shortList(missingFrames, 6)))
            else
                err(string.format(
                    "%d frame di XML tidak ada di plist sendiri/sheet skill%s: %s",
                    #missingFrames,
                    base and (" (termasuk sheet " .. base .. ")") or "",
                    shortList(missingFrames, 6)))
            end
        end
        local ev = {}
        for k, n in pairs(unknownEvents) do
            ev[#ev + 1] = string.format("%s (%dx)", k, n)
        end
        if #ev > 0 then
            err("event tidak dikenal, game mengabaikannya diam-diam - "
                .. "cek ejaannya: " .. shortList(ev, 6))
        end
        local cm = {}
        for k in pairs(unknownCommands) do cm[#cm + 1] = k end
        if #cm > 0 then
            err("setCommand tidak dikenal: " .. shortList(cm, 6))
        end
        local rf = {}
        for k in pairs(missingRefs) do rf[#rf + 1] = k end
        if #rf > 0 then
            err("summon/peluru yang dipanggil tidak ada filenya: "
                .. shortList(rf, 6))
        end
        if cloneUsed then
            if not CLONES[name] then
                err("XML memakai setClone, tapi setClone cuma jalan untuk "
                    .. "karakter bawaan tertentu (Naruto, Kiba, Kankuro, dll) - "
                    .. "untuk " .. name .. " tidak akan terjadi apa-apa. "
                    .. "Pakai setMon/setMonGo untuk summon custom")
            else
                for _, clone in ipairs(CLONES[name]) do
                    if not exists(Paths.heroDir(clone) .. "/" .. clone .. ".xml") then
                        err("clone/summon " .. clone .. " tidak ada foldernya "
                            .. "(asset/Hero/AdditionalCharacter/" .. clone .. ")")
                    end
                end
            end
        end
        if transformUsed and not TRANSFORM_FROM[name] then
            err("XML memakai setTransform, tapi rantai transform cuma ada "
                .. "untuk Naruto, Jiraiya, Sasuke dan Lee - untuk " .. name
                .. " tidak akan terjadi apa-apa")
        end
        local sn = {}
        for k in pairs(missingSounds) do sn[#sn + 1] = k end
        if #sn > 0 then
            warn(string.format("%d suara di XML tidak ada filenya: %s",
                #sn, shortList(sn, 4)))
        end
    end

    if kind ~= "support" then
        local icons = {}
        for i = 1, 5 do
            local rel = Paths.get("InBattle",
                string.format("%s_skill%d.png", name, i))
            if not exists(rel) then icons[#icons + 1] = rel end
        end
        if #icons > 0 then
            local text = "ikon skill hilang: " .. shortList(icons, 5)
            if kind == "playable" then err(text .. " - tombolnya kosong di battle")
            else warn(text) end
        end
        if not exists(Paths.get("HeroHead", name .. ".png")) then
            warn("avatar HUD tidak ada: asset/UI/HeroHead/" .. name .. ".png")
        end
        if not exists(Paths.get("Ougis", name .. ".png")) then
            warn("gambar cut-in ougis tidak ada: asset/UI/Ougis/" .. name .. ".png")
        end
        if not exists(Paths.get("Audio", "Ougis/" .. name .. "_ougis.mp3")) then
            warn("suara ougis tidak ada: asset/Audio/Ougis/" .. name .. "_ougis.mp3")
        end
    end
    if kind == "playable" then
        local art = {
            { Paths.get("SelectButton", name .. ".png"),
                "kartu select (grid akan memakai kartu kosong + nama)" },
            { Paths.get("HeroHalf", name .. ".png"), "gambar preview select" },
            { Paths.get("Record", name .. ".png"), "gambar record/skill" },
            { Paths.get("Report", name .. "_small.png"), "ikon kecil report" },
            { Paths.get("Report", name .. "_rp.png"), "ikon report" },
            { Paths.get("Audio", "Intro/" .. name .. ".mp3"),
                "suara saat kartu dipilih" },
        }
        for _, entry in ipairs(art) do
            if not exists(entry[1]) then
                warn(entry[2] .. " tidak ada: " .. entry[1])
            end
        end
        if #CharacterCheck.listDir(Paths.get("Audio", name)) == 0 then
            warn("folder suara kosong/tidak ada: asset/Audio/" .. name .. "/")
        end
    end

    local errors, warnings = 0, 0
    for _, issue in ipairs(issues) do
        if issue.level == "ERROR" then errors = errors + 1
        else warnings = warnings + 1 end
    end
    return { name = name, kind = kind, dir = dir, issues = issues,
        errors = errors, warnings = warnings,
        mode = spriteMode, individual = individualCount,
        offsetPresent = offsetPresent,
        offsetSegments = offsetSegments,
        offsetBad = #offsetBad }
end

function CharacterCheck.spriteMode(name)
    if not pass then
        return withPass(function()
            return CharacterCheck.spriteMode(name)
        end)
    end
    local dir = Paths.heroDir(name)
    local frames = {}
    local ownAtlas = plistFrames(dir .. "/" .. name .. ".plist", frames)
    plistFrames(Paths.get("Hero", "Skills/" .. name .. "_Skill.plist"),
        frames)
    local xmlText = readText(dir .. "/" .. name .. ".xml")
    local parsed = xmlText and Xml.parse(xmlText) or nil
    local set, count = individualSet(dir, parsed,
        ownAtlas and plistTexture(dir .. "/" .. name .. ".plist") or nil)
    local offsetPresent, offsetSegments = offsetInfo(dir)
    local segments = offsetPresent and offsetSegments or nil
    if not ownAtlas then
        return count > 0 and "individual" or "tanpa-sprite", count,
            segments
    end
    for frame in pairs(set) do
        if not frames[frame] then
            return "campuran", count, segments
        end
    end
    return "atlas", count, segments
end

function CharacterCheck.roster(gridNames, extraNames)
    if not pass then
        return withPass(function()
            return CharacterCheck.roster(gridNames, extraNames)
        end)
    end
    if not gridNames then
        gridNames = require("game.CharacterList").flatten()
    end
    local out, seen = {}, {}
    local function add(name, kind)
        if name and name ~= "None" and not seen[name] then
            seen[name] = true
            out[#out + 1] = { name = name, kind = kind }
        end
    end
    for _, name in ipairs(gridNames or {}) do add(name, "playable") end
    for _, name in ipairs(extraNames or {}) do add(name, "playable") end
    local known = {}
    for name in pairs(CharacterCheck.TRANSFORM) do
        known[#known + 1] = { name = name, kind = "transform" }
    end
    for name in pairs(CharacterCheck.SUPPORT) do
        known[#known + 1] = { name = name, kind = "support" }
    end
    table.sort(known, function(a, b) return a.name < b.name end)
    for _, entry in ipairs(known) do
        if exists(Paths.heroDir(entry.name) .. "/" .. entry.name .. ".xml") then
            add(entry.name, entry.kind)
        end
    end
    return out
end

function CharacterCheck.lines(result)
    local kindText = { playable = "karakter playable",
        transform = "bentuk transform", support = "karakter pendukung" }
    local out = { string.format("%s - %s - %s", result.name,
        kindText[result.kind] or result.kind, result.dir) }

    if result.mode == "individual" then
        out[#out + 1] = string.format(
            "  Mode sprite: PNG individual (testing) - %d file PNG "
            .. "di folder, tanpa plist, offset otomatis aktif: "
            .. "kotak piksel tidak transparan diukur engine, frame "
            .. "ter-trim + offset seperti hasil pack atlas.",
            result.individual or 0)
    elseif result.mode == "campuran" then
        out[#out + 1] = string.format(
            "  Mode sprite: campuran - atlas utama + %d PNG individual "
            .. "di folder (mengisi frame yang tidak ada di atlas; "
            .. "offset otomatis aktif untuk PNG individualnya).",
            result.individual or 0)
    end
    if result.offsetPresent then
        out[#out + 1] = string.format(
            "  offset.txt aktif: %d segmen geseran pivot%s%s.",
            result.offsetSegments or 0,
            (result.offsetBad or 0) > 0
                and string.format(" (%d baris rusak diabaikan)",
                    result.offsetBad) or "",
            result.mode == "atlas"
                and " (tidak dipakai selama atlas/plist menang)"
                or "")
    end
    if #result.issues == 0 then
        out[#out + 1] = "  Bersih. Tidak ada yang hilang."
    end
    for _, issue in ipairs(result.issues) do
        out[#out + 1] = "  " .. issue.level .. ": " .. issue.text
    end
    return out
end

function CharacterCheck.checkAll(roster)

    if not pass then
        return withPass(function() return CharacterCheck.checkAll(roster) end)
    end
    local results, errors, warnings = {}, 0, 0
    for _, entry in ipairs(roster) do
        local ok, result = pcall(CharacterCheck.check, entry.name, entry.kind)
        if not ok then
            result = { name = entry.name, kind = entry.kind, dir = "?",
                issues = { { level = "ERROR",
                    text = "checker sendiri gagal: " .. tostring(result) } },
                errors = 1, warnings = 0 }
        end
        results[#results + 1] = result
        errors = errors + result.errors
        warnings = warnings + result.warnings
    end
    CharacterCheck.writeReport(results)
    return results, errors, warnings
end

function CharacterCheck.writeReport(results)
    local lines = {
        "Naruto Senki ReEngine - hasil validation checker",
        "ERROR = battle rusak / gerakan diam-diam tidak jalan.",
        "WARNING = tetap jalan, ada yang terlihat atau terdengar kosong.",
        "",
    }
    local errors, warnings = 0, 0
    for _, result in ipairs(results) do
        errors = errors + result.errors
        warnings = warnings + result.warnings
        for _, line in ipairs(CharacterCheck.lines(result)) do
            lines[#lines + 1] = line
        end
        lines[#lines + 1] = ""
    end
    lines[#lines + 1] = string.format("Total: %d karakter, %d ERROR, %d WARNING.",
        #results, errors, warnings)
    local f = io.open(root() .. "/save/validation.txt", "wb")
    if f then
        f:write(table.concat(lines, "\n") .. "\n")
        f:close()
        return true
    end
    return false
end

return CharacterCheck
