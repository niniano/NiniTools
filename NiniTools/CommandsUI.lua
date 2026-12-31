-- NiniTools 2.8.25: 명령어 페이지 (사용자 11/30 「디버그 같은 명령어 탭 하나에 다 넣는 것도 좋을 것 같음 · 다 못 외워」)
-- 모듈마다 흩어진 / 명령을 한 페이지에 모아 버튼으로 실행한다. 결과는 원래처럼 채팅창에 나온다.
--   「실행」 = 바로 실행 · 「채팅에」 = 채팅 입력칸에 명령을 넣어 줌 (뒤에 값을 적고 엔터)
-- 그 명령의 모듈이 없는 판(포에버 등)에서는 줄을 보이지 않는다.
local ADDON_NAME, NT = ...
if not NT then return end
local UI = NT.UI
if not UI then return end
local C = UI.C

-- key = SlashCmdList 이름 · arg = 넘길 글 · cmd = 보여 줄 명령 · chat = 채팅칸에 넣기만
-- need = 있어야 하는 NT 모듈 (NT[need]) · also = 같이 있어야 하는 SlashCmdList (예: /nini bang → /nk)
local GROUPS = {
  { col = 1, title = "테스트 · 미리보기", sub = "모양 · 소리를 바로 확인", rows = {
    { "격노 소리 듣기", "NINITOOLS", "shiv test", "/nini shiv test", need = "EnrageShiv" },
    { "중요몹 「!」 모양 보기", "NINITOOLS", "bang test", "/nini bang test", also = "NINIKICK" },
    { "중요몹 「!」 테스트 끄기", "NINITOOLS", "bang stop", "/nini bang stop", also = "NINIKICK" },
    { "차단 알림 미리보기", "NINIKICK", "test", "/nk test" },
    { "전투시간 미리보기", "NINIKICK", "combattime test", "/nk combattime test" },
    { "주변 적 숫자 테스트 (5)", "NINITOOLSENEMYCOUNT", "test 5", "/nec test 5" },
    { "주변 적 숫자 테스트 끝", "NINITOOLSENEMYCOUNT", "test off", "/nec test off" },
    { "Sonar 소리 테스트", "NINISR", "sonar", "/nininsr sonar" },
    { "발밑 효과음 테스트", "NINIMEDIA", "test", "/nm test" },
    { "이름 호출(CallMe) 테스트", "NINICALLME", "test", "/ncall test" },
    { "Navi 채팅 미리보기", "NININAVICHAT", "test", "/navichat test" },
  } },
  { col = 2, title = "상태 · 디버그", sub = "결과는 채팅창 · 디버그는 누를 때마다 켜기/끄기", rows = {
    { "자가진단", "NINITOOLS", "check", "/nini check" },
    { "버그 리포트 복사창", "NINITOOLS", "check copy", "/nini check copy" },
    { "격노 알림 상태", "NINITOOLS", "shiv", "/nini shiv", need = "EnrageShiv" },
    { "격노 목록 (던전 · 몹 · 번호)", "NINITOOLS", "shiv list", "/nini shiv list", need = "EnrageShiv" },
    { "중요몹 「!」 상태", "NINITOOLS", "bang", "/nini bang", also = "NINIKICK" },
    { "차단 상태", "NINIKICK", "status", "/nk status" },
    { "차단 순번 상태", "NINIKICK", "kickstate", "/nk kickstate" },
    { "차단 디버그", "NINIKICK", "debug", "/nk debug" },
    { "차단 디버그 기록 보기 · 복사", "NINIKICK", "log", "/nk log" },
    { "생존기 알림(Naowh) 상태", "NINISR", "status", "/nininsr status" },
    { "생존기 대상 디버그", "NINISR", "targetdebug", "/nininsr targetdebug" },
    { "AoE18 대체 상태", "NINISR", "fallbackstatus", "/nininsr fallbackstatus" },
    { "AoE18 대체 디버그", "NINISR", "fallbackdebug", "/nininsr fallbackdebug" },
    { "EXBoss 프로필 상태", "NINITOOLS", "exboss status", "/nini exboss status", need = "ExbossS2" },
    { "NaowhUI 상태", "NINITOOLS", "naowh status", "/nini naowh status", need = "NaowhUILink" },
    { "공대 메모 캡처 상태", "NINITOOLS", "memo status", "/nini memo status", need = "NoteCapture" },
    { "글꼴 확인", "NINITOOLS", "font", "/nini font" },
  } },
  { col = 1, title = "정리 · 다시 맞추기", rows = {
    { "차단 순번 1번으로", "NINIKICK", "reset", "/nk reset" },
    { "떠 있는 차단 알림 숨기기", "NINIKICK", "hide", "/nk hide" },
    { "주문 경보 켜기 (투명도 0.65)", "NINIKICK", "overlays", "/nk overlays" },
    { "오토 차단 매크로 만들기", "NINIKICK", "automacro", "/nk automacro" },
    { "주시 매크로 캐릭터용으로", "NINIKICK", "focusmacro migrate", "/nk focusmacro migrate" },
    { "GTFO 소리 다시 적용", "NINIMEDIA", "fix", "/nm fix" },
    { "주변 적 숫자 위치 초기화", "NINITOOLSENEMYCOUNT", "reset", "/nec reset" },
    { "Navi 채팅 위치 초기화", "NININAVICHAT", "resetpos", "/navichat resetpos" },
    { "마우스 Navi 초기화", "NINITOOLSNAVI", "reset", "/nnavi reset" },
    { "니니 생존기 프로필 다시 쓰기", "NINISR", "reinstall", "/nininsr reinstall" },
  } },
  { col = 2, title = "창 열기 · 값 넣기", sub = "「채팅에」는 채팅칸에 명령을 넣어 줌 · 뒤에 값을 적고 엔터", rows = {
    { "위치 편집", "NINITOOLS", "edit", "/nini edit" },
    { "새 소식", "NINITOOLS", "news", "/nini news" },
    { "오늘 골드", "NINIGOLD", "today", "/ng today" },
    { "Naowh 리마인더 열기", "NINISR", "open", "/nininsr open" },
    { "EXBoss 프로필 창", "NINITOOLS", "exboss", "/nini exboss", need = "ExbossS2" },
    { "NaowhUI 설치기", "NINITOOLS", "naowh", "/nini naowh", need = "NaowhUILink" },
    { "CallMe 별명 넣기", "NINICALLME", nil, "/ncall alias ", chat = true },
    { "중요몹 「!」 테스트 (초)", "NINITOOLS", nil, "/nini bang test ", chat = true, also = "NINIKICK" },
    { "전투시간 글자 크기", "NINIKICK", nil, "/nk combattime size ", chat = true },
    { "Navi 채팅 글자 크기", "NININAVICHAT", nil, "/navichat font ", chat = true },
    { "글꼴 바꾸기 (SharedMedia 이름)", "NINITOOLS", nil, "/nini font ", chat = true },
  } },
}
UI.COMMAND_GROUPS = GROUPS

