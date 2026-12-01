local ADDON_NAME, NT = ...
if not NT then return end

-- 2.8.26 쐐기 격노 알림 = 격노가 걸린 순간 소리 (사용자 12/01 「표 10개를 다 잡자 · exboss 인레이지 음성 · 격노 걸린 순간 소리나는 거로 정리」)
--
-- 한밤(12.x)에서는 적 버프 값이 비밀값이라 애드온이 직접 "격노가 걸렸다"를 못 읽는다.
-- 대신 블리자드 C_UnitAuras.AddAuraSound 에 「이 유닛에 이 주문 버프가 붙으면 이 소리」를 맡기면 게임이 직접 소리를 낸다
-- (EXBoss · Naowh Smart Reminders 도 같은 방법). 애드온은 언제 울렸는지 모르므로 화면 표시는 없다.
--   · 대상 · 보스 · 이름표 1~40 에 등록 (EXBoss 와 같은 유닛) · 지금 던전에 있는 격노만
--   · 던전 안 · 전투 밖에서만 등록/해제 (블리자드 제한) · 던전을 나가면 바로 지움
--   · 격노 해제 기술(독칼 · 달래기 · 평정의 사격 · 탄압의 포효)이 있을 때만
-- 소리: EXBoss 영어 음성 팩(EXBOSS-ENG)의 enrage.ogg 를 NiniTools 에 넣음 (Media/Sounds/Enrage.ogg · ExwindStudio 제작)
-- (2.8.24 의 EXBoss 시전 → 이름표 단검 · 「독칼」 음성은 표 10개 중 1개만 잡혀서 이 방식으로 바꿈)

local M = {}
NT.EnrageShiv = M

local SOUND = "Interface\\AddOns\\NiniTools\\Media\\Sounds\\Enrage.ogg"
local CHANNEL = "Master"

-- 사용자 격노몹 표 (12/01) · 번호는 EXBoss Factory 「驱散 · 激怒」 버프와 맞춤 · instanceID 별
--   (2.8.24 의 1294770 「지속 광역」 · 1293464 「마법 해제」는 격노가 아니라서 뺌)
local ENRAGE = {
  [1216970] = { map = 2813, name = "다시 일할 시간!", where = "죽음의 골목 · 예리한 작업반장 (광역)" },
  [1214922] = { map = 2813, name = "지옥 분노", where = "죽음의 골목 · 격노수호병 약탈자" },
  [1310319] = { map = 2923, name = "강화", where = "공허흉터 투기장 · 긴이빨 투스카르" },
  [1249661] = { map = 2923, name = "야생의 분노", where = "공허흉터 투기장 · 거센 랩터" },
  [1254826] = { map = 2923, name = "피의 쇄도", where = "공허흉터 투기장 · 지배당한 싸움꾼 (중첩)" },
  [1238053] = { map = 2825, name = "어미의 분노", where = "날로라크의 소굴 · 텃세하는 어미" },
  [1246865] = { map = 2825, name = "야수의 격노", where = "날로라크의 소굴 · 결속된 야수조련사" },
  [1306338] = { map = 2993, name = "굶주림", where = "송곳니의 제단 · 게걸스러운 후손 (중첩)" },
  [269976]  = { map = 1762, name = "선조의 분노", where = "왕들의 안식처 · 어둠태생 용사" },
  [1297763] = { map = 1762, name = "야수의 광폭화", where = "왕들의 안식처 · 여왕 파틀라아" },
}
M.ENRAGE = ENRAGE

-- 격노 해제: 도적 독칼 · 드루이드 달래기 · 사냥꾼 평정의 사격 · 기원사 탄압의 포효
local DISPELS = {
  { id = 5938,   ko = "독칼" },
  { id = 2908,   ko = "달래기" },
  { id = 19801,  ko = "평정의 사격" },
  { id = 372048, ko = "탄압의 포효" },
}

