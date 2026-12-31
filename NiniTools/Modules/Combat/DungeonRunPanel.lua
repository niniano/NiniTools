-- NiniTools 2.13.0 / WoW Forever: 던전 기록 대시보드.
-- 2.14.0: 맨 위에 보스 칸 진행 바 + 처치 시각 줄 (같은 던전 · 날개에서 보스를 전부 잡은 가장 빠른 판과 보스별 비교).
--         2×2 칸 모양은 그대로 두고 그 아래로 내림. 미니는 아래 막대를 보스 칸으로 · 최고 판과 차이 한 줄.
-- 기록 계산은 DungeonRun.lua, 최근 판은 DungeonRunHistory.lua.
-- 게임 중: 상세/미니 전환. 기존 SavedVariables, 처치 판정, 입장 시각은 변경하지 않는다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools
local DR = NT.DungeonRun
if not DR then return end

local lastLootScan = -99   -- 2.15.0: 패널에서 전리품 기록 확인한 시각 (GetTime)
local WIDTH, PAGE_SIZE = 300, 8   -- 2.15.0: 사용자 「가로 길이 조금 줄이자」 336 → 300
local CARD_W = math.floor((WIDTH - 24 - 6) / 2)   -- 카드 두 칸 · 가운데 6 띄움
local ROW_H, MINI_H = 27, 134   -- 2.14.0: 미니 아래 최고 판 차이 한 줄 (124 → 134)
-- 2.14.0: 페이스 칸(진행 바 + 처치 줄 4줄)이 -80 ~ -180 → 2×2 칸은 그 아래 (-186 · -242), 보스 목록은 -307 부터
local PACE_Y, SEG_MAX = -80, 16   -- 2.15.0: 위 처치 줄(4줄)은 없애고 아래 보스 목록 한 곳에 시각 · 차이를 붙임 (사용자 「위랑 아래랑 중복」)
local CARD_FIRST_Y, CARD_H, CARD_SECOND_Y, BOSS_TITLE_Y, BOSS_ROWS_Y = -116, 50, -172, -257, -281
local LOOT_Y = -230   -- 2.19.0: 칸 아래 「주운 아이템」 한 줄 (보스 목록은 20 내려감)
local ORIGIN_X, ORIGIN_Y = -420, 160
local COLORS = {
  bg = { .058, .073, .092 }, top = { .078, .104, .128 }, card = { .105, .131, .155 },
  line = { .21, .27, .32 }, txt = { .96, .97, .98 }, muted = { .62, .69, .73 },
  subtle = { .43, .49, .53 }, accent = { .95, .69, .23 }, good = { .39, .83, .57 },
  blue = { .29, .72, .9 }, bad = { .9, .42, .36 },
}
local HOUR_SQ, HOUR_GAP = 8, 3   -- 2.16.1: 1시간 인스턴스 네모 크기 · 간격
local ui, unlocked, page, lastRun = nil, false, 1, nil
local SAMPLE = { name = "줄파락 · 미리보기", start = 0, gold = 255300, xp = 3398,
  loot = { [9375] = { n = 1, v = 18400, link = "|cff1eff00|Hitem:9375::::::::|h[미리보기 · 초록 아이템]|h|r" }, [4306] = { n = 12, v = 7200, link = "|cffffffff|Hitem:4306::::::::|h[비단 옷감]|h|r" } },
  deaths = 0, outside = 0, bosses = { { id = 1, name = "안투술", t = 180 }, { id = 2, name = "순교자 데카", t = 300 } },
  rolls = { { link = "|cff1eff00|Hitem:9375::::::::|h[미리보기 · 초록 아이템]|h|r", kind = "need", won = true, t = 200 },
            { link = "|cff0070dd|Hitem:9379::::::::|h[미리보기 · 파랑 아이템]|h|r", kind = "greed", won = true, t = 320 } } }
local SAMPLE_BEST = { bosses = { { id = 1, name = "안투술", t = 192 }, { id = 2, name = "순교자 데카", t = 318 },
  { id = 3, name = "의술사 줌라", t = 610 }, { id = 4, name = "네크룸 거트츄어", t = 760 }, { id = 5, name = "어둠의사제 세즈지즈", t = 900 } } }
local SAMPLE_LIST = {
  { id = 1, name = "안투술" }, { id = 2, name = "순교자 데카" }, { id = 3, name = "의술사 줌라" },
  { id = 4, name = "네크룸 거트츄어" }, { id = 5, name = "어둠의사제 세즈지즈" },
}
local unpack_ = unpack or table.unpack
local function color(v) return unpack_(COLORS[v] or COLORS.txt) end
local function clamp(n, lo, hi)
  n = tonumber(n) or lo
  return math.max(lo, math.min(hi, n))
end
local function short(n)
  n = math.floor(math.abs(tonumber(n) or 0))
  if n >= 1000000 then return string.format("%.1fm", n / 1000000) end
  if n >= 10000 then return string.format("%.1fk", n / 1000) end
  local s = tostring(n)
  repeat local k; s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2"); if k == 0 then break end until false
  return s
