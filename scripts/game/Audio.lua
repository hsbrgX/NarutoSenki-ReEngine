-- SimpleAudioEngine-shaped facade over the runtime audio engine.
local KTools = require "game.KTools"

local Paths = require "game.Paths"
local Platform = require "game.Platform"

local Audio = {}

local bgmId = nil
local bgmPath = nil
local effectsVolume = 1.0

local effectIds = {}

local function resolvePath(rel)
    if not rel then return nil end
    local fu = ax.FileUtils:getInstance()
    local function exists(p)
        local ok, res = pcall(function() return fu:isFileExist(p) end)
        return ok and res and true or false
    end
    if exists(rel) then return rel end
    local abs = Platform.isAbsolutePath(rel)
        and rel or (re_assets_root() .. "/" .. rel)
    if abs ~= rel and exists(abs) then return abs end
    return nil
end

function Audio.playEffect(rel)
    rel = resolvePath(Paths.normalize(rel))
    if not rel then return -1 end
    local id = ax.AudioEngine:play2d(rel, false, effectsVolume)
    if id and id >= 0 then
        effectIds[#effectIds + 1] = id
        if #effectIds > 128 then

            local keep = {}
            for i = #effectIds - 63, #effectIds do keep[#keep + 1] = effectIds[i] end
            effectIds = keep
        end
    end
    return id
end

function Audio.playMusic(rel, loop, volume)
    rel = resolvePath(Paths.normalize(rel))
    if not rel then return end
    Audio.stopMusic()
    bgmPath = rel
    bgmId = ax.AudioEngine:play2d(rel, loop ~= false, volume or 0.7)
end

function Audio.stopMusic()
    if bgmId then
        ax.AudioEngine:stop(bgmId)
        bgmId = nil
        bgmPath = nil
    end
end

function Audio.pauseMusic()
    if bgmId then ax.AudioEngine:pause(bgmId) end
end

function Audio.resumeMusic()
    if bgmId then ax.AudioEngine:resume(bgmId) end
end

local AUDIO_STATE_PLAYING = 1

function Audio.isMusicPlaying()
    if not bgmId then return false end
    local ok, state = pcall(function() return ax.AudioEngine:getState(bgmId) end)
    return ok and state == AUDIO_STATE_PLAYING
end

function Audio.stopAllEffects()

    if ax.AudioEngine.stopAllEffects then
        ax.AudioEngine:stopAllEffects()
    else
        for _, id in ipairs(effectIds) do
            ax.AudioEngine:stop(id)
        end
    end
    effectIds = {}
end

function Audio.stopAll()
    ax.AudioEngine:stopAll()
    bgmId, bgmPath = nil, nil
    effectIds = {}
end

function Audio.setEffectsVolume(v)
    effectsVolume = v or 1.0
end

Audio.isVoice = KTools.isVoice

return Audio
