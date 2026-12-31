local ADDON_NAME = ...
local VERSION = _G.NiniTools.VERSION

local frame = _G.NiniTools.EventDispatcher:CreateProxy("Gold")
local db
local charKey
local lastMoney = 0
local ready = false
local minimapButton

local state = {
  merchant = false,
  auction = false,
  mail = false,
  repairPending = false,
  mailSnapshot = {},
  pendingMail = {},
  hints = {},                                   -- 2.17.0: 퀘스트 보상처럼 골드보다 먼저 알 수 있는 거래
  buyback = {},                                 -- 2.17.0: 상점 재매입 목록 (판 물건 찾기)
  pendingVendor = { vendor_in = {}, vendor_out = {} },
  questOffer = nil,
  trade = {
    active = false,
    partner = nil,
    given = 0,
    received = 0,
    recentUntil = 0,
  },
}

local function isSecret(v)
  return type(issecretvalue) == "function" and issecretvalue(v)
end

local function safeString(v)
  if v == nil or isSecret(v) then return nil end
  if type(v) ~= "string" then return tostring(v) end
  return v
end

local function safeNumber(v)
  if v == nil or isSecret(v) then return nil end
  if type(v) == "number" then return v end
  return tonumber(v)
end

local function nowTime()
  if type(GetServerTime) == "function" then
    local v = safeNumber(GetServerTime())
    if v then return v end
  end
  return time()
end

local function dayKey(ts)
  return date("%Y-%m-%d", ts or nowTime())
end

local function monthKey(ts)
  return date("%Y-%m", ts or nowTime())
end

local function comma(n)
  n = math.floor(math.abs(tonumber(n) or 0))
  local s = tostring(n)
  local out = s
  while true do
    local changed
    out, changed = out:gsub("^(%-?%d+)(%d%d%d)", "%1,%2")
    if changed == 0 then break end
  end
  return out
end

local function moneyText(copper, short)
  copper = math.floor(math.abs(tonumber(copper) or 0))
  local g = math.floor(copper / 10000)
  local s = math.floor((copper % 10000) / 100)
  local c = copper % 100
  if short then
    if g > 0 then return comma(g) .. "골" end
    if s > 0 then return s .. "실" end
    return c .. "코"
  end
  if g > 0 then return string.format("%s골 %02d실 %02d코", comma(g), s, c) end
  if s > 0 then return string.format("%d실 %02d코", s, c) end
  return c .. "코"
end

local function signedMoney(copper)
  copper = tonumber(copper) or 0
  local sign = copper > 0 and "+" or (copper < 0 and "-" or "")
  return sign .. moneyText(copper, true)
end


local function newSummaryBucket()
  return {
    income = 0, expense = 0, repair = 0, net = 0,
    tradeIn = 0, tradeOut = 0,
    byChar = {},
  }
end

local function accumulateSummary(bucket, amount, kind, char)
  if not bucket then return end
  amount = tonumber(amount) or 0
  if amount > 0 then
    bucket.income = (bucket.income or 0) + amount
  elseif amount < 0 then
    bucket.expense = (bucket.expense or 0) + math.abs(amount)
  end
  bucket.net = (bucket.net or 0) + amount
  if kind == "repair" then bucket.repair = (bucket.repair or 0) + math.abs(amount) end
  if kind == "trade_in" then bucket.tradeIn = (bucket.tradeIn or 0) + math.max(amount, 0) end
  if kind == "trade_out" then bucket.tradeOut = (bucket.tradeOut or 0) + math.abs(math.min(amount, 0)) end

  char = char or "?"
  bucket.byChar = bucket.byChar or {}
  local c = bucket.byChar[char]
  if not c then
    c = { income = 0, expense = 0, repair = 0, net = 0 }
    bucket.byChar[char] = c
  end
  if amount > 0 then c.income = (c.income or 0) + amount
  elseif amount < 0 then c.expense = (c.expense or 0) + math.abs(amount) end
  c.net = (c.net or 0) + amount
  if kind == "repair" then c.repair = (c.repair or 0) + math.abs(amount) end
end

local function rebuildSummaries()
  db.stats = { lifetime = newSummaryBucket(), months = {} }
  for day, d in pairs(db.days or {}) do
    for _, e in ipairs(d.entries or {}) do
      local ts = tonumber(e.t)
      local mk = ts and monthKey(ts) or tostring(day):sub(1, 7)
      db.stats.months[mk] = db.stats.months[mk] or newSummaryBucket()
      accumulateSummary(db.stats.lifetime, e.amount, e.kind, e.char)
      accumulateSummary(db.stats.months[mk], e.amount, e.kind, e.char)
    end
  end
end

local function initDB()
  if _G.NiniTools then _G.NiniTools:BindModuleDB() end
  NiniGoldDB = NiniGoldDB or {}
  db = NiniGoldDB
  db.characters = db.characters or {}
  db.days = db.days or {}
  db.settings = db.settings or {}
  if db.settings.minimapAngle == nil then db.settings.minimapAngle = 220 end
  if db.settings.minimapHide == nil then db.settings.minimapHide = false end

  if not db.stats or not db.stats.lifetime or not db.stats.months or (tonumber(db.version) or 0) < 2 then
    rebuildSummaries()
  end
  db.version = 2
end

-- 2.8.17: 포에버가 11/20 부터 접속 때 서버 이름을 빈 값("")으로 줘서 같은 캐릭터가 "-니니" 로 따로 쌓였다.
--   빈 서버 이름은 없는 것으로 보고, 같은 이름의 캐릭터가 하나뿐이면 그 기록을 이어 쓴다.
local function realmName()
  local r = safeString(GetRealmName())
  if r and r ~= "" then return r end
  r = type(GetNormalizedRealmName) == "function" and safeString(GetNormalizedRealmName()) or nil
  if r and r ~= "" then return r end
  return nil
end

local function knownRealmFor(name)
  if not (db and db.characters and name) then return nil end
  local found
  for key, rec in pairs(db.characters) do
    local realm = type(rec) == "table" and safeString(rec.realm) or nil
    if type(rec) == "table" and rec.name == name and realm and realm ~= "" and key == realm .. "-" .. name then
      if found and found ~= realm then return nil end   -- 같은 이름이 여러 서버에 있으면 고르지 않음
      found = realm
    end
  end
  return found
end

