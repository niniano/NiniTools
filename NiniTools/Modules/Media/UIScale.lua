-- NiniTools 2.18.1: 「포에버 UI 배율 자동」(2.8.12) 은 없앴음 (사용자 12/31).
-- 이 파일은 그 기능을 켜 뒀던 사람의 와우 배율을 켜기 전 값으로 한 번 되돌리기만 한다. 켠 적 없으면 아무것도 안 함.
-- NiniTools_Camelot.toc 에만 들어간다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools

local f = CreateFrame("Frame")

local function restore()
  local main = NT:GetDB()
  local db = type(main.modules) == "table" and main.modules.uiScale or nil
  if type(db) ~= "table" or (db.enabled ~= true and type(db.prev) ~= "table") then return true end
  if InCombatLockdown and InCombatLockdown() then return false end
  local prev = db.prev
  db.enabled, db.prev = false, nil
  if type(prev) ~= "table" or not SetCVar then return true end
  if prev.scale ~= nil then pcall(SetCVar, "uiScale", prev.scale) end
  if prev.use ~= nil then pcall(SetCVar, "useUiScale", prev.use) end
  if NT.Print then NT:Print("「UI 배율 자동」 기능이 없어져서 UI 배율을 켜기 전 값으로 되돌렸어요.") end
  return true
end

f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self)
  if restore() then self:UnregisterAllEvents() else self:RegisterEvent("PLAYER_REGEN_ENABLED") end
end)
