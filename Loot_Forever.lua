-- BananaLoot / BananaLoot Raider: Forever-Teil der Kompatibilitaetsschicht (Gruppe, Loot, Chat, Bestaetigungsdialoge) und Diagnose /blfe.
-- Steht in der .toc direkt hinter Compat_Forever.lua. Dieselbe Datei liegt in BananaLoot/ und BananaLootRaider/ (die zuerst geladene Kopie gilt).
-- Im 1.12er Client macht die Datei nur Durchreicher: die BL-Namen rufen die alten Funktionen zur Laufzeit auf.
-- Regeln wie in Compat_Forever.lua: Blizzard-Funktionen werden nie ersetzt (Taint), nur fehlende Namen angelegt. Alle Funktionen
-- hier heissen BL...; das Portierungsskript (tools/port_bananaloot.py) stellt den Addon-Code darauf um.
-- Die Datei muss in Lua 5.0 UND 5.1 parsen (kein #, keine ... im Ausdruck, kein select).

local G = _G or getfenv(0)
-- Namen und Zustaende von Einheiten koennen in Forever "geheime Werte" sein (Vergleich, Nachschlagen und if werfen dann Fehler):
-- dann nil liefern, als waere nichts bekannt. Im 1.12er Client reine Durchreicher.
-- Steht vor BLF_LOADED, damit die Namen auch da sind, wenn das andere Addon noch eine aeltere Kopie geladen hat.
G.BLUnitName = function(unit)
  local n = G.UnitName(unit)
  if G.issecretvalue and G.issecretvalue(n) then return nil end
  return n
end
G.BLUnitFlag = function(fname, a, b)
  local f = G[fname]
  if not f then return nil end
  local r
  if b then r = f(a, b) else r = f(a) end
  if G.issecretvalue and G.issecretvalue(r) then return nil end
  return r
end
G.BLUnitClass = function(unit)
  local _, c = G.UnitClass(unit)
  if G.issecretvalue and G.issecretvalue(c) then return nil end
  return c
end

if G.BLF_LOADED then return end
G.BLF_LOADED = true

local function flog(s) if G.BBFLog then G.BBFLog(s) end end

-- ================================================================ 1.12er Client: Durchreicher
-- Forever-Client erkennen: moderne API UND Interface-Nummer > 12000 (ein 1.12er Client, der C_ChatInfo mitbringt, zaehlt nicht)
local function isForeverClient()
  if not G.C_ChatInfo then return false end
  if type(G.GetBuildInfo) ~= "function" then return true end
  local _, _, _, iface = G.GetBuildInfo()
  return (tonumber(iface) or 0) > 12000
end
if not isForeverClient() then
  G.BLNorm = function(n) return n end
  -- BL_ChatHook / BL_AddonHook: der Testlauf von BananaLoot leitet Ausgaben hier um (statt globale Funktionen zu ersetzen)
  G.BLSendChatReal = function(msg, chatType, lang, target) return G.SendChatMessage(msg, chatType, lang, target) end
  G.BLSendAddonReal = function(prefix, msg, channel, target) return G.SendAddonMessage(prefix, msg, channel, target) end
  G.BLSendChat = function(msg, chatType, lang, target)
    local h = G.BL_ChatHook
    if h then return h(msg, chatType, lang, target) end
    return G.BLSendChatReal(msg, chatType, lang, target)
  end
  G.BLSendAddon = function(prefix, msg, channel, target)
    local h = G.BL_AddonHook
    if h then return h(prefix, msg, channel, target) end
    return G.BLSendAddonReal(prefix, msg, channel, target)
  end
  G.BLPlaySound = function(name) return G.PlaySound(name) end
  G.BLGetLootMethod = function() return G.GetLootMethod() end
  G.BLSetLootMethod = function(a, b) return G.SetLootMethod(a, b) end
  G.BLMasterCandidate = function(a, b) return G.GetMasterLootCandidate(a, b) end
  G.BLLootSlotInfo = function(slot) return G.GetLootSlotInfo(slot) end
  G.BLRaidRoster = function(i) return G.GetRaidRosterInfo(i) end
  G.BLPopupDialogs = G.StaticPopupDialogs
  G.BLPopupShow = function(a, b, c, d) return G.StaticPopup_Show(a, b, c, d) end
  G.BLCreateSlider = function(name, parent) return G.BBCreateFrame("Slider", name, parent, "UIPanelScrollBarTemplate") end
  G.BLChatInsert = function(link)
    local eb = G.ChatFrameEditBox
    if eb and eb:IsVisible() then eb:Insert(link) return true end
    return false
  end
  return
end

-- ================================================================ Forever
local function shim(name, fn)
  if rawget(G, name) == nil then G[name] = fn end
end
local function viaC(tbl, fname)
  local t = G[tbl]
  if type(t) == "table" and type(t[fname]) == "function" then return t[fname] end
  return nil
end

-- Namen: Forever haengt bei fremden Realms "-Realm" an
local function norm(n)
  if G.issecretvalue and G.issecretvalue(n) then return nil end
  if type(n) ~= "string" then return n end
  return (string.gsub(n, "%-.*$", ""))
end
G.BLNorm = norm

-- ---------------------------------------------------------------- Gruppe / Raid
shim("GetNumRaidMembers", function()
  if G.IsInRaid and G.IsInRaid() and G.GetNumGroupMembers then return G.GetNumGroupMembers() end
  return 0
end)
shim("GetNumPartyMembers", function()
  if G.IsInRaid and G.IsInRaid() then return 0 end
  if G.GetNumSubgroupMembers then return G.GetNumSubgroupMembers() end
  return 0
end)
-- IsRaidLeader()/IsPartyLeader() liefern in 1.12 1 oder nil
shim("IsRaidLeader", function()
  if G.IsInRaid and G.IsInRaid() and G.UnitIsGroupLeader and G.UnitIsGroupLeader("player") then return 1 end
  return nil
end)
shim("IsPartyLeader", function()
  if G.IsInRaid and G.IsInRaid() then return nil end
  if G.UnitIsGroupLeader and G.UnitIsGroupLeader("player") then return 1 end
  return nil
end)

function G.BLRaidRoster(i)
  local name, rank, subgroup, level, class, fileName, zone, online, isDead, role, isML = G.GetRaidRosterInfo(i)
  return norm(name), rank, subgroup, level, class, fileName, zone, online, isDead, role, isML
end

-- ---------------------------------------------------------------- Addon-Nachrichten und Chat
-- Nur registrierte Prefixe werden empfangen: gleich beim Laden anmelden
local registered = {}
local function registerPrefix(p)
  if registered[p] then return end
  registered[p] = true
  pcall(C_ChatInfo.RegisterAddonMessagePrefix, p)
end
registerPrefix("BananaLoot")

function G.BLSendAddonReal(prefix, msg, channel, target)
  registerPrefix(prefix)
  if msg and string.len(msg) > 255 then
    flog("Addon-Nachricht zu lang (" .. string.len(msg) .. " Bytes), nicht gesendet: " .. string.sub(msg, 1, 40))
    return false
  end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, prefix, msg, channel, target)
  if not ok then flog("SendAddonMessage Fehler: " .. tostring(res)) return false end
  return res
