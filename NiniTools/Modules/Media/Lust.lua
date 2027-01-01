-- NiniTools 2.20.0: 블러드 음악 (본섭)
-- 블러드(피의 욕망 · 영웅심 · 시간 왜곡 …)가 걸리면 음악 + 도는 그림 + 남은 시간. 예전 위크오라 「Pedro Lust」 를 쓰던 사용자 요청 (2027-01-01).
-- 음악과 그림 파일은 애드온에 넣지 않는다 (저작권 · 공개 저장소). 예전 위크오라가 쓰던 자리를 그대로 읽는다:
--   _retail_\Interface\pedrolust\pedrolust.mp3 · pedro.x8y4f32w192h192W1024H2048.tga
-- 감지: 12.x 는 전투 중 버프의 주문 번호가 비밀값이라 블러드 버프 자체는 못 읽는다.
--   블러드와 함께 걸리는 10분짜리 디버프(만족함 · 소진 …)는 블리자드가 숨기지 않는 오라로 지정해 둬서 그걸로 안다.
--   디버프가 걸린 시각 = 만료 - 전체 시간 → 걸린 지 5초 안이면 시작 (/reload · 접속 때 남아 있는 디버프로는 안 울림)
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools

local L = {}
NT.Lust = L

L.DEBUFFS = { 57723, 57724, 80354, 95809, 160455, 264689, 390435 }
L.DURATION = 40
L.MUSIC = "Interface\\pedrolust\\pedrolust.mp3"
L.IMAGE = "Interface\\pedrolust\\pedro.x8y4f32w192h192W1024H2048.tga"
local COLS, FRAMES, FPS, CELL, TEX_W, TEX_H = 4, 32, 6, 192, 1024, 2048
local FRESH = 5
local DEFAULT_X, DEFAULT_Y, DEFAULT_SIZE = 0, 260, 192

local function secret(v) return type(issecretvalue) == "function" and issecretvalue(v) end
local function num(v) if v == nil or secret(v) then return nil end return tonumber(v) end

function L:GetDB()
  local main = NT:GetDB()
  main.modules = type(main.modules) == "table" and main.modules or {}
  local db = main.modules.lust
  if type(db) ~= "table" then db = {}; main.modules.lust = db end
  if db.enabled == nil then db.enabled = true end
  if db.image == nil then db.image = true end
  if type(db.channel) ~= "string" then db.channel = "SFX" end   -- 예전 위크오라와 같은 「효과음」
  if type(db.x) ~= "number" then db.x = DEFAULT_X end
  if type(db.y) ~= "number" then db.y = DEFAULT_Y end
  if type(db.size) ~= "number" then db.size = DEFAULT_SIZE end
  return db
end

-- ── 화면 ──
local frame, tex, timeText, moveBG, moveLabel
local startedAt, endsAt, soundHandle, unlocked, testing = nil, nil, nil, false, false

-- n번째 칸 (0부터) 의 그림 좌표 · 칸 테두리 줄이 안 보이게 2픽셀 안쪽
function L.Coords(n)
  n = n % FRAMES
  local c, r = n % COLS, math.floor(n / COLS)
  return (c * CELL + 2) / TEX_W, ((c + 1) * CELL - 2) / TEX_W, (r * CELL + 2) / TEX_H, ((r + 1) * CELL - 2) / TEX_H
end

local function applyLayout()
  if not frame then return end
  local db = L:GetDB()
  frame:SetSize(db.size, db.size)
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)
  timeText:SetFont(STANDARD_TEXT_FONT, math.max(14, math.floor(db.size * 0.19)), "OUTLINE")
end

local lastCell
local function onUpdate(self)
  local now = GetTime()
  local cell = math.floor((now - (startedAt or 0)) * FPS) % FRAMES
  if cell ~= lastCell then lastCell = cell; tex:SetTexCoord(L.Coords(cell)) end
  if endsAt then
    if now >= endsAt then L:Stop() return end
    timeText:SetText(string.format("%.1f", endsAt - now))
  end
end

local function ensureFrame()
  if frame then return frame end
  frame = CreateFrame("Frame", "NiniToolsLustFrame", UIParent)
  frame:SetFrameStrata("HIGH"); frame:SetMovable(true); frame:SetClampedToScreen(true); frame:EnableMouse(false); frame:Hide()
  moveBG = frame:CreateTexture(nil, "BACKGROUND"); moveBG:SetAllPoints(); moveBG:SetColorTexture(0.1, 0.12, 0.16, 0.65); moveBG:Hide()
  tex = frame:CreateTexture(nil, "ARTWORK"); tex:SetAllPoints(); tex:SetTexCoord(L.Coords(0))
  timeText = frame:CreateFontString(nil, "OVERLAY"); timeText:SetPoint("TOP", frame, "BOTTOM", 0, -4)
  applyLayout()
  timeText:SetTextColor(0.01, 1, 1)
  moveLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  moveLabel:SetPoint("BOTTOM", frame, "TOP", 0, 4); moveLabel:SetText("블러드 그림 · 끌어서 옮기기"); moveLabel:Hide()
  frame:SetScript("OnDragStart", function(self) if unlocked then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local cx, cy = self:GetCenter(); local ux, uy = UIParent:GetCenter()
    if cx and cy and ux and uy then
      local db = L:GetDB()
      db.x, db.y = math.floor(cx - ux + 0.5), math.floor(cy - uy + 0.5)
    end
    applyLayout()
  end)
  frame:SetScript("OnUpdate", onUpdate)
  return frame
