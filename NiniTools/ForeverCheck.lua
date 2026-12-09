-- NiniTools 2.12.0: 포에버용 짧은 자가진단 (/nini check · 홈의 「자가진단」 버튼)
-- 본섭 Diagnostics.lua 는 BigWigs · EXBoss · NSRT 등 본섭 연동을 보므로 포에버에는 넣지 않고, 포에버에 있는 기능만 본다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools
if NT.Diagnostics then return end   -- 본섭 진단이 있으면 그걸 씀

local D = {}
NT.Diagnostics = D

local function onoff(v) return v and "켜짐" or "꺼짐" end

function D:Lines()
  local lines, warn = {}, 0
  local function add(s) lines[#lines + 1] = s end
  add(string.format("자가진단 (포에버)  v%s", tostring(NT.VERSION or "?")))

  local ED = NT.EventDispatcher
  local ds = ED and ED.GetStats and ED:GetStats()
  if ds then
    add(string.format("이벤트 · Native %d · Subs %d · Proxy %d · 기능 오류 %d · 등록 실패 %d · 복구 %d · 포기 %d · 지금 미등록 %d",
      ds.nativeEvents or 0, ds.subscriptions or 0, ds.proxyCount or 0, ds.callbackErrors or 0,
      ds.registerFailures or 0, ds.registerRecovered or 0, ds.registerGaveUp or 0, ds.failedEvents or 0))
    if (ds.callbackErrors or 0) > 0 then warn = warn + 1 end
    if (ds.failedEvents or 0) > 0 then warn = warn + 1 end
  else
    add("이벤트 분배기 없음"); warn = warn + 1
  end

  local FM = NT.ForeverMacros
  if FM and FM.GetDB then
    local db = FM:GetDB()
    local MO = NT.MacroOwner
    local key = MO and MO.CharKey and MO.CharKey()
    local saved = key and type(db.charMarker) == "table" and db.charMarker[key]
    local name = FM.MARKER_NAMES and FM.MARKER_NAMES[tonumber(db.marker) or 0] or tostring(db.marker)
    add(string.format("주시 · 차단 매크로 %s · 이 캐릭터 징표 %s%s", onoff(db.enabled ~= false), tostring(name),
      saved and " (캐릭터별 저장됨)" or " (아직 이 캐릭터 기록 없음)"))
    local ok, st = pcall(FM.Status, FM)
    if ok and st then
      add("  " .. tostring(st))
      if tostring(st):find("멈춤") or tostring(st):find("못 읽음") then warn = warn + 1 end
    end
  end

  local LW = NT.LFGWhisper
  if LW and LW.IsEnabled then
    add(string.format("파티 찾기 귓 %s · 버튼 %s", onoff(LW:IsEnabled()),
      LW.anchorInfo or "아직 안 만듦 (파티 찾기 창을 열면 만듦)"))
  end

  local DR = NT.DungeonRun
  if DR and DR.IsEnabled then
    local cur = DR.Current and DR:Current()
    add(string.format("던전 기록 %s · %s", onoff(DR:IsEnabled()),
      type(cur) == "table" and ("기록 중: " .. tostring(cur.name or "?")) or "기록 중인 판 없음"))
  end

  local upd = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or _G.UpdateAddOnMemoryUsage
  local get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or _G.GetAddOnMemoryUsage
  if type(upd) == "function" and type(get) == "function" then
    pcall(upd)
    local ok, kb = pcall(get, ADDON_NAME or "NiniTools")
    if ok and type(kb) == "number" then add(string.format("메모리 %.1f KB", kb)) end
  end
  add(string.format("진단 경고 %d", warn))
  return lines, warn
end

function D:Run(arg)
  local lines = self:Lines()
  for _, s in ipairs(lines) do NT:Print(s) end
  if arg == "copy" then NT:Print("포에버에서는 복사 창이 없어요 · 채팅 결과를 스크린샷으로 보내 주세요.") end
end
