local ADDON_NAME, NT = ...
if not NT then return end

-- 2.18.0: 계정 달력 접속 알림 카드
-- WeeklyChecklist 2.30 「달력 초대 확인」 방식 참고 (라이선스 파일이 없어 코드는 가져오지 않고 새로 작성).
-- 접속하고 계정 달력을 읽은 뒤 화면 위쪽에 카드를 잠깐 띄운다.
--   · 이 캐릭이 아직 답하지 않은 초대 (앞으로 일정)
--   · 계정 전체 캐릭의 오늘 일정 (거절 · 불참 · 미신청은 빼고)
-- 12초 뒤 사라지고 (마우스를 올리면 멈춤), 누르면 니니툴 「계정 달력」 탭이 열린다.
-- 한 번 보여 준 일정은 이번 접속 동안 다시 안 띄움 · /reload 직후엔 조용히 · 전투 중엔 미뤘다가 전투 끝나고.

local M = NT.AccountCalendar
if not M then return end

local A = M.Alert or {}
M.Alert = A

A.SHOW_SECONDS = 12
A.MAX_LINES = 6
A.WIDTH = 340

local seen = {}
local ready, silent, deferred = false, false, false
local card, closeTimer
local current, interrupted   -- 2.18.1: 떠 있는 카드 내용 · 전투로 닫혀서 전투 끝나고 다시 띄울 내용

local function after(sec, fn)
  if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

function A:Enabled()
  local s = M:DB().settings
  return s.enabled ~= false and s.loginCard ~= false
end

local function classHex(cls)
  local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
  if c then return string.format("|cff%02x%02x%02x", math.floor(c.r * 255 + .5), math.floor(c.g * 255 + .5), math.floor(c.b * 255 + .5)) end
  return "|cffd8dee6"
end

local WEEK = { "일", "월", "화", "수", "목", "금", "토" }
function A.When(e)
  local wd = WEEK[M.Weekday(e.y, e.m, e.d)] or ""
  return string.format("%d/%d (%s) %02d:%02d", e.m, e.d, wd, e.h or 0, e.mi or 0)
end

