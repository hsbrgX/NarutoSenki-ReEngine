-- Parser for the original character XML dialect; actions are read by index.
local Xml = {}

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function parseAttrs(tag)
    local attrs = {}
    for k, v in tag:gmatch('([%w_]+)%s*=%s*"([^"]*)"') do
        attrs[k] = v
    end
    return attrs
end

function Xml.parse(text)
    local result = { actions = {} }
    if not text then return result end

    for actionTag, body in text:gmatch('<action%s+([^>]*)>(.-)</action>') do
        local aAttrs = parseAttrs(actionTag)
        local action = { name = aAttrs.value or "", date = {}, items = {} }

        local dateBody = body:match('<date>(.-)</date>')
        if dateBody then
            for tag, attrs, value in dateBody:gmatch('<(%w+)%s+([^>]*)>([^<]*)</%w+>') do
                local a = parseAttrs(attrs)
                if a.type then
                    action.date[#action.date + 1] = { key = a.type, value = trim(value) }
                end
            end
        end

        local frameBody = body:match('<frame>(.-)</frame>')
        if frameBody then
            for tag, attrs, value in frameBody:gmatch('<(%w+)%s*([^>]*)>([^<]*)</%w+>') do
                if tag == "frameName" then
                    action.items[#action.items + 1] = { kind = "frame", name = trim(value) }
                elseif tag == "eventName" then
                    local a = parseAttrs(attrs)
                    action.items[#action.items + 1] = {
                        kind = "event",
                        key = a.type or "",
                        value = trim(value),
                    }
                end
            end
        end

        result.actions[#result.actions + 1] = action
    end
    return result
end

function Xml.actionAt(parsed, idx0)
    if not parsed then return nil end
    return parsed.actions[idx0 + 1]
end

function Xml.actionByName(parsed, name)
    if not parsed then return nil end
    for _, a in ipairs(parsed.actions) do
        if a.name == name then return a end
    end
    return nil
end

-- Positional <date> read: field order is the original's, not named.
function Xml.readDate(action)
    local out = {
        attackType = nil, attackValue = nil,
        attackRangeX = 0, attackRangeY = 0, coldDown = 0, combatPoint = 0,
    }
    if not action or not action.date then return out end
    local d = action.date
    local function sval(i) local e = d[i + 1]; return e and e.value or nil end
    local function ival(i) return tonumber(sval(i)) or 0 end
    out.attackType = sval(0)
    out.attackValue = sval(1)
    out.attackRangeX = math.floor(ival(2))
    out.attackRangeY = math.floor(ival(3))
    out.coldDown = math.floor(ival(4))
    out.combatPoint = math.floor(ival(5))
    return out
end

local loadCache = {}
local missingWarned = {}
function Xml.loadFile(absPath)
    local f = io.open(absPath, "rb")
    if not f then

        if not missingWarned[absPath] then
            missingWarned[absPath] = true
            print("[ReEngine] WARNING Xml.loadFile: file tidak ketemu: "
                .. tostring(absPath))
        end
        return { actions = {} }
    end
    local text = f:read("*a")
    f:close()
    local hit = loadCache[absPath]
    if hit and hit.text == text then return hit.parsed end
    local parsed = Xml.parse(text)
    loadCache[absPath] = { text = text, parsed = parsed }
    return parsed
end

return Xml