end

function G.BLSendAddon(prefix, msg, channel, target)
  local h = G.BL_AddonHook
  if h then return h(prefix, msg, channel, target) end
  return G.BLSendAddonReal(prefix, msg, channel, target)
end

function G.BLSendChatReal(msg, chatType, lang, target)
  local f = G.SendChatMessage
  if type(f) ~= "function" then f = viaC("C_ChatInfo", "SendChatMessage") end
  if not f then flog("Chat senden: keine Funktion") return end
  local ok, err = pcall(f, msg, chatType, lang, target)
  if not ok then flog("SendChatMessage(" .. tostring(chatType) .. ") Fehler: " .. tostring(err)) end
end

-- Beitraege in oeffentliche Kanaele (LFM im Weltkanal): Forever laesst sie nur durch, wenn ein Klick/Tastendruck sie ausloest;
-- ein Zeitgeber wird blockiert (Beobachtung bei BananaGuild). Darum: Beitrag senden und das Echo im Kanal abwarten. Bleibt es aus,
-- wartet der Beitrag ab dann auf den naechsten Klick in die Spielwelt bzw. die naechste Bewegungs-/Fertigkeitstaste und geht
-- dabei mit raus (Mitlesen per hooksecurefunc, nichts wird ersetzt). Ein Klick auf den Start-Knopf sendet direkt.
local ch = { pending = nil, want = nil, queuedAt = 0, fired = 0, last = "noch kein Kanal-Beitrag", installed = false }
G.BLChannelPost = ch
local function chatNote(de, en)
  if G.DEFAULT_CHAT_FRAME then
    G.DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99[BananaLoot]|r " .. ((G.GetLocale and G.GetLocale() == "deDE") and de or en))
  end
