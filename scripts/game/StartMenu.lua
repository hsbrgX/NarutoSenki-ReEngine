-- Main menu and mode-select screens.
local Defines = require "game.Defines"
local KTools = require "game.KTools"
local Audio = require "game.Audio"
local Util = require "game.util"
local MenuText = require "game.MenuText"
local TitleText = require "game.TitleText"
local Transitions = require "game.Transitions"
local ModernUI = require "game.ModernUI"
local Update = require "game.Update"

local W, H = Defines.W, Defines.H

local ITEMS = MenuText.ITEMS

local ITEM_Y = { 223, 193, 163, 133, 103 }

local LABEL_MOVE_TAG = 5103
local BRUSH_MOVE_TAG = 5101
local BRUSH_WIPE_TAG = 5102

local function easedMoveTo(dur, pos)
    local inner = ax.MoveTo:create(dur, pos)
    if ax.EaseOut then
        return ax.EaseOut:create(inner, 2.0)
    end
    return inner
end

local SELECTED_COLOR = ax.c4b(255, 255, 255, 255)

local DIM_COLOR = ax.c4b(235, 235, 235, 255)
local TIP_COLOR = ax.c4b(240, 240, 240, 255)

local StartMenu = {}
StartMenu.__index = StartMenu

local function setAtMainMenu(on)
    if __rust and __rust.set_at_main_menu then
        __rust.set_at_main_menu(on)
    end
end
StartMenu.setAtMainMenu = setAtMainMenu

function StartMenu.createScene(opts)
    local self = setmetatable({}, StartMenu)
    StartMenu.lastInstance = self
    self.node = ax.Node:create()
    self._popup = nil

    self._selected = (opts and opts.openMode == "watch") and 2 or 1
    self:_init()
    if opts and opts.openMode == "watch" then
        self:_openWatchPopup()
    elseif opts and opts.openMode then
        self:_openModePopup()
    end

    self:_playEntrance((opts and opts.entranceDelay)
        or Transitions.DUR.scene / 2)

    local updOk, updErr = pcall(function() Update.attach(self) end)
    if not updOk then
        print("[ReEngine] WARNING update attach: " .. tostring(updErr))
    end

    _G.ReEngineMenuNav = function(action)
        if StartMenu.lastInstance == self then
            self:_nav(action)
        end
    end

    setAtMainMenu(true)
    _G.ReEngineBackPressed = function()
        if StartMenu.lastInstance ~= self then return false end
        return self:_backPressed()
    end
    local scene = ax.Scene:create()
    scene:addChild(self.node)
    return scene
end