local UNITS = { "target", "boss1", "boss2", "boss3", "boss4", "boss5" }
for i = 1, 40 do UNITS[#UNITS + 1] = "nameplate" .. i end

local active = {}        -- key "spell:unit" -> auraSoundID
local pendingRefresh = false
local lastError, lastMap = nil, nil

local function kickDB() return NT.GetKickDB and NT:GetKickDB() or nil end

function M:IsEnabled()
  local db = kickDB()
  return not (type(db) == "table" and db.enrageShiv == false)
end

local function dispelSpell()
  if type(IsPlayerSpell) ~= "function" then return nil end
  for _, d in ipairs(DISPELS) do
    local ok, known = pcall(IsPlayerSpell, d.id)
    if ok and known then return d end
  end
  return nil
end

local function instance()
  local _, kind, _, _, _, _, _, id = GetInstanceInfo()
  return kind, tonumber(id)
end

local function busy()
  if InCombatLockdown() then return true end
  local api, types = C_RestrictedActions, Enum and Enum.AddOnRestrictionType
  if api and api.GetAddOnRestrictionState and types and Enum.AddOnRestrictionState then
    local ok1, c = pcall(api.GetAddOnRestrictionState, types.Combat)
    local ok2, e = pcall(api.GetAddOnRestrictionState, types.Encounter)
    if (ok1 and c ~= Enum.AddOnRestrictionState.Inactive) or (ok2 and e ~= Enum.AddOnRestrictionState.Inactive) then return true end
  end
  return false
end

local function apiReady()
  return C_UnitAuras and type(C_UnitAuras.AddAuraSound) == "function" and type(C_UnitAuras.RemoveAuraSound) == "function"
    and Enum and Enum.UnitAuraSoundTrigger and Enum.UnitAuraSoundTrigger.Added ~= nil
end

local function count()
  local n = 0
  for _ in pairs(active) do n = n + 1 end
  return n
end

local function clearAll()
  if not apiReady() then return true end
  for key, id in pairs(active) do
    local ok = pcall(C_UnitAuras.RemoveAuraSound, id)
    if not ok then lastError = "지우기 실패"; return false end
    active[key] = nil
  end
  return true
end

-- 지금 있어야 할 등록 (던전 · 해제 기술 · 켬)
local function desired()
  local want = {}
  if not M:IsEnabled() or not dispelSpell() then return want end
  local kind, map = instance()
  if kind ~= "party" or not map then return want end
  for sid, e in pairs(ENRAGE) do
    if e.map == map then
      for _, unit in ipairs(UNITS) do want[sid .. ":" .. unit] = { sid = sid, unit = unit } end
    end
  end
  return want
end

function M:Refresh()
  local kind = instance()
  if kind ~= "party" then   -- 던전 밖이면 바로 지움 (전투 중이라도 시도)
    pendingRefresh = not clearAll()
    lastMap = nil
    return
  end
  if not apiReady() then lastError = "C_UnitAuras.AddAuraSound 없음"; return end
  if busy() then pendingRefresh = true; return end
  local want = desired()
  for key, id in pairs(active) do
    if not want[key] then
      if pcall(C_UnitAuras.RemoveAuraSound, id) then active[key] = nil else pendingRefresh = true end
    end
  end
  local failed = 0
  for key, w in pairs(want) do
    if not active[key] then
      local ok, id = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger.Added,
        { unitToken = w.unit, spellID = w.sid, soundFileName = SOUND, outputChannel = CHANNEL })
      if ok and id then active[key] = id else failed = failed + 1 end
    end
  end
  lastError = failed > 0 and (failed .. "개 등록 거절") or nil
  pendingRefresh = failed > 0
  lastMap = select(2, instance())
end

function M:Status()
  local d = dispelSpell()
  local kind, map = instance()
  local here = 0
  for _, e in pairs(ENRAGE) do if e.map == map then here = here + 1 end end
  return string.format("쐐기 격노 알림 %s · 해제 기술 %s · 이 던전 격노 %d개 · 등록 %d%s%s",
    self:IsEnabled() and "켬" or "끔", d and d.ko or "없음 (소리 안 남)",
    kind == "party" and here or 0, count(),
    pendingRefresh and " · 전투 끝나면 다시 등록" or "", lastError and (" · " .. lastError) or "")
end

function M:Test()
  if type(PlaySoundFile) == "function" then PlaySoundFile(SOUND, CHANNEL) end
  local d = dispelSpell()
  NT:Print("격노 소리 (격노가 걸린 순간 이 소리 · " .. (d and d.ko or "해제 기술이 없는 직업은 안 남") .. ")")
end

function M:List()
  local byMap = {}
  for sid, e in pairs(ENRAGE) do byMap[#byMap + 1] = { sid = sid, e = e } end
  table.sort(byMap, function(a, b) return a.e.where < b.e.where end)
  for _, x in ipairs(byMap) do NT:Print(string.format("%s · %s (%d)", x.e.where, x.e.name, x.sid)) end
end

function M:Slash(arg)
  arg = (arg or ""):lower()
  if arg == "test" or arg == "테스트" then
    self:Test()
  elseif arg == "list" or arg == "목록" then
    self:List()
  elseif arg == "on" or arg == "off" then
    local db = kickDB()
    if type(db) == "table" then db.enrageShiv = (arg == "on") end
    self:Refresh()
    NT:Print(self:Status())
  else
    self:Refresh()
    NT:Print(self:Status())
    NT:Print("/nini shiv test (소리 듣기) · /nini shiv list (격노 목록) · /nini shiv on|off")
  end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("SPELLS_CHANGED")
pcall(ev.RegisterEvent, ev, "ADDON_RESTRICTION_STATE_CHANGED")
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_ENABLED" or event == "ADDON_RESTRICTION_STATE_CHANGED" then
    if not pendingRefresh then return end
  end
  C_Timer.After(0.3, function() M:Refresh() end)
end)