end
local function text(parent, size, tint, numeric)
  local f = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  local path = (numeric and NT.NumberFont and NT:NumberFont()) or (NT.BodyFont and NT:BodyFont()) or STANDARD_TEXT_FONT
  local ok, applied = pcall(f.SetFont, f, path, size, "")
  if not ok or applied == false then pcall(f.SetFont, f, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "") end
  f:SetJustifyH("LEFT")
  if f.SetWordWrap then f:SetWordWrap(false) end
  f:SetShadowOffset(1, -1); f:SetShadowColor(0, 0, 0, .75)
  f:SetTextColor(color(tint or "txt"))
  return f
end
local function rect(parent, tint, alpha)
  local t = parent:CreateTexture(nil, "BACKGROUND")
  local r, g, b = color(tint); t:SetColorTexture(r, g, b, alpha or 1)
  return t
end
-- 2.16.1: 둥근 바탕 (니니툴 창과 같은 모서리) · NT.UI 가 없으면 네모 텍스처
local function roundRect(parent, tint, alpha, radius, topOnly, anchor)
  local U = NT.UI
  if not (U and U.RoundFill) then
    local t = rect(parent, tint, alpha)
    if anchor then t:SetAllPoints(anchor) else t:SetAllPoints() end
    return t
  end
  local t = U:RoundFill(parent, radius or 4, topOnly, anchor)
  local r, g, b = color(tint); t:SetColorTexture(r, g, b, alpha or 1)
  return t
end
-- 칸 하나 = 작은 프레임 + 둥근 바탕 (크기 · 위치는 프레임으로, 색은 :SetColorTexture 로)
local function roundBox(parent, tint, radius)
  local f = CreateFrame("Frame", nil, parent)
  f.fill = roundRect(f, tint, 1, radius)
  function f:SetColorTexture(r, g, b, a) self.fill:SetColorTexture(r, g, b, a) end
  return f
end
local function button(parent, w, label, callback)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 23)
  b.bg = roundRect(b, "card", 1, 4)
  b.label = text(b, 11, "txt")
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.label:SetText(label)
  b:SetScript("OnClick", callback)
  b:SetScript("OnEnter", function(self) self.bg:SetColorTexture(.19, .25, .29, 1) end)
  b:SetScript("OnLeave", function(self) local r, g, b = color("card"); self.bg:SetColorTexture(r, g, b, 1) end)
  return b
