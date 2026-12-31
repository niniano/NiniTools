-- NiniTools 2.8.12: WoW 포에버용 던전 기록 (한 번 돈 던전 = 한 판).
-- 파티 던전에 들어가면 판을 시작하고 걸린 시간 · 얻은 골드 · 경험치 · 보스 잡은 시각(스플릿) · 죽은 횟수를 센다.
-- 밖에 나갔다가 15분 안에 같은 던전에 다시 들어오면(시체 찾기 · 수리) 같은 판으로 이어 간다.
-- 다른 던전에 들어가거나, 15분이 지나거나, 던전을 초기화하면 판을 끝내고 기록에 남긴다 (최근 30판).
-- 2.10.0: 패널 새 디자인 (보스 초상화 · 시간당 인스턴스 · 시간당 골드/경험치 · 밖에 있던 시간)
--         보스 줄 오류 고침 · 안내서를 이름으로도 찾음 · 못 찾으면 지난 판에서 배운 순서(보스 k/N*) · 초상화는 보스를 대상/마우스오버로 볼 때 그림
--         포에버 보스 표 (DungeonBossData.lua · 클래식 던전 19곳, 날개 나눔) · 한글 이름은 게임 NPC 정보에서 · 파티 찾기 보스 목록도 시도
-- NiniTools_Camelot.toc 에만 들어간다. 본섭은 쐐기 기록이 따로 있으니 싣지 않는다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools

local DR = {}
NT.DungeonRun = DR

local DEFAULTS = { enabled = true, panel = true, x = -420, y = 160 }
local REJOIN = 15 * 60
local KEEP = 30
local MIN_KEEP_SEC = 60

local panel
local unlocked = false

local function now() return (GetServerTime and GetServerTime()) or time() end

function DR:GetDB()
  local main = NT:GetDB()
  main.modules = type(main.modules) == "table" and main.modules or {}
  local db = main.modules.dungeonRun
  if type(db) ~= "table" then db = {}; main.modules.dungeonRun = db end
  for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
  db.runs = type(db.runs) == "table" and db.runs or {}
  for _, k in ipairs({ "npcNames", "bossNames", "encNpc", "wingByMap" }) do
    if type(db[k]) ~= "table" then db[k] = {} end
  end
  return db
end

function DR:IsEnabled() return self:GetDB().enabled ~= false end

-- ── 글자 ──
local function comma(n)
  local s = tostring(math.floor(math.abs(tonumber(n) or 0)))
  local out, k = s, 0
  repeat out, k = out:gsub("^(%d+)(%d%d%d)", "%1,%2") until k == 0
  return out
end

function DR.Money(copper)
  copper = math.floor(math.abs(tonumber(copper) or 0))
  local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
  if g > 0 then return string.format("%s골 %d실", comma(g), s) end
  if s > 0 then return string.format("%d실 %d코", s, c) end
  return c .. "코"
end

function DR.Clock(sec)
  sec = math.max(0, math.floor(tonumber(sec) or 0))
  local h, m, s = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
  if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
  return string.format("%d:%02d", m, s)
end

function DR.XP(n) return comma(n) end

-- ── 판 관리 ──
function DR:Current() return self:GetDB().current end

function DR:Elapsed(run)
  run = run or self:Current()
  if not run then return 0 end
  return (run.ended or run.left or now()) - (run.start or now())
end

local function snapshotPlayer()
  local d = DR.track
  d.money = GetMoney and GetMoney() or 0
  d.xp = UnitXP and UnitXP("player") or 0
  d.xpMax = UnitXPMax and UnitXPMax("player") or 0
  d.level = UnitLevel and UnitLevel("player") or 0
end
DR.track = {}

function DR:Finish(reason)
  local db = self:GetDB()
  local run = db.current
  if not run then return end
  pcall(self.ScanLoot, self, run)   -- 2.15.0: 끝나기 전에 입찰 결과를 한 번 더 확인
  db.current = nil
  run.ended = run.left or now()
  run.left = nil
  run.reason = reason
  run.entryLoot = nil
  local dur = run.ended - (run.start or run.ended)
  if dur >= MIN_KEEP_SEC or #(run.bosses or {}) > 0 then
    table.insert(db.runs, run)
    while #db.runs > KEEP do table.remove(db.runs, 1) end
  end
  local summary = self:RollSummary(run)
  if summary then NT:Print(summary) end
  self:RefreshPanel()
  if self.PaintHistory then self:PaintHistory() end
  if NT.UI and NT.UI.RefreshVisiblePage and NT.UI.frame and NT.UI.frame:IsShown() then NT.UI:RefreshVisiblePage() end
end

function DR:Begin(name, instanceID, difficultyName, lfgID)
  local db = self:GetDB()
  if db.current then self:Finish("new") end
  db.current = {
    name = name, instanceID = instanceID, diff = difficultyName, lfg = lfgID,
    start = now(), date = date("%m/%d %H:%M"),
    gold = 0, spent = 0, xp = 0, deaths = 0, bosses = {},
    level = UnitLevel and UnitLevel("player") or nil,
  }
  snapshotPlayer()
  self:RefreshPanel()
end

-- 지금 있는 곳을 보고 판을 시작 · 이어 가기 · 잠시 나감으로 바꾼다.
-- loading = 로딩 화면을 지난 입장 (PLAYER_ENTERING_WORLD) · 2.14.0: 그때 시각 · 누적값을 적어 둠 (날개가 바뀌면 여기서 나눔)
local function markEntry(run)
  run.entryAt = now()
  run.entryGold, run.entrySpent, run.entryXP, run.entryDeaths = run.gold or 0, run.spent or 0, run.xp or 0, run.deaths or 0
  run.entryLoot = NT.LootValue and NT.LootValue.CopyCounts(run.loot) or nil   -- 2.19.0
