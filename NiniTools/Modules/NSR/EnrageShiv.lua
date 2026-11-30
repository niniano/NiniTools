local ADDON_NAME, NT = ...
if not NT then return end

-- 2.8.24 쐐기 격노 → 독칼 알림 (사용자 11/30 「니니툴에 알림 해보자 · exboss나 나오리마인더 연동」)
--
-- 한밤(12.x)에서는 적 이름표의 시전 주문 · 버프 값이 비밀값이라 애드온이 직접 "격노"를 못 읽는다.
-- EXBoss 는 쐐기 잡몹 시전을 자기 데이터로 알아보고 EXBOSS_TRASH_OBSERVED_CAST_START 에
-- spellID 를 실어 보낸다 (NiniTools 생존기 알림이 이미 같은 이벤트를 씀).
--   1) 그 spellID 가 격노 시전이면 → 「곧 격노 · 독칼 준비」
--   2) 같은 이름표(unit)의 시전이 끝나면(UNIT_SPELLCAST_SUCCEEDED · unit 만 씀, 주문 값은 안 봄) → 「독칼!」 + 음성
--   3) 끊기면(INTERRUPTED) 알림 지움
-- 그래서 EXBoss 가 알아보는 시전만 된다. 쌓이는 버프(게걸스러운 후손 굶주림 · 새끼 곰이 죽어서 걸리는 어미 곰)는
-- 시전이 없어서 못 잡는다. /nini shiv debug 로 EXBoss 가 알려 주는 잡몹 시전 번호를 볼 수 있다.

local M = {}
NT.EnrageShiv = M

local EVENT = "EXBOSS_TRASH_OBSERVED_CAST_START"
local OWNER = "NiniTools.EnrageShiv"
local CAST_WINDOW = 6.0     -- 시전 시작 뒤 이 안에 끝나야 「격노 걸림」
local SHOW_READY = 2.5
local SHOW_GO = 3.0

-- 시즌 2 쐐기 격노 (해제 가능) · 이름은 게임 안에서 주문 이름으로 바꿔 보여 줌
-- EXBoss v26.11.28 데이터(EXBossData/TrashCDPreset · TrashCDData)에서 「激怒」로 표시된 잡몹 시전만 EXBoss 가 알려 줌:
--   密谋小径(죽음의 골목) 破坏魔惩罚者 1294770 · 诸王之眠(왕들의 안식처) 影裔勇士 269976 · 塞塔里斯神庙(세스랄리스 사원) 暴怒云气 1293464
-- Fel Rage 1214922 · Bestial Wrath 1246865 · Ravenous Claws · Mother's Wrath 는 EXBoss 데이터에 없음 → 못 잡음
-- 게임 안에서는 EXBoss 프리셋을 읽어 「激怒」 항목을 더 찾음 (EXBoss 가 데이터를 늘리면 따라감)
local ENRAGE = {
  [1294770] = { name = "Demonic Frenzy", where = "죽음의 골목 · Shivan Punisher" },
  [269976]  = { name = "Ancestral Fury", where = "왕들의 안식처 · Shadow-Borne Champion" },
  [1293464] = { name = "1293464", where = "세스랄리스 사원" },
}
M.ENRAGE = ENRAGE

local function loadFromEXBoss()
  local P = _G.EXBOSS_TRASH_CD_PRESET
  if type(P) ~= "table" then return 0 end
  local n = 0
  for _, npcs in pairs(P) do
    if type(npcs) == "table" then
      for _, spells in pairs(npcs) do
        if type(spells) == "table" then
          for sid, cfg in pairs(spells) do
            if type(cfg) == "table" and (cfg.voice1Label == "激怒" or tostring(cfg.customName or ""):find("激怒", 1, true))
                and tonumber(sid) and not ENRAGE[tonumber(sid)] then
              ENRAGE[tonumber(sid)] = { name = tostring(sid), where = "EXBoss" }
              n = n + 1
            end
          end
        end
      end
    end
  end
  return n
end

-- 격노 해제: 도적 독칼 · 드루이드 달래기 · 사냥꾼 평정의 사격
local DISPELS = {
  { id = 5938,  ko = "독칼" },
  { id = 2908,  ko = "달래기" },
  { id = 19801, ko = "평정의 사격" },
}

local registered = false
local debugOn = false
local pending = {}          -- unit -> { sid, at, token }
local tokenSeq = 0
local frame, text

local function kickDB() return NT.GetKickDB and NT:GetKickDB() or nil end

function M:IsEnabled()
  local db = kickDB()
  return not (type(db) == "table" and db.enrageShiv == false)
end

local function dispelName()
  if type(IsPlayerSpell) ~= "function" then return nil end
  for _, d in ipairs(DISPELS) do
    local ok, known = pcall(IsPlayerSpell, d.id)
    if ok and known then return d.ko end
  end
  return nil
end

local function spellName(sid)
  local info = ENRAGE[sid]
  if C_Spell and type(C_Spell.GetSpellName) == "function" then
    local ok, n = pcall(C_Spell.GetSpellName, sid)
    if ok and type(n) == "string" and n ~= "" then return n end
  end
  return info and info.name or tostring(sid)
end

local function speak(msg)
  if not (C_VoiceChat and C_VoiceChat.SpeakText) then return end
  local rate = 0
  if C_TTSSettings and C_TTSSettings.GetSpeechRate then
    local ok, v = pcall(C_TTSSettings.GetSpeechRate); if ok and tonumber(v) then rate = tonumber(v) end
  end
  pcall(C_VoiceChat.SpeakText, 0, tostring(msg), rate, 100, true)
end

