-- Reads the character roster from asset/Hero/characters.txt.
local Paths = require "game.Paths"

local CharacterList = {}

CharacterList.PAGE_SIZE = 21
CharacterList.COLS = 7
CharacterList.ROWS_PER_PAGE = 3
CharacterList.MAX_ROW = 8
CharacterList.TXT_REL = Paths.get("Hero", "characters.txt")

local FALLBACK_ROWS = {
    { "Naruto", "Sakura", "Sai", "Kakashi", "None", "None", "None", "Shikamaru" },
    { "Ino", "Choji", "Asuma", "Kiba", "Hinata", "Shino", "Neji", "Tenten" },
    { "Lee", "None", "None", "None", "None", "None", "Tobirama", "Hiruzen" },
    { "Minato", "Jiraiya", "Tsunade", "None", "None", "Deidara", "Kakuzu", "Hidan" },
    { "Tobi", "Konan", "None", "Itachi", "Kisame", "None", "None", "None" },
    { "None", "None", "Sasuke", "Karin", "Suigetsu", "Jugo", "None", "None" },
    { "None", "Gaara", "None", "Kankuro", "Chiyo", "None", "None", "None" },
    { "None", "None", "None", "None", "None", "None", "None" },
}
local FALLBACK_POOL = {
    "Konan", "Sakura", "Naruto", "Sai", "Deidara", "Kakashi", "Itachi",
    "Tenten", "Jiraiya", "Suigetsu", "Tsunade", "Tobirama", "Neji", "Ino",
    "Asuma", "Gaara", "Karin", "Sasuke", "Hidan", "Choji", "Kankuro",
    "Shino", "Minato", "Tobi", "Kakuzu", "Hinata", "Shikamaru", "Chiyo",
    "Kisame", "Hiruzen", "Kiba", "Jugo", "Lee",
}

local function root()
    return re_assets_root and re_assets_root() or "."
end

function CharacterList.txtPath()
    return root() .. "/" .. CharacterList.TXT_REL
end

