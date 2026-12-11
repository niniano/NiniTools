-- NiniTools 2.11.0: 속임수 거래(속거 · 도적) / 눈속임(사냥꾼) 매크로 자동 생성 · 본섭 전용 (NiniTools.toc 에만)
--   도적 = NiniTricks (속임수 거래) · 사냥꾼 = NiniMisdirect (눈속임 · 탱커 · 대상이 없으면 소환수)
--   우선순위: 마우스오버(아군) → 탱커 → 지금 대상(아군)
--   탱커 고르기: 파티 = 파티 탱커
--     레이드 = ① 내 파티(같은 소그룹) 탱커 → ② 같은 편 파티 탱커 (공대 나누기: 12·34 = 앞뒤 절반 / 13·24 = 홀짝)
--              → ③ 방어 전담(메인 탱커) 지정된 탱커 → ④ 파티 번호가 가장 가까운 탱커 (같으면 앞 번호)
-- 매크로 이름 NiniTricks · 캐릭터 전용 매크로만 만들고 고친다 (계정 공용 매크로는 안 건드림).
-- 전투 중에는 매크로를 못 고쳐서, 탱커가 바뀌면 전투가 끝난 뒤 갱신한다.
-- 매크로를 단축바에 자동으로 올리지 않는다 (사용자 단축바 · 오염 방지). 「단축바에 놓기」 를 누르면 커서에 들려 줌.
-- 참고만 함 (코드 복사 안 함): TankMD · QuickMisdirection · Dirty Tricks · asMisdirection · TankMisdirect
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools

local TM = {}
NT.TricksMacro = TM

local CLASS_DEF = {
  ROGUE = { spell = 57934, name = "속임수 거래", macro = "NiniTricks", label = "속임수 거래" },
  HUNTER = { spell = 34477, name = "눈속임", macro = "NiniMisdirect", label = "눈속임", pet = true },
}
TM.CLASS_DEF = CLASS_DEF

local function playerClass()
  local ok, _, file = pcall(UnitClass, "player")
  return ok and file or nil
end

local function classDef() return CLASS_DEF[playerClass() or ""] end
TM.ClassDef = classDef
function TM:MacroName() local d = classDef(); return d and d.macro or "NiniTricks" end

local pending, lastTargetKey, lastResult, retryTimer = false, nil, nil, nil
local unreadableTries, UNREADABLE_MAX = 0, 6   -- 매크로 본문을 못 읽을 때 5초 간격 자동 재시도 상한 (30초)
TM.state = { target = nil, label = nil, where = nil, restricted = false }

function TM:GetDB()
  local main = NT:GetDB()
  main.modules = type(main.modules) == "table" and main.modules or {}
  local db = main.modules.tricksMacro
  if type(db) ~= "table" then db = {}; main.modules.tricksMacro = db end
  if db.enabled == nil then db.enabled = true end
  if db.mouseover == nil then db.mouseover = true end
  if db.announce == nil then db.announce = true end
  if db.split ~= "half" and db.split ~= "parity" then db.split = "half" end -- half = 12·34 · parity = 13·24
  return db
end

local function isSecret(v)
  if v == nil or type(issecretvalue) ~= "function" then return false end
  local ok, secret = pcall(issecretvalue, v)
  return ok and secret or false
end

local function plain(v)
  if isSecret(v) then return nil end
  return v
end

local function supported() return classDef() ~= nil end

local function knowsSpell()
  local SPELL_ID = classDef().spell
  if C_SpellBook and type(C_SpellBook.IsSpellKnown) == "function" then
    local ok, known = pcall(C_SpellBook.IsSpellKnown, SPELL_ID)
    if ok and known ~= nil and not isSecret(known) then return known and true or false end
  end
  if type(IsPlayerSpell) == "function" then
    local ok, known = pcall(IsPlayerSpell, SPELL_ID)
    if ok and not isSecret(known) then return known and true or false end
  end
  return true -- 확인 못 하면 있다고 봄
end

local function spellNameAndIcon()
  local def = classDef() or CLASS_DEF.ROGUE
  local SPELL_ID, FALLBACK_NAME = def.spell, def.name
  local name, icon
  if C_Spell and type(C_Spell.GetSpellInfo) == "function" then
    local ok, info = pcall(C_Spell.GetSpellInfo, SPELL_ID)
    if ok and type(info) == "table" then name, icon = plain(info.name), plain(info.iconID) end
  end
  if not name or name == "" then name = FALLBACK_NAME end
  return name, icon or 134400