end
local function chMode()
  local db = G.BananaLoot_DB
  return db and db.foreverChannelMode
end
local function setChMode(m)
  local db = G.BananaLoot_DB
  if db then db.foreverChannelMode = m end
end

local function chFire()
  local w = ch.want
  if not w then return end
  if GetTime() - ch.queuedAt > 900 then ch.want = nil return end   -- seit 15 Minuten kein Klick: verwerfen
  ch.want = nil
  ch.fired = ch.fired + 1
  G.BLSendChatReal(w.msg, "CHANNEL", w.lang, w.target)
  ch.pending = { msg = w.msg, t = GetTime(), hook = true }
end

local function chInstall()
  if ch.installed or not G.hooksecurefunc then return end
  ch.installed = true
  local names = { "MoveForwardStart", "MoveBackwardStart", "StrafeLeftStart", "StrafeRightStart", "TurnLeftStart", "TurnRightStart",
    "JumpOrAscendStart", "CameraOrSelectOrMoveStart", "TurnOrActionStart", "UseAction", "ToggleAutoRun" }
  local ok = {}
  for i = 1, table.getn(names) do
    local n = names[i]
    if type(G[n]) == "function" and pcall(G.hooksecurefunc, n, chFire) then ok[table.getn(ok) + 1] = n end
  end
  if G.WorldFrame and G.WorldFrame.HookScript then
    if pcall(G.WorldFrame.HookScript, G.WorldFrame, "OnMouseDown", chFire) then ok[table.getn(ok) + 1] = "WorldFrame:OnMouseDown" end
  end
  ch.names = ok
  flog("Kanal-Beitraege beim Klick mitsenden: eingehaengt in " .. table.concat(ok, ", "))
end

local chf = G.BBCreateFrame("Frame", "BananaLootForeverChannelWatch")
pcall(chf.RegisterEvent, chf, "CHAT_MSG_CHANNEL")
pcall(chf.RegisterEvent, chf, "PLAYER_LOGIN")
chf:SetScript("OnEvent", function(self, ev, a1, a2)
  if ev == "PLAYER_LOGIN" then chInstall() return end
  local p = ch.pending
  if p and a1 and a2 and norm(a2) == G.UnitName("player") and string.sub(a1, 1, 25) == string.sub(p.msg, 1, 25) then
    ch.pending = nil
    ch.last = "Beitrag im Kanal angekommen (" .. (p.hook and "beim Klick mitgesendet" or "direkt") .. ")"
    flog(ch.last)
    if p.hook then setChMode("hook") end
  end
end)
chf:SetScript("OnUpdate", function(self, elapsed)
  local p = ch.pending
  if not p or GetTime() - p.t < 5 then return end
  ch.pending = nil
  if p.hook then
    ch.last = "auch das Mitsenden beim Klick kam nicht an"
    flog(ch.last)
    chatNote("Der Kanal-Beitrag kam auch beim Klick nicht an (Kanal beigetreten? /blfe zeigt das Protokoll).", "The channel post did not arrive with the click either (joined the channel? /blfe shows the log).")
  elseif p.click then
    ch.last = "Beitrag per Klick nicht im Kanal angekommen"
    flog(ch.last)
  else
    ch.last = "Zeitgeber-Beitrag blockiert: ab jetzt Mitsenden beim naechsten Klick"
    flog(ch.last)
    setChMode("hook")
    ch.want = { msg = p.msg, lang = p.lang, target = p.target }
    ch.queuedAt = GetTime()
    chatNote("Der Client sperrt automatische Kanal-Beitraege: der LFM-Text geht ab jetzt beim naechsten Klick in die Spielwelt bzw. bei der naechsten Bewegungstaste raus.",
      "The client blocks automatic channel posts: the LFM text now goes out with your next click into the world or the next movement key.")
  end
end)

