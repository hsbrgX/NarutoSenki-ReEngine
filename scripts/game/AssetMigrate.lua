-- Migrates old asset folders to the current layout and reports what it did.
local Platform = require "game.Platform"

local AssetMigrate = {}
AssetMigrate.report = nil

local SUPPORT = { "Akamaru","Centipede","DogWall","Han",
  "ImmortalSasuke","Karasu","Kurama","MaskFudon","MaskKadon",
  "MaskRaidon","Parents","RikudoNaruto","RockLee","Roshi",
  "SageJiraiya","SageNaruto","Sanshouuo","Saso","Slug" }

local NEW_ASSETS = {
  "asset/UI/cloud_puff.png",
  "asset/UI/Panel/panel.png", "asset/UI/Panel/button.png",
  "asset/UI/Panel/spinner.png", "asset/UI/SelectLayer/blink.png",
  "asset/Font/Mileast.otf", "asset/Font/Morika.ttf",
  "asset/Font/Roboto-Regular.ttf",
  "asset/UI/Logo/xianzun.png",
  "asset/UI/Background/freebattle.png",
  "asset/UI/Background/watchmode.png",
  "asset/UI/Background/settings.png",
  "asset/UI/Background/credits.png",
  "asset/UI/Background/exit.png",
  "asset/Maps/mugen/Akatsuki/Akatsuki Stage.def",
  "asset/Maps/mugen/Akatsuki/Akatsuki Stage.sff",
  "asset/Maps/6.tmx", "asset/Maps/tile6.png",
  "asset/Maps/map_bg6.png",
}

