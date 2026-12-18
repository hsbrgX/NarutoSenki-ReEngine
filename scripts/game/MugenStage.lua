-- MUGEN stages in select and battle (Tester Mode).
local Defines = require "game.Defines"
local Util = require "game.util"
local Paths = require "game.Paths"

local MugenStage = {}

local W = Defines.W

local ready = false

local function rust()
    return rawget(_G, "__rust")
end

function MugenStage.available()
    local R = rust()
    return R ~= nil and R.mugen_load ~= nil
        and rawget(_G, "re_mugen_info") ~= nil
end

local testingModeCache = nil
function MugenStage.testingMode()
    if testingModeCache then return testingModeCache end
    local text = Util.readText("save/testing_mode.txt")
    local mode = text and text:match("(%a+)") or nil
    mode = mode and mode:lower() or nil
    testingModeCache = (mode == "mugen") and "mugen" or "senki"
    return testingModeCache
end

function MugenStage.setTestingMode(mode)
    mode = (mode == "mugen") and "mugen" or "senki"
    testingModeCache = mode
    local f = io.open(Util.path("save/testing_mode.txt"), "wb")
    if f then
        f:write(mode .. "\n")
        f:close()
    else
        print("[ReEngine] WARNING save/testing_mode.txt tidak"
            .. " bisa ditulis, pilihan mode Tester tidak diingat")
    end
    print("[ReEngine] Tester stage mode: "
        .. (mode == "mugen" and "MUGEN (hanya stage MUGEN + map 6,"
            .. " gerak maju-mundur 1:1)"
            or "SENKI (hanya map TMX biasa selain map 6)"))
    return mode
end

-- Footing comes from the original MUGEN stage floor, not the TMX floor.
function MugenStage.groundY()
    if not MugenStage.active() then return nil end
    local R = rust()
    if not R or not R.mugen_status then return nil end
    local state, _name, _music, _err, _vol, ground =
        R.mugen_status()
    if state ~= "ready" or type(ground) ~= "number"
        or ground ~= ground then
        return nil
    end
    return ground
end

function MugenStage.halfWidth()
    if not MugenStage.active() then return nil end
    local R = rust()
    if not R or not R.mugen_status then return nil end
    local state, _n, _m, _e, _v, _g, half = R.mugen_status()
    if state ~= "ready" or type(half) ~= "number"
        or half ~= half or half <= 0 then
        return nil
    end
    return half
end

