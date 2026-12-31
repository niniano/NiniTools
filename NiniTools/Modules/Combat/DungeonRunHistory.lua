-- NiniTools 2.13.0: 포에버 최근 던전 기록 (기존 최근 30판 그대로 읽음).
-- 상세 기록은 새 DB로 복제하지 않는다. 기존 db.modules.dungeonRun.runs 만 표시한다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools
local DR = NT.DungeonRun
if not DR then return end
local frame, page = nil, 1
local ROWS, PAGE = 7, 7
local W, H = 426, 348
local function font(parent, size, r, g, b)
  local f = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  local path = (NT.BodyFont and NT:BodyFont()) or STANDARD_TEXT_FONT
  local ok, set = pcall(f.SetFont, f, path, size, "")
  if not ok or set == false then pcall(f.SetFont, f, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "") end
  f:SetJustifyH("LEFT")
  if f.SetWordWrap then f:SetWordWrap(false) end
  f:SetTextColor(r, g, b, 1)
  return f
end
local function makeButton(parent, label, width, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, 22); b:SetText(label)
  b:SetScript("OnClick", onClick)
  return b
end
local function build()
  if frame then return frame end
  local f = CreateFrame("Frame", "NiniToolsDungeonHistoryPanel", UIParent, "BackdropTemplate")
  f:SetSize(W, H)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  -- 2.16.1: 니니툴 창처럼 둥근 모서리 (반지름 6)
  if NT.UI and NT.UI.Backdrop then
    NT.UI:Backdrop(f, { .058, .073, .092 }, { .21, .27, .32 }, 6)
    f:SetBackdropColor(.058, .073, .092, .97); f:SetBackdropBorderColor(.21, .27, .32, 1)
  elseif f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(.058, .073, .092, .97)
    f:SetBackdropBorderColor(.21, .27, .32, 1)
  end
  f.head = font(f, 16, .95, .69, .23)
  f.head:SetPoint("TOPLEFT", 14, -14); f.head:SetText("던전 기록 · 최근 30판")
  f.close = makeButton(f, "닫기", 53, function() f:Hide() end)
  f.close:SetPoint("TOPRIGHT", -10, -11)
  f.hint = font(f, 11, .66, .72, .77)
  f.hint:SetPoint("TOPLEFT", 14, -49); f.hint:SetWidth(W - 28)
  f.best = font(f, 12, .39, .83, .57)
  f.best:SetPoint("TOPLEFT", 14, -69); f.best:SetWidth(W - 28)
  f.rows = {}
  for i = 1, ROWS do
    local t = font(f, 11, .95, .96, .98)
    t:SetPoint("TOPLEFT", 14, -102 - (i - 1) * 28)
    t:SetWidth(W - 28)
    f.rows[i] = t
  end
  f.prev = makeButton(f, "이전", 56, function() page = math.max(1, page - 1); DR:PaintHistory() end)
  f.next = makeButton(f, "다음", 56, function() page = page + 1; DR:PaintHistory() end)
  f.prev:SetPoint("BOTTOMRIGHT", -139, 11)
  f.next:SetPoint("BOTTOMRIGHT", -12, 11)
  f.page = font(f, 11, .66, .72, .77)
  f.page:SetPoint("RIGHT", f.next, "LEFT", -7, 0)
  f.empty = font(f, 12, .66, .72, .77)
  f.empty:SetPoint("TOPLEFT", 14, -112)
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetPoint("CENTER", UIParent, "CENTER", 90, -20)
  f:SetScript("OnShow", function() DR:PaintHistory() end)
  f:Hide()
  frame = f
  return f
end
local function sameDungeon(a, b)
  return a and b and a.instanceID == b.instanceID
    and (a.wing or "") == (b.wing or "")
end
-- 보스를 전부 잡은 판인지 (보스 표가 있는 던전만 · 표가 없으면 알 수 없어 「최고」 비교에서 뺌)
local function fullClear(r)
  if not (DR.DashboardRows and r) then return false end
  local ok, rows = pcall(DR.DashboardRows, DR, r, false)
  if not ok or type(rows) ~= "table" or #rows == 0 then return false end
  if not (DR.BossList and DR:BossList(r)) then return false end
  for _, row in ipairs(rows) do if not row.done then return false end end
  return true
end
DR.IsFullClear = fullClear
DR.SameDungeon = sameDungeon

