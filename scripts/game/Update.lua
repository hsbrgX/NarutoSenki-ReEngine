-- In-app update popup (Ide C): auto-check once per boot, popup on
-- every main-menu entry while an update is available, until the
-- player taps LEWATI for this session. Manual check (settings
-- "Check for update", status.manual) always shows its result:
-- checking, available, already up to date, or offline/error.
-- The auto popup stays silent on up-to-date/offline. All
-- __rust.update_* calls are guarded so older runtimes simply
-- never show anything.
local Defines = require "game.Defines"
local Util = require "game.util"
local MenuText = require "game.MenuText"
local ModernUI = require "game.ModernUI"
local Transitions = require "game.Transitions"
local Audio = require "game.Audio"

local W, H = Defines.W, Defines.H

local Update = {}

local RED = { 0.91, 0.02, 0.10 }
local DARK = { 0.07, 0.07, 0.11 }
local YELLOW = ax.c4b(255, 210, 60, 255)
local WHITE = ax.c4b(255, 255, 255, 255)
local GREY = ax.c4b(205, 205, 215, 255)

local POLL = 0.2
local FIRST_DELAY = 0.45 -- let the menu entrance land first
local CHECK_TIMEOUT = 30 -- idle/checking with no popup: give up silently

-- The one live attach session; a new menu entry replaces it so
-- tickers never stack across createScene calls.
local session = nil

local function rustFn(name)
    if __rust and type(__rust[name]) == "function" then
        return __rust[name]
    end
    return nil
end

local function callRust(name)
    local fn = rustFn(name)
    if not fn then return nil end
    local ok, ret = pcall(fn)
    if not ok then return nil end
    return ret
end

local function fetchStatus()
    local st = callRust("update_status")
    if type(st) ~= "table" or type(st.state) ~= "string" then
        return nil
    end
    return st
end

local function fmtSize(bytes)
    bytes = tonumber(bytes) or 0
    if bytes <= 0 then return nil end
    if bytes < 1024 * 1024 then
        return string.format("%d KB", math.max(1,
            math.floor(bytes / 1024 + 0.5)))
    end
    return string.format("%.1f MB", bytes / (1024 * 1024))
end

local function fmtMB(bytes)
    return string.format("%.1f", (tonumber(bytes) or 0) / (1024 * 1024))
end