function G.BLSendChat(msg, chatType, lang, target)
  local h = G.BL_ChatHook
  if h then return h(msg, chatType, lang, target) end
  if chatType == "CHANNEL" then
    if chMode() == "hook" then
      ch.want = { msg = msg, lang = lang, target = target }
      ch.queuedAt = GetTime()
      flog("Kanal-Beitrag wartet auf den naechsten Klick: " .. string.sub(msg, 1, 50))
      return
    end
    -- Klick auf "Start" sendet direkt; Zeitgeber-Beitraege werden am fehlenden Echo erkannt
    G.BLSendChatReal(msg, chatType, lang, target)
    ch.pending = { msg = msg, t = GetTime(), lang = lang, target = target, click = G.BL_LFMClick }
    return
  end
  return G.BLSendChatReal(msg, chatType, lang, target)
end

-- Chat-Eingabefeld: Gegenstandslink einfuegen (Shift-Klick)
function G.BLChatInsert(link)
  local eb = (G.ChatEdit_GetActiveWindow and G.ChatEdit_GetActiveWindow()) or G.ChatFrame1EditBox
  if eb and eb.IsVisible and eb:IsVisible() and eb.Insert then eb:Insert(link) return true end
  return false
end

-- Scrollleiste neben einer eigenen Liste: 1.12 nutzt die Vorlage UIPanelScrollBarTemplate. Gibt es sie in Forever nicht,
-- entsteht ein schlichter senkrechter Schieberegler (die Knoepfe oben/unten fehlen dann; der Code prueft sie auf nil).
function G.BLCreateSlider(name, parent)
  local ok, f = pcall(G.BBCreateFrame, "Slider", name, parent, "UIPanelScrollBarTemplate")
  if ok and f then return f end
  flog("UIPanelScrollBarTemplate fehlt, einfacher Regler fuer " .. tostring(name))
  f = G.BBCreateFrame("Slider", name, parent)
  f:SetOrientation("VERTICAL")
  f:SetWidth(16)
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
    tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 } })
  f:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
  return f
end

-- ---------------------------------------------------------------- Sounds (1.12: Namen, Forever: Nummern aus SOUNDKIT)
local SOUND_ALIAS = {
  igMainMenuOptionCheckBoxOn = "IG_MAINMENU_OPTION_CHECKBOX_ON",
  RaidWarning = "RAID_WARNING",
  LEVELUP = "UI_LEVELUP",
  AuctionWindowOpen = "AUCTION_WINDOW_OPEN",
}
function G.BLPlaySound(name)
  local id = name
  if type(name) == "string" then
    local kit = G.SOUNDKIT
    if type(kit) ~= "table" then return end
    local key = SOUND_ALIAS[name]
    if not key then
      key = string.upper((string.gsub(name, "(%l)(%u)", "%1_%2")))
    end
    id = kit[key]
    if not id and name == "LEVELUP" then id = kit.LEVEL_UP end
  end
  if type(id) == "number" then pcall(G.PlaySound, id) end
end

-- ---------------------------------------------------------------- Beute-Methode, Meister-Plunderer, Beute-Fenster
local METHOD_BY_NUM = { [0] = "freeforall", [1] = "roundrobin", [2] = "master", [3] = "group", [4] = "needbeforegreed", [5] = "personalloot" }
local NUM_BY_METHOD = { freeforall = 0, roundrobin = 1, master = 2, group = 3, needbeforegreed = 4, personalloot = 5 }

-- 1.12: GetLootMethod() -> "master", partyID (0 = ich), raidID. Forever: Zahl (Enum.LootMethod) und evtl. keine IDs.
local function rawLootMethod()
  local f = G.GetLootMethod
  if type(f) ~= "function" then f = viaC("C_PartyInfo", "GetLootMethod") end
  if not f then return nil end
  return f()
end
function G.BLGetLootMethod()
  local method, partyID, raidID = rawLootMethod()
  if type(method) == "number" then method = METHOD_BY_NUM[method] or tostring(method) end
  if method == "master" and partyID == nil and raidID == nil then
    -- keine IDs geliefert: der Gruppenleiter ist in aller Regel der Meister-Plunderer; sicher ist das nicht (siehe /blfe)
    local lead = G.UnitIsGroupLeader and G.UnitIsGroupLeader("player")
    if lead then
      if G.IsInRaid and G.IsInRaid() then
        for i = 1, G.GetNumGroupMembers() do
          if G.UnitIsUnit("raid" .. i, "player") then raidID = i break end
        end
      else
        partyID = 0
      end
    end
  end
  return method, partyID, raidID
end

