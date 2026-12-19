-- Character select and stage select screens.
local Defines = require "game.Defines"
local KTools = require "game.KTools"
local Audio = require "game.Audio"
local Util = require "game.util"
local SelectText = require "game.SelectText"
local TitleText = require "game.TitleText"

local W, H = Defines.W, Defines.H

local CharacterList = require "game.CharacterList"

local CustomCharacters = require "game.CustomCharacters"
local ModernUI = require "game.ModernUI"

local MapThumbs = require "game.MapThumbs"

local MapNames = require "game.MapNames"

local MugenStage = require "game.MugenStage"
local Paths = require "game.Paths"
local Transitions = require "game.Transitions"
local SELECT_LIST = CharacterList.flatten()
local HERO_LIST = CharacterList.RANDOM_POOL

local NetworkLayer = {}
NetworkLayer.__index = NetworkLayer
NetworkLayer.SELECT_LIST = SELECT_LIST
NetworkLayer.HERO_LIST = HERO_LIST

-- pitchY 68 > cardH 65: rows keep a 3px breathing gap instead
-- of overlapping (62 made each row bite 3px into the next, and
-- the 1P cursor made it obvious). topRowY drops to 172 so the
-- taller grid still clears the subtitle above and the team
-- ribbons below (bottom row ends at y=36, ribbons top at 28).
NetworkLayer.SELECT_LAYOUT = {
    gridX = 24, pitchX = 31, pitchY = 68,
    cardW = 35, cardH = 65, topRowY = 172, rowSlant = 6,
    stageXFromRight = 172, avatarBottom = 0, nameY = 26,
    ribbonY = 16, ribbonH = 24,
}

function NetworkLayer.gridSeat(idx0, width)
    width = width or W
    local L = NetworkLayer.SELECT_LAYOUT
    local page = math.floor(idx0 / CharacterList.PAGE_SIZE) + 1
    local within = idx0 % CharacterList.PAGE_SIZE
    local row = math.floor(within / CharacterList.COLS) + 1
    local col = within % CharacterList.COLS
    local gridX = width < 600 and 12 or L.gridX
    local pitchX = width < 600 and 29 or L.pitchX
    return {
        x = gridX + col * pitchX + (row - 1) * L.rowSlant,
        y = L.topRowY - (row - 1) * L.pitchY,
        page = page, row = row, col = col,
    }
end

function NetworkLayer.stageX(width)
    width = width or W
    if width < 600 then return width - 122 end
    return width - NetworkLayer.SELECT_LAYOUT.stageXFromRight
end

local PERSONA_RED = { 0.91, 0.02, 0.10 }
local PERSONA_DARK = { 0.10, 0.10, 0.14 }

local function easedMoveTo(dur, pos)
    local inner = ax.MoveTo:create(dur, pos)
    if ax.EaseOut then return ax.EaseOut:create(inner, 2.0) end
    return inner
end

local function brushText(text, size, color)
    local font = Paths.get("Font", "LeviBrush.ttf")
    if not Util.fileExists(font) then return nil end
    local label = nil
    pcall(function()
        label = ax.Label:createWithTTF(text, font, size or 30)
    end)
    if not label then return nil end
    if label.getTTFConfig and label.setTTFConfig then
        pcall(function()
            local cfg = label:getTTFConfig()
            if type(cfg) == "table" then
                cfg.distanceFieldEnabled = true
                cfg.outlineSize = 0
                label:setTTFConfig(cfg)
            end
        end)
    end
    local c = color or { 255, 255, 255, 255 }
    label:setTextColor(ax.c4b(c[1], c[2], c[3], c[4] or 255))
    return label
end

local function personaBackdrop(node)
    local bg = Util.imageSprite("blue_bg.png") or Util.sprite("blue_bg.png")
    if bg then
        bg:setAnchorPoint(ax.p(0, 0))
        bg:setPosition(0, 0)
        Util.coverWidth(bg, W)
        node:addChild(bg, -5)
    end
    local dim = ax.LayerColor:create(ax.c4b(8, 4, 10, 168))
    dim:setContentSize(ax.size(W, H))
    node:addChild(dim, -4)
    -- One running-dots layer only, parented straight to the
    -- screen exactly like the settings stage (StartMenu
    -- personaBackdrop). The old static grid here plus the
    -- SelectText stage dots stacked into a double, still grid.
    node._personaDots = Transitions.runningDots(node,
        { slashX = W * 0.53, z = -3 })
    local slash = ax.DrawNode:create()
    slash:drawSolidRect(ax.p(-13, -H * 0.78), ax.p(13, H * 0.78),
        ax.c4f(PERSONA_RED[1], PERSONA_RED[2], PERSONA_RED[3], 1))
    slash:setRotation(18)
    slash:setPosition(W * 0.53 - 70, H / 2)
    node:addChild(slash, -3)
    slash:runAction(easedMoveTo(0.40, ax.p(W * 0.53, H / 2)))
    return slash
end

local function slantRibbon(parent, cx, cy, w, h, primary, z)
    local c = primary and PERSONA_RED or PERSONA_DARK
    local ribbon = ax.DrawNode:create()
    ribbon:drawSolidRect(ax.p(-w / 2, -h / 2), ax.p(w / 2, h / 2),
        ax.c4f(c[1], c[2], c[3], primary and 1 or 0.92))
    ribbon:setRotation(-2)
    ribbon:setPosition(cx, cy)
    parent:addChild(ribbon, z or 3)
    return ribbon
end

