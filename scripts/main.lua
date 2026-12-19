-- Entry point of the Lua game layer; crash logging loads first, then the boot scene.
require "system.crashlog"
require "system.axhelpers"

local function main()
    if re_marker then re_marker("Lua main: boot") end
    print("Naruto Senki ReEngine - Lua layer starting")

    print("[ReEngine] scripts build 115")

    local migOk, migErr = pcall(function()
        require("game.AssetMigrate").run()
    end)
    if not migOk then
        print("[ReEngine] WARNING migrasi asset: " .. tostring(migErr))
    end
    if re_marker then re_marker("Lua boot stage: installing the Paths bridge") end
    local pathsOk, pathsErr = pcall(function()
        require("game.Paths").install()
    end)
    if not pathsOk then
        print("[ReEngine] WARNING paths: install raised: " .. tostring(pathsErr))
    end

    local namesOk, namesErr = pcall(function()
        require("game.ReportText").load()
    end)
    if not namesOk then
        print("[ReEngine] WARNING report names: load raised: " .. tostring(namesErr))
    end

    local titleOk, titleErr = pcall(function()
        require("game.TitleText").load()
    end)
    if not titleOk then
        print("[ReEngine] WARNING title text: load raised: " .. tostring(titleErr))
    end

    local selectOk, selectErr = pcall(function()
        require("game.SelectText").load()
    end)
    if not selectOk then
        print("[ReEngine] WARNING select text: load raised: " .. tostring(selectErr))
    end

    pcall(function() require "game.ScreenshotHUD" end)
    if re_marker then re_marker("Lua boot stage: requiring game.GameScene") end
    local GameScene = require "game.GameScene"
    if re_marker then re_marker("Lua boot stage: creating boot scene") end
    local scene = GameScene.createScene()
    if re_marker then re_marker("Lua boot stage: installing boot scene") end
    local director = ax.Director:getInstance()
    if director:getRunningScene() then
        director:replaceScene(scene)
    else
        director:runWithScene(scene)
    end
    if re_marker then re_marker("Lua boot stage: boot scene installed, main.lua done") end
end

local bootOk = CrashLog.run(main)
if not bootOk and re_boot_failed then

    re_boot_failed(CrashLog.lastError or "Unknown error during game startup")
end