end
function DR:CheckZone(loading)
  if not self:IsEnabled() or type(GetInstanceInfo) ~= "function" then return end
  local db = self:GetDB()
  local run = db.current
  if run and run.left and now() - run.left > REJOIN then self:Finish("timeout"); run = nil end
  local name, itype, _, difficultyName, _, _, _, instanceID, _, lfgID = GetInstanceInfo()
  if itype == "party" then
    if run and run.instanceID == instanceID then
      if run.left then run.outside = (run.outside or 0) + math.max(0, now() - run.left); run.left = nil; snapshotPlayer() end
      if lfgID and lfgID ~= 0 then run.lfg = lfgID end
      if loading then markEntry(run) end
    else
      self:Begin(name, instanceID, difficultyName, lfgID)
    end
  elseif run and not run.left then
    run.left = now()
  end
  self:RefreshPanel()
end

function DR:Inside()
  local run = self:Current()
  return run and not run.left
end

function DR:OnMoney()
  local d = self.track
  local m = GetMoney and GetMoney() or 0
  local delta = m - (d.money or m)
  d.money = m
  local run = self:Current()
  if not run or run.left or delta == 0 then return end
  if delta > 0 then run.gold = (run.gold or 0) + delta else run.spent = (run.spent or 0) - delta end
end

function DR:OnXP()
  local d = self.track
  local xp, max, lvl = UnitXP("player") or 0, UnitXPMax("player") or 0, UnitLevel("player") or 0
  local gain = 0
  if d.level and lvl > d.level then
    gain = math.max(0, (d.xpMax or 0) - (d.xp or 0)) + xp
  elseif d.xp and xp >= d.xp then
    gain = xp - d.xp
  end
  d.xp, d.xpMax, d.level = xp, max, lvl
  local run = self:Current()
  if run and not run.left and gain > 0 then run.xp = (run.xp or 0) + gain end
end

