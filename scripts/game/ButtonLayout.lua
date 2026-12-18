-- Adjustable battle button layout (position, size, opacity), saved to a text file.
local Util = require "game.util"

local ButtonLayout = {}

ButtonLayout.KEYS = {
    "analog", "skill1", "skill2", "skill3", "skill4", "skill5", "attack",
}
ButtonLayout.SIZE_MIN, ButtonLayout.SIZE_MAX = 0.5, 2.0
ButtonLayout.OPACITY_MIN, ButtonLayout.OPACITY_MAX = 0.1, 1.0

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function ButtonLayout.parse(text)
    local out = {}
    if type(text) ~= "string" then return out end
    local known = {}
    for _, k in ipairs(ButtonLayout.KEYS) do known[k] = true end
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("#.*$", "")
        local key, rest = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if key and known[key:lower()] then
            local nums = {}
            for p in rest:gmatch("[^,]+") do
                nums[#nums + 1] = tonumber(p)
            end
            if #nums == 4 and nums[1] and nums[2] and nums[3] and nums[4] then
                out[key:lower()] = {
                    cx = nums[1], cy = nums[2],
                    size = clamp(nums[3],
                        ButtonLayout.SIZE_MIN, ButtonLayout.SIZE_MAX),
                    opacity = clamp(nums[4],
                        ButtonLayout.OPACITY_MIN, ButtonLayout.OPACITY_MAX),
                }
            end
        end
    end
    return out
end

function ButtonLayout.load()
    return ButtonLayout.parse(Util.readText("save/button_layout.txt"))
end

function ButtonLayout.center(entry, W, H, baseW, baseH)
    local rw = baseW * entry.size / 2
    local rh = baseH * entry.size / 2
    local cx = clamp(entry.cx * W, math.min(rw, W / 2), math.max(W - rw, W / 2))
    local cy = clamp(entry.cy * H, math.min(rh, H / 2), math.max(H - rh, H / 2))
    return cx, cy
end

function ButtonLayout.applyToButton(btn, entry, W, H)
    if not btn or not entry then return false end
    local cx, cy = ButtonLayout.center(entry, W, H, btn.width, btn.height)
    btn.x = cx - btn.width * entry.size / 2
    btn.y = cy - btn.height * entry.size / 2
    btn._layoutScale = entry.size
    btn._layoutOpacity = entry.opacity
    btn.node:setPosition(btn.x, btn.y)
    btn.node:setScale(entry.size)
    if btn.node.setCascadeOpacityEnabled then
        btn.node:setCascadeOpacityEnabled(true)
    end
    btn.node:setOpacity(math.floor(entry.opacity * 255 + 0.5))
    return true
end

function ButtonLayout.applyToJoystick(joy, entry, W, H)
    if not joy or not entry or not joy.bg then return false end
    local cx, cy = ButtonLayout.center(entry, W, H, joy.bgW, joy.bgH)
    joy._layoutScale = entry.size
    joy._layoutOpacity = entry.opacity
    joy._layoutCx, joy._layoutCy = cx, cy
    joy.bg:setPosition(cx - joy.bgW * entry.size / 2,
                       cy - joy.bgH * entry.size / 2)
    joy.bg:setScale(entry.size)
    if joy.bg.setCascadeOpacityEnabled then
        joy.bg:setCascadeOpacityEnabled(true)
    end
    joy.bg:setOpacity(math.floor(entry.opacity * 255 + 0.5))
    return true
end

function ButtonLayout.resetButton(btn, origX, origY)
    if not btn then return false end
    btn.x = origX or btn.x
    btn.y = origY or btn.y
    btn._layoutScale = 1
    btn._layoutOpacity = 1
    btn.node:setPosition(btn.x, btn.y)
    btn.node:setScale(1)
    btn.node:setOpacity(255)
    return true
end

function ButtonLayout.resetJoystick(joy)
    if not joy or not joy.bg then return false end
    joy._layoutScale = nil
    joy._layoutOpacity = nil
    joy._layoutCx, joy._layoutCy = nil, nil
    joy.bg:setPosition(28, 16)
    joy.bg:setScale(1)
    joy.bg:setOpacity(255)
    if joy._resetKnob then joy:_resetKnob() end
    return true
end

return ButtonLayout