local function currentCharacterKey()
  local name = safeString(UnitName("player")) or "Unknown"
  local realm = realmName() or knownRealmFor(name) or "Unknown"
  return realm .. "-" .. name
end
if type(_G.NiniTools) == "table" then   -- 2.19.0: 주운 아이템 값(LootValue.lua)도 같은 캐릭터 키를 씀
  _G.NiniTools.GoldCharKey = function() return charKey or currentCharacterKey() end
end

-- 빈 서버 이름으로 생긴 "-이름" 기록을 진짜 키로 합친다 (거래 내역은 그대로 옮기고 지우지 않음).
--   합친 원래 기록은 db.mergedKeys 에 남겨 둔다.
local function mergeBlankRealm(name, intoKey)
  if not (db and name and intoKey) or intoKey:sub(1, 1) == "-" or intoKey:match("^Unknown%-") then return end
  local blank = "-" .. name
  local old = db.characters[blank]
  local moved = 0
  for _, d in pairs(db.days or {}) do
    for _, e in ipairs(type(d) == "table" and d.entries or {}) do
      if e.char == blank then e.char = intoKey; moved = moved + 1 end
    end
  end
  if type(old) ~= "table" and moved == 0 then return end
  local cur = db.characters[intoKey] or {}
  if type(old) == "table" and (tonumber(old.lastSeen) or 0) > (tonumber(cur.lastSeen) or 0) then
    cur.gold, cur.goldVerified, cur.lastSeen = old.gold, old.goldVerified, old.lastSeen
  end
  cur.name = cur.name or name
  db.characters[intoKey] = cur
  db.characters[blank] = nil
  db.mergedKeys = type(db.mergedKeys) == "table" and db.mergedKeys or {}
  db.mergedKeys[blank] = { into = intoKey, at = nowTime(), entries = moved, record = old }
  local NT = _G.NiniTools
  local ndb = type(NT) == "table" and NT.GetDB and NT:GetDB()
  if type(ndb) == "table" and type(ndb.goldBackup) == "table" and ndb.goldBackup[blank] then
    ndb.goldBackupMerged = type(ndb.goldBackupMerged) == "table" and ndb.goldBackupMerged or {}
    ndb.goldBackupMerged[blank] = ndb.goldBackup[blank]
    ndb.goldBackup[blank] = nil
  end
  -- 2.18.1: 합계는 다시 세지 않고 캐릭터 몫만 옮긴다. 거래 내역은 90일치만 남아서, 다시 세면 그 전 누적이 사라졌음.
  local function moveShare(bucket)
    local by = type(bucket) == "table" and type(bucket.byChar) == "table" and bucket.byChar or nil
    local from = by and by[blank]
    if type(from) ~= "table" then return end
    local to = type(by[intoKey]) == "table" and by[intoKey] or {}
    for k, v in pairs(from) do
      if type(v) == "number" then to[k] = (tonumber(to[k]) or 0) + v end
    end
    by[intoKey], by[blank] = to, nil
  end
  local stats = type(db.stats) == "table" and db.stats or {}
  moveShare(stats.lifetime)
  for _, bucket in pairs(type(stats.months) == "table" and stats.months or {}) do moveShare(bucket) end
end

local function shortCharacterName(key)
  if not key then return "?" end
  local name = key:match("^[^-]+%-(.+)$")
  return name or key
end

local function ensureCharacter(captureMoney)
  if not db then return end
  charKey = charKey or currentCharacterKey()
  local rec = db.characters[charKey] or {}
  rec.name = safeString(UnitName("player")) or shortCharacterName(charKey)
  rec.realm = realmName() or charKey:match("^(.-)%-[^-]+$") or rec.realm or ""
  if rec.realm == "Unknown" then rec.realm = "" end
  rec.class = safeString(select(2, UnitClass("player")))

  if captureMoney ~= false then
    local money = safeNumber(GetMoney())
    if money ~= nil then rec.gold = money end
  end

  if rec.gold == nil then rec.gold = 0 end
  rec.lastSeen = nowTime()
  db.characters[charKey] = rec
end

local function notifyGoldChanged()
  if type(_G.NiniTools_GoldSnapshotChanged) == "function" then
    pcall(_G.NiniTools_GoldSnapshotChanged)
  end
end

local function syncInitialMoney()
  if not db then return false end
  charKey = charKey or currentCharacterKey()
  ensureCharacter(false)

  local current = safeNumber(GetMoney())
  if current == nil then return false end

  db.characters[charKey].gold = current
  db.characters[charKey].goldVerified = true
  db.characters[charKey].lastSeen = nowTime()
  lastMoney = current
  ready = true
  notifyGoldChanged()
  return true
end

local function ensureDay(key)
  key = key or dayKey()
  db.days[key] = db.days[key] or { entries = {} }
  db.days[key].entries = db.days[key].entries or {}
  return db.days[key]
end