end

-- ── 시작 · 멈춤 ──
local function stopSound()
  if soundHandle and type(StopSound) == "function" then pcall(StopSound, soundHandle, 500) end
  soundHandle = nil
end

local serial = 0
function L:Stop()
  serial = serial + 1
  stopSound()
  startedAt, endsAt, testing = nil, nil, false
  if frame then
    timeText:SetText("")
    if not unlocked then frame:Hide() end
  end
  if self.onChange then pcall(self.onChange) end
end

-- 음악이 실제로 시작됐을 때만 그림도 띄운다 (파일이 없는 사람 화면에 빈 네모가 뜨지 않게)
function L:Start(startTime, test)
  local now = GetTime()
  startTime = startTime or now
  if startTime + self.DURATION <= now then return false end
  self:Stop()
  local db = self:GetDB()
  local ok, will, handle = pcall(PlaySoundFile, self.MUSIC, db.channel)
  if not ok or secret(will) or not will then
    self.missing = true
    return false
  end
  self.missing = false
  soundHandle, startedAt, endsAt, testing = handle, startTime, startTime + self.DURATION, test and true or false
  if db.image then
    ensureFrame(); applyLayout()
    tex:SetTexture(self.IMAGE); lastCell = nil
    frame:Show()
  end
  -- 그림을 끈 경우에도 40초 뒤 정리
  local mine = serial
  C_Timer.After(endsAt - now + 0.1, function() if mine == serial then L:Stop() end end)
  if self.onChange then pcall(self.onChange) end
  return true
end

function L:Playing() return endsAt ~= nil end

function L:Test()
  if self:Playing() then self:Stop() return end
  if not self:Start(nil, true) then
    NT:Print("블러드 음악을 재생하지 못했습니다. Interface\\pedrolust 폴더에 pedrolust.mp3 가 있는지 보고, 파일을 새로 넣었다면 게임을 완전히 껐다 켜 주세요. (게임 소리가 꺼져 있어도 안 나옵니다)")
  end
end

-- ── 감지 ──
-- 반환: 디버프가 걸린 시각 (못 읽는 숫자면 true) · 없으면 nil
function L:ReadDebuff()
  local fn = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
  if type(fn) ~= "function" then return nil end
  for _, id in ipairs(self.DEBUFFS) do
    local ok, aura = pcall(fn, id)
    if ok and not secret(aura) and type(aura) == "table" then
      local exp, dur = num(aura.expirationTime), num(aura.duration)
      if exp and dur and exp > 0 and dur > 0 then return exp - dur end
      return true
    end
  end
end

local seen, scanned   -- seen = 지난번에 본 디버프가 걸린 시각(또는 true) · scanned = 한 번이라도 읽었음
function L:Check()
  local at = self:ReadDebuff()
  local before, first = seen, not scanned
  seen, scanned = at, true
  if not at or not self:GetDB().enabled then return end
  local now = GetTime()
  if at == true then
    -- 시각을 못 읽으면 「없다가 생김」 으로만 (접속 · /reload 첫 확인은 제외)
    if before == nil and not first then self:Start(now) end
    return
  end
  if now - at > FRESH then return end
  if type(before) == "number" and math.abs(before - at) < 1 then return end
  self:Start(at)
end

local queued = false
local function queueCheck()
  if queued then return end
  queued = true
  C_Timer.After(0.1, function() queued = false; L:Check() end)
end

-- ── 설정 화면용 ──
function L:SetEnabled(on) self:GetDB().enabled = on and true or false; if not on then self:Stop() end end
function L:SetImage(on)
  self:GetDB().image = on and true or false
  if not on and frame and not unlocked then frame:Hide() end
end
function L:SetSize(v) self:GetDB().size = math.max(80, math.min(400, math.floor((tonumber(v) or DEFAULT_SIZE) + 0.5))); applyLayout() end
function L:IsUnlocked() return unlocked end
function L:SetUnlocked(on)
  ensureFrame()
  unlocked = on and true or false
  frame:EnableMouse(unlocked)
  moveBG:SetShown(unlocked); moveLabel:SetShown(unlocked)
  if unlocked then
    applyLayout(); tex:SetTexture(self.IMAGE)
    frame:RegisterForDrag("LeftButton"); frame:Show()
  else
    frame:RegisterForDrag()
    if not (endsAt and self:GetDB().image) then frame:Hide() end
  end
end
function L:ResetPosition() local db = self:GetDB(); db.x, db.y = DEFAULT_X, DEFAULT_Y; applyLayout() end

local events = NT.EventDispatcher:CreateProxy("Media.Lust")
events:RegisterUnitEvent("UNIT_AURA", "player")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_DEAD")
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_DEAD" then if L:Playing() and not testing then L:Stop() end return end
  queueCheck()
end)
