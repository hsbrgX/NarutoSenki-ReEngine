-- Credits screen; text comes from asset/UI/MainMenu/credits.txt.
local KTools = require "game.KTools"
local Audio = require "game.Audio"
local Util = require "game.util"
local Defines = require "game.Defines"
local TitleText = require "game.TitleText"
local Paths = require "game.Paths"
local Transitions = require "game.Transitions"

local W, H = Defines.W, Defines.H

local DEFAULT_TEXT = table.concat({
    "NarutoSenki was made with the resources for non-commercial use.",
    "The copyright of the images, audio and other materials in this",
    "game belongs to NAMCO BANDAI and the respective creators.",
    "If you are having any problems or suggestions, please contact us.",
    "",
    "Special thanks to Neimad, Zoso, benhazard and the others.",
    "",
    "ALL RIGHTS RESERVED NAMCO BANDAI",
    "HTTP://WWW.ZAKUME.NET/",
    "Dev by BlackIsle",
}, "\n")

local CreditsLayer = {}

CreditsLayer.LEFT_X = 48

local CREDITS_FONT_SIZE = 13
local function creditsLabel(line)
    local font = Paths.get("Font", "Roboto-Regular.ttf")
    local label = nil
    if Util.fileExists(font) then
        pcall(function()
            label = ax.Label:createWithTTF(line, font, CREDITS_FONT_SIZE)
        end)
        if not label then
            pcall(function()
                label = ax.Label:createWithTTF(line, Util.path(font),
                    CREDITS_FONT_SIZE)
            end)
        end
    end
    if not label then return Util.label(line, CREDITS_FONT_SIZE) end
    if label.getTTFConfig and label.setTTFConfig then
        pcall(function()
            local cfg = label:getTTFConfig()
            if type(cfg) ~= "table" then return end
            cfg.distanceFieldEnabled = true
            cfg.outlineSize = 0
            label:setTTFConfig(cfg)
        end)
    end
    label:setTextColor(ax.c4b(255, 255, 255, 255))
    label._creditsFont = font
    return label
end

function CreditsLayer.createScene()
    local node = ax.Node:create()

    local ok, err = pcall(Util.loadRecordFrames)
    if not ok then
        print("[ReEngine] WARNING loadRecordFrames raised: " .. tostring(err))
    end
    local bg = Util.imageSprite("blue_bg.png") or Util.sprite("blue_bg.png")
    if bg then
        bg:setAnchorPoint(ax.p(0, 0))
        bg:setPosition(0, 0)
        node:addChild(bg, -5)
    end
    local cloudLeft = Util.sprite("cloud.png")
    if cloudLeft then
        cloudLeft:setFlippedX(true)
        cloudLeft:setFlippedY(true)
        cloudLeft:setAnchorPoint(ax.p(0, 0))
        cloudLeft:setPosition(0, 15)
        node:addChild(cloudLeft, 1)
        local mv = ax.MoveBy:create(1, ax.p(-15, 0))
        cloudLeft:runAction(ax.RepeatForever:create(ax.Sequence:create({ mv, mv:reverse() })))
    end
    local cloudRight = Util.sprite("cloud.png")
    if cloudRight then
        local s = cloudRight:getContentSize()
        cloudRight:setAnchorPoint(ax.p(0, 0))
        cloudRight:setPosition(W - s.width, H - (s.height + 15))
        node:addChild(cloudRight, 1)
        local mv = ax.MoveBy:create(1, ax.p(15, 0))
        cloudRight:runAction(ax.RepeatForever:create(ax.Sequence:create({ mv, mv:reverse() })))
    end
    local bar2 = Util.imageSprite("menu_bar2.png") or Util.sprite("menu_bar2.png")
    if bar2 then
        bar2:setAnchorPoint(ax.p(0, 0))
        bar2:setPosition(0, 0)
        Util.coverWidth(bar2, W)
        node:addChild(bar2, 2)
    end
    local bar3 = Util.imageSprite("menu_bar3.png") or Util.sprite("menu_bar3.png")
    if bar3 then
        local s = bar3:getContentSize()
        bar3:setAnchorPoint(ax.p(0, 0))
        bar3:setPosition(0, H - s.height)
        Util.coverWidth(bar3, W)
        node:addChild(bar3, 2)
    end
    local title = TitleText.label("staff") or Util.sprite("staff_title.png")
    if title then
        local s = title:getContentSize()
        title:setAnchorPoint(ax.p(0, 0))
        title:setPosition(TitleText.titleX(), H - s.height - 2)
        node:addChild(title, 3)
    end
    CreditsLayer._bars = { top = { bar3, title }, bottom = bar2 }

    local body = ax.Node:create()
    node:addChild(body, 3)
    local lines = {}
    local text = Util.readText("asset/UI/MainMenu/credits.txt") or DEFAULT_TEXT
    local y = H / 2 + 78
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        if line ~= "" then
            local label = creditsLabel(line)
            if label then
                label:setAnchorPoint(ax.p(0, 0.5))
                label:setPosition(CreditsLayer.LEFT_X, y)
                body:addChild(label, 3)
                lines[#lines + 1] = label
            end
            y = y - 17
        else
            y = y - 10
        end
    end
    CreditsLayer._lines = lines

    local ret = Util.sprite("return_btn.png")
    if ret then
        ret:setAnchorPoint(ax.p(0.5, 0.5))
        ret:setPosition(W - 35, 140)
        node:addChild(ret, 5)
        Util.touchable(ret, function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")
            local StartMenu = require "game.StartMenu"

            Transitions.slideBarsOut(
                CreditsLayer._bars)
            Transitions.replace(StartMenu.createScene())
        end)
    end
    if KTools.isBGM() then
        Audio.playMusic("asset/Audio/Music/credits_music.mp3", true)
    end

    Transitions.slideBarsIn(CreditsLayer._bars,
        { delay = Transitions.DUR.scene / 2 })
    for i, label in ipairs(lines) do
        Transitions.fadeIn(label, Transitions.DUR.content,
            { delay = Transitions.DUR.scene / 2 + 0.10
                + math.min(i - 1, 14) * 0.045, dy = 6 })
    end
    local scene = ax.Scene:create()
    scene:addChild(node)
    return scene
end

return CreditsLayer
