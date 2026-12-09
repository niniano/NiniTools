-- NiniTools 2.13.0 / WoW Forever: 던전 기록 대시보드.
-- 기록 계산은 DungeonRun.lua, 최근 판은 DungeonRunHistory.lua.
-- 게임 중: 상세/미니 전환. 기존 SavedVariables, 처치 판정, 입장 시각은 변경하지 않는다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools
local DR = NT.DungeonRun
if not DR then return end

local WIDTH, PAGE_SIZE = 336, 8
local ROW_H, MINI_H = 27, 124
local CARD_H, CARD_SECOND_Y, PROGRESS_Y, BOSS_TITLE_Y, BOSS_ROWS_Y = 50, -138, -208, -223, -247
local ORIGIN_X, ORIGIN_Y = -420, 160
local COLORS = {
  bg = { .058, .073, .092 }, top = { .078, .104, .128 }, card = { .105, .131, .155 },
  line = { .21, .27, .32 }, txt = { .96, .97, .98 }, muted = { .62, .69, .73 },
  subtle = { .43, .49, .53 }, accent = { .95, .69, .23 }, good = { .39, .83, .57 },
  blue = { .29, .72, .9 },
}
local ui, unlocked, page, lastRun = nil, false, 1, nil
local SAMPLE = { name = "줄파락 · 미리보기", start = 0, gold = 255300, xp = 3398,
  deaths = 0, outside = 0, bosses = { { id = 1, name = "안투술", t = 180 }, { id = 2, name = "순교자 데카", t = 300 } } }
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
local function button(parent, w, label, callback)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 23)
  b.bg = rect(b, "card", 1); b.bg:SetAllPoints()
  b.label = text(b, 11, "txt")
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.label:SetText(label)
  b:SetScript("OnClick", callback)
  b:SetScript("OnEnter", function(self) self.bg:SetColorTexture(.19, .25, .29, 1) end)
  b:SetScript("OnLeave", function(self) local r, g, b = color("card"); self.bg:SetColorTexture(r, g, b, 1) end)
  return b
end
local function makeCard(parent, x, y, label)
  local c = CreateFrame("Frame", nil, parent)
  c:SetSize(153, CARD_H)
  c:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  c.bg = rect(c, "card", 1); c.bg:SetAllPoints()
  c.name = text(c, 12, "muted")
  c.name:SetPoint("TOPLEFT", 10, -7); c.name:SetText(label)
  c.value = text(c, 18, "txt", true)
  c.value:SetPoint("TOPLEFT", 10, -24); c.value:SetWidth(137)
  return c
