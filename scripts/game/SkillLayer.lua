-- Character profile/record screen and ranking list.
local Defines = require "game.Defines"
local KTools = require "game.KTools"
local Audio = require "game.Audio"
local Util = require "game.util"
local TitleText = require "game.TitleText"
local Transitions = require "game.Transitions"

local W, H = Defines.W, Defines.H

local FEMALES = {
    Hinata = true, Sakura = true, Ino = true, Tsunade = true,
    Tenten = true, Konan = true, Karin = true,
}
local CHANGE_FORMS = {
    Naruto = { "Naruto", "SageNaruto", "RikudoNaruto" },
    Jiraiya = { "Jiraiya", "SageJiraiya" },
    Sasuke = { "Sasuke", "ImmortalSasuke" },
}

local SkillLayer = {}
SkillLayer.__index = SkillLayer

function SkillLayer.createScene(charName, bgKind)
    local self = setmetatable({}, SkillLayer)
    SkillLayer.lastInstance = self
    self.node = ax.Node:create()
    self.charName = charName
    self:_init(bgKind or "blue")
    local scene = ax.Scene:create()
    scene:addChild(self.node)
    return scene
end

function SkillLayer:_init(bgKind)
    for _, sheet in ipairs({ "Ougis.plist" }) do
        Util.loadSheet(sheet)
    end

    for _, entry in ipairs({
        { "loadRecordFrames", Util.loadRecordFrames },
        { "loadReportFrames", Util.loadReportFrames },
        { "loadOugis2Frames", Util.loadOugis2Frames },
        { "loadUIFrames", Util.loadUIFrames },
    }) do
        local ok, err = pcall(entry[2])
        if not ok then
            print("[ReEngine] WARNING " .. entry[1] .. " raised: " .. tostring(err))
        end
    end
    local node = self.node
    local bg = Util.imageSprite(bgKind == "blue" and "blue_bg.png" or "red_bg.png")
        or Util.sprite(bgKind == "blue" and "blue_bg.png" or "red_bg.png")
    if bg then
        bg:setAnchorPoint(ax.p(0, 0))
        bg:setPosition(0, 0)
        Util.coverWidth(bg, W)
        node:addChild(bg, -5)
    end
    local goldLeft = Util.sprite("gold_left.png")
    if goldLeft then
        goldLeft:setAnchorPoint(ax.p(0, 0))
        goldLeft:setPosition(0, 20)
        node:addChild(goldLeft, 1)
    end
    local goldRight = Util.sprite("gold_right.png")
    if goldRight then
        local s = goldRight:getContentSize()
        goldRight:setAnchorPoint(ax.p(0, 1))
        goldRight:setPosition(W - s.width - 20, H - 20)
        node:addChild(goldRight, 1)
    end
    local cloudTop = Util.sprite("cloud_top.png")
    if cloudTop then
        local s = cloudTop:getContentSize()
        cloudTop:setAnchorPoint(ax.p(0.5, 0))
        cloudTop:setPosition(W / 2, H - (s.height + 12))
        node:addChild(cloudTop, 1)
    end

    local cloudLeft = Util.sprite("cloud.png")
    if cloudLeft then
        cloudLeft:setAnchorPoint(ax.p(0, 0))
        cloudLeft:setPosition(0, 15)
        node:addChild(cloudLeft, 1)
    end
    local cloudRight = Util.sprite("cloud.png")
    if cloudRight then
        local s = cloudRight:getContentSize()
        cloudRight:setAnchorPoint(ax.p(0, 0))
        cloudRight:setPosition(W - s.width, 15)
        node:addChild(cloudRight, 1)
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
    local title = TitleText.label("record") or Util.sprite("record_title.png")
    if title then
        local s = title:getContentSize()
        title:setAnchorPoint(ax.p(0, 0))
        title:setPosition(TitleText.titleX(), H - s.height - 2)
        node:addChild(title, 3)
    end
    local ret = Util.sprite("return_btn.png")
    if ret then
        ret:setAnchorPoint(ax.p(0.5, 0.5))
        ret:setPosition(W - 38, 86)
        node:addChild(ret, 5)
        Util.touchable(ret, function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")

            Transitions.slideBarsOut(self._bars,
                { dur = Transitions.DUR.popCover })
            Transitions.pop(node)
        end)
    end
    self._bars = { top = { bar3, title }, bottom = bar2 }
    self:_initInterface()

    Transitions.slideBarsIn(self._bars,
        { delay = Transitions.DUR.push / 2 })
    Transitions.fadeIn(self._interfaceNode, Transitions.DUR.content,
        { delay = Transitions.DUR.push / 2 + 0.12, dy = 10 })