local function drawWithoutRepeat(pool, exclude)
    local avail = {}
    for _, name in ipairs(pool) do
        local used = false
        for _, e in ipairs(exclude) do if e == name then used = true break end end
        if not used then avail[#avail + 1] = name end
    end
    if #avail == 0 then return nil end
    math.randomseed(os.time() + math.random(100000))
    local idx = math.random(#avail)
    if idx > #avail then idx = #avail end
    return avail[idx]
end

local function drawRandomPlayer(exclude)
    local onGrid, candidates = {}, {}
    for _, n in ipairs(SELECT_LIST) do onGrid[n] = true end
    for _, n in ipairs(HERO_LIST) do
        if onGrid[n] then
            local used = false
            for _, e in pairs(exclude or {}) do
                if e == n then used = true break end
            end
            if not used then candidates[#candidates + 1] = n end
        end
    end
    if #candidates == 0 then return nil end
    math.randomseed(os.time() + math.random(100000))
    return candidates[math.random(#candidates)]
end

local function selectTitleText(mode)
    mode = mode or {}
    if Defines.isTester(mode) then return "TESTER MODE" end
    local l, r = Defines.teamSizes(mode)
    if mode.kind == "vs" and mode.endless then
        return string.format("ENDLESS MODE %d VS %d", l, r)
    elseif mode.kind == "autoplay" and mode.endless then

        return string.format("WATCH ENDLESS %d VS %d", l, r)
    elseif mode.kind == "autoplay" then
        return string.format("WATCH MODE %d VS %d", l, r)
    elseif mode.kind == "vs" then
        return string.format("%d VS %d", l, r)
    end
    return TitleText.selectTitle(mode)
end
NetworkLayer.selectTitleText = selectTitleText

function NetworkLayer.createScene(mode, opts)
    local self = setmetatable({}, NetworkLayer)
    NetworkLayer.lastInstance = self

    Defines.mapIndex = 0
    MugenStage.clearChoice()
    self.mode = mode or { kind = "hardcore" }
    self._isHardCoreMode = true
    self._isRandomChar = false
    self.isStart = false
    self._selectHero = "Naruto"
    self._playerSelect = nil
    self._com1Select = nil
    self._com2Select = nil
    self._playerPicks = {}
    self._cpuPicks = {}
    self._phase = "player"

    local sizeL, sizeR = Defines.teamSizes(self.mode)
    self._singlePick = (self.mode.kind == "testing")
        or ((self.mode.kind == "vs" or self.mode.kind == "autoplay")
            and sizeL == 1 and sizeR == 1)
    self._cpuPhase = false
    self._cpuSelect = nil
    self._cpuFocusName = nil
    self._gridShifted = false
    self._pageSliding = false
    self._focusBtn, self._focusBase = nil, nil
    self._cpuFocusBtn, self._cpuFocusBase = nil, nil
    if self.mode.kind == "vs" or self.mode.kind == "autoplay" then
        self._isHardCoreMode = false
    elseif self.mode.kind == "training" or self.mode.kind == "testing" then
        self._isHardCoreMode = false
    end
    self.node = ax.Node:create()
    self:_init()

    if opts and opts.openMap and opts.pendingHeros then
        self._pendingHeros = opts.pendingHeros
        self.isStart = true
        self:_showMapSelect(
            function() self:_startPending() end,
            function()
                self.isStart = false
                self._pendingHeros = nil
            end, true)
    end
    local scene = ax.Scene:create()
    scene:addChild(self.node)
    return scene
end

function NetworkLayer:_init()
    for _, sheet in ipairs({ "Ougis.plist", "Map.plist", "Gears.plist" }) do
        Util.loadSheet(sheet)
    end

    for _, entry in ipairs({
        { "loadRecordFrames", Util.loadRecordFrames },
        { "loadReportFrames", Util.loadReportFrames },
        { "loadOugis2Frames", Util.loadOugis2Frames },
        { "loadSelectFrames", Util.loadSelectFrames },
        { "loadUIFrames", Util.loadUIFrames },
    }) do
        local ok, err = pcall(entry[2])
        if not ok then
            print("[ReEngine] WARNING " .. entry[1] .. " raised: " .. tostring(err))
        end
    end
    local node = self.node
    self._personaSlash = personaBackdrop(node)

    self._selectTitleText = selectTitleText(self.mode)
    -- Storm two-line title ("Select" over shifted "Character");
    -- size 26 keeps both lines clear of the subtitle and grid.
    local title = TitleText.stackedTitle("selectCharacter", 26)
        or brushText(TitleText.stackedText("selectCharacter"), 26)
        or TitleText.labelText(self._selectTitleText)
        or Util.sprite("hcmode_title.png")
    if title then
        title:setAnchorPoint(ax.p(0, 0.5))
        title:setPosition(-30, H - 30)
        node:addChild(title, 3)
        title:runAction(easedMoveTo(0.36, ax.p(24, H - 30)))
        self._selectTitle = title
    end
    local underline = ax.DrawNode:create()
    underline:drawSolidRect(ax.p(0, -2.5), ax.p(150, 2.5),
        ax.c4f(PERSONA_RED[1], PERSONA_RED[2], PERSONA_RED[3], 1))
    underline:setRotation(-4)
    underline:setPosition(26, H - 59)
    node:addChild(underline, 3)
    underline:setScaleX(0)
    underline:runAction(ax.Sequence:create({
        ax.DelayTime:create(0.10),
        ax.ScaleTo:create(0.34, 1, 1),
    }))
    local subtitle = Util.label(self._selectTitleText, 13,
        ax.c4b(255, 110, 120, 255))
    if subtitle then
        subtitle:setAnchorPoint(ax.p(0, 0.5))
        subtitle:setPosition(26, H - 70)
        node:addChild(subtitle, 3)
        self._selectSubtitle = subtitle
        Transitions.fadeIn(subtitle, 0.35, { delay = 0.12 })
    end
    self._bars = {}

    self:_buildGrid()
    self:_buildPreview(SELECT_LIST[1])
    self:_buildPageMenu()
    self:_buildTeamPanel()
    self:_buildTeamRibbons()

    self._skillIcons = nil

    local rankBtn = Util.sprite("ranking_btn.png")
    if rankBtn then
        rankBtn:setAnchorPoint(ax.p(1, 0.5))
        rankBtn:setPosition(W - 15, H - 34)
        node:addChild(rankBtn, 5)
        self._rankBtn = rankBtn
        Util.touchable(rankBtn, function()
            Audio.stopAllEffects()

            local Stats = require "game.Stats"

            Transitions.push(Stats.createScene())
        end)
    end
    local startBtn = Util.sprite("start_btn.png")
    if startBtn then
        startBtn:setAnchorPoint(ax.p(0.5, 0.5))
        startBtn:setPosition(W - 40, 36)
        node:addChild(startBtn, 5)
        self._startBtn = startBtn
        Util.touchable(startBtn, function() self:onGameStart() end)
    end
    local skillBtn = Util.sprite("skill_btn.png")
    if skillBtn then
        skillBtn:setAnchorPoint(ax.p(0.5, 0.5))
        skillBtn:setPosition(W - 35, 96)
        node:addChild(skillBtn, 5)
        self._skillBtn = skillBtn
        Util.touchable(skillBtn, function()
            local SkillLayer = require "game.SkillLayer"
            Transitions.push(
                SkillLayer.createScene(self._selectHero, "blue"))
        end)
    end

    local returnBtn = Util.sprite("return_btn.png")
    if returnBtn then
        returnBtn:setAnchorPoint(ax.p(0.5, 0.5))
        returnBtn:setPosition(W - 35, 140)
        node:addChild(returnBtn, 5)
        Util.touchable(returnBtn, function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")
            local StartMenu = require "game.StartMenu"
            Transitions.replace(StartMenu.createScene())
        end)
        self.returnBtn = returnBtn
    end

    local Tools = require "game.CharacterTools"
    self._checkBtn = Tools.button(node, nil, W - 42, H - 76, 76, 22,
        "CHECK", function()
            Tools.showChecker(node, SELECT_LIST, CustomCharacters.detect())
        end)
    if KTools.isBGM() then
        Audio.playMusic("asset/Audio/Music/select_music.mp3", true)
    end

    local okDetect, errDetect = pcall(function() self:_offerNewCharacter() end)
    if not okDetect then
        print("[ReEngine] WARNING character detector: " .. tostring(errDetect))
    end
end

function NetworkLayer:_rebuildSelect()

    Transitions.replace(NetworkLayer.createScene(self.mode),
        Transitions.DUR.rebuild)
end

function NetworkLayer:_offerNewCharacter()
    local found = CustomCharacters.detect()
    if #found == 0 then return end
    local empty = {}
    for _, btn in ipairs(self.buttons) do
        if btn.charName == "None" and btn.node then
            empty[#empty + 1] = btn
        end
    end
    if #empty == 0 then
        print("[ReEngine] custom characters: " .. table.concat(found, ", ")
            .. " found, but the grid has no empty slot")
        return
    end
    local name = found[1]
    self._pendingCustom = name
    print(string.format("[ReEngine] custom characters: %s not added "
        .. "(%d new folder(s), %d empty slots)", name, #found, #empty))

    local blinkRel = "asset/UI/SelectLayer/blink.png"
    local haveBlink = Util.fileExists(blinkRel)
    if not haveBlink then
        print("[ReEngine] WARNING " .. blinkRel
            .. " missing - empty slots get the old gold outline")
    end
    for _, btn in ipairs(empty) do
        local s = btn.node:getContentSize()
        local glow = haveBlink and Util.imageSprite(blinkRel) or nil
        if glow then
            local g = glow:getContentSize()
            glow:setAnchorPoint(ax.p(0, 0))
            if g.width > 0 and g.height > 0 then
                glow:setScaleX((s.width + 14) / g.width)
                glow:setScaleY((s.height + 14) / g.height)
            end
            glow:setPosition(btn.x - 7, btn.y - 7)
            self.pages[btn.page]:addChild(glow, 60)
            glow:runAction(ax.RepeatForever:create(ax.Sequence:create({
                ax.EaseSineInOut:create(ax.FadeTo:create(0.9, 80)),
                ax.EaseSineInOut:create(ax.FadeTo:create(0.9, 255)),
            })))
            btn._slotFrame = glow
        else
            local frame = ax.DrawNode:create()
            frame:drawRect(ax.p(-2, -2), ax.p(s.width + 2, s.height + 2),
                ax.c4f(1.0, 0.85, 0.2, 1.0))
            frame:setPosition(btn.x, btn.y)
            self.pages[btn.page]:addChild(frame, 60)
            frame:runAction(ax.RepeatForever:create(ax.Blink:create(0.8, 1)))
            btn._slotFrame = frame
        end
    end

    local Tools = require "game.CharacterTools"
    local banner = ax.Node:create()
    self.node:addChild(banner, 900)
    self._customBanner = banner
    local bw, bh = math.min(W - 24, 470), 30
    local bx, by = (W - bw) / 2, 6
    local bg = ModernUI.panel(bw, bh)
    bg:setPosition(bx, by)
    banner:addChild(bg, 0)
    local text = name .. " not added - touch an empty slot"
    if #found > 1 then
        text = text .. string.format("  (%d new)", #found)
    end
    local lab = Util.bmLabel(text, "asset/Font/1.fnt", 0.34)
    if lab then
        lab:setAnchorPoint(ax.p(0, 0.5))
        lab:setPosition(bx + 12, by + bh / 2)
        banner:addChild(lab, 1)
    end
    self._customBannerText = text
    Tools.button(banner, nil, bx + bw - 38, by + bh / 2, 64, 22, "SKIP",
        function()
            CustomCharacters.skip(name)
            self:_rebuildSelect()
        end)
    Transitions.fadeIn(banner, Transitions.DUR.content, { dy = 8 })
end

function NetworkLayer:_onEmptySlot(btn)
    local name = self._pendingCustom
    if not name then return end

    local Check = require "game.CharacterCheck"
    local Tools = require "game.CharacterTools"
    local result = Check.check(name, "playable")
    local function add()
        local ok, why = CustomCharacters.place(name, btn.slot)
        if ok then
            self:_rebuildSelect()
        else
            self:_refusedPanel(name, why)
        end
    end
    if #result.issues == 0 then
        add()
        return
    end
    Check.writeReport({ result })
    local lines = {
        string.format("%s mau masuk slot %d, tapi foldernya belum lengkap:",
            name, btn.slot),
        string.format("%d ERROR, %d WARNING (rincian juga di save/validation.txt).",
            result.errors, result.warnings),
        "",
    }
    for _, issue in ipairs(result.issues) do
        lines[#lines + 1] = issue.level .. ": " .. issue.text
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "ERROR berarti battle-nya akan rusak atau ada gerakan "
        .. "yang diam-diam tidak jalan. Tetap masukkan, atau bereskan dulu?"
    Tools.showReport(self.node, name:upper() .. " BELUM LENGKAP", lines, {
        { label = "ADD ANYWAY", fn = add },
        { label = "FIX FIRST", primary = true },
    })
end

function NetworkLayer:_refusedPanel(name, why)
    local Tools = require "game.CharacterTools"
    Tools.showReport(self.node, "TIDAK JADI DITULIS", {
        name .. " tidak jadi ditulis ke asset/Hero/characters.txt:",
        "",
        tostring(why),
        "",
        "Tidak ada satu byte pun yang berubah. Bereskan filenya",
        "dulu, atau edit asset/Hero/characters.txt tangan seperti biasa.",
    }, { { label = "CLOSE", primary = true } })
end

function NetworkLayer:_confirmRemoveCustom(btn)
    local Tools = require "game.CharacterTools"
    Tools.showReport(self.node, "REMOVE " .. btn.charName:upper() .. "?", {
        btn.charName .. " keluar dari grid (slot " .. btn.slot .. ").",
        "Di asset/Hero/characters.txt namanya kembali jadi \"None\" - satu kata",
        "itu saja, sisanya utuh, dan backup-nya masuk save/backup/.",
        "Folder dan semua filenya tidak disentuh. Restart game kalau",
        "mau ditawarkan lagi oleh detector.",
    }, {
        { label = "REMOVE", fn = function()
            local ok, why = CustomCharacters.remove(btn.charName, btn.slot)
            if ok then self:_rebuildSelect()
            else self:_refusedPanel(btn.charName, why) end
        end },
        { label = "CANCEL", primary = true },
    })
end

function NetworkLayer:_buildGrid()
    self.buttons = {}
    self.pages = {}

    for page = 1, CharacterList.pageCount() do
        local pageNode = ax.Node:create()
        if page > 1 then
            pageNode:setVisible(false)
            pageNode:setPositionY(2000)
        end
        self.node:addChild(pageNode, 5)
        self.pages[page] = pageNode
    end
    for idx0 = 0, #SELECT_LIST - 1 do
        local name = SELECT_LIST[idx0 + 1]

        local seat = NetworkLayer.gridSeat(idx0, W)
        local page, row, col = seat.page, seat.row, seat.col
        local x, y = seat.x, seat.y
        local btn = { charName = name, clickTime = 0, available = true, x = x, y = y,
            page = page, z = -col, slot = idx0 + 1 }

        local spr = Util.sprite("SelectButton/" .. name .. ".png")
        local fallbackCard = false
        if not spr and name ~= "None" then

            spr = Util.sprite("SelectButton/None.png")
            fallbackCard = spr ~= nil
        end
        if spr then
            spr:setAnchorPoint(ax.p(0, 0))
            spr:setPosition(x, y)
            self.pages[page]:addChild(spr, -col)
            btn.node = spr

            if spr.setCascadeOpacityEnabled then
                spr:setCascadeOpacityEnabled(true)
            end
            spr:setPosition(x - 18, y)
            spr:setOpacity(0)
            local within = idx0 % CharacterList.PAGE_SIZE
            spr:runAction(ax.Sequence:create({
                ax.DelayTime:create(0.05 + within * 0.014),
                ax.Spawn:create({
                    easedMoveTo(0.30, ax.p(x, y)),
                    ax.FadeIn:create(0.30),
                }),
            }))
            if fallbackCard then
                local s = spr:getContentSize()
                local lab = Util.bmLabel(name, "asset/Font/1.fnt", 0.24)
                if lab then
                    lab:setAnchorPoint(ax.p(0.5, 0.5))
                    lab:setPosition(s.width / 2, s.height / 2)
                    spr:addChild(lab, 1)
                end
            end
            if name == "None" then

                Util.touchable(spr, function() self:_onEmptySlot(btn) end)
            else

                Util.touchable(spr, function()
                    local held = (os.clock and btn._beganAt)
                        and (os.clock() - btn._beganAt) or 0
                    btn._beganAt = nil
                    if held >= 0.8 then
                        self:_confirmRemoveCustom(btn)
                    else
                        self:_clickButton(btn)
                    end
                end, function()
                    btn._beganAt = os.clock and os.clock() or nil
                end)
            end
        end
        self.buttons[idx0 + 1] = btn
    end

    local frame = ax.DrawNode:create()
    frame:drawSolidRect(ax.p(-3, -3),
        ax.p(NetworkLayer.SELECT_LAYOUT.cardW + 3,
            NetworkLayer.SELECT_LAYOUT.cardH + 3),
        ax.c4f(PERSONA_RED[1], PERSONA_RED[2], PERSONA_RED[3], 1))
    local bFirst = self.buttons[1]
    if bFirst then frame:setPosition(bFirst.x, bFirst.y) end
    self.node:addChild(frame, 4)
    self._focusFrame = frame

    local marker = Util.sprite("1p.png")
    if marker then
        marker:setAnchorPoint(ax.p(0, 0))
        local b0 = self.buttons[1]
        marker:setPosition(b0.x - 2, b0.y - 2)
        self.node:addChild(marker, 500)
        local blink = ax.Blink:create(0.6, 1)
        marker:runAction(ax.RepeatForever:create(blink))
        self.marker = marker
        self._markerBlink = blink
    end
end

-- Builds the selected character preview on the select screen.
function NetworkLayer:_buildPreview(name)
    if self._heroHalf then self._heroHalf:removeFromParent() end
    if self._heroBrush then self._heroBrush:removeFromParent() self._heroBrush = nil end
    if self._heroName then self._heroName:removeFromParent() end

    local nameChanged = (self._previewName ~= name)
    local changed = nameChanged
    local stageX = NetworkLayer.stageX(W)
    local half = Util.sprite("HeroHalf/" .. name .. ".png")
    if half then
        local s = half:getContentSize()
        if s.width > 0 and s.height > 0 then
            local scale = math.min(212 / s.width, 262 / s.height,
                (W * 0.32) / s.width)
            half:setScale(scale)
        end
        half:setAnchorPoint(ax.p(0.5, 0))
        half:setPosition(stageX, NetworkLayer.SELECT_LAYOUT.avatarBottom)
        self.node:addChild(half, 1)
        self._heroHalf = half
        if changed then
            half:setPosition(stageX + 38,
                NetworkLayer.SELECT_LAYOUT.avatarBottom)
            half:setOpacity(0)
            half:runAction(ax.Spawn:create({
                easedMoveTo(0.26, ax.p(stageX,
                    NetworkLayer.SELECT_LAYOUT.avatarBottom)),
                ax.FadeIn:create(0.26),
            }))
        end
    end
    local nm = SelectText.labelFor(name)
    if nm then
        local nameY = NetworkLayer.SELECT_LAYOUT.nameY
        if nm._selectInternalName then
            local brush = SelectText.brushFor(nm, nameChanged)
            if brush then
                local brushY = nameY + (brush._brushLabelHeight or 0) / 2
                    + SelectText.brushYOffset()
                brush:setPosition(stageX, brushY)
                self.node:addChild(brush, 4)
                self._heroBrush = brush
                if changed then
                    brush:setPosition(stageX, brushY - 8)
                    brush:setOpacity(0)
                    brush:runAction(ax.Spawn:create({
                        easedMoveTo(0.24, ax.p(stageX, brushY)),
                        ax.FadeIn:create(0.24),
                    }))
                end
            end
        end
        nm:setAnchorPoint(ax.p(0.5, 0))
        nm:setPosition(stageX, nameY)
        self.node:addChild(nm, 5)
        self._heroName = nm
        if changed then
            nm:setPosition(stageX, nameY - 8)
            nm:setOpacity(0)
            nm:runAction(ax.Spawn:create({
                easedMoveTo(0.24, ax.p(stageX, nameY)),
                ax.FadeIn:create(0.24),
            }))
        end
    end
    self._previewName = name
end

function NetworkLayer:_buildPageMenu()
    self.pageBtns = {}

    local names = {}
    for i = 1, CharacterList.pageCount() do names[i] = "page" .. i end
    if CharacterList.pageCount() > 3 then
        print("[ReEngine] WARNING character list: " .. CharacterList.pageCount()
            .. " pages but page4_on/off.png art does not exist - extra tabs will be missing")
    end

    local tabX = W < 600 and 272 or 296
    for i, nm in ipairs(names) do
        local spr = Util.sprite(nm .. (i == 1 and "_on.png" or "_off.png"))
        if spr then
            spr:setAnchorPoint(ax.p(0, 0.5))
            spr:setPosition(tabX, 214 - (i - 1) * 48)
            self.node:addChild(spr, 10)
            self.pageBtns[i] = spr
            local page = i
            Util.touchable(spr, function() self:_selectPage(page) end)

            spr:setOpacity(0)
            Transitions.fadeIn(spr, 0.32,
                { delay = 0.10 + (i - 1) * 0.06, final = 255 })
        end
    end
end

function NetworkLayer:_selectPage(page)

    if page < 1 or page > CharacterList.pageCount() then return end
    Audio.playEffect(Defines.SELECT_SOUND)
    for i = 1, CharacterList.pageCount() do
        local on = (i == page)
        if self.pageBtns[i] then
            local f = Util.frame(string.format("page%d_%s.png", i, on and "on" or "off"))
            if f then self.pageBtns[i]:setSpriteFrame(f) end
        end
        local pn = self.pages[i]
        if pn then
            pn:setVisible(on)
            pn:setPositionY(on and 0 or 2000)

            if on then
                pn:setPositionX(26)
                pn:runAction(easedMoveTo(Transitions.DUR.page,
                    ax.p(0, 0)))
                Transitions.fadeIn(pn, Transitions.DUR.page)
            else
                pn:setPositionX(0)
            end
        end
    end
end

function NetworkLayer:_buildTeamPanel()

    if self.mode.kind ~= "hardcore" then return end
    local baseX = W < 600 and 330 or 356
    local sel1 = Util.sprite("SelectButton/unknow.png")
    if sel1 then
        sel1:setAnchorPoint(ax.p(0, 0))
        sel1:setPosition(baseX, 14)
        self.node:addChild(sel1, 50)
        self.comSelector1 = sel1
        local s = sel1:getContentSize()
        local label1 = Util.sprite("com_label.png")
        if label1 then
            label1:setAnchorPoint(ax.p(0.5, 0.5))
            label1:setPosition(baseX + s.width / 2, 14 + s.height + 10)
            self.node:addChild(label1, 50)
            self.comLabel1 = label1
        end
        local sel2 = Util.sprite("SelectButton/unknow.png")
        if sel2 then
            sel2:setAnchorPoint(ax.p(0, 0))
            sel2:setPosition(baseX + s.width + 14, 14)
            self.node:addChild(sel2, 50)
            self.comSelector2 = sel2
            if label1 then
                local label2 = Util.sprite("com_label.png")
                if label2 then
                    label2:setAnchorPoint(ax.p(0.5, 0.5))
                    label2:setPosition(baseX + s.width + 14 + s.width / 2,
                        14 + s.height + 10)
                    self.node:addChild(label2, 50)
                    self.comLabel2 = label2
                end
            end
        end
    end
end

function NetworkLayer:_buildTeamRibbons()
    local L = NetworkLayer.SELECT_LAYOUT
    local gridX = W < 600 and 12 or L.gridX
    local ribbonW = 134
    self._teamRibbons = {}
    for i, primary in ipairs({ true, false }) do
        local cx = gridX + ribbonW / 2 + (i - 1) * (ribbonW + 6)
        local ribbon = slantRibbon(self.node, cx, L.ribbonY,
            ribbonW, L.ribbonH, primary, 3)
        ribbon:setPosition(cx - 30, L.ribbonY)
        ribbon:runAction(ax.Sequence:create({
            ax.DelayTime:create(0.16 + (i - 1) * 0.07),
            easedMoveTo(0.32, ax.p(cx, L.ribbonY)),
        }))
        self._teamRibbons[i] = { ribbon = ribbon, cx = cx,
            label = nil, text = nil }
    end
    self:_refreshTeamRibbons()
end

function NetworkLayer:_refreshTeamRibbons()
    if not self._teamRibbons then return end
    local sizeL, sizeR = Defines.teamSizes(self.mode)
    if self.mode.kind == "hardcore" then sizeL, sizeR = 1, 2 end
    if Defines.isTester(self.mode) then sizeL, sizeR = 1, 1 end
    local left = {}
    for _, n in ipairs(self._playerPicks or {}) do left[#left + 1] = n end
    if #left == 0 and self._playerSelect then left[1] = self._playerSelect end
    local right = {}
    for _, n in ipairs(self._cpuPicks or {}) do right[#right + 1] = n end
    if #right == 0 and self._com1Select then right[#right + 1] = self._com1Select end
    if #right == 0 and self._com2Select then right[#right + 1] = self._com2Select end
    if #right == 1 and self._com2Select
        and right[1] ~= self._com2Select then
        right[#right + 1] = self._com2Select
    end
    local function sideText(tag, picks, size)
        local parts = {}
        for i = 1, size do parts[i] = picks[i] or "?" end
        return tag .. "  " .. table.concat(parts, " - ")
    end
    local leftTag = self.mode.kind == "autoplay" and "COM" or "P1"
    local texts = { sideText(leftTag, left, sizeL),
        sideText("COM", right, sizeR) }
    self._teamRibbonTexts = texts
    for i, text in ipairs(texts) do
        local slot = self._teamRibbons[i]
        if slot and slot.text ~= text then
            if slot.label then slot.label:removeFromParent() end
            local size = #text > 24 and 8.5 or (#text > 18 and 9.5 or 11)
            local label = Util.label(text, size,
                ax.c4b(255, 255, 255, 255))
            if label then
                label:setAnchorPoint(ax.p(0.5, 0.5))
                label:setPosition(slot.cx,
                    NetworkLayer.SELECT_LAYOUT.ribbonY)
                self.node:addChild(label, 4)
                slot.label = label
                Transitions.fadeIn(label, 0.22)
            end
            slot.text = text
        end
    end
end

function NetworkLayer:_confirmSlash()
    -- No travelling red line on character confirm.
    Transitions.confirmPulse(self.node)
end

function NetworkLayer:_tip(text)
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

function NetworkLayer:_setMarker(btn, cpuPhase)
    if not self.marker then return end

    do

        local pageNode = self.pages[btn.page]
        local pageX = 0
        if pageNode then pageX = (pageNode:getPosition()) end
        local focusBtn = cpuPhase and self._cpuFocusBtn or self._focusBtn
        local tx, ty = btn.x, btn.y
        if focusBtn == btn and btn.node then
            local s = btn.node:getContentSize()
            tx = tx - s.width * 0.075
            ty = ty - s.height * 0.075
        end
        self.marker:setPosition(tx + pageX - 2, ty - 2)
        self.marker:stopActionByTag(1101)
        local sc = ax.ScaleTo:create(0.12, 1.15)
        sc:setTag(1101)
        self.marker:runAction(sc)
        if cpuPhase then

            self.marker:setColor(ax.c3b(255, 60, 60))
        else
            self.marker:setColor(ax.c3b(255, 255, 255))
        end
        self.marker:setVisible(true)
    end
end

function NetworkLayer:_greyButton(btn)
    if not btn.node then return end
    local grey = Util.sprite("SelectButton/Black.png")
    if grey then
        grey:setAnchorPoint(ax.p(0.5, 0.5))
        grey:setPosition(17, 32)
        btn.node:addChild(grey, 10)
    end
    if btn.node:getParent() then
        btn.node:getParent():reorderChild(btn.node, 500)
    end
end

function NetworkLayer:_focusCard(btn, cpuPhase)
    local btnKey = cpuPhase and "_cpuFocusBtn" or "_focusBtn"
    local baseKey = cpuPhase and "_cpuFocusBase" or "_focusBase"
    local prev, base = self[btnKey], self[baseKey]
    if prev == btn then return end
    if prev and prev.node and base then
        prev.node:stopAllActions()
        prev.node:setScale(1.0)
        prev.node:setPosition(base.x, base.y)
        local parent = prev.node:getParent()
        if parent then parent:reorderChild(prev.node, base.z) end
    end
    self[btnKey], self[baseKey] = nil, nil
    if btn and self._focusFrame then
        self._focusFrame:stopAllActions()
        self._focusFrame:runAction(easedMoveTo(0.14,
            ax.p(btn.x, btn.y)))
    end
    if btn and btn.node then
        local s = btn.node:getContentSize()
        self[btnKey] = btn
        self[baseKey] = { x = btn.x, y = btn.y, z = btn.z }
        local parent = btn.node:getParent()
        if parent then parent:reorderChild(btn.node, 400) end
        btn.node:runAction(ax.Spawn:create({
            ax.ScaleTo:create(0.12, 1.15),
            ax.MoveTo:create(0.12, ax.p(btn.x - s.width * 0.075,
                btn.y - s.height * 0.075)),
        }))
    end
end

local CPU_ENTER_TAG = 1102

function NetworkLayer:_buildCpuPreview(name)

    if self._cpuFocusName == name
        and (self._cpuHalf or self._cpuName) then return end
    if self._cpuHalf then self._cpuHalf:removeFromParent() self._cpuHalf = nil end
    if self._cpuBrush then self._cpuBrush:removeFromParent() self._cpuBrush = nil end
    if self._cpuName then self._cpuName:removeFromParent() self._cpuName = nil end
    for _, node in ipairs({ self._heroHalf, self._heroName,
            self._heroBrush }) do
        if node then node:setVisible(false) end
    end
    local changed = (self._cpuFocusName ~= name)
    self._cpuSeats = {}
    local stageX = NetworkLayer.stageX(W)
    local function arrive(node, x, y, fromX, fromY)
        self._cpuSeats[#self._cpuSeats + 1] = { node = node, x = x, y = y }
        node:setPosition(x, y)
        if changed then
            node:setPosition(fromX, fromY)
            node:setOpacity(0)
            local enter = ax.Spawn:create({
                easedMoveTo(0.24, ax.p(x, y)),
                ax.FadeIn:create(0.24),
            })
            enter:setTag(CPU_ENTER_TAG)
            node:runAction(enter)
        end
    end
    local half = Util.sprite("HeroHalf/" .. name .. ".png")
    if half then
        local s = half:getContentSize()
        if s.width > 0 and s.height > 0 then
            half:setScale(math.min(212 / s.width, 262 / s.height,
                (W * 0.32) / s.width))
        end
        half:setFlippedX(true)
        half:setAnchorPoint(ax.p(0.5, 0))
        self.node:addChild(half, 1)
        self._cpuHalf = half
        arrive(half, stageX, NetworkLayer.SELECT_LAYOUT.avatarBottom,
            stageX + 38, NetworkLayer.SELECT_LAYOUT.avatarBottom)
    end
    local nm = SelectText.labelFor(name)
    if nm then
        local nameY = NetworkLayer.SELECT_LAYOUT.nameY
        nm:setAnchorPoint(ax.p(0.5, 0))
        if nm._selectInternalName then
            local brush = SelectText.brushFor(nm, changed)
            if brush then
                local brushY = nameY + (brush._brushLabelHeight or 0) / 2
                    + SelectText.brushYOffset()
                self.node:addChild(brush, 3)
                self._cpuBrush = brush
                arrive(brush, stageX, brushY, stageX, brushY - 8)
            end
        end
        self.node:addChild(nm, 4)
        self._cpuName = nm
        arrive(nm, stageX, nameY, stageX, nameY - 8)
    end
    self._cpuFocusName = name
end

function NetworkLayer:_shiftGridForCpu()

    if self._gridShifted then return end
    self._gridShifted = true
    self._gridShiftX = 0
    self._pageSliding = false
end

function NetworkLayer:_setSelectedSingle(btn, name)
    local kind = self.mode.kind
    if not self._cpuPhase then
        self:_focusCard(btn, false)
        self:_buildPreview(name)
        self:_setMarker(btn, false)
        if btn.clickTime >= 2 then
            self._playerSelect = name
            if kind == "vs" or kind == "autoplay" then self._playerPicks[1] = name end
            self._cpuPhase = true
            self._phase = "cpu"
            self:_setMarker(btn, true)
        end
    else
        if name == self._playerSelect then return end
        self:_buildCpuPreview(name)
        self:_focusCard(btn, true)
        self:_setMarker(btn, true)
        self:_shiftGridForCpu()
        if btn.clickTime >= 2 then
            self._cpuSelect = name
            self._cpuPicks[1] = name
            self._phase = "done"
            if self.marker then
                self.marker:removeFromParent()
                self.marker = nil
            end
        end
    end
end

function NetworkLayer:_clickButton(btn)
    local name = btn.charName
    if name == "None" then return end
    if self._phase == "done" then return end
    if self._pageSliding then return end
    if not btn.available then return end
    Audio.stopAllEffects()

    for _, other in ipairs(self.buttons) do
        if other ~= btn and other.charName ~= name then
            other.clickTime = 0
        end
    end
    if btn.clickTime == 0 then
        if KTools.isVoice() then
            Audio.playEffect("asset/Audio/Intro/" .. name .. ".mp3")
        end
        Audio.playEffect(Defines.SELECT_SOUND)
    elseif btn.clickTime == 1 then
        Audio.playEffect("asset/Audio/Menu/confirm2.ogg")
        btn.available = false
        self:_greyButton(btn)
    end
    local locking = btn.clickTime == 1
    btn.clickTime = btn.clickTime + 1
    self:_setSelected(btn, name)
    if locking then self:_confirmSlash() end
    self:_refreshTeamRibbons()
end

function NetworkLayer:_setSelected(btn, name)
    self._selectHero = name
    if self._singlePick then
        self:_setSelectedSingle(btn, name)
        return
    end
    local cpuPhase = (self._phase == "com1" or self._phase == "com2" or self._phase == "cpu")
    local kind = self.mode.kind

    self:_focusCard(btn, cpuPhase)
    self:_setMarker(btn, cpuPhase)
    if kind == "hardcore" then
        self:_setSelectedHardcore(btn, name)
    elseif kind == "vs" or kind == "autoplay" then
        self:_setSelectedVs(btn, name)
    elseif kind == "training" then
        self:_buildPreview(name)
        if btn.clickTime >= 2 then
            self._playerSelect = name
            self._phase = "done"
            if self.marker then self.marker:removeFromParent() self.marker = nil end
        end
    elseif kind == "testing" then
        self:_buildPreview(name)
        if btn.clickTime >= 2 then
            if self._phase == "player" then
                self._playerSelect = name
                self._phase = "cpu"
                self:_setMarker(btn, true)
            elseif self._phase == "cpu" then
                self._cpuPicks[1] = name
                self._phase = "done"
                if self.marker then self.marker:removeFromParent() self.marker = nil end
            end
        end
    end
end

function NetworkLayer:_setSelectedHardcore(btn, name)
    if self._phase == "player" then
        self:_buildPreview(name)
        if btn.clickTime >= 2 then
            self._playerSelect = name
            self._phase = "com1"
            if self.comLabel1 then
                local fade = ax.FadeOut:create(1.0)
                self.comLabel1:runAction(ax.RepeatForever:create(ax.Sequence:create({ fade, fade:reverse() })))
            end
        end
    elseif self._phase == "com1" then
        self:_buildCpuPreview(name)
        if self.comSelector1 then
            local f = Util.frame(name .. "_small.png")
            if f then self.comSelector1:setSpriteFrame(f) end
        end
        if btn.clickTime >= 2 then
            self._com1Select = name
            self._phase = "com2"
            if self.comLabel1 then
                self.comLabel1:stopAllActions()
                self.comLabel1:setOpacity(255)
                local f = Util.frame("com_label2.png")
                if f then self.comLabel1:setSpriteFrame(f) end
            end
            if self.comLabel2 then
                local fade = ax.FadeOut:create(1.0)
                self.comLabel2:runAction(ax.RepeatForever:create(ax.Sequence:create({ fade, fade:reverse() })))
            end
        end
    elseif self._phase == "com2" then
        self:_buildCpuPreview(name)
        if self.comSelector2 then
            local f = Util.frame(name .. "_small.png")
            if f then self.comSelector2:setSpriteFrame(f) end
        end
        if btn.clickTime >= 2 then
            self._com2Select = name
            self._phase = "done"
            if self.comLabel2 then
                self.comLabel2:stopAllActions()
                self.comLabel2:setOpacity(255)
            end
            if self.marker then self.marker:removeFromParent() self.marker = nil end
        end
    end
end

function NetworkLayer:_setSelectedVs(btn, name)
    local sizeL, sizeR = Defines.teamSizes(self.mode)
    if self._phase == "player" then
        self:_buildPreview(name)
        if btn.clickTime >= 2 then
            self._playerPicks[#self._playerPicks + 1] = name
            if #self._playerPicks == 1 then
                self._playerSelect = name
            end
            if #self._playerPicks >= sizeL then
                self._phase = "cpu"
                self:_setMarker(btn, true)
            end
        end
    elseif self._phase == "cpu" then

        self:_buildCpuPreview(name)
        if btn.clickTime >= 2 then
            self._cpuPicks[#self._cpuPicks + 1] = name
            if #self._cpuPicks >= sizeR then
                self._phase = "done"
                if self.marker then self.marker:removeFromParent() self.marker = nil end
            end
        end
    end
end

function NetworkLayer:onGameStart()
    if self.isStart then return end
    local kind = self.mode.kind
    local heros = {}
    local function push(character, role, group)
        heros[#heros + 1] = { character = character, role = role, group = group }
    end
    if kind == "hardcore" then
        if not self:_composeOriginal(push) then return end
    elseif kind == "vs" or kind == "autoplay" then
        local sizeL, sizeR = Defines.teamSizes(self.mode)

        local group = (Util.random(2) > 0) and "Konoha" or "Akatsuki"
        local enemy = (group == "Konoha") and "Akatsuki" or "Konoha"
        local used = {}
        for _, name in ipairs(self._playerPicks) do used[#used + 1] = name end
        for _, name in ipairs(self._cpuPicks) do used[#used + 1] = name end
        local drawnFirst = nil
        self._isRandomChar = false
        if #self._playerPicks == 0 then
            drawnFirst = drawRandomPlayer(used)
            if drawnFirst then
                used[#used + 1] = drawnFirst
                self._isRandomChar = (kind == "vs")
            end
        end
        for i = 1, sizeL do
            local name = self._playerPicks[i]
                or (i == 1 and drawnFirst or nil)
            if not name then
                name = drawWithoutRepeat(HERO_LIST, used)
                if name then used[#used + 1] = name end
            end

            if name then
                push(name, (kind == "autoplay") and "Com"
                    or (i == 1 and "Player" or "Com"), group)
            end
        end
        for i = 1, sizeR do
            local name = self._cpuPicks[i]
            if not name then
                name = drawWithoutRepeat(HERO_LIST, used)
                if name then used[#used + 1] = name end
            end
            if name then push(name, "Com", enemy) end
        end
    elseif kind == "training" or kind == "testing" then

        self._isRandomChar = false
        local playerChar = self._playerSelect
            or drawRandomPlayer(self._cpuPicks)
        if not playerChar then return end
        local enemy = (kind == "testing" and self._cpuPicks[1])
            or drawWithoutRepeat(HERO_LIST, { playerChar })
        push(playerChar, "Player", "Konoha")
        push(enemy, "Com", "Akatsuki")
    end

    self.isStart = true
    self._pendingHeros = heros
    self:_showMapSelect(
        function() self:_startPending() end,
        function()
            self.isStart = false
            self._pendingHeros = nil
        end)
end

local STAGE_TITLE_ANGLE = -7
NetworkLayer.STAGE_TITLE_ANGLE = STAGE_TITLE_ANGLE

function NetworkLayer:_showMapSelect(onChosen, onBack, instant)
    local overlay = ax.Node:create()
    overlay:setPosition(0, 0)

    self.node:addChild(overlay, 950)
    self._mapOverlay = overlay
    self._mapChosen = false
    self._mapLastTap = nil
    self._mapRoulette = nil

    self._mapOnChosen = onChosen
    self._mapOnBack = onBack

    local dim = ax.LayerColor:create(ax.c4b(0, 0, 0, 190))
    dim:setContentSize(ax.size(W, H))
    overlay:addChild(dim, 0)
    Util.touchable(dim, function() end)

    local bg = Util.imageSprite("blue_bg.png") or Util.sprite("blue_bg.png")
    if bg then
        local s = bg:getContentSize()
        if s.width > 0 and s.height > 0 then
            bg:setScale(math.max(W / s.width, H / s.height))
            bg:setPosition(W / 2, H / 2)
        end
        overlay:addChild(bg, 1)
    end

    local shade = ax.LayerColor:create(ax.c4b(6, 8, 18, 84))
    shade:setContentSize(ax.size(W, H))
    overlay:addChild(shade, 1)

    local maps = MapNames.apply(Util.scanMaps(true))
    self._mapScan = maps

    local tester = Defines.isTester(self.mode)
    local stageMode = tester and MugenStage.testingMode() or nil
    self._testingStageMode = stageMode
    self._mapCards = {}
    local function plainCard(i, e)
        self._mapCards[#self._mapCards + 1] =
            { mapIndex = i, label = e.label, stem = e.stem }
    end
    if tester and stageMode == "mugen" then
        for i, e in ipairs(maps) do
            if Defines.TESTER_ONLY_MAP_STEMS[e.stem] then
                plainCard(i, e)
            end
        end
        for _, e in ipairs(MugenStage.scan()) do
            self._mapCards[#self._mapCards + 1] = {
                label = e.label, stem = e.key, mugen = e,
            }
        end
    else
        for i, e in ipairs(maps) do
            if not Defines.TESTER_ONLY_MAP_STEMS[e.stem] then
                plainCard(i, e)
            end
        end
    end
    for seat, card in ipairs(self._mapCards) do
        card.seat = seat
        if card.mugen then card.mapIndex = seat end
    end
    print(string.format(
        "[ReEngine] Select Stage mode=%s daftar=%s (%d kartu)",
        tostring(self.mode and self.mode.kind),
        tester and (stageMode == "mugen" and "MUGEN" or "SENKI")
            or "SENKI (tanpa MUGEN/map 6)",
        #self._mapCards))
    self._mapPage = 1
    self._mapSelected = nil

    local pic, thumb = MapThumbs.PREVIEW, MapThumbs.THUMB
    local prevW = math.min(pic.w, W - 24)
    local prevH = pic.h * prevW / pic.w
    local prevX, prevY = (W - prevW) / 2, H - prevH
    local ribbonCy = prevY - 1
    local gridTop = ribbonCy - 15
    local gap = 3
    local cols = math.max(1,
        math.floor((W - 52 + gap) / (thumb.w + gap)))
    local rows = math.max(1,
        math.floor((gridTop - 28 + gap) / (thumb.h + gap)))
    local perPage = cols * rows
    local gridW = cols * thumb.w + (cols - 1) * gap
    local gridX = (W - gridW) / 2
    local pageCount = math.max(1, math.ceil(#self._mapCards / perPage))
    self._mapPerPage = perPage
    self._mapLayout = {
        preview = { x = prevX, y = prevY, w = prevW, h = prevH },
        ribbonCy = ribbonCy, gridX = gridX, gridTop = gridTop,
        cols = cols, rows = rows, perPage = perPage,
        pageCount = pageCount, gap = gap,
        thumbW = thumb.w, thumbH = thumb.h,
    }

    local previewNode = ax.Node:create()
    previewNode:setPosition(prevX, prevY)
    previewNode:setContentSize(ax.size(prevW, prevH))
    overlay:addChild(previewNode, 2)
    self._mapPreview = previewNode

    -- Storm two-line title ("Select" over shifted "Stage"),
    -- normalised in TitleText so a one-line titles.txt entry
    -- on the device still stacks.
    local title = TitleText.stackedTitle("selectStage", 36)
    local titleNodes = {}

    local function seatTitle(node, dx, dy)
        local w = node:getContentSize().width
            * math.abs(node.getScaleX and node:getScaleX() or 1)
        local rise = math.sin(-STAGE_TITLE_ANGLE * math.pi / 180) * w
        node:setAnchorPoint(ax.p(0, 1))
        node:setRotation(STAGE_TITLE_ANGLE)
        node:setPosition(18 + dx, H - 6 - rise + dy)
    end
    if title then
        -- Stacked Storm-style title: dark copy, then red copy.
        for _, d in ipairs({ { 5, -5, { 10, 12, 24, 235 } },
                { 2.5, -2.5, { 210, 18, 38, 235 } } }) do
            local shadow = TitleText.stackedTitle("selectStage", 36,
                d[3])
            if shadow then
                seatTitle(shadow, d[1], d[2])
                overlay:addChild(shadow, 5)
                titleNodes[#titleNodes + 1] = shadow
            end
        end
        seatTitle(title, 0, 0)
        overlay:addChild(title, 6)
        titleNodes[#titleNodes + 1] = title
    else
        title = Util.bmLabel(TitleText.stackedText("selectStage")
            :gsub("%s+", " "), "asset/Font/1.fnt", 0.55)
        if title then
            seatTitle(title, 0, -2)
            overlay:addChild(title, 6)
            titleNodes[#titleNodes + 1] = title
        end
    end
    self._mapTitle = title

    self._mapTitleNodes = titleNodes

    local rule = ax.DrawNode:create()
    rule:drawSolidRect(ax.p(12, ribbonCy - 9), ax.p(W - 12, ribbonCy + 9),
        ax.c4f(0.85, 0.70, 0.33, 0.16))
    rule:drawSolidRect(ax.p(12, ribbonCy + 8.5), ax.p(W - 12, ribbonCy + 9.5),
        ax.c4f(0.90, 0.76, 0.40, 0.55))
    rule:drawSolidRect(ax.p(12, ribbonCy - 9.5), ax.p(W - 12, ribbonCy - 8.5),
        ax.c4f(0.90, 0.76, 0.40, 0.55))
    overlay:addChild(rule, 3)
    self._mapRule = rule

    local ribbonW = math.min(344, math.max(268, W * 0.47))
    local ribbon = ax.Node:create()
    ribbon:setAnchorPoint(ax.p(0.5, 0.5))
    ribbon:setContentSize(ax.size(ribbonW, 30))
    ribbon:setPosition(W / 2, ribbonCy)
    overlay:addChild(ribbon, 5)
    self._mapNameBand = ribbon
    do
        local rel = Paths.get("Panel", "stage_ribbon.png")
        local probe = Util.fileExists(rel) and Util.imageSprite(rel) or nil
        if probe and probe:getContentSize().width > 0 then

            local ss = probe:getContentSize().width / 168
            local pieces = {
                { 0, 36, 0, 36 },
                { 36, 132, 36, ribbonW - 36 },
                { 132, 168, ribbonW - 36, ribbonW },
            }
            for _, q in ipairs(pieces) do
                local spr = Util.imageSprite(rel)
                if spr then
                    spr:setTextureRect(ax.rect(q[1] * ss, 0,
                        (q[2] - q[1]) * ss, 30 * ss))
                    spr:setAnchorPoint(ax.p(0, 0))
                    spr:setScaleX((q[4] - q[3]) / ((q[2] - q[1]) * ss))
                    spr:setScaleY(1 / ss)
                    spr:setPosition(q[3], 0)
                    ribbon:addChild(spr, 0)
                end
            end
        else
            local gold = ModernUI.shape("button_primary", ribbonW, 22)
            gold:setPosition(0, 4)
            ribbon:addChild(gold, 0)
        end
    end

    local function nameLabel(text)
        local lab = MapNames.label(text, 0.42, ribbonW - 84,
            ax.c4b(58, 42, 18, 255))
        if lab then
            lab:setAnchorPoint(ax.p(0.5, 0.5))
            lab:setPosition(ribbonW / 2, 15)
        end
        return lab
    end

    local function showPreview(choice)

        local oldPic = self._mapPreviewPicture
        self._mapPreviewPicture = nil
        if choice and (choice.mugen
                or (choice.mapIndex >= 1 and maps[choice.mapIndex])) then
            local entry = choice.mugen
                and { stem = choice.stem,
                      mugenDef = choice.mugen.def }
                or maps[choice.mapIndex]
            local picNode = MapThumbs.picture(entry, maps, "preview")
            picNode:setScale(prevW / pic.w)
            previewNode:addChild(picNode, 1)
            self._mapPreviewPicture = picNode

            if oldPic and not self._mapRoulette then
                local leaving = oldPic
                Transitions.fadeIn(picNode, Transitions.DUR.preview,
                    { onDone = function() leaving:removeFromParent() end })
                oldPic = nil
            end
        end
        if oldPic then oldPic:removeFromParent() end
        if self._mapPreviewName then
            self._mapPreviewName:removeFromParent()
            self._mapPreviewName = nil
        end
        self._mapPreviewNameText = choice and choice.label or nil
        if choice then
            local lab = nameLabel(choice.label)
            if lab then
                ribbon:addChild(lab, 1)
                self._mapPreviewName = lab
                if not self._mapRoulette and not instant then
                    Transitions.fadeIn(lab, Transitions.DUR.preview)
                end
            end
        end
    end
    self._mapShowPreview = showPreview

    local cardsNode = ax.Node:create()
    overlay:addChild(cardsNode, 2)

    local function selectionFrame()
        local rel = Paths.get("Panel", "stage_frame.png")
        local spr = Util.fileExists(rel) and Util.imageSprite(rel) or nil
        if spr then
            local s = spr:getContentSize()
            if s.width > 0 and s.height > 0 then
                spr:setScaleX((thumb.w + 8) / s.width)
                spr:setScaleY((thumb.h + 8) / s.height)
            end
            spr:setAnchorPoint(ax.p(0, 0))
            spr:setPosition(-4, -4)
            return spr
        end
        local f = ModernUI.frame(thumb.w, thumb.h)
        f:setPosition(0, 0)
        return f
    end

    local pageLabel
    local function buildPage()
        cardsNode:removeAllChildren()
        self._mapFrames = {}

        self._mapVisibleCards = {}
        for slot = 1, perPage do
            local choice = self._mapCards[
                (self._mapPage - 1) * perPage + slot]
            if choice then

                local col = (slot - 1) % cols
                local row = math.floor((slot - 1) / cols)
                local x = gridX + col * (thumb.w + gap)
                local y = gridTop - row * (thumb.h + gap) - thumb.h
                local mapNumber = choice.seat

                local card = ax.Node:create()
                card:setPosition(x, y)
                card:setAnchorPoint(ax.p(0, 0))
                card:setContentSize(ax.size(thumb.w, thumb.h))
                cardsNode:addChild(card, 2)
                choice.node = card
                choice.slot = slot
                self._mapVisibleCards[#self._mapVisibleCards + 1] = {
                    choice = choice, node = card,
                    slot = slot, col = col, row = row,
                }
                if choice.mugen
                    or (mapNumber >= 1 and maps[mapNumber]) then
                    local entry = choice.mugen
                        and { stem = choice.stem,
                              mugenDef = choice.mugen.def }
                        or maps[mapNumber]
                    local picNode = MapThumbs.picture(
                        entry, maps, "thumb")
                    card:addChild(picNode, 0)
                    choice.picture = picNode
                end
                local frame = selectionFrame()
                frame:setVisible(false)
                card:addChild(frame, 3)
                self._mapFrames[slot] = frame

                local mn, sl = mapNumber, slot
                Util.touchable(card, function()
                    if self._mapChosen or self._mapRoulette then return end
                    local now = os.clock and os.clock() or 0
                    local last = self._mapLastTap
                    if last and last.map == mn
                        and now - last.at <= 0.45 then
                        self._mapLastTap = nil
                        self:_confirmMap(onChosen)
                        return
                    end
                    self._mapLastTap = { map = mn, at = now }
                    self:_selectMap(mn, sl)
                end)
            end
        end

        self._mapLastTap = nil
        if pageLabel then
            pageLabel:setString(string.format("%d / %d",
                self._mapPage, pageCount))
        end

        if self._mapRoulette then return end
        local first = self._mapCards[(self._mapPage - 1) * perPage + 1]
        showPreview(first)
        self._mapSelected = first and first.seat or nil
        local firstFrame = self._mapFrames[1]
        if firstFrame then firstFrame:setVisible(true) end
        if not instant then
            Transitions.fadeIn(cardsNode, Transitions.DUR.page)
        end
    end

    self._mapRebuildPage = buildPage
    buildPage()

    self._mapArrows = {}
    self._mapPageLabel = nil
    if pageCount > 1 then

        local gridCy = gridTop - (rows * thumb.h + (rows - 1) * gap) / 2
        local function pageArrow(cx, delta, flip)
            local holder = ax.Node:create()
            holder:setAnchorPoint(ax.p(0.5, 0.5))
            holder:setPosition(cx, gridCy)
            holder:setContentSize(ax.size(34, 44))
            overlay:addChild(holder, 5)
            self._mapArrows[#self._mapArrows + 1] = holder
            local rel = Paths.get("Panel", "stage_arrow.png")
            local spr = Util.fileExists(rel)
                and Util.imageSprite(rel) or nil
            if spr then
                local s = spr:getContentSize()
                if s.width > 0 then spr:setScale(24 / s.width) end
                spr:setFlippedX(flip and true or false)
                spr:setAnchorPoint(ax.p(0.5, 0.5))
                spr:setPosition(17, 22)
                holder:addChild(spr, 0)
            else
                local lab = Util.bmLabel(flip and "<" or ">",
                    "asset/Font/1.fnt", 0.6)
                if lab then
                    lab:setAnchorPoint(ax.p(0.5, 0.5))
                    lab:setPosition(17, 22)
                    holder:addChild(lab, 0)
                end
            end
            Util.touchable(holder, function()
                if self._mapChosen or self._mapRoulette then return end
                Audio.playEffect("asset/Audio/Menu/chang_btn.ogg")
                self._mapPage = self._mapPage + delta
                if self._mapPage < 1 then self._mapPage = pageCount end
                if self._mapPage > pageCount then self._mapPage = 1 end
                buildPage()
            end)
            return holder
        end
        pageArrow(gridX / 2, -1, true)
        pageArrow(W - gridX / 2, 1, false)
        pageLabel = Util.bmLabel("1 / " .. pageCount, "asset/Font/1.fnt", 0.3)
        if pageLabel then
            pageLabel:setAnchorPoint(ax.p(0, 0.5))
            pageLabel:setPosition(14, 14)
            overlay:addChild(pageLabel, 5)
        end
        self._mapPageLabel = pageLabel
    end

    local widths = { 86, 94, 86 }
    local barX = W - 10 - (widths[1] + widths[2] + widths[3] + 12)
    local function command(i, text, onTap, opts)
        local x = barX
        for j = 1, i - 1 do x = x + widths[j] + 6 end
        opts = opts or {}
        opts.scale = 0.28
        return ModernUI.button(overlay, x + widths[i] / 2, 14,
            widths[i], 22, text, function()

                if self._mapChosen or self._mapRoulette then return end
                onTap()
            end, opts)
    end
    self._mapRandomBtn = command(1, "RANDOM", function()
        self:_drawRandomMap(onChosen)
    end)
    self._mapConfirmBtn = command(2, "CONFIRM", function()
        self:_confirmMap(onChosen)
    end, { primary = true })
    self._mapBackBtn = command(3, "RETURN", function()
        self._mapChosen = true
        Audio.playEffect("asset/Audio/Menu/cancel.ogg")

        if self._mapOverlay == overlay then self._mapOverlay = nil end
        Transitions.dismiss(overlay, Transitions.DUR.overlayOut, onBack)
    end)

    self._testingModeBtns = nil
    if self._testingStageMode then
        local cur = self._testingStageMode
        local function modeBtn(cx, w, text, mode)
            return ModernUI.button(overlay, cx, 14, w, 22, text,
                function()
                    if self._mapChosen or self._mapRoulette then
                        return
                    end
                    if mode == cur then return end
                    Audio.playEffect(
                        "asset/Audio/Menu/chang_btn.ogg")
                    MugenStage.setTestingMode(mode)
                    overlay:removeFromParent()
                    if self._mapOverlay == overlay then
                        self._mapOverlay = nil
                    end
                    self:_showMapSelect(onChosen, onBack, true)
                end, { primary = mode == cur, scale = 0.28 })
        end

        self._testingModeBtns = {
            mugen = modeBtn(54, 88, "MUGEN", "mugen"),
            senki = modeBtn(148, 88, "SENKI", "senki"),
        }
        self._testingModeBtns.mugen._modeText = "MUGEN"
        self._testingModeBtns.senki._modeText = "SENKI"
        if pageLabel then pageLabel:setPosition(204, 14) end
        if #self._mapCards == 0 then

            local msg = Util.bmLabel(
                "Tidak ada stage MUGEN di asset/Maps/mugen",
                "asset/Font/1.fnt", 0.34)
            if msg then
                msg:setAnchorPoint(ax.p(0.5, 0.5))
                msg:setPosition(W / 2, gridTop - 40)
                overlay:addChild(msg, 5)
            end
            print("[ReEngine] WARNING Tester MUGEN:"
                .. " tidak ada stage MUGEN, daftar kosong")
        end
    end

    if not instant then
        Transitions.fadeIn(overlay, Transitions.DUR.overlayIn)
        local pieces = {}
        for _, n in ipairs(titleNodes) do pieces[#pieces + 1] = n end
        pieces[#pieces + 1] = rule
        pieces[#pieces + 1] = ribbon
        if self._mapConfirmBtn then
            pieces[#pieces + 1] = self._mapConfirmBtn end
        if self._mapBackBtn then
            pieces[#pieces + 1] = self._mapBackBtn end
        Transitions.staggerIn(pieces)
    end
end

function NetworkLayer:_selectMap(mapNumber, slot)
    if self._mapChosen or self._mapRoulette then return end
    self:_focusMap(mapNumber, slot)
end

function NetworkLayer:_focusMap(mapNumber, slot)

    slot = slot or ((mapNumber - 1) % (self._mapPerPage or 6)) + 1
    for _, f in ipairs(self._mapFrames or {}) do f:setVisible(false) end
    local frame = self._mapFrames and self._mapFrames[slot] or nil
    if frame then frame:setVisible(true) end
    local choice = nil
    for _, c in ipairs(self._mapCards or {}) do
        if c.seat == mapNumber then choice = c break end
    end
    if choice and self._mapShowPreview then self._mapShowPreview(choice) end
    self._mapSelected = mapNumber
    Audio.playEffect("asset/Audio/Menu/chang_btn.ogg")
end

local ROULETTE = {
    total = 3.0,
    landAt = 2.82,
    first = 0.06,
    growth = 1.12,
}
NetworkLayer.ROULETTE = ROULETTE

function NetworkLayer:_drawRandomMap(onChosen)
    if self._mapChosen or self._mapRoulette then return end
    if not self._mapOverlay then return end
    onChosen = onChosen or self._mapOnChosen
    local n = #(self._mapCards or {})
    local pool = {}
    for i = 1, n do
        if not (self._isHardCoreMode and n > 1 and i == 1) then
            pool[#pool + 1] = i
        end
    end
    if #pool == 0 then return end
    self._mapLastTap = nil
    local perPage = self._mapPerPage or 6
    local function show(mapNumber)
        local page = math.ceil(mapNumber / perPage)
        if page ~= self._mapPage then
            self._mapPage = page
            if self._mapRebuildPage then self._mapRebuildPage() end
        end
        self:_focusMap(mapNumber)
    end
    if #pool == 1 then
        if self._mapSelected ~= pool[1]
            or math.ceil(pool[1] / perPage) ~= self._mapPage then
            show(pool[1])
        end
        self:_confirmMap(onChosen)
        return
    end

    local final = pool[math.random(#pool)]

    local intervals, sum, step = {}, 0, ROULETTE.first
    while sum + step < ROULETTE.landAt do
        intervals[#intervals + 1] = step
        sum = sum + step
        step = step * ROULETTE.growth
    end
    local function pickExcept(a, b)
        local avail = {}
        for _, m in ipairs(pool) do
            if m ~= a and m ~= b then avail[#avail + 1] = m end
        end
        return avail[math.random(#avail)]
    end
    local steps, at = {}, 0
    for i, iv in ipairs(intervals) do
        at = at + iv * ROULETTE.landAt / sum
        steps[i] = { at = at }
    end
    steps[#steps].map = final
    for i = #steps - 1, 1, -1 do
        steps[i].map = pickExcept(steps[i + 1].map)
    end
    if steps[1].map == self._mapSelected then

        if #pool > 2 then
            steps[1].map = pickExcept(steps[2].map, self._mapSelected)
        else
            table.remove(steps, 1)
        end
    end

    local state = { t = 0, index = 1, steps = steps, final = final,
        pool = pool, done = false, shown = {} }
    self._mapRoulette = state

    local ticker = ax.Node:create()
    self._mapOverlay:addChild(ticker)
    state.ticker = ticker
    ticker:scheduleUpdateWithPriorityLua(function(dt)
        if state.done then return end
        state.t = state.t + (dt or 0)
        local due = nil
        while state.index <= #steps
            and state.t >= steps[state.index].at do
            due = steps[state.index]
            state.index = state.index + 1
        end
        if due then
            show(due.map)
            state.shown[#state.shown + 1] =
                { at = due.at, t = state.t, map = due.map }
        end
        if state.t >= ROULETTE.total then
            state.done = true
            state.t = ROULETTE.total
            self._mapRoulette = nil
            self._mapRouletteLast = state
            ticker:removeFromParent()
            self:_confirmMap(onChosen)
        end
    end, 0)
end

local CONFIRM_ANIM = {
    total = 1.00,
    popTime = 0.10,
    popScale = 1.08,
    arrowsOut = 0.10,
    buttonsFrom = 0.05, buttonsTo = 0.30, buttonsDrop = 34,
    cardsFrom = 0.08,
    cardTime = 0.32,
    staggerCol = 0.018,
    staggerRow = 0.028,
    chosenLast = 0.04,

    cardSpread = 16,
    cardScale = 0.92,
    titleFrom = 0.15, titleTo = 0.40, titleSlide = 64,
    ruleFrom = 0.40, ruleTo = 0.60,
    previewFrom = 0.45, previewTo = 0.90,
    previewScale = 0.85,
    previewHold = 0.10,
    cloudFrom = 0.45,
}
NetworkLayer.CONFIRM_ANIM = CONFIRM_ANIM

local function animClamp(v)
    if v < 0 then return 0 end
    if v > 1 then return 1 end
    return v
end
local function animSpan(t, from, to)
    if to <= from then return t >= to and 1 or 0 end
    return animClamp((t - from) / (to - from))
end

local function cascadeOpacity(node)
    if not node then return end
    if node.setCascadeOpacityEnabled then
        node:setCascadeOpacityEnabled(true)
    end
    for _, child in ipairs(node:getChildren() or {}) do
        cascadeOpacity(child)
    end
end

function NetworkLayer:_confirmMap(onChosen)
    if self._mapChosen or self._mapRoulette then return end
    if not self._mapSelected then return end
    self._mapChosen = true
    Audio.playEffect("asset/Audio/Menu/confirm.ogg")

    local chosenCard = nil
    for _, c in ipairs(self._mapCards or {}) do
        if c.seat == self._mapSelected then
            chosenCard = c
            break
        end
    end
    if chosenCard and chosenCard.mugen then

        Defines.mapIndex = MugenStage.choose(chosenCard.mugen,
            self._testingStageMode == "mugen")
    else
        MugenStage.clearChoice()

        Defines.mapIndex = chosenCard and chosenCard.mapIndex
            or self._mapSelected
    end
    local overlay = self._mapOverlay
    local L = self._mapLayout or {}
    if not overlay then
        if onChosen then onChosen() end
        return
    end
    local A = CONFIRM_ANIM

    local cards = {}
    local chosen = nil
    for _, c in ipairs(self._mapVisibleCards or {}) do
        local node = c.node
        local w, h = L.thumbW or 60, L.thumbH or 33
        local x = node:getPositionX() + w / 2
        local y = node:getPositionY() + h / 2
        node:setAnchorPoint(ax.p(0.5, 0.5))
        node:setPosition(x, y)
        cascadeOpacity(node)
        local card = { node = node, x = x, y = y,
            col = c.col, row = c.row,
            seat = c.choice and c.choice.seat,
            mapIndex = c.choice and c.choice.mapIndex }
        cards[#cards + 1] = card
        if card.seat == self._mapSelected then chosen = card end
    end
    chosen = chosen or cards[1]

    local drop = math.max(180, (L.gridTop or 136) + 30)
    local lastOther = nil
    for _, card in ipairs(cards) do
        if card ~= chosen and chosen then
            card.from = A.cardsFrom
                + math.abs(card.col - chosen.col) * A.staggerCol
                + math.abs(card.row - chosen.row) * A.staggerRow
            card.dx = (card.col - chosen.col) * A.cardSpread
            if not lastOther or card.from > lastOther then
                lastOther = card.from
            end
        end
    end
    if chosen then
        chosen.from = (lastOther or (A.cardsFrom + 0.02)) + A.chosenLast
        chosen.dx = 0
    end

    local function pieces(nodes)
        local out = {}
        for _, node in ipairs(nodes) do
            if node then
                cascadeOpacity(node)
                out[#out + 1] = { node = node,
                    x = node:getPositionX(), y = node:getPositionY(),
                    opacity = node:getOpacity() }
            end
        end
        return out
    end
    local buttons = pieces({ self._mapRandomBtn,
        self._mapConfirmBtn, self._mapBackBtn })
    local arrows = pieces(self._mapArrows or {})
    if self._mapPageLabel then
        for _, q in ipairs(pieces({ self._mapPageLabel })) do
            arrows[#arrows + 1] = q
        end
    end
    local title = pieces(self._mapTitleNodes or {})
    local rule = self._mapRule
    if rule then cascadeOpacity(rule) end

    local preview = self._mapPreview
    local ribbon = self._mapNameBand
    local pv = L.preview or { x = 0, y = 0, w = W, h = H / 2 }
    local cx, cy = pv.x + pv.w / 2, pv.y + pv.h / 2
    local ribbonX, ribbonY
    if preview then
        preview:setAnchorPoint(ax.p(0.5, 0.5))
        preview:setPosition(cx, cy)
        cascadeOpacity(preview)
    end
    if ribbon then
        ribbonX, ribbonY = ribbon:getPositionX(), ribbon:getPositionY()
        cascadeOpacity(ribbon)
    end

    local clouds = Transitions.cloudLayer(overlay, 0, 100)
    self._mapClouds = clouds

    local state = { t = 0, done = false, cards = cards,
        chosen = chosen, drop = drop, clouds = clouds,
        cloudP = 0 }
    self._mapConfirmAnim = state
    local function apply(t)

        local pop = 1
        if t < A.popTime then
            pop = 1 + (A.popScale - 1)
                * math.sin(math.pi * animSpan(t, 0, A.popTime))
        end
        for _, card in ipairs(cards) do
            local p = animSpan(t, card.from or A.cardsFrom,
                (card.from or A.cardsFrom) + A.cardTime)
            local e = p * p * p
            card.node:setPosition(card.x + (card.dx or 0) * e,
                card.y - drop * e)
            local scale = 1 + (A.cardScale - 1) * e
            if card == chosen and p == 0 then scale = pop end
            card.node:setScale(scale)
            card.node:setOpacity(math.floor(255
                * (1 - animSpan(p, 0.70, 1)) + 0.5))
            card.p = p
        end
        local bp = animSpan(t, A.buttonsFrom, A.buttonsTo)
        for _, q in ipairs(buttons) do
            q.node:setPosition(q.x, q.y - A.buttonsDrop * bp * bp)
            q.node:setOpacity(math.floor(q.opacity * (1 - bp) + 0.5))
        end
        local ap = animSpan(t, 0, A.arrowsOut)
        for _, q in ipairs(arrows) do
            q.node:setOpacity(math.floor(q.opacity * (1 - ap) + 0.5))
        end
        local tp = animSpan(t, A.titleFrom, A.titleTo)
        for _, q in ipairs(title) do
            q.node:setPosition(q.x - A.titleSlide * tp * tp, q.y)
            q.node:setOpacity(math.floor(q.opacity * (1 - tp) + 0.5))
        end
        if rule then
            rule:setOpacity(math.floor(255
                * (1 - animSpan(t, A.ruleFrom, A.ruleTo)) + 0.5))
        end
        local pp = animSpan(t, A.previewFrom, A.previewTo)
        local pe = pp * pp
        local scale = 1 + (A.previewScale - 1) * pe
        local alpha = 1 - animSpan(t,
            A.previewFrom + A.previewHold, A.previewTo)
        if preview then
            preview:setScale(scale)
            preview:setOpacity(math.floor(255 * alpha + 0.5))
        end
        if ribbon then
            ribbon:setScale(scale)
            ribbon:setPosition(cx + (ribbonX - cx) * scale,
                cy + (ribbonY - cy) * scale)
            ribbon:setOpacity(math.floor(255 * alpha + 0.5))
        end
        local cp = animSpan(t, A.cloudFrom, A.total)
        Transitions.cloudApply(clouds, cp)
        state.cloudP = cp
        state.previewScale, state.previewAlpha = scale, alpha
    end
    apply(0)
    overlay:scheduleUpdateWithPriorityLua(function(dt)
        if state.done then return end
        state.t = state.t + (dt or 0)
        if state.t >= A.total then
            state.t = A.total
            state.done = true
            apply(A.total)

            if onChosen then onChosen() end
            return
        end
        apply(state.t)
    end, 0)
end

function NetworkLayer:_startPending()
    local heros = self._pendingHeros
    self._pendingHeros = nil
    if not heros then return end
    Audio.stopMusic()
    local LoadLayer = require "game.LoadLayer"
    LoadLayer.start({
        heros = heros,
        isHardCore = self._isHardCoreMode,
        isRandomChar = self._isRandomChar,
        mode = self.mode,

        fromClouds = true,
        stageName = self._mapPreviewNameText,
    })
end

function NetworkLayer:_composeOriginal(push)
    local playerChar = self._playerSelect

    self._isRandomChar = false
    if not playerChar then
        playerChar = drawRandomPlayer({ self._com1Select,
            self._com2Select }) or SELECT_LIST[1]
        self._isRandomChar = true
    end
    local zhenying = Util.random(2)
    local playerGroup = (zhenying > 0) and "Konoha" or "Akatsuki"
    local enemyGroup = (playerGroup == "Konoha") and "Akatsuki" or "Konoha"
    local used = { playerChar }
    if self._com1Select then used[#used + 1] = self._com1Select end
    if self._com2Select then used[#used + 1] = self._com2Select end
    push(playerChar, "Player", playerGroup)
    for i = 0, 4 do
        local name
        if i == 0 and self._com1Select then
            name = self._com1Select
        elseif i == 1 and self._com2Select then
            name = self._com2Select
        else
            name = drawWithoutRepeat(HERO_LIST, used)
            if name then used[#used + 1] = name end
        end
        if name then
            push(name, "Com", i < 2 and playerGroup or enemyGroup)
        end
    end
    return true
end

return NetworkLayer