function CharacterList.parse(text)
    local rows, pool, slots, problems = {}, {}, {}, {}
    local inPool = {}
    local offset = 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
        local lineStart = offset + 1
        offset = offset + #line + 1
        local hash = line:find("#", 1, true)
        local content = hash and line:sub(1, hash - 1) or line
        if content:match("%S") then
            local row = {}
            rows[#rows + 1] = row
            local pos = 1
            while true do
                local comma = content:find(",", pos, true)
                local raw = comma and content:sub(pos, comma - 1)
                    or content:sub(pos)
                local lead = #(raw:match("^%s*") or "")
                local token = raw:match("^%s*(.-)%s*$") or ""
                if token == "" then
                    problems[#problems + 1] = "baris " .. #rows
                        .. ": token kosong dilewati (koma dobel / koma di akhir?)"
                else
                    local tokenLen = #token

                    local random = false
                    if token:sub(-1) == "*" then
                        random = true
                        token = (token:sub(1, -2):match("^(.-)%s*$") or "")
                    end
                    local name = token
                    if name:lower() == "none" then
                        name = "None"
                        if random then
                            problems[#problems + 1] = "baris " .. #rows
                                .. ": None tidak bisa masuk pool random, tanda * diabaikan"
                            random = false
                        end
                    elseif not name:match("^[%w_%- ]+$") then
                        problems[#problems + 1] = "baris " .. #rows
                            .. ": nama \"" .. name .. "\" mengandung tanda aneh"
                    end
                    row[#row + 1] = name
                    slots[#slots + 1] = {
                        name = name, random = random,
                        row = #rows, index = #row,
                        first = lineStart + pos - 1 + lead,
                        last = lineStart + pos - 1 + lead
                            + tokenLen - 1,
                    }
                    if random and not inPool[name] then
                        inPool[name] = true
                        pool[#pool + 1] = name
                    end
                end
                if not comma then break end
                pos = comma + 1
            end
            if #row == 0 then rows[#rows] = nil end
        end
    end
    return rows, pool, slots, problems
end

function CharacterList.render(rows, pool)
    local inPool = {}
    for _, name in ipairs(pool or {}) do inPool[name] = true end
    local lines = {
        "# characters.txt - daftar karakter di layar pilih karakter.",
        "# Satu baris = satu baris grid (maksimal 8 nama, dipisah koma),",
        "# urutan nama = urutan kartu di layar. None = slot kosong.",
        "# Tanda * di belakang nama = boleh muncul sebagai musuh random.",
        "# Ganti None dengan nama untuk menambah, nama jadi None untuk",
        "# menghapus; jangan menghapus tokennya. Baris # = komentar.",
        "",
    }
    for _, row in ipairs(rows) do
        local toks = {}
        for _, name in ipairs(row) do
            toks[#toks + 1] = name .. (inPool[name] and "*" or "")
        end
        lines[#lines + 1] = table.concat(toks, ", ")
    end
    return table.concat(lines, "\n") .. "\n"
end

local _flat = nil

local function copyRows(rows)
    local out = {}
    for i, row in ipairs(rows) do
        out[i] = {}
        for j, name in ipairs(row) do out[i][j] = name end
    end
    return out
end

local function load()
    local path = CharacterList.txtPath()
    local f = io.open(path, "rb")
    if not f then
        print("[ReEngine] WARNING character list: " .. CharacterList.TXT_REL
            .. " tidak ketemu - memakai daftar bawaan. "
            .. "Taruh file itu di folder game, lalu restart.")
        return copyRows(FALLBACK_ROWS), { table.unpack(FALLBACK_POOL) },
            "fallback"
    end
    local text = f:read("*a")
    f:close()
    local rows, pool, slots, problems = CharacterList.parse(text or "")
    local playable = 0
    for _, slot in ipairs(slots) do
        if slot.name ~= "None" then playable = playable + 1 end
    end
    if #slots == 0 or playable == 0 then
        print("[ReEngine] WARNING character list: " .. CharacterList.TXT_REL
            .. " kosong / tidak ada nama playable - memakai daftar bawaan.")
        return copyRows(FALLBACK_ROWS), { table.unpack(FALLBACK_POOL) },
            "fallback"
    end
    for _, p in ipairs(problems) do
        print("[ReEngine] WARNING character list: " .. p)
    end
    print(string.format(
        "[ReEngine] character list: %s - %d slot, %d karakter, %d pool random",
        CharacterList.TXT_REL, #slots, playable, #pool))
    return rows, pool, "txt"
end

CharacterList.ROWS, CharacterList.RANDOM_POOL, CharacterList.SOURCE = load()

function CharacterList.flatten()
    if _flat then return _flat end
    _flat = {}
    for _, row in ipairs(CharacterList.ROWS) do
        for _, name in ipairs(row) do
            if type(name) == "string" and name:lower() == "none" then
                _flat[#_flat + 1] = "None"
            else
                _flat[#_flat + 1] = name
            end
        end
    end
    return _flat
end

function CharacterList._invalidate()
    _flat = nil
end

function CharacterList.reload()
    local rows, pool, source = load()
    for i = #CharacterList.ROWS, 1, -1 do CharacterList.ROWS[i] = nil end
    for i, row in ipairs(rows) do CharacterList.ROWS[i] = row end
    for i = #CharacterList.RANDOM_POOL, 1, -1 do
        CharacterList.RANDOM_POOL[i] = nil
    end
    for i, name in ipairs(pool) do CharacterList.RANDOM_POOL[i] = name end
    CharacterList.SOURCE = source
    if _flat then
        local fresh = {}
        for _, row in ipairs(CharacterList.ROWS) do
            for _, name in ipairs(row) do fresh[#fresh + 1] = name end
        end
        for i = #_flat, 1, -1 do _flat[i] = nil end
        for i, name in ipairs(fresh) do _flat[i] = name end
    end
    CharacterList.validate()
    return source
end

function CharacterList.pageCount()
    return math.ceil(#CharacterList.flatten() / CharacterList.PAGE_SIZE)
end

function CharacterList.pages()
    local flat = CharacterList.flatten()
    local out = {}
    for i = 1, #flat, CharacterList.PAGE_SIZE do
        local page = {}
        for j = i, math.min(i + CharacterList.PAGE_SIZE - 1, #flat) do
            page[#page + 1] = flat[j]
        end
        out[#out + 1] = page
    end
    return out
end

function CharacterList.isRandom(name)
    for _, n in ipairs(CharacterList.RANDOM_POOL) do
        if n == name then return true end
    end
    return false
end

function CharacterList.validate()
    local problems = {}
    local flat = CharacterList.flatten()
    local seen = {}
    for i, name in ipairs(flat) do
        if name ~= "None" then
            if seen[name] then
                problems[#problems + 1] = "ERROR duplicate name '" .. name
                    .. "' at flat positions " .. seen[name] .. " and " .. i
            else
                seen[name] = i
            end
        end
    end
    if flat[1] == "None" then
        problems[#problems + 1] = "WARNING first entry is None (initial preview will be empty)"
    end
    if #flat == 0 then
        problems[#problems + 1] = "WARNING roster is empty"
    end
    for ri, row in ipairs(CharacterList.ROWS) do
        if #row == 0 then
            problems[#problems + 1] = "WARNING row " .. ri .. " is empty"
        elseif #row > CharacterList.MAX_ROW then
            problems[#problems + 1] = "WARNING row " .. ri .. " has " .. #row
                .. " entries (convention is max " .. CharacterList.MAX_ROW .. ")"
        end
    end
    local inGrid = {}
    for _, name in ipairs(flat) do inGrid[name] = true end
    for _, name in ipairs(CharacterList.RANDOM_POOL) do
        if not inGrid[name] then
            problems[#problems + 1] = "WARNING random-pool name '" .. name
                .. "' has no grid card"
        end
    end
    for _, p in ipairs(problems) do
        print("[ReEngine] character list: " .. p)
    end
    return problems
end

CharacterList.SELECT_LIST = CharacterList.flatten()
CharacterList.HERO_LIST = CharacterList.RANDOM_POOL

CharacterList.validate()

return CharacterList