local DEFAULT_CHARACTERS = [==[
# characters.txt - daftar karakter di layar pilih karakter.
#
# Satu baris di bawah = satu baris grid (maksimal 8 nama,
# dipisah koma). Urutan nama = urutan kartu di layar, dari
# kiri ke kanan, baris demi baris. Layarnya sendiri 7 kolom
# x 3 baris per halaman (21 kartu), jadi baris 8 nama di
# file ini TIDAK sejajar dengan baris di layar - ini cuma
# pengelompokan supaya gampang diedit.
#
# Tanda * di belakang nama = karakter itu boleh muncul
# sebagai musuh random / pengisi random. Tanpa * dia hanya
# bisa dipilih tangan di grid.
#
# None = slot kosong terkunci.
#
# Cara edit yang aman:
#   tambah karakter : ganti satu None dengan namanya
#   hapus karakter  : ganti namanya jadi None
# Jangan menghapus tokennya, nanti semua kartu sesudahnya
# bergeser. Baris terakhir boleh kurang dari 8; jangan
# ditambah None sampai penuh, nanti halamannya nambah.
# Nama peka huruf besar/kecil (Naruto, bukan naruto): nama
# folder, XML dan gambar dibangun dari tulisan ini.
# Menulis nama di sini saja belum menambah karakter - dia
# tetap butuh folder asset/Hero/<Nama> berisi XML, gambar
# select, ikon UI dan suara. Karakter baru yang foldernya
# ditaruh di asset/Hero akan ditawarkan game masuk slot
# kosong, dan pilihanmu ditulis ke file ini (satu kata
# berubah, backup di save/backup/characters.txt.bak).
# Karakter baru tidak masuk pool random: beri * sendiri
# di sini kalau memang boleh muncul random.
#
# Baris kosong dan baris berawalan # dilewati. Komentar
# juga boleh di belakang nama, diawali #.
# Kalau file ini hilang atau rusak, game memakai daftar
# bawaan dan menulis WARNING di session.log - perbaiki
# file ini, lalu restart game.

Naruto*, Sakura*, Sai*, Kakashi*, None, None, None, Shikamaru*  # baris 1 (kartu 1-8)
Ino*, Choji*, Asuma*, Kiba*, Hinata*, Shino*, Neji*, Tenten*  # baris 2 (kartu 9-16)
Lee*, None, None, None, None, None, Tobirama*, Hiruzen*  # baris 3 (kartu 17-24)
Minato*, Jiraiya*, Tsunade*, None, None, Deidara*, Kakuzu*, Hidan*  # baris 4 (kartu 25-32)
Tobi*, Konan*, None, Itachi*, Kisame*, None, None, None  # baris 5 (kartu 33-40)
None, None, Sasuke*, Karin*, Suigetsu*, Jugo*, None, None  # baris 6 (kartu 41-48)
None, Gaara*, None, Kankuro*, Chiyo*, None, None, None  # baris 7 (kartu 49-56)
None, None, None, None, None, None, None  # baris 8 (kartu 57-63)
]==]
local DEFAULT_PAUSE = [==[
# pause.txt - semua tulisan di menu pause.
#
# File ini dibaca ulang setiap kali pause dibuka, jadi editanmu
# langsung tampil di pause berikutnya tanpa restart game.
# Baris kosong dan baris berawalan # dilewati. Bagian kiri adalah
# kunci, jangan diganti; bagian kanan bebas diubah. Baris yang
# dihapus atau dikosongkan kembali ke tulisan bawaan, dan kalau
# file ini hilang pun pause tetap jalan dengan tulisan bawaan.
#
# Tulisan yang kepanjangan tidak error dan tidak dipotong -
# tulisannya dikecilkan sendiri sampai muat di tombolnya, tetap
# satu baris. Yang terlalu panjang jadi kecil, jadi tombol
# enaknya tetap pendek.
#
# Pengaturan:
#   font         file TTF khusus pause (bawaannya Morika; layar
#                lain tidak ikut berubah). Kalau file-nya hilang,
#                game memakai font menu, bukan layar kosong.
#   titleSize    ukuran judul PAUSE
#   buttonSize   ukuran tulisan tombol
#   color        warna tulisan: r,g,b atau r,g,b,a
font=asset/Font/Morika.ttf
titleSize=20
buttonSize=20
color=255,240,214

# Judul. Baris ini sengaja dikosongkan: kosong berarti ikut
# titles.txt (pause= di sana), jadi editan lamamu di titles.txt
# tidak ditimpa. Isi di sini kalau pause mau punya judul
# sendiri yang beda dari titles.txt.
title=

# Tombol pause, dari atas ke bawah. Back to Map Selection
# hanya tampil di Tester Mode; mode lain empat tombol tanpa
# itu. File lama tanpa baris backToMenu tetap jalan - tombol
# itu memakai tulisan bawaan "Back To Menu".
resume=Resume
backToCharSelection=Back to Char Selection
backToMapSelection=Back to Map Selection
backToGameMode=Back to Game Mode
backToMenu=Back To Menu
]==]
local DEFAULT_TIPS = [==[
# tips.txt - tip yang muncul acak di bar bawah layar loading.
#
# Satu tip per baris, sesederhana itu. Tulis baris baru di
# mana saja, hapus yang tidak disukai, ganti kata-katanya -
# file ini dibaca ulang di setiap loading, jadi editanmu
# langsung tampil di battle berikutnya tanpa restart game.
# Pilihan tip-nya acak, dan tip yang sama tidak muncul dua
# kali berturut-turut selama isinya lebih dari satu baris.
#
# Baris kosong dan baris berawalan # dilewati. Kalau file ini
# hilang atau kosong, loading tetap jalan, cuma tanpa tip.
# Awalan "Tip: " ditambahkan game sendiri, tidak perlu
# ditulis di sini.
#
# Usahakan satu tip tetap pendek (kira-kira di bawah 100
# huruf) supaya enak dibaca sekilas di bar bawah. Yang
# kepanjangan tidak error - tulisannya dikecilkan sampai
# muat - tapi jadi kecil dan susah dibaca.
#
# Isinya Bahasa Inggris santai, tapi ini file-mu: ganti ke
# Indonesia, campur, atau isi lelucon internal komunitas
# juga sah.

Skill 4's blue chakra has 3 segments, skill 5 has 2. One ougis eats one segment.
Chakra only fills from damage you deal and take. Standing around won't charge it.
Skill 4's chakra bar starts filling at LV2, skill 5's at LV4. Level up first, flex later.
Sometimes saving one chakra segment beats spending them all at once.
The AI breaks towers from the outside in: tower 3, then 2, the main tower last.
The AI only hits frogs when no enemy is around. Spot one, and the frog gets ditched.
Frog kills count separately from player kills, so your stats stay honest.
Bunshin and summons aren't forever. They vanish on their own after a while.
Surrendering after 15 minutes is judged on team kills. Ahead on kills? You can still win.
Endless Mode is a pure fight: no towers, no frogs, no minimap.
The Endless timer can be 5, 10, 20, 30 minutes, or unlimited. Timed games go to team kills.
Endless respawn is yours to set: Default, 5 seconds, or Instant if you want nonstop chaos.
In Endless, tap the score row in the top-right corner to pause.
In Testing, the News icon flips the CPU between Stay and AI. Stay is still, immortal, passive.
Testing starts both fighters at LV6 with full chakra, perfect for trying new skills.
Watch Mode lets the AI fight by itself. Great for judging characters you made.
Record shows a character's skills and rank. 300 bonds unlocks rank SSS.
The awakened button in Record moves to the next form, gone at the transformation chain's end.
Kiba: skill 1 mounts Akamaru, locks skill 1, and opens up skills 2 and 3.
Battle coins spend fine in the gear shop. Cheapest gear is 500, the pricey stuff 1000.
Double-tap the same stage thumbnail to confirm right away, no CONFIRM button needed.
The Select Stage grid holds 30 maps per page. Past that, page arrows show up on their own.
New maps automatically get a thumbnail and a name row in asset/Maps/names.txt.
Stage names are free to change in asset/Maps/names.txt. Edits load without a restart.
Screen titles and mode names can be changed in asset/UI/titles.txt.
This tip was picked at random from asset/UI/tips.txt. Add your own lines, one tip each.
A new character folder in asset/Hero gets detected by itself. Tap the blinking empty slot.
CHECK inspects one character, CHECK ALL everyone. The report also saves to save/validation.txt.
Hold a custom character card for 0.8 seconds on the select screen to remove it again.
Custom characters stay out of the random pool, so random picks keep the original roster.
Support sprites and transformation forms live in Hero/AdditionalCharacter.
The character adder writes into CharacterList.lua itself, auto-backup in save/backup/.
On the Rust version, Lua or XML edits reload on the spot, no reopening the app.
Settings live in the main menu: filter, volume, vibration, buttons and more.
The Sharp Sprite filter sharpens hero bodies only, Sharp Full sharpens everything.
Hide HUD hides all the UI for screenshots; characters and effects stay whole. Made for showing off.
If something crashes, one file tells the whole story: crash/session.log.
The setCinematic event in a skill 5 XML adds a cinematic camera zoom. 75 means 0.75 zoom.
setMonGo makes summoned monsters attack right away, no searching around first.
Record skill text can be edited in asset/UI/Record/labels.txt.
This loading spinner is just a PNG: asset/UI/Panel/spinner.png. Swap the picture if you like.
The character adder's blinking empty slot is a plain PNG too: asset/UI/SelectLayer/blink.png.
MONSTERKILL shakes like crazy on purpose. The other announcer text stays calm.
Statistics tracks playtime, battles, kills, assists, even frog kills.
Your save gets backed up automatically, so modding experiments need no nerves.
This loading screen skips with one tap, as long as the real work is already done.
Music and sound effects get their own volumes in the Rust version's settings panel.
The debug overlay in the settings panel shows FPS if a battle ever feels heavy.
]==]

