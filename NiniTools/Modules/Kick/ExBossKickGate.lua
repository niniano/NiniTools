local ADDON_NAME, NT = ...
-- NiniTools 2.17.2 · EXBoss 쓰레기 시전 「Kick」 소리를 주시가 있을 때는 NiniKick 순번에 맡김
--
-- Naowh EXBoss 프로필은 차단해야 하는 쓰레기 시전마다 「Kick -Naowh」(NiniTools 가 LSM 에 등록한 Kick.ogg) 를
-- 울린다. 이건 어느 몹이 시전하든, 내 차례든 아니든 난다.
--   · 2.18.1: 내가 맡은 주시 몹이 있으면 다른 몹 시전까지 그 소리는 끄고, NiniKick 이 내 순번(또는 백업)일 때만 낸다.
--   · 주시가 없거나 담당이 아닌 주시면 EXBoss 소리는 그대로.
-- EXBoss 파일은 건드리지 않고, 실행 중에 소리 내는 함수 두 개만 감싼다. EXBoss 구조가 바뀌어 함수가 없으면 아무것도 안 함.

local RDE = _G.NiniKick
if type(RDE) ~= "table" then return end

local M = { installed = false, muted = 0, passed = 0, lastReason = "설치 전" }
RDE.ExBossKickGate = M

local KICK_LABELS = { ["打断"] = true, ["interrupt"] = true, ["kick"] = true, ["차단"] = true }

local function lower(v) return tostring(v or ""):lower() end

-- EXBoss 쓰레기 시전 음성 설정(voice1)이 「차단」 소리인지
function M.IsKickTrigger(cfg)
  if type(cfg) ~= "table" then return false end
  if KICK_LABELS[lower(cfg.label)] or KICK_LABELS[tostring(cfg.label or "")] then return true end
  local source = lower(cfg.sourceType)
  if source == "lsm" then return lower(cfg.customLSM):find("kick", 1, true) ~= nil end
  if source == "file" then return lower(cfg.customPath):find("kick", 1, true) ~= nil end
  if source == "tts" then
    local t = lower(cfg.ttsText)
    return t:find("kick", 1, true) ~= nil or t:find("interrupt", 1, true) ~= nil or t:find("차단", 1, true) ~= nil
  end
  return false
end

local currentSpellID = nil

-- 어떤 주문의 시전 시작 음성인지 (/nk debug · 최근 판단 기록에 표시용). 없어도 동작은 함.
-- EXBoss 가 스케줄러를 늦게 만들 수 있어서 소리를 처음 낼 때 다시 시도.
function M.WrapScheduler()
  if M.schedulerWrapped then return true end
  local ex = _G.ExBoss
  local scheduler = type(ex) == "table" and type(ex.Timeline) == "table" and ex.Timeline.Scheduler or nil
  if type(scheduler) ~= "table" or type(scheduler.PlayTrashObservedCastStartVoice) ~= "function" then return false end
  local originalPlay = scheduler.PlayTrashObservedCastStartVoice
  local function finish(...) currentSpellID = nil; return ... end
  scheduler.PlayTrashObservedCastStartVoice = function(self, runtime, spellID, ...)
    currentSpellID = spellID
    return finish(originalPlay(self, runtime, spellID, ...))
  end
  M.schedulerWrapped = true
  return true
end

function M.Install()
  if M.installed then return true end
  local ex = _G.ExBoss
  local engine = type(ex) == "table" and type(ex.Voice) == "table" and ex.Voice.Engine or nil
  if type(engine) ~= "table" or type(engine.TryPlayStandaloneSound) ~= "function" then
    M.lastReason = "EXBoss 음성 엔진 없음"
    return false
  end
  M.WrapScheduler()
  local originalTry = engine.TryPlayStandaloneSound
  engine.TryPlayStandaloneSound = function(self, triggerCfg, throttleKey, ...)
    if not M.schedulerWrapped then M.WrapScheduler() end
    if type(throttleKey) == "string" and throttleKey:find("trash-cast:", 1, true) == 1 and M.IsKickTrigger(triggerCfg)
      and type(RDE.ShouldMuteExternalKick) == "function" then
      local ok, mute, why = pcall(RDE.ShouldMuteExternalKick, currentSpellID)
      -- 2.18.0: 최근 판단 20개 (확인용 · /dump NiniKick.ExBossKickGate.log)
      M.log = M.log or {}
      table.insert(M.log, { t = GetTime and GetTime() or 0, spell = tonumber(currentSpellID), mute = ok and mute or false, why = ok and tostring(why or "") or "error" })
      if #M.log > 20 then table.remove(M.log, 1) end
      if RDE.DebugPrint then
        RDE.DebugPrint("EXBoss Kick 소리 " .. ((ok and mute) and "끔 (NiniKick 순번에 맡김)" or "그대로") .. " · " .. tostring(ok and why or "판단 오류")
          .. (currentSpellID and (" · 주문 " .. tostring(currentSpellID)) or ""))
      end
      if ok and mute then
        M.muted = M.muted + 1
        M.lastReason = "주시 있음 · NiniKick 순번에 맡김"
        -- 「낸 것」으로 돌려줌: EXBoss 가 같은 시전에 다시 시도하지 않고(시전이 끝난 뒤 늦게 울리는 것 방지),
        -- 시전 음성 이벤트도 그대로 나가서 그 이벤트를 쓰는 기능(도적 광역 생존기 알림)은 예전처럼 돈다.
        return true
      end
      M.passed = M.passed + 1
      M.lastReason = ok and tostring(why or "") or "판단 오류"
    end
    return originalTry(self, triggerCfg, throttleKey, ...)
  end
  M.installed = true
  M.lastReason = "설치됨"
  return true
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event, name)
  if event == "ADDON_LOADED" and name ~= "EXBoss" then return end
  if M.Install() then self:UnregisterAllEvents() end
end)