-- Covered rect: the camera may never show black outside the stage.
function MugenStage.bounds()
    if not MugenStage.active() then return nil end
    local R = rust()
    if not R or not R.mugen_status then return nil end
    local state, _n, _m, _e, _v, _g, _h, enc = R.mugen_status()
    if state ~= "ready" or type(enc) ~= "string" then
        return nil
    end
    local nums = {}
    for part in enc:gmatch("[^,]+") do
        nums[#nums + 1] = tonumber(part)
    end
    if #nums < 14 then return nil end
    for i = 1, 14 do
        if type(nums[i]) ~= "number" or nums[i] ~= nums[i] then
            return nil
        end
    end
    return {
        covL = nums[1], covR = nums[2],
        covB = nums[3], covT = nums[4],
        camL = nums[5], camR = nums[6],
        tension = nums[7], vFollow = nums[8],
        floorTension = nums[9], camUpMax = nums[10],
        playerL = nums[11], playerR = nums[12],
        screenEdge = nums[13], zoomOutRatio = nums[14],
    }
end

local function readFloorStem(dir)
    local text = Util.readText(dir .. "/mugen.txt")
    if not text then return nil end
    for raw in (text .. "\n"):gmatch("(.-)\r?\n") do
        local line = raw:gsub("[#;].*$", "")
        local k, v = line:match("^%s*([^=:%s]+)%s*[=:%s]%s*(.-)%s*$")
        if k and (k:lower() == "lantai" or k:lower() == "floor") then
            local n = tonumber(v)
            if n and n == math.floor(n) and n >= 1 and n <= 64 then
                return tostring(n)
            end
            print("[ReEngine] WARNING mugen.txt lantai '" .. tostring(v)
                .. "' bukan stem map angka 1-64, diabaikan ("
                .. dir .. "/mugen.txt)")
            return nil
        end
    end
    return nil
end

function MugenStage.scan()
    local out = {}
    if not MugenStage.available() or not re_list_dir then
        return out
    end
    local dir = Paths.get("Maps", "mugen")
    local ok, entries = pcall(re_list_dir, Util.root() .. "/" .. dir)
    if not ok or type(entries) ~= "table" then return out end
    local folders = {}
    for _, e in ipairs(entries) do
        if type(e) == "string" and e:sub(-1) == "/" then
            folders[#folders + 1] = e:sub(1, -2)
        end
    end
    table.sort(folders)
    for _, folder in ipairs(folders) do
        local sub = dir .. "/" .. folder
        local ok2, files = pcall(re_list_dir, Util.root() .. "/" .. sub)
        if ok2 and type(files) == "table" then
            local defs = {}
            for _, f in ipairs(files) do
                if type(f) == "string"
                    and f:lower():sub(-4) == ".def" then
                    defs[#defs + 1] = f
                end
            end
            table.sort(defs)
            for _, f in ipairs(defs) do
                local abs = Util.root() .. "/" .. sub .. "/" .. f
                local ok3, name, _author, _music, _n =
                    pcall(re_mugen_info, abs)
                if ok3 and name then
                    out[#out + 1] = {
                        def = abs,
                        label = name,
                        folder = folder,
                        key = "mugen_" .. folder:gsub("[^%w%-_]", "_"),
                        floorStem = readFloorStem(sub),
                    }
                else
                    print("[ReEngine] WARNING stage MUGEN " .. sub
                        .. "/" .. f .. " dilewati: "
                        .. tostring(_author))
                end
            end
        end
    end
    table.sort(out, function(a, b)
        local la, lb = a.label:lower(), b.label:lower()
        if la ~= lb then return la < lb end
        return a.folder < b.folder
    end)
    if #out > 0 then
        local names = {}
        for _, e in ipairs(out) do names[#names + 1] = e.label end
        print("[ReEngine] mugen stage scan: " .. #out
            .. " stage(s): " .. table.concat(names, ", "))
    end
    return out
end

function MugenStage.active()
    return ready and Defines.stageId ~= nil
end

function MugenStage.floorActive()
    return MugenStage.active() and Defines.stageFloorStem ~= nil
end

function MugenStage.clearChoice()
    Defines.stageId, Defines.stageName = nil, nil
    Defines.stageFloorStem = nil
    Defines.stageTesting1to1 = false
end

function MugenStage.choose(entry, testingMugen)
    Defines.stageId = entry.def
    Defines.stageName = entry.label
    Defines.stageFloorStem = nil
    Defines.stageTesting1to1 = testingMugen and true or false
    if testingMugen then
        print("[ReEngine] mugen stage dipilih (Tester MUGEN): " .. entry.label .. " (" .. entry.def
            .. "), 1:1 apa adanya (origin tengah, xscale x"
            .. " zoomin, mugen.txt skala/geser diabaikan),"
            .. " lantai TMX diabaikan,"
            .. " map pendamping 1 visual sembunyi")
        return 1
    end
    local stem = entry.floorStem
    if stem then
        local rel = Paths.get("Maps", stem .. ".tmx")
        if Util.fileExists(rel) then
            Defines.stageFloorStem = stem
            local seat = 1
            for i, e in ipairs(Util.scanMaps()) do
                if e.stem == stem then seat = i break end
            end
            print("[ReEngine] mugen stage dipilih: " .. entry.label
                .. " (" .. entry.def .. "), lantai TMX stem " .. stem
                .. " (" .. rel .. " ada): layer floor tampil di atas"
                .. " stage, background + map_bg sembunyi, map"
                .. " pendamping kursi " .. seat)
            return seat
        end
        print("[ReEngine] WARNING mugen stage " .. entry.label
            .. ": lantai=" .. stem .. " tapi " .. rel
            .. " tidak ada - map pendamping 1, visual TMX sembunyi"
            .. " seperti biasa")
    else
        print("[ReEngine] mugen stage dipilih: " .. entry.label
            .. " (" .. entry.def .. "), tanpa lantai= di mugen.txt:"
            .. " map pendamping 1, visual TMX sembunyi")
    end
    return 1
end

function MugenStage.music()
    if not MugenStage.active() then return nil end
    local R = rust()
    if not R or not R.mugen_status then return nil end
    local state, _name, music, _err, vol = R.mugen_status()
    if state ~= "ready" or not music then return nil end
    return music, vol or 1
end

function MugenStage.loadStep(loadLayer)
    if not Defines.stageId then
        ready = false
        local R = rust()
        if R and R.mugen_set_battle then R.mugen_set_battle(false) end
        return nil
    end
    if not MugenStage.available() then
        print("[ReEngine] WARNING stage MUGEN dipilih tapi runtime"
            .. " ini tidak bisa membacanya - battle map biasa")
        MugenStage.clearChoice()
        ready = false
        return nil
    end
    local step = { name = "mugen stage" }
    local started = false
    local polls = 0
    step.fn = function()
        local R = rust()
        if not started then
            started = true
            local state, err = R.mugen_load(Defines.stageId,
                Defines.stageTesting1to1 and true or false)
            print("[ReEngine] mugen stage load: "
                .. tostring(Defines.stageName or Defines.stageId)
                .. " -> " .. tostring(state)
                .. (err and (" (" .. tostring(err) .. ")") or ""))
        end
        local state, _name, _music, err = R.mugen_status()
        if state == "ready" then
            ready = true
            print("[ReEngine] mugen stage siap: "
                .. tostring(Defines.stageName or _name))
            return
        end
        if state == "error" then
            print("[ReEngine] WARNING mugen stage gagal dimuat ("
                .. tostring(err) .. ") - battle map biasa")
            MugenStage.clearChoice()
            ready = false
            return
        end

        polls = polls + 1
        step.name = "mugen stage (" .. polls .. ")"
        table.insert(loadLayer._steps, loadLayer._stepAt + 2, step)
    end
    return step
end

function MugenStage.beginBattle()
    if not MugenStage.active() then return end
    local R = rust()
    if R and R.mugen_set_battle then R.mugen_set_battle(true) end
end

function MugenStage.endBattle()
    local R = rust()
    if R and R.mugen_set_battle then R.mugen_set_battle(false) end
end

function MugenStage.attach(game, bg)
    if not MugenStage.active() then return end
    local nodes = {}
    local function hang(layer, parent, z)
        local n = ax.Node:create()
        n._mugenLayer = layer
        n._mugenCamOff, n._mugenCamMax = 0, 0
        parent:addChild(n, z)
        nodes[#nodes + 1] = n
        return n
    end
    if MugenStage.floorActive() then
        hang(3, bg.node, 0)
        hang(2, game.node, -4500)
        hang(1, game.node, 900)
    else
        hang(0, bg.node, 0)
        hang(1, game.node, 900)
    end
    game._mugenNodes = nodes
    MugenStage.updateCamera(game)
    print("[ReEngine] mugen stage terpasang di battle Lua: "
        .. tostring(Defines.stageName)
        .. (MugenStage.floorActive()
            and " (statis di bawah lantai TMX, anim di atasnya"
                .. " di bawah unit)" or ""))
end

-- One true camera: the stage is rendered 1:1 and only the camera moves.
function MugenStage.updateCamera(game)
    local nodes = game and game._mugenNodes
    if not nodes then return end
    local mapW = game.mapWidthPx or 3072
    local scale = game.node:getScaleX() or 1
    if scale <= 0 then scale = 1 end
    local fx = (W / 2 - game.node:getPositionX()) / scale
    local camOff = fx - mapW / 2
    local camMax = math.max(0, mapW / 2 - W / 2)
    for _, n in ipairs(nodes) do
        n._mugenCamOff, n._mugenCamMax = camOff, camMax

        n._mugenZoom = game.testingMugen and scale or 1
        n._mugenGroundY = game._mugenPivotY
            or game.testingGroundY or 40
    end
end

function MugenStage.tick(game, dt)
    if not game._mugenNodes then return end
    MugenStage.updateCamera(game)
    local R = rust()
    if R and R.mugen_tick then R.mugen_tick(dt or 0) end
end

return MugenStage
