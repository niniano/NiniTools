-- NiniTools 2.8.12: WoW 포에버용 던전 기록 (한 번 돈 던전 = 한 판).
-- 파티 던전에 들어가면 판을 시작하고 걸린 시간 · 얻은 골드 · 경험치 · 보스 잡은 시각(스플릿) · 죽은 횟수를 센다.
-- 밖에 나갔다가 15분 안에 같은 던전에 다시 들어오면(시체 찾기 · 수리) 같은 판으로 이어 간다.
-- 다른 던전에 들어가거나, 15분이 지나거나, 던전을 초기화하면 판을 끝내고 기록에 남긴다 (최근 30판).
-- 2.10.0: 패널 새 디자인 (보스 초상화 · 시간당 인스턴스 · 시간당 골드/경험치 · 밖에 있던 시간)
-- 2.10.1: 보스 줄 오류 고침 · 안내서를 이름으로도 찾음 · 못 찾으면 지난 판에서 배운 순서(보스 k/N*) · 초상화는 보스를 대상/마우스오버로 볼 때 그림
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
  db.current = nil
  run.ended = run.left or now()
  run.left = nil
  run.reason = reason
  local dur = run.ended - (run.start or run.ended)
  if dur >= MIN_KEEP_SEC or #(run.bosses or {}) > 0 then
    table.insert(db.runs, run)
    while #db.runs > KEEP do table.remove(db.runs, 1) end
  end
  self:RefreshPanel()
  if NT.UI and NT.UI.RefreshVisiblePage and NT.UI.frame and NT.UI.frame:IsShown() then NT.UI:RefreshVisiblePage() end
end

function DR:Begin(name, instanceID, difficultyName)
  local db = self:GetDB()
  if db.current then self:Finish("new") end
  db.current = {
    name = name, instanceID = instanceID, diff = difficultyName,
    start = now(), date = date("%m/%d %H:%M"),
    gold = 0, spent = 0, xp = 0, deaths = 0, bosses = {},
    level = UnitLevel and UnitLevel("player") or nil,
  }
  snapshotPlayer()
  self:RefreshPanel()
end

-- 지금 있는 곳을 보고 판을 시작 · 이어 가기 · 잠시 나감으로 바꾼다.
function DR:CheckZone()
  if not self:IsEnabled() or type(GetInstanceInfo) ~= "function" then return end
  local db = self:GetDB()
  local run = db.current
  if run and run.left and now() - run.left > REJOIN then self:Finish("timeout"); run = nil end
  local name, itype, _, difficultyName, _, _, _, instanceID = GetInstanceInfo()
  if itype == "party" then
    if run and run.instanceID == instanceID then
      if run.left then run.outside = (run.outside or 0) + math.max(0, now() - run.left); run.left = nil; snapshotPlayer() end
    else
      self:Begin(name, instanceID, difficultyName)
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

