-- NiniTools 2.19.0: 주운 아이템 값 (상점가 기준)
-- 골드 내역은 실제로 들어오고 나간 골드만 적는다. 여기서는 「주운 아이템을 상점에 팔면 얼마인지」 를 따로 쌓는다.
--   · 날짜 · 캐릭터 · 아이템별로 개수와 값만 저장 (90일) · 포에버 던전 기록이 켜져 있으면 그 판에도 같이 적음
--   · 골드 합계에는 더하지 않는다 (나중에 팔면 상점 판매로 또 잡혀서 두 번 세게 됨)
-- MoneyLooter 2.3.0 (Will0w7 · MIT) 아이디어 참고 · 코드 복사 없음. 다르게 한 것:
--   · 처음 보는 아이템은 정보가 올 때까지 기다렸다가 값을 채움 (그냥 버리지 않음)
--   · 시작 · 일시정지 타이머 없음 (사용자 12/31 「스톱워치는 필요 없을듯」)
local ADDON_NAME, NT = ...
NT = type(NT) == "table" and NT or _G.NiniTools
NT = _G.NiniTools or NT

local LV = {}
NT.LootValue = LV

LV.KEEP_DAYS = 90
LV.MAX_ITEMS = 300         -- 하루 · 캐릭터마다 종류 상한 (넘으면 「그 밖의 아이템」 한 줄)
LV.OTHER_ID = 0
local GRACE = 1.5          -- 우편 · 상점 · 거래 창을 닫은 직후 늦게 오는 줄도 안 셈
local RETRY = { 0.5, 2, 5, 15 }

local function plain(v)
  if v == nil or (type(issecretvalue) == "function" and issecretvalue(v)) then return nil end
  return v
end
local function nowGame() return type(GetTime) == "function" and GetTime() or 0 end

-- ── 저장 ──
local function store()
  local db = NT.GetGoldDB and NT:GetGoldDB() or _G.NiniGoldDB
  if type(db) ~= "table" then return nil end
  if type(db.loot) ~= "table" then db.loot = {} end
  return db.loot
end

local function add(bucket, id, link, n, v)
  local e = bucket[id]
  if not e then
    if id ~= LV.OTHER_ID then
      local kinds = 0
      for _ in pairs(bucket) do kinds = kinds + 1 end
      if kinds >= LV.MAX_ITEMS then return add(bucket, LV.OTHER_ID, nil, n, v) end
    end
    e = { n = 0, v = 0, link = link }
    bucket[id] = e
  end
  e.n = e.n + n
  e.v = e.v + v
  return e
end

function LV:Prune()
  local s = store()
  if not s then return end
  local keys = {}
  for k in pairs(s) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) > tostring(b) end)
  for i = self.KEEP_DAYS + 1, #keys do s[keys[i]] = nil end
end

-- ── 상점가 ── 아이템 정보가 아직 안 왔으면 nil
local function sellPrice(link)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(fn) ~= "function" then return 0 end
  local r = { pcall(fn, link) }
  if not r[1] or plain(r[2]) == nil then return nil end
  return tonumber(plain(r[12])) or 0
end

local function fillPrice(link, n, targets, try)
  local price = sellPrice(link)
  if price then
    if price > 0 then
      for _, e in ipairs(targets) do e.v = e.v + price * n end
      LV:Changed()
    end
    return
  end
  try = (try or 0) + 1
  local wait = RETRY[try]
  if not wait or not (C_Timer and C_Timer.After) then return end
  local id = tonumber(link:match("item:(%d+)"))
  if id and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then pcall(C_Item.RequestLoadItemDataByID, id) end
  C_Timer.After(wait, function() fillPrice(link, n, targets, try) end)
end