local ROW_H = 30
local TOP = 52

local function openChat(text)
  if type(ChatFrame_OpenChat) == "function" then
    pcall(ChatFrame_OpenChat, text)
  elseif ChatEdit_GetActiveWindow and ChatEdit_ActivateChat and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox then
    local eb = DEFAULT_CHAT_FRAME.editBox
    ChatEdit_ActivateChat(eb); eb:SetText(text)
  else
    NT:Print(text)
  end
end

local function available(key)
  return type(SlashCmdList) == "table" and type(SlashCmdList[key]) == "function"
end
local function rowOK(r)
  if not available(r[2]) then return false end
  if r.also and not available(r.also) then return false end
  if r.need and NT[r.need] == nil then return false end
  return true
end

function UI:BuildCommands()
  local p = self:NewPage("CMD")
  local colY = { -8, -8 }

  for _, g in ipairs(GROUPS) do
    local rows = {}
    for _, r in ipairs(g.rows) do
      if rowOK(r) then rows[#rows + 1] = r end
    end
    if #rows > 0 then
      local h = TOP + #rows * ROW_H + 10
      local sec = self:Section(p, g.title, g.sub, colY[g.col], h)
      sec:ClearAllPoints()
      if g.col == 1 then
        sec:SetPoint("TOPLEFT", 16, colY[1]); sec:SetPoint("TOPRIGHT", p, "TOP", -5, colY[1])
      else
        sec:SetPoint("TOPLEFT", p, "TOP", 5, colY[2]); sec:SetPoint("TOPRIGHT", -16, colY[2])
      end
      colY[g.col] = colY[g.col] - h - 10

      for i, r in ipairs(rows) do
        local row = CreateFrame("Frame", nil, sec)
        row:SetPoint("TOPLEFT", 10, -TOP - (i - 1) * ROW_H)
        row:SetPoint("TOPRIGHT", -10, -TOP - (i - 1) * ROW_H)
        row:SetHeight(ROW_H)
        local hl = row:CreateTexture(nil, "BACKGROUND")
        hl:SetAllPoints()
        hl:SetColorTexture(C.panel2[1], C.panel2[2], C.panel2[3], i % 2 == 0 and 0.28 or 0)

        local btn = self:Button(row, r.chat and "채팅에" or "실행", 62, 24, function()
          if r.chat then
            openChat(r[4])
          else
            NT:CallSlash(r[2], r[3])
            UI:RefreshVisiblePage()
          end
        end)
        btn:SetPoint("RIGHT", -2, 0)
        btn:SetWidth(62)

        local cmd = self:Font(row, 9, r[4], C.muted)
        cmd:SetPoint("RIGHT", btn, "LEFT", -6, 0)
        cmd:SetJustifyH("RIGHT")

        local desc = self:Font(row, 11, r[1], C.text)
        desc:SetPoint("LEFT", 6, 0)
        desc:SetPoint("RIGHT", cmd, "LEFT", -6, 0)
        desc:SetJustifyH("LEFT")
        if UI.SingleLine then UI:SingleLine(desc) end

        -- 명령 글자에 마우스를 올리면 그대로 보여 줌 (외워 두고 싶을 때)
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
          GameTooltip:AddLine(r[4], 1, 1, 1)
          GameTooltip:AddLine(r.chat and "「채팅에」: 채팅칸에 넣어 줌 · 뒤에 값을 적고 엔터" or "「실행」: 바로 실행 · 결과는 채팅창", .7, .8, .9)
          GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
      end
    end
  end
  p.contentHeight = math.max(-colY[1], -colY[2]) + 10
end
