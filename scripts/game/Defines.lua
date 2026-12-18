-- Global game state and constants, under their original names.
local Defines = {}

local function runtimeWinSize()
    local ok, w, h = pcall(function()
        local ws = ax.Director:getInstance():getWinSize()
        return ws.width, ws.height
    end)
    if ok and w and h and w > 0 and h > 0 then return w, h end
    return 480, 320
end
Defines.W, Defines.H = runtimeWinSize()

Defines.BgTag = 1
Defines.GlTag = 2
Defines.HudTag = 3

Defines.currentMapTag = -5000
Defines.currentShadowTag = -4000
Defines.currentCutTag = 1000
Defines.currentcharacterTag = 2
Defines.currentBulletTag = 3
Defines.currentDamageTag = 100
Defines.currentNumberTag = 200
Defines.currentSkillTag = 300
Defines.currentFontTag = 400

Defines.SELECT_SOUND = "asset/Audio/Menu/select.mp3"
Defines.TRAINING_SOUND = "asset/Audio/Menu/training.ogg"
Defines.NETWORK_SOUND = "asset/Audio/Menu/arcade.ogg"
Defines.CREDITS_SOUND = "asset/Audio/Menu/credits.ogg"
Defines.EXIT_SOUND = "asset/Audio/Menu/exit.ogg"

local Paths = require "game.Paths"
Defines.S_MAP = { [0] = Paths.get("Maps", "1.tmx"), Paths.get("Maps", "2.tmx"),
    Paths.get("Maps", "3.tmx"), Paths.get("Maps", "4.tmx"), Paths.get("Maps", "5.tmx") }

Defines.abType = {
    NAttack = 0, Item1 = 1, GearItem = 2, GearBtn = 3,
    SKILL1 = 4, SKILL2 = 5, SKILL3 = 6, OUGIS1 = 7, OUGIS2 = 8,
}

Defines.gearType = {
    gear00 = 0, gear01 = 1, gear02 = 2, gear03 = 3, gear04 = 4,
    gear05 = 5, gear06 = 6, gear07 = 7, gear08 = 8, None = 9,
}

Defines.actionState = {
    DEAD = 0, IDLE = 1, WALK = 2, ATTACK = 3, SATTACK = 4, OATTACK = 5,
    O2ATTACK = 6, HURT = 7, ABHURT = 8, KOCKDOWN = 9, FLOAT = 10,
    JUMP = 11, AIRHURT = 12,
}

Defines.Cheats = 0
Defines.CError = 0

Defines.MemberID = 0
Defines.GroupID = 0
Defines.CValue = "999999"
Defines.PWord = ""
Defines.isPlayed = true

Defines.adResult = 1
Defines.isFirst = false

Defines.mapIndex = 0

Defines.stageId = nil
Defines.stageName = nil

Defines.stageFloorStem = nil

Defines.stageTesting1to1 = false

Defines.KNOCKBACK_SCALE = 0.5

local function clampSize(n, fallback)
    n = math.floor(tonumber(n) or fallback or 3)
    if n < 1 then return 1 end
    if n > 5 then return 5 end
    return n
end
Defines.clampTeamSize = clampSize

function Defines.teamSizes(mode)
    mode = mode or {}
    local base = clampSize(mode.teamSize, 3)
    return clampSize(mode.teamSizeL, base),
        clampSize(mode.teamSizeR, base)
end

function Defines.isTester(mode)
    return type(mode) == "table" and mode.kind == "testing"
end

Defines.TESTER_ONLY_MAP_STEMS = { ["6"] = true }

return Defines
