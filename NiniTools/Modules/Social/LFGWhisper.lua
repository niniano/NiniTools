-- NiniTools 2.10.0: WoW 포에버 파티 찾기 「귓」 버튼
-- 파티 찾기 목록에서 파티를 고르고 「귓」 을 누르면 그 파티장에게 한글 귓속말을 보낸다 (누를 때만 · 자동으로는 안 보냄).
-- 문구는 설정에서 바꿈: {레벨} {직업} {역할} {던전} 을 채워 넣음.
-- NiniTools_Camelot.toc 에만 들어간다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools

local LW = {}
NT.LFGWhisper = LW

LW.DEFAULT_TEXT = "안녕하세요! {레벨}레벨 {직업}인데 자리 있을까요?"
local LINE_MAX = 255
local REPEAT_SEC = 20

function LW:GetDB()
  local main = NT:GetDB()
  main.modules = type(main.modules) == "table" and main.modules or {}
  local db = main.modules.lfgWhisper
  if type(db) ~= "table" then db = {}; main.modules.lfgWhisper = db end
  if db.enabled == nil then db.enabled = true end
  if type(db.text) ~= "string" or db.text:match("^%s*$") then db.text = LW.DEFAULT_TEXT end
  return db
end

function LW:IsEnabled() return self:GetDB().enabled ~= false end
function LW:SetEnabled(flag)
  self:GetDB().enabled = flag and true or false
  self:Refresh()
end
function LW:SetText(text)
  text = type(text) == "string" and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
  self:GetDB().text = text ~= "" and text or LW.DEFAULT_TEXT
end

local function plain(v)
  if v == nil then return nil end
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

-- 텅 빈 문자열뿐 아니라 공백만 있는 파티장 이름도 전송 대상에서 제외한다.
local function validLeader(info)
  local leader = info and plain(info.leaderName)
  if type(leader) ~= "string" then return nil end
  leader = leader:match("^%s*(.-)%s*$")
  return leader ~= "" and leader or nil
end

-- ── 고른 파티 ──
-- 2.15.0: 포에버에서 파티를 골라도 「귓」 이 안 켜짐 (게임에서 확인: 선택 번호 nil).
--   포에버 원본은 선택을 [1].data.resultID 로 담지만, 실제 클라이언트에서 이 길로 못 읽는 경우가 있어
--   ① 선택 목록(여러 모양) → ② 화면에 보이는 줄 중 금색 선택 표시(Selected)가 켜진 줄의 resultID 순서로 찾는다.
--   블리자드 함수는 가로채지 않고 읽기만 한다. LW.lastPath 에 어느 길로 찾았는지 남김 (/run 진단용).
local function idOf(node)
  if type(node) ~= "table" then return nil end
  local d = node.data
  if type(d) ~= "table" and type(node.GetData) == "function" then
    local ok, v = pcall(node.GetData, node); if ok then d = v end
  end
  for _, t in ipairs({ d, node }) do
    if type(t) == "table" then
      local id = plain(t.resultID) or plain(t.searchResultID)
      if type(id) == "number" then return id end
    end
  end
  return nil
end

local function fromSelection(f)
  local sel = f and f.selectionBehavior
  if not sel then return nil end
  if type(sel.GetFirstSelectedElementData) == "function" then
    local ok, node = pcall(sel.GetFirstSelectedElementData, sel)
    local id = ok and idOf(node)
    if id then return id end
  end
  if type(sel.GetSelectedElementData) == "function" then
    local ok, list = pcall(sel.GetSelectedElementData, sel)
    if ok and type(list) == "table" then
      local id = idOf(list[1]) or idOf(list)
      if id then return id end
    end
  end
  return nil
end

-- 줄 목록 하나(스크롤 상자)에서 금색 선택 표시가 켜진 줄의 resultID
local function scanBox(sb)
  if type(sb) ~= "table" then return nil end
  local frames
  if type(sb.GetFrames) == "function" then
    local ok, fr = pcall(sb.GetFrames, sb); if ok and type(fr) == "table" then frames = fr end
  end
  if not frames and sb.ScrollTarget and sb.ScrollTarget.GetChildren then frames = { sb.ScrollTarget:GetChildren() } end
  for _, row in ipairs(frames or {}) do
    local mark = type(row) == "table" and row.Selected
    if mark and mark.IsShown and mark:IsShown() and (not row.IsShown or row:IsShown()) then
      local id = plain(row.resultID)
      if type(id) == "number" then return id end
    end
  end
  return nil
