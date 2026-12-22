-- NiniTools 2.16.0: 포에버 퀘스트 아이템 안내 (가방 칸 표시 · 툴팁)
-- 가방의 퀘스트 아이템이 아직 필요한지(진행 중 · 퀘스트 시작 · 아직 안 받음 · 반복),
-- 이제 팔거나 버려도 되는지(완료 · 다른 진영/직업 · 회색 퀘스트)를 보여 준다. 팔기 · 버리기는 하지 않는다.
--
-- 판정 규칙은 KeepOrToss 1.2.0 (aykasaur, GPL-3.0) Core.lua 의 EvaluateItem 을 옮겨 온 것이다.
-- 가방 표시 · 툴팁 붙이는 방식도 KeepOrToss 의 Bags.lua · Tooltip.lua 를 바탕으로 했다.
-- 표는 QuestItemData.lua. NiniTools 는 GNU GPL v3 로 배포한다 (LICENSE.txt · NOTICE.txt).
-- NiniTools_Camelot.toc 에만 들어간다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools

local QI = {}
NT.QuestItems = QI

local floor, type, ipairs, pcall, tinsert, tsort = math.floor, type, ipairs, pcall, table.insert, table.sort

-- ── 설정 ──
function QI:GetDB()
  local main = NT:GetDB()
  main.modules = type(main.modules) == "table" and main.modules or {}
  local db = main.modules.questItems
  if type(db) ~= "table" then db = {}; main.modules.questItems = db end
  if db.enabled == nil then db.enabled = true end
  if db.badges == nil then db.badges = true end
  if db.tooltip == nil then db.tooltip = true end
  return db
end
function QI:IsEnabled() return self:GetDB().enabled ~= false end
function QI:Set(key, v)
  self:GetDB()[key] = v and true or false
  if QI.Invalidate then QI.Invalidate() end
  QI.ScheduleRefresh(0.05)
end

-- ── 표 ──
local function D() return NT.QuestItemData or {} end