function DR:OnBoss(encounterID, name, success)
  local run = self:Current()
  if not run or run.left or success ~= 1 then return end
  for _, b in ipairs(run.bosses) do
    if (encounterID and b.id == encounterID) or b.name == name then return end
  end
  run.bosses[#run.bosses + 1] = { id = encounterID, name = name or "?", t = self:Elapsed(run) }
  self:RefreshPanel()
end

function DR:NewRun()
  self:Finish("manual")
  self:CheckZone()
  NT:Print(self:Inside() and "던전 기록: 새 판을 시작했어요." or "던전 기록: 지난 판을 끝냈어요. 던전에 들어가면 새로 시작해요.")
end

-- 한 줄 요약 (홈 · 설정 화면용)
function DR:Line(run)
  local xpRate = ""
  local dur = self:Elapsed(run)
  if (run.xp or 0) > 0 and dur > 60 then xpRate = string.format(" (%s/시간)", DR.XP(run.xp / dur * 3600)) end
  return string.format("%s · %s · %s · 골드 +%s · XP %s%s · 보스 %d%s",
    run.date or "?", run.name or "?", DR.Clock(dur), DR.Money(run.gold), DR.XP(run.xp), xpRate,
    #(run.bosses or {}), (run.deaths or 0) > 0 and (" · 죽음 " .. run.deaths) or "")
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
local ROW = 28
local HOUR_LIMIT = 5   -- 클래식 · 포에버: 한 시간에 인스턴스 5개
local COIN = {
  g = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:0:0|t",
  s = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:0:0|t",
  c = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t",
}
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"

local function col(key, fb)
  local C = NT.UI and NT.UI.C
  local c = C and C[key]
  if c then return c[1], c[2], c[3] end
  return fb[1], fb[2], fb[3]
end
local function accent() return col("accent", { 0, .81, 1 }) end

-- 골드 · 실버 · 코퍼 그림으로 (0 인 큰 단위는 뺌)
function DR.Coins(copper)
  copper = math.floor(math.abs(tonumber(copper) or 0))
  local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
  if g > 0 then return string.format("%s%s %d%s", comma(g), COIN.g, s, COIN.s) end
  if s > 0 then return string.format("%d%s %d%s", s, COIN.s, c, COIN.c) end
  return c .. COIN.c
end

local function shortNum(n)
  n = tonumber(n) or 0
  if n >= 10000 then return string.format("%.1fk", n / 1000) end
  return comma(n)
end

-- 모험 안내서에서 지금 던전 보스 목록 (이름 · 던전 보스 ID · 초상화) · 인스턴스마다 한 번만 읽음
local ejCache, ejTry = {}, {}

-- 2.10.1: 지도로 못 찾으면 모험 안내서 모든 확장의 던전을 이름으로 찾음 (포에버는 지도 → 안내서 연결이 없을 수 있음)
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
  for _, b in ipairs(best) do list[#list + 1] = { name = b.name, id = b.id }; seen[b.id or b.name] = true end
  for _, r in ipairs(self:GetDB().runs or {}) do
    if (instanceID and r.instanceID == instanceID) or (name and r.name == name) then
      for _, b in ipairs(r.bosses or {}) do
        if not seen[b.id or b.name] then seen[b.id or b.name] = true; extra[#extra + 1] = { name = b.name, id = b.id } end
      end
    end
  end
  for _, b in ipairs(extra) do list[#list + 1] = b end
  return #list > 0 and list or nil
end

function DR:BossList(run)
  run = run or self:Current()
  if not run or not run.instanceID then return nil end
  local key = run.instanceID
  if ejCache[key] then return ejCache[key], "ej" end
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
      if list then ejCache[key] = list; return list, "ej" end
    end
  end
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

local function newText(parent, size, r, g, b, num)
  -- 2.10.1: 템플릿으로 기본 글꼴을 먼저 깔아 둠 (글꼴이 안 잡힌 글자에 SetText 하면 오류 → 보스 줄이 멈췄음)
  local t = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  local path = num and NT.NumberFont and NT:NumberFont() or (NT.BodyFont and NT:BodyFont()) or STANDARD_TEXT_FONT
  local ok, set = pcall(t.SetFont, t, path, size, "")
  if not ok or set == false then pcall(t.SetFont, t, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "") end
  t:SetShadowOffset(1, -1); t:SetShadowColor(0, 0, 0, .9)
  t:SetTextColor(r, g, b, 1)
  t:SetJustifyH("LEFT")
  if t.SetWordWrap then t:SetWordWrap(false) end
  return t
end

local function line(parent, y)
  local l = parent:CreateTexture(nil, "ARTWORK")
  l:SetColorTexture(col("border", { .14, .18, .21 }))
  l:SetHeight(1); l:SetPoint("TOPLEFT", 10, y); l:SetPoint("TOPRIGHT", -10, y)
  return l
end

local function makeRow(parent, i)
  local r = CreateFrame("Frame", nil, parent)
  r:SetSize(W - 20, ROW)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, .04); r.bg:Hide()
  r.ring = r:CreateTexture(nil, "ARTWORK", nil, 1)
  r.ring:SetSize(26, 26); r.ring:SetPoint("LEFT", 2, 0)
  r.ring:SetTexture("Interface\\Buttons\\WHITE8x8")
  if r.ring.SetMask then pcall(r.ring.SetMask, r.ring, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  r.pic = r:CreateTexture(nil, "ARTWORK", nil, 2)
  r.pic:SetSize(22, 22); r.pic:SetPoint("CENTER", r.ring, "CENTER")
  if r.pic.SetMask then pcall(r.pic.SetMask, r.pic, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  r.check = r:CreateTexture(nil, "OVERLAY")
  r.check:SetSize(12, 12); r.check:SetPoint("BOTTOMRIGHT", r.ring, "BOTTOMRIGHT", 2, -2); r.check:SetTexture(CHECK)
  r.name = newText(r, 13, 1, 1, 1)
  r.name:SetPoint("LEFT", r.ring, "RIGHT", 8, 0); r.name:SetPoint("RIGHT", -56, 0)
  r.time = newText(r, 13, 1, 1, 1, true)
  r.time:SetPoint("RIGHT", -4, 0); r.time:SetJustifyH("RIGHT")
  return r
end

local function buildPanel()
  if panel then return panel end
  panel = CreateFrame("Frame", "NiniToolsDungeonRunPanel", UIParent, "BackdropTemplate")
  panel:SetSize(W, 200)
  panel:SetFrameStrata("MEDIUM")
  panel:SetClampedToScreen(true)
  panel:SetMovable(true)
  panel:EnableMouse(false)
  panel:RegisterForDrag("LeftButton")
  if panel.SetBackdrop then
    panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    local r, g, b = col("bg", { .04, .05, .07 })
    panel:SetBackdropColor(r, g, b, .92)
    panel:SetBackdropBorderColor(col("border", { .14, .18, .21 }))
  end
  local mr, mg, mb = col("muted", { .49, .58, .66 })
  -- 머리
  panel.head = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
  panel.head:SetPoint("TOPLEFT", 1, -1); panel.head:SetPoint("TOPRIGHT", -1, -1); panel.head:SetHeight(28)
  panel.head:SetColorTexture(col("panel", { .07, .1, .13 }))
  panel.title = newText(panel, 14, accent())
  panel.title:SetPoint("TOPLEFT", 10, -8); panel.title:SetPoint("RIGHT", -70, 0)
  panel.count = newText(panel, 12, mr, mg, mb, true)
  panel.count:SetPoint("TOPRIGHT", -10, -9); panel.count:SetJustifyH("RIGHT")
  -- 시간당 인스턴스 5칸
  panel.pips = {}
  for i = 1, HOUR_LIMIT do
    local t = panel:CreateTexture(nil, "ARTWORK")
    t:SetSize(10, 6); t:SetPoint("TOPLEFT", 10 + (i - 1) * 12, -38)
    t:SetColorTexture(1, 1, 1, .12)
    panel.pips[i] = t
  end
  panel.hour = newText(panel, 11, mr, mg, mb)
  panel.hour:SetPoint("LEFT", panel.pips[HOUR_LIMIT], "RIGHT", 8, 0); panel.hour:SetPoint("RIGHT", panel, "RIGHT", -10, 0)
  -- 시간 · 골드 · 경험치
  local cw = (W - 20) / 3
  panel.cols = {}
  for i, label in ipairs({ "시간", "골드", "경험치" }) do
    local x = 10 + (i - 1) * cw
    local c = {}
    c.label = newText(panel, 11, mr, mg, mb); c.label:SetPoint("TOPLEFT", x, -52); c.label:SetText(label)
    c.value = newText(panel, i == 1 and 20 or 15, 1, 1, 1, true); c.value:SetPoint("TOPLEFT", x, -66); c.value:SetWidth(cw - 4)
    c.sub = newText(panel, 11, mr, mg, mb, true); c.sub:SetPoint("TOPLEFT", x, -88); c.sub:SetWidth(cw - 4)
    panel.cols[i] = c
  end
  panel.sep1 = line(panel, -106)
  panel.rows = {}
  panel.sep2 = line(panel, -200)
  panel.foot = newText(panel, 11, mr, mg, mb)
  panel.foot:SetPoint("BOTTOMLEFT", 10, 8); panel.foot:SetPoint("RIGHT", -10, 0)

  panel:SetScript("OnDragStart", function(self) if unlocked then self:StartMoving() end end)
  panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local cx, cy = self:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not cx or not ux then return end
    local db = DR:GetDB()
    db.x, db.y = math.floor(cx - ux + .5), math.floor(cy - uy + .5)
    self:ClearAllPoints(); self:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)
  end)
  panel.acc = 0
  panel:SetScript("OnUpdate", function(self, elapsed)
    self.acc = self.acc + (elapsed or 0)
    if self.acc < .5 then return end
    self.acc = 0
    DR:PaintPanel()
  end)
  local db = DR:GetDB()
  panel:SetPoint("CENTER", UIParent, "CENTER", db.x or DEFAULTS.x, db.y or DEFAULTS.y)
  panel:Hide()
  return panel
end

local SAMPLE = { name = "죽음의 폐광", start = 0, gold = 553425, xp = 3637, deaths = 0, outside = 0,
  bosses = { { name = "루즈니크", t = 366 }, { name = "길녹", t = 555 } } }
local SAMPLE_LIST = { { name = "루즈니크" }, { name = "길녹" }, { name = "녹슨톱니 대장" }, { name = "미스터 스마이트" }, { name = "에드윈 밴클리프" } }

local livePortrait = {}   -- 보스 이름 → 유닛 (대상 · boss1 에서 본 적 있음)
local function setPortrait(r, b)
  if b and b.name and livePortrait[b.name] and r.portraitFor == b.name then return end
  r.portraitFor = nil
  r.pic:SetTexCoord(0, 1, 0, 1)
  if b and b.display and type(SetPortraitTextureFromCreatureDisplayID) == "function"
     and pcall(SetPortraitTextureFromCreatureDisplayID, r.pic, b.display) then return end
  if b and b.icon then r.pic:SetTexture(b.icon); r.pic:SetTexCoord(.15, .85, .1, .8); return end
  r.pic:SetTexture(SKULL)
end

-- 2.10.1: 안내서 그림이 없으면 보스를 대상으로 잡거나 전투 시작(boss1) 때 그 얼굴을 줄에 그림
function DR:CapturePortrait(unit)
  if not panel or not panel.rows or not UnitExists or not UnitExists(unit) or UnitIsPlayer(unit) then return end
  local nm = UnitName(unit)
  if not nm or type(SetPortraitTexture) ~= "function" then return end
  for _, r in ipairs(panel.rows) do
    if r:IsShown() and r.bossName == nm then
      if pcall(SetPortraitTexture, r.pic, unit) then
        r.pic:SetTexCoord(.08, .92, .08, .92)
        r.portraitFor = nm; livePortrait[nm] = true
      end
    end
  end
end

function DR:PaintPanel()
  if not panel then return end
  local run = self:Current()
  local sample = false
  if not (run and not run.left) then
    if not unlocked then return end
    run, sample = SAMPLE, true
  end
  local dur = sample and 867 or self:Elapsed(run)
  local mr, mg, mb = col("muted", { .49, .58, .66 })
  local ar, ag, ab = accent()
  local gr, gg, gb = col("good", { .35, .9, .55 })

  -- 보스 목록: 모험 안내서 목록 + 잡은 기록
  local list, src = SAMPLE_LIST, "ej"
  if not sample then list, src = self:BossList(run) end
  local killed = {}
  for _, b in ipairs(run.bosses or {}) do
    if b.id then killed["id" .. b.id] = b end
    if b.name then killed["n" .. b.name] = b end
  end
  local rows = {}
  if list then
    local nextSet = false
    for _, b in ipairs(list) do
      local k = (b.id and killed["id" .. b.id]) or killed["n" .. (b.name or "")]
      local row = { b = b, kill = k }
      if not k and not nextSet then row.next = true; nextSet = true end
      rows[#rows + 1] = row
    end
    -- 목록에 없는데 잡은 보스 (안내서에 없는 이벤트 보스 등)
    for _, k in ipairs(run.bosses or {}) do
      local found = false
      for _, row in ipairs(rows) do if row.kill == k then found = true; break end end
      if not found then table.insert(rows, 1, { b = { name = k.name }, kill = k }) end
    end
  else
    for _, k in ipairs(run.bosses or {}) do rows[#rows + 1] = { b = { name = k.name }, kill = k } end
  end
  local nk = 0
  for _, row in ipairs(rows) do if row.kill then nk = nk + 1 end end

  panel.title:SetText(run.name or "던전")
  panel.count:SetText(list and string.format("보스 %d/%d%s", nk, #rows, src == "learned" and "*" or "") or (nk > 0 and ("보스 " .. nk) or ""))

  local used, nextFree = sample and 1 or nil, sample and 2760 or nil
  if not sample then used, nextFree = self:HourUsage() end
  for i, t in ipairs(panel.pips) do
    if i <= used then t:SetColorTexture(used >= HOUR_LIMIT and 1 or ar, used >= HOUR_LIMIT and .35 or ag, used >= HOUR_LIMIT and .35 or ab, .95)
    else t:SetColorTexture(1, 1, 1, .12) end
  end
  local hourTxt = string.format("이번 시간 인스턴스 %d/%d", used, HOUR_LIMIT)
  if nextFree and nextFree > 0 then hourTxt = hourTxt .. string.format(" · 다음 칸 %d분 뒤", math.ceil(nextFree / 60)) end
  panel.hour:SetText(hourTxt)

  local c = panel.cols
  c[1].value:SetText(DR.Clock(dur)); c[1].sub:SetText(run.diff and run.diff ~= "" and run.diff or "")
  c[2].value:SetText(DR.Coins(run.gold))
  c[3].value:SetText(shortNum(run.xp))
  if dur > 60 then
    c[2].sub:SetText(DR.Coins((run.gold or 0) / dur * 3600) .. " / 시간")
    c[3].sub:SetText((run.xp or 0) > 0 and (shortNum((run.xp or 0) / dur * 3600) .. " / 시간") or "")
  else
    c[2].sub:SetText(""); c[3].sub:SetText("")
  end

  local y = -114
  panel:SetHeight(114 + math.max(1, #rows) * (ROW + 2) + 36)
  for i, row in ipairs(rows) do
    local ok, err = pcall(function()
    local r = panel.rows[i]
    if not r then r = makeRow(panel, i); panel.rows[i] = r end
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 10, y)
    r.bossName = row.b.name
    setPortrait(r, row.b)
    r.name:SetText(row.b.name or "?")
    if row.kill then
      r.ring:SetVertexColor(gr, gg, gb, .9); r.check:Show(); r.bg:Hide()
      r.name:SetTextColor(.88, .91, .94); r.pic:SetDesaturated(false)
      r.time:SetText(DR.Clock(row.kill.t)); r.time:SetTextColor(1, 1, 1)
    elseif row.next then
      r.ring:SetVertexColor(ar, ag, ab, 1); r.check:Hide(); r.bg:Show()
      r.name:SetTextColor(1, 1, 1); r.pic:SetDesaturated(false)
      r.time:SetText("다음"); r.time:SetTextColor(ar, ag, ab)
    else
      r.ring:SetVertexColor(.25, .29, .33, 1); r.check:Hide(); r.bg:Hide()
      r.name:SetTextColor(mr, mg, mb); r.pic:SetDesaturated(true)
      r.time:SetText("")
    end
    r:Show()
    end)
    if not ok and not DR.paintErr then
      DR.paintErr = tostring(err)
      if NT.Print then NT:Print("던전 기록 창: 보스 줄 그리기 오류 — " .. DR.paintErr) end
    end
    y = y - ROW - 2
  end
  for i = #rows + 1, #panel.rows do panel.rows[i]:Hide() end
  if #rows == 0 then
    panel.empty = panel.empty or newText(panel, 12, mr, mg, mb)
    panel.empty:SetPoint("TOPLEFT", 12, -116); panel.empty:SetText("보스 아직 없음"); panel.empty:Show()
    y = y - 22
  elseif panel.empty then panel.empty:Hide() end

  panel.sep2:ClearAllPoints(); panel.sep2:SetPoint("TOPLEFT", 10, y - 4); panel.sep2:SetPoint("TOPRIGHT", -10, y - 4)
  local out = (run.outside or 0) + ((run.left and now() - run.left) or 0)
  panel.foot:SetText(string.format("죽음 %d   ·   밖 %s%s", run.deaths or 0, DR.Clock(out),
    (run.spent or 0) > 0 and ("   ·   쓴 돈 " .. DR.Coins(run.spent)) or ""))
  panel:SetHeight(-y + 32)
end

function DR:RefreshPanel()
  local db = self:GetDB()
  local want = unlocked or (db.enabled ~= false and db.panel ~= false and self:Inside())
  if not want then
    if panel then panel:Hide() end
    return
  end
  buildPanel()
  panel:EnableMouse(unlocked)
  panel:Show()
  self:PaintPanel()
end

function DR:SetEnabled(flag)
  local db = self:GetDB()
  db.enabled = flag and true or false
  if db.enabled then self:CheckZone() else self:Finish("off") end
  self:RefreshPanel()
end

function DR:SetPanel(flag)
  self:GetDB().panel = flag and true or false
  self:RefreshPanel()
end

function DR:IsUnlocked() return unlocked end
function DR:SetUnlocked(flag)
  unlocked = flag and true or false
  self:RefreshPanel()
end
function DR:PanelFrame() return buildPanel() end

function DR:ResetPosition()
  local db = self:GetDB()
  db.x, db.y = DEFAULTS.x, DEFAULTS.y
  if panel then panel:ClearAllPoints(); panel:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y) end
end

function DR:ClearHistory()
  self:GetDB().runs = {}
end

-- ── 이벤트 ──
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
  "ENCOUNTER_START", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT" }) do
  pcall(proxy.RegisterEvent, proxy, ev)
end
proxy:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    snapshotPlayer()
    return
  end
  if not DR:IsEnabled() then return end
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    if event == "PLAYER_ENTERING_WORLD" then snapshotPlayer() end
    DR:CheckZone()
  elseif event == "PLAYER_MONEY" then
    DR:OnMoney()
  elseif event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" then
    DR:OnXP()
  elseif event == "PLAYER_DEAD" then
    local run = DR:Current()
    if run and not run.left then run.deaths = (run.deaths or 0) + 1 end
  elseif event == "ENCOUNTER_START" then
    if DR:Inside() then DR:CapturePortrait("boss1"); DR:CapturePortrait("target") end
  elseif event == "PLAYER_TARGET_CHANGED" then
    if DR:Inside() then DR:CapturePortrait("target") end
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    if DR:Inside() then DR:CapturePortrait("mouseover") end
  elseif event == "ENCOUNTER_END" then
    local encounterID, name, _, _, success = ...
    DR:OnBoss(encounterID, name, success)
  elseif event == "CHAT_MSG_SYSTEM" then
    local run = DR:Current()
    if run and run.left and isResetMessage((...)) then DR:Finish("reset") end
  end
end)