end
-- 2.14.0: 보스 수만큼 나눈 막대 (잡음 = 초록 · 다음 = 금색 · 남음 = 회색) · 보스가 SEG_MAX 보다 많으면 한 줄 비율 막대
local function makeSegBar(parent, width, height)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(width, height)
  bar.w, bar.h = width, height
  bar.segs = {}
  bar.back = roundBox(bar, "line", 2); bar.back:SetAllPoints()
  bar.fill = roundBox(bar, "good", 2); bar.fill:SetPoint("TOPLEFT"); bar.fill:SetHeight(height)
  if bar.fill.SetFrameLevel and bar.back.GetFrameLevel then bar.fill:SetFrameLevel((bar.back:GetFrameLevel() or 0) + 1) end
  function bar:Paint(rows)
    local n = #rows
    local w, h = self.w, self.h
    if n == 0 or n > SEG_MAX then
      for _, t in ipairs(self.segs) do t:Hide() end
      local done = 0
      for _, r in ipairs(rows) do if r.done then done = done + 1 end end
      self.back:Show(); self.fill:SetShown(done > 0)
      self.fill:SetWidth(math.max(4, w * (n > 0 and done / n or 0)))
      return
    end
    self.back:Hide(); self.fill:Hide()
    local gap = 3
    local sw = (w - gap * (n - 1)) / n
    for i = 1, math.max(n, #self.segs) do
      local t = self.segs[i]
      if i <= n then
        if not t then t = roundBox(self, "line", 2); self.segs[i] = t end
        -- 2.16.1: 둥근 칸은 조각이 소수점 위치에서 만나면 틈이 보여서 정수 픽셀로 맞춤
        local x0 = math.floor((i - 1) * (sw + gap) + .5)
        local x1 = math.floor(i * (sw + gap) - gap + .5)
        t:ClearAllPoints(); t:SetPoint("TOPLEFT", self, "TOPLEFT", x0, 0); t:SetSize(x1 - x0, h)
        local r = rows[i]
        local tint = r.done and "good" or (r.next and "accent" or "line")
        local cr, cg, cb = color(tint); t:SetColorTexture(cr, cg, cb, 1)
        t:Show()
      elseif t then t:Hide() end
    end
  end
  return bar
end
-- 최고 판과의 차이 글자 · 색 (앞섬 = 초록 · 늦음 = 빨강)
local function diffText(sec)
  if not sec then return nil end
  local sign = sec < 0 and "-" or "+"
  return sign .. DR.Clock(math.abs(sec)), sec <= 0 and "good" or "bad"
end
local function makeCard(parent, x, y, label)
  local c = CreateFrame("Frame", nil, parent)
  c:SetSize(CARD_W, CARD_H)
  c:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  c.bg = roundRect(c, "card", 1, 5)
  c.name = text(c, 12, "muted")
  c.name:SetPoint("TOPLEFT", 10, -7); c.name:SetText(label)
  c.value = text(c, 18, "txt", true)
  c.value:SetPoint("TOPLEFT", 10, -24); c.value:SetWidth(CARD_W - 16)
  -- 2.15.0: 폭을 줄였으니 긴 값(예: + 1,234골 15실 30코 동전 그림)은 18 → 15 로 줄여서 잘리지 않게
  function c:SetValue(s)
    local v = self.value
    local font, _, flags = (v.GetFont and v:GetFont())
    if font then v:SetFont(font, 18, flags) end
    v:SetText(s)
    -- 2.16.1: 동전 그림 3개면 더 길어짐 → 15 · 13 · 12 차례로 줄여 봄 (그림도 글자 높이 따라 줄어듦)
    if font and v.GetStringWidth then
      for _, size in ipairs({ 15, 13, 12 }) do
        if (v:GetStringWidth() or 0) <= CARD_W - 16 then break end
        v:SetFont(font, size, flags)
      end
    end
  end
  return c
end
-- 2.15.0: 획득한 아이템 줄 (아이콘 · 아이템 이름(품질 색) · 입찰/차비) · 마우스를 올리면 아이템 툴팁
local ITEM_H, ITEM_MAX = 18, 6
local KIND_TEXT = { need = "입찰", greed = "차비", tmog = "형상변환" }
local function itemIcon(link)
  local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
  if not id then return nil end
  if C_Item and C_Item.GetItemIconByID then local ok, icon = pcall(C_Item.GetItemIconByID, id); if ok and icon then return icon end end
  if GetItemIcon then local ok, icon = pcall(GetItemIcon, id); if ok then return icon end end
  return nil
end
local function makeItemRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(WIDTH - 24, ITEM_H)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(15, 15); row.icon:SetPoint("LEFT", 2, 0)
  if row.icon.SetTexCoord then row.icon:SetTexCoord(.08, .92, .08, .92) end
  row.kind = text(row, 11, "muted")
  row.kind:SetPoint("RIGHT", -4, 0)
  row.name = text(row, 12, "txt")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.name:SetPoint("RIGHT", row.kind, "LEFT", -6, 0)
  row.name:SetJustifyH("LEFT")
  if row.EnableMouse then row:EnableMouse(true) end
  row:SetScript("OnEnter", function(self)
    if not (GameTooltip and self.link) then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  return row
end

local function makeBossRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(WIDTH - 24, ROW_H)
  row.bg = roundRect(row, "card", .33, 4)
  -- 체크 하나로 처치 표시. 미처치는 열린 원, 다음 후보는 옅은 금색 배경.
  row.check = row:CreateTexture(nil, "ARTWORK")
  row.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  row.check:SetSize(15, 15); row.check:SetPoint("LEFT", 8, 0)
  row.circle = text(row, 18, "subtle")
  row.circle:SetPoint("CENTER", row.check, "CENTER", 0, 0)
  row.circle:SetText("○")
  row.name = text(row, 14, "txt")
  row.name:SetPoint("LEFT", row.check, "RIGHT", 9, 0)
  -- 2.15.0: 오른쪽 = [시각/최고 판 비교][차이 또는 「다음」] · 글자 길이만큼만 차지
  row.state = text(row, 11, "subtle", true)
  row.state:SetPoint("RIGHT", -9, 0)
  row.time = text(row, 11, "muted", true)
  row.time:SetJustifyH("RIGHT")
  row.state:SetJustifyH("RIGHT")
  row.name:SetPoint("RIGHT", row.state, "LEFT", -5, 0)
  return row
end
local function build()
  if ui then return ui end
  local p = CreateFrame("Frame", "NiniToolsDungeonRunPanel", UIParent, "BackdropTemplate")
  p:SetSize(WIDTH, 430)
  p:SetFrameStrata("MEDIUM")
  p:SetClampedToScreen(true)
  p:SetMovable(true)
  -- 창 바탕은 마우스를 안 받음 (뒤에 있는 것 클릭 가능) · 「미니」 · 「기록」 · 페이지 버튼만 클릭됨
  -- 위치 이동 중(편집 모드 · 「패널 위치 이동」)에만 바탕도 마우스를 받아 끌 수 있음
  p:EnableMouse(false)
  p:RegisterForDrag("LeftButton")
  -- 2.16.1: 니니툴 창처럼 둥근 모서리 (반지름 6) · 머리 띠도 위 두 모서리만 둥글게
  if NT.UI and NT.UI.Backdrop then
    NT.UI:Backdrop(p, { .058, .073, .092 }, { .21, .27, .32 }, 6)
    p:SetBackdropColor(.058, .073, .092, .95); p:SetBackdropBorderColor(.21, .27, .32, 1)
  elseif p.SetBackdrop then
    p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    p:SetBackdropColor(.058, .073, .092, .95)
    p:SetBackdropBorderColor(.21, .27, .32, 1)
  end
  p.headerArea = CreateFrame("Frame", nil, p)
  p.headerArea:SetPoint("TOPLEFT", 1, -1); p.headerArea:SetPoint("TOPRIGHT", -1, -1); p.headerArea:SetHeight(48)
  p.header = roundRect(p, "top", 1, 5, true, p.headerArea)
  p.title = text(p, 16, "accent")
  p.title:SetPoint("TOPLEFT", 13, -10); p.title:SetWidth(WIDTH - 127)
  p.summary = text(p, 11, "muted")
  p.summary:SetPoint("TOPLEFT", 13, -32); p.summary:SetWidth(WIDTH - 101)
  p.modeButton = button(p, 52, "미니", function()
    local db = DR:GetDB()
    DR:SetMode(db.mode == "mini" and "full" or "mini")
  end)
  p.modeButton:SetPoint("TOPRIGHT", -8, -8)
  p.historyButton = button(p, 42, "기록", function()
    if DR.ToggleHistory then DR:ToggleHistory() end
  end)
  p.historyButton:SetPoint("RIGHT", p.modeButton, "LEFT", -5, 0)
  -- 2.16.1: 「이번 1시간 인스턴스」 앞 작은 네모 5칸 — 쓴 만큼 채우고 나머지는 회색 (사용자 요청)
  p.hourBox = CreateFrame("Frame", nil, p)
  p.hourBox:SetSize(HOUR_SQ * 5 + HOUR_GAP * 4, HOUR_SQ)
  p.hourBox:SetPoint("TOPLEFT", 13, -63)
  p.hourSq = {}
  for i = 1, 5 do
    local sq = roundBox(p.hourBox, "line", 2)
    sq:SetSize(HOUR_SQ, HOUR_SQ)
    sq:SetPoint("TOPLEFT", (i - 1) * (HOUR_SQ + HOUR_GAP), 0)
    p.hourSq[i] = sq
  end
  p.hour = text(p, 11, "muted")
  p.hour:SetPoint("TOPLEFT", 13 + HOUR_SQ * 5 + HOUR_GAP * 4 + 7, -61); p.hour:SetWidth(WIDTH - 32 - HOUR_SQ * 5 - HOUR_GAP * 4)
  p.detail = CreateFrame("Frame", nil, p)
  p.detail:SetAllPoints(p)
  -- 2.14.0: 페이스 칸 = 보스 칸 막대 + 기준 한 줄 (2.15.0: 처치 시각 · 차이는 아래 보스 목록에)
  p.seg = makeSegBar(p.detail, WIDTH - 24, 8)
  p.seg:SetPoint("TOPLEFT", 12, PACE_Y)
  p.paceInfo = text(p.detail, 11, "muted")
  p.paceInfo:SetPoint("TOPLEFT", 12, PACE_Y - 14); p.paceInfo:SetWidth(WIDTH - 24)
  p.cards = {
    makeCard(p.detail, 12, CARD_FIRST_Y, "진행 시간"), makeCard(p.detail, 12 + CARD_W + 6, CARD_FIRST_Y, "획득 경험치"),
    makeCard(p.detail, 12, CARD_SECOND_Y, "획득 골드"), makeCard(p.detail, 12 + CARD_W + 6, CARD_SECOND_Y, "시간당 경험치"),
  }
  -- 2.19.0: 주운 아이템 값 (상점가) 한 줄 · 마우스를 올리면 값이 큰 순서로 아이템
  p.loot = CreateFrame("Frame", nil, p.detail)
  p.loot:SetPoint("TOPLEFT", 12, LOOT_Y); p.loot:SetSize(WIDTH - 24, 16)
  p.loot.label = text(p.loot, 11, "muted")
  p.loot.label:SetPoint("LEFT", 0, 0); p.loot.label:SetWidth(WIDTH - 24)
  if p.loot.EnableMouse then p.loot:EnableMouse(true) end
  if p.loot.SetMouseClickEnabled then p.loot:SetMouseClickEnabled(false) end   -- 툴팁만 · 클릭은 뒤로 통과
  p.loot:SetScript("OnEnter", function(self) DR:LootTooltip(self) end)
  p.loot:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  p.bossHeader = text(p.detail, 13, "txt")
  p.bossHeader:SetPoint("TOPLEFT", 12, BOSS_TITLE_Y)
  p.source = text(p.detail, 11, "muted")
  p.source:SetPoint("TOPRIGHT", -12, BOSS_TITLE_Y - 2); p.source:SetJustifyH("RIGHT")
  p.rows = {}
  p.navLeft = button(p.detail, 27, "‹", function() page = math.max(1, page - 1); DR:PaintPanel(true) end)
  p.navRight = button(p.detail, 27, "›", function() page = page + 1; DR:PaintPanel(true) end)
  p.navText = text(p.detail, 10, "muted")
  p.itemHeader = text(p.detail, 12, "muted")
  p.itemRows = {}
  p.itemMore = text(p.detail, 11, "muted")
  p.footer = text(p.detail, 12, "muted")
  p.footer:SetPoint("BOTTOMLEFT", 12, 14)
  p.footer:SetWidth(WIDTH - 24)
  p.mini = CreateFrame("Frame", nil, p); p.mini:SetAllPoints(p)
  p.mini.clock = text(p.mini, 25, "txt", true)
  p.mini.clock:SetPoint("TOPLEFT", 13, -57)
  p.mini.experience = text(p.mini, 11, "txt")
  p.mini.experience:SetPoint("TOPRIGHT", -13, -61); p.mini.experience:SetJustifyH("RIGHT")
  p.mini.gold = text(p.mini, 11, "muted")
  p.mini.gold:SetPoint("TOPRIGHT", -13, -82); p.mini.gold:SetJustifyH("RIGHT")
  p.mini.seg = makeSegBar(p.mini, WIDTH - 24, 6)
  p.mini.seg:SetPoint("BOTTOMLEFT", 12, 11)
  p.mini.pace = text(p.mini, 11, "muted")
  p.mini.pace:SetPoint("BOTTOMLEFT", 12, 22); p.mini.pace:SetWidth(WIDTH - 24)
  p:SetScript("OnDragStart", function(self) if unlocked then self:StartMoving() end end)
  p:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not x or not ux then return end
    local db = DR:GetDB()
    -- GetCenter 는 이 창의 배율 기준 좌표, UIParent 중심은 UIParent 기준 → 창 배율로 맞춰서 뺌 (SetPoint 오프셋도 창 배율 기준)
    local scale = (self.GetScale and self:GetScale()) or 1
    if scale <= 0 then scale = 1 end
    db.x, db.y = math.floor(x - ux / scale + .5), math.floor(y - uy / scale + .5)
    self:ClearAllPoints(); self:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)
  end)
  p.ticker = 0
  p:SetScript("OnUpdate", function(self, elapsed)
    self.ticker = self.ticker + (elapsed or 0)
    if self.ticker >= 1 then self.ticker = 0; DR:PaintPanel(false) end   -- 2.16.2: 매초는 가벼운 그리기
  end)
  local db = DR:GetDB()
  p:SetPoint("CENTER", UIParent, "CENTER", db.x or ORIGIN_X, db.y or ORIGIN_Y)
  p:Hide()
  ui = p
  return p