function G.BLSetLootMethod(method, who)
  local f = G.SetLootMethod
  if type(f) == "function" then return f(method, who) end
  local c = viaC("C_PartyInfo", "SetLootMethod")
  if not c then return end
  local n = NUM_BY_METHOD[method]
  if n == nil then return end
  return c(n, who)
end

-- 1.12 (ein Argument): GetMasterLootCandidate(index). Forever: (slot, index). Namen ohne Realm zurueckgeben.
function G.BLMasterCandidate(a, b)
  local f = G.GetMasterLootCandidate
  if type(f) ~= "function" then f = viaC("C_Loot", "GetMasterLootCandidate") end
  if not f then return nil end
  return norm(f(a, b))
end

-- 1.12: Textur, Name, Anzahl, Qualitaet, gesperrt. Forever: Textur, Name, Anzahl, Waehrungs-ID, Qualitaet, gesperrt, ...
function G.BLLootSlotInfo(slot)
  local f = G.GetLootSlotInfo
  if type(f) ~= "function" then f = viaC("C_Loot", "GetLootSlotInfo") end
  if not f then return nil end
  local a, b, c, d, e, f6 = f(slot)
  if type(e) == "number" then return a, b, c, e, f6 end
  return a, b, c, d, e
end

-- ================================================================ eigene Bestaetigungsdialoge
-- StaticPopupDialogs mit eigenen Eintraegen zu fuellen "tainted" Blizzards Popup-Code. Darum ein eigenes kleines Fenster mit
-- derselben Schnittstelle (text, button1, button2, OnAccept, OnCancel, hasEditBox, maxLetters, EditBoxOnEnterPressed,
-- EditBoxOnEscapePressed, hideOnEscape; BLPopupShow(which, text1, text2, data)).
G.BLPopupDialogs = {}
local dlg
local function popupText(d, t1, t2)
  local txt = d.text or ""
  local ok, out = pcall(string.format, txt, t1 or "", t2 or "")
  if ok then return out end
  return txt
end

local function closePopup(accept)
  if not dlg or not dlg.d then return end
  local d, data = dlg.d, dlg.data
  dlg.d = nil
  dlg:Hide()
  local fn = accept and d.OnAccept or d.OnCancel
  if fn then fn(data) end
end

local function buildPopup()
  dlg = G.BBCreateFrame("Frame", "BananaLootPopup", G.UIParent)
  dlg:SetFrameStrata("FULLSCREEN_DIALOG")
  dlg:SetWidth(380) dlg:SetHeight(140)
  dlg:SetPoint("CENTER", G.UIParent, "CENTER", 0, 120)
  dlg:EnableMouse(true)
  dlg:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
  dlg.text = dlg:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  dlg.text:SetPoint("TOP", dlg, "TOP", 0, -22)
  dlg.text:SetWidth(330)
  dlg.b1 = G.BBCreateFrame("Button", "BananaLootPopupButton1", dlg, "UIPanelButtonTemplate")
  dlg.b1:SetWidth(120) dlg.b1:SetHeight(24)
  dlg.b1:SetScript("OnClick", function() closePopup(true) end)
  dlg.b2 = G.BBCreateFrame("Button", "BananaLootPopupButton2", dlg, "UIPanelButtonTemplate")
  dlg.b2:SetWidth(120) dlg.b2:SetHeight(24)
  dlg.b2:SetScript("OnClick", function() closePopup(false) end)
  dlg.editBox = G.BBCreateFrame("EditBox", "BananaLootPopupEditBox", dlg, "InputBoxTemplate")
  dlg.editBox:SetWidth(200) dlg.editBox:SetHeight(20)
  dlg.editBox:SetAutoFocus(false)
  dlg.editBox:SetScript("OnEnterPressed", function()
    local d = dlg.d
    if d and d.EditBoxOnEnterPressed then
      d.EditBoxOnEnterPressed(dlg.data)
      if dlg.d == d then dlg.d = nil dlg:Hide() end
    elseif d then
      closePopup(true)
    end
  end)
  dlg.editBox:SetScript("OnEscapePressed", function()
    local d = dlg.d
    if d and d.EditBoxOnEscapePressed then d.EditBoxOnEscapePressed(dlg.data) end
    if dlg.d then closePopup(false) end
  end)
  dlg:EnableKeyboard(true)
  dlg:SetScript("OnKeyDown", function()
    local key = G.arg1
    if dlg.SetPropagateKeyboardInput then pcall(dlg.SetPropagateKeyboardInput, dlg, true) end
    if key == "ESCAPE" and dlg.d and dlg.d.hideOnEscape then
      if dlg.SetPropagateKeyboardInput then pcall(dlg.SetPropagateKeyboardInput, dlg, false) end
      closePopup(false)
    end
  end)
  dlg:Hide()