function DR:OnBoss(encounterID, name, success, npcs)
  local run = self:Current()
  if not run or run.left or success ~= 1 then return end
  for _, b in ipairs(run.bosses) do
    if (encounterID and b.id == encounterID) or b.name == name then return end
  end
  local kill = { id = encounterID, name = name or "?", t = self:Elapsed(run), npcs = npcs and #npcs > 0 and npcs or nil }
  -- 보스 표 줄과 맞으면 전투 ID · 전투 이름(한글)을 배워 둠 → 다음 판부터 이름 · 맞추기가 바로 됨
  local list = self:BossList(run)
  for _, b in ipairs(list or {}) do
    if b.npc and self:Matches(b, kill) then
      local db = self:GetDB()
      if encounterID then db.encNpc[encounterID] = b.npc end
      if name and name ~= "" then db.bossNames[b.npc] = name end
      break
    end
  end
  run.bosses[#run.bosses + 1] = kill
  self:RefreshPanel()
end

function DR:NewRun()
  self:Finish("manual")
  self:CheckZone()
  NT:Print(self:Inside() and "던전 기록: 새 판을 시작했어요." or "던전 기록: 지난 판을 끝냈어요. 던전에 들어가면 새로 시작해요.")
end

-- 2.15.0: 입찰 (주사위) — 이번 판에 내가 굴린 아이템과 결과 (사용자 「나오처럼 입찰 획득 아이템도」)
--   C_LootHistory 의 아이템마다 결과가 정해진 뒤(승자 있음 · 모두 포기) 한 번만 적는다.
--   입찰(Need 주 · 보조 특성) / 차비(Greed) / 형상변환 을 굴린 것만 · 포기 · 안 굴림은 안 적음.
local function rollPlain(v)   -- 이 파일의 plain() 은 아래에 있어서 따로 둠 (포에버 비밀 값 막기)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end
local ROLL_KIND = { [0] = "need", [1] = "need", [2] = "tmog", [3] = "greed" }

-- 결과가 정해진 아이템 하나를 판에 적음 (판마다 같은 아이템은 한 번 · /reload 해도 안 겹치게 판에 열쇠 저장)
function DR:RecordDrop(run, encounterID, drop, lootListKey)
  if not run or type(drop) ~= "table" then return false end
  lootListKey = rollPlain(lootListKey) or rollPlain(drop.lootListKey)
  encounterID = rollPlain(encounterID)
  if type(encounterID) ~= "number" or type(lootListKey) ~= "number" then return false end
  local key = encounterID .. ":" .. lootListKey
  run.rollKeys = run.rollKeys or {}
  if run.rollKeys[key] then return false end
  local state, won = rollPlain(drop.playerRollState), false
  local decided = drop.winner ~= nil or rollPlain(drop.allPassed) == true
  for _, info in ipairs(type(drop.rollInfos) == "table" and drop.rollInfos or {}) do
    local me = rollPlain(info.isSelf) == true
    if me and (state == nil or ROLL_KIND[state] == nil) and ROLL_KIND[rollPlain(info.state)] then state = rollPlain(info.state) end
    if rollPlain(info.isWinner) == true then decided = true; if me then won = true end end
  end
  if type(drop.winner) == "table" and rollPlain(drop.winner.isSelf) == true then won = true end
  local kind = ROLL_KIND[state]
  if not kind or not decided then return false end
  run.rollKeys[key] = true
  run.rolls = run.rolls or {}
  run.rolls[#run.rolls + 1] = { link = rollPlain(drop.itemHyperlink), kind = kind, won = won, t = self:Elapsed(run) }
  return true
end

-- 이벤트로 아이템 하나가 바뀌었을 때
function DR:OnLootDrop(encounterID, lootListKey)
  local run = self:Current()
  if not run or run.left then return end
  if not (C_LootHistory and type(C_LootHistory.GetSortedInfoForDrop) == "function") then return end
  local e, k = rollPlain(encounterID), rollPlain(lootListKey)
  if type(e) ~= "number" or type(k) ~= "number" then return end
  local ok, drop = pcall(C_LootHistory.GetSortedInfoForDrop, e, k)
  if ok and self:RecordDrop(run, e, drop, k) then self:RefreshPanel() end
end

-- 전리품 기록 전체를 훑기 (게임 안 「전리품 기록」 창과 같은 방법): 이 판이 시작한 뒤의 전투만
--   이벤트가 결과(승자)를 따로 안 알려 주는 경우가 있어서 보스 뒤 · 기록 갱신 · 패널 · 판 끝에 다시 확인
function DR:ScanLoot(run)
  run = run or self:Current()
  local LH = C_LootHistory
  if not run or not LH or type(LH.GetAllEncounterInfos) ~= "function" or type(LH.GetSortedDropsForEncounter) ~= "function" then return false end
  local okT, nowLH = pcall(LH.GetLootHistoryTime)
  nowLH = okT and rollPlain(nowLH) or nil
  -- 게임 확인(12/13): 전리품 시계는 밀리초 (41914941 · GetTime 은 초) → 게임 시계와 비교해 단위를 맞춤
  local scale = 1
  local gt = GetTime and GetTime() or nil
  if type(nowLH) == "number" and type(gt) == "number" and gt > 0 and nowLH > gt * 10 then scale = 1000 end
  local since = (type(nowLH) == "number") and (nowLH - (math.max(0, now() - (run.start or now())) + 10) * scale) or nil
  local okE, encs = pcall(LH.GetAllEncounterInfos)
  if not okE or type(encs) ~= "table" then return false end
  local added = false
  for _, enc in ipairs(encs) do
    local eid, st = rollPlain(enc.encounterID), rollPlain(enc.startTime)
    if type(eid) == "number" and (since == nil or (type(st) == "number" and st >= since)) then
      local okD, drops = pcall(LH.GetSortedDropsForEncounter, eid)
      for _, drop in ipairs(okD and type(drops) == "table" and drops or {}) do
        if self:RecordDrop(run, eid, drop) then added = true end
      end
    end
  end
  return added
end

-- 입찰 이긴 수 · 입찰 굴린 수 · 굴려서 얻은 아이템 링크 (입찰 · 차비 · 형상변환 모두)
function DR:RollStats(run)
  local needWon, needAll, items = 0, 0, {}
  for _, r in ipairs(run and run.rolls or {}) do
    if r.kind == "need" then needAll = needAll + 1; if r.won then needWon = needWon + 1 end end
    if r.won and r.link then items[#items + 1] = r.link end
  end
  return needWon, needAll, items
end

-- 판이 끝날 때 채팅창 한 줄 (굴린 게 있을 때만 · 아이템 링크는 눌러서 볼 수 있음)
function DR:RollSummary(run)
  local needWon, needAll, items = self:RollStats(run)
  if needAll == 0 and #items == 0 then return nil end
  return string.format("던전 기록: %s %s 끝 · 입찰 획득 %d/%d%s", run.name or "던전", self.Clock(self:Elapsed(run)),
    needWon, needAll, #items > 0 and (" · 얻음 " .. table.concat(items, " ")) or "")
end

-- 2.19.0: 이 판에서 주운 아이템 값 (상점가) · 개수 · 값이 큰 순서 목록
function DR:LootStats(run)
  if not (NT.LootValue and run and run.loot) then return 0, 0, {} end
  local list, n, v = NT.LootValue:List(run.loot)
  return v, n, list
end

-- 한 줄 요약 (홈 · 설정 화면용)
function DR:Line(run)
  local xpRate = ""
  local dur = self:Elapsed(run)
  if (run.xp or 0) > 0 and dur > 60 then xpRate = string.format(" (%s/시간)", DR.XP(run.xp / dur * 3600)) end
  local needWon, needAll = DR:RollStats(run)
  local lootV = DR:LootStats(run)
  return string.format("%s · %s · %s · 골드 +%s%s · XP %s%s · 보스 %d%s%s",
    run.date or "?", run.name or "?", DR.Clock(dur), DR.Money(run.gold),
    lootV > 0 and (" · Loot +" .. DR.Money(lootV)) or "", DR.XP(run.xp), xpRate,
    #(run.bosses or {}), (run.deaths or 0) > 0 and (" · 죽음 " .. run.deaths) or "",
    needAll > 0 and string.format(" · 입찰 %d/%d", needWon, needAll) or "")
end

function DR:Splits(run)
  local parts = {}
  for i, b in ipairs(run.bosses or {}) do parts[#parts + 1] = string.format("%d. %s %s", i, b.name, DR.Clock(b.t)) end
  return table.concat(parts, "  ·  ")
end

-- ── 화면 패널 ──
-- 2.10.0: 패널 새 디자인 (사용자: 나오 포에버 던전 창과 디자인 차이가 너무 남)
--   머리 (던전 이름 · 보스 k/N) → 시간당 인스턴스 5칸 → 시간 · 골드 · 경험치 3칸 (시간당) →
--   보스 줄 (초상화 · 잡은 시각 ✓ · 다음 보스) → 바닥 (죽음 · 밖에 있던 시간)
--   보스 목록과 초상화는 모험 안내서(EJ)에서 읽음 · 못 읽으면 잡은 보스만 줄로 보여 줌
local W = 300
local ROW = 20
local HOUR_LIMIT = 5   -- 클래식 · 포에버: 한 시간에 인스턴스 5개
-- 2.16.1: 크기 0 = 글자 높이에 맞춤 (18 → 15 로 줄어도 같이 줄어듦)
local COIN = {
  g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t",
  s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
  c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
}
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"

local function col(key, fb)
  local C = NT.UI and NT.UI.C
  local c = C and C[key]
  if c then return c[1], c[2], c[3] end
  return fb[1], fb[2], fb[3]
end
local function accent() return col("accent", { 0, .81, 1 }) end

-- 2.16.1: 골드 · 실버 · 코퍼를 와우 동전 그림으로 (사용자 「1골 15실 30코는 와우코인모양으로」)
--   게임 돈 표시처럼 0 인 단위는 뺌 · 전부 0 이면 0코퍼
function DR.Coins(copper)
  copper = math.floor(math.abs(tonumber(copper) or 0))
  local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
  local out = {}
  if g > 0 then out[#out + 1] = comma(g) .. COIN.g end
  if s > 0 then out[#out + 1] = s .. COIN.s end
  if c > 0 or #out == 0 then out[#out + 1] = c .. COIN.c end
  return table.concat(out, " ")
end

local function shortNum(n)
  n = tonumber(n) or 0
  if n >= 10000 then return string.format("%.1fk", n / 1000) end
  return comma(n)
end

-- 모험 안내서에서 지금 던전 보스 목록 (이름 · 던전 보스 ID · 초상화) · 인스턴스마다 한 번만 읽음
local ejCache, ejTry = {}, {}

-- 2.10.0: 지도로 못 찾으면 모험 안내서 모든 확장의 던전을 이름으로 찾음 (포에버는 지도 → 안내서 연결이 없을 수 있음)
local function ejByName(name)
  if not name or type(EJ_GetNumTiers) ~= "function" or type(EJ_SelectTier) ~= "function"
     or type(EJ_GetInstanceByIndex) ~= "function" then return nil end
  local found
  pcall(function()
    local prev = type(EJ_GetCurrentTier) == "function" and EJ_GetCurrentTier() or nil
    for tier = 1, EJ_GetNumTiers() or 0 do
      EJ_SelectTier(tier)
      for i = 1, 60 do
        local id, nm = EJ_GetInstanceByIndex(i, false)
        if not id then break end
        if nm == name then found = id; break end
      end
      if found then break end
    end
    if prev then EJ_SelectTier(prev) end
  end)
  return found
end

-- 지난 판들에서 배운 보스 순서 (안내서를 못 읽을 때) · 가장 많이 잡은 판의 순서 + 다른 판에만 있는 보스
function DR:LearnedBosses(instanceID, name)
  local best, extra, seen = nil, {}, {}
  for _, r in ipairs(self:GetDB().runs or {}) do
    if (instanceID and r.instanceID == instanceID) or (name and r.name == name) then
      if not best or #(r.bosses or {}) > #best then best = r.bosses end
    end
  end
  if not best then return nil end
  local list = {}
  for _, b in ipairs(best) do list[#list + 1] = { name = b.name, id = b.id, npcs = b.npcs }; seen[b.id or b.name] = true end
  for _, r in ipairs(self:GetDB().runs or {}) do
    if (instanceID and r.instanceID == instanceID) or (name and r.name == name) then
      for _, b in ipairs(r.bosses or {}) do
        if not seen[b.id or b.name] then seen[b.id or b.name] = true; extra[#extra + 1] = { name = b.name, id = b.id, npcs = b.npcs } end
      end
    end
  end
  for _, b in ipairs(extra) do list[#list + 1] = b end
  return #list > 0 and list or nil
end

-- ── 보스 표 (DungeonBossData.lua) ──
-- 비밀 값(전투 중 가려진 값)은 쓰지 않음
local function plain(v)
  if v == nil then return nil end
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local function npcFromGUID(guid)
  guid = plain(guid)
  if type(guid) ~= "string" then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end

local function unitNpc(unit)
  if not UnitExists or not UnitExists(unit) then return nil end
  local ok, guid = pcall(UnitGUID, unit)
  return ok and npcFromGUID(guid) or nil
end
DR.NpcFromGUID = npcFromGUID

-- NPC 한글 이름: 게임의 NPC 정보(툴팁)에서 읽음 · 못 읽으면 잠시 뒤 다시 (최대 20번)
local nameTry = {}
local scanTip
local function tooltipName(npc)
  local link = "unit:Creature-0-0-0-0-" .. npc .. "-0000000000"
  if C_TooltipInfo and type(C_TooltipInfo.GetHyperlink) == "function" then
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    local line = ok and type(data) == "table" and data.lines and data.lines[1]
    local t = line and plain(line.leftText)
    if type(t) == "string" and t ~= "" then return t end
  end
  if scanTip == nil then
    local ok, tip = pcall(CreateFrame, "GameTooltip", "NiniToolsDRScanTip", nil, "GameTooltipTemplate")
    scanTip = ok and tip or false
  end
  if scanTip then
    local t
    pcall(function()
      scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
      scanTip:ClearLines()
      scanTip:SetHyperlink(link)
      local fs = _G.NiniToolsDRScanTipTextLeft1
      t = fs and plain(fs:GetText())
      scanTip:Hide()
    end)
    if type(t) == "string" and t ~= "" then return t end
  end
end

-- 포에버는 한글 UI: 서버·EJ가 영어를 돌려줘도 저장된 영문 이름이 한글표를 덮지 않도록 한다.
-- 한글/비ASCII 게임 이름(포에버 맞춤 보스)은 유지하고, 영문 학습값은 한글표가 있으면 후순위.
local function hasLocalizedCharacters(v)
  return type(v) == "string" and v:find("[\128-\255]") ~= nil
end

function DR:BossName(npc, en)
  local db = self:GetDB()
  local learned = db.bossNames[npc]
  local seen = db.npcNames[npc]
  local ko = NT.DungeonBossNamesKO and NT.DungeonBossNamesKO[npc]
  if hasLocalizedCharacters(learned) then return learned end
  if hasLocalizedCharacters(seen) then return seen end
  -- Camelot 전용 한글 모듈이므로 GetLocale()이 enUS여도 한글표를 우선 사용.
  if ko then return ko end
  if learned then return learned end
  if seen then return seen end
  local tr = nameTry[npc]
  if not tr or (tr.n < 20 and now() - tr.t >= 3) then
    tr = tr or { n = 0 }
    tr.n, tr.t = tr.n + 1, now()
    nameTry[npc] = tr
    local nm = tooltipName(npc)
    if nm and nm ~= en then db.npcNames[npc] = nm; return nm end
    if nm and GetLocale and GetLocale() == "enUS" then db.npcNames[npc] = nm; return nm end
  end
  return en
end

local function wingWords(w) return w[3] or {} end

-- 날개(묘지 · 도서관 · …) 고르기: 던전 이름 낱말 → 이번 판에 본/잡은 보스 → 이 지도에서 배운 날개
function DR:PickWing(run, def)
  if not def.wings then return nil end
  if run.wing then
    for _, w in ipairs(def.wings) do if w[1] == run.wing then return w end end
  end
  local nm = (run.name or ""):lower()
  for _, w in ipairs(def.wings) do
    if nm:find(w[2]:lower(), 1, true) then run.wing = w[1]; return w end
    for _, word in ipairs(wingWords(w)) do
      if nm:find(word, 1, true) then run.wing = w[1]; return w end
    end
  end
  local db = self:GetDB()
  local ui = C_Map and C_Map.GetBestMapForUnit and select(2, pcall(C_Map.GetBestMapForUnit, "player"))
  ui = type(ui) == "number" and ui or nil
  if ui and db.wingByMap[run.instanceID .. ":" .. ui] then
    local key = db.wingByMap[run.instanceID .. ":" .. ui]
    for _, w in ipairs(def.wings) do if w[1] == key then run.wing = key; return w end end
  end
  return nil
end

-- 2.14.0: 날개가 바뀜 (붉은십자군 수도원처럼 날개마다 전투 번호가 같아 15분 안에 다른 날개로 들어가면 같은 판으로 이어지던 것)
-- 마지막 입장 시각에서 판을 나눔: 그 전 = 지난 날개 판 (끝난 기록) · 그 뒤 처치 · 골드 · 경험치 · 죽음 = 새 날개 판
function DR:SplitWing(run, wingKey)
  local db = self:GetDB()
  if db.current ~= run then return run end
  local at = run.entryAt or now()
  local offset = math.max(0, at - (run.start or at))
  local nr = {
    name = run.name, instanceID = run.instanceID, diff = run.diff, lfg = run.lfg, level = run.level,
    start = at, date = date("%m/%d %H:%M"), wing = wingKey, outside = 0,
    gold = math.max(0, (run.gold or 0) - (run.entryGold or run.gold or 0)),
    spent = math.max(0, (run.spent or 0) - (run.entrySpent or run.spent or 0)),
    xp = math.max(0, (run.xp or 0) - (run.entryXP or run.xp or 0)),
    deaths = math.max(0, (run.deaths or 0) - (run.entryDeaths or run.deaths or 0)),
    bosses = {},
  }
  local keep = {}
  for _, k in ipairs(run.bosses or {}) do
    if (k.t or 0) >= offset then k.t = (k.t or 0) - offset; nr.bosses[#nr.bosses + 1] = k else keep[#keep + 1] = k end
  end
  run.bosses = keep
  local keepRolls = {}
  for _, r in ipairs(run.rolls or {}) do
    if (r.t or 0) >= offset then r.t = (r.t or 0) - offset; nr.rolls = nr.rolls or {}; nr.rolls[#nr.rolls + 1] = r else keepRolls[#keepRolls + 1] = r end
  end
  run.rolls = (#keepRolls > 0) and keepRolls or nil
  if NT.LootValue then run.loot, nr.loot = NT.LootValue.SplitSince(run.loot, run.entryLoot) end   -- 2.19.0: 주운 아이템도 나눔
  run.gold, run.spent, run.xp, run.deaths = run.entryGold or run.gold, run.entrySpent or run.spent, run.entryXP or run.xp, run.entryDeaths or run.deaths
  run.ended, run.left, run.reason = at, nil, "wing"
  run.entryAt, run.entryGold, run.entrySpent, run.entryXP, run.entryDeaths = nil, nil, nil, nil, nil
  run.entryLoot = nil
  if (run.ended - (run.start or run.ended)) >= MIN_KEEP_SEC or #run.bosses > 0 then
    table.insert(db.runs, run)
    while #db.runs > KEEP do table.remove(db.runs, 1) end
  end
  markEntry(nr); nr.entryAt = at
  db.current = nr
  return nr
end

-- 이번 판에서 이 NPC 를 봤으면 날개를 정함 (+ 지금 지도 번호에 날개를 배워 둠)
-- 2.14.0: 이미 정한 날개와 다른 날개 보스를 보면 판을 나눔 (SplitWing)
function DR:BindWing(run, npc)
  local def = NT.DungeonBossData and run and NT.DungeonBossData[run.instanceID]
  if not def or not def.wings then return end
  if run.wing then
    for _, w in ipairs(def.wings) do
      for _, id in ipairs(w[4]) do
        if id == npc and w[1] ~= run.wing then
          self:SplitWing(run, w[1])
          if self.PaintHistory then self:PaintHistory() end
          return
        end
      end
    end
    return
  end
  for _, w in ipairs(def.wings) do
    for _, id in ipairs(w[4]) do
      if id == npc then
        run.wing = w[1]
        local ui = C_Map and C_Map.GetBestMapForUnit and select(2, pcall(C_Map.GetBestMapForUnit, "player"))
        if type(ui) == "number" then self:GetDB().wingByMap[run.instanceID .. ":" .. ui] = w[1] end
        return
      end
    end
  end
end

function DR:DataList(run)
  local def = NT.DungeonBossData and NT.DungeonBossData[run.instanceID]
  if not def then return nil end
  local wing = self:PickWing(run, def)
  local allow
  if wing then allow = {}; for _, id in ipairs(wing[4]) do allow[id] = true end end
  local list = {}
  for _, e in ipairs(def.bosses) do
    if not allow or allow[e[1]] then
      local npcs = { e[1] }
      for i = 5, #e do npcs[#npcs + 1] = e[i] end
      list[#list + 1] = { npc = e[1], npcs = npcs, en = e[2], display = e[3] ~= 0 and e[3] or nil,
        id = e[4] ~= 0 and e[4] or nil, name = self:BossName(e[1], e[2]) }
    end
  end
  return #list > 0 and list or nil, def.wings and not wing
end

-- 파티 찾기의 던전 보스 목록 (있는 게임에서만 · 한글 이름 그대로)
function DR:LFGList(run)
  local lfg = run.lfg
  if not lfg or lfg == 0 or type(GetLFGDungeonNumEncounters) ~= "function" or type(GetLFGDungeonEncounterInfo) ~= "function" then return nil end
  local ok, n = pcall(GetLFGDungeonNumEncounters, lfg)
  if not ok or type(n) ~= "number" or n <= 0 then return nil end
  local list = {}
  for i = 1, math.min(n, 30) do
    local ok2, name, icon = pcall(GetLFGDungeonEncounterInfo, lfg, i)
    if ok2 and type(name) == "string" and name ~= "" then list[#list + 1] = { name = name, icon = icon } end
  end
  return #list > 0 and list or nil
end

-- 표의 줄(b)과 잡은 기록(k)이 같은 보스인가: NPC · 전투 ID(배운 것) · 이름
function DR:Matches(b, k)
  if not b or not k then return false end
  if b.npcs and k.npcs then
    for _, x in ipairs(b.npcs) do for _, y in ipairs(k.npcs) do if x == y then return true end end end
  end
  if k.id and b.id and k.id == b.id then return true end
  if k.id and b.npcs then
    local learned = self:GetDB().encNpc[k.id]
    if learned then for _, x in ipairs(b.npcs) do if x == learned then return true end end end
  end
  if k.name and (k.name == b.name or k.name == b.en) then return true end
  return false
end

-- 표에 없는데 지난 판에 잡은 보스 (포에버에서 새로 생긴 보스 등) 를 뒤에 붙임
-- 2.14.0: 보스 표의 다른 날개 보스인지 (날개 있는 던전에서 다른 날개 보스를 「표에 없는 보스」 로 붙이지 않게)
function DR:InDataTable(instanceID, k)
  local def = NT.DungeonBossData and NT.DungeonBossData[instanceID]
  if not def or not k then return false end
  local db = self:GetDB()
  local learnedNpc = k.id and db.encNpc and db.encNpc[k.id] or nil
  for _, e in ipairs(def.bosses) do
    if (k.id and e[4] ~= 0 and k.id == e[4]) or (learnedNpc and learnedNpc == e[1]) or (k.name and k.name == e[2]) then return true end
    if k.npcs then
      for _, x in ipairs(k.npcs) do
        if x == e[1] then return true end
        for i = 5, #e do if x == e[i] then return true end end
      end
    end
  end
  return false
end

function DR:AddLearnedExtras(run, list)
  local learned = self:LearnedBosses(run.instanceID, run.name)
  if not learned then return list end
  local def = NT.DungeonBossData and NT.DungeonBossData[run.instanceID]
  local prev   -- 배운 순서에서 바로 앞 보스가 표의 몇 번째 줄인지
  for _, k in ipairs(learned) do
    local at
    for i, b in ipairs(list) do if self:Matches(b, k) then at = i; break end end
    if at then
      prev = at
    elseif def and def.wings and self:InDataTable(run.instanceID, k) then
      -- 다른 날개 보스: 이 날개 목록에는 안 붙임
    else
      local pos = prev and prev + 1 or 1
      table.insert(list, pos, { name = k.name, id = k.id, npcs = k.npcs })
      prev = pos
    end
  end
  return list
end

-- EJ/파티 찾기가 영문 보스명을 주더라도, 동일 NPC/전투 ID/영문명에 한해 한글표를 적용.
-- 낯선 포에버 전용 보스는 억지로 다른 NPC와 연결하지 않고 게임 이름을 남긴다.
function DR:LocalizeBossList(run, list)
  if not list or not NT.DungeonBossData then return list end
  local fromData = self:DataList(run)
  if not fromData then return list end
  local byEncounter, byEnglish = {}, {}
  for _, b in ipairs(fromData) do
    if b.id then byEncounter[b.id] = b end
    if type(b.en) == "string" then byEnglish[b.en:lower()] = b end
  end
  for _, b in ipairs(list) do
    local originalName = type(b.name) == "string" and b.name or ""
    local known = byEnglish[originalName:lower()] or (b.id and byEncounter[b.id])
    if known then
      b.npc = known.npc
      b.npcs = b.npcs or known.npcs
      b.en = known.en
      b.display = b.display or known.display
      -- 게임에서 실제 한글 이름을 준 경우 그 이름을 최우선으로 보존.
      if hasLocalizedCharacters(originalName) then
        local db = self:GetDB()
        db.bossNames[known.npc] = originalName
      end
      b.name = self:BossName(known.npc, known.en)
    end
  end
  return list
end

-- 보스 목록 고르는 순서: 모험 안내서 → 파티 찾기 → 니니툴 보스 표 → 지난 판에서 배운 순서
function DR:BossList(run)
  run = run or self:Current()
  if not run or not run.instanceID then return nil end
  local key = run.instanceID
  if ejCache[key] then return self:LocalizeBossList(run, ejCache[key]), "ej" end
  if ejCache[key] == nil and type(EJ_GetEncounterInfoByIndex) == "function" and (ejTry[key] or 0) + 10 < now() then
    ejTry[key] = now()
    local ej
    if type(EJ_GetInstanceForMap) == "function" and C_Map and C_Map.GetBestMapForUnit then
      local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
      if ok and map then local ok2, id = pcall(EJ_GetInstanceForMap, map); if ok2 then ej = id end end
    end
    if (not ej or ej == 0) and type(EJ_GetCurrentInstance) == "function" then
      local ok, id = pcall(EJ_GetCurrentInstance); if ok then ej = id end
    end
    if not ej or ej == 0 then ej = ejByName(run.name) end
    if ej and ej ~= 0 then
      local list = self:ReadEJ(ej)
      if list then ejCache[key] = list; return self:LocalizeBossList(run, list), "ej" end
    end
  end
  local lfg = self:LFGList(run)
  if lfg then return self:LocalizeBossList(run, lfg), "lfg" end
  local data, wingUnknown = self:DataList(run)
  if data then return self:AddLearnedExtras(run, data), wingUnknown and "wing?" or "data" end
  local learned = self:LearnedBosses(run.instanceID, run.name)
  if learned then return learned, "learned" end
  return nil
end

function DR:ReadEJ(ej)
  if type(EJ_SelectInstance) == "function" then pcall(EJ_SelectInstance, ej) end
  local list = {}
  for i = 1, 30 do
    local ok, name, _, ejEnc, _, _, _, dungeonEncounterID = pcall(EJ_GetEncounterInfoByIndex, i, ej)
    if not ok or not name then break end
    local display, icon
    if type(EJ_GetCreatureInfo) == "function" and ejEnc then
      local ok2, _, _, _, disp, ic = pcall(EJ_GetCreatureInfo, 1, ejEnc)
      if ok2 then display, icon = disp, ic end
    end
    list[#list + 1] = { name = name, id = dungeonEncounterID, display = display, icon = icon }
  end
  return #list > 0 and list or nil
end

-- 지난 한 시간에 들어간 인스턴스 수 · 다음 칸이 비는 데까지 남은 초
function DR:HourUsage()
  local db = self:GetDB()
  local t, starts = now(), {}
  for _, r in ipairs(db.runs or {}) do if r.start and t - r.start < 3600 then starts[#starts + 1] = r.start end end
  local cur = db.current
  if cur and cur.start and t - cur.start < 3600 then starts[#starts + 1] = cur.start end
  table.sort(starts)
  local nextFree = starts[1] and (starts[1] + 3600 - t) or nil
  return #starts, nextFree
end

-- 2.13.0: 화면 렌더링은 DungeonRunPanel.lua, 기록 목록은 DungeonRunHistory.lua 로 분리.

-- 보스를 대상 · 마우스오버 · 이름표로 봤을 때: 한글 이름 배우기 · 날개 정하기 · (쓰러져 있으면) 잡은 것으로
function DR:SeeUnit(unit)
  local run = self:Current()
  if not run or run.left then return end
  local npc = unitNpc(unit)
  if not npc then return end
  local def = NT.DungeonBossData and NT.DungeonBossData[run.instanceID]
  local inData = false
  if def then for _, e in ipairs(def.bosses) do
    if e[1] == npc then inData = true; break end
    for i = 5, #e do if e[i] == npc then inData = true end end
  end end
  if inData then
    local nm = plain(UnitName(unit))
    if type(nm) == "string" and nm ~= "" and nm ~= UNKNOWNOBJECT then self:GetDB().npcNames[npc] = nm end
    self:BindWing(run, npc)
    run = self:Current() or run   -- 2.14.0: 날개가 바뀌어 판이 나뉘었으면 새 판
    local dead = plain(UnitIsDead and UnitIsDead(unit))
    if dead == true then
      local list = self:BossList(run)
      for _, b in ipairs(list or {}) do
        if b.npc == npc then
          local done = false
          for _, k in ipairs(run.bosses) do if self:Matches(b, k) then done = true; break end end
          if not done then
            run.bosses[#run.bosses + 1] = { name = b.name, npcs = { npc }, t = self:Elapsed(run), seen = true }
          end
          break
        end
      end
    end
  end
end

-- 패널·위치·기록 삭제 API 는 UI 전용 모듈에서 설치한다.

-- ── 이벤트 ──
DR.encNpcs = {}   -- 전투 ID → 그 전투의 보스 NPC (boss1~5 에서 읽음)
function DR:BossUnitNpcs()
  local t = {}
  for i = 1, 5 do
    local n = unitNpc("boss" .. i)
    if n then t[#t + 1] = n end
  end
  return t
end

-- 전투가 시작될 때: 표의 줄과 (전투 ID · boss1~5 NPC 로) 맞으면 그 전투 이름(한글)을 줄 이름으로 배움
function DR:LearnEncounter(encounterID, name, npcs)
  local run = self:Current()
  if not run or run.left then return end
  local probe = { id = encounterID, name = name, npcs = npcs and #npcs > 0 and npcs or nil }
  for _, b in ipairs(self:BossList(run) or {}) do
    if b.npc and self:Matches(b, probe) then
      local db = self:GetDB()
      if encounterID then db.encNpc[encounterID] = b.npc end
      if type(name) == "string" and name ~= "" then db.bossNames[b.npc] = name end
      self:BindWing(run, b.npc)
      return b
    end
  end
end

-- /nt 던전 : 지금 던전의 보스 목록을 어디서 읽었는지 · 날개 · 이름 (문제 알릴 때 보기)
function DR:Slash()
  local run = self:Current()
  if not run then NT:Print("던전 기록: 지금 기록 중인 판이 없어요. 파티 던전에 들어가서 다시 해 보세요."); return end
  local list, src = self:BossList(run)
  local label = ({ ej = "모험 안내서", lfg = "파티 찾기", data = "니니툴 보스 표", ["wing?"] = "니니툴 보스 표 (날개 모름)", learned = "지난 판에서 배운 순서" })[src or ""] or "없음"
  NT:Print(string.format("던전 기록: %s · 지도 %s · 파티찾기 %s · 날개 %s · 목록 %s (%d)", tostring(run.name), tostring(run.instanceID),
    tostring((run.lfg and run.lfg ~= 0) and run.lfg or "-"), tostring(run.wing or "-"), label, list and #list or 0))
  for i, b in ipairs(list or {}) do
    NT:Print(string.format("  %d. %s%s%s%s", i, tostring(b.name), b.en and b.en ~= b.name and (" (" .. b.en .. ")") or "",
      b.npc and (" #" .. b.npc) or "", b.id and (" 전투 " .. b.id) or ""))
  end
  for _, k in ipairs(run.bosses or {}) do
    local hit = false
    for _, b in ipairs(list or {}) do if self:Matches(b, k) then hit = true; break end end
    if not hit then NT:Print(string.format("  잡음 · 표와 안 맞음: %s 전투 %s%s", tostring(k.name), tostring(k.id), k.npcs and (" #" .. k.npcs[1]) or "")) end
  end
  -- 확인용: 대상 GUID 가 가려졌는지 · NPC 정보(툴팁)로 이름을 읽을 수 있는지
  local tg = "대상 없음"
  if UnitExists and UnitExists("target") then
    local ok, guid = pcall(UnitGUID, "target")
    if not ok then tg = "GUID 오류"
    elseif guid == nil then tg = "GUID 없음"
    elseif issecretvalue and issecretvalue(guid) then tg = "GUID 가려짐(비밀값)"
    else tg = "NPC " .. tostring(npcFromGUID(guid)) .. " · " .. tostring(plain(UnitName("target"))) end
  end
  local first = list and list[1] and list[1].npc
  local tip = first and tooltipName(first)
  NT:Print(string.format("  확인: 대상 %s · NPC 정보 이름(#%s) %s · 게임 언어 %s", tg, tostring(first or "-"), tostring(tip or "못 읽음"),
    tostring(GetLocale and GetLocale() or "?")))
end
local resetPattern
local function isResetMessage(msg)
  if type(msg) ~= "string" then return false end
  if resetPattern == nil then
    local fmt = _G.INSTANCE_RESET_SUCCESS
    if type(fmt) == "string" then fmt = fmt:gsub("|1[^;]*;[^;]*;", "") end   -- 한글 조사 표시(|1이;가;) 빼기
    resetPattern = type(fmt) == "string" and ("^" .. fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", ".+") .. "$") or false
  end
  return resetPattern and msg:match(resetPattern) ~= nil or false
end

local proxy = NT.EventDispatcher and NT.EventDispatcher.CreateProxy and NT.EventDispatcher:CreateProxy("ForeverDungeonRun")
  or CreateFrame("Frame")
for _, ev in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_MONEY",
  "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_DEAD", "ENCOUNTER_END", "CHAT_MSG_SYSTEM",
  "ENCOUNTER_START", "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_UPDATE_ENCOUNTER" }) do
  pcall(proxy.RegisterEvent, proxy, ev)
end
-- 2.16.2: 대상 · 마우스오버 · 이름표 이벤트는 자주 와서 던전 안에 있을 때만 받음 (필드에선 등록 자체를 안 함)
local HOT_EVENTS = { "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED" }
local hotOn = nil
function DR:SyncHotEvents()
  local want = (self:IsEnabled() and self:Inside()) and true or false
  if want == hotOn then return end
  hotOn = want
  for _, ev in ipairs(HOT_EVENTS) do
    if want then pcall(proxy.RegisterEvent, proxy, ev) else pcall(proxy.UnregisterEvent, proxy, ev) end
  end
end
function DR:HotEventsOn() return hotOn == true end
proxy:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    snapshotPlayer()
    return
  end
  if not DR:IsEnabled() then DR:SyncHotEvents(); return end
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    if event == "PLAYER_ENTERING_WORLD" then snapshotPlayer() end
    DR:CheckZone(event == "PLAYER_ENTERING_WORLD")
    DR:SyncHotEvents()
  elseif event == "PLAYER_MONEY" then
    DR:OnMoney()
  elseif event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" then
    DR:OnXP()
  elseif event == "PLAYER_DEAD" then
    local run = DR:Current()
    if run and not run.left then run.deaths = (run.deaths or 0) + 1 end
  elseif event == "ENCOUNTER_START" then
    if DR:Inside() then
      local encounterID, encounterName = ...
      encounterID, encounterName = plain(encounterID), plain(encounterName)
      local npcs = DR:BossUnitNpcs()
      if encounterID and #npcs > 0 then DR.encNpcs[encounterID] = npcs end
      DR:LearnEncounter(encounterID, encounterName, npcs)
      for i = 1, 5 do DR:SeeUnit("boss" .. i) end
      DR:SeeUnit("target")
    end
  elseif event == "PLAYER_TARGET_CHANGED" then
    if DR:Inside() then DR:SeeUnit("target") end
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    if DR:Inside() then DR:SeeUnit("mouseover") end
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    if DR:Inside() then local unit = ...; if type(unit) == "string" then DR:SeeUnit(unit) end end
  elseif event == "ENCOUNTER_END" then
    local encounterID, name, _, _, success = ...
    local npcs = (encounterID and DR.encNpcs[encounterID]) or DR:BossUnitNpcs()
    if encounterID then DR.encNpcs[encounterID] = nil end
    DR:OnBoss(encounterID, name, success, npcs)
    -- 2.15.0: 보스 뒤 주사위가 끝날 즈음 전리품 기록을 다시 훑음 (2.16.2: 잡았을 때만 · 전멸엔 주사위 없음)
    if C_Timer and C_Timer.After and (success == 1 or success == true) then
      for _, sec in ipairs({ 5, 30, 75 }) do C_Timer.After(sec, function() if DR:ScanLoot() then DR:RefreshPanel() end end) end
    end
  elseif event == "LOOT_HISTORY_UPDATE_DROP" then
    DR:OnLootDrop(...)
  elseif event == "LOOT_HISTORY_UPDATE_ENCOUNTER" then
    if DR:ScanLoot() then DR:RefreshPanel() end
  elseif event == "CHAT_MSG_SYSTEM" then
    local run = DR:Current()
    if run and run.left and isResetMessage((...)) then DR:Finish("reset") end
  end
end)