local function pruneOldDays()
  local keys = {}
  for k in pairs(db.days) do keys[#keys + 1] = k end
  table.sort(keys, function(a,b) return a > b end)
  for i = 91, #keys do db.days[keys[i]] = nil end
end

-- ── 2.17.0: 거래 상세 (GoldNote 방식 참고 · 코드 복사 없음) ──
-- 상점: 판 물건은 재매입 목록이 늘어난 것, 산 물건은 BuyMerchantItem 후크로 품목 · 수량 · 금액을 잡아
-- 이번 방문 줄(상점 · n건)에 붙인다. 금액끼리 맞추지 않고 방문 줄에 붙여서 같은 금액이 겹쳐도 안 꼬임.
local VENDOR_ITEMS_MAX = 30
local HINT_TTL = 10

local function vendorDetail(e)
  local items = type(e.items) == "table" and e.items or nil
  if items and #items > 0 then
    local first = items[1]
    local n = tonumber(first.n) or 1
    local text = tostring(first.name or "?") .. (n > 1 and (" ×" .. n) or "")
    local more = #items - 1 + (tonumber(e.itemsMore) or 0)
    if more > 0 then text = text .. " 외 " .. more .. "종" end
    return "상점 · " .. text
  end
  local n = tonumber(e.n) or 1
  return n > 1 and ("상점 · " .. n .. "건") or "상점"
end

local function addVendorItem(e, it)
  e.items = type(e.items) == "table" and e.items or {}
  for _, x in ipairs(e.items) do
    if x.name == it.name then
      x.n = (tonumber(x.n) or 0) + (tonumber(it.n) or 1)
      x.money = (tonumber(x.money) or 0) + (tonumber(it.money) or 0)
      return
    end
  end
  if #e.items >= VENDOR_ITEMS_MAX then e.itemsMore = (tonumber(e.itemsMore) or 0) + 1; return end
  e.items[#e.items + 1] = { name = it.name, link = it.link, n = tonumber(it.n) or 1, money = tonumber(it.money) or 0 }
end

local function drainPendingVendor(e, kind)
  local q = state.pendingVendor[kind]
  if not q or #q == 0 then return end
  for _, it in ipairs(q) do addVendorItem(e, it) end
  wipe(q)
end

local function recordEntry(amount, kind, who, detail, extra)
  if not db or not charKey or not amount or amount == 0 then return end
  local d = ensureDay()
  local ts = nowTime()
  -- 2.8.9: 상점 한 번 열고 닫는 동안의 판매(또는 구매)는 한 줄로 묶는다 (합계 · n건).
  -- 물건 7개를 팔면 「상점 판매」가 7줄 쌓이던 것 → 「상점 · 7건」 한 줄.
  local last = d.entries[#d.entries]
  local merged = false
  if (kind == "vendor_in" or kind == "vendor_out") and state.merchant and state.merchantVisit
    and last and last.kind == kind and last.char == charKey and last.visit == state.merchantVisit then
    last.amount = (tonumber(last.amount) or 0) + amount
    last.n = (tonumber(last.n) or 1) + 1
    last.t = ts
    drainPendingVendor(last, kind)
    last.detail = vendorDetail(last)
    merged = true
  end
  local entry = last
  if not merged then
    entry = {
      t = ts,
      char = charKey,
      amount = amount,
      kind = kind,
      who = safeString(who),
      detail = safeString(detail),
      visit = ((kind == "vendor_in" or kind == "vendor_out") and state.merchant and state.merchantVisit) or nil,
    }
    if type(extra) == "table" then
      for k, v in pairs(extra) do if entry[k] == nil and v ~= nil then entry[k] = v end end
    end
    if entry.visit then
      drainPendingVendor(entry, kind)
      entry.detail = vendorDetail(entry)
    end
    d.entries[#d.entries + 1] = entry
  end

  db.stats = db.stats or { lifetime = newSummaryBucket(), months = {} }
  db.stats.lifetime = db.stats.lifetime or newSummaryBucket()
  db.stats.months = db.stats.months or {}
  local mk = monthKey(ts)
  db.stats.months[mk] = db.stats.months[mk] or newSummaryBucket()
  accumulateSummary(db.stats.lifetime, amount, kind, charKey)
  accumulateSummary(db.stats.months[mk], amount, kind, charKey)

  if #d.entries > 1000 then table.remove(d.entries, 1) end
  return entry
end

-- 상점 품목을 이번 방문 줄에 붙임. 마지막 줄이 이번 방문의 같은 종류면 거기에, 아니면 골드가 들어올 때 붙도록 대기.
local function noteVendorItem(kind, it)
  if not it or not it.name or not db or not charKey then return end
  local d = db.days and db.days[dayKey()]
  local last = d and d.entries and d.entries[#d.entries]
  if last and last.kind == kind and last.char == charKey and state.merchantVisit and last.visit == state.merchantVisit then
    addVendorItem(last, it)
    last.detail = vendorDetail(last)
  else
    local q = state.pendingVendor[kind]
    q[#q + 1] = it
  end
end

-- 상점을 닫을 때 아직 못 붙인 품목은 이번 방문의 같은 종류 줄 아무 데나 (없으면 버림)
local function flushPendingVendor()
  for kind, q in pairs(state.pendingVendor) do
    if #q > 0 and db and charKey and state.merchantVisit then
      local d = db.days and db.days[dayKey()]
      local list = d and d.entries or {}
      for i = #list, math.max(1, #list - 30), -1 do
        local e = list[i]
        if e.kind == kind and e.char == charKey and e.visit == state.merchantVisit then
          drainPendingVendor(e, kind)
          e.detail = vendorDetail(e)
          break
        end
      end
    end
    wipe(q)
  end
end

local function readBuyback()
  local out = {}
  local n = safeNumber(type(GetNumBuybackItems) == "function" and GetNumBuybackItems() or 0) or 0
  for i = 1, n do
    local name, _, price, qty = GetBuybackItemInfo(i)
    name, price, qty = safeString(name), safeNumber(price), safeNumber(qty)
    if name and price and price > 0 then
      local link = type(GetBuybackItemLink) == "function" and safeString(GetBuybackItemLink(i)) or nil
      local key = (link or name) .. ":" .. price .. ":" .. (qty or 1)
      local slot = out[key]
      if not slot then
        slot = { name = name, link = link, n = (qty and qty > 0) and qty or 1, money = price, count = 0 }
        out[key] = slot
      end
      slot.count = slot.count + 1
    end
  end
  return out
end

-- record=true: 지난번보다 늘어난 재매입 칸 = 방금 판 물건
local function scanBuyback(record)
  local ok, fresh = pcall(readBuyback)
  if not ok or type(fresh) ~= "table" then return end
  if record then
    for key, slot in pairs(fresh) do
      local before = state.buyback[key] and state.buyback[key].count or 0
      for _ = 1, slot.count - before do
        noteVendorItem("vendor_in", { name = slot.name, link = slot.link, n = slot.n, money = slot.money })
      end
    end
  end
  state.buyback = fresh
end

local function merchantItem(index)
  if C_MerchantFrame and type(C_MerchantFrame.GetItemInfo) == "function" then
    local ok, info = pcall(C_MerchantFrame.GetItemInfo, index)
    if ok and type(info) == "table" then
      return safeString(info.name), safeNumber(info.price), safeNumber(info.stackCount)
    end
  end
  if type(GetMerchantItemInfo) == "function" then
    local ok, name, _, price, stack = pcall(GetMerchantItemInfo, index)
    if ok then return safeString(name), safeNumber(price), safeNumber(stack) end
  end
end

local function onBuyMerchantItem(index, qty)
  if not state.merchant then return end
  index = safeNumber(index)
  if not index then return end
  local name, price, stack = merchantItem(index)
  if not name or not price or price <= 0 then return end   -- 골드 말고 다른 화폐만 쓰는 물건은 뺌
  stack = (stack and stack > 0) and stack or 1
  qty = safeNumber(qty)
  qty = (qty and qty > 0) and qty or stack
  local link = type(GetMerchantItemLink) == "function" and safeString(GetMerchantItemLink(index)) or nil
  noteVendorItem("vendor_out", { name = name, link = link, n = qty, money = math.floor(price * qty / stack + 0.5) })
end

-- ── 2.17.0: 퀘스트 보상 골드 ──
-- 보상 창에서 금액 · 제목을 읽어 두고(QUEST_COMPLETE → GetQuestReward), 골드가 들어오면 같은 금액으로 맞춰 「퀘스트」.
-- 골드가 먼저 들어와 「기타 수입」으로 적혔으면 QUEST_TURNED_IN 때 10초 안의 같은 금액 줄을 퀘스트로 바꿈.
local function dropStaleHints()
  local now = GetTime()
  for i = #state.hints, 1, -1 do
    if now - (state.hints[i].at or 0) > HINT_TTL then table.remove(state.hints, i) end
  end
end

local function takeHint(amount)
  dropStaleHints()
  for i, h in ipairs(state.hints) do
    if h.amount == amount then return table.remove(state.hints, i) end
  end
end

local function questTitle(questID)
  questID = safeNumber(questID)
  if not questID then return end
  if C_QuestLog and type(C_QuestLog.GetTitleForQuestID) == "function" then
    local ok, t = pcall(C_QuestLog.GetTitleForQuestID, questID)
    t = ok and safeString(t) or nil
    if t and t ~= "" then return t end
  end
  if C_QuestLog and type(C_QuestLog.GetQuestInfo) == "function" then
    local ok, t = pcall(C_QuestLog.GetQuestInfo, questID)
    t = ok and safeString(t) or nil
    if t and t ~= "" then return t end
  end
end

local function noteQuestMoney(amount, title, questID)
  amount = safeNumber(amount)
  if not amount or amount <= 0 then return end
  title = safeString(title)
  if title == "" then title = nil end
  questID = safeNumber(questID)
  -- 이미 적힌 줄 (기타 수입, 또는 보상 창으로 맞춘 퀘스트 줄에 퀘스트 번호만 없는 것)
  local d = db and db.days and db.days[dayKey()]
  local list = d and d.entries
  local ts = nowTime()
  if list and charKey then
    for i = #list, math.max(1, #list - 10), -1 do
      local e = list[i]
      if e.char == charKey and tonumber(e.amount) == amount and ts - (tonumber(e.t) or 0) <= HINT_TTL
        and (e.kind == "other_in" or (e.kind == "quest" and not e.questID)) then
        local wasQuest = e.kind == "quest"
        e.kind = "quest"
        e.detail = title or (wasQuest and e.detail) or "퀘스트"
        e.questID = questID or e.questID
        notifyGoldChanged()
        return
      end
    end
  end
  dropStaleHints()
  for _, h in ipairs(state.hints) do
    if h.kind == "quest" and h.amount == amount then
      h.detail = title or h.detail
      h.questID = questID or h.questID
      h.extra = { questID = h.questID }
      return
    end
  end
  state.hints[#state.hints + 1] = { kind = "quest", amount = amount, detail = title or "퀘스트", questID = questID, at = GetTime(),
    extra = { questID = questID } }
end

local function readTradePartner()
  -- Only the actual trade unit/recipient is authoritative; target can be unrelated.
  local name, realm
  if type(UnitFullName) == "function" then
    name, realm = UnitFullName("npc")
    name, realm = safeString(name), safeString(realm)
  end
  if name and name ~= "" then
    if realm and realm ~= "" then return name .. "-" .. realm end
    return name
  end
  if type(GetUnitName) == "function" then
    name = safeString(GetUnitName("npc", true))
    if name and name ~= "" then return name end
  end
  if TradeFrameRecipientNameText and TradeFrameRecipientNameText.GetText then
    local text = safeString(TradeFrameRecipientNameText:GetText())
    if text and text ~= "" then return text end
  end
end

local function readTradeMoney()
  if not state.trade.active then return end
  if type(GetPlayerTradeMoney) == "function" then
    local v = safeNumber(GetPlayerTradeMoney())
    if v then state.trade.given = v end
  end
  if type(GetTargetTradeMoney) == "function" then
    local v = safeNumber(GetTargetTradeMoney())
    if v then state.trade.received = v end
  end
  state.trade.partner = state.trade.partner or readTradePartner()
end

local function tradeMessage(messageType, message)
  local name
  messageType = safeNumber(messageType)
  if messageType and type(GetGameMessageInfo) == "function" then
    local ok, value = pcall(GetGameMessageInfo, messageType)
    if ok then name = safeString(value) end
  end
  message = safeString(message)
  if name == "ERR_TRADE_COMPLETE" or (message and ERR_TRADE_COMPLETE and message == ERR_TRADE_COMPLETE) then
    state.trade.completed = true
    state.trade.cancelled = false
    state.trade.active = false
    state.trade.recentUntil = GetTime() + 3
  elseif name == "ERR_TRADE_CANCELLED" or (message and ERR_TRADE_CANCELLED and message == ERR_TRADE_CANCELLED) then
    state.trade.cancelled = true
    state.trade.active = false
    state.trade.recentUntil = 0
  end
end

local function snapshotInbox()
  if not state.mail then return end
  wipe(state.mailSnapshot)
  local count = safeNumber(GetInboxNumItems and GetInboxNumItems()) or 0
  for i = 1, count do
    local _, _, sender, subject, money = GetInboxHeaderInfo(i)
    sender, subject, money = safeString(sender), safeString(subject), safeNumber(money)
    if money and money > 0 then
      local m = { sender = sender, subject = subject, money = money }
      -- 2.17.0: 경매장 판매 우편이면 품목 · 판매가 · 수수료 · 보증금
      if type(GetInboxInvoiceInfo) == "function" then
        local ok, itype, iname, _, bid, _, deposit, fee, _, _, _, count = pcall(GetInboxInvoiceInfo, i)
        if ok and safeString(itype) == "seller" then
          m.invoice = "seller"
          m.item = safeString(iname)
          m.gross = safeNumber(bid)
          m.deposit = safeNumber(deposit)
          m.fee = safeNumber(fee)
          m.count = safeNumber(count)
          if not m.count and m.item then
            local base, n = m.item:match("^(.-)%s*%((%d+)%)$")
            if base and n then m.item, m.count = base, tonumber(n) end
          end
        end
      end
      state.mailSnapshot[i] = m
    end
  end
end

local function consumePendingMail(amount)
  for i, m in ipairs(state.pendingMail) do
    if m and m.money == amount then
      table.remove(state.pendingMail, i)
      return m
    end
  end
  if #state.pendingMail > 0 then return table.remove(state.pendingMail, 1) end
end

-- 2.17.0 (GoldNote 0.4.0 참고): 여러 통을 한꺼번에 받아 골드가 한 번에 들어왔으면,
-- 기다리던 우편 금액 합이 실제 변화와 딱 맞을 때만 한 통씩 나눠 적는다. 안 맞으면 나누지 않음 (금액을 지어내지 않음).
local function takeMailBatch(amount)
  local q = state.pendingMail
  if #q < 2 then return end
  local sum = 0
  for _, m in ipairs(q) do sum = sum + (tonumber(m.money) or 0) end
  if sum ~= amount then return end
  local out = {}
  for i = 1, #q do out[i] = q[i] end
  wipe(q)
  return out
end

-- 2.17.0: 이 계정에 기록된 다른 캐릭터인지 (부캐 우편)
local function isOwnCharacter(name)
  name = safeString(name)
  if not name or name == "" or not db or type(db.characters) ~= "table" then return false end
  if not name:find("-", 1, true) then name = name .. "-" .. (realmName() or "") end
  local want = name:gsub("%s", ""):lower()
  for key in pairs(db.characters) do
    if key ~= charKey and tostring(key):gsub("%s", ""):lower() == want then return true end
  end
  return false
end

-- 2.17.1: 경매장 판매 우편엔 아이템 링크가 없어서 이름으로 찾아 둠 (캐시에 있을 때만 · 없으면 화면에서 다시 찾음)
local function itemLinkByName(name)
  name = safeString(name)
  if not name or name == "" or type(GetItemInfo) ~= "function" then return nil end
  local ok, _, link = pcall(GetItemInfo, name)
  link = ok and safeString(link) or nil
  return (link and link ~= "") and link or nil
end

local function recordMail(delta, m)
  local who = m.sender
  if m.invoice == "seller" and m.money == math.abs(delta) then
    local item = m.item or "경매 물품"
    local count = tonumber(m.count)
    return recordEntry(delta, "auction", who, "경매장 판매 · " .. item .. ((count and count > 1) and (" ×" .. count) or ""),
      { item = m.item, count = count, gross = m.gross, fee = m.fee, deposit = m.deposit, sale = true, batch = m.batch,
        link = itemLinkByName(m.item) })
  end
  if AUCTION_HOUSE_MAIL_SELLER and safeString(AUCTION_HOUSE_MAIL_SELLER) == who then
    return recordEntry(delta, "auction", who, m.subject or "경매장 우편", { batch = m.batch })
  end
  local own = isOwnCharacter(who)
  return recordEntry(delta, "mail", who, (own and "부캐 · " or "") .. (m.subject or "우편 골드"), { alt = own or nil, batch = m.batch })
end

local function classifyAndRecord(delta, trade)
  local kind, who, detail
  local absAmount = math.abs(delta)

  local t = trade or state.trade
  local expected = (t.received or 0) - (t.given or 0)
  -- 2.0.19: ERR_TRADE_COMPLETE 가 UI_INFO_MESSAGE 로 오지 않는 클라이언트에서도
  -- 거래가 "기타"로 새지 않도록, 취소 없이 닫혔고 금액이 정확히 일치하면 완료로 본다.
  local closedCleanly = t.closed and not t.cancelled and expected ~= 0
  if (t.completed or closedCleanly) and not t.cancelled and not t.consumed and expected == delta
    and GetTime() <= (t.recentUntil or 0) then
    recordEntry(delta, delta > 0 and "trade_in" or "trade_out",
      t.partner, t.partner and "플레이어 거래" or "플레이어 거래 (상대 확인 불가)")
    t.consumed = true
    return
  end

  -- 2.17.0: 미리 알고 있던 거래 (퀘스트 보상 · 우편 보냄 · 전투부대 은행) 와 금액이 같으면 그걸로
  do
    local h = takeHint(delta)
    if h then
      recordEntry(delta, h.kind, h.who, h.detail, h.extra)
      return
    end
  end

  if state.merchant and delta < 0 and state.repairPending then
    state.repairPending = false
    recordEntry(delta, "repair", nil, "장비 수리")
    return
  end

  if state.mail and delta > 0 then
    local batch = takeMailBatch(absAmount)
    if batch then
      for _, m in ipairs(batch) do m.batch = #batch; recordMail(m.money, m) end
      return
    end
    local m = consumePendingMail(absAmount)
    if m then
      recordMail(delta, m)
      return
    end
  end

  if state.merchant then
    recordEntry(delta, delta > 0 and "vendor_in" or "vendor_out", nil, "상점")
    return
  end

  if state.auction then
    recordEntry(delta, "auction", nil, "경매장")
    return
  end

  recordEntry(delta, delta > 0 and "other_in" or "other_out", nil, "기타")
end

local function processMoneyChange()
  if not ready then return end
  local current = safeNumber(GetMoney())
  if not current then return end
  local delta = current - lastMoney
  if delta ~= 0 then
    local t = state.trade
    local expected = (t.received or 0) - (t.given or 0)
    if not t.completed and not t.closed and not t.cancelled and not t.consumed and expected == delta
      and (t.active or GetTime() <= (t.recentUntil or 0)) and C_Timer and C_Timer.After then
      -- PLAYER_MONEY and completion can arrive in either order. Retain this
      -- transaction object even when another trade is opened immediately.
      C_Timer.After(0.5, function()
        classifyAndRecord(delta, t)
        notifyGoldChanged()
      end)
    else
      classifyAndRecord(delta, t)
    end
  end
  lastMoney = current
  ensureCharacter()
  db.characters[charKey].gold = current
  db.characters[charKey].goldVerified = true
  db.characters[charKey].lastSeen = nowTime()
  notifyGoldChanged()
end

local function aggregateToday()
  local result = {
    income = 0, expense = 0, repair = 0, net = 0,
    tradeIn = 0, tradeOut = 0,
    byChar = {}, entries = {},
  }
  local d = db.days[dayKey()]
  if not d then return result end
  for _, e in ipairs(d.entries or {}) do
    local amount = tonumber(e.amount) or 0
    if amount > 0 then result.income = result.income + amount else result.expense = result.expense + math.abs(amount) end
    result.net = result.net + amount
    if e.kind == "repair" then result.repair = result.repair + math.abs(amount) end
    if e.kind == "trade_in" then result.tradeIn = result.tradeIn + amount end
    if e.kind == "trade_out" then result.tradeOut = result.tradeOut + math.abs(amount) end
    local c = e.char or "?"
    result.byChar[c] = result.byChar[c] or { income = 0, expense = 0, repair = 0, net = 0 }
    local r = result.byChar[c]
    if amount > 0 then r.income = r.income + amount else r.expense = r.expense + math.abs(amount) end
    if e.kind == "repair" then r.repair = r.repair + math.abs(amount) end
    r.net = r.net + amount
    result.entries[#result.entries + 1] = e
  end
  table.sort(result.entries, function(a,b) return (a.t or 0) > (b.t or 0) end)
  return result
end

local function currentMonthSummary()
  if not db or not db.stats or not db.stats.months then return newSummaryBucket() end
  return db.stats.months[monthKey()] or newSummaryBucket()
end

local function lifetimeSummary()
  if not db or not db.stats then return newSummaryBucket() end
  return db.stats.lifetime or newSummaryBucket()
end

local function trackedTotal()
  local total = 0
  for _, c in pairs(db.characters) do total = total + (tonumber(c.gold) or 0) end
  return total
end

local function printLine(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd100NiniGold|r " .. tostring(msg))
end

local function printToday()
  local a = aggregateToday()
  local m = currentMonthSummary()
  local l = lifetimeSummary()
  printLine("오늘 수입 " .. moneyText(a.income, true) .. " / 지출 " .. moneyText(a.expense, true) .. " / 수리 " .. moneyText(a.repair, true) .. " / 순증감 " .. signedMoney(a.net))
  printLine("이번 달 수입 " .. moneyText(m.income, true) .. " / 지출 " .. moneyText(m.expense, true) .. " / 수리 " .. moneyText(m.repair, true) .. " / 순증감 " .. signedMoney(m.net))
  printLine("총 누계 수입 " .. moneyText(l.income, true) .. " / 지출 " .. moneyText(l.expense, true) .. " / 수리 " .. moneyText(l.repair, true) .. " / 순증감 " .. signedMoney(l.net))
  printLine("기록 캐릭터 총 보유골드: " .. moneyText(trackedTotal(), true))
  local chars = {}
  for key, c in pairs(db.characters) do chars[#chars+1] = { key=key, c=c } end
  table.sort(chars, function(x,y) return (x.c.gold or 0) > (y.c.gold or 0) end)
  for _, x in ipairs(chars) do
    local d = a.byChar[x.key] or { net = 0 }
    local cm = (m.byChar and m.byChar[x.key]) or { net = 0 }
    local cl = (l.byChar and l.byChar[x.key]) or { net = 0 }
    printLine(string.format("%s: %s (오늘 %s / 이번 달 %s / 누계 %s)",
      x.c.name or shortCharacterName(x.key), moneyText(x.c.gold or 0, true),
      signedMoney(d.net or 0), signedMoney(cm.net or 0), signedMoney(cl.net or 0)))
  end
end

local function toggleUI()
  -- 2.0.22: 골드 장부는 니니툴즈 통합 창에서만 연다.
  -- 구형 호출이 남아 있어도 별도 NiniGold 창이 다시 뜨지 않도록 라우팅한다.
  if _G.NiniTools and type(_G.NiniTools.ToggleUI)=="function" then
    _G.NiniTools:ToggleUI("GOLD")
    return
  end
  printLine("통합 골드 탭이 아직 준비되지 않았습니다.")
end

local function updateMinimapButtonPosition()
  if not minimapButton or not db or not Minimap then return end
  local angle = math.rad(tonumber(db.settings.minimapAngle) or 220)
  local radius = math.max(70, math.min(Minimap:GetWidth() or 140, Minimap:GetHeight() or 140) * 0.5 + 10)
  minimapButton:ClearAllPoints()
  minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function updateMinimapAngleFromCursor()
  if not minimapButton or not db or not Minimap then return end
  local mx, my = Minimap:GetCenter()
  if not mx or not my then return end
  local scale = UIParent:GetEffectiveScale() or 1
  local cx, cy = GetCursorPosition()
  if not cx or not cy then return end
  cx, cy = cx / scale, cy / scale
  local angle = math.deg(math.atan2(cy - my, cx - mx))
  if angle < 0 then angle = angle + 360 end
  db.settings.minimapAngle = angle
  updateMinimapButtonPosition()
end

local function refreshMinimapTooltip()
  if not minimapButton or not minimapButton:IsMouseOver() or not db then return end
  local a = aggregateToday()
  GameTooltip:SetOwner(minimapButton, "ANCHOR_LEFT")
  GameTooltip:ClearLines()
  GameTooltip:AddLine("NiniGold " .. VERSION, 1, 0.82, 0)
  GameTooltip:AddLine(" ")
  local m = currentMonthSummary()
  local l = lifetimeSummary()
  GameTooltip:AddDoubleLine("현재 총골드", moneyText(trackedTotal(), true), 1, 1, 1, 1, 0.82, 0)
  local netColor = (a.net or 0) >= 0 and "|cff66ff66" or "|cffff6666"
  local monthColor = (m.net or 0) >= 0 and "|cff66ff66" or "|cffff6666"
  local lifeColor = (l.net or 0) >= 0 and "|cff66ff66" or "|cffff6666"
  GameTooltip:AddDoubleLine("오늘 순증감", netColor .. signedMoney(a.net or 0) .. "|r", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("이번 달 순증감", monthColor .. signedMoney(m.net or 0) .. "|r", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("총 누계 순증감", lifeColor .. signedMoney(l.net or 0) .. "|r", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("오늘 수리비", moneyText(a.repair or 0, true), 1, 1, 1, 1, 0.67, 0.27)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("좌클릭: 니니툴즈 골드 탭", 0.8, 0.8, 0.8)
  GameTooltip:AddLine("우클릭: 오늘 요약 채팅 출력", 0.8, 0.8, 0.8)
  GameTooltip:AddLine("드래그: 아이콘 위치 이동", 0.8, 0.8, 0.8)
  GameTooltip:Show()
end

local function createMinimapButton()
  if minimapButton or not Minimap or not db then return minimapButton end

  local b = CreateFrame("Button", "NiniGoldMinimapButton", Minimap)
  b:SetSize(32, 32)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel((Minimap:GetFrameLevel() or 0) + 8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")

  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(22, 22)
  icon:SetPoint("CENTER")
  icon:SetTexture((_G.NiniTools and _G.NiniTools.GetBrandMinimapIcon and _G.NiniTools:GetBrandMinimapIcon()) or (_G.NiniTools and _G.NiniTools.GetBrandRoundIcon and _G.NiniTools:GetBrandRoundIcon()) or "Interface\\AddOns\\NiniTools\\Media\\NiniTools_Minimap.tga")
  icon:SetTexCoord(0, 1, 0, 1)
  b.icon = icon

  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(52, 52)
  border:SetPoint("CENTER", 10, -10)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b.border = border

  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      printToday()
    elseif _G.NiniTools and type(_G.NiniTools.ToggleUI)=="function" then
      -- 2.0.19: 별도 장부 창 대신 니니툴즈 골드 탭을 연다.
      _G.NiniTools:ToggleUI("GOLD")
    else
      toggleUI()
    end
  end)

  b:SetScript("OnEnter", refreshMinimapTooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)

  b:SetScript("OnDragStart", function(self)
    self.dragging = true
    self:SetScript("OnUpdate", updateMinimapAngleFromCursor)
  end)
  b:SetScript("OnDragStop", function(self)
    self.dragging = false
    self:SetScript("OnUpdate", nil)
    updateMinimapAngleFromCursor()
  end)

  minimapButton = b
  updateMinimapButtonPosition()
  if db.settings.minimapHide then b:Hide() else b:Show() end
  return b
end

local function setMinimapVisible(show)
  if type(_G.NiniTools_SetMinimapVisible)=="function" then
    _G.NiniTools_SetMinimapVisible(show)
    if db and db.settings then db.settings.minimapHide = not show end
    return
  end
  if not db then return end
  db.settings.minimapHide = not show
  local b = createMinimapButton()
  if not b then return end
  if show then
    b:Show()
    updateMinimapButtonPosition()
    printLine("미니맵 아이콘 표시")
  else
    b:Hide()
    GameTooltip:Hide()
    printLine("미니맵 아이콘 숨김")
  end
end

SLASH_NINIGOLD1 = "/ng"
SLASH_NINIGOLD2 = "/ninigold"
SlashCmdList.NINIGOLD = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "today" or msg == "오늘" then
    printToday()
  elseif msg == "version" then
    printLine("v" .. VERSION)
  elseif msg == "minimap" or msg == "mm" then
    setMinimapVisible(db and db.settings and db.settings.minimapHide)
  elseif msg == "old" or msg == "window" then
    -- 구형 명령도 통합 골드 탭으로 보낸다.
    toggleUI()
  else
    -- 2.0.19: 기본 동작은 니니툴즈 설정창의 골드 탭.
    if _G.NiniTools and type(_G.NiniTools.ToggleUI)=="function" then
      _G.NiniTools:ToggleUI("GOLD")
    else
      toggleUI()
    end
  end
end

frame:SetScript("OnEvent", function(_, event, ...)
  if event == "ADDON_LOADED" then
    local name = ...
    if name ~= ADDON_NAME then return end
    initDB()
    pruneOldDays()
    if type(RepairAllItems) == "function" then
      hooksecurefunc("RepairAllItems", function()
        state.repairPending = true
      end)
    end
    -- 2.17.0: 경매장 판매 상세도 같이 넘김 · 같은 칸을 두 번 눌러도 한 번만
    local function takeMail(index)
      local i = safeNumber(index)
      local m = i and state.mailSnapshot[i]
      if m and m.money and m.money > 0 then
        state.mailSnapshot[i] = nil
        local copy = {}
        for k, v in pairs(m) do copy[k] = v end
        state.pendingMail[#state.pendingMail + 1] = copy
      end
    end
    if type(TakeInboxMoney) == "function" then hooksecurefunc("TakeInboxMoney", takeMail) end
    if type(AutoLootMailItem) == "function" then hooksecurefunc("AutoLootMailItem", takeMail) end
    if type(BuyMerchantItem) == "function" then
      hooksecurefunc("BuyMerchantItem", function(index, qty) pcall(onBuyMerchantItem, index, qty) end)
    end
    -- 2.17.0 (GoldNote 0.4.0 참고): 우편으로 골드 보냄 (보낸 금액 + 우편료) · 부캐면 표시
    if type(SendMail) == "function" and type(GetSendMailMoney) == "function" and type(GetSendMailPrice) == "function" then
      hooksecurefunc("SendMail", function(name)
        pcall(function()
          if not state.mail then return end
          local cash = safeNumber(GetSendMailMoney()) or 0
          local postage = safeNumber(GetSendMailPrice()) or 0
          if cash <= 0 and postage <= 0 then return end
          local who = safeString(name)
          local own = isOwnCharacter(who)
          dropStaleHints()
          state.hints[#state.hints + 1] = { kind = "mail_out", amount = -(cash + postage), who = who, at = GetTime(),
            detail = cash > 0 and ((own and "부캐 송금" or "우편 송금")) or "우편료",
            extra = { sent = cash > 0 and cash or nil, postage = postage > 0 and postage or nil, alt = own or nil } }
        end)
      end)
    end
    -- 2.17.0 (본섭): 전투부대 은행 입금 · 출금
    if C_Bank and Enum and Enum.BankType and Enum.BankType.Account then
      local function bankHook(sign, kind, label)
        return function(bankType, amount)
          amount = safeNumber(amount)
          if bankType == Enum.BankType.Account and amount and amount > 0 then
            dropStaleHints()
            state.hints[#state.hints + 1] = { kind = kind, amount = sign * amount, detail = label, at = GetTime() }
          end
        end
      end
      if type(C_Bank.DepositMoney) == "function" then hooksecurefunc(C_Bank, "DepositMoney", bankHook(-1, "bank_out", "전투부대 은행 입금")) end
      if type(C_Bank.WithdrawMoney) == "function" then hooksecurefunc(C_Bank, "WithdrawMoney", bankHook(1, "bank_in", "전투부대 은행 출금")) end
    end
    if type(GetQuestReward) == "function" then
      hooksecurefunc("GetQuestReward", function()
        local offer = state.questOffer
        state.questOffer = nil
        if offer then pcall(noteQuestMoney, offer.money, offer.title, nil) end
      end)
    end
  elseif event == "PLAYER_LOGIN" then
    initDB()
    charKey = currentCharacterKey()
    mergeBlankRealm(safeString(UnitName("player")), charKey)
    ready = false
    ensureCharacter(false)

    -- 캐릭터 전환 직후 GetMoney()가 초기값 0으로 보이는 타이밍을 피한다.
    -- 첫 유효 스냅샷을 기준선으로 잡은 뒤부터 실제 증감만 기록한다.
    if C_Timer and C_Timer.After then
      C_Timer.After(0.25, function()
        if not ready then syncInitialMoney() end
      end)
      C_Timer.After(1.00, function()
        if not ready then syncInitialMoney() else syncInitialMoney() end
      end)
      C_Timer.After(2.50, function()
        syncInitialMoney()
      end)
    else
      syncInitialMoney()
    end

    -- NiniTools 통합판에서는 개별 미니맵 버튼을 만들지 않습니다.
  elseif event == "PLAYER_ENTERING_WORLD" then
    if C_Timer and C_Timer.After then
      C_Timer.After(0.50, function() syncInitialMoney() end)
    else
      syncInitialMoney()
    end
  elseif event == "PLAYER_LOGOUT" then
    if db and charKey then
      -- 절대 여기서 GetMoney()를 다시 읽지 않는다.
      -- 로그아웃 단계에서는 GetMoney()가 0/불안정한 값으로 보일 수 있어
      -- 방금 플레이한 캐릭터의 저장 골드를 0으로 덮어쓰는 원인이 된다.
      ensureCharacter(false)
      if ready and type(db.characters[charKey])=="table" then
        db.characters[charKey].gold = tonumber(lastMoney) or db.characters[charKey].gold or 0
        db.characters[charKey].goldVerified = true
        db.characters[charKey].lastSeen = nowTime()
      end
      notifyGoldChanged()
    end
  elseif event == "PLAYER_MONEY" then
    if not ready then
      syncInitialMoney()
    else
      processMoneyChange()
    end
  elseif event == "MERCHANT_SHOW" then
    state.merchant = true
    state.merchantVisit = nowTime()   -- 2.8.9: 이번 상점 방문 표시 (같은 방문의 판매를 한 줄로)
    wipe(state.pendingVendor.vendor_in); wipe(state.pendingVendor.vendor_out)
    scanBuyback(false)                -- 2.17.0: 지금 재매입 목록이 기준
  elseif event == "MERCHANT_UPDATE" then
    if state.merchant then scanBuyback(true) end
  elseif event == "MERCHANT_CLOSED" then
    if state.merchant then scanBuyback(true) end
    flushPendingVendor()
    state.merchant = false
    state.repairPending = false
  elseif event == "QUEST_COMPLETE" then
    -- 2.17.0: 보상 창이 열렸을 때 금액 · 제목을 읽어 둠 (완료 버튼을 누르면 GetQuestReward 후크가 씀)
    local money = type(GetRewardMoney) == "function" and safeNumber(GetRewardMoney()) or nil
    state.questOffer = (money and money > 0) and { money = money, title = type(GetTitleText) == "function" and safeString(GetTitleText()) or nil } or nil
  elseif event == "QUEST_TURNED_IN" then
    local questID, _, money = ...
    pcall(noteQuestMoney, money, questTitle(questID), questID)
  elseif event == "AUCTION_HOUSE_SHOW" then
    state.auction = true
  elseif event == "AUCTION_HOUSE_CLOSED" then
    state.auction = false
  elseif event == "MAIL_SHOW" then
    state.mail = true
    snapshotInbox()
  elseif event == "MAIL_INBOX_UPDATE" then
    snapshotInbox()
  elseif event == "MAIL_FAILED" then
    -- 2.17.0: 보내기 실패 → 기다리던 우편 보냄 하나 지움
    for i = #state.hints, 1, -1 do if state.hints[i].kind == "mail_out" then table.remove(state.hints, i) break end end
  elseif event == "MAIL_CLOSED" then
    state.mail = false
    wipe(state.mailSnapshot)
    wipe(state.pendingMail)
  elseif event == "UI_INFO_MESSAGE" then
    tradeMessage(...)
  elseif event == "TRADE_SHOW" then
    state.trade = {active=true, partner=readTradePartner(), given=0, received=0, recentUntil=0}
    local t = state.trade
    C_Timer.After(0, function()
      if state.trade == t and t.active then readTradeMoney() end
    end)
  elseif event == "TRADE_MONEY_CHANGED" or event == "TRADE_ACCEPT_UPDATE" or event == "TRADE_PLAYER_ITEM_CHANGED" or event == "TRADE_TARGET_ITEM_CHANGED" then
    if state.trade.active then readTradeMoney() end
  elseif event == "TRADE_CLOSED" then
    -- The native money widgets can already be cleared here. Keep the last
    -- offer and recipient captured while the trade was open.
    state.trade.active = false
    state.trade.closed = true
    if not state.trade.cancelled then state.trade.recentUntil = GetTime() + 3 end
  elseif event == "TRADE_REQUEST_CANCEL" then
    if not state.trade.completed then
      state.trade.cancelled = true
      state.trade.active = false
      state.trade.recentUntil = 0
    end
  end
end)

for _, event in ipairs({
  "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT", "PLAYER_MONEY",
  "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED",
  "QUEST_COMPLETE", "QUEST_TURNED_IN",
  "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
  "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_CLOSED", "MAIL_FAILED",
  "TRADE_SHOW", "TRADE_MONEY_CHANGED", "TRADE_ACCEPT_UPDATE",
  "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED",
  "TRADE_CLOSED", "TRADE_REQUEST_CANCEL", "UI_INFO_MESSAGE",
}) do frame:RegisterEvent(event) end
