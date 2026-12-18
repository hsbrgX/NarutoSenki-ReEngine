-- New folders under asset/Hero are offered as new characters.
local Paths = require "game.Paths"
local Platform = require "game.Platform"
local CharacterList = require "game.CharacterList"
local CharacterCheck = require "game.CharacterCheck"

local CustomCharacters = {}

local skipped = {}

local function root()
    return re_assets_root and re_assets_root() or "."
end

local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

local function writeFile(path, text)
    local f = io.open(path, "wb")
    if not f then return false end
    local ok = f:write(text)
    local closed = f:close()
    return ok ~= nil and closed ~= nil
end

function CustomCharacters.listPath()
    local path = CharacterList.txtPath()
    local f = io.open(path, "rb")
    if f then f:close() return path end
    return nil
end

local function folderThere(name)
    local dir = Paths.get("Hero", name)

    if CharacterCheck.exists(dir .. "/" .. name .. ".xml")
        or CharacterCheck.exists(dir .. "/" .. name .. ".plist") then
        return true
    end
    return #CharacterCheck.listDir(dir) > 0
end

function CustomCharacters.detect()
    local onGrid = {}
    for _, name in ipairs(CharacterList.flatten()) do onGrid[name] = true end
    local out = {}
    for _, entry in ipairs(CharacterCheck.listDir(Paths.get("Hero"))) do

        if type(entry) == "string" and entry ~= "" and not entry:find("%.")
            and not onGrid[entry]
            and not CharacterCheck.RESERVED[entry]
            and not CharacterCheck.SUPPORT[entry]
            and not CharacterCheck.TRANSFORM[entry]
            and not skipped[entry]
            and folderThere(entry) then
            out[#out + 1] = entry
        end
    end
    table.sort(out)
    return out
end

function CustomCharacters.skip(name)
    skipped[name] = true
end

local function backup(text)
    local dir = root() .. "/save/backup"
    Platform.mkdir(dir)
    local base = dir .. "/characters.txt.bak"

    os.remove(base .. "2")
    os.rename(base .. "1", base .. "2")
    os.rename(base, base .. "1")
    return writeFile(base, text)
end

local function surgery(slot, newName, expect)
    local path = CharacterList.txtPath()

    if re_hot_reload_hold then pcall(re_hot_reload_hold, path) end
    local ok, result, why = pcall(function()
        local text = readFile(path)
        if not text then

            text = CharacterList.render(CharacterList.ROWS,
                CharacterList.RANDOM_POOL)
            if not writeFile(path, text) then
                return nil, CharacterList.TXT_REL
                    .. " tidak ada dan tidak bisa dibuat"
            end
            print("[ReEngine] character list: " .. CharacterList.TXT_REL
                .. " dibuat dari daftar yang sedang jalan")
        end
        local _, _, slots = CharacterList.parse(text)
        local flat = CharacterList.flatten()
        if #slots ~= #flat then
            return nil, string.format(
                "characters.txt di disk punya %d slot, yang sedang jalan %d - "
                .. "file berubah sejak game dibuka, restart dulu",
                #slots, #flat)
        end
        local target = slots[slot]
        if not target then return nil, "slot " .. slot .. " di luar grid" end
        local allowed, refusal = expect(slots, target)
        if not allowed then return nil, refusal end
        local inMemory = CharacterList.ROWS[target.row]
            and CharacterList.ROWS[target.row][target.index]
        if inMemory ~= target.name then
            return nil, "isi slot " .. slot .. " di disk (\"" .. target.name
                .. "\") beda dengan yang sedang jalan (\""
                .. tostring(inMemory) .. "\") - restart dulu"
        end
        if not backup(text) then
            return nil, "backup ke save/backup/ gagal, jadi tidak ada yang ditulis"
        end
        local newText = text:sub(1, target.first - 1) .. newName
            .. text:sub(target.last + 1)
        if not writeFile(path, newText) then
            return nil, "characters.txt tidak bisa ditulis"
        end
        if readFile(path) ~= newText then
            return nil, "sesudah ditulis isinya tidak sama - cek save/backup/"
        end

        CharacterList.ROWS[target.row][target.index] = newName
        flat[slot] = newName
        if newName == "None" then
            for i, n in ipairs(CharacterList.RANDOM_POOL) do
                if n == target.name then
                    table.remove(CharacterList.RANDOM_POOL, i)
                    break
                end
            end
        end
        CharacterList.SOURCE = "txt"
        return true
    end)
    if re_hot_reload_release then pcall(re_hot_reload_release, path) end
    if not ok then
        print("[ReEngine] WARNING character list surgery raised: " .. tostring(result))
        return nil, "penulisan gagal di tengah: " .. tostring(result)
    end
    if not result then
        print("[ReEngine] character list: REFUSED - " .. tostring(why))
    end
    return result, why
end

function CustomCharacters.place(name, slot)
    if not name:match("^[%w_%- ]+$") then
        return nil, "nama folder \"" .. name
            .. "\" mengandung tanda yang tidak aman ditulis ke characters.txt"
    end
    local ok, why = surgery(slot, name, function(slots, target)
        if target.name:lower() ~= "none" then
            return nil, "slot " .. slot .. " di disk sekarang berisi \""
                .. target.name .. "\", bukan \"None\" lagi"
        end
        for i, s in ipairs(slots) do
            if s.name == name then
                return nil, name .. " sudah ada di grid (slot " .. i .. ")"
            end
        end
        return true
    end)
    if ok then
        skipped[name] = nil
        print(string.format(
            "[ReEngine] character list: %s written into slot %d of characters.txt",
            name, slot))
    end
    return ok, why
end

function CustomCharacters.remove(name, slot)
    local ok, why = surgery(slot, "None", function(_, target)
        if target.name ~= name then
            return nil, "slot " .. slot .. " di disk sekarang berisi \""
                .. target.name .. "\", bukan \"" .. name .. "\""
        end
        return true
    end)
    if ok then

        skipped[name] = true
        print(string.format(
            "[ReEngine] character list: %s taken out of slot %d", name, slot))
    end
    return ok, why
end

return CustomCharacters