-- 이 캐릭이 답하지 않은 초대 (지금 이후)
function A:PendingList()
  local db = M:DB()
  local key = M:CurrentCharKey()
  local ch = key and db.chars[key]
  local list = {}
  if type(ch) ~= "table" then return list end
  local nowStamp = M:TodayStamp()
  for _, e in ipairs(ch.events or {}) do
    if e.ctype ~= "GUILD_ANNOUNCEMENT" and tonumber(e.status) == M.STATUS.INVITED
      and M.Stamp(e.y, e.m, e.d, e.h, e.mi) >= nowStamp then
      list[#list + 1] = { id = "p:" .. M.DetailKey(e), e = e }
    end
  end
  return list
end

local SKIP_TODAY = {}
SKIP_TODAY[M.STATUS.DECLINED] = true
SKIP_TODAY[M.STATUS.OUT] = true
SKIP_TODAY[M.STATUS.NOTSIGNEDUP] = true

-- 계정 전체 캐릭의 오늘 일정 (같은 일정은 한 줄에 캐릭 여럿)
function A:TodayList()
  local db = M:DB()
  local t = M:Today()
  local nowStamp = M:TodayStamp()
  local myKey = M:CurrentCharKey()
  local index, list = {}, {}
  for key, ch in pairs(db.chars) do
    if type(ch) == "table" then
      for _, e in ipairs(ch.events or {}) do
        if e.y == t.year and e.m == t.month and e.d == t.day and M.Stamp(e.y, e.m, e.d, e.h, e.mi) >= nowStamp
          and e.ctype ~= "GUILD_ANNOUNCEMENT" and not SKIP_TODAY[tonumber(e.status) or -1] then
          local id = "t:" .. M.DetailKey(e)
          local entry = index[id]
          if not entry then
            entry = { id = id, e = e, people = {} }
            index[id] = entry
            list[#list + 1] = entry
          end
          entry.people[#entry.people + 1] = { key = key, ch = ch, status = e.status, mine = key == myKey }
        end
      end
    end
  end
  table.sort(list, function(a, b)
    local sa, sb = M.Stamp(a.e.y, a.e.m, a.e.d, a.e.h, a.e.mi), M.Stamp(b.e.y, b.e.m, b.e.d, b.e.h, b.e.mi)
    if sa ~= sb then return sa < sb end
    return tostring(a.e.title) < tostring(b.e.title)
  end)
  for _, entry in ipairs(list) do
    table.sort(entry.people, function(a, b) return tostring(a.ch.name) < tostring(b.ch.name) end)
  end
  return list
end

function A.PersonText(p)
  local label = M:StatusInfo(p.status, p.e and p.e.ctype)
  local status = tonumber(p.status) == M.STATUS.INVITED and ("|cfff4b23a[" .. label .. "]|r") or ("|cff9aa3ad[" .. label .. "]|r")
  return classHex(p.ch and p.ch.class) .. tostring(p.ch and p.ch.name or p.key) .. "|r " .. status
end

-- 새로 알릴 것만 (이번 접속에서 이미 보여 준 일정은 뺌)
function A:Collect()
  local newPending, newToday = {}, {}
  local pending = self:PendingList()
  local pendingIDs = {}
  for _, it in ipairs(pending) do
    pendingIDs["t:" .. M.DetailKey(it.e)] = true
    if not seen[it.id] then newPending[#newPending + 1] = it end
    seen[it.id] = true
  end
  for _, entry in ipairs(self:TodayList()) do
    -- 이 캐릭 혼자 응답 전인 오늘 일정은 위 「답하지 않은 초대」 에 이미 있음
    local onlyMinePending = #entry.people == 1 and entry.people[1].mine and pendingIDs[entry.id]
    if not seen[entry.id] and not onlyMinePending then newToday[#newToday + 1] = entry end
    seen[entry.id] = true
  end
  return newPending, newToday
end

local function stopTimer()
  if closeTimer and closeTimer.Cancel then closeTimer:Cancel() end
  closeTimer = nil
end

local function startTimer()
  stopTimer()
  if C_Timer and C_Timer.NewTimer then
    closeTimer = C_Timer.NewTimer(A.SHOW_SECONDS, function() closeTimer = nil; if card then card:Hide() end end)
  end
end

-- 끌어서 옮긴 자리 (화면 가운데 기준). 옮긴 적 없으면 nil → 화면 위쪽 가운데
-- 2.18.1: 2.18.0 은 기본 자리(0, -150)를 화면 가운데 기준으로 저장해서 가운데 아래에 떴음 → 그 값은 안 옮긴 것으로 봄
local function savedPos()
  local s = M:DB().settings
  local pos = s.cardPos
  if type(pos) ~= "table" or type(pos.x) ~= "number" or type(pos.y) ~= "number" then return nil end
  if pos.x == 0 and pos.y == -150 then s.cardPos = nil; return nil end
  return pos
end

local function buildCard()
  local UI = NT.UI
  local C = (UI and UI.C) or { panel = { .075, .098, .125 }, border = { .141, .176, .212 }, text = { .94, .97, 1 }, muted = { .49, .58, .66 } }
  local f = CreateFrame("Button", "NiniToolsCalendarCard", UIParent, "BackdropTemplate")
  f:SetSize(A.WIDTH, 80)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  if UI and UI.Backdrop then UI:Backdrop(f, C.panel, C.border, 10)
  elseif f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(C.panel[1], C.panel[2], C.panel[3], .96); f:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1)
  end
  local function font(size, color)
    local fs
    if UI and UI.Font then fs = UI:Font(f, size, "", color) else fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal") end
    fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
    return fs
  end
  f.brand = font(13, C.text)
  f.brand:SetPoint("TOPLEFT", 16, -12)
  f.brand:SetText("|cff00cfffNiniTools|r  계정 달력")
  f.close = CreateFrame("Button", nil, f)
  f.close:SetSize(22, 22); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.close.text = f.close:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.close.text:SetPoint("CENTER"); f.close.text:SetText("×"); f.close.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
  f.close:SetScript("OnClick", function() f:Hide() end)
  f.hint = font(10, C.muted)
  f.hint:SetPoint("BOTTOMLEFT", 16, 10)
  f.hint:SetText("누르면 계정 달력 · 끌어서 옮기기 · 오른쪽 클릭 닫기")
  f.lines = {}
  f.font = font
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local cx, cy = self:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
    M:DB().settings.cardPos = { x = math.floor(cx * scale - ux + .5), y = math.floor(cy * scale - uy + .5) }
  end)
  f:SetScript("OnEnter", stopTimer)
  f:SetScript("OnLeave", startTimer)
  f:SetScript("OnHide", stopTimer)
  f:SetScript("OnClick", function(self, button)
    self:Hide()
    if button == "LeftButton" and NT.ToggleUI then NT:ToggleUI("CAL") end
  end)
  f:Hide()
  return f
end

function A:Show(pending, today)
  card = card or buildCard()
  local UI = NT.UI
  local C = (UI and UI.C) or {}
  local used, y, left, shown = 0, -36, 0, 0
  local function put(text, size, gap)
    used = used + 1
    local fs = card.lines[used]
    if not fs then fs = card.font(size); fs:SetWidth(A.WIDTH - 32); card.lines[used] = fs end
    if fs.SetFont and fs.GetFont then
      local path, _, flags = fs:GetFont()
      if path then fs:SetFont(path, size, flags) end
    end
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 16, y)
    fs:SetText(text); fs:Show()
    y = y - (gap or (size + 6))
  end
  local function section(title, list, lineFn)
    if #list == 0 then return end
    if used > 0 then y = y - 4 end
    put(title, 11, 17)
    for _, it in ipairs(list) do
      if shown < A.MAX_LINES then
        shown = shown + 1
        local main, sub = lineFn(it)
        put(main, 13, 17)
        if sub then put(sub, 11, 18) end
      else
        left = left + 1
      end
    end
  end
  section("|cfff4b23a답하지 않은 초대 " .. #pending .. "개|r", pending, function(it)
    return "|cffffffff" .. tostring(it.e.title) .. "|r", "|cffaab4be" .. A.When(it.e) .. "|r"
  end)
  section("|cff38d6c4오늘 일정 " .. #today .. "개|r", today, function(entry)
    local names = {}
    for i, p in ipairs(entry.people) do p.e = entry.e; names[i] = A.PersonText(p) end
    return string.format("|cffd8dde6%02d:%02d|r  |cffffffff%s|r", entry.e.h or 0, entry.e.mi or 0, tostring(entry.e.title)), table.concat(names, ", ")
  end)
  if left > 0 then put("|cff9aa3ad외 " .. left .. "개 · 계정 달력에서 보기|r", 11, 17) end
  for i = used + 1, #card.lines do card.lines[i]:Hide() end
  card:SetHeight(-y + 30)
  local pos = savedPos()
  card:ClearAllPoints()
  if pos then card:SetPoint("CENTER", UIParent, "CENTER", pos.x, pos.y)
  else card:SetPoint("TOP", UIParent, "TOP", 0, -150) end
  card:Show()
  current = { pending = pending, today = today }
  startTimer()
  return true
end

-- 달력을 읽은 뒤 · 접속 직후 · 전투가 끝난 뒤 부름
function A:Check()
  if not ready or not self:Enabled() then return false, "off" end
  if InCombatLockdown and InCombatLockdown() then deferred = true; return false, "combat" end
  deferred = false
  local pending, today = self:Collect()
  -- 전투로 닫혔던 카드 내용을 앞에 다시 붙임 (그 사이 새로 온 것과 같이)
  local back = interrupted
  interrupted = nil
  if back then
    for i = #back.pending, 1, -1 do table.insert(pending, 1, back.pending[i]) end
    for i = #back.today, 1, -1 do table.insert(today, 1, back.today[i]) end
  end
  if silent and not back then return false, "silent" end
  if #pending + #today == 0 then return false, "none" end
  return self:Show(pending, today)
end

-- 미리보기 (설정에서) · 이번 접속 「본 것」 무시
function A:Preview()
  local pending, today = self:PendingList(), self:TodayList()
  if #pending + #today == 0 then
    if NT.Print then NT:Print("계정 달력: 지금 알릴 미응답 초대나 오늘 일정이 없습니다.") end
    return false
  end
  return self:Show(pending, today)
end

function A:_TestReset(isReady, isSilent) seen = {}; ready = isReady and true or false; silent = isSilent and true or false; deferred = false; current = nil; interrupted = nil end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(self, event, isLogin, isReload)
  if event == "PLAYER_REGEN_DISABLED" then
    if card and card:IsShown() then
      interrupted = current
      card:Hide()
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if deferred or interrupted then after(1, function() A:Check() end) end
  elseif event == "PLAYER_ENTERING_WORLD" then
    self:UnregisterEvent("PLAYER_ENTERING_WORLD")
    silent = isReload == true
    -- 계정 달력은 접속 4초 뒤에 읽음 → 그 뒤에 알림. /reload 는 「본 것」 만 채우고 조용히
    after(8, function()
      ready = true
      A:Check()
      after(10, function() silent = false end)
    end)
  end
end)