local function ensureFrame()
  if frame then return end
  frame = CreateFrame("Frame", "NiniToolsEnrageShivFrame", UIParent)
  frame:SetSize(600, 60)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 230)
  frame:SetFrameStrata("HIGH")
  text = frame:CreateFontString(nil, "OVERLAY")
  local font = (NT.BodyFont and NT:BodyFont()) or STANDARD_TEXT_FONT
  if not text:SetFont(font, 30, "OUTLINE") then text:SetFont(STANDARD_TEXT_FONT, 30, "OUTLINE") end
  text:SetPoint("CENTER")
  frame:Hide()
end

local function show(msg, r, g, b, dur)
  ensureFrame()
  tokenSeq = tokenSeq + 1
  local my = tokenSeq
  text:SetText(msg)
  text:SetTextColor(r, g, b)
  frame:SetAlpha(1)
  frame:Show()
  C_Timer.After(dur, function()
    if my == tokenSeq and frame then frame:Hide() end
  end)
  return my
end

local function hideIf(tok)
  if frame and tok == tokenSeq then frame:Hide() end
end

-- 시전 끝 · 끊김을 보는 프레임 (기다리는 시전이 있을 때만 이벤트를 받음)
local watch = CreateFrame("Frame")
local function syncWatch()
  local any = next(pending) ~= nil
  if any then
    watch:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    watch:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
    watch:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
  else
    watch:UnregisterAllEvents()
  end
end

watch:SetScript("OnEvent", function(_, event, unit)
  if type(unit) ~= "string" then return end
  local p = pending[unit]
  if not p then return end
  pending[unit] = nil
  syncWatch()
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if GetTime() - p.at <= (p.win or CAST_WINDOW) then
      local act = p.act or "독칼"
      show(act .. "! " .. spellName(p.sid), 1, 0.25, 0.2, SHOW_GO)
      speak(act)
    else
      hideIf(p.token)
    end
  else
    hideIf(p.token)   -- 끊김 · 이름표 사라짐
  end
end)

local function onObserved(info)
  if type(info) ~= "table" then return end
  local sid = tonumber(info.spellID)
  if debugOn and sid then
    NT:Print(string.format("[격노 디버그] EXBoss 잡몹 시전 %d %s · %s", sid, spellName(sid), tostring(info.unit or "")))
  end
  if not sid or not ENRAGE[sid] or not M:IsEnabled() then return end
  local act = dispelName()
  if not act then return end   -- 격노를 못 지우는 직업
  local unit = tostring(info.unit or "")
  local e = ENRAGE[sid]
  local win = tonumber(info.totalDuration)
  win = (win and win > 0) and (win + 1.5) or CAST_WINDOW
  local msg = e.kick and ("차단 → 못 끊으면 " .. act .. " · " .. spellName(sid)) or ("곧 격노 · " .. act .. " 준비 · " .. spellName(sid))
  local tok = show(msg, 1, 0.82, 0.2, SHOW_READY + CAST_WINDOW)
  if unit:match("^nameplate%d+$") then
    pending[unit] = { sid = sid, at = GetTime(), token = tok, act = act, win = win }
    syncWatch()
    C_Timer.After(win + 0.5, function()
      local p = pending[unit]
      if p and p.token == tok then pending[unit] = nil; syncWatch(); hideIf(tok) end
    end)
  end
end

function M:Register()
  if registered then return true end
  local ET = _G.ExwindTools
  if not (type(ET) == "table" and type(ET.RegisterEvent) == "function") then return false end
  if type(ET.UnregisterEvent) == "function" then pcall(ET.UnregisterEvent, ET, EVENT, OWNER) end
  loadFromEXBoss()
  local ok = pcall(ET.RegisterEvent, ET, EVENT, OWNER, function(_, info) onObserved(info) end)
  registered = ok and true or false
  return registered
end

function M:Status()
  local ex = type(_G.ExwindTools) == "table"
  return string.format("쐐기 격노 알림 %s · EXBoss %s · 해제 기술 %s · 아는 격노 %d개",
    self:IsEnabled() and "켬" or "끔", ex and (registered and "연결됨" or "연결 대기") or "없음",
    dispelName() or "없음", (function() local n = 0 for _ in pairs(ENRAGE) do n = n + 1 end return n end)())
end

function M:Test()
  local act = dispelName() or "독칼"
  show("곧 격노 · " .. act .. " 준비 · " .. spellName(1294770), 1, 0.82, 0.2, 1.5)
  C_Timer.After(1.5, function()
    show(act .. "! " .. spellName(1294770), 1, 0.25, 0.2, SHOW_GO)
    speak(act)
  end)
end

function M:Slash(arg)
  arg = (arg or ""):lower()
  if arg == "test" or arg == "테스트" then
    self:Test()
  elseif arg == "debug" then
    debugOn = not debugOn
    NT:Print("격노 디버그 " .. (debugOn and "켬: EXBoss 가 알아본 잡몹 시전 번호를 채팅에 적습니다" or "끔"))
  elseif arg == "on" or arg == "off" then
    local db = kickDB()
    if type(db) == "table" then db.enrageShiv = (arg == "on") end
    NT:Print(self:Status())
  else
    self:Register()
    NT:Print(self:Status())
    NT:Print("/nini shiv test · /nini shiv debug · /nini shiv on|off")
  end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_ENTERING_WORLD")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(_, event, name)
  if event == "ADDON_LOADED" and name ~= "EXBoss" and name ~= ADDON_NAME then return end
  M:Register()
  if event == "PLAYER_ENTERING_WORLD" then wipe(pending); syncWatch() end
end)