end

-- 매크로에 넣을 대상 이름: 다른 서버면 이름-서버. 이름이 비밀값이면 유닛 토큰
local function macroTarget(unit)
  local okN, name, realm = pcall(UnitFullName, unit)
  name, realm = okN and plain(name) or nil, okN and plain(realm) or nil
  if not name or name == "" or name == UNKNOWNOBJECT then return unit, unit end
  local label = name
  -- 매크로의 다른 서버 이름은 서버명에서 공백 · 하이픈을 뺀 형식 (GetNormalizedRealmName 과 같음)
  if realm and realm ~= "" then realm = realm:gsub("[%s%-]", ""); if realm ~= "" then name = name .. "-" .. realm end end
  return name, label
end

local function roleOf(unit)
  local ok, role = pcall(UnitGroupRolesAssigned, unit)
  if not ok then return nil, false end
  if isSecret(role) then return nil, true end
  return role, false
end

-- 반환: 대상(매크로용), 표시 이름, 어디, 제한됨(비밀값), 파티 번호, 예비 대상, 예비 표시 이름
-- 예비 = 2순위 탱커. 전투 중엔 매크로를 못 고치니, 1순위가 죽으면 같은 매크로가 예비에게 걸리도록 미리 넣어 둠
function TM:FindTank()
  if not IsInGroup() then return nil end
  if not IsInRaid() then
    local found = {}
    for i = 1, GetNumSubgroupMembers() do
      local unit = "party" .. i
      local role, restricted = roleOf(unit)
      if restricted then return nil, nil, nil, true end
      if role == "TANK" then found[#found + 1] = unit end
    end
    if #found == 0 then return nil end
    local target, label = macroTarget(found[1])
    local backup, backupLabel
    if found[2] then backup, backupLabel = macroTarget(found[2]) end
    return target, label, "party", false, nil, backup, backupLabel
  end
  -- 레이드: ① 내 파티 → ② 같은 편 파티(가까운 번호) → ③ 방어 전담 → ④ 가까운 파티 번호 (같으면 앞 번호)
  local mySub, maxSub = nil, 1
  local rows = {}
  for i = 1, GetNumGroupMembers() do
    local unit = "raid" .. i
    local okR, _, _, subgroup, _, _, _, _, _, _, raidRole, _, combatRole = pcall(GetRaidRosterInfo, i)
    subgroup = okR and tonumber(plain(subgroup)) or nil
    if subgroup and subgroup > maxSub then maxSub = subgroup end
    if UnitIsUnit(unit, "player") then mySub = subgroup end
    local role, restricted = roleOf(unit)
    if restricted then return nil, nil, nil, true end
    combatRole, raidRole = okR and plain(combatRole) or nil, okR and plain(raidRole) or nil
    local tank = role == "TANK" or combatRole == "TANK" or raidRole == "MAINTANK"
    if tank and not UnitIsUnit(unit, "player") then
      rows[#rows + 1] = { unit = unit, sub = subgroup, main = raidRole == "MAINTANK", order = i }
    end
  end
  if #rows == 0 then return nil end
  maxSub = math.max(maxSub, 4)
  local split = self:GetDB().split
  local half = math.ceil(maxSub / 2)
  local function side(g)
    if not g then return nil end
    if split == "parity" then return g % 2 end
    return (g <= half) and 1 or 2
  end
  local TIER_WHERE = { "mygroup", "myside", "maintank", "nearest" }
  for _, r in ipairs(rows) do
    if mySub and r.sub == mySub then r.tier = 1
    elseif mySub and r.sub and side(r.sub) == side(mySub) then r.tier = 2
    elseif r.main then r.tier = 3
    else r.tier = 4 end
    r.dist = (r.sub and mySub) and math.abs(r.sub - mySub) or 99
  end
  table.sort(rows, function(a, b)
    if a.tier ~= b.tier then return a.tier < b.tier end
    if a.tier == 3 then return a.order < b.order end -- 방어 전담이 여럿이면 명단 순서
    if a.dist ~= b.dist then return a.dist < b.dist end
    if (a.sub or 99) ~= (b.sub or 99) then return (a.sub or 99) < (b.sub or 99) end
    return a.order < b.order
  end)
  local first, second = rows[1], rows[2]
  local target, label = macroTarget(first.unit)
  local backup, backupLabel
  if second then backup, backupLabel = macroTarget(second.unit) end
  return target, label, TIER_WHERE[first.tier], false, first.sub, backup, backupLabel
end

function TM:Body(target, backup)
  local spell = spellNameAndIcon()
  local conds = ""
  if self:GetDB().mouseover ~= false then conds = conds .. "[@mouseover,help,nodead]" end
  if target then conds = conds .. "[@" .. target .. ",help,nodead]" end
  if backup and backup ~= target then conds = conds .. "[@" .. backup .. ",help,nodead]" end
  conds = conds .. "[help,nodead]"
  local def = classDef()
  if def and def.pet then conds = conds .. "[@pet,exists,nodead]" end -- 사냥꾼: 아무도 없으면 소환수
  return "#showtooltip " .. spell .. "\n/cast " .. conds .. " " .. spell
end

local function counts()
  if type(GetNumMacros) ~= "function" then return 0, 0 end
  local ok, a, c = pcall(GetNumMacros)
  if not ok then return 0, 0 end
  return tonumber(a) or 0, tonumber(c) or 0
end

local function findCharacterMacro(name)
  if type(GetMacroInfo) ~= "function" then return 0 end
  local accountMax = tonumber(_G.MAX_ACCOUNT_MACROS) or 120
  local _, charCount = counts()
  for i = accountMax + 1, accountMax + charCount do
    local ok, n = pcall(GetMacroInfo, i)
    if ok and plain(n) == name then return i end
  end
  return 0
end
TM.FindMacro = function() return findCharacterMacro(TM:MacroName()) end

-- 니니툴이 쓴 매크로인지: 이 캐릭터에서 마지막으로 쓴 본문(MacroOwner 캐릭터별 기록)과 같을 때만 니니툴 것.
-- 쓴 기록이 없는 같은 이름 매크로(직접 만든 것 · 기록 전 시험판에서 만든 것)는 자동으로 안 고치고 「지금 갱신」 으로만 바꿈.
-- 예전 시험판의 계정 공통 기록(db.written)은 읽기만 함: 지금 본문과 똑같을 때만 니니툴 것으로 인정하고 이 캐릭터 기록으로 옮김.
local MO = NT.MacroOwner
local function legacyRecognize(db, name)
  return function(oldBody)
    return type(db.written) == "table" and db.written[name] ~= nil and MO.Same(db.written[name], oldBody)
  end
end

-- force = 「지금 갱신」 버튼: 직접 고친 매크로도 니니툴 내용으로 되돌림
local function ensure(body, force)
  local MACRO_NAME = TM:MacroName()
  local icon = "INV_MISC_QUESTIONMARK" -- #showtooltip 이 속임수 거래 아이콘을 보여 줌
  local db = TM:GetDB()
  local index = findCharacterMacro(MACRO_NAME)
  if index > 0 then
    local ok, _, _, oldBody = pcall(GetMacroInfo, index)
    oldBody = ok and plain(oldBody) or nil
    if oldBody and MO.Same(oldBody, body) then MO.Set(db, MACRO_NAME, body); return "same" end
    if not force then
      -- 본문을 못 읽으면 덮어쓰지 않고 멈춤
      if not oldBody then return nil, "unreadable" end
      local can, why = MO.CanAutoEdit(db, MACRO_NAME, oldBody, legacyRecognize(db, MACRO_NAME))
      if not can then return nil, why end
    end
    local edited, err = pcall(EditMacro, index, MACRO_NAME, icon, body)
    if edited then MO.Set(db, MACRO_NAME, body); return "edited" end
    return nil, tostring(err)
  end
  local _, charCount = counts()
  local charMax = tonumber(_G.MAX_CHARACTER_MACROS) or 18
  if charCount >= charMax then return nil, string.format("캐릭터 전용 매크로 칸이 가득 참 (%d/%d)", charCount, charMax) end
  local created, result = pcall(CreateMacro, MACRO_NAME, icon, body, true)
  if created and tonumber(result) and result > 0 then MO.Set(db, MACRO_NAME, body); return "created" end
  return nil, tostring(result)
end

local WHERE_TEXT = {
  party = "파티 탱커", mygroup = "내 파티 탱커", myside = "같은 편 파티 탱커",
  maintank = "방어 전담 탱커", nearest = "가까운 파티 탱커",
}
TM.SPLIT_TEXT = { half = "12 · 34 (앞뒤 절반)", parity = "13 · 24 (홀짝)" }

-- 반환: 성공 여부, 안내 문구
-- 재시도 타이머는 하나만 (역할 정보 잠김 · 매크로 본문 못 읽음 공용)
local function armRetry()
  if retryTimer then return end
  retryTimer = C_Timer.NewTimer(5, function()
    retryTimer = nil
    if pending and not InCombatLockdown() then TM:Update(true) end
  end)
end

-- force = 「지금 갱신」 버튼에서만 true: 직접 고친 매크로 · 기록 없는 같은 이름 매크로도 니니툴 내용으로 바꿈
function TM:Update(silent, force)
  local db = self:GetDB()
  if db.enabled == false then lastResult = "꺼짐"; return false, lastResult end
  if not supported() then lastResult = "도적 · 사냥꾼만 씀"; return false, lastResult end
  if not knowsSpell() then lastResult = classDef().label .. "을(를) 아직 안 배움"; return false, lastResult end
  if type(CreateMacro) ~= "function" or type(EditMacro) ~= "function" then lastResult = "매크로 API 없음"; return false, lastResult end
  if InCombatLockdown() then pending = true; lastResult = "전투 중 · 끝나면 갱신"; return false, lastResult end

  local target, label, where, restricted, sub, backup, backupLabel = self:FindTank()
  if restricted then
    -- 역할 정보가 잠긴 구간 (전투 · 보스 등) → 5초 뒤 다시 (재시도 타이머는 하나만)
    pending = true
    self.state.restricted = true
    lastResult = "지금은 역할 정보를 못 읽음 · 잠시 뒤 다시"
    armRetry()
    return false, lastResult
  end
  if retryTimer then retryTimer:Cancel(); retryTimer = nil end
  pending = false
  self.state.restricted = false
  self.state.target, self.state.label, self.state.where, self.state.sub = target, label, where, sub
  self.state.backup, self.state.backupLabel = backup, backupLabel

  local r, err = ensure(self:Body(target, backup), force and true or false)
  local STOP = {
    userEdited = "직접 고친 매크로라 자동 갱신 멈춤 · 「지금 갱신」 을 누르면 니니툴 내용으로 되돌림",
    notOwned = "니니툴이 만든 기록이 없는 같은 이름 매크로 · 「지금 갱신」 을 누르면 니니툴 것으로 바꿈",
    unreadable = "매크로 내용을 못 읽어 갱신 멈춤 · 잠시 뒤 다시",
  }
  if r == nil and STOP[err] then
    self.state.userEdited = (err ~= "unreadable")
    lastResult = STOP[err]
    if err == "unreadable" then
      -- 덮어쓰지 않고 멈춤 · 5초 뒤 다시 (최대 UNREADABLE_MAX 번) · 그 뒤에는 파티 변경 · 전투 종료 · 「지금 갱신」 때 다시
      pending = true
      unreadableTries = unreadableTries + 1
      if unreadableTries <= UNREADABLE_MAX then
        armRetry()
      else
        lastResult = "매크로 내용을 계속 못 읽어 갱신 멈춤 · 파티가 바뀌거나 「지금 갱신」 을 누르면 다시"
      end
    else
      unreadableTries = 0
    end
    return false, lastResult
  end
  unreadableTries = 0
  self.state.userEdited = false
  if not r then
    lastResult = "만들기 실패 · " .. tostring(err)
    if not silent then NT:Print(self:MacroName() .. " 매크로 " .. lastResult) end
    return false, lastResult
  end
  if r == "created" then
    NT:Print(self:MacroName() .. " 매크로를 만들었어요 · /m → 캐릭터 전용 탭에서 단축바로 끌어 놓거나, 니니툴 창의 「단축바에 놓기」 를 누르세요.")
  end
  local key = tostring(target) .. "|" .. tostring(backup)
  if key ~= lastTargetKey then
    lastTargetKey = key
    if db.announce ~= false and target and IsInGroup() then
      local where_ = WHERE_TEXT[where] or "탱커"
      if sub and IsInRaid() then where_ = string.format("%d파티 · %s", sub, where_) end
      local extra = backupLabel and (" · 예비 " .. backupLabel) or ""
      NT:Print(string.format("%s 대상 → %s (%s)%s", classDef().label, label or target, where_, extra))
    end
  end
  lastResult = target and ((label or target) .. " · " .. ((sub and IsInRaid()) and (sub .. "파티 · ") or "") .. (WHERE_TEXT[where] or "탱커")
    .. (backupLabel and (" · 예비 " .. backupLabel) or "")) or (IsInGroup() and "탱커 없음 · 마우스오버 · 대상만" or "파티 없음 · 마우스오버 · 대상만")
  if not silent and r == "same" then NT:Print(self:MacroName() .. " 매크로가 이미 최신이에요 · " .. lastResult) end
  return true, lastResult
end

function TM:SetEnabled(flag)
  self:GetDB().enabled = flag and true or false
  if flag then self:Update(false, false) end -- 켜기만으로는 직접 고친 매크로를 덮어쓰지 않음
end

function TM:SetMouseover(flag)
  self:GetDB().mouseover = flag and true or false
  self:Update(true)
end

function TM:SetSplit(mode)
  self:GetDB().split = (mode == "parity") and "parity" or "half"
  lastTargetKey = nil
  self:Update(true)
end

function TM:CycleSplit()
  self:SetSplit(self:GetDB().split == "half" and "parity" or "half")
end

function TM:SetAnnounce(flag)
  self:GetDB().announce = flag and true or false
end

-- 커서에 매크로를 들려 줌 → 사용자가 단축바 칸을 클릭해서 놓음
function TM:PickUp()
  if InCombatLockdown() then NT:Print("전투 중에는 단축바에 놓을 수 없어요."); return false end
  local MACRO_NAME = self:MacroName()
  local index = findCharacterMacro(MACRO_NAME)
  if index <= 0 then self:Update(true); index = findCharacterMacro(MACRO_NAME) end
  if index <= 0 then NT:Print(MACRO_NAME .. " 매크로가 없어요 · " .. tostring(lastResult or "")); return false end
  if type(PickupMacro) == "function" then
    local ok, err = pcall(PickupMacro, index)
    if not ok then
      NT:Print(MACRO_NAME .. " 매크로를 집지 못했어요 · " .. tostring(err))
      return false
    end
    NT:Print(MACRO_NAME .. " 매크로를 집었어요 · 단축바 칸을 클릭해서 놓으세요.")
    return true
  end
  return false
end

function TM:Status()
  local db = self:GetDB()
  if db.enabled == false then return "OFF" end
  if not supported() then return "도적 · 사냥꾼만 씀" end
  local MACRO_NAME = self:MacroName()
  local has = findCharacterMacro(MACRO_NAME) > 0
  return (has and (MACRO_NAME .. " 있음") or (MACRO_NAME .. " 없음")) .. " · " .. tostring(lastResult or "대기")
end

local timer
local function schedule(delay)
  if timer then timer:Cancel() end
  timer = C_Timer.NewTimer(delay or 0.5, function() timer = nil; TM:Update(true) end)
end

local proxy = NT.EventDispatcher and NT.EventDispatcher.CreateProxy and NT.EventDispatcher:CreateProxy("TricksMacro")
  or CreateFrame("Frame")
for _, ev in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED",
  "READY_CHECK", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED" }) do
  proxy:RegisterEvent(ev)
end
proxy:SetScript("OnEvent", function(_, event)
  if not supported() then return end
  if event == "PLAYER_REGEN_ENABLED" then
    if pending then schedule(0.5) end
  elseif event == "PLAYER_LOGIN" then
    schedule(3) -- 매크로 목록이 준비될 시간
  elseif event == "SPELLS_CHANGED" then
    if findCharacterMacro(TM:MacroName()) <= 0 then schedule(2) end
  else
    schedule(event == "READY_CHECK" and 0.1 or 0.5)
  end
end)