end

-- 2.15.0: 다른 애드온(예: NaowhForever 「FinderRoles」)이 파티 찾기 창 안에 자기 목록을 따로 띄우고
--         선택도 따로 들고 있으면 블리자드 선택 목록은 비어 있다 → 창 안의 보이는 목록을 전부 훑는다.
local function fromRows(f)
  if not f then return nil end
  local boxes = {}
  if f.GetChildren then
    for _, c in ipairs({ f:GetChildren() }) do
      if type(c) == "table" and (not c.IsShown or c:IsShown()) then
        for _, k in ipairs({ "box", "ScrollBox" }) do
          if type(c[k]) == "table" then boxes[#boxes + 1] = c[k] end
        end
        if type(c.GetFrames) == "function" then boxes[#boxes + 1] = c end
      end
    end
  end
  boxes[#boxes + 1] = f.ScrollBox   -- 블리자드 목록은 마지막 (덮인 목록이 먼저)
  for _, sb in ipairs(boxes) do
    local id = scanBox(sb)
    if id then return id end
  end
  return nil
end

local function selectedResultID()
  local f = _G.LFGBrowseFrame
  local id = fromSelection(f)
  if id then LW.lastPath = "선택 목록"; return id end
  id = fromRows(f)
  if id then LW.lastPath = "선택된 줄"; return id end
  if f and type(f.selectedResult) == "number" then LW.lastPath = "selectedResult"; return f.selectedResult end
  LW.lastPath = "못 찾음"
  return nil
end
LW.SelectedResultID = selectedResultID

local function resultInfo(id)
  if not id or not C_LFGList or type(C_LFGList.GetSearchResultInfo) ~= "function" then return nil end
  local ok, info = pcall(C_LFGList.GetSearchResultInfo, id)
  return ok and type(info) == "table" and info or nil
end

local function dungeonName(info)
  if not info or not C_LFGList or type(C_LFGList.GetActivityInfoTable) ~= "function" then return "" end
  local aid = info.activityID or (type(info.activityIDs) == "table" and info.activityIDs[1])
  if not aid then return "" end
  local ok, a = pcall(C_LFGList.GetActivityInfoTable, aid)
  if ok and type(a) == "table" then return a.shortName or a.fullName or "" end
  return ""
end

local function myRole()
  if type(GetLFGRoles) == "function" then
    local ok, _, tank, heal, dps = pcall(GetLFGRoles)
    if ok then
      local t = {}
      if tank then t[#t + 1] = "탱커" end
      if heal then t[#t + 1] = "힐러" end
      if dps then t[#t + 1] = "딜러" end
      if #t > 0 then return table.concat(t, "/") end
    end
  end
  return ""
end

-- 문구 채우기 (빈 칸은 괄호째 지움 · 띄어쓰기 정리)
function LW:Fill(text, info)
  local className = UnitClass and UnitClass("player") or ""
  local values = {
    ["레벨"] = tostring(UnitLevel and UnitLevel("player") or ""),
    ["직업"] = className or "",
    ["역할"] = myRole(),
    ["던전"] = dungeonName(info),
  }
  text = (text or LW.DEFAULT_TEXT):gsub("{(.-)}", function(k) return values[k] or ("{" .. k .. "}") end)
  text = text:gsub("%(%s*%)", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  return text
end

local lastSent = {}
function LW:Whisper(id)
  if not self:IsEnabled() then return false end   -- 2.12.0: 설정이 꺼져 있으면 어느 경로로 불려도 안 보냄
  id = id or selectedResultID()
  local info = resultInfo(id)
  local leader = validLeader(info)
  if not leader then
    NT:Print("파티 찾기 귓: 먼저 목록에서 파티를 고르세요. (파티장 이름을 아직 못 받았으면 잠시 뒤 다시)")
    return false
  end
  if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" and C_ChatInfo.InChatMessagingLockdown() then
    NT:Print("파티 찾기 귓: 지금은 귓속말을 보낼 수 없어요. 전투가 끝난 뒤 다시 눌러 주세요.")
    return false
  end
  local t = GetTime and GetTime() or 0
  if lastSent[leader] and t - lastSent[leader] < REPEAT_SEC then
    NT:Print(string.format("파티 찾기 귓: %s 님에게 방금 보냈어요 (%d초 뒤 다시).", leader, math.ceil(REPEAT_SEC - (t - lastSent[leader]))))
    return false
  end
  local text = self:Fill(self:GetDB().text, info)
  if text == "" then return false end
  if #text > LINE_MAX then
    NT:Print("파티 찾기 귓: 문구가 너무 길어요 (255바이트 · 한글은 한 글자 3바이트). 설정에서 줄여 주세요.")
    return false
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  local ok = pcall(send, text, "WHISPER", nil, leader)
  if ok then lastSent[leader] = t end
  return ok
end

-- ── 「귓」 버튼 (파티 찾기 창) ──
local button
function LW:Refresh()
  if not button then return end
  if not self:IsEnabled() then button:Hide(); return end
  button:Show()
  local id = selectedResultID()
  local info = resultInfo(id)
  local leader = validLeader(info)
  button:SetEnabled(leader ~= nil)   -- 공백만 있는 이름도 전송·버튼 모두 차단
end

-- 파티 찾기 창의 닫기(×) 버튼 찾기: 이름 · 키가 없는 버튼이라, 창 오른쪽 위에 붙은 버튼을 찾음 (꾸미기 애드온이 모양을 바꿔도 위치는 그대로)
local function findCloseButton(frame)
  if not frame then return nil end
  if frame.CloseButton then return frame.CloseButton end
  local name = frame.GetName and frame:GetName()
  if name and _G[name .. "CloseButton"] then return _G[name .. "CloseButton"] end
  for _, c in ipairs({ frame:GetChildren() }) do
    if c and c.GetObjectType and c:GetObjectType() == "Button" and c.GetPoint then
      local ok, point, rel = pcall(c.GetPoint, c, 1)
      if ok and point == "TOPRIGHT" and c:GetWidth() <= 40 then return c end
    end
  end
  return nil
end

local function placeButton(btn, f)
  btn:ClearAllPoints()
  local host = _G.LFGParentFrame or f
  local close = findCloseButton(host) or findCloseButton(f)
  if close then
    btn:SetPoint("RIGHT", close, "LEFT", -4, 0)
    btn:SetFrameLevel(math.max(btn:GetFrameLevel(), (close:GetFrameLevel() or 0) + 1))
    return "닫기(×) 버튼 왼쪽"
  end
  btn:SetPoint("TOPRIGHT", host, "TOPRIGHT", -60, -10)
  return "창 오른쪽 위 (닫기 버튼 못 찾음)"
end

local function build()
  local f = _G.LFGBrowseFrame
  if button or not f then return end
  button = CreateFrame("Button", "NiniToolsLFGWhisperButton", f, "UIPanelButtonTemplate")
  button:SetSize(48, 20)
  button:SetText("귓")
  -- 2.12.0: 「메시지 전송」 왼쪽은 창 바깥이라 다른 창(퀘스트 가이드 등)에 가려짐 → 제목줄 오른쪽, 닫기(×) 버튼 왼쪽
  LW.anchorInfo = placeButton(button, f)
  button:SetScript("OnClick", function() LW:Whisper() end)
  button:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("NiniTools 귓", 1, 1, 1)
    local info = resultInfo(selectedResultID())
    GameTooltip:AddLine(LW:Fill(LW:GetDB().text, info), .9, .9, .9, true)
    GameTooltip:AddLine("고른 파티의 파티장에게 보냅니다 · 문구는 니니툴 설정 → 파티 & 매크로", .6, .6, .6, true)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  -- 고른 파티가 바뀔 때마다 버튼 켜기/끄기 (0.3초마다 · 창이 보일 때만)
  local acc = 0
  button:SetScript("OnUpdate", function(_, e)
    acc = acc + (e or 0)
    if acc < .3 then return end
    acc = 0
    LW:Refresh()
  end)
  LW:Refresh()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self)
  build()
  if button then self:UnregisterAllEvents() end
end)