-- 2.14.0: 페이스 비교 기준 = 같은 던전(날개까지 같은)에서 보스를 전부 잡은 판 중 가장 빠른 판 (기록 창 「최고」 와 같은 판)
-- 1초마다 다시 그리므로 지금 판 · 기록 수가 같으면 지난 계산을 씀
local bestCache = {}
function DR:BestRun(run)
  if not run then return nil end
  local runs = self:GetDB().runs or {}
  if bestCache.run == run and bestCache.n == #runs and bestCache.wing == run.wing then return bestCache.best, bestCache.t end
  local best, bestT
  -- 날개가 있는 던전: 지금 판 날개를 아직 모르면 비교 안 함 · 날개 모르는 지난 기록은 비교에서 뺌 (날개 섞임 방지)
  local def = NT.DungeonBossData and NT.DungeonBossData[run.instanceID]
  local multiWing = def and def.wings and true or false
  if multiWing and not run.wing then
    bestCache.run, bestCache.n, bestCache.wing, bestCache.best, bestCache.t = run, #runs, run.wing, nil, nil
    return nil
  end
  for _, r in ipairs(runs) do
    if r ~= run and sameDungeon(r, run) and (not multiWing or r.wing) and fullClear(r) then
      local e = self:Elapsed(r)
      if e > 0 and (not bestT or e < bestT) then best, bestT = r, e end
    end
  end
  bestCache.run, bestCache.n, bestCache.wing, bestCache.best, bestCache.t = run, #runs, run.wing, best, bestT
  return best, bestT
end
-- 최고 판에서 이 보스(표의 줄 · 없으면 잡은 기록)를 몇 초에 잡았나
function DR:BestSplit(best, boss, kill)
  if not best then return nil end
  local probe = boss or kill
  if not probe then return nil end
  for _, k in ipairs(best.bosses or {}) do
    if self:Matches(probe, k) or (kill and boss and self:Matches(kill, k)) then return k.t end
  end
  return nil
end
function DR:PaintHistory()
  if not frame then return end
  local db = self:GetDB()
  local runs = db.runs or {}
  local count = #runs
  local cur = self:Current()
  local compare = cur or runs[count]
  local same, cleared, best = 0, 0, nil
  -- 2.14.0: 날개 있는 던전은 BestRun 과 같은 규칙 — 날개를 모르면 「최고」 를 안 셈 · 날개 모르는 기록은 「최고」 에서 뺌
  local cdef = compare and NT.DungeonBossData and NT.DungeonBossData[compare.instanceID]
  local multiWing = cdef and cdef.wings and true or false
  local wingUnknown = multiWing and not compare.wing
  if compare then
    for _, r in ipairs(runs) do
      if sameDungeon(r, compare) then
        same = same + 1
        -- 2.13.0: 중간에 나온 판(보스 일부만)은 「최고」 에서 뺌 · 보스를 전부 잡은 판끼리만 비교
        if not wingUnknown and (not multiWing or r.wing) and fullClear(r) then
          cleared = cleared + 1
          local elapsed = self:Elapsed(r)
          if elapsed > 0 and (not best or elapsed < best) then best = elapsed end
        end
      end
    end
  end
  frame.hint:SetText(string.format("완료된 판 %d개 · 최근 30판 유지 · 골드는 주운 아이템 값 포함", count))
  if compare then
    frame.best:SetText(string.format("%s · 기록 %d판 · 전부 잡은 판 %d · 최고 %s", compare.name or "던전", same, cleared,
      best and self.Clock(best) or (wingUnknown and "날개 확인 중" or "아직 없음")))
  else
    frame.best:SetText("던전에 들어가면 자동으로 기록합니다.")
  end
  local totalPages = math.max(1, math.ceil(count / PAGE))
  page = math.max(1, math.min(page, totalPages))
  for i = 1, ROWS do
    local r = runs[count - (page - 1) * PAGE - i + 1]
    if r then
      local elapsed = self:Elapsed(r)
      local needWon, needAll = self:RollStats(r)
      frame.rows[i]:SetText(string.format("%s  %s  %s  ·  XP %s  ·  +%s%s",
        r.date or "--", r.name or "던전", self.Clock(elapsed),
        tostring(math.floor(tonumber(r.xp) or 0)),
        self.Money((r.gold or 0) + (self.LootStats and self:LootStats(r) or 0)),   -- 2.19.0: 골드 + 주운 아이템 값
        needAll > 0 and string.format("  ·  입찰 %d/%d", needWon, needAll) or ""))
      frame.rows[i]:Show()
    else frame.rows[i]:Hide() end
  end
  frame.empty:SetShown(count == 0)
  frame.empty:SetText("완료된 던전 기록이 없어요.")
  frame.page:SetText(string.format("%d/%d", page, totalPages))
  frame.prev:SetEnabled(page > 1); frame.next:SetEnabled(page < totalPages)
end
function DR:ToggleHistory()
  local f = build()
  if f:IsShown() then f:Hide() else page = 1; f:Show() end
end
function DR:ClearHistory()
  self:GetDB().runs = {}
  if frame and frame:IsShown() then self:PaintHistory() end
end