end

function G.BLPopupShow(which, text1, text2, data)
  local d = G.BLPopupDialogs[which]
  if not d then flog("Dialog fehlt: " .. tostring(which)) return end
  if not dlg then buildPopup() end
  dlg.d, dlg.data = d, data
  dlg.which = which
  dlg.text:SetText(popupText(d, text1, text2))
  local h = 22 + dlg.text:GetHeight() + 20
  if d.hasEditBox then
    dlg.editBox:ClearAllPoints()
    dlg.editBox:SetPoint("TOP", dlg.text, "BOTTOM", 0, -12)
    dlg.editBox:SetText("")
    if d.maxLetters then dlg.editBox:SetMaxLetters(d.maxLetters) end
    dlg.editBox:Show()
    h = h + 32
  else
    dlg.editBox:Hide()
  end
  local two = d.button2 and d.button2 ~= ""
  dlg.b1:SetText(d.button1 or "")
  dlg.b1:ClearAllPoints()
  if two then
    dlg.b2:SetText(d.button2)
    dlg.b2:Show()
    dlg.b1:SetPoint("BOTTOMRIGHT", dlg, "BOTTOM", -6, 18)
    dlg.b2:ClearAllPoints()
    dlg.b2:SetPoint("BOTTOMLEFT", dlg, "BOTTOM", 6, 18)
  else
    dlg.b2:Hide()
    dlg.b1:SetPoint("BOTTOM", dlg, "BOTTOM", 0, 18)
  end
  dlg:SetHeight(h + 40)
  dlg:Show()
  dlg:Raise()
  if d.hasEditBox then dlg.editBox:SetFocus() end
  return dlg
end

-- ================================================================ Diagnose: /blfe
-- Ergebnis von pcall (als Tabelle) lesbar machen
local function packed(t)
  local n = 0
  for i = 1, 14 do if t[i] ~= nil then n = i end end
  local parts = {}
  for i = 1, n do parts[i] = tostring(t[i]) end
  return n .. " Werte: " .. table.concat(parts, " | ")
end
local function has(name)
  local v = G[name]
  if v == nil then return name .. ": FEHLT" end
  return name .. ": da (" .. type(v) .. ")"
end
local function hasIn(tbl, name)
  local t = G[tbl]
  if type(t) ~= "table" then return tbl .. ": FEHLT" end
  if t[name] == nil then return tbl .. "." .. name .. ": FEHLT" end
  return tbl .. "." .. name .. ": da"
end