function StartMenu:_playEntrance(delay)
    self._entrance = {}
    local function arrive(node, at, dur)
        if not node then return end
        self._entrance[#self._entrance + 1] =
            Transitions.fadeIn(node, dur or 0.30, { delay = at })
    end

    self._barStates = Transitions.slideBarsIn(self._bars,
        { delay = delay })
    for i, lab in pairs(self._itemLabels or {}) do
        arrive(lab, delay + 0.12 + (i - 1) * 0.085, 0.45)

        if lab and lab.runAction then
            local targetX = self._itemX
                + (i == self._selected and MenuText.selNudge() or 0)
            lab:stopActionByTag(LABEL_MOVE_TAG)
            lab:setPosition(targetX - 46, ITEM_Y[i])
            local slide = easedMoveTo(0.45, ax.p(targetX, ITEM_Y[i]))
            lab:runAction(ax.Sequence:create({
                ax.DelayTime:create(delay + 0.12 + (i - 1) * 0.085),
                slide,
            }))
        end
    end

    if self._titleSlash then
        self._titleSlash:setScaleX(0)
        self._titleSlash:runAction(ax.Sequence:create({
            ax.DelayTime:create(delay + 0.10),
            ax.ScaleTo:create(0.40, 1, 1),
        }))
    end
    arrive(self._brush, delay + 0.12, 0.45)
    arrive(self._loginBtn, delay + 0.48, 0.40)
end

function StartMenu:_init()
    Audio.setEffectsVolume(0.5)

    for _, entry in ipairs({
        { "loadMenuFrames", Util.loadMenuFrames },
        { "loadResultFrames", Util.loadResultFrames },
    }) do
        local ok, err = pcall(entry[2])
        if not ok then
            print("[ReEngine] WARNING " .. entry[1] .. " raised: " .. tostring(err))
        end
    end
    Util.loadSheet("NamePlate.plist")
    local node = self.node

    local bgDraw = ax.DrawNode:create()
    bgDraw:drawSolidRect(ax.p(0, 0), ax.p(W, H),
        ax.c4f(MenuText.RED[1], MenuText.RED[2], MenuText.RED[3], MenuText.RED[4]))
    node:addChild(bgDraw, -5)
    self._bgDraw = bgDraw
    self._bgImage = nil

    local scrim = ax.DrawNode:create()
    local scrimW = W * 0.46
    for i = 0, 63 do
        local a = 0.46 * (1 - i / 64) ^ 1.5
        scrim:drawSolidRect(ax.p(scrimW * i / 64, 0),
            ax.p(scrimW * (i + 1) / 64, H), ax.c4f(0, 0, 0, a))
    end
    for i = 0, 31 do
        local a = 0.40 * (1 - i / 32)
        scrim:drawSolidRect(ax.p(0, 34 * i / 32),
            ax.p(W, 34 * (i + 1) / 32), ax.c4f(0, 0, 0, a))
    end
    node:addChild(scrim, 1)
    self._scrim = scrim

    self._embers = {}
    for i = 1, 22 do
        local e = ax.DrawNode:create()
        local r = 0.55 + (i % 3) * 0.35
        e:drawSolidRect(ax.p(-r, -r), ax.p(r, r),
            ax.c4f(1, 0.55, 0.15, 0.55))
        local x0 = (i * 173) % math.floor(W)
        local y0 = (i * 97) % 140
        e:setPosition(x0, y0)
        node:addChild(e, 3)
        self._embers[i] = e
        local dur = 5 + (i % 5)
        local function rise()
            e:setPosition(x0, y0 - 20)
            e:setOpacity(0)
            e:runAction(ax.Sequence:create({
                ax.DelayTime:create((i % 7) * 0.7),
                ax.Spawn:create({
                    ax.MoveBy:create(dur, ax.p(18 - (i % 4) * 9, 150)),
                    ax.Sequence:create({
                        ax.FadeTo:create(dur * 0.25, 140),
                        ax.DelayTime:create(dur * 0.45),
                        ax.FadeOut:create(dur * 0.30),
                    }),
                }),
                ax.CallFunc:create(rise),
            }))
        end
        rise()
    end

    self._itemX = MenuText.itemX()
    self._barH = 19
    local bar2 = Util.imageSprite("menu_bar2.png") or Util.sprite("menu_bar2.png")
    if bar2 then
        bar2:setAnchorPoint(ax.p(0, 0))
        bar2:setPosition(0, 0)
        Util.coverWidth(bar2, W)
        node:addChild(bar2, 2)
        local bs = bar2:getContentSize()
        self._barH = bs.height * bar2:getScaleY()
    end
    local bar3 = Util.imageSprite("menu_bar3.png") or Util.sprite("menu_bar3.png")
    if bar3 then
        local s = bar3:getContentSize()
        bar3:setAnchorPoint(ax.p(0, 0))
        bar3:setPosition(0, H - s.height)
        Util.coverWidth(bar3, W)
        node:addChild(bar3, 2)
    end
    local title = TitleText.label("mainMenu") or Util.sprite("startmenu_title.png")
    if title then
        local s = title:getContentSize()
        title:setAnchorPoint(ax.p(0, 0))
        title:setPosition(TitleText.titleX(), H - s.height - 2)
        node:addChild(title, 3)
        self._titleNode = title

        local slash = ax.DrawNode:create()
        slash:drawSolidRect(ax.p(0, -2.5), ax.p(150, 2.5),
            ax.c4f(0.90, 0.02, 0.10, 1))
        slash:setAnchorPoint(ax.p(0, 0.5))
        slash:setPosition(TitleText.titleX() + 4, H - s.height - 10)
        slash:setRotation(-4)
        node:addChild(slash, 3)
        self._titleSlash = slash
    end

    self._brush = nil
    self._brushSprite = nil
    self._brushTimer = nil

    self._itemSize = MenuText.fontSize()
    self._itemLabels = {}
    for i in ipairs(ITEMS) do
        self:_buildItemLabel(i)
    end

    local tip = MenuText.ttfLabel(MenuText.tip(ITEMS[1]), MenuText.tipSize(),
        MenuText.resolveTipFont())
    if tip then
        tip:setAnchorPoint(ax.p(0, 0.5))
        tip:setPosition(self._itemX, self._barH / 2)
        tip:setTextColor(TIP_COLOR)
        node:addChild(tip, 5)
        self._tipLabel = tip
    end

    self._bars = { top = { bar3, self._titleNode },
        bottom = { bar2, self._tipLabel } }

    local ver = MenuText.ttfLabel("ReEngine", 9,
        MenuText.resolveTipFont())
    if ver then
        ver:setAnchorPoint(ax.p(1, 0.5))
        ver:setPosition(W - 14, self._barH / 2)
        ver:setTextColor(ax.c4b(220, 220, 220, 255))
        node:addChild(ver, 5)
        self._versionLabel = ver
    end

    local accent = ax.DrawNode:create()
    accent:drawSolidRect(ax.p(-3.5, -13), ax.p(3.5, 13),
        ax.c4f(0.90, 0.02, 0.10, 1))
    accent:setRotation(14)
    node:addChild(accent, 6)
    self._accent = accent

    if MemberID == 0 then
        local loginBtn = Util.sprite("login_btn.png")
        if loginBtn then
            loginBtn:setAnchorPoint(ax.p(1, 0.5))
            loginBtn:setPosition(W - 15, H - 50)
            node:addChild(loginBtn, 5)
            self._loginBtn = loginBtn
            Util.touchable(loginBtn, function()
                self:_tip("ServerMainten")
            end)
        end
    end

    if KTools.isBGM() then
        Audio.playMusic("asset/Audio/Music/menu_music.mp3", true)
    end

    self:_setLabelStandout(self._selected, true)
    self:_setBrush(ITEM_Y[self._selected], self._itemLabels[self._selected])
    self:_setBackground(ITEMS[self._selected])
end

function StartMenu:_buildItemLabel(i)
    local id = ITEMS[i]
    local selected = (i == self._selected)
    local lab = MenuText.ttfLabel(MenuText.label(id), self._itemSize)
    if not lab then
        self._itemLabels[i] = nil
        return
    end
    lab:setAnchorPoint(ax.p(0, 0.5))
    lab:setPosition(self._itemX, ITEM_Y[i])
    if selected then
        lab:setTextColor(SELECTED_COLOR)
        MenuText.setGlow(lab)
    else
        lab:setTextColor(DIM_COLOR)
    end
    self.node:addChild(lab, 5)
    self._itemLabels[i] = lab
    local idx = i
    Util.touchable(lab, function()
        self:_select(idx)
    end)
end

function StartMenu:_setLabelStandout(i, selected)
    local lab = self._itemLabels[i]
    if not lab then return end
    local parent = lab:getParent() or self.node
    local targetX = self._itemX + (selected and MenuText.selNudge() or 0)
    if selected then
        lab:setTextColor(SELECTED_COLOR)
        MenuText.setGlow(lab)
        if parent and parent.reorderChild then parent:reorderChild(lab, 6) end
    else
        lab:setTextColor(DIM_COLOR)
        if lab.disableEffect then pcall(function() lab:disableEffect() end) end
        if parent and parent.reorderChild then parent:reorderChild(lab, 5) end
    end
    local move = MenuText.hlMove()
    lab:stopActionByTag(LABEL_MOVE_TAG)
    if move and move > 0 then
        local a = easedMoveTo(move, ax.p(targetX, ITEM_Y[i]))

        if a.setTag then a:setTag(LABEL_MOVE_TAG) end
        lab:runAction(a)
    else
        lab:setPosition(targetX, ITEM_Y[i])
    end
end

function StartMenu:_applyHighlight(prevSel)

    if prevSel and prevSel ~= self._selected then
        self:_setLabelStandout(prevSel, false)
        self:_setLabelStandout(self._selected, true)
    end
    local id = ITEMS[self._selected]
    if self._tipLabel then
        self._tipLabel:setString(MenuText.tip(id))
    end
    self:_setBrush(ITEM_Y[self._selected], self._itemLabels[self._selected])
    self:_setBackground(id)
end

function StartMenu:_setBrush(y, label)
    local spec = MenuText.brush()
    local pt = self._brush
    local spr = self._brushSprite
    local isNew = false
    if not pt then
        isNew = true
        spr = Util.imageSprite(spec) or Util.sprite(spec)
        if not spr then
            self._brush, self._brushSprite, self._brushTimer = nil, nil, nil
            return
        end
        spr:setAnchorPoint(ax.p(0, 0.5))
        local ok, timer = pcall(function()
            local t = ax.ProgressTimer:create(spr)
            t:setType(ax.PROGRESS_TIMER_TYPE_BAR)
            t:setMidpoint(ax.p(0, 0))
            t:setBarChangeRate(ax.p(1, 0))
            t:setReverseDirection(false)
            return t
        end)
        if ok and timer then
            timer:setAnchorPoint(ax.p(0, 0.5))
            self.node:addChild(timer, 4)
            self._brush, self._brushSprite, self._brushTimer = timer, spr, timer
            pt = timer
        else
            print("[ReEngine] WARNING brush wipe unavailable,"
                .. " plain sprite (no ProgressTimer)")
            spr:setAnchorPoint(ax.p(0, 0.5))
            self.node:addChild(spr, 4)
            self._brush, self._brushSprite, self._brushTimer = spr, spr, nil
            pt = spr
        end
    end
    local padX = MenuText.brushPadX()
    local tw = 0
    if label and label.getContentSize then
        local ok, s = pcall(function() return label:getContentSize() end)
        if ok and s and s.width then tw = s.width end
    end
    local bw, bh = tw + 2 * padX, MenuText.brushH()
    local s = spr:getContentSize()
    if s.width > 0 and s.height > 0 then
        pt:setScaleX(bw / s.width)
        pt:setScaleY(bh / s.height)
    end
    local bc = MenuText.brushColor()
    spr:setColor(ax.c4b(bc[1], bc[2], bc[3], 255))
    spr:setOpacity(bc[4])

    local targetX = self._itemX + MenuText.selNudge() - padX

    if self._accent then
        local ax_ = targetX - 9
        if isNew then
            self._accent:setPosition(ax_, y)
        else
            self._accent:stopAllActions()
            self._accent:runAction(easedMoveTo(
                math.max(MenuText.hlMove(), 0.01), ax.p(ax_, y)))
        end
    end
    if isNew then
        local cx = targetX
        if label and label.getPositionX then
            local ok, lx = pcall(function() return label:getPositionX() end)
            if ok and lx then cx = lx - padX end
        end
        pt:setPosition(cx, y)
    end
    local move = MenuText.hlMove()
    pt:stopActionByTag(BRUSH_MOVE_TAG)
    if move and move > 0 then
        local a = easedMoveTo(move, ax.p(targetX, y))
        if a.setTag then a:setTag(BRUSH_MOVE_TAG) end
        pt:runAction(a)
    else
        pt:setPosition(targetX, y)
    end
    if self._brushTimer then
        local wipe = MenuText.brushWipe()
        pt:stopActionByTag(BRUSH_WIPE_TAG)
        pt:setPercentage(0)
        if wipe and wipe > 0 then
            local w = ax.ProgressTo:create(wipe, 100)
            if w.setTag then w:setTag(BRUSH_WIPE_TAG) end
            pt:runAction(w)
        else
            pt:setPercentage(100)
        end
    end
    pt:setVisible(true)
end

local BG_RENAMED = {
    ["asset/UI/Background/fb.png"] = "asset/UI/Background/freebattle.png",
    ["asset/UI/Background/freebattle.png"] = "asset/UI/Background/fb.png",
    ["asset/UI/Background/ms.png"] = "asset/UI/Background/watchmode.png",
    ["asset/UI/Background/watchmode.png"] = "asset/UI/Background/ms.png",
    ["asset/UI/Background/settings.png"] = "asset/UI/Background/fb.png",
    ["asset/UI/Background/cd.png"] = "asset/UI/Background/credits.png",
    ["asset/UI/Background/credits.png"] = "asset/UI/Background/cd.png",
    ["asset/UI/Background/ex.png"] = "asset/UI/Background/exit.png",
    ["asset/UI/Background/exit.png"] = "asset/UI/Background/ex.png",
}

function StartMenu:_setBackground(id)
    local spec = MenuText.bg(id)
    local color = MenuText.bgColor(spec)
    if not color then
        local spr = Util.imageSprite(spec) or Util.sprite(spec)
        if not spr and BG_RENAMED[spec] then
            spr = Util.imageSprite(BG_RENAMED[spec])
                or Util.sprite(BG_RENAMED[spec])
        end
        if spr then
            local old = self._bgImage
            local s = spr:getContentSize()
            if s.width > 0 and s.height > 0 then

                spr:setScale(math.max(W / s.width, H / s.height) * 1.05)
            end
            spr:setAnchorPoint(ax.p(0.5, 0.5))

            local idx = 1
            for i, it in ipairs(ITEMS) do if it == id then idx = i end end
            local mid = (#ITEMS + 1) / 2
            local tx = W / 2 + (idx - mid) * -4
            local ty = H / 2 + (idx - mid) * 3
            spr:setPosition(tx + 10, ty)
            spr:runAction(easedMoveTo(0.65, ax.p(tx, ty)))
            self.node:addChild(spr, -5)
            self._bgImage = spr
            self._bgDraw:setVisible(false)

            if old then
                Transitions.fadeIn(spr, 0.42, { onDone = function()
                    old:removeFromParent()
                end })
            end
            return
        end
        color = MenuText.bgColor(MenuText.placeholder(id))
    end
    if self._bgImage then
        self._bgImage:removeFromParent()
        self._bgImage = nil
    end
    self._bgDraw:setVisible(true)
    self._bgDraw:clear()
    self._bgDraw:drawSolidRect(ax.p(0, 0), ax.p(W, H),
        ax.c4f(color[1], color[2], color[3], color[4]))
end

function StartMenu:_select(i)
    if self._popup then return end
    if i == self._selected then
        self:_confirm()
    else
        local prev = self._selected
        self._selected = i
        self:_applyHighlight(prev)

    end
end

function StartMenu:_nav(action)
    if self._popup then
        if action == "close" and self._closePopup then
            self._closePopup()
        end
        return
    end
    if action == "up" or action == "down" then
        local d = action == "down" and 1 or -1
        local nxt = (self._selected - 1 + d) % #ITEMS + 1
        local prev = self._selected
        self._selected = nxt
        self:_applyHighlight(prev)
    elseif action == "activate" then
        self:_confirm()
    end
end

function StartMenu:_backPressed()
    if self._confirming or self._modeConfirming then return true end
    if self._popup and self._closePopup then
        Audio.playEffect("asset/Audio/Menu/cancel.ogg")
        self._closePopup()
        return true
    end
    return false
end

function StartMenu:_confirm()
    if self._popup or self._confirming then return end
    local id = ITEMS[self._selected]
    print("[ReEngine] menu tap: " .. id)
    Audio.playEffect("asset/Audio/Menu/confirm.ogg")
    if id == "freeBattle" or id == "watchMode" or id == "setting" then

        self._confirming = true
        local open
        if id == "freeBattle" then
            open = function() self:_openModePopup() end
        elseif id == "watchMode" then
            open = function() self:_openWatchPopup() end
        else

            open = function()
                if __rust and __rust.open_settings then
                    __rust.open_settings()
                else
                    self:_tip("SETTING")
                end
            end
        end
        if id == "setting" then
            local band = ax.DrawNode:create()
            band:drawSolidRect(ax.p(-14, -H * 0.75), ax.p(14, H * 0.75),
                ax.c4f(0.90, 0.02, 0.10, 0.92))
            band:setRotation(18)
            band:setPosition(-70, H / 2)
            self.node:addChild(band, 900)
            band:runAction(ax.Sequence:create({
                easedMoveTo(0.30, ax.p(W * 0.55, H / 2)),
                ax.CallFunc:create(function()
                    self._confirming = false
                    open()
                end),
                easedMoveTo(0.28, ax.p(W + 90, H / 2)),
                ax.CallFunc:create(function()
                    band:removeFromParent()
                end),
            }))
        else
            -- The sweeping band settles at the overlay divider and
            -- stays there as its border; the popup adopts this
            -- same node instead of drawing a second slash.
            self._slashState = Transitions.slashSettle(self.node, {
                x = W * 0.545, z = 900,
                onSettled = function(state)
                    self._confirming = false
                    self._pendingSlash = state
                    open()
                    if self._pendingSlash == state then
                        self._pendingSlash = nil
                        state.release()
                    end
                end,
            })
        end
    elseif id == "freeBattle" then
        self:_openModePopup()
    elseif id == "watchMode" then
        self:_openWatchPopup()
    elseif id == "credits" then
        setAtMainMenu(false)
        Audio.stopMusic()
        local CreditsLayer = require "game.CreditsLayer"
        local scene = CreditsLayer.createScene()
        Transitions.replace(scene)
    elseif id == "exit" then
        self:_openExitPopup()
    end
end

function StartMenu:_tip(text)
    local label = Util.bmLabel(text, "asset/Font/1.fnt", 0.5)
    if not label then return end
    label:setPosition(W / 2, H / 2)
    self.node:addChild(label, 5000)
    label:setOpacity(0)
    label:runAction(ax.Sequence:create({
        ax.FadeIn:create(0.15),
        ax.DelayTime:create(1.2),
        ax.FadeOut:create(0.30),
        ax.CallFunc:create(function() label:removeFromParent() end),
    }))
end

function StartMenu:_openExitPopup()
    local layer = ax.Node:create()
    self.node:addChild(layer, 600)
    self._popup = layer

    self._closePopup = function()
        Transitions.dismiss(layer)
        if self._popup == layer then self._popup = nil end
    end
    local dim = ax.LayerColor:create(ax.c4b(0, 0, 0, 170))
    dim:setContentSize(ax.size(W, H))
    layer:addChild(dim, 0)
    local title = Util.bmLabel("Exit Game", "asset/Font/1.fnt", 0.5)
    if title then
        title:setPosition(W / 2, H / 2 + 34)
        layer:addChild(title, 1)
    end
    local msg = Util.bmLabel("Do you really want to exit?", "asset/Font/1.fnt", 0.4)
    if msg then
        msg:setPosition(W / 2, H / 2 + 8)
        layer:addChild(msg, 1)
    end
    local yes = Util.bmLabel("YES", "asset/Font/1.fnt", 0.55)
    if yes then
        yes:setPosition(W / 2 - 52, H / 2 - 26)
        layer:addChild(yes, 1)
        Util.touchable(yes, function()
            Audio.playEffect("asset/Audio/Menu/confirm.ogg")
            ax.Director:getInstance():endToLua()
        end)
    end
    local no = Util.bmLabel("NO", "asset/Font/1.fnt", 0.55)
    if no then
        no:setPosition(W / 2 + 52, H / 2 - 26)
        layer:addChild(no, 1)
        Util.touchable(no, function()

            Audio.playEffect("asset/Audio/Menu/cancel.ogg")
            Transitions.dismiss(layer)
            self._popup = nil
        end)
    end
    Transitions.popupIn(layer)
end

function StartMenu:_openSelect(mode)

    print("[ReEngine] openSelect: kind=" .. tostring(mode and mode.kind)
        .. " teamSize=" .. tostring(mode and mode.teamSize))
    Audio.stopMusic()
    local ok, err = pcall(Util.loadSelectFrames)
    if not ok then
        print("[ReEngine] WARNING loadSelectFrames raised: " .. tostring(err))
    end
    ok, err = pcall(Util.loadUIFrames)
    if not ok then
        print("[ReEngine] WARNING loadUIFrames raised: " .. tostring(err))
    end
    local NetworkLayer = require "game.NetworkLayer"
    local scene
    local okScene = CrashLog.run(function()
        scene = NetworkLayer.createScene(mode)
    end)
    if not okScene or not scene then
        print("[ReEngine] WARNING openSelect: select scene creation"
            .. " failed - staying in the main menu")
        return
    end
    setAtMainMenu(false)
    Transitions.replace(scene)
    print("[ReEngine] select scene pushed")
end

StartMenu.MODE_LAYOUT = {
    titleY = H - 36,
    rowX = 28, rowW = 372, rowH = 40, pitch = 44,
    vsY = 224, testerY = 180, endlessY = 136, hardcoreY = 92,
    cancelY = 48,
    watchRowY = 224, watchEndlessY = 180,
    watchCancelY = 48,
    spinnerW = 48,
    dragStep = 32,
    gearX = 24,
    labelX = 48,
}

-- Team size steps clamp to 1..5 and never wrap.
function StartMenu.stepSize(n, delta)
    local v = Defines.clampTeamSize(n, 3) + (delta or 0)
    if v < 1 then return 1 end
    if v > 5 then return 5 end
    return v
end

local function modeLabel(text, kind)
    local label = TitleText.labelText(text, kind or "mode")
        or Util.label(text, 16, ax.c4b(255, 255, 255, 255))
    label._modeText = text
    return label
end

local function touchHolder(parent, cx, cy, w, h, text, kind, fn, z)
    local holder = ax.Node:create()
    holder:setAnchorPoint(ax.p(0.5, 0.5))
    holder:setPosition(cx, cy)
    holder:setContentSize(ax.size(w, h))
    parent:addChild(holder, z or 2)
    if text then
        local label = modeLabel(text, kind)
        label:setAnchorPoint(ax.p(0.5, 0.5))
        label:setPosition(w / 2, h / 2)
        holder:addChild(label, 1)
        holder._label = label
        holder._modeText = text
    end
    if fn then Util.touchable(holder, fn) end
    return holder
end

-- Pure mode-stage geometry; the preview and the harness read the same numbers.
function StartMenu.modeStageLayout(l, r, width)
    width = width or W
    l = Defines.clampTeamSize(l, 3)
    r = Defines.clampTeamSize(r, 3)
    local narrow = width < 600
    local cx = width * (narrow and 0.74 or 0.7925)
    local gap = narrow and 60 or 76
    return {
        l = l, r = r, cx = cx, cy = 158,
        leftX = cx - gap, vsX = cx, rightX = cx + gap,
        numberScale = narrow and 3.4 or 4.2,
        ribbonW = narrow and 218 or 262, ribbonH = 128,
        pipY = 106,
    }
end

local PERSONA_RED = { 0.91, 0.02, 0.10 }
local PERSONA_DARK = { 0.10, 0.10, 0.14 }

local function personaBackdrop(layer)
    local dim = ax.LayerColor:create(ax.c4b(8, 4, 8, 224))
    dim:setContentSize(ax.size(W, H))
    layer:addChild(dim, 0)
    Util.touchable(dim, function() end)
    layer._personaDots = Transitions.runningDots(layer,
        { slashX = W * 0.545, z = 1 })
    local slash = Transitions.slashBand(layer, W * 0.545, { z = 1 })
    layer._personaSlash = slash
    slash:setPosition(W * 0.545 - 70, H / 2)
    slash:runAction(easedMoveTo(0.38, ax.p(W * 0.545, H / 2)))
    return dim
end

-- Adopts the band that swept in from the previous screen as this
-- overlay's divider, replacing the backdrop's own slash.
local function adoptSlash(self, layer)
    local state = self._pendingSlash
    if not state then return end
    self._pendingSlash = nil
    if layer._personaSlash then
        layer._personaSlash:removeFromParent()
        layer._personaSlash = nil
    end
    state.band:removeFromParent()
    layer:addChild(state.band, 1)
    state.band:setPosition(W * 0.545, H / 2)
    state.band:setOpacity(255)
    layer._slashState = state
    layer._personaSlash = state.band
    self._slashState = state
end

-- Every bar shares the same dark ribbon, never a red fill.
-- Tap-confirm states: "off" plain dark, "selected" lighter fill
-- with white edges (the old primary look), "armed" the same
-- plus a thick red bottom edge -- one more tap on that bar
-- enters the mode.
local function paintRibbon(ribbon, state)
    local w, h = ribbon._w, ribbon._h
    ribbon:clear()
    local fill = state ~= "off" and { 0.17, 0.17, 0.22 }
        or PERSONA_DARK
    ribbon:drawSolidRect(ax.p(-w / 2, -h / 2), ax.p(w / 2, h / 2),
        ax.c4f(fill[1], fill[2], fill[3], 0.94))
    if state ~= "off" then
        ribbon:drawSolidRect(ax.p(-w / 2, h / 2 - 2.5),
            ax.p(w / 2, h / 2), ax.c4f(1, 1, 1, 0.92))
        if state == "armed" then
            ribbon:drawSolidRect(ax.p(-w / 2, -h / 2),
                ax.p(w / 2, -h / 2 + 4.5),
                ax.c4f(PERSONA_RED[1], PERSONA_RED[2],
                    PERSONA_RED[3], 1))
        else
            ribbon:drawSolidRect(ax.p(-w / 2, -h / 2),
                ax.p(w / 2, -h / 2 + 2.5),
                ax.c4f(1, 1, 1, 0.92))
        end
    end
    ribbon._state = state
end

local function rowRibbon(container, cx, cy, w, h, primary)
    local ribbon = ax.DrawNode:create()
    ribbon._w, ribbon._h = w, h
    paintRibbon(ribbon, primary and "selected" or "off")
    ribbon:setRotation(-2)
    ribbon:setPosition(cx, cy)
    container:addChild(ribbon, 0)
    local accent = ax.DrawNode:create()
    accent:drawSolidRect(ax.p(-3, -h / 2), ax.p(3, h / 2),
        ax.c4f(PERSONA_RED[1], PERSONA_RED[2], PERSONA_RED[3], 1))
    accent:setRotation(14)
    accent:setPosition(cx - w / 2 + 7, cy)
    container:addChild(accent, 0)
    ribbon._primary = primary and true or false
    return ribbon
end

-- Highlight one mode bar; arm=true also marks it confirm-ready.
-- Dragging a bar's numbers selects it without arming, so the
-- next tap still only arms and the tap after that enters.
local function selectModeRow(layer, row, arm)
    layer._modeSelectedRow = row
    layer._modeArmedRow = arm and row or nil
    for _, r in ipairs(layer._modeTapRows or {}) do
        r._selected = r == row
        r._armed = arm and r == row or false
        paintRibbon(r.panel, r._armed and "armed"
            or r._selected and "selected" or "off")
        if r.chevron then
            r.chevron:setScale(r._armed and 1.45
                or r._selected and 1.15 or 1)
        end
    end
end

local function registerModeRow(layer, row, primary)
    layer._modeTapRows = layer._modeTapRows or {}
    layer._modeTapRows[#layer._modeTapRows + 1] = row
    row._selected = primary and true or false
    row._armed = false
    if primary then layer._modeSelectedRow = row end
    return row
end

-- First tap on a bar selects/arms it and refreshes the stage;
-- a second tap on the same armed bar enters. Tapping another
-- bar just moves the highlight.
local function tapModeRow(self, layer, row, onStart, onSelect)
    if self._modeConfirming then return end
    if layer._modeArmedRow == row then
        onStart()
        return
    end
    selectModeRow(layer, row, true)
    Audio.playEffect(Defines.SELECT_SOUND)
    if onSelect then onSelect() end
end

local function rowContainer(layer, delay)
    local container = ax.Node:create()
    layer:addChild(container, 4)
    container:setPosition(-56, 0)
    container:runAction(ax.Sequence:create({
        ax.DelayTime:create(delay or 0),
        easedMoveTo(0.34, ax.p(0, 0)),
    }))
    Transitions.fadeIn(container, 0.34, { delay = delay or 0 })
    return container
end

function StartMenu:_buildModeStage(layer, l, r)
    if layer._stageNode then
        layer._stageNode:removeFromParent()
    end
    local stage = ax.Node:create()
    layer:addChild(stage, 2)
    layer._stageNode = stage
    local lay = StartMenu.modeStageLayout(l, r, W)
    l, r = lay.l, lay.r

    local ribbon = ax.DrawNode:create()
    ribbon:drawSolidRect(ax.p(-lay.ribbonW / 2, -lay.ribbonH / 2),
        ax.p(lay.ribbonW / 2, lay.ribbonH / 2),
        ax.c4f(PERSONA_DARK[1], PERSONA_DARK[2],
            PERSONA_DARK[3], 0.92))
    ribbon:setRotation(-2)
    ribbon:setPosition(lay.cx, lay.cy)
    stage:addChild(ribbon, 0)
    local underline = ax.DrawNode:create()
    underline:drawSolidRect(ax.p(-lay.ribbonW / 2, -3),
        ax.p(lay.ribbonW / 2, 3),
        ax.c4f(PERSONA_RED[1], PERSONA_RED[2], PERSONA_RED[3], 1))
    underline:setRotation(-2)
    underline:setPosition(lay.cx, lay.cy - lay.ribbonH / 2 - 8)
    stage:addChild(underline, 0)
    local nodes = {}
    local function bigText(text, x, scale, color, delay, rot)
        local label = modeLabel(text, "title")
        label:setAnchorPoint(ax.p(0.5, 0.5))
        label:setPosition(x, lay.cy)
        label:setScale(scale * 0.82)
        label:setRotation(rot or -2)
        label:setTextColor(color)
        stage:addChild(label, 10)
        label:setOpacity(0)
        label:runAction(ax.Sequence:create({
            ax.DelayTime:create(delay),
            ax.Spawn:create({
                ax.ScaleTo:create(0.24, scale, scale),
                ax.FadeIn:create(0.24),
            }),
        }))
        nodes[#nodes + 1] = label
        return label
    end
    local leftLabel = bigText(tostring(l), lay.leftX,
        lay.numberScale, ax.c4b(255, 255, 255, 255), 0.02)
    local badge = bigText("VS", lay.vsX, 1.9,
        ax.c4b(255, 40, 55, 255), 0.08, -6)
    if badge.enableOutline then
        pcall(function()
            badge:enableOutline(ax.c4b(255, 255, 255, 255), 2)
        end)
    end
    local rightLabel = bigText(tostring(r), lay.rightX,
        lay.numberScale, ax.c4b(255, 255, 255, 255), 0.02)

    local pips = {}
    local function pipRow(n, cx)
        for i = 1, n do
            local pip = ax.DrawNode:create()
            pip:drawSolidRect(ax.p(-3, -11), ax.p(3, 11),
                ax.c4f(PERSONA_RED[1], PERSONA_RED[2],
                    PERSONA_RED[3], 1))
            pip:setRotation(14)
            pip:setPosition(cx + (i - (n + 1) / 2) * 15, lay.pipY)
            stage:addChild(pip, 5)
            pips[#pips + 1] = pip
        end
    end
    pipRow(l, lay.leftX)
    pipRow(r, lay.rightX)
    self._modeStage = { l = l, r = r,
        text = string.format("%d VS %d", l, r),
        layout = lay, nodes = nodes, pips = pips,
        leftLabel = leftLabel, rightLabel = rightLabel,
        badge = badge }
    layer._modeStage = self._modeStage
    return self._modeStage
end

function StartMenu:_modeConfirm(layer, l, r, fn)
    if self._modeConfirming then return end
    self._modeConfirming = true
    if l and r then self:_buildModeStage(layer, l, r) end
    -- The divider already standing in this overlay re-seats onto
    -- the character-select divider (W * 0.53) and crossfades
    -- into it; no new band sweeps across the screen.
    local state = layer._slashState
    local function proceed()
        self._modeConfirming = false
        fn()
        if state then state.fadeOut(0.45) end
    end
    if state then
        state.band:removeFromParent()
        self.node:addChild(state.band, 950)
        layer._slashState = nil
        state.moveTo(W * 0.53, 0.22, proceed)
    else
        state = Transitions.slashSettle(self.node, {
            x = W * 0.53, z = 950, dur = 0.26,
            onSettled = proceed,
        })
        self._slashState = state
    end
end

function StartMenu:_sizeSpinner(parent, cx, cy, initial, onChange)
    local L = StartMenu.MODE_LAYOUT
    local state = { n = Defines.clampTeamSize(initial, 3) }
    local midX, midY = L.spinnerW / 2, L.rowH / 2
    state.number = touchHolder(parent, cx, cy, L.spinnerW, L.rowH,
        tostring(state.n), "popup", nil)
    if state.number._label then
        state.number._label:setTextColor(ax.c4b(255, 255, 255, 255))
    end

    for _, chev in ipairs({ { "^", L.rowH - 7 }, { "v", 7 } }) do
        local c = Util.label(chev[1], 11, ax.c4b(180, 180, 180, 255))
        if c then
            c:setAnchorPoint(ax.p(0.5, 0.5))
            c:setPosition(midX, chev[2])
            state.number:addChild(c, 0)
        end
    end
    local rolling = false
    local function settle(label)
        label:setPosition(midX, midY)
        if label.setOpacity then label:setOpacity(255) end
    end
    local function refresh()
        local lab = state.number._label
        if lab then
            if lab.setString then lab:setString(tostring(state.n)) end
            lab._modeText = tostring(state.n)
        end
        state.number._modeText = tostring(state.n)
        if onChange then onChange(state.n) end
    end

    local function step(dir, count)
        local nextN = StartMenu.stepSize(state.n, dir * (count or 1))
        if nextN == state.n then
            local lab = state.number._label
            if lab and not rolling then
                lab:stopAllActions()
                settle(lab)
            end
            return false
        end
        state.n = nextN
        Audio.playEffect(Defines.SELECT_SOUND)

        if state._oldLabel then
            state._oldLabel:removeFromParent()
            state._oldLabel = nil
        end
        local old = state.number._label
        local fresh = modeLabel(tostring(state.n), "popup")
        fresh:setTextColor(ax.c4b(255, 255, 255, 255))
        fresh:setAnchorPoint(ax.p(0.5, 0.5))
        fresh:setPosition(midX, midY - dir * 18)
        if fresh.setOpacity then fresh:setOpacity(0) end
        state.number:addChild(fresh, 1)
        state.number._label = fresh
        state.number._modeText = tostring(state.n)
        rolling = true
        fresh:runAction(ax.Sequence:create({
            ax.Spawn:create({
                easedMoveTo(0.16, ax.p(midX, midY)),
                ax.FadeIn:create(0.16),
            }),
            ax.CallFunc:create(function() rolling = false end),
        }))
        if old then
            state._oldLabel = old
            old:stopAllActions()
            if old.setOpacity then old:setOpacity(255) end
            old:runAction(ax.Sequence:create({
                ax.Spawn:create({
                    easedMoveTo(0.16, ax.p(midX, midY + dir * 18)),
                    ax.FadeOut:create(0.16),
                }),
                ax.CallFunc:create(function()
                    if state._oldLabel == old then
                        state._oldLabel = nil
                    end
                    old:removeFromParent()
                end),
            }))
        end
        if onChange then onChange(state.n) end
        return true
    end
    local lastY, acc = nil, 0
    local listener = ax.EventListenerTouchOneByOne:create()
    listener:setSwallowTouches(true)
    listener:registerScriptHandler(function(touch)
        local p = state.number:convertToNodeSpace(touch:getLocation())
        if p.x < 0 or p.y < 0 or p.x > L.spinnerW
            or p.y > L.rowH then
            return false
        end
        lastY, acc = touch:getLocation().y, 0
        return true
    end, ax.Handler.EVENT_TOUCH_BEGAN)
    listener:registerScriptHandler(function(touch)
        if lastY == nil then return end
        local y = touch:getLocation().y
        acc = acc + (y - lastY)
        lastY = y
        if acc >= L.dragStep or acc <= -L.dragStep then
            local dir = acc > 0 and 1 or -1
            local count = math.floor(math.abs(acc) / L.dragStep)
            acc = acc - dir * count * L.dragStep
            if not step(dir, count) then acc = 0 end
        end

        local lab = state.number._label
        if lab and not rolling then
            local off = math.max(-8, math.min(8,
                acc / L.dragStep * 8))
            lab:setPosition(midX, midY + off)
        end
    end, ax.Handler.EVENT_TOUCH_MOVED)
    local function release()
        lastY, acc = nil, 0
        local lab = state.number._label
        if lab and not rolling then
            lab:stopAllActions()
            lab:runAction(easedMoveTo(0.09, ax.p(midX, midY)))
        end
    end
    listener:registerScriptHandler(release,
        ax.Handler.EVENT_TOUCH_ENDED)
    listener:registerScriptHandler(release,
        ax.Handler.EVENT_TOUCH_CANCELLED)
    state.number:getEventDispatcher()
        :addEventListenerWithSceneGraphPriority(listener, state.number)
    function state.value() return state.n end
    function state.set(n)
        state.n = Defines.clampTeamSize(n, 3)
        rolling = false
        if state._oldLabel then
            state._oldLabel:removeFromParent()
            state._oldLabel = nil
        end
        local lab = state.number._label
        if lab then lab:stopAllActions() settle(lab) end
        refresh()
    end
    return state
end

local function gearHolder(parent, cx, cy, fn)
    local holder = ax.Node:create()
    holder:setAnchorPoint(ax.p(0.5, 0.5))
    holder:setPosition(cx, cy)
    holder:setContentSize(ax.size(40, 40))
    parent:addChild(holder, 2)
    local gold = ax.c4f(1.0, 220 / 255, 80 / 255, 1.0)
    for _, angle in ipairs({ 0, 45, 90, 135 }) do
        local bar = ax.DrawNode:create()
        bar:drawSolidRect(ax.p(-13, -3.5), ax.p(13, 3.5), gold)
        bar:setPosition(20, 20)
        bar:setRotation(angle)
        holder:addChild(bar, 1)
    end
    local hub = ax.DrawNode:create()
    hub:drawSolidRect(ax.p(-8, -8), ax.p(8, 8), gold)
    hub:setPosition(20, 20)
    hub:setRotation(45)
    holder:addChild(hub, 2)
    local hole = ax.DrawNode:create()
    hole:drawSolidRect(ax.p(-3.5, -3.5), ax.p(3.5, 3.5),
        ax.c4f(0.09, 0.12, 0.18, 1.0))
    hole:setPosition(20, 20)
    hole:setRotation(45)
    holder:addChild(hole, 3)
    holder._modeText = "GEAR"
    if fn then Util.touchable(holder, fn) end
    return holder
end

function StartMenu:_vsRow(parent, cy, rowW, initialL, initialR,
        onStart, opts)
    opts = opts or {}
    local L = StartMenu.MODE_LAYOUT
    local leftEdge = W < 600 and 16 or L.rowX
    local container = rowContainer(parent, opts.delay)
    local ribbon = rowRibbon(container, leftEdge + rowW / 2, cy,
        rowW, L.rowH, opts.primary)
    local row = { panel = ribbon, container = container, y = cy }
    registerModeRow(parent, row, opts.primary)
    local function tapBar()
        tapModeRow(self, parent, row, function()
            onStart(row.left.value(), row.right.value())
        end, function()
            if opts.onChange then
                opts.onChange(row.left.value(),
                    row.right.value())
            end
        end)
    end
    row.tapBar = tapBar

    row.ribbonHolder = touchHolder(container, leftEdge + rowW / 2,
        cy, rowW, L.rowH, nil, nil, tapBar, 1)
    local vsX, gap
    if opts.label then
        if opts.gear then
            row.gear = gearHolder(container, leftEdge + L.gearX, cy,
                opts.onGear)
        end
        local lab = modeLabel(opts.label, "mode")
        lab:setAnchorPoint(ax.p(0, 0.5))
        lab:setPosition(leftEdge
            + (opts.gear and L.labelX or 20), cy)
        lab:setTextColor(ax.c4b(255, 255, 255, 255))
        container:addChild(lab, 2)
        row.label = lab
        vsX, gap = leftEdge + rowW - 112, 44
    else
        vsX, gap = leftEdge + rowW / 2, 68
    end
    local function changed()
        -- Dragging numbers highlights this bar but never arms
        -- it: entering still takes two taps on the bar.
        selectModeRow(parent, row, false)
        if opts.onChange then
            opts.onChange(row.left.value(), row.right.value())
        end
    end
    row.left = self:_sizeSpinner(container, vsX - gap, cy, initialL,
        changed)
    row.right = self:_sizeSpinner(container, vsX + gap, cy, initialR,
        changed)
    row.vs = touchHolder(container, vsX, cy, 52, L.rowH, "VS", "popup",
        tapBar)
    if row.vs._label then
        row.vs._label:setTextColor(ax.c4b(255, 210, 60, 255))
    end

    -- No GO label: first tap anywhere on the bar selects/arms
    -- it (red bottom edge, bigger chevron), second tap enters.
    -- row.start stays as the bar's right-end touch zone.
    row.chevron = ModernUI.chevron(container,
        leftEdge + rowW - 18, cy, 10,
        opts.primary and { 1, 1, 1, 0.95 } or { 1, 1, 1, 0.55 }, 2)
    if opts.primary then row.chevron:setScale(1.15) end
    row.start = touchHolder(container, leftEdge + rowW - 24,
        cy, 48, L.rowH, nil, nil, tapBar)
    return row
end

function StartMenu:_modeRow(parent, cy, rowW, text, onStart, opts)
    opts = opts or {}
    local L = StartMenu.MODE_LAYOUT
    local leftEdge = W < 600 and 16 or L.rowX
    local container = rowContainer(parent, opts.delay)
    local ribbon = rowRibbon(container, leftEdge + rowW / 2, cy,
        rowW, L.rowH, false)
    local row = { panel = ribbon, container = container, y = cy }
    registerModeRow(parent, row, false)
    local function tapBar()
        tapModeRow(self, parent, row, onStart, opts.onSelect)
    end
    row.tapBar = tapBar
    local holder = touchHolder(container, leftEdge + rowW / 2, cy,
        rowW, L.rowH, text, "mode", tapBar)
    if holder._label then
        holder._label:setAnchorPoint(ax.p(0, 0.5))
        holder._label:setPosition(34 + (opts.indent or 0), L.rowH / 2)
        holder._label:setTextColor(ax.c4b(255, 255, 255, 255))
    end
    row.holder = holder
    row.chevron = ModernUI.chevron(container,
        leftEdge + rowW - 18, cy, 10, { 1, 1, 1, 0.55 }, 2)
    return row
end

local function cancelRow(layer, cy, delay, fn)
    local L = StartMenu.MODE_LAYOUT
    local leftEdge = W < 600 and 16 or L.rowX
    local container = rowContainer(layer, delay)
    rowRibbon(container, leftEdge + 66, cy, 132, 36, false)
    return touchHolder(container, leftEdge + 66, cy, 132, 36,
        TitleText.text("mode.cancel"), "mode", fn)
end

local closePopup
local function modeLayer(self, titleKey)
    local layer = ax.Node:create()
    self.node:addChild(layer, 600)
    self._popup = layer
    self._modeConfirming = false
    self._closePopup = function() closePopup(self, layer) end
    personaBackdrop(layer)
    adoptSlash(self, layer)
    -- Select Mode gets the Storm two-line title ("Select" over
    -- shifted "Mode", size 30 so both lines clear the top bar);
    -- Watch Mode keeps its one-line title.
    local stacked = titleKey == "selectMode"
    local titleText = stacked and TitleText.stackedText(titleKey)
        or TitleText.text(titleKey)
    local title = (stacked
            and TitleText.stackedTitle(titleKey, 30)
            or TitleText.brushLabel(titleKey, 36))
        or TitleText.labelText(titleText, "popup")
        or Util.label(titleText, 16, ax.c4b(255, 220, 80, 255))
    title._modeText = titleText
    layer._modeTitle = title
    title:setAnchorPoint(ax.p(0, 0.5))
    title:setPosition(StartMenu.MODE_LAYOUT.rowX,
        StartMenu.MODE_LAYOUT.titleY)
    layer:addChild(title, 3)
    title:setPosition(StartMenu.MODE_LAYOUT.rowX - 46,
        StartMenu.MODE_LAYOUT.titleY)
    title:runAction(easedMoveTo(0.36,
        ax.p(StartMenu.MODE_LAYOUT.rowX,
            StartMenu.MODE_LAYOUT.titleY)))
    local underlineW = stacked
        and ((title._stackedWidth or 100) + 20) or 168
    local underline = ax.DrawNode:create()
    underline:drawSolidRect(ax.p(0, -2.5), ax.p(underlineW, 2.5),
        ax.c4f(PERSONA_RED[1], PERSONA_RED[2], PERSONA_RED[3], 1))
    underline:setRotation(-4)
    underline:setPosition(StartMenu.MODE_LAYOUT.rowX + 2,
        StartMenu.MODE_LAYOUT.titleY - (stacked and 33 or 24))
    layer:addChild(underline, 3)
    underline:setScaleX(0)
    underline:runAction(ax.Sequence:create({
        ax.DelayTime:create(0.10),
        ax.ScaleTo:create(0.34, 1, 1),
    }))
    return layer, title
end

-- Closing hands the settled divider to the next overlay when
-- keepSlash is set, otherwise the same band sweeps back out.
closePopup = function(self, layer, keepSlash)
    local state = layer._slashState
    if state then
        layer._slashState = nil
        state.band:removeFromParent()
        self.node:addChild(state.band, 950)
        if keepSlash then
            self._pendingSlash = state
        else
            state.release()
        end
    end
    Transitions.dismiss(layer)
    if self._popup == layer then self._popup = nil end
end

function StartMenu:_endlessSettings()
    return self._endlessMins or 10, self._endlessRespawn
end

function StartMenu:_startEndless(kind, l, r)
    local mins, respawn = self:_endlessSettings()
    print(string.format("[ReEngine] mode tap: %s ENDLESS %d VS %d"
        .. " timer=%s respawn=%s", kind, l, r,
        mins > 0 and (mins .. "min") or "unlimited",
        tostring(respawn or "default")))
    self:_openSelect({ kind = kind, teamSize = l,
        teamSizeL = l, teamSizeR = r, endless = true,
        endlessMinutes = mins > 0 and mins or nil,
        endlessRespawn = respawn })
end

function StartMenu:_openModePopup()
    local L = StartMenu.MODE_LAYOUT
    local rowW = math.min(L.rowW, W - 32)
    local layer = modeLayer(self, "selectMode")
    local rows = {}
    self._modeRows = rows
    self:_buildModeStage(layer, self._vsL or 3, self._vsR or 3)
    rows.vs = self:_vsRow(layer, L.vsY, rowW,
        self._vsL or 3, self._vsR or 3, function(l, r)
            self._vsL, self._vsR = l, r
            print(string.format("[ReEngine] mode tap: VS %d VS %d", l, r))
            self:_modeConfirm(layer, l, r, function()
                closePopup(self, layer)
                self:_openSelect({ kind = "vs", teamSize = l,
                    teamSizeL = l, teamSizeR = r })
            end)
        end, { primary = true, delay = 0,
            onChange = function(l, r)
                self._vsL, self._vsR = l, r
                self:_buildModeStage(layer, l, r)
            end })
    rows.tester = self:_modeRow(layer, L.testerY, rowW,
        "TESTER MODE", function()
            print("[ReEngine] mode tap: TESTER MODE")
            self:_modeConfirm(layer, 1, 1, function()
                closePopup(self, layer)
                self:_openSelect({ kind = "testing" })
            end)
        end, { delay = 0.06, indent = 0,
            onSelect = function()
                self:_buildModeStage(layer, 1, 1)
            end })
    rows.endless = self:_vsRow(layer, L.endlessY, rowW,
        self._endlessL or 3, self._endlessR or 3, function(l, r)
            self._endlessL, self._endlessR = l, r
            self:_modeConfirm(layer, l, r, function()
                closePopup(self, layer)
                self:_startEndless("vs", l, r)
            end)
        end, { label = "ENDLESS MODE", gear = true, delay = 0.12,
            onGear = function()
                closePopup(self, layer, true)
                self:_openEndlessOptions(function()
                    self:_openModePopup()
                end)
            end,
            onChange = function(l, r)
                self._endlessL, self._endlessR = l, r
                self:_buildModeStage(layer, l, r)
            end })
    rows.hardcore = self:_modeRow(layer, L.hardcoreY, rowW,
        TitleText.text("mode.hardcore"), function()
            print("[ReEngine] mode tap: HARDCORE")
            self:_modeConfirm(layer, 3, 3, function()
                closePopup(self, layer)
                self:_openSelect({ kind = "hardcore" })
            end)
        end, { delay = 0.18, indent = 24,
            onSelect = function()
                self:_buildModeStage(layer, 3, 3)
            end })
    rows.cancel = cancelRow(layer, L.cancelY, 0.24, function()
        Audio.playEffect("asset/Audio/Menu/cancel.ogg")
        closePopup(self, layer)
    end)
end

function StartMenu:_openWatchPopup()
    local L = StartMenu.MODE_LAYOUT
    local rowW = math.min(L.rowW, W - 32)
    local layer = modeLayer(self, "mode.watch")
    local rows = {}
    self._modeRows = rows
    self:_buildModeStage(layer, self._watchL or 3, self._watchR or 3)
    rows.watch = self:_vsRow(layer, L.watchRowY, rowW,
        self._watchL or 3, self._watchR or 3, function(l, r)
            self._watchL, self._watchR = l, r
            print(string.format(
                "[ReEngine] mode tap: WATCH %d VS %d", l, r))
            self:_modeConfirm(layer, l, r, function()
                closePopup(self, layer)
                self:_openSelect({ kind = "autoplay", teamSize = l,
                    teamSizeL = l, teamSizeR = r })
            end)
        end, { primary = true, delay = 0,
            onChange = function(l, r)
                self._watchL, self._watchR = l, r
                self:_buildModeStage(layer, l, r)
            end })
    rows.watchEndless = self:_vsRow(layer, L.watchEndlessY, rowW,
        self._watchEndlessL or 3, self._watchEndlessR or 3,
        function(l, r)
            self._watchEndlessL, self._watchEndlessR = l, r
            self:_modeConfirm(layer, l, r, function()
                closePopup(self, layer)
                self:_startEndless("autoplay", l, r)
            end)
        end, { label = "ENDLESS MODE", gear = true, delay = 0.06,
            onGear = function()
                closePopup(self, layer, true)
                self:_openEndlessOptions(function()
                    self:_openWatchPopup()
                end)
            end,
            onChange = function(l, r)
                self._watchEndlessL, self._watchEndlessR = l, r
                self:_buildModeStage(layer, l, r)
            end })
    rows.cancel = cancelRow(layer, L.watchCancelY, 0.12, function()
        Audio.playEffect("asset/Audio/Menu/cancel.ogg")
        closePopup(self, layer)
    end)
end

function StartMenu:_openEndlessOptions(onBack)
    local selMins, selRespawn = self:_endlessSettings()
    local layer = ax.Node:create()
    self.node:addChild(layer, 600)
    self._popup = layer
    self._endlessOptions = layer

    self._closePopup = function()
        closePopup(self, layer, true)
        if self._endlessOptions == layer then
            self._endlessOptions = nil
        end
        if onBack then onBack() end
    end
    personaBackdrop(layer)
    adoptSlash(self, layer)

    local panelW = math.min(620, W - 32)
    local panelH = 236
    local panel = ModernUI.panel(panelW, panelH)
    panel:setPosition(W / 2 - panelW / 2, H / 2 - panelH / 2)
    layer:addChild(panel, 1)
    self._endlessPanel = panel
    local function rowSurface(cy)
        local surf = ModernUI.shape("button", panelW - 32, 44)
        surf:setPosition(W / 2 - (panelW - 32) / 2, cy - 22)
        layer:addChild(surf, 1)
        return surf
    end
    self._endlessTimerRow = rowSurface(H - 105)
    self._endlessRespawnRow = rowSurface(H - 160)
    local title = TitleText.labelText("ENDLESS MODE", "popup")
        or Util.label("ENDLESS MODE", 16, ax.c4b(255, 220, 80, 255))
    title:setAnchorPoint(ax.p(0.5, 0.5))
    title:setPosition(W / 2, H - 56)
    layer:addChild(title, 2)
    local timerLabels, respawnLabels = {}, {}
    local function refresh()
        for mins, label in pairs(timerLabels) do
            label:setColor(mins == selMins
                and ax.c3b(255, 220, 80) or ax.c3b(255, 255, 255))
        end
        for key, label in pairs(respawnLabels) do
            label:setColor(key == (selRespawn or "default")
                and ax.c3b(255, 220, 80) or ax.c3b(255, 255, 255))
        end
    end
    local timers = {
        { "mode.min5", 5 }, { "mode.min10", 10 },
        { "mode.min20", 20 }, { "mode.min30", 30 },
        { "mode.unlimited", 0 },
    }
    self._endlessTimerLabels = timerLabels
    for i, entry in ipairs(timers) do
        local label = TitleText.label(entry[1], "mode")
            or Util.label(TitleText.text(entry[1]), 14,
                ax.c4b(255, 255, 255, 255))
        label:setPosition(W / 2 - 240 + (i - 1) * 120, H - 105)
        layer:addChild(label, 2)
        timerLabels[entry[2]] = label
        local mins = entry[2]
        Util.touchable(label, function()
            selMins = mins
            self._endlessMins = mins
            refresh()
        end)
    end
    local respawns = {
        { "mode.respawnDefault", "default" },
        { "mode.respawn5", 5 },
        { "mode.respawnInstant", 0.1 },
    }
    self._endlessRespawnLabels = respawnLabels
    for i, entry in ipairs(respawns) do
        local label = TitleText.label(entry[1], "mode")
            or Util.label(TitleText.text(entry[1]), 14,
                ax.c4b(255, 255, 255, 255))
        label:setPosition(W / 2 - 180 + (i - 1) * 180, H - 160)
        layer:addChild(label, 2)
        respawnLabels[entry[2]] = label
        local val = entry[2]
        Util.touchable(label, function()
            selRespawn = val ~= "default" and val or nil
            self._endlessRespawn = selRespawn
            refresh()
        end)
    end

    local backLabel = TitleText.label("mode.back", "mode")
    local back = ModernUI.button(layer, W / 2, H - 215, 160, 36,
        "BACK", function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")
            closePopup(self, layer, true)
            if self._endlessOptions == layer then
                self._endlessOptions = nil
            end
            if onBack then onBack() end
        end, { label = backLabel })
    self._endlessBack = back
    self._endlessStart = nil
    refresh()
    Transitions.popupIn(layer)
end

return StartMenu
