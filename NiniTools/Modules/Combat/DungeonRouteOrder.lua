-- NiniTools 2.12.0: 던전 보스를 「실제로 도는 순서」 로 다시 세움 (손으로 고치는 표)
-- DungeonBossData.lua 는 자동 생성 표라 전투 번호 순서 · 이 파일이 그 뒤에 읽혀서 순서만 바꿈.
-- 순서는 공개 공략(Icy Veins · almarsguides 등)을 보고 정함. 표에 적은 NPC 는 그 순서로 앞에, 안 적은 보스는 원래 순서대로 뒤에.
-- 잡은 보스 체크는 순서와 상관없음 · 바뀌는 건 「다음」 안내와 줄 순서뿐.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools

NT.DungeonRouteOrder = {
  -- 줄파락 (209): 안투술 → 순교자 데카 → 의술사 줌라 → 계단 이벤트(네크룸 · 세즈지즈) → 벨라타 → 가즈릴라 → 우코르즈
  --   벨라타 · 가즈릴라(연못)는 계단 이벤트 앞뒤 어디든 가능 · 우코르즈는 계단 이벤트 뒤 길이 열려야 감
  [209] = { 8127, 7272, 7271, 7796, 7275, 7795, 7273, 7267 },
}

local function reorder(def, route)
  if type(def) ~= "table" or type(def.bosses) ~= "table" then return end
  local rank = {}
  for i, npc in ipairs(route) do rank[npc] = i end
  local listed, rest = {}, {}
  for _, e in ipairs(def.bosses) do
    if rank[e[1]] then listed[#listed + 1] = e else rest[#rest + 1] = e end
  end
  table.sort(listed, function(a, b) return rank[a[1]] < rank[b[1]] end)
  for _, e in ipairs(rest) do listed[#listed + 1] = e end
  def.bosses = listed
end

if type(NT.DungeonBossData) == "table" then
  for mapID, route in pairs(NT.DungeonRouteOrder) do reorder(NT.DungeonBossData[mapID], route) end
end