-- 포에버 비밀 값 막기
local function open(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
QI.open = open

-- 포에버 종족 비트 (QuestieDB Forever v1.1.7 / 빌드 1.60.1) · 95/96(Skyborne)은 32비트를 넘어 나눗셈으로 비트 확인
local RACE_MASK = {
  [1] = 1, [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 32, [7] = 64, [8] = 128, [9] = 256, [10] = 512, [11] = 1024,
  [22] = 2097152, [24] = 8388608, [25] = 16777216, [26] = 33554432, [95] = 4294967296, [96] = 8589934592,
}
local ALLIANCE_BITS = { 1, 4, 8, 64, 1024, 2097152, 16777216, 4294967296 }
local HORDE_BITS = { 2, 16, 32, 128, 256, 512, 33554432, 8589934592 }

local function hasBit(mask, bitVal)
  if not mask or mask <= 0 or not bitVal or bitVal <= 0 then return false end
  return floor(mask / bitVal) % 2 == 1
end
QI.hasBit = hasBit
local function hasAnyBit(mask, list)
  if not mask or mask <= 0 then return false end
  for i = 1, #list do if hasBit(mask, list[i]) then return true end end
  return false
end

local playerRaceBit, playerClassBit, playerFaction, playerLevel = 0, 0, nil, 0

local function greyLevel(lvl)
  if not lvl or lvl <= 5 then return 0 end
  if lvl <= 39 then return lvl - 5 - floor(lvl / 10) end
  if lvl <= 59 then return lvl - 1 - floor(lvl / 5) end
  return lvl - 9
end

-- Polestar(퀘스트 가이드)가 깔려 있으면 「앞으로 쓸 아이템」 · 새 퀘스트를 그쪽에서도 받아 옴
local function isNeededByPolestar(itemID)
  local P = _G.Polestar
  if type(P) ~= "table" then return false end
  local Q = P.QuestDB
  if type(Q) == "table" and type(Q.IsItemNeededAhead) == "function" then
    local ok, v = pcall(Q.IsItemNeededAhead, itemID)
    if ok and open(v) and v then return true end
  end
  local QoL = P.QoL
  if type(QoL) == "table" and type(QoL.Kept) == "function" then
    local ok, v = pcall(QoL.Kept, itemID)
    if ok and open(v) and v then return true end
  end
  return false
end

local polestarHooked = false
local function ensurePolestarHook()
  if polestarHooked then return end
  local P = _G.Polestar
  if type(P) == "table" and type(P.On) == "function" then
    polestarHooked = true
    pcall(P.On, "QUESTDB_ITEM_QUESTS", function() QI.ScheduleRefresh(0.2) end)
  end
end

local function polestarItemQuests(itemID)
  ensurePolestarHook()
  local P = _G.Polestar
  local Q = type(P) == "table" and P.QuestDB
  if type(Q) ~= "table" then return nil, nil end
  local qids, starters
  if type(Q.ItemQuests) == "function" then
    local ok, res = pcall(Q.ItemQuests, itemID)
    if ok and type(res) == "table" and #res > 0 then qids = res end
  end
  if type(Q.StartedBy) == "function" then
    local ok, res = pcall(Q.StartedBy, itemID)
    if ok and type(res) == "table" and #res > 0 then starters = res end
  end
  return qids, starters
end

local function polestarQuestLevel(questID)
  local P = _G.Polestar
  local Q = type(P) == "table" and P.QuestDB
  if type(Q) == "table" and type(Q.GetQuestLevel) == "function" then
    local ok, lvl = pcall(Q.GetQuestLevel, questID)
    if ok and open(lvl) and type(lvl) == "number" and lvl > 0 then return lvl end
  end
  return 0
end

local function itemHasSpell(itemID)
  local fn = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
  if type(fn) ~= "function" then return false end
  local ok, spellName, spellID = pcall(fn, itemID)
  if not ok then return false end
  if open(spellID) and type(spellID) == "number" and spellID > 0 then return true end
  if open(spellName) and type(spellName) == "string" and spellName ~= "" then return true end
  return false
end

local readableCache = {}
local function isReadableItem(itemID)
  local cached = readableCache[itemID]
  if cached ~= nil then return cached end
  local get = C_TooltipInfo and C_TooltipInfo.GetItemByID
  if type(get) ~= "function" then return false end
  local ok, data = pcall(get, itemID)
  if not (ok and type(data) == "table" and type(data.lines) == "table" and #data.lines > 0) then return false end
  local firstText = type(data.lines[1]) == "table" and data.lines[1].leftText
  if not (open(firstText) and type(firstText) == "string" and firstText ~= "") then return false end
  if _G.RETRIEVING_ITEM_INFO and firstText == _G.RETRIEVING_ITEM_INFO then return false end
  local marker = _G.ITEM_READABLE
  local found = false
  for i = 2, #data.lines do
    local line = data.lines[i]
    local text = type(line) == "table" and line.leftText
    if open(text) and type(text) == "string" and type(marker) == "string" and marker ~= "" and text == marker then
      found = true; break
    end
  end
  readableCache[itemID] = found
  return found
end

local function findActiveQuestForItemName(itemName)
  if not (open(itemName) and type(itemName) == "string" and #itemName >= 3) then return nil end
  if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo and C_QuestLog.GetQuestObjectives) then return nil end
  local needle = itemName:lower()
  local n = C_QuestLog.GetNumQuestLogEntries()
  if not (open(n) and type(n) == "number") then return nil end
  for i = 1, n do
    local qi = C_QuestLog.GetInfo(i)
    if qi and not (open(qi.isHeader) and qi.isHeader) and open(qi.questID) and type(qi.questID) == "number" and qi.questID > 0 then
      local objs = C_QuestLog.GetQuestObjectives(qi.questID)
      if type(objs) == "table" then
        for j = 1, #objs do
          local ot = objs[j] and objs[j].text
          if open(ot) and type(ot) == "string" and ot:lower():find(needle, 1, true) then return qi.questID end
        end
      end
    end
  end
  return nil
end

function QI.RefreshPlayerInfo()
  if UnitRace then
    local _, _, raceID = UnitRace("player")
    if open(raceID) and type(raceID) == "number" then
      playerRaceBit = RACE_MASK[raceID] or (raceID >= 1 and raceID <= 31 and (2 ^ (raceID - 1)) or 0)
    end
  end
  if UnitClass then
    local _, _, classID = UnitClass("player")
    if open(classID) and type(classID) == "number" and classID >= 1 then playerClassBit = 2 ^ (classID - 1) end
  end
  if UnitFactionGroup then
    local fac = UnitFactionGroup("player")
    if open(fac) and type(fac) == "string" then playerFaction = fac end
  end
  if UnitLevel then
    local lvl = UnitLevel("player")
    if open(lvl) and type(lvl) == "number" and lvl > 0 then playerLevel = lvl end
  end
end

-- 테스트용
function QI.SetPlayerInfoForTest(raceID, classID, faction, level)
  playerRaceBit = RACE_MASK[raceID] or 0
  playerClassBit = (classID and classID >= 1) and (2 ^ (classID - 1)) or 0
  playerFaction = faction
  if level ~= nil then playerLevel = level end
end

local requestedQuests = {}
function QI.QuestName(questID)
  if C_QuestLog and C_QuestLog.GetTitleForQuestID then
    local title = C_QuestLog.GetTitleForQuestID(questID)
    if open(title) and type(title) == "string" and title ~= "" then return title end
    if C_QuestLog.RequestLoadQuestByID and not requestedQuests[questID] then
      requestedQuests[questID] = true
      C_QuestLog.RequestLoadQuestByID(questID)
    end
  end
  local q = D().QUESTS and D().QUESTS[questID]
  if q and q[1] and q[1] ~= "" then return q[1] end
  return string.format("퀘스트 #%d", questID)
end

local pendingItemCache = {}

local function isQuestCompleted(questID)
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    local v = C_QuestLog.IsQuestFlaggedCompleted(questID)
    if open(v) and v then return true end
  end
  return false
end
local function isQuestActive(questID)
  if C_QuestLog and C_QuestLog.IsOnQuest then
    local v = C_QuestLog.IsOnQuest(questID)
    if open(v) and v then return true end
  end
  return false
end
local function anyQuestCompleted(list)
  if type(list) ~= "table" then return nil end
  for i = 1, #list do local qid = list[i]; if qid and isQuestCompleted(qid) then return qid end end
  return nil
end
local function anyQuestDoneOrActive(list)
  if type(list) ~= "table" then return nil end
  for i = 1, #list do local qid = list[i]; if qid and (isQuestCompleted(qid) or isQuestActive(qid)) then return qid end end
  return nil
end

local function checkQuestState(questID, role, liveQuestInfo, ctx)
  local q = D().QUESTS and D().QUESTS[questID]
  local reqLvl = q and q[2] or 0
  local qLvl = q and q[3] or 0
  if qLvl == 0 then qLvl = polestarQuestLevel(questID) end
  local races = q and q[4] or 0
  local classes = q and q[5] or 0
  local staticRep = q and (q[6] % 2 == 1) or false

  -- 종족 · 진영
  if races > 0 and playerRaceBit > 0 and not hasBit(races, playerRaceBit) then
    local isA, isH = hasAnyBit(races, ALLIANCE_BITS), hasAnyBit(races, HORDE_BITS)
    local reason = "race"
    if isA and not isH and playerFaction == "Horde" then reason = "alliance"
    elseif isH and not isA and playerFaction == "Alliance" then reason = "horde" end
    return { questID = questID, role = role, state = "unusable", reasonKey = reason, level = qLvl > 0 and qLvl or reqLvl }
  end
  -- 직업
  if classes > 0 and playerClassBit > 0 and not hasBit(classes, playerClassBit) then
    return { questID = questID, role = role, state = "unusable", reasonKey = "class", level = qLvl > 0 and qLvl or reqLvl }
  end

  local isOn = isQuestActive(questID)
  if not isOn and liveQuestInfo and open(liveQuestInfo.questID) and liveQuestInfo.questID == questID
     and open(liveQuestInfo.isActive) and liveQuestInfo.isActive then
    isOn = true
  end
  local isDone = isQuestCompleted(questID)
  local apiRep = nil
  if C_QuestLog and C_QuestLog.IsRepeatableQuest then
    local rv = C_QuestLog.IsRepeatableQuest(questID)
    if open(rv) and type(rv) == "boolean" then apiRep = rv end
  end
  -- 포에버는 퀘스트 목록에 없는 반복 퀘스트를 false 로 줄 때가 있음 → 표의 반복 표시와 합침 (반복 퀘템을 버림 판정하지 않게)
  local repeatable = staticRep or (apiRep == true)

  local supersededBy = D().SUPERSEDED and anyQuestCompleted(D().SUPERSEDED[questID]) or nil
  local excludedBy = D().EXCL and anyQuestDoneOrActive(D().EXCL[questID]) or nil
  local isGrey = qLvl > 0 and playerLevel > 0 and qLvl <= greyLevel(playerLevel)
  local isOutleveledRep = qLvl > 0 and qLvl < 48 and playerLevel > 0 and (isGrey or playerLevel >= qLvl + 4)
  local isQuestClass = ctx and ctx.isQuestClass or false
  local neededAhead = ctx and ctx.neededByPolestar or false

  local state, reasonKey
  if isOn then state = "active"
  elseif supersededBy then state = "done"
  elseif excludedBy then state = "unusable"; reasonKey = "exclusive"
  elseif repeatable then
    if isOutleveledRep and isQuestClass and not neededAhead and not hasBit(role, 1) then state = "grey" else state = "repeatable" end
  elseif isDone then state = "done"
  elseif hasBit(role, 1) then state = "starter"
  elseif neededAhead then state = "upcoming"
  elseif isGrey and isQuestClass then state = "grey"
  elseif (hasBit(role, 4) and not hasBit(role, 2)) or isQuestClass then state = "dropped"
  else state = "upcoming" end

  return { questID = questID, role = role, state = state, reasonKey = reasonKey, level = qLvl > 0 and qLvl or reqLvl,
           isOn = isOn, isDone = isDone, apiRep = apiRep, supersededBy = supersededBy, excludedBy = excludedBy }
end

local STATE_ORDER = { active = 1, starter = 2, upcoming = 3, repeatable = 4, done = 5, dropped = 6, grey = 7, unusable = 8 }
local function sortQuests(a, b)
  local oa, ob = STATE_ORDER[a.state] or 9, STATE_ORDER[b.state] or 9
  if oa ~= ob then return oa < ob end
  return a.questID < b.questID
end

-- 2.16.1: 절대 「버려도 됨」 이 아닌 도구 · 재료 (게임에서 도적 도구를 버려도 됨으로 보여 버렸다가 자물쇠 따기 못 함)
--   직업 · 전문기술 · 주문에 계속 쓰이는 것들. 퀘스트 표에 들어 있어도 퀘스트가 끝났다고 버리면 안 됨.
local NEVER_TOSS = {
  [5060] = true,   -- 도적 도구 (자물쇠 따기)
  [5140] = true, [5530] = true,   -- 섬광 화약 · 실명 가루
  [2901] = true, [7005] = true, [5956] = true, [6219] = true, [9149] = true, [10498] = true,   -- 곡괭이 · 무두칼 · 망치 · 스패너 · 현자의 돌 · 미세 조정기
  [6256] = true, [6365] = true, [6366] = true, [6367] = true, [12225] = true, [19022] = true, [19970] = true,   -- 낚싯대
  [6218] = true, [6339] = true, [11130] = true, [11145] = true, [16207] = true,   -- 마부 막대
  [6948] = true, [6265] = true, [17030] = true, [17031] = true, [17032] = true, [17033] = true, [21177] = true,   -- 귀환석 · 영혼의 조각 · 십자가 · 룬 · 징표
  [17020] = true, [17026] = true, [17028] = true, [17029] = true, [17056] = true, [17057] = true, [17058] = true,   -- 주문 재료
  [5175] = true, [5176] = true, [5177] = true, [5178] = true,   -- 주술사 토템
  [4471] = true,   -- 부싯돌과 부시 (요리)
}
QI.NEVER_TOSS = NEVER_TOSS

-- 순수 퀘스트 잡동사니인지 (거래 물품 · 장비 · 보상 · 도안 · 주문 배우는 아이템은 절대 아님)
local function isPureQuestClutter(itemID, itemFlags, hasStarterRole, hasSourceRole, containerInfo, liveQuestInfo)
  if NEVER_TOSS[itemID] then return false, 0, 1 end
  if itemFlags and (hasBit(itemFlags, 2) or hasBit(itemFlags, 4)) then return false, 0, 1 end
  local classID, quality, bindType, sellPrice, isReagent
  if C_Item and C_Item.GetItemInfoInstant then
    local _, _, _, _, _, cID = C_Item.GetItemInfoInstant(itemID)
    if open(cID) then classID = cID end
  end
  if C_Item and C_Item.GetItemInfo then
    local nm, _, q, _, _, _, _, _, _, _, sp, cID, _, bt, _, _, reagent = C_Item.GetItemInfo(itemID)
    if open(nm) and nm ~= nil then
      if open(q) then quality = q end
      if open(sp) then sellPrice = sp end
      if open(cID) then classID = cID end
      if open(bt) then bindType = bt end
      if open(reagent) then isReagent = reagent end
    else
      pendingItemCache[itemID] = true
      if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
    end
  end
  if isReagent then return false, sellPrice or 0, quality or 1 end
  local questClass = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12
  local bindQuest = Enum and Enum.ItemBind and Enum.ItemBind.Quest or 4
  local isBound = containerInfo and open(containerInfo.isBound) and containerInfo.isBound or false
  local itemQuality = quality or (containerInfo and open(containerInfo.quality) and containerInfo.quality) or 1
  local liveIsQuest = liveQuestInfo and open(liveQuestInfo.isQuestItem) and liveQuestInfo.isQuestItem or false
  -- 안전 우선: 외부 DB의 아이템 플래그/퀘스트 연관 역할만으로는 폐기 가능하다고 판단하지 않는다.
  -- 포에버가 실제로 퀘스트 분류/퀘스트 귀속/가방 퀘스트 표시 중 하나를 확인한 경우만 X 후보.
  -- 귀속된 일반 기타 아이템은 퀘스트를 시작하거나 진행하는 재사용 도구일 수 있다.
  if classID == questClass or bindType == bindQuest or liveIsQuest then
    return true, sellPrice or 0, itemQuality
  end
  return false, sellPrice or 0, itemQuality
end

-- 판정: 퀘스트와 상관없는 아이템이면 nil
-- { status, canCleanup, needsConfirm, pure, sellPrice, quality, quests = { {questID, state, role, level, reasonKey}, ... } }
function QI.EvaluateItem(itemID, bag, slot, containerInfo)
  if not open(itemID) or type(itemID) ~= "number" or itemID <= 0 then return nil end
  if playerRaceBit == 0 and playerClassBit == 0 then QI.RefreshPlayerInfo() end

  local liveQuestInfo = nil
  if bag ~= nil and slot ~= nil and C_Container and C_Container.GetContainerItemQuestInfo then
    liveQuestInfo = C_Container.GetContainerItemQuestInfo(bag, slot)
  end
  local entry = D().ITEMS and D().ITEMS[itemID]
  local itemFlags = entry and entry[1] or 0

  local questClass = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12
  local bindQuest = Enum and Enum.ItemBind and Enum.ItemBind.Quest or 4
  local instClassID, instSubClassID, liveBindType, liveName
  if C_Item and C_Item.GetItemInfoInstant then
    local _, _, _, _, _, cID, scID = C_Item.GetItemInfoInstant(itemID)
    if open(cID) then instClassID = cID end
    if open(scID) then instSubClassID = scID end
  end
  if C_Item and C_Item.GetItemInfo then
    local nm, _, _, _, _, _, _, _, _, _, _, cID, scID, bt = C_Item.GetItemInfo(itemID)
    if open(nm) and nm ~= nil then
      liveName = nm
      if open(cID) then instClassID = cID end
      if open(scID) then instSubClassID = scID end
      if open(bt) then liveBindType = bt end
    end
  end
  liveName = liveName or (containerInfo and open(containerInfo.itemName) and containerInfo.itemName) or nil
  local liveIsQuest = liveQuestInfo and open(liveQuestInfo.isQuestItem) and liveQuestInfo.isQuestItem or false
  local ctx = {
    isQuestClass = (instClassID == questClass) or (liveBindType == bindQuest) or liveIsQuest or (itemFlags and hasBit(itemFlags, 1)),
    neededByPolestar = isNeededByPolestar(itemID),
  }

  local seen, questList = {}, {}
  local hasStarterRole, hasSourceRole = false, false
  if entry then
    for i = 2, #entry, 2 do
      local qid, role = entry[i], entry[i + 1] or 0
      if qid and not seen[qid] then
        seen[qid] = true
        if hasBit(role, 1) then hasStarterRole = true end
        if hasBit(role, 4) then hasSourceRole = true end
        tinsert(questList, checkQuestState(qid, role, liveQuestInfo, ctx))
      end
    end
  end

  local psQuests, psStarters = polestarItemQuests(itemID)
  for _, qid in ipairs(psStarters or {}) do
    if type(qid) == "number" and qid > 0 and not seen[qid] then
      seen[qid] = true; hasStarterRole = true
      tinsert(questList, checkQuestState(qid, 1, liveQuestInfo, ctx))
    end
  end
  for _, qid in ipairs(psQuests or {}) do
    if type(qid) == "number" and qid > 0 and not seen[qid] then
      seen[qid] = true
      tinsert(questList, checkQuestState(qid, 2, liveQuestInfo, ctx))
    end
  end

  if liveQuestInfo and open(liveQuestInfo.questID) and type(liveQuestInfo.questID) == "number" and liveQuestInfo.questID > 0 then
    local lqid = liveQuestInfo.questID
    if not seen[lqid] then
      seen[lqid] = true; hasStarterRole = true
      tinsert(questList, checkQuestState(lqid, 1, liveQuestInfo, ctx))
    end
  end

  -- 끝난 퀘스트의 보상 기념품 (주문 없는 일반/하급 퀘스트 분류 아이템 · 읽을 수 있는 잡동사니만)
  local rewardSouvenir = false
  if #questList == 0 and D().REWARDS and D().REWARDS[itemID] then
    local hasLoot = containerInfo and open(containerInfo.hasLoot) and containerInfo.hasLoot or false
    local itemQ = (containerInfo and open(containerInfo.quality) and containerInfo.quality) or 1
    local noSpell = not itemHasSpell(itemID)
    local deadQuestReward = (instClassID == questClass) and noSpell and not hasLoot and itemQ <= 1
    local loreSouvenir = (instClassID == 15) and ((instSubClassID or 0) == 0) and noSpell and not hasLoot and itemQ <= 1 and isReadableItem(itemID)
    if deadQuestReward or loreSouvenir then
      rewardSouvenir = true
      ctx.isQuestClass = true
      for _, qid in ipairs(D().REWARDS[itemID]) do
        if qid and not seen[qid] then
          seen[qid] = true
          tinsert(questList, checkQuestState(qid, 8, liveQuestInfo, ctx))
        end
      end
    end
  end

  if #questList == 0 then
    -- 표에 없는 새 퀘스트 아이템: 진행 중 퀘스트 목표에 이름이 있으면 「진행 중」, 아니면 「모름」 (버림 판정 안 함)
    if not ctx.isQuestClass then return nil end
    local sellPrice, quality
    if C_Item and C_Item.GetItemInfo then
      local nm, _, q, _, _, _, _, _, _, _, sp = C_Item.GetItemInfo(itemID)
      if open(nm) and nm ~= nil then
        if open(q) then quality = q end
        if open(sp) then sellPrice = sp end
      end
    end
    quality = quality or (containerInfo and open(containerInfo.quality) and containerInfo.quality) or 1
    local matched = findActiveQuestForItemName(liveName)
    if matched then
      return { itemID = itemID, status = "active", canCleanup = false, needsConfirm = false, pure = true, sellPrice = sellPrice or 0,
               quality = quality, quests = { { questID = matched, role = 2, state = "active", level = 0, isOn = true } } }
    end
    return { itemID = itemID, status = "unknown", canCleanup = false, needsConfirm = false, sellPrice = sellPrice or 0, quality = quality, quests = {} }
  end

  tsort(questList, sortQuests)
  local status = questList[1].state   -- 진행 중 > 시작 > 아직 안 받음 > 반복 > 완료 > 목록에 없음 > 회색 > 못 함
  local pure, sellPrice, quality = isPureQuestClutter(itemID, itemFlags, hasStarterRole, hasSourceRole, containerInfo, liveQuestInfo)
  if rewardSouvenir then pure = (status == "done") end
  if NEVER_TOSS[itemID] then pure = false end   -- 도구 · 재료는 어느 길로도 「버려도 됨」 아님
  -- 원본 DB에서 퀘스트에 필요하다고만 알려 준 물건은, 실제 퀘스트 아이템 확인 전에는 보관.
  -- 가방의 퀘스트 아이템 표시가 누락되더라도 포에버의 일반 도구를 버리게 안내하지 않음.
  if hasSourceRole and instClassID ~= questClass and liveBindType ~= bindQuest and not liveIsQuest then pure = false end
  local canCleanup = (status == "done" or status == "dropped" or status == "grey" or status == "unusable") and pure
  return { itemID = itemID, status = status, canCleanup = canCleanup, needsConfirm = canCleanup and (quality or 1) >= 2,
           pure = pure, sellPrice = sellPrice or 0, quality = quality or 1, quests = questList }
end

-- ── 글자 · 색 ──
local TAG = {
  active = { "진행 중", .31, .76, .97 }, starter = { "퀘스트 시작", 1, .84, .31 }, upcoming = { "아직 안 받음", 1, .72, .30 },
  repeatable = { "반복", .50, .80, .77 }, done = { "완료", .51, .78, .52 }, dropped = { "목록에 없음", .51, .78, .52 },
  grey = { "회색 퀘스트", .65, .78, .65 },
}
local REASON = { alliance = "얼라이언스 전용", horde = "호드 전용", class = "다른 직업", race = "다른 종족", exclusive = "다른 쪽을 고름" }
local C_KEEP, C_TOSS, C_UNUSE, C_UNKNOWN = { .68, .72, .74 }, { .51, .78, .52 }, { .65, .84, .65 }, { .78, .76, .68 }
local VERDICT = {
  active = { "보관 · 진행 중인 퀘스트", { .31, .76, .97 } },
  starter = { "보관 · 퀘스트를 시작하는 아이템", { 1, .84, .31 } },
  upcoming = { "보관 · 아직 안 받은 퀘스트", { 1, .72, .30 } },
  repeatable = { "보관 · 반복 퀘스트", { .50, .80, .77 } },
  unknown = { "표에 없는 퀘스트 아이템 (판단 안 함)", C_UNKNOWN },
}
local CLEAN = {
  done = { "팔거나 버려도 됨 · 퀘스트 완료", "퀘스트 완료 (다른 용도 확인 필요)" },
  dropped = { "팔거나 버려도 됨 · 퀘스트 목록에 없음", "퀘스트 목록에 없음 (다른 용도 확인 필요)" },
  grey = { "팔거나 버려도 됨 · 회색 퀘스트", "회색 퀘스트 (다른 용도 확인 필요)" },
  unusable = { "팔거나 버려도 됨 · 이 캐릭터는 못 하는 퀘스트", "이 캐릭터는 못 하는 퀘스트 (다른 용도 확인 필요)" },
}

function QI.Verdict(res)
  local v = VERDICT[res.status]
  if v then return v[1], v[2] end
  local c = CLEAN[res.status] or CLEAN.unusable
  if res.canCleanup then return c[1], (res.status == "unusable") and C_UNUSE or C_TOSS end
  return c[2], C_KEEP
end

function QI.Tag(q)
  local t = TAG[q.state]
  if t then return t[1], t[2], t[3], t[4] end
  return REASON[q.reasonKey or "race"] or "다른 종족", .65, .75, .65
end

-- 가방 칸 글자: X 버려도 됨 · ! 퀘스트 시작 · Q 진행 중 · ? 아직 안 받음 · R 반복
function QI.Badge(res)
  if not res then return nil end
  if res.canCleanup then return "X", .35, .90, .45 end
  if res.status == "starter" then return "!", 1, .84, .20 end
  if res.status == "active" then return "Q", .31, .78, 1 end
  if res.status == "upcoming" then return "?", 1, .72, .30 end
  if res.status == "repeatable" then return "R", .50, .85, .80 end
  return nil
end

-- ── 툴팁 ──
local MAX_SHOWN = 4
local function bagFromTooltip(tooltip, data)
  if type(data) == "table" and open(data.bagIndex) and open(data.slotIndex)
     and type(data.bagIndex) == "number" and type(data.slotIndex) == "number" then
    return data.bagIndex, data.slotIndex
  end
  if tooltip and type(tooltip.GetOwner) == "function" then
    local owner = tooltip:GetOwner()
    if owner and type(owner.GetBagID) == "function" and type(owner.GetID) == "function" then
      local okB, bag = pcall(owner.GetBagID, owner)
      local okS, slot = pcall(owner.GetID, owner)
      if okB and okS and open(bag) and open(slot) and type(bag) == "number" and type(slot) == "number" then return bag, slot end
    end
  end
  return nil, nil
end

local function itemIDFromTooltip(tooltip, data)
  if type(data) == "table" and open(data.id) and type(data.id) == "number" and data.id > 0 then return data.id end
  if tooltip and type(tooltip.GetItem) == "function" then
    local _, link = tooltip:GetItem()
    if open(link) and type(link) == "string" then return tonumber(link:match("item:(%d+)")) end
  end
  return nil
end

function QI.AppendTooltip(tooltip, data)
  if not tooltip or type(tooltip.AddLine) ~= "function" then return end
  local db = QI:GetDB()
  if not db.enabled or not db.tooltip then return end
  local itemID = itemIDFromTooltip(tooltip, data)
  if not itemID then return end
  local bag, slot = bagFromTooltip(tooltip, data)
  local info = (bag ~= nil and slot ~= nil and C_Container and C_Container.GetContainerItemInfo) and C_Container.GetContainerItemInfo(bag, slot) or nil
  local ok, res = pcall(QI.EvaluateItem, itemID, bag, slot, info)
  if not ok or not res then return end
  local label, col = QI.Verdict(res)
  tooltip:AddLine(" ")
  tooltip:AddLine("니니툴 퀘템: " .. label, col[1], col[2], col[3], true)
  local total = #res.quests
  for i = 1, math.min(total, MAX_SHOWN) do
    local q = res.quests[i]
    local name = QI.QuestName(q.questID)
    if q.level and q.level > 0 then name = name .. string.format(" (%d레벨)", q.level) end
    local tag, r, g, b = QI.Tag(q)
    if type(tooltip.AddDoubleLine) == "function" then
      tooltip:AddDoubleLine("  " .. name, tag, .88, .88, .88, r, g, b)
    else
      tooltip:AddLine("  " .. name .. " - " .. tag, r, g, b)
    end
  end
  if total > MAX_SHOWN then tooltip:AddLine(string.format("  … 외 %d개", total - MAX_SHOWN), .6, .6, .6) end
end

local tooltipHooked = false
local function hookTooltip()
  if tooltipHooked then return end
  local TDP = _G.TooltipDataProcessor
  local ItemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
  if TDP and type(TDP.AddTooltipPostCall) == "function" and ItemType ~= nil then
    tooltipHooked = true
    TDP.AddTooltipPostCall(ItemType, function(tooltip, data) QI.AppendTooltip(tooltip, data) end)
    return
  end
  for _, tt in ipairs({ _G.GameTooltip, _G.ItemRefTooltip }) do
    if tt and type(tt.HasScript) == "function" and tt:HasScript("OnTooltipSetItem") then
      tooltipHooked = true
      tt:HookScript("OnTooltipSetItem", function(self) QI.AppendTooltip(self, nil) end)
    end
  end
end

-- ── 가방 칸 표시 ──
local hookedFrames = setmetatable({}, { __mode = "k" })
local badges = setmetatable({}, { __mode = "k" })

local function ensureBadge(button)
  local b = badges[button]
  if b then return b end
  local ov = CreateFrame("Frame", nil, button)
  ov:SetSize(15, 15)
  ov:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
  ov:SetFrameLevel(button:GetFrameLevel() + 6)
  local bg = ov:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(ov)
  bg:SetColorTexture(.06, .06, .07, .85)
  local text = ov:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  text:SetPoint("CENTER", ov, "CENTER", 0, 0)
  ov.text = text
  ov:Hide()
  badges[button] = ov
  return ov
end

local function badgesOn()
  local db = QI:GetDB()
  return db.enabled and db.badges
end

-- 2.16.2: 판정 결과 기억 (가방을 다시 그릴 때마다 칸마다 새로 계산하지 않게)
-- 같은 아이템 · 같은 가방 퀘스트 표시 · 같은 품질/귀속이면 같은 결과. 퀘스트 받기 · 완료 · 포기 · 레벨업 ·
-- 아이템 정보 도착 때 통째로 비운다 (QI.Invalidate). 아이템 정보가 아직 안 온 판정은 기억하지 않는다.
local evalCache, evalCount = {}, 0
local EVAL_CACHE_MAX = 400
function QI.Invalidate()
  evalCache, evalCount = {}, 0
  QI.cacheVersion = (QI.cacheVersion or 0) + 1
end
local function bstr(v) if not open(v) then return "?" end return v and "1" or "0" end
function QI.EvaluateCached(itemID, bag, slot, info)
  if not open(itemID) or type(itemID) ~= "number" then return nil end
  local lq = bag ~= nil and slot ~= nil and C_Container and C_Container.GetContainerItemQuestInfo
    and C_Container.GetContainerItemQuestInfo(bag, slot) or nil
  local key = itemID .. ":" .. (lq and (tostring(open(lq.questID) and lq.questID or "?") .. bstr(lq.isActive) .. bstr(lq.isQuestItem)) or "-")
    .. ":" .. (info and (tostring(open(info.quality) and info.quality or "?") .. bstr(info.isBound) .. bstr(info.hasLoot)) or "-")
  local hit = evalCache[key]
  if hit ~= nil then return hit or nil end
  local ok, res = pcall(QI.EvaluateItem, itemID, bag, slot, info)
  if not ok then return nil end
  if not pendingItemCache[itemID] then
    if evalCount >= EVAL_CACHE_MAX then evalCache, evalCount = {}, 0 end
    evalCache[key] = res or false
    evalCount = evalCount + 1
  end
  return res
end

-- 2.16.2: 퀘스트 목록이 실제로 바뀌었는지 (받기 · 끝 · 완료 표시). 몹 한 마리 잡을 때마다 오는 QUEST_LOG_UPDATE 를 걸러냄
local lastQuestSig
function QI.QuestLogSignature()
  local n
  if C_QuestLog and type(C_QuestLog.GetNumQuestLogEntries) == "function" then n = C_QuestLog.GetNumQuestLogEntries()
  elseif type(GetNumQuestLogEntries) == "function" then n = GetNumQuestLogEntries() end
  if not open(n) or type(n) ~= "number" or type(GetQuestLogTitle) ~= "function" then return nil end
  local parts = {}
  for i = 1, n do
    local ok, _, _, _, isHeader, _, isComplete, _, questID = pcall(GetQuestLogTitle, i)
    if ok and open(isHeader) and not isHeader and open(questID) and questID then
      parts[#parts + 1] = tostring(questID) .. ((open(isComplete) and isComplete) and "c" .. tostring(isComplete) or "")
    end
  end
  return table.concat(parts, ",")
end
function QI.QuestLogChanged()
  local sig = QI.QuestLogSignature()
  if sig == nil then return true end
  if sig == lastQuestSig then return false end
  lastQuestSig = sig
  return true
end

function QI.PaintButton(button)
  local existing = badges[button]
  local function hide() if existing then existing:Hide() end end
  if not badgesOn() then return hide() end
  if type(button.GetBagID) ~= "function" or type(button.GetID) ~= "function" then return hide() end
  local okB, bag = pcall(button.GetBagID, button)
  local okS, slot = pcall(button.GetID, button)
  if not (okB and okS and open(bag) and open(slot) and type(bag) == "number" and type(slot) == "number") then return hide() end
  local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
  if not (info and open(info.itemID) and type(info.itemID) == "number" and info.itemID > 0) then return hide() end
  local res = QI.EvaluateCached(info.itemID, bag, slot, info)
  local glyph, r, g, b = QI.Badge(res)
  if not glyph then return hide() end
  local ov = ensureBadge(button)
  ov.text:SetText(glyph)
  ov.text:SetTextColor(r, g, b)
  ov:Show()
end

local function updateContainerFrame(frame)
  if not frame or type(frame.EnumerateValidItems) ~= "function" then return end
  for _, button in frame:EnumerateValidItems() do QI.PaintButton(button) end
end

local function allContainerFrames()
  local out = {}
  local cfc = _G.ContainerFrameContainer
  local list = cfc and cfc.ContainerFrames
  if type(list) == "table" then for _, f in ipairs(list) do out[#out + 1] = f end end
  if _G.ContainerFrameCombinedBags then out[#out + 1] = _G.ContainerFrameCombinedBags end
  return out
end

local function hookContainerFrames()
  if not hooksecurefunc then return end
  for _, frame in ipairs(allContainerFrames()) do
    if not hookedFrames[frame] and type(frame.UpdateItems) == "function" then
      hooksecurefunc(frame, "UpdateItems", updateContainerFrame)
      hookedFrames[frame] = true
    end
  end
end

-- Baganator 를 쓰면 그 가방에도 같은 글자
local baganatorRegistered = false
local function registerBaganator()
  if baganatorRegistered then return end
  local B = _G.Baganator
  local API = type(B) == "table" and B.API
  if not (type(API) == "table" and type(API.RegisterCornerWidget) == "function") then return end
  baganatorRegistered = true
  pcall(API.RegisterCornerWidget, "니니툴 퀘템", "ninitools_quest_items",
    function(widget, details)
      if not badgesOn() then return false end
      local itemID = type(details) == "table" and open(details.itemID) and details.itemID or nil
      if not itemID then return false end
      local bag = open(details.bagID) and details.bagID or nil
      local slot = open(details.slotID) and details.slotID or nil
      local info = (bag ~= nil and slot ~= nil and C_Container and C_Container.GetContainerItemInfo) and C_Container.GetContainerItemInfo(bag, slot) or nil
      local res = QI.EvaluateCached(itemID, bag, slot, info)
      local glyph, r, g, b = QI.Badge(res)
      if not glyph then return false end
      widget.text:SetText(glyph)
      widget.text:SetTextColor(r, g, b)
      return true
    end,
    function(itemButton)
      local ov = CreateFrame("Frame", nil, itemButton)
      ov:SetSize(15, 15)
      local bg = ov:CreateTexture(nil, "BACKGROUND")
      bg:SetAllPoints(ov)
      bg:SetColorTexture(.06, .06, .07, .85)
      local text = ov:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
      text:SetPoint("CENTER", ov, "CENTER", 0, 0)
      ov.text = text
      return ov
    end,
    { corner = "top_left", priority = 2 })
end

function QI.RedrawBags()
  hookContainerFrames()
  registerBaganator()
  for _, frame in ipairs(allContainerFrames()) do
    if hookedFrames[frame] and type(frame.IsShown) == "function" and frame:IsShown() then updateContainerFrame(frame) end
  end
  local B = _G.Baganator
  local API = type(B) == "table" and B.API
  if baganatorRegistered and type(API) == "table" and type(API.RequestItemButtonsRefresh) == "function" then
    local reasons = B.Constants and B.Constants.RefreshReason
    pcall(API.RequestItemButtonsRefresh, reasons and reasons.ItemWidgets and { reasons.ItemWidgets } or nil)
  end
end

-- 가방 칸 표시 상태 세기 (설정 화면 · 자가진단용)
function QI.CountBags()
  local n = { toss = 0, keep = 0 }
  if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return n end
  for bag = 0, 4 do
    for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and open(info.itemID) and type(info.itemID) == "number" then
        local res = QI.EvaluateCached(info.itemID, bag, slot, info)
        if res then
          if res.canCleanup then n.toss = n.toss + 1 else n.keep = n.keep + 1 end
        end
      end
    end
  end
  return n
end

-- ── 새로 그리기 (이벤트가 몰려도 한 번만 · 2.16.2 부터 NT.DelayedCallback) ──
function QI.ScheduleRefresh(delay)
  if NT.DelayedCallback then
    NT.DelayedCallback(QI.RedrawBags, delay or .15)
  else
    QI.RedrawBags()
  end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LEVEL_UP", "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN",
                     "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "PLAYER_LOGIN" then
    QI.RefreshPlayerInfo()
    hookTooltip()
    QI.QuestLogChanged()
    QI.ScheduleRefresh(.2)
    return
  end
  -- 2.16.2: 꺼 두면 아무것도 안 함 (켜고 끌 때는 QI:Set 이 다시 그림)
  if not QI:IsEnabled() then return end
  if event == "PLAYER_LEVEL_UP" then
    QI.RefreshPlayerInfo()
    QI.Invalidate()
    QI.ScheduleRefresh(.2)
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if open(arg1) and pendingItemCache[arg1] then
      pendingItemCache[arg1] = nil
      if arg2 ~= false then QI.Invalidate(); QI.ScheduleRefresh(.15) end
    end
  elseif event == "BAG_UPDATE_DELAYED" then
    QI.ScheduleRefresh(.15)   -- 가방 내용만 바뀜 · 판정 기억은 그대로 씀
  elseif event == "QUEST_LOG_UPDATE" then
    -- 몹 잡을 때마다 오는 진행도 갱신은 무시 · 퀘스트를 받거나 끝내거나 완료 표시가 바뀌었을 때만
    if QI.QuestLogChanged() then QI.Invalidate(); QI.ScheduleRefresh(.3) end
  else   -- QUEST_TURNED_IN · QUEST_ACCEPTED · QUEST_REMOVED · QUEST_DATA_LOAD_RESULT
    QI.QuestLogChanged()
    QI.Invalidate()
    QI.ScheduleRefresh(.15)
  end
end)