end

-- 화면에 그릴 보스 줄 (모험 안내서 캐시 · 잡은 기록은 바꾸지 않음)
function DR:DashboardRows(run, sample)
  if sample then
    local rows = {}
    for i, b in ipairs(SAMPLE_LIST) do
      rows[i] = { name = b.name, done = i <= 2, next = i == 3, boss = b, kill = SAMPLE.bosses[i] }
    end
    return rows, "미리보기", true
  end
  local list, source = self:BossList(run)
  local rows, used = {}, {}
  local knownRoute = type(NT.DungeonRouteOrder) == "table" and NT.DungeonRouteOrder[run.instanceID] ~= nil
  for _, b in ipairs(list or {}) do
    local hit
    for _, k in ipairs(run.bosses or {}) do
      if not used[k] and self:Matches(b, k) then hit = k; used[k] = true; break end
    end
    local name = b.name or (hit and hit.name) or "?"
    if hit and b.npc then name = self:BossName(b.npc, b.en or hit.name) end
    rows[#rows + 1] = { name = name, done = hit ~= nil, kill = hit, boss = b }
  end
  for _, k in ipairs(run.bosses or {}) do
    if not used[k] then
      local at = 1
      for i, row in ipairs(rows) do if row.kill and (row.kill.t or 0) <= (k.t or 0) then at = i + 1 end end
      table.insert(rows, at, { name = k.name or "?", done = true, kill = k })
    end
  end
  if not list then source = "기록 학습 전" end
  -- 「다음」: 마지막으로 잡은 줄 다음의 첫 못 잡은 줄 (모든 던전 · 2.12.0 까지와 같음 · 건너뛴 보스로 되돌아가지 않음)
  -- 실제 도는 순서는 DungeonRouteOrder.lua 에 적은 던전만 맞춰져 있고, 나머지는 보스 표 순서 그대로라 대략적인 안내.
  local lastDone = 0
  for i, row in ipairs(rows) do if row.done then lastDone = i end end
  for i = lastDone + 1, #rows do
    if not rows[i].done then rows[i].next = true; break end
  end
  return rows, source, knownRoute
end

-- 2.14.0: 페이스 정보 — 최고 판 · 보스별 차이 · 최근 처치 3 · 다음 보스 기준 시각
function DR:PaceModel(run, rows, dur, sample)
  local best, bestT
  if sample then best, bestT = SAMPLE_BEST, 1140 else best, bestT = self:BestRun(run) end
  local kills, nextRow, last = {}, nil, nil
  for _, row in ipairs(rows) do
    if row.done and row.kill then
      row.split = self:BestSplit(best, row.boss, row.kill)
      row.diff = (row.split and row.kill.t) and (row.kill.t - row.split) or nil
      kills[#kills + 1] = row
    elseif row.next then
      nextRow = row
      row.split = self:BestSplit(best, row.boss, nil)
    end
  end
  table.sort(kills, function(a, b) return (a.kill.t or 0) < (b.kill.t or 0) end)
  last = kills[#kills]
  return { best = best, bestT = bestT, kills = kills, next = nextRow, last = last, dur = dur }
end

-- 2.19.0: 「주운 아이템 + 값 · 합쳐서 시간당 값」 (골드가 있으면 동 단위는 뺌 · 한 줄에 들어가게)
local function roundCoins(v)
  v = math.floor(tonumber(v) or 0)
  return v >= 10000 and v - v % 100 or v
end
function DR:LootText(run, dur)
  local v, n = self:LootStats(run)
  local total = v + (run.gold or 0)
  local rate = (dur > 60 and total > 0) and (" · 합쳐서 시간당 " .. self.Coins(roundCoins(total / dur * 3600))) or ""
  if n == 0 then return "주운 아이템 없음" .. rate end
  return "주운 아이템 + " .. self.Coins(roundCoins(v)) .. rate
end
function DR:LootTooltip(owner)
  if not GameTooltip then return end
  local run = self:Current()
  local v, n, list = self:LootStats(run)
  if n == 0 then return end
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  GameTooltip:AddLine("주운 아이템 " .. n .. "개 · 상점가 기준", 1, 1, 1)
  for i = 1, math.min(15, #list) do
    local e = list[i]
    GameTooltip:AddDoubleLine((e.link or "그 밖의 아이템") .. (e.n > 1 and (" ×" .. e.n) or ""), self.Coins(e.v), 1, 1, 1, 1, 1, 1)
  end
  if #list > 15 then GameTooltip:AddLine("외 " .. (#list - 15) .. "종", .62, .69, .73) end
  GameTooltip:AddDoubleLine("합계", self.Coins(v), .95, .69, .23, 1, 1, 1)
  GameTooltip:Show()
end

function DR:PaintPace(m)
  local info
  if not m.best then
    info = "보스를 전부 잡은 판이 생기면 그 판과 보스별로 비교합니다"
  else
    local d, tint = diffText(m.last and m.last.diff)
    -- 「현재 페이스」 = 가장 최근에 잡은 보스를 최고 판보다 몇 초 빨리 / 늦게 잡았나 (던전 전체 시간 차이가 아님)
    info = "최고 " .. self.Clock(m.bestT) .. (d and (" · 현재 페이스 " .. d) or "")
    ui.paceInfo:SetTextColor(color("muted"))
  end
  ui.paceInfo:SetText(info)
end

-- 2.16.2: 보스 줄 표(DashboardRows)는 보스 목록 · 파티 찾기 정보를 읽고 표를 새로 만들어서 무거움.
-- 매초 그리기(full=false)는 5초 동안 같은 표를 다시 쓰고, 이벤트 · 설정 · 페이지 넘김(full=true)은 바로 새로 만든다.
-- 대상 · 이름표로 쓰러진 보스를 본 것처럼 이벤트 없이 바뀌는 것도 5초 안에 반영된다.
local ROWS_TTL = 5
local rowsCache = { at = -1000 }
function DR:InvalidateRows() rowsCache.at = -1000 end
function DR:PaintPanel(full)
  if not ui or not ui:IsShown() then return end
  if full == nil then full = true end
  local db = self:GetDB()
  local run = self:Current()
  local sample = false
  if not (run and not run.left) then
    if not unlocked then return end
    sample, run = true, SAMPLE
  end
  if run ~= lastRun then page = 1; lastRun = run; full = true end
  local dur = sample and 436 or self:Elapsed(run)
  local rows, src
  local tnowRows = GetTime and GetTime() or 0
  if full or rowsCache.run ~= run or rowsCache.sample ~= sample or (tnowRows - rowsCache.at) >= ROWS_TTL then
    rowsCache.rows, rowsCache.src = self:DashboardRows(run, sample)
    rowsCache.run, rowsCache.sample, rowsCache.at = run, sample, tnowRows
  end
  rows, src = rowsCache.rows, rowsCache.src
  local total, done = #rows, 0
  for _, row in ipairs(rows) do if row.done then done = done + 1 end end
  ui.title:SetText(run.name or "던전 기록")
  local mini = db.mode == "mini"
  -- 상세 화면은 보스 진행 제목에 이미 k/N이 나오므로 중복 수치 제거. 미니 모드에서는 남김.
  ui.summary:SetText(mini and string.format("보스 %d/%d · %s", done, total, sample and "디자인 미리보기" or "던전 진행 중")
    or (sample and "디자인 미리보기" or "던전 진행 중"))
  ui.modeButton.label:SetText(mini and "상세" or "미니")
  if full or ui._niniStyledMini ~= mini then   -- 2.16.2: 모드 · 배율 · 바탕은 바뀔 때만
    ui._niniStyledMini = mini
    ui.mini:SetShown(mini); ui.detail:SetShown(not mini)
    ui.hour:SetShown(not mini); ui.hourBox:SetShown(not mini)
    ui:SetScale(clamp(db.scale or 1, .8, 1.25))
    if ui.SetBackdropColor then ui:SetBackdropColor(.058, .073, .092, clamp(db.opacity or .95, .65, 1)) end
  end
  local usage, release = 0, nil
  if not sample then usage, release = self:HourUsage() end
  local hourText = string.format("이번 1시간 인스턴스 %d/5", usage)
  if release and release > 0 then hourText = hourText .. string.format(" · 다음 칸 %d분 뒤", math.ceil(release / 60)) end
  ui.hour:SetText(hourText)
  -- 채운 칸 = 주황 (5칸 다 차면 빨강) · 빈 칸 = 회색
  local full = usage >= 5
  for i = 1, 5 do
    local r, g, b = color(i <= usage and (full and "bad" or "accent") or "line")
    ui.hourSq[i]:SetColorTexture(r, g, b, 1)
  end
  if mini then
    ui:SetHeight(MINI_H)
    ui.mini.clock:SetText(self.Clock(dur))
    ui.mini.experience:SetText("XP " .. short(run.xp))
    ui.mini.gold:SetText("+ " .. self.Coins(run.gold))
    ui.mini.seg:Paint(rows)
    local m = self:PaceModel(run, rows, dur, sample)
    local d, tint = diffText(m.last and m.last.diff)
    local nx = m.next and ("다음 " .. m.next.name) or (done > 0 and done == total and "전부 처치" or "")
    ui.mini.pace:SetText((d and ("현재 페이스 " .. d .. "   ") or "") .. nx)
    ui.mini.pace:SetTextColor(color(d and tint or "muted"))
    return
  end
  local c = ui.cards
  c[1]:SetValue(self.Clock(dur))
  c[2]:SetValue(short(run.xp) .. " XP")
  c[3]:SetValue("+ " .. self.Coins(run.gold))
  c[4]:SetValue(dur > 60 and (short((run.xp or 0) / dur * 3600) .. " XP") or "-")
  ui.loot.label:SetText(self:LootText(run, dur))
  ui.seg:Paint(rows)
  self:PaintPace(self:PaceModel(run, rows, dur, sample))
  ui.bossHeader:SetText(string.format("보스 진행 현황   %d/%d", done, total))
  ui.source:SetText(({ data = "", ej = "모험 안내서", lfg = "파티 찾기", learned = "지난 판 학습", ["wing?"] = "날개 확인 중" })[src] or src or "")
  local pages = math.max(1, math.ceil(total / PAGE_SIZE))
  page = clamp(page, 1, pages)
  local first, last = (page - 1) * PAGE_SIZE + 1, math.min(page * PAGE_SIZE, total)
  local visible = math.max(1, last - first + 1)
  for i = 1, PAGE_SIZE do
    local frame = ui.rows[i]
    local model = rows[first + i - 1]
    if model then
      if not frame then frame = makeBossRow(ui.detail); ui.rows[i] = frame end
      frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", 12, BOSS_ROWS_Y - (i - 1) * ROW_H)
      -- 오른쪽 글자: 잡은 보스 = 잡은 시각 + 최고 판 대비 차이 · 다음 보스 = 최고 판 비교 + 「다음」
      local timeText, timeTint, stateText, stateTint = "", "muted", "", "subtle"
      if model.done then
        frame.check:Show(); frame.circle:Hide()
        frame.name:SetTextColor(.66, .73, .76)
        frame.bg:SetColorTexture(.09, .14, .13, .23)
        if model.kill and model.kill.t then timeText = self.Clock(model.kill.t) end
        local d, tint = diffText(model.diff)
        if d then stateText, stateTint = d, tint end
      elseif model.next then
        frame.check:Hide(); frame.circle:Show()
        frame.circle:SetTextColor(color("accent"))
        frame.name:SetTextColor(color("txt"))
        frame.bg:SetColorTexture(.45, .30, .09, .33)
        stateText, stateTint = "다음", "accent"
        local over = model.split and (dur - model.split) or nil
        if over and over > 0 then timeText, timeTint = "+" .. self.Clock(over), "bad"   -- 최고 판은 벌써 잡은 시각
        elseif model.split then timeText, timeTint = "최고 " .. self.Clock(model.split), "subtle" end
      else
        frame.check:Hide(); frame.circle:Show()
        frame.circle:SetTextColor(color("subtle"))
        frame.name:SetTextColor(color("txt"))
        frame.bg:SetColorTexture(.11, .14, .17, .22)
      end
      frame.state:SetText(stateText); frame.state:SetTextColor(color(stateTint))
      frame.time:SetText(timeText); frame.time:SetTextColor(color(timeTint))
      frame.time:ClearAllPoints()
      if stateText ~= "" then frame.time:SetPoint("RIGHT", frame.state, "LEFT", -6, 0) else frame.time:SetPoint("RIGHT", -9, 0) end
      frame.name:ClearAllPoints()
      frame.name:SetPoint("LEFT", frame.check, "RIGHT", 9, 0)
      if timeText ~= "" then frame.name:SetPoint("RIGHT", frame.time, "LEFT", -6, 0)
      elseif stateText ~= "" then frame.name:SetPoint("RIGHT", frame.state, "LEFT", -6, 0)
      else frame.name:SetPoint("RIGHT", frame, "RIGHT", -8, 0) end
      frame.name:SetText(model.name)
      frame:Show()
    elseif frame then frame:Hide() end
  end
  local navY = BOSS_ROWS_Y - visible * ROW_H - 8
  ui.navLeft:ClearAllPoints(); ui.navLeft:SetPoint("TOPRIGHT", ui.detail, "TOPRIGHT", -96, navY)
  ui.navRight:ClearAllPoints(); ui.navRight:SetPoint("TOPRIGHT", ui.detail, "TOPRIGHT", -12, navY)
  ui.navText:ClearAllPoints(); ui.navText:SetPoint("RIGHT", ui.navRight, "LEFT", -7, 0)
  ui.navText:SetText(string.format("%d/%d", page, pages))
  ui.navLeft:SetShown(pages > 1); ui.navRight:SetShown(pages > 1); ui.navText:SetShown(pages > 1)
  ui.navLeft:SetEnabled(page > 1); ui.navRight:SetEnabled(page < pages)
  local out = (run.outside or 0) + ((run.left and (GetServerTime and GetServerTime() or time()) - run.left) or 0)
  -- 2.15.0: 패널이 보이는 동안 5초마다 전리품 기록 확인 (이벤트로 못 받은 입찰 결과)
  local tnow = GetTime and GetTime() or 0
  if not sample and (tnow - lastLootScan) >= 5 then lastLootScan = tnow; pcall(self.ScanLoot, self, run) end
  local needWon, needAll = self:RollStats(run)
  ui.footer:SetText(string.format("죽음 %d회 · 밖 %s%s · 입찰 획득 %d/%d", run.deaths or 0, self.Clock(out),
    (run.spent or 0) > 0 and (" · 지출 " .. self.Coins(run.spent)) or "", needWon, needAll))
  -- 2.15.0: 획득한 아이템 (굴려서 이긴 것 · 최근 6개 · 사용자 「뭐뭐 먹었는지 나와야지」)
  local base = -BOSS_ROWS_Y + visible * ROW_H + (pages > 1 and 33 or 13)
  local won = {}
  for _, r in ipairs(run.rolls or {}) do if r.won and r.link then won[#won + 1] = r end end
  local itemsH = 0
  local shown = math.min(#won, ITEM_MAX)
  ui.itemHeader:SetShown(#won > 0)
  if #won > 0 then
    ui.itemHeader:ClearAllPoints(); ui.itemHeader:SetPoint("TOPLEFT", 12, -(base + 4))
    ui.itemHeader:SetText(string.format("획득한 아이템   %d", #won))
    itemsH = 22 + shown * ITEM_H + 4
  end
  for i = 1, math.max(shown, #ui.itemRows) do
    local r = won[#won - shown + i]   -- 가장 최근 것들
    local row = ui.itemRows[i]
    if i <= shown and r then
      if not row then row = makeItemRow(ui.detail); ui.itemRows[i] = row end
      row:ClearAllPoints(); row:SetPoint("TOPLEFT", 12, -(base + 22 + (i - 1) * ITEM_H))
      row.link = r.link
      row.name:SetText(r.link)
      row.kind:SetText(KIND_TEXT[r.kind] or "")
      local icon = itemIcon(r.link)
      row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      row:Show()
    elseif row then row:Hide() end
  end
  local more = #won - shown
  ui.itemMore:SetShown(more > 0)
  if more > 0 then
    ui.itemMore:ClearAllPoints(); ui.itemMore:SetPoint("TOPLEFT", 14, -(base + 22 + shown * ITEM_H))
    ui.itemMore:SetText(string.format("… 앞의 %d개 더 (던전이 끝나면 채팅에 전부)", more))
    itemsH = itemsH + 14
  end
  ui:SetHeight(math.max(332, base + itemsH + 38))
end

function DR:RefreshPanel()
  if self.SyncHotEvents then self:SyncHotEvents() end   -- 2.16.2: 던전 안에서만 대상 · 이름표 이벤트
  local db = self:GetDB()
  local want = unlocked or (db.enabled ~= false and db.panel ~= false and self:Inside())
  if not want then if ui then ui:Hide() end; return end
  local p = build()
  p:EnableMouse(unlocked)
  p:Show()
  self:InvalidateRows()
  self:PaintPanel(true)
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
function DR:PanelFrame() return build() end
function DR:SetMode(mode)
  local db = self:GetDB()
  db.mode = mode == "mini" and "mini" or "full"
  self:RefreshPanel()
end
function DR:CycleScale()
  local db = self:GetDB()
  local values = { .85, 1, 1.15, 1.25 }
  local ix = 1
  for i, v in ipairs(values) do if math.abs((db.scale or 1) - v) < .01 then ix = i; break end end
  db.scale = values[ix % #values + 1]
  self:RefreshPanel()
  return db.scale
end
function DR:CycleOpacity()
  local db = self:GetDB()
  local values = { .75, .85, .95, 1 }
  local ix = 3
  for i, v in ipairs(values) do if math.abs((db.opacity or .95) - v) < .01 then ix = i; break end end
  db.opacity = values[ix % #values + 1]
  self:RefreshPanel()
  return db.opacity
end
function DR:ResetPosition()
  local db = self:GetDB()
  db.x, db.y = ORIGIN_X, ORIGIN_Y
  if ui then ui:ClearAllPoints(); ui:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y) end
end
