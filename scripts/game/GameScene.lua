-- Boot scene: save defaults, developer cards, logo and preload.
local Defines = require "game.Defines"
local KTools = require "game.KTools"
local Util = require "game.util"
local Paths = require "game.Paths"
local Transitions = require "game.Transitions"
local Preload = require "game.Preload"
local MenuText = require "game.MenuText"

local W, H = Defines.W, Defines.H

local function spr(name)
    return Util.sprite(name) or Util.imageSprite(name)
end

local GameScene = {}

GameScene.CARDS = {
    solo = { fadeIn = 0.9, hold = 0.35, fadeOut = 0.6 },
    pair = { fadeIn = 0.6, hold = 0.40, fadeOut = 0.45 },
    boxW = 296, boxH = 101,

    animFrames = 24,
    animWrite = 0.85,
    animHold = { pair = 0.15, solo = 0.35 },
}

function GameScene.createScene()
    local scene = ax.Scene:create()
    local layer = ax.Node:create()
    scene:addChild(layer)

    KTools.initSaveDefaults()

    if __rust and __rust.set_at_main_menu then
        __rust.set_at_main_menu(false)
    end

    -- Preload starts with the developer cards, not after the
    -- logo: the boot set (standing sheets, folder frames,
    -- audio) is worked off at idle budget behind the cards,
    -- then at logo budget with progress shown bottom-right.
    -- The generic battle set queues behind it for menu idle.
    Preload.start()
    Preload.setMode("idle")
    -- Menu-critical steps run behind the developer cards;
    -- battle-standing steps wait for the logo, where their
    -- progress is the loading text the player sees.
    local logoSteps = {}
    for _, step in ipairs(Util.bootPreloadSteps()) do
        step.prio = 3
        step.tag = "boot"
        if step.phase == "logo" then
            logoSteps[#logoSteps + 1] = step
        else
            Preload.enqueue(step)
        end
    end
    Preload.enqueueGeneric()

    pcall(function()
        if not (__rust and __rust.prefetch_textures) then return end
        local MenuText = require "game.MenuText"
        local tc = ax.Director:getInstance():getTextureCache()
        local ids, seen = {}, {}
        for _, id in ipairs(MenuText.ITEMS) do
            local spec = MenuText.bg(id)
            if type(spec) == "string" and spec:sub(-4) == ".png"
                and not seen[spec] then
                seen[spec] = true
                local tex = tc:addImage(spec)
                if tex and tex.id then ids[#ids + 1] = tex.id end
            end
        end
        if #ids > 0 then
            local n = __rust.prefetch_textures(ids)
            GameScene.lastPrefetchCount = n
            print(string.format(
                "[ReEngine] boot preload: %d background main menu"
                .. " diantre decode latar prioritas", n or 0))
        end
    end)

    local started = false
    local logoNode = nil
    local spinnerNode = nil
    local loadingLabel = nil
    local loadingPill = nil
    local logoShown = false
    local bootDone = false
    local function toMenu()
        KTools.initDB()
        local StartMenu = require "game.StartMenu"

        local scene = StartMenu.createScene({ entranceDelay = 0.12 })

        pcall(function()
            local mig = require("game.AssetMigrate").report
            local shown = Util.path("save/asset_migration_shown.txt")
            local f = io.open(shown, "rb")
            if f then f:close() end
            if mig and not f and (#mig.actions > 0 or #mig.warnings > 0) then
                local msg = string.format(
                    "Asset lama dimigrasi otomatis: %d tindakan, %d peringatan. Detail: save/asset_migration_report.txt",
                    #mig.actions, #mig.warnings)
                local lab = Util.label(msg, 11, ax.c4b(255, 220, 120, 255))
                if lab then
                    lab:setPosition(W / 2, 14)
                    scene:addChild(lab, 999)
                end
                local w = io.open(shown, "wb")
                if w then w:write(msg .. "\n"); w:close() end
            end
        end)
        ax.Director:getInstance():replaceScene(scene)
        Transitions.reveal(scene, 0.68)
    end
    local function onFinish()
        if started then return end
        started = true
        Preload.setMode("idle")
        print("[ReEngine] boot preload: folder frames + standing sheets registered at the logo phase")

        for _, node in ipairs({ spinnerNode, loadingLabel,
            loadingPill }) do
            if node then
                local n = node
                n:runAction(ax.Sequence:create({
                    ax.FadeOut:create(0.22),
                    ax.CallFunc:create(function()
                        n:removeFromParent()
                    end),
                }))
            end
        end
        spinnerNode, loadingLabel, loadingPill = nil, nil, nil
        if not logoNode then
            toMenu()
            return
        end

        local from = logoNode:getScaleX()
        local alpha = logoNode:getOpacity()
        Transitions.tween(logoNode, 0.52, function(e)
            logoNode:setScale(from * (1 + 0.05 * e))
            logoNode:setOpacity(math.floor(alpha * (1 - e) + 0.5))
        end, { ease = Transitions.easeInOut, onDone = toMenu })
    end
    local function tryFinish()
        if logoShown and bootDone then onFinish() end
    end

    -- Bottom-right loading indicator on the logo screen:
    -- spinning ring with the asset category being preloaded
    -- and overall percent, right-aligned beside it.
    local function loadingText()
        local done, total, cat = Preload.progress("boot")
        local pct = total > 0
            and math.floor(100 * done / total + 0.5) or 100
        if pct > 100 then pct = 100 end
        return string.format("%s %d%%",
            cat or "Loading UI asset", pct)
    end

    local function onLogo()
        local logo = spr("logo.png")
        if not logo then
            for _, step in ipairs(logoSteps) do
                Preload.enqueue(step)
            end
            logoShown = true
            Preload.whenDone("boot", function()
                bootDone = true
                tryFinish()
            end)
            return
        end
        local s = logo:getContentSize()
        logo:setPosition(W / 2, H - s.height / 2)
        layer:addChild(logo)
        logoNode = logo

        logo:setOpacity(0)
        Preload.setMode("logo")
        for _, step in ipairs(logoSteps) do
            Preload.enqueue(step)
        end

        do
            local cy = 28
            local cx = W - 28
            local pill = ax.DrawNode:create()
            pill:drawSolidRect(ax.p(W - 262, cy - 17),
                ax.p(W - 6, cy + 17),
                ax.c4f(0.05, 0.05, 0.09, 0.62))
            pill:setOpacity(0)
            layer:addChild(pill, 3)
            loadingPill = pill
            local sp = nil
            local okSp, node = pcall(Util.imageSprite,
                "asset/UI/Panel/spinner.png")
            if okSp and node then
                local sz = node:getContentSize()
                if sz.width > 0 then node:setScale(30 / sz.width) end
                sp = node
            else
                local ring = ax.DrawNode:create()
                for i = 0, 7 do
                    local a = i / 8 * 2 * math.pi
                    ring:drawDot(ax.p(math.cos(a) * 12,
                        math.sin(a) * 12), 2.2,
                        ax.c4f(0.91, 0.75, 0.38, 0.15 + 0.85 * i / 7))
                end
                sp = ring
            end
            sp:setPosition(cx, cy)
            sp:setOpacity(0)
            layer:addChild(sp, 4)
            spinnerNode = sp
            GameScene.lastSpinner = sp
            sp:runAction(ax.RepeatForever:create(
                ax.RotateBy:create(0.9, 360)))
            local text = loadingText()
            GameScene.lastLoadingText = text
            local lab = MenuText.ttfLabel(text, 12,
                MenuText.resolveTipFont())
            if lab then
                lab:setAnchorPoint(ax.p(1, 0.5))
                lab:setPosition(cx - 24, cy)
                lab:setTextColor(ax.c4b(240, 240, 240, 255))
                lab:setOpacity(0)
                layer:addChild(lab, 4)
                loadingLabel = lab
                GameScene.lastLoadingLabel = lab
            end
            for _, n in ipairs({ pill, sp, lab }) do
                if n then
                    n:runAction(ax.Sequence:create({
                        ax.DelayTime:create(0.45),
                        ax.FadeIn:create(0.45),
                    }))
                end
            end
            layer:scheduleUpdateWithPriorityLua(function()
                if started then return end
                local done, total = Preload.progress("boot")
                if total > 0 and done >= total then
                    bootDone = true
                    tryFinish()
                end
                local textNow = loadingText()
                if textNow ~= GameScene.lastLoadingText then
                    GameScene.lastLoadingText = textNow
                    if loadingLabel and loadingLabel.setString then
                        loadingLabel:setString(textNow)
                    end
                end
            end, 0)
        end
        logo:runAction(ax.Sequence:create({

            ax.FadeIn:create(0.9),
            ax.CallFunc:create(function()
                logoShown = true
                tryFinish()
            end),
        }))
    end

    local function cardSprite(name)
        local ok, node = pcall(Util.imageSprite, name)
        if not ok or not node then return nil end
        local okSize, s = pcall(function() return node:getContentSize() end)
        if not okSize or not s or not (s.width > 0) or not (s.height > 0) then
            return nil
        end
        return node, s.width, s.height
    end
    local cards = {}
    local zakume, zakW, zakH = cardSprite("zakume.png")
    if zakume then

        cards[#cards + 1] = { name = "zakume", node = zakume }
    end

    local C = GameScene.CARDS
    local animFrames, animW, animH = nil, nil, nil
    do
        local frames = {}
        for i = 1, C.animFrames do
            local node, fw, fh = cardSprite(Paths.get("Logo",
                string.format("xianzun_anim/frame_%02d.png", i)))
            if not node then frames = nil break end
            frames[i] = node
            animW, animH = fw, fh
        end
        animFrames = frames
    end
    local xianzun, xw, xh = cardSprite("xianzun.png")
    if animFrames then

        local boxW = math.min(zakW or C.boxW, W - 24)
        local boxH = math.min(zakH or C.boxH, H - 24)
        local scale = math.min(boxW / animW, boxH / animH)
        local node = ax.Node:create()
        if node.setCascadeOpacityEnabled then
            node:setCascadeOpacityEnabled(true)
        end
        node:setScale(scale)
        for i, fr in ipairs(animFrames) do
            fr:setPosition(0, 0)
            fr:setVisible(i == 1)
            node:addChild(fr)
        end
        cards[#cards + 1] = { name = "xianzun", node = node,
            frames = animFrames }
        print(string.format(
            "[ReEngine] boot: %s -> xianzun brush animation"
            .. " (%d frames, %.0fx%.0f shown %.0fx%.0f) -> logo",
            zakume and "zakume" or "(no zakume)", #animFrames,
            animW, animH, animW * scale, animH * scale))
    elseif xianzun then

        local boxW = math.min(zakW or C.boxW, W - 24)
        local boxH = math.min(zakH or C.boxH, H - 24)
        local scale = math.min(boxW / xw, boxH / xh)
        xianzun:setScale(scale)
        cards[#cards + 1] = { name = "xianzun", node = xianzun }
        print(string.format(
            "[ReEngine] boot: %s -> xianzun (%.0fx%.0f shown %.0fx%.0f) -> logo",
            zakume and "zakume" or "(no zakume)",
            xw, xh, xw * scale, xh * scale))
    else
        print("[ReEngine] boot: asset/UI/Logo/xianzun.png not found,"
            .. " developer card skipped")
    end

    local timing = #cards > 1 and GameScene.CARDS.pair
        or GameScene.CARDS.solo
    local function showCard(i)
        local card = cards[i]
        if not card then
            onLogo()
            return
        end
        card.node:setPosition(W / 2, H / 2)
        layer:addChild(card.node)
        if card.frames then

            local frames = card.frames
            local shown = 1
            card.node:setOpacity(255)
            Transitions.tween(card.node, C.animWrite, function(_, p)
                local idx = math.min(#frames,
                    math.floor(p * #frames) + 1)
                if idx ~= shown then
                    frames[shown]:setVisible(false)
                    frames[idx]:setVisible(true)
                    shown = idx
                end
            end, { ease = function(p) return p end, onDone = function()
                frames[shown]:setVisible(false)
                frames[#frames]:setVisible(true)
                card.node:runAction(ax.Sequence:create({
                    ax.DelayTime:create(#cards > 1
                        and C.animHold.pair or C.animHold.solo),
                    ax.FadeOut:create(timing.fadeOut),
                    ax.CallFunc:create(function()
                        card.node:removeFromParent()
                        showCard(i + 1)
                    end),
                }))
            end })
            return
        end
        card.node:setOpacity(0)

        card.node:runAction(ax.Sequence:create({
            ax.FadeIn:create(timing.fadeIn),
            ax.DelayTime:create(timing.hold),
            ax.FadeOut:create(timing.fadeOut),
            ax.CallFunc:create(function()
                card.node:removeFromParent()
                showCard(i + 1)
            end),
        }))
    end
    showCard(1)
    return scene
end

return GameScene