local function diag()
  local o = { "== BananaLoot Forever-Diagnose ==" }
  local function add(x) o[table.getn(o) + 1] = x end
  add("BananaLoot geladen: " .. tostring(G.BananaLoot ~= nil) .. (G.BananaLoot and ("  Version " .. tostring(G.BananaLoot.VERSION)) or ""))
  add("BananaLoot Raider geladen: " .. tostring(G.BananaLootRaider ~= nil) .. (G.BananaLootRaider and ("  Version " .. tostring(G.BananaLootRaider.VERSION)) or ""))
  add("")
  add("-- Gruppe --")
  add("IsInRaid " .. tostring(G.IsInRaid and G.IsInRaid()) .. "  IsInGroup " .. tostring(G.IsInGroup and G.IsInGroup()))
  add("GetNumRaidMembers (Shim) " .. tostring(G.GetNumRaidMembers and G.GetNumRaidMembers()) .. "  GetNumPartyMembers (Shim) " .. tostring(G.GetNumPartyMembers and G.GetNumPartyMembers()))
  add("IsRaidLeader (Shim) " .. tostring(G.IsRaidLeader and G.IsRaidLeader()) .. "  UnitIsGroupLeader " .. tostring(G.UnitIsGroupLeader and G.UnitIsGroupLeader("player")))
  add("GetRaidRosterInfo(1): " .. packed({ pcall(G.GetRaidRosterInfo, 1) }))
  add("")
  add("-- Beute --")
  add(has("GetLootMethod") .. "   " .. hasIn("C_PartyInfo", "GetLootMethod") .. "   " .. hasIn("C_PartyInfo", "SetLootMethod") .. "   " .. has("SetLootMethod"))
  add("roh: " .. packed({ pcall(rawLootMethod) }))
  add("BLGetLootMethod: " .. packed({ pcall(G.BLGetLootMethod) }))
  add(has("GetMasterLootCandidate") .. "   " .. has("GiveMasterLoot") .. "   " .. has("GetNumLootItems") .. "   " .. has("GetLootSlotLink") .. "   " .. has("GetLootSlotInfo"))
  add("C_Loot: " .. tostring(type(G.C_Loot)))
  add("Beute-Fenster offen: " .. tostring(G.LootFrame and G.LootFrame.IsShown and G.LootFrame:IsShown()))
  local okn, n = pcall(G.GetNumLootItems)
  add("GetNumLootItems: " .. tostring(okn) .. " " .. tostring(n))
  if okn and tonumber(n) and n > 0 then
    add("GetLootSlotInfo(1) roh: " .. packed({ pcall(G.GetLootSlotInfo, 1) }))
    add("BLLootSlotInfo(1):      " .. packed({ pcall(G.BLLootSlotInfo, 1) }))
    add("GetLootSlotLink(1): " .. tostring(G.GetLootSlotLink and G.GetLootSlotLink(1)))
    add("Kandidaten (Slot 1): ")
    for i = 1, 6 do add("   " .. i .. ": " .. packed({ pcall(G.GetMasterLootCandidate, 1, i) }) .. "   ein Argument: " .. packed({ pcall(G.GetMasterLootCandidate, i) })) end
  end
  add("")
  add("-- Kanal-Beitraege (LFM) --")
  add("Modus (nil = direkt senden und pruefen, hook = beim naechsten Klick/Taste): " .. tostring(G.BananaLoot_DB and G.BananaLoot_DB.foreverChannelMode))
  add("eingehaengt in: " .. tostring(ch.names and table.concat(ch.names, ", ")) .. "   mitgesendet: " .. tostring(ch.fired) .. "   wartet: " .. tostring(ch.want ~= nil))
  add("letzte Pruefung: " .. tostring(ch.last))
  add("")
  add("-- Chat / Addon-Nachrichten --")
  add(has("SendChatMessage") .. "   " .. hasIn("C_ChatInfo", "SendChatMessage") .. "   " .. hasIn("C_ChatInfo", "SendAddonMessage"))
  add("Prefix BananaLoot angemeldet: " .. tostring(C_ChatInfo.IsAddonMessagePrefixRegistered and C_ChatInfo.IsAddonMessagePrefixRegistered("BananaLoot")))
  add(has("ChatEdit_GetActiveWindow") .. "   " .. has("ChatFrame1EditBox"))
  add("SOUNDKIT: " .. type(G.SOUNDKIT) .. "   RAID_WARNING=" .. tostring(G.SOUNDKIT and G.SOUNDKIT.RAID_WARNING))
  add("")
  add("-- Handel / Taschen --")
  add(has("GetTradePlayerItemLink") .. "   " .. has("GetTradeTargetItemLink") .. "   " .. has("GetContainerItemLink") .. "   " .. has("GetItemInfo"))
  add("")
  add("-- Ereignis-Umleitungen und Meldungen (Protokoll) --")
  local FE = G.BananaForever
  if FE and FE.log then
    local first = math.max(1, table.getn(FE.log) - 60)
    for i = first, table.getn(FE.log) do add(FE.log[i]) end
  end
  if FE and FE.Report then add("") add(FE.Report()) end
  return table.concat(o, "\n")
end

G.SLASH_BLFE1 = "/blfe"
G.SlashCmdList["BLFE"] = function(msg)
  if msg == "auto" then
    -- Kanal-Beitraege wieder direkt versuchen
    if G.BananaLoot_DB then G.BananaLoot_DB.foreverChannelMode = nil end
    if G.DEFAULT_CHAT_FRAME then G.DEFAULT_CHAT_FRAME:AddMessage("BananaLoot: Modus zurueckgesetzt, der naechste Kanal-Beitrag wird wieder direkt gesendet und geprueft") end
    return
  end
  local FE = G.BananaForever
  local text = diag()
  if FE and FE.ShowText then FE.ShowText(text) else
    local out = G.DEFAULT_CHAT_FRAME
    if out then out:AddMessage("BananaLoot Forever: Diagnose braucht Compat_Forever.lua 0.8.0") end
  end
end
