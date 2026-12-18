-- Clean screenshot support: capture with the HUD hidden.
local ScreenshotHUD = {}

local function liveBattle()
    local GameLayer = package.loaded["game.GameLayer"]
    local game = GameLayer and GameLayer.lastInstance
    if not game or not game._scene then return nil end
    local ok, running = pcall(function()
        return ax.Director:getInstance():getRunningScene()
    end)
    if not ok or running ~= game._scene then return nil end
    return game
end

local function hide(game, node)
    if not node then return end
    local saved = game._shotSaved
    if saved[node] == nil then
        saved[node] = node:isVisible() and true or false
    elseif node:isVisible() then

        saved[node] = true
    end
    if node:isVisible() then node:setVisible(false) end
end

function ScreenshotHUD.sweep(game)
    if not game or not game._shotSaved then return end
    if game.hud then
        hide(game, game.hud.node)
        hide(game, game.hud.ougisLayer)
    end
    hide(game, game._ougisBlend)
    hide(game, game._entryClouds and game._entryClouds.node)
    for _, u in ipairs(game._allUnits or {}) do

        if u._hpBar then hide(game, u._hpBar.node) end
        for _, label in ipairs(u._damageArray or {}) do
            hide(game, label)
        end
    end
    for _, node in ipairs(game._coinPopups or {}) do
        hide(game, node)
    end
end

function ScreenshotHUD.set(hidden)
    local game = liveBattle()
    if not game then return false end
    if hidden then
        if not game._shotSaved then game._shotSaved = {} end
        ScreenshotHUD.sweep(game)
        return true
    end
    local saved = game._shotSaved
    game._shotSaved = nil
    if saved then
        for node, visible in pairs(saved) do

            pcall(function() node:setVisible(visible) end)
        end
    end
    return true
end

ReEngineScreenshotHUD = function(hidden)
    local ok, result = pcall(ScreenshotHUD.set, hidden and true or false)
    if not ok then
        print("[ReEngine] WARNING screenshot HUD: " .. tostring(result))

        if hidden then pcall(ScreenshotHUD.set, false) end
        return false
    end
    return result and true or false
end

return ScreenshotHUD