end
local function makeBossRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(WIDTH - 24, ROW_H)
  row.bg = rect(row, "card", .33); row.bg:SetAllPoints()
  -- 체크 하나로 처치 표시. 미처치는 열린 원, 다음 후보는 옅은 금색 배경.
  row.check = row:CreateTexture(nil, "ARTWORK")
  row.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  row.check:SetSize(15, 15); row.check:SetPoint("LEFT", 8, 0)
  row.circle = text(row, 18, "subtle")
  row.circle:SetPoint("CENTER", row.check, "CENTER", 0, 0)
  row.circle:SetText("○")
  row.name = text(row, 14, "txt")
  row.name:SetPoint("LEFT", row.check, "RIGHT", 9, 0)
  row.state = text(row, 11, "subtle")
  row.state:SetPoint("RIGHT", -9, 0); row.state:SetWidth(51)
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
  if p.SetBackdrop then
    p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    p:SetBackdropColor(.058, .073, .092, .95)
    p:SetBackdropBorderColor(.21, .27, .32, 1)
  end
  p.header = rect(p, "top", 1)
  p.header:SetPoint("TOPLEFT", 1, -1); p.header:SetPoint("TOPRIGHT", -1, -1); p.header:SetHeight(48)
  p.title = text(p, 16, "accent")
  p.title:SetPoint("TOPLEFT", 13, -10); p.title:SetWidth(209)
  p.summary = text(p, 11, "muted")
  p.summary:SetPoint("TOPLEFT", 13, -32); p.summary:SetWidth(235)
  p.modeButton = button(p, 52, "미니", function()
    local db = DR:GetDB()
    DR:SetMode(db.mode == "mini" and "full" or "mini")
  end)
  p.modeButton:SetPoint("TOPRIGHT", -8, -8)
  p.historyButton = button(p, 42, "기록", function()
    if DR.ToggleHistory then DR:ToggleHistory() end
  end)
  p.historyButton:SetPoint("RIGHT", p.modeButton, "LEFT", -5, 0)
  p.hour = text(p, 11, "muted")
  p.hour:SetPoint("TOPLEFT", 13, -61); p.hour:SetWidth(WIDTH - 25)
  p.detail = CreateFrame("Frame", nil, p)
  p.detail:SetAllPoints(p)
  p.cards = {
    makeCard(p.detail, 12, -82, "진행 시간"), makeCard(p.detail, 171, -82, "획득 경험치"),
    makeCard(p.detail, 12, CARD_SECOND_Y, "획득 골드"), makeCard(p.detail, 171, CARD_SECOND_Y, "시간당 경험치"),
  }
  p.progressBg = rect(p.detail, "line", 1)
  p.progressBg:SetPoint("TOPLEFT", 12, PROGRESS_Y); p.progressBg:SetSize(WIDTH - 24, 5)
  p.progress = rect(p.detail, "blue", 1)
  p.progress:SetPoint("TOPLEFT", p.progressBg, "TOPLEFT")
  p.progress:SetHeight(5)
  p.bossHeader = text(p.detail, 13, "txt")
  p.bossHeader:SetPoint("TOPLEFT", 12, BOSS_TITLE_Y)
  p.source = text(p.detail, 11, "muted")
  p.source:SetPoint("TOPRIGHT", -12, BOSS_TITLE_Y - 2); p.source:SetJustifyH("RIGHT")
  p.rows = {}
  p.navLeft = button(p.detail, 27, "‹", function() page = math.max(1, page - 1); DR:PaintPanel() end)
  p.navRight = button(p.detail, 27, "›", function() page = page + 1; DR:PaintPanel() end)
  p.navText = text(p.detail, 10, "muted")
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
  p.mini.bg = rect(p.mini, "line", 1)
  p.mini.bg:SetPoint("BOTTOMLEFT", 12, 11); p.mini.bg:SetSize(WIDTH - 24, 5)
  p.mini.progress = rect(p.mini, "blue", 1)
  p.mini.progress:SetPoint("TOPLEFT", p.mini.bg, "TOPLEFT"); p.mini.progress:SetHeight(5)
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
    if self.ticker >= 1 then self.ticker = 0; DR:PaintPanel() end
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
    for i, b in ipairs(SAMPLE_LIST) do rows[i] = { name = b.name, done = i <= 2, next = i == 3 } end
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
    rows[#rows + 1] = { name = name, done = hit ~= nil, kill = hit }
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

function DR:PaintPanel()
  if not ui or not ui:IsShown() then return end
  local db = self:GetDB()
  local run = self:Current()
  local sample = false
  if not (run and not run.left) then
    if not unlocked then return end
    sample, run = true, SAMPLE
  end
  if run ~= lastRun then page = 1; lastRun = run end
  local dur = sample and 436 or self:Elapsed(run)
  local rows, src = self:DashboardRows(run, sample)
  local total, done = #rows, 0
  for _, row in ipairs(rows) do if row.done then done = done + 1 end end
  local frac = total > 0 and (done / total) or 0
  ui.title:SetText(run.name or "던전 기록")
  local mini = db.mode == "mini"
  -- 상세 화면은 보스 진행 제목에 이미 k/N이 나오므로 중복 수치 제거. 미니 모드에서는 남김.
  ui.summary:SetText(mini and string.format("보스 %d/%d · %s", done, total, sample and "디자인 미리보기" or "던전 진행 중")
    or (sample and "디자인 미리보기" or "던전 진행 중"))
  ui.modeButton.label:SetText(mini and "상세" or "미니")
  ui.mini:SetShown(mini); ui.detail:SetShown(not mini)
  ui.hour:SetShown(not mini)
  ui:SetScale(clamp(db.scale or 1, .8, 1.25))
  if ui.SetBackdropColor then ui:SetBackdropColor(.058, .073, .092, clamp(db.opacity or .95, .65, 1)) end
  local usage, release = 0, nil
  if not sample then usage, release = self:HourUsage() end
  local hourText = string.format("이번 1시간 인스턴스 %d/5", usage)
  if release and release > 0 then hourText = hourText .. string.format(" · 다음 칸 %d분 뒤", math.ceil(release / 60)) end
  ui.hour:SetText(hourText)
  if mini then
    ui:SetHeight(MINI_H)
    ui.mini.clock:SetText(self.Clock(dur))
    ui.mini.experience:SetText("XP " .. short(run.xp))
    ui.mini.gold:SetText("+ " .. self.Money(run.gold))
    ui.mini.progress:SetWidth(math.max(.01, (WIDTH - 24) * frac))
    return
  end
  local c = ui.cards
  c[1].value:SetText(self.Clock(dur))
  c[2].value:SetText(short(run.xp) .. " XP")
  c[3].value:SetText("+ " .. self.Money(run.gold))
  c[4].value:SetText(dur > 60 and (short((run.xp or 0) / dur * 3600) .. " XP") or "-")
  ui.progress:SetWidth(math.max(.01, (WIDTH - 24) * frac))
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
      -- 「다음」이 없는 줄은 오른쪽 51px을 비우지 않아 긴 보스명이 덜 잘리게 한다.
      frame.name:ClearAllPoints()
      frame.name:SetPoint("LEFT", frame.check, "RIGHT", 9, 0)
      if model.next then
        frame.name:SetPoint("RIGHT", frame.state, "LEFT", -5, 0)
      else
        frame.name:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
      end
      frame.name:SetText(model.name)
      if model.done then
        frame.check:Show(); frame.circle:Hide()
        frame.state:SetText("") -- 체크 표시만으로 처치 상태를 알 수 있음
        frame.name:SetTextColor(.66, .73, .76)
        frame.bg:SetColorTexture(.09, .14, .13, .23)
      elseif model.next then
        frame.check:Hide(); frame.circle:Show()
        frame.circle:SetTextColor(color("accent"))
        frame.state:SetText("다음"); frame.state:SetTextColor(color("accent"))
        frame.name:SetTextColor(color("txt"))
        frame.bg:SetColorTexture(.45, .30, .09, .33)
      else
        frame.check:Hide(); frame.circle:Show()
        frame.circle:SetTextColor(color("subtle"))
        frame.state:SetText("") -- 미처치는 열린 원과 밝은 이름으로 표시
        frame.name:SetTextColor(color("txt"))
        frame.bg:SetColorTexture(.11, .14, .17, .22)
      end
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
  ui.footer:SetText(string.format("죽음 %d회 · 밖 %s%s", run.deaths or 0, self.Clock(out),
    (run.spent or 0) > 0 and (" · 지출 " .. self.Money(run.spent)) or ""))
  ui:SetHeight(math.max(312, -BOSS_ROWS_Y + visible * ROW_H + (pages > 1 and 33 or 13) + 38))
end

function DR:RefreshPanel()
  local db = self:GetDB()
  local want = unlocked or (db.enabled ~= false and db.panel ~= false and self:Inside())
  if not want then if ui then ui:Hide() end; return end
  local p = build()
  p:EnableMouse(unlocked)
  p:Show()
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