local function root()
  if re_assets_root then return re_assets_root() end
  return "."
end

local exists = Platform.exists
local mkdir = Platform.mkdir
local function readAll(p)
  local f = io.open(p, "rb"); if not f then return nil end
  local s = f:read("*a"); f:close(); return s
end
local function writeAll(p, s)
  local f = io.open(p, "wb"); if not f then return false end
  f:write(s); f:close(); return true
end

-- Moves/renames known files, creates missing defaults, writes a report;
-- never deletes user files it does not recognise.
function AssetMigrate.run()
  local R = root()
  local actions, warnings = {}, {}
  local function act(s) actions[#actions+1] = s; print("[Migrasi] " .. s) end
  local function warn(s) warnings[#warnings+1] = s; print("[Migrasi] PERINGATAN: " .. s) end
  local function backup(rel)
    local src = R .. "/" .. rel
    local data = readAll(src); if not data then return end
    mkdir(R .. "/save/backup")
    local dst = R .. "/save/backup/" .. rel:gsub("/", "_") .. ".bak"
    if not exists(dst) then writeAll(dst, data) end
  end

  local function move(relFrom, relTo, label)
    local a, b = R .. "/" .. relFrom, R .. "/" .. relTo
    if not exists(a) then return end
    if exists(b) then
      warn(label .. ": " .. relFrom .. " dan " .. relTo ..
        " dua-duanya ada, tidak disentuh - hapus yang lama manual kalau sudah tidak dipakai")
      return
    end
    mkdir(b:match("^(.*)/[^/]*$"))
    if os.rename(a, b) then
      act(label .. ": " .. relFrom .. " -> " .. relTo)
    else
      warn(label .. " gagal memindah " .. relFrom .. " ke " .. relTo)
    end
  end
  local function createDefault(rel, text, label)
    local p = R .. "/" .. rel
    if exists(p) then return end
    mkdir(p:match("^(.*)/[^/]*$"))
    if writeAll(p, text) then act(label .. " dibuatkan default: " .. rel)
    else warn(label .. " hilang dan gagal dibuatkan: " .. rel) end
  end

  for _, name in ipairs(SUPPORT) do
    move("asset/Hero/" .. name,
         "asset/Hero/AdditionalCharacter/" .. name, "auto move")
  end

  if not exists(R .. "/asset/Maps/Tower/Tower01.plist") then
    warn("Tower bentuk baru belum ada - ekstrak paket aset-baru")
  end

  if exists(R .. "/Scripts") and exists(R .. "/scripts") then
    warn("folder Scripts/ (kapital) sisa versi lama masih ada; game memakai scripts/ huruf kecil - folder kapital boleh dihapus manual")
  end

  if not exists(R .. "/asset/Hero/characters.txt") then
    local oldList = readAll(R .. "/Scripts/game/CharacterList.lua")
      or readAll(R .. "/scripts/game/CharacterList.lua")
    local rowsText = oldList and oldList:match("ROWS%s*=%s*(%b{})")
    if rowsText and rowsText:find("Naruto", 1, true) then
      local pool = {}
      local poolText = oldList:match("RANDOM_POOL%s*=%s*(%b{})") or ""
      for name in poolText:gmatch('"([%w_]+)"') do pool[name] = true end
      local lines = { "# characters.txt - dibuat otomatis dari CharacterList.lua lama" }
      for row in rowsText:gmatch("%b{}") do
        local names = {}
        for name in row:gmatch('"([%w_]+)"') do
          names[#names+1] = name .. (pool[name] and "*" or "")
        end
        if #names > 0 then lines[#lines+1] = table.concat(names, ", ") end
      end
      if #lines > 1 then
        mkdir(R .. "/asset/Hero")
        if writeAll(R .. "/asset/Hero/characters.txt",
            table.concat(lines, "\n") .. "\n") then
          act("characters.txt dibuat dari roster lama CharacterList.lua")
        end
      end
    end
  end
  createDefault("asset/Hero/characters.txt", DEFAULT_CHARACTERS, "characters.txt")
  createDefault("asset/UI/pause.txt", DEFAULT_PAUSE, "pause.txt")
  createDefault("asset/UI/tips.txt", DEFAULT_TIPS, "tips.txt")

  local pausePath = R .. "/asset/UI/pause.txt"
  local pauseText = readAll(pausePath)
  if pauseText and pauseText:find(
      "backToCharSelection=Back To Char Selection", 1, true) then
    backup("asset/UI/pause.txt")
    pauseText = pauseText:gsub(
      "backToCharSelection=Back To Char Selection",
      "backToCharSelection=Back to Char Selection")
    if writeAll(pausePath, pauseText) then
      act("pause.txt: Back To Char Selection -> Back to Char Selection (backup di save/backup/)")
    end
  end
  if pauseText then
    local missing = {}
    for _, kv in ipairs({ "backToCharSelection=Back to Char Selection",
        "backToMapSelection=Back to Map Selection",
        "backToGameMode=Back to Game Mode",
        "backToMenu=Back To Menu" }) do
      local key = kv:match("^[^=]+")
      if not pauseText:find("\n" .. key .. "=", 1, true)
         and pauseText:sub(1, #key + 1) ~= key .. "=" then
        missing[#missing+1] = kv
      end
    end
    if #missing > 0 then
      backup("asset/UI/pause.txt")
      local f = io.open(pausePath, "ab")
      if f then
        f:write("\n# Ditambahkan otomatis saat update:\n" ..
          table.concat(missing, "\n") .. "\n")
        f:close()
        act("pause.txt lama dilengkapi " .. #missing ..
          " tombol baru (backup di save/backup/)")
      end
    end
  end

  move("asset/UI/Background/fb.png",
       "asset/UI/Background/freebattle.png", "auto rename bg menu")
  move("asset/UI/Background/ms.png",
       "asset/UI/Background/watchmode.png", "auto rename bg menu")
  move("asset/UI/Background/cd.png",
       "asset/UI/Background/credits.png", "auto rename bg menu")
  move("asset/UI/Background/ex.png",
       "asset/UI/Background/exit.png", "auto rename bg menu")
  if not exists(R .. "/asset/UI/Background/settings.png") then
    local src = exists(R .. "/asset/UI/Background/freebattle.png")
        and "asset/UI/Background/freebattle.png"
        or (exists(R .. "/asset/UI/Background/fb.png")
            and "asset/UI/Background/fb.png" or nil)
    local data = src and readAll(R .. "/" .. src) or nil
    if data and writeAll(R .. "/asset/UI/Background/settings.png",
        data) then
      act("bg menu: settings.png dibuatkan salinan " .. src)
    end
  end
  do
    local menuRel = "asset/UI/MainMenu/menu.txt"
    local menuText = readAll(R .. "/" .. menuRel)
    if menuText then
      local renameLine = {
        ["bg.freeBattle=asset/UI/Background/fb.png"] =
          "bg.freeBattle=asset/UI/Background/freebattle.png",
        ["bg.watchMode=asset/UI/Background/ms.png"] =
          "bg.watchMode=asset/UI/Background/watchmode.png",
        ["bg.setting=asset/UI/Background/fb.png"] =
          "bg.setting=asset/UI/Background/settings.png",
        ["bg.credits=asset/UI/Background/cd.png"] =
          "bg.credits=asset/UI/Background/credits.png",
        ["bg.exit=asset/UI/Background/ex.png"] =
          "bg.exit=asset/UI/Background/exit.png",
      }

      local changed, out, pos = 0, {}, 1
      while pos <= #menuText do
        local nl = menuText:find("\n", pos, true)
        local line, ending
        if nl then
          line, ending, pos = menuText:sub(pos, nl - 1), "\n", nl + 1
        else
          line, ending, pos = menuText:sub(pos), "", #menuText + 1
        end
        local bare = line:gsub("\r$", "")
        if renameLine[bare] then
          line = renameLine[bare] .. (bare ~= line and "\r" or "")
          changed = changed + 1
        end
        out[#out + 1] = line .. ending
      end
      menuText = table.concat(out)
      if changed > 0 then
        backup(menuRel)
        if writeAll(R .. "/" .. menuRel, menuText) then
          act("menu.txt: " .. changed
            .. " baris bg.* bawaan lama -> nama bg baru"
            .. " (backup di save/backup/)")
        else
          warn("menu.txt gagal ditulis ulang untuk nama bg baru")
        end
      end
    end
  end

  local missingNew = {}
  for _, rel in ipairs(NEW_ASSETS) do
    if not exists(R .. "/" .. rel) then missingNew[#missingNew+1] = rel end
  end
  if #missingNew > 0 then
    warn("aset baru belum ada (" .. #missingNew ..
      " file, mis. " .. missingNew[1] ..
      ") - ekstrak paket aset-baru di root NarutoSenkiReEngine, game tetap jalan tanpa itu")
  end

  local function appendKey(rel, key, line)
    local text = readAll(R .. "/" .. rel)
    if text and not text:find("\n" .. key, 1, true)
       and text:sub(1, #key) ~= key then
      backup(rel)
      local f = io.open(R .. "/" .. rel, "ab")
      if f then f:write(line .. "\n"); f:close()
        act(rel .. " dilengkapi baris " .. key) end
    end
  end

  appendKey("asset/UI/MainMenu/menu.txt", "label.setting=",
    "label.setting=SETTING")
  appendKey("asset/UI/MainMenu/menu.txt", "tip.setting=",
    "tip.setting=Adjust filter, volume, vibration and buttons")
  appendKey("asset/UI/MainMenu/menu.txt", "bg.setting=",
    "bg.setting=asset/UI/Background/settings.png")
  appendKey("asset/UI/titles.txt", "selectStage=",
    "selectStage=Select\\n  Stage")
  appendKey("asset/UI/titles.txt", "selectCharacter=",
    "selectCharacter=Select\\n  Character")
  appendKey("asset/Maps/names.txt", "6 =", "6 = Map 6")
  if not exists(R .. "/asset/Maps/names.txt") then
    warn("asset/Maps/names.txt tidak ada, nama map memakai bawaan")
  end

  local report = { actions = actions, warnings = warnings }
  AssetMigrate.report = report

  mkdir(R .. "/save")
  local lines = { "Migrasi asset otomatis - laporan" }
  for _, s in ipairs(actions) do lines[#lines+1] = "OK: " .. s end
  for _, s in ipairs(warnings) do lines[#lines+1] = "PERINGATAN: " .. s end
  if #actions == 0 and #warnings == 0 then
    lines[#lines+1] = "Asset sudah kompatibel, tidak ada yang diubah."
  end

  if #actions > 0 or not exists(R .. "/save/asset_migration_report.txt") then
    writeAll(R .. "/save/asset_migration_report.txt",
      table.concat(lines, "\n") .. "\n")
  end
  if #actions > 0 or #warnings > 0 then
    print(string.format("[Migrasi] selesai: %d tindakan, %d peringatan (detail save/asset_migration_report.txt)",
      #actions, #warnings))
  else
    print("[Migrasi] asset sudah kompatibel")
  end
  return report
end

return AssetMigrate