-- 화면 갱신은 한꺼번에 (광역 룻으로 여러 줄이 몰려도 한 번)
local queued = false
function LV:Changed()
  if queued then return end
  if not (C_Timer and C_Timer.After) then return end
  queued = true
  C_Timer.After(0.5, function()
    queued = false
    if NT.DungeonRun and NT.DungeonRun.PaintPanel then pcall(NT.DungeonRun.PaintPanel, NT.DungeonRun, false) end
    if type(_G.NiniTools_RefreshVisiblePage) == "function" then pcall(_G.NiniTools_RefreshVisiblePage) end
  end)
end

function LV:Record(link, n)
  link = plain(link)
  if type(link) ~= "string" then return false end
  local id = tonumber(link:match("item:(%d+)"))
  if not id then return false end
  n = math.max(1, math.floor(tonumber(n) or 1))
  local s = store()
  local char = NT.GoldCharKey and NT.GoldCharKey() or nil
  local targets = {}
  if s and char then
    local day = date("%Y-%m-%d")
    s[day] = s[day] or {}
    s[day][char] = s[day][char] or {}
    targets[#targets + 1] = add(s[day][char], id, link, n, 0)
  end
  local DR = NT.DungeonRun
  local run = DR and DR.IsEnabled and DR:IsEnabled() and DR.Inside and DR:Inside() and DR:Current() or nil
  if run then
    run.loot = type(run.loot) == "table" and run.loot or {}
    targets[#targets + 1] = add(run.loot, id, link, n, 0)
  end
  if #targets == 0 then return false end
  fillPrice(link, n, targets)
  self:Changed()
  return true
end

-- ── 조회 ── { id, link, n, v } 를 값이 큰 순서로 · 합계 개수 · 합계 값
local function sorted(map)
  local out, n, v = {}, 0, 0
  for id, e in pairs(map) do
    out[#out + 1] = { id = id, link = e.link, n = e.n, v = e.v }
    n, v = n + e.n, v + e.v
  end
  table.sort(out, function(a, b)
    if a.v ~= b.v then return a.v > b.v end
    if a.n ~= b.n then return a.n > b.n end
    return tostring(a.id) < tostring(b.id)
  end)
  return out, n, v
end

function LV:List(bucket)
  return sorted(type(bucket) == "table" and bucket or {})
end

function LV:Recent(days, char)
  local s = store()
  local map = {}
  days = math.max(1, math.min(self.KEEP_DAYS, tonumber(days) or 1))
  local t = date("*t", time())
  -- 정오 기준으로 빼서 서머타임 지역에서도 날짜가 안 밀림
  local cutoff = date("%Y-%m-%d", time({ year = t.year, month = t.month, day = t.day - (days - 1), hour = 12, min = 0, sec = 0 }))
  for day, chars in pairs(s or {}) do
    if tostring(day) >= cutoff and type(chars) == "table" then
      for key, bucket in pairs(chars) do
        if (not char or key == char) and type(bucket) == "table" then
          for id, e in pairs(bucket) do
            local m = map[id]
            if not m then m = { n = 0, v = 0, link = e.link }; map[id] = m end
            m.n, m.v, m.link = m.n + (tonumber(e.n) or 0), m.v + (tonumber(e.v) or 0), m.link or e.link
          end
        end
      end
    end
  end
  return sorted(map)
end

-- ── 던전 판 나누기 (포에버 날개) ── 마지막 입장 때 적어 둔 개수와의 차이만 새 판으로
function LV.CopyCounts(bucket)
  if type(bucket) ~= "table" or next(bucket) == nil then return nil end
  local out = {}
  for id, e in pairs(bucket) do out[id] = { n = e.n, v = e.v } end
  return out
end
function LV.SplitSince(bucket, mark)
  local before, after = {}, {}
  for id, e in pairs(type(bucket) == "table" and bucket or {}) do
    local m = type(mark) == "table" and mark[id] or nil
    local n0, v0 = m and m.n or 0, m and m.v or 0
    if n0 > 0 then before[id] = { n = n0, v = v0, link = e.link } end
    if e.n > n0 then after[id] = { n = e.n - n0, v = math.max(0, e.v - v0), link = e.link } end
  end
  return next(before) and before or nil, next(after) and after or nil
end

-- ── 채팅 줄 읽기 ── 내가 주운 것만 (제작 · 환불 · 남의 것은 뺌)
local patterns
local function toPattern(fmt)
  if type(fmt) ~= "string" or fmt == "" then return nil end
  local out = fmt:gsub("%%%d*%$?s", "\1"):gsub("%%%d*%$?d", "\2")
  out = out:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
  out = out:gsub("\1", "(.+)"):gsub("\2", "(%%d+)")
  return "^" .. out .. "$"
end
local function buildPatterns()
  patterns = {}
  for _, name in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE",
    "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_BONUS_ROLL_SELF" }) do
    local p = toPattern(_G[name])
    if p then patterns[#patterns + 1] = p end
  end
end
function LV:Parse(message)
  message = plain(message)
  if type(message) ~= "string" then return nil end
  if not patterns then buildPatterns() end
  for _, p in ipairs(patterns) do
    local link, n = message:match(p)
    if link then
      if not link:find("|Hitem:", 1, true) then return nil end
      return link, tonumber(n) or 1
    end
  end
end

-- ── 세지 않는 동안 ── 상점 · 우편 · 경매장 · 은행 · 거래 창
local open, closedAt = {}, -99
local PAUSE = {}
do
  local T = Enum and Enum.PlayerInteractionType
  for _, k in ipairs({ "TradePartner", "Merchant", "Vendor", "MailInfo", "Auctioneer", "BlackMarketAuctioneer", "Banker", "CharacterBanker",
    "AccountBanker", "GuildBanker", "VoidStorageBanker", "ProfessionsCraftingOrder", "ProfessionsCustomerOrder", "ItemInteraction", "ItemUpgrade",
    "PerksProgramVendor", "RewardsShop" }) do
    if type(T) == "table" and T[k] ~= nil then PAUSE[T[k]] = true end
  end
end
function LV:Paused() return next(open) ~= nil or nowGame() - closedAt < GRACE end
local function setOpen(key, on)
  if on then open[key] = true elseif open[key] then open[key] = nil; closedAt = nowGame() end
end

local EVENTS = {
  MERCHANT_SHOW = { "merchant", true }, MERCHANT_CLOSED = { "merchant", false },
  MAIL_SHOW = { "mail", true }, MAIL_CLOSED = { "mail", false },
  AUCTION_HOUSE_SHOW = { "auction", true }, AUCTION_HOUSE_CLOSED = { "auction", false },
  BANKFRAME_OPENED = { "bank", true }, BANKFRAME_CLOSED = { "bank", false },
  TRADE_SHOW = { "trade", true }, TRADE_CLOSED = { "trade", false },
}

function LV:OnEvent(event, a)
  local w = EVENTS[event]
  if w then setOpen(w[1], w[2])
  elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
    a = plain(a); if a ~= nil and PAUSE[a] then setOpen("i" .. tostring(a), true) end
  elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
    a = plain(a); if a ~= nil and PAUSE[a] then setOpen("i" .. tostring(a), false) end
  elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_DISABLED" then
    open = {}   -- 닫힘 이벤트가 안 온 창이 있어도 지역 이동 · 전투 시작이면 다시 셈
  elseif event == "PLAYER_LOGIN" then
    self:Prune()
  elseif event == "CHAT_MSG_LOOT" then
    if self:Paused() then return end
    local link, n = self:Parse(a)
    if link then self:Record(link, n) end
  end
end

local frame = NT.EventDispatcher:CreateProxy("Gold.LootValue")
for ev in pairs(EVENTS) do pcall(frame.RegisterEvent, frame, ev) end
for _, ev in ipairs({ "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
  "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_LOGIN", "CHAT_MSG_LOOT" }) do pcall(frame.RegisterEvent, frame, ev) end
frame:SetScript("OnEvent", function(_, event, ...) LV:OnEvent(event, ...) end)