end

function SkillLayer:_initInterface()
    if self._interfaceNode then self._interfaceNode:removeFromParent() end
    local node = ax.Node:create()
    self.node:addChild(node, 2)
    self._interfaceNode = node
    local char = self.charName

    local bonds = tonumber(KTools.getCharRecord(char).column1) or 0

    local panelFrame, rankFrame = "skill_bg1.png", "rank_c.png"
    if bonds >= 300 then panelFrame, rankFrame = "skill_bg6.png", "rank_sss.png"
    elseif bonds >= 200 then panelFrame, rankFrame = "skill_bg5.png", "rank_ss.png"
    elseif bonds >= 100 then panelFrame, rankFrame = "skill_bg4.png", "rank_s.png"
    elseif bonds >= 50 then panelFrame, rankFrame = "skill_bg3.png", "rank_a.png"
    elseif bonds >= 25 then panelFrame, rankFrame = "skill_bg2.png", "rank_b.png" end
    if self.panel then self.panel:removeFromParent() end
    local panel = Util.sprite(panelFrame)
    if not panel then return end
    local ps = panel:getContentSize()
    panel:setAnchorPoint(ax.p(0.5, 0.5))
    panel:setPosition(W / 2, H / 2)
    node:addChild(panel, 2)
    self.panel = panel
    self.panelW, self.panelH = ps.width, ps.height

    local rank = Util.sprite(rankFrame)
    if rank then
        rank:setAnchorPoint(ax.p(0, 0))
        rank:setPosition(W / 2 - ps.width / 2 + 5, H / 2 + ps.height / 2 - 20)
        node:addChild(rank, 11)
        self.rankSpr = rank
    end

    if self.portrait then self.portrait:removeFromParent() end
    local portraitName = "Record/" .. char .. ".png"
    if FEMALES[char] and bonds >= 100 then
        portraitName = "Record/" .. char .. "2.png"
    end
    local portrait = Util.sprite(portraitName)
    if portrait then
        portrait:setAnchorPoint(ax.p(0.5, 0))
        portrait:setPosition(W / 2, H / 2 - ps.height / 2 + 23)
        node:addChild(portrait, 3)
        self.portrait = portrait

        local blinkFrames = {}
        for i = 1, 6 do
            local f = Util.frame("skill_blink" .. i .. ".png")
            if f then blinkFrames[#blinkFrames + 1] = f end
        end
        if #blinkFrames > 0 then

            local blink = ax.Sprite:createWithSpriteFrame(blinkFrames[1])
            blink:setAnchorPoint(ax.p(0.5, 0.5))
            blink:setPosition(W / 2, H / 2)
            node:addChild(blink, 9)
            local anim = ax.Animation:createWithSpriteFrames(blinkFrames, 0.1)
            blink:runAction(ax.RepeatForever:create(ax.Sequence:create({
                ax.Animate:create(anim), ax.DelayTime:create(2.0),
            })))
            self.blinkSpr = blink
        end
    end

    local frameSpr = Util.sprite("skill_frame.png")
    if frameSpr then
        frameSpr:setAnchorPoint(ax.p(0.5, 0.5))
        frameSpr:setPosition(W / 2, H / 2)
        node:addChild(frameSpr, 10)
    end

    local coin = KTools.getCoin()
    local pct = 0
    if coin >= 99999 then pct = 100
    elseif coin >= 80000 then pct = 80
    elseif coin >= 60000 then pct = 60
    elseif coin >= 40000 then pct = 40
    elseif coin >= 20000 then pct = 20 end

    local goldX = W / 2 + ps.width / 4 + 25
    local goldY = H / 2 + ps.width / 2 - 74
    local goldBg = Util.sprite("gold_bg.png")
    local goldW = 0
    if goldBg then
        goldW = goldBg:getContentSize().width
        goldBg:setAnchorPoint(ax.p(0.5, 0))
        goldBg:setPosition(goldX, goldY)
        node:addChild(goldBg, 9)
        local coinLabel = Util.bmLabel(tostring(coin), "asset/Font/1.fnt", 0.3)
        if coinLabel then
            coinLabel:setAnchorPoint(ax.p(0, 0))
            coinLabel:setPosition(goldX - goldW / 2 + 22, goldY + 5)
            node:addChild(coinLabel, 10)
        end
    end
    local golds1 = Util.sprite("golds_1.png")
    if golds1 then
        golds1:setAnchorPoint(ax.p(0.5, 0))
        golds1:setPosition(goldX - goldW / 2 + 15, goldY + 4)
        node:addChild(golds1, 15)
    end
    local golds2Spr = Util.sprite("golds_2.png")
    if golds2Spr then
        local pt = ax.ProgressTimer:create(golds2Spr)
        pt:setType(ax.PROGRESS_TIMER_TYPE_BAR)
        pt:setMidpoint(ax.p(0, 0))
        pt:setBarChangeRate(ax.p(0, 1))
        pt:setPercentage(pct)
        pt:setAnchorPoint(ax.p(0.5, 0))
        pt:setPosition(goldX - goldW / 2 + 15, goldY + 4)
        node:addChild(pt, 20)
    end

    local detailY = H / 2 - ps.height / 2 + 74
    local detail1 = Util.sprite("detail_bg.png")
    local detailW = 0
    if detail1 then
        detailW = detail1:getContentSize().width
        detail1:setAnchorPoint(ax.p(0, 0))
        detail1:setPosition(W / 2 - ps.width / 2 + 8, detailY)
        node:addChild(detail1, 5)
        local best = KTools.getCharRecord(char).column3 or ""
        if best == "" then best = "00:00:00" end
        local timeLabel = Util.bmLabel(best, "asset/Font/1.fnt", 0.3)
        if timeLabel then
            timeLabel:setAnchorPoint(ax.p(0, 0))
            timeLabel:setPosition(W / 2 - ps.width / 2 + 8 + 10, detailY + 8)
            node:addChild(timeLabel, 6)
        end
    end
    local detail2 = Util.sprite("detail_bg.png")
    if detail2 then
        local d2x = W / 2 + ps.width / 2 - detailW - 8
        detail2:setAnchorPoint(ax.p(0, 0))
        detail2:setPosition(d2x, detailY)
        node:addChild(detail2, 5)
        local bondLabel = Util.bmLabel(string.format("%d bonds", bonds), "asset/Font/1.fnt", 0.3)
        if bondLabel then
            bondLabel:setAnchorPoint(ax.p(0, 0))
            bondLabel:setPosition(d2x + 14, detailY + 8)
            node:addChild(bondLabel, 6)
        end
    end
    self:_updateSkillGroup()

    local forms = CHANGE_FORMS[self._baseChar or char]
    local formIdx = 1
    if forms then
        for i, name in ipairs(forms) do
            if name == char then formIdx = i break end
        end
    end
    if forms and formIdx < #forms then
        local changeBtn = Util.sprite("change_btn.png")
        if changeBtn then
            changeBtn:setAnchorPoint(ax.p(0.5, 0.5))
            changeBtn:setPosition(W / 2, H / 2 - ps.height / 2 + 120)
            node:addChild(changeBtn, 5)
            local fade = ax.FadeOut:create(1.0)
            changeBtn:runAction(ax.RepeatForever:create(ax.Sequence:create({ fade, fade:reverse() })))
            Util.touchable(changeBtn, function() self:_onChangeBtn() end)
        end
    end
end

function SkillLayer:_updateSkillGroup()
    if self.skillGroup then self.skillGroup:removeFromParent() end
    local group = ax.Node:create()
    group:setPosition(W / 2 - self.panelW / 2 + 2, 60)
    ;(self._interfaceNode or self.node):addChild(group, 8)
    self.skillGroup = group
    self.skillBtns = {}
    for i = 1, 5 do
        local spr = Util.sprite(string.format("%s_skill%d.png", self.charName, i))
        if spr then
            spr:setAnchorPoint(ax.p(0, 0))
            spr:setPosition((i - 1) * 46, 0)
            group:addChild(spr, 0)
            self.skillBtns[i] = spr
            local idx = i
            Util.touchable(spr, function() self:_setSkillExplain(idx) end)
        end
    end
    self:_setSkillExplain(1)
end

local recordLabels = nil
local function labelText(charName, idx)
    if not recordLabels then
        recordLabels = {}
        local text = Util.readText("asset/UI/Record/labels.txt")
        for line in (text or ""):gmatch("[^\r\n]+") do
            local k, v = line:match("^%s*([^=#]+)=(.*)$")
            if k and v then recordLabels[k:match("^%s*(.-)%s*$")] = v end
        end
    end
    if idx == 4 then return recordLabels.unlock1 end
    if idx == 5 then return recordLabels.unlock2 end
    return recordLabels[charName .. ".skill" .. idx]
        or (charName .. " skill " .. idx)
end

function SkillLayer:_setSkillExplain(idx)
    if self.explainClipper then
        self.explainClipper:removeFromParent()
        self.explainClipper = nil
        self.explainNode = nil
    elseif self.explainNode then
        self.explainNode:removeFromParent()
        self.explainNode = nil
    end
    local text = labelText(self.charName, idx)
    if not text then return end
    local spr = Util.bmLabel(text, "asset/Font/1.fnt", 0.3)
    if not spr then return end
    local clipper = ax.ClippingNode:create()
    local stencil = Util.sprite("clipperMask.png")
    if stencil then
        stencil:setAnchorPoint(ax.p(0, 0))
        clipper:setStencil(stencil)
    end
    clipper:setPosition(W / 2 - self.panelW / 2 + 2, H / 2 - self.panelH / 2 + 4)
    spr:setAnchorPoint(ax.p(0, 0))
    spr:setPosition(10, 2)
    clipper:addChild(spr)
    ;(self._interfaceNode or self.node):addChild(clipper, 600)
    self.explainNode = spr
    self.explainClipper = clipper
    local w = spr:getContentSize().width
    if w > 232 then
        local startX = spr:getPositionX()
        spr:runAction(ax.RepeatForever:create(ax.Sequence:create({
            ax.MoveBy:create((w + 10) / 36, ax.p(-(w + 10), 0)),
            ax.CallFunc:create(function() spr:setPositionX(startX) end),
        })))
    end
end

function SkillLayer:_onChangeBtn()
    local base = self._baseChar or self.charName
    local forms = CHANGE_FORMS[base]
    if not forms then return end
    self._baseChar = base
    local idx = 1
    for i, name in ipairs(forms) do
        if name == self.charName then idx = i break end
    end
    if idx >= #forms then return end
    idx = idx + 1
    self.charName = forms[idx]
    Audio.playEffect("asset/Audio/Menu/confirm.ogg")
    if self.rankSpr then self.rankSpr:removeFromParent() self.rankSpr = nil end
    if self.blinkSpr then self.blinkSpr:removeFromParent() self.blinkSpr = nil end
    self:_initInterface()

    Transitions.fadeIn(self._interfaceNode, 0.34, { dy = 6 })
end

return SkillLayer