-- Word-wrap release notes to at most 4 lines, last line ellipsized.
local function wrapNotes(text, maxChars)
    text = tostring(text or ""):gsub("\r", ""):gsub("[#*`]", "")
    local lines = {}
    for para in (text .. "\n"):gmatch("(.-)\n") do
        para = para:match("^%s*(.-)%s*$") or ""
        para = para:gsub("^[-+>]%s*", "")
        if para ~= "" then
            local line = ""
            for word in para:gmatch("%S+") do
                if line == "" then
                    line = word
                elseif #line + 1 + #word <= maxChars then
                    line = line .. " " .. word
                else
                    lines[#lines + 1] = line
                    line = word
                end
                while #line > maxChars do
                    lines[#lines + 1] = line:sub(1, maxChars)
                    line = line:sub(maxChars + 1)
                end
            end
            if line ~= "" then lines[#lines + 1] = line end
        end
    end
    if #lines > 4 then
        local last = lines[4]
        if #last > maxChars - 3 then last = last:sub(1, maxChars - 3) end
        lines[4] = (last:gsub("%s+$", "")) .. "..."
        for i = #lines, 5, -1 do lines[i] = nil end
    end
    return lines
end
Update._wrapNotes = wrapNotes

local function progressOf(st)
    local size, done = tonumber(st.size), tonumber(st.done)
    local p
    if size and size > 0 and done then
        p = done / size
    else
        p = tonumber(st.progress) or 0
        if p > 1 then p = p / 100 end
    end
    if p < 0 then p = 0 end
    if p > 1 then p = 1 end
    return p
end

local function stopTicker(s)
    if s and s.ticker then
        if s.ticker.unscheduleUpdate then
            pcall(function() s.ticker:unscheduleUpdate() end)
        end
        s.ticker:removeFromParent()
        s.ticker = nil
    end
end

local function label(parent, text, size, color, x, y, anchorX)
    local lab = MenuText.ttfLabel(text, size)
    if not lab then return nil end
    lab:setAnchorPoint(ax.p(anchorX or 0.5, 0.5))
    lab:setPosition(x, y)
    if color and lab.setTextColor then lab:setTextColor(color) end
    parent:addChild(lab, 6)
    return lab
end

local function button(parent, cx, cy, w, text, primary, fn)
    local lab = MenuText.ttfLabel(text, 15)
    if lab and lab.setTextColor then lab:setTextColor(WHITE) end
    return ModernUI.button(parent, cx, cy, w, 38, text, fn, {
        primary = primary, label = lab,
    })
end

-- Forward declarations for the view builders / actions.
local render, poll, closePopup, dismissSession

local function panelGeom()
    local pw = math.min(560, W - 64)
    local ph = 210
    return pw, ph, W / 2, H / 2 - 4
end

local function buildShell(s)
    local menu = s.menu
    local layer = ax.Node:create()
    menu.node:addChild(layer, 650)
    s.layer = layer
    menu._popup = layer
    menu._updatePopup = layer
    -- Back / nav-close routes here; behaviour depends on the view.
    menu._closePopup = function() Update._closeRequest(s) end

    local dim = ax.LayerColor:create(ax.c4b(5, 3, 8, 205))
    dim:setContentSize(ax.size(W, H))
    layer:addChild(dim, 0)
    Util.touchable(dim, function() end) -- swallow taps to the menu

    local dots = ax.DrawNode:create()
    for gy = 0, 7 do
        for gx = 0, 11 do
            if (gx + gy) % 2 == 0 then
                local x = W * 0.62 + gx * 17
                local y = 10 + gy * 17
                dots:drawSolidRect(ax.p(x, y), ax.p(x + 2.2, y + 2.2),
                    ax.c4f(RED[1], RED[2], RED[3], 0.30))
            end
        end
    end
    layer:addChild(dots, 1)

    local slash = ax.DrawNode:create()
    slash:drawSolidRect(ax.p(-13, -H * 0.78), ax.p(13, H * 0.78),
        ax.c4f(RED[1], RED[2], RED[3], 1))
    slash:setRotation(18)
    slash:setPosition(W * 0.545 - 70, H / 2)
    layer:addChild(slash, 1)
    slash:runAction(ax.MoveTo:create(0.38, ax.p(W * 0.545, H / 2)))

    local pw, ph, cx, cy = panelGeom()
    local panel = ax.DrawNode:create()
    panel:drawSolidRect(ax.p(-pw / 2, -ph / 2), ax.p(pw / 2, ph / 2),
        ax.c4f(DARK[1], DARK[2], DARK[3], 0.97))
    panel:setRotation(-2)
    panel:setPosition(cx, cy)
    layer:addChild(panel, 2)

    local accent = ax.DrawNode:create()
    accent:drawSolidRect(ax.p(-2.5, -ph / 2), ax.p(2.5, ph / 2),
        ax.c4f(RED[1], RED[2], RED[3], 1))
    accent:setRotation(8)
    accent:setPosition(cx - pw / 2 + 4, cy)
    layer:addChild(accent, 3)

    s.content = ax.Node:create()
    layer:addChild(s.content, 4)
    Transitions.popupIn(layer)
end

local function clearContent(s)
    if s.content then s.content:removeAllChildren() end
    s.buttons = {}
    s.texts = {}
    s.barFill, s.pctLabel, s.mbLabel = nil, nil, nil
    if s.layer then
        s.layer._updateButtons = s.buttons
        s.layer._updateTexts = s.texts
    end
end

local function notesBlock(s, st, topY)
    local pw = panelGeom()
    local maxChars = math.max(28, math.floor((pw - 84) / 6.4))
    local lines = wrapNotes(st.notes, maxChars)
    s.texts.notes = lines
    for i, line in ipairs(lines) do
        label(s.content, line, 12, GREY, W / 2, topY - (i - 1) * 16)
    end
    return #lines
end

local function versionLine(s, st, y)
    local cur = tostring(st.current or "?")
    local lat = tostring(st.latest or "?")
    s.texts.current, s.texts.latest = cur, lat
    s.texts.version = cur .. "  ->  " .. lat
    label(s.content, s.texts.version, 21, WHITE, W / 2, y)
end

local function renderAvailable(s, st)
    local pw, _, cx, cy = panelGeom()
    s.texts.title = "UPDATE AVAILABLE"
    label(s.content, s.texts.title, 25, YELLOW, cx, cy + 76)
    versionLine(s, st, cy + 44)
    local n = notesBlock(s, st, cy + 18)
    local sizeText = fmtSize(st.size)
    s.texts.size = sizeText
    if sizeText then
        label(s.content, sizeText, 12, GREY, cx,
            cy + 18 - math.max(n, 1) * 16 - 2)
    end
    local bw = math.min(210, (pw - 70) / 2)
    s.buttons.update = button(s.content, cx - bw / 2 - 8, cy - 74, bw,
        "UPDATE", true, function()
            Audio.playEffect("asset/Audio/Menu/confirm.ogg")
            callRust("update_start")
            poll(s)
        end)
    s.buttons.skip = button(s.content, cx + bw / 2 + 8, cy - 74, bw,
        "LEWATI", false, function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")
            dismissSession(s)
        end)
end

local function renderProgress(s, st)
    local pw, _, cx, cy = panelGeom()
    local installing = st.state == "installing"
    s.texts.title = installing and "Installing..." or "DOWNLOADING UPDATE"
    label(s.content, s.texts.title, 23, YELLOW, cx, cy + 72)
    versionLine(s, st, cy + 42)

    local barW = pw - 130
    local barY = cy - 6
    local bg = ax.DrawNode:create()
    bg:drawSolidRect(ax.p(-barW / 2, -7), ax.p(barW / 2, 7),
        ax.c4f(0.22, 0.22, 0.28, 1))
    bg:setPosition(cx, barY)
    s.content:addChild(bg, 5)
    local fill = ax.DrawNode:create()
    fill:drawSolidRect(ax.p(0, -7), ax.p(barW, 7),
        ax.c4f(RED[1], RED[2], RED[3], 1))
    fill:setPosition(cx - barW / 2, barY)
    s.content:addChild(fill, 6)
    s.barFill = fill
    s.barW = barW

    s.pctLabel = label(s.content, "0%", 20, WHITE, cx, barY + 30)
    s.mbLabel = label(s.content, "", 12, GREY, cx, barY - 24)
    Update._refreshProgress(s, st)

    if not installing then
        s.buttons.cancel = button(s.content, cx, cy - 74, 190,
            "BATAL", false, function()
                Audio.playEffect("asset/Audio/Menu/cancel.ogg")
                s.cancelling = true
                callRust("update_cancel")
                poll(s)
            end)
    end
end

function Update._refreshProgress(s, st)
    local p = progressOf(st)
    s.texts.progress = p
    if s.barFill then s.barFill:setScaleX(math.max(p, 0.001)) end
    local pct = string.format("%d%%", math.floor(p * 100 + 0.5))
    s.texts.percent = pct
    if s.pctLabel and s.pctLabel.setString then
        s.pctLabel:setString(pct)
    end
    local mb = ""
    if tonumber(st.size) and tonumber(st.size) > 0 then
        mb = fmtMB(st.done) .. " / " .. fmtMB(st.size) .. " MB"
    elseif fmtSize(st.size) then
        mb = fmtSize(st.size)
    end
    s.texts.mb = mb
    if s.mbLabel and s.mbLabel.setString then s.mbLabel:setString(mb) end
end

local function messageBlock(s, st, fallback)
    local msg = tostring(st.message or "")
    if msg == "" then msg = fallback end
    if st.need_apk
        and not msg:lower():find("install", 1, true) then
        msg = msg .. "\nKetuk Install pada prompt Android"
            .. " untuk menyelesaikan."
    end
    s.texts.message = msg
    local pw, _, cx, cy = panelGeom()
    local maxChars = math.max(28, math.floor((pw - 84) / 6.4))
    local lines = wrapNotes(msg, maxChars)
    for i, line in ipairs(lines) do
        label(s.content, line, 13, GREY, cx, cy + 22 - (i - 1) * 18)
    end
end

local function renderDone(s, st)
    local _, _, cx, cy = panelGeom()
    s.texts.title = "UPDATE DONE"
    label(s.content, s.texts.title, 25, YELLOW, cx, cy + 76)
    versionLine(s, st, cy + 44)
    messageBlock(s, st, "Update selesai diunduh.")
    if rustFn("request_reload") then
        s.buttons.restart = button(s.content, cx - 108, cy - 74, 200,
            "RESTART", true, function()
                Audio.playEffect("asset/Audio/Menu/confirm.ogg")
                callRust("request_reload")
            end)
        s.buttons.close = button(s.content, cx + 108, cy - 74, 200,
            "TUTUP", false, function()
                Audio.playEffect("asset/Audio/Menu/cancel.ogg")
                closePopup(s, true)
            end)
    else
        s.buttons.close = button(s.content, cx, cy - 74, 200,
            "TUTUP", true, function()
                Audio.playEffect("asset/Audio/Menu/cancel.ogg")
                closePopup(s, true)
            end)
    end
end

-- Menunggu izin install sumber lain: bukan failed. User
-- mengizinkan di layar sistem lalu kembali, update lanjut
-- sendiri; IZINKAN membuka lagi layar izinnya.
local function renderWaiting(s, st)
    local pw, _, cx, cy = panelGeom()
    s.texts.title = "IZIN INSTALL"
    label(s.content, s.texts.title, 25, YELLOW, cx, cy + 76)
    versionLine(s, st, cy + 44)
    messageBlock(s, st,
        "Izinkan install aplikasi dari game ini, lalu kembali.")
    local bw = math.min(210, (pw - 70) / 2)
    s.buttons.allow = button(s.content, cx - bw / 2 - 8, cy - 74, bw,
        "IZINKAN", true, function()
            Audio.playEffect("asset/Audio/Menu/confirm.ogg")
            callRust("update_request_permission")
            poll(s)
        end)
    s.buttons.cancel = button(s.content, cx + bw / 2 + 8, cy - 74, bw,
        "BATAL", false, function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")
            s.cancelling = true
            callRust("update_cancel")
            poll(s)
        end)
end

local function renderError(s, st)
    local pw, _, cx, cy = panelGeom()
    -- Manual check failing (offline) is a check result, not a
    -- failed download: title and buttons say so, with a retry.
    s.texts.title = st.manual and "CHECK FAILED" or "UPDATE FAILED"
    label(s.content, s.texts.title, 25, YELLOW, cx, cy + 76)
    versionLine(s, st, cy + 44)
    messageBlock(s, st, "Update gagal. Coba lagi nanti.")
    if st.manual then
        local bw = math.min(210, (pw - 70) / 2)
        s.buttons.retry = button(s.content, cx - bw / 2 - 8, cy - 74, bw,
            "COBA LAGI", true, function()
                Audio.playEffect("asset/Audio/Menu/confirm.ogg")
                s.view = nil
                callRust("update_check_manual")
                poll(s)
            end)
        s.buttons.close = button(s.content, cx + bw / 2 + 8, cy - 74, bw,
            "TUTUP", false, function()
                Audio.playEffect("asset/Audio/Menu/cancel.ogg")
                callRust("update_dismiss")
                closePopup(s, false)
            end)
    else
        s.buttons.close = button(s.content, cx, cy - 74, 200,
            "TUTUP", true, function()
                Audio.playEffect("asset/Audio/Menu/cancel.ogg")
                dismissSession(s)
            end)
    end
end

-- Manual check in flight: shown only for manual checks, the
-- auto Ide C check never pops up while merely checking.
local function renderChecking(s, st)
    local _, _, cx, cy = panelGeom()
    s.texts.title = "CHECKING FOR UPDATE"
    label(s.content, s.texts.title, 23, YELLOW, cx, cy + 76)
    versionLine(s, st, cy + 44)
    s.texts.message = "Memeriksa update..."
    label(s.content, s.texts.message, 13, GREY, cx, cy + 10)
    s.buttons.cancel = button(s.content, cx, cy - 74, 190,
        "BATAL", false, function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")
            callRust("update_dismiss")
            closePopup(s, false)
        end)
end

-- Manual check result: already on the latest release. The auto
-- check never shows this.
local function renderUpToDate(s, st)
    local _, _, cx, cy = panelGeom()
    s.texts.title = "UP TO DATE"
    label(s.content, s.texts.title, 25, YELLOW, cx, cy + 76)
    versionLine(s, st, cy + 44)
    s.texts.message = "Sudah versi terbaru."
    label(s.content, s.texts.message, 13, GREY, cx, cy + 10)
    s.buttons.close = button(s.content, cx, cy - 74, 200,
        "TUTUP", true, function()
            Audio.playEffect("asset/Audio/Menu/cancel.ogg")
            callRust("update_dismiss")
            closePopup(s, false)
        end)
end

render = function(s, st)
    if not s.layer then buildShell(s) end
    local view = st.state
    if view == "downloading" or view == "installing" then
        if s.view == view then
            Update._refreshProgress(s, st)
            return
        end
    elseif s.view == view then
        return -- already showing this state; don't rebuild buttons
    end
    s.view = view
    s.layer._updateView = view
    clearContent(s)
    if view == "available" then
        renderAvailable(s, st)
    elseif view == "waiting_permission" then
        renderWaiting(s, st)
    elseif view == "downloading" or view == "installing" then
        renderProgress(s, st)
    elseif view == "done" then
        renderDone(s, st)
    elseif view == "error" then
        renderError(s, st)
    elseif view == "checking" then
        renderChecking(s, st)
    elseif view == "uptodate" then
        renderUpToDate(s, st)
    end
end

closePopup = function(s, markDismissed)
    if markDismissed then _G.__updateDismissed = true end
    -- The ticker stays alive while this menu lives: a manual
    -- check from settings must still surface after LEWATI /
    -- TUTUP. It only polls status; auto popups stay dismissed.
    if s.layer then
        Transitions.dismiss(s.layer)
        if s.menu._popup == s.layer then s.menu._popup = nil end
        if s.menu._updatePopup == s.layer then
            s.menu._updatePopup = nil
        end
        s.layer = nil
        s.view = nil
    end
end

-- LEWATI / error TUTUP: no more popup for the rest of this boot.
dismissSession = function(s)
    _G.__updateDismissed = true
    callRust("update_dismiss")
    closePopup(s, false)
end

-- Back key / nav close, routed through menu._closePopup.
function Update._closeRequest(s)
    if not s.layer then return end
    if s.view == "available" then
        dismissSession(s) -- back = LEWATI
    elseif s.view == "done" then
        closePopup(s, true)
    elseif s.view == "checking" or s.view == "uptodate" then
        callRust("update_dismiss")
        closePopup(s, false)
    elseif s.view == "error" then
        if s.lastStatus and s.lastStatus.manual then
            callRust("update_dismiss")
            closePopup(s, false)
        else
            dismissSession(s)
        end
    end
    -- downloading/installing/waiting: back does not close
end

poll = function(s)
    if session ~= s then return end
    local st = fetchStatus()
    if not st then
        stopTicker(s) -- runtime without the feature: stay silent
        return
    end
    s.lastStatus = st
    local state = st.state
    if state == "available" then s.avail = st end
    if s.cancelling and state ~= "downloading"
        and state ~= "installing"
        and state ~= "waiting_permission" then
        s.cancelling = false
        if state == "idle" or state == "checking" then
            -- Cancel landed on idle: show the available view again.
            state = "available"
            st = s.avail or st
        end
    end
    -- Manual check (settings) always shows its result and
    -- overrides a session LEWATI; the auto Ide C popup shows
    -- only available/progress/done and stays silent otherwise.
    local manual = st.manual and true or false
    if manual then _G.__updateDismissed = false end
    local show = manual
        or (not _G.__updateDismissed and (state == "available"
            or state == "waiting_permission"
            or state == "downloading" or state == "installing"
            or state == "done"
            or (state == "error" and s.layer)))
    if show and state ~= "idle" then
        if s.layer or not s.menu._popup then
            render(s, st)
        end
        -- else: another popup is up; keep polling until it closes
    elseif s.layer and state == "idle" and not manual then
        -- Dismissed elsewhere; take the popup down.
        closePopup(s, false)
    end
    -- The ticker keeps polling while this menu lives so a later
    -- manual check from settings still surfaces.
end

function Update.attach(menu)
    if not menu or not menu.node then return end
    if not rustFn("update_status") then return end
    if session then stopTicker(session) end
    session = nil
    -- Even after LEWATI the session/ticker is created: auto
    -- popups stay dismissed, but a manual check from settings
    -- must still be able to show its result on this menu.

    if not _G.__updateChecked then
        _G.__updateChecked = true
        callRust("update_check")
    end

    local s = {
        menu = menu, layer = nil, view = nil,
        buttons = {}, texts = {}, waited = 0, acc = POLL - FIRST_DELAY,
    }
    session = s
    local ticker = ax.Node:create()
    s.ticker = ticker
    menu.node:addChild(ticker, 0)
    ticker:scheduleUpdateWithPriorityLua(function(dt)
        if session ~= s then return end
        dt = dt or 0
        s.waited = s.waited + dt
        s.acc = s.acc + dt
        if s.acc >= POLL then
            s.acc = 0
            poll(s)
        end
    end, 0)
end

-- Manual check entry for scripts/harness; the settings row
-- triggers the same path from Rust (updater::check_manual) and
-- this session's ticker picks the manual result up.
function Update.checkManual(menu)
    _G.__updateDismissed = false
    if menu and (not session or session.menu ~= menu) then
        Update.attach(menu)
    end
    callRust("update_check_manual")
    if session then poll(session) end
end

return Update
