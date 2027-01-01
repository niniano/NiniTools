# NiniTools 다음 버전 할 일

배포 ZIP에는 안 들어가는 메모입니다 (`NiniTools/` 폴더 밖).

## 2.19.0 (2027-01-01 main 에 합침 · 2.18.2 는 따로 태그 안 하고 포함)
- 주운 아이템 값: Modules/Gold/LootValue.lua · NiniGoldDB.loot[날짜][캐릭터][아이템ID]={n,v,link} · 던전 기록 run.loot
- 사용자 12/31: MoneyLooter 참고 · 「2번까지 같이하자. 근데 스톱워치는 필요 없을듯」 → 타이머 · 시작/정지 버튼 없음 · 화면 이름은 「Loot」 (사용자)
- 게임 확인: 포에버/본섭 줍기 줄 인식 · 상점에서 산 것 안 세는지 · 우편 한꺼번에 받기 · 던전 패널 한 줄이 안 잘리는지

## 2.20.1 (차단 알림 방향 · 2027-01-01 사용자)
- 징표 주시 없음 = 모든 차단 타이밍 (EXBoss Kick 그대로 + 중요 시전 TTS 「차단」 · 내 쿨 상관없이)
- 징표 주시 맡음 = 내 것만 · 내 순번에 음성 · 쿨이면 조용 · 다른 몹 Kick 은 끔

## 2.20.0 (2027-01-01 릴리스)
- 블러드 음악: Modules/Media/Lust.lua (본섭만) · 예전 위크오라 wago Pq8Xhp2_9 (음악 40.3초 · 효과음 채널 · 그림 32장 4열 8줄 192px 초당 6장 · 하늘색 %.1f)
- 음악/그림은 저작권 때문에 저장소 · zip 에 넣지 않음 (공개 저장소). 사용자 파일 자리: Interface\\pedrolust
- 감지 = Sated 계열 디버프 GetPlayerAuraBySpellID (블리자드 12.1.5 글에 never-secret 예로 나옴) · 버프 자체는 비밀값
- 사용자가 준 PedroLust 애드온 1.0.0 은 GetSpellInfo · 버프 spellId 비교를 써서 지금 본섭에서 안 될 것으로 보임 (코드는 안 가져옴)
- 게임 확인: 쐐기/레이드 안에서 시작되는지 · 화염 법사/주술사/사냥꾼/기원사/북 각각

## 2.21.0 예정 — 시즌 3 (본섭 12.2 · 2027-02-16 예정, 바뀔 수 있음 · 시즌은 약 1주 뒤)
- 쐐기 8곳 전부 바뀜: Thraegar's Stand · Magisters' Terrace · Maisara Caverns · The Underrot · Iron Docks · Sanguine Depths · The Stonecore · Uldaman: Legacy of Tyr (한글 이름 · 번호는 게임 자료로 확인)
- 바꿀 곳: DungeonSearch.lua dungeons · EnrageShiv.lua ENRAGE · SmartRemindersProfile.lua AOE18 / abilityBindings / 레이드 줄 · TrashAoEFallback.lua
- 새 레이드 = BigWigs TheWorldcore (보스 8 모듈 이미 있음) → tools/check_bw_bindings.py 로 대조
- 12/31 대조: 지금 레이드 19줄 모두 BAR

## 2.18.2 (12/31) — 차단 알림
- 사용자 로그 (2.18.0 · 송곳니의 제단 +14): 주시 시전 19 · 알림 18 (전부 solo-ready · 징표판정 secret) · 뒤쪽은 주시만 바뀌고 시전 시작 0 → 시전 중인 몹 주시를 놓침
- EXBoss TrashCDPreset [588] 송곳니의 제단에 「打断」 음성 0 → 그 던전 Kick 소리는 전부 NiniKick
- 사용자 요청: 전체 음성은 EXBoss 프로필 · 징표 주시를 잡았을 때만 내 순번에 Kick → kickMarkedFocusOnly(기본 켬) · 순번 넘김/초기화 고침
- 고약한 타액 1306381 (원시의 독사 261560) 차단 0/281 · 날카로운 쉭쉭거림 1294557 차단 64 → 스위치 시험용 몹 · EXBoss 에는 1306381 없음
- 파티원 차단 감지 줄이 로그 3개에 0번 → 순번은 INTERRUPTED 의 차단자 값(숨김 포함)으로 넘김 · 게임 확인: /nk debug 「다음 차단 순번」
- 사용자 요청: 주시 없을 때 「!」 시전에 킥 소리 → 중요 여부가 비밀값이라 TTS 「차단」 (kickImportantNoFocus 기본 켬) · 게임 확인 필요
- 근거 로그 12/31 송곳니의 제단 +12: 몹 시전 243 · 차단된 적 있는 주문은 독살 1289416 · 날카로운 쉭쉭거림 1294557 · 대규모 독살 1307567 · 유독한 쇠약 1310358/1310666
- 로그 12/31 송곳니의 제단 +13 (2.18.2 첫 시험): 세모 독사를 발차기(20:37:03.0)로 끊은 뒤 7.1초 · 12.0초 · 16.8초 뒤 고약한 타액에 전부 solo-ready 로 울림 → 쿨 숫자가 비밀값이라 0 으로 읽던 것. isActive/isOnGCD(비밀 아님) + 쓴 시각으로 고침
- 사용자가 쓰는 주요 시전 표시 = Frogv v2 (개굴이 · IsSpellImportant + 차단 가능 = 「!」 와 같은 기준) → 음성을 「!」 그림 스위치와 분리
- 디버그: 전투 끝 「!」 음성 요약 한 줄 (TTS PLAYBACK_STARTED/FINISHED 로 실제 재생 셈). 빈 글자가 재생 이벤트를 내는지는 게임 확인 필요
- 디버그 기록 저장 800줄 (/nk log) — 사용자: 리로드하면 대화창 디버그가 사라짐
- 12/31 게임 확인: 「!」 음성 잘 됨 (사용자) → kickOnlyInterruptible 기본 켬 (사용자 결정 · kickOnlyRev 로 시험판 저장값도 한 번 켬)
- 쿨 고친 뒤 생긴 빈틈: 시전 도중 쿨이 돌아오면 다시 판단 (주시 = 재확인 반복 · 「!」 = 3초 안이면 예약). 12/31 로그 3판에서 쿨 중에 시작한 차단 대상 시전 48번 중 5번이 여기 해당
- 아직 게임 확인 안 됨: 2인 이상 로테 순번 넘김 (지금까지 로그는 전부 단독)
- 정할 것: 주시 없을 때 EXBoss Kick(기본 프리셋 7개 주문: 왕안 3 · 사원 2 · 루비 1 · 투기장 1 · Naowh 프로필은 더 있을 수 있음)과 「차단」 음성이 겹치면 어느 쪽만 낼지

## 2.18.1 (12/31) — 고치기만
- 게임 확인: 쐐기에서 주시 잡고 다른 몹 시전 → Kick 소리 없음 (/nk debug) · 달력 카드 위치 · 전투 뒤 다시 · Navi 미리보기 반짝임 · 포에버 접속 오류 없는지

## (12/14) v2.15.0 은 12/12 68a33bf 에서 이미 릴리스됨 → 그 뒤 10커밋(퀘템 · 입찰 · 귓 · 패널 합치기)은 2.16.0 으로 옮김. 버전 합치기 전엔 꼭 git fetch --tags 로 확인

## 2.15.0 (12/12) — 설정창 세로 세부 메뉴 (새 화면 → 가운데 숫자 · v2.14.0 = cde84a9 는 이미 릴리스됨)
- 출처: 다른 세션 레이아웃 시안 · 패치(NiniTools_2.14.0_Layout.patch) — 패치 = 받은 ZIP 과 바이트 단위 같음 · cde84a9 위에 그대로 적용
- 받은 쪽이 못 돌린 검사: Lua 5.1 58개 · 회귀 테스트 118개 → 전부 통과
- 확인한 것: BuildKick / BuildMedia / BuildQOL 의 모든 칸이 세부 메뉴 map 에 있음 (없으면 group=nil 이라 안 보임 → 테스트로 고정)
  · 홈 카드 대상 칸 defensive · drun · ctimer · fmacro 실제 있음 · viewport:IsShown 으로 페이지 판단하는 곳 없음 · BuildSubNav 는 안 쓰는 옛 코드
- 버전: 패치는 2.14.0 CHANGELOG/News 에 넣었지만 2.14.0 은 릴리스됨 → CHANGELOG_2.15.0.txt · News 2.15.0 로 옮기고 2.14.0 변경 내역은 릴리스 그대로
- 12/12 「Compact & Round」 (다른 세션 ZIP · 8e6e1b7 기반 · 패치 없이 ZIP 만 받음 → ZIP 그대로 들임):
  창 기본 1020×680 · 최소 960 · 사이드바 160(오프셋 176) · 메뉴 38 + 아이콘 18(MenuIcons.tga 128²) · 라운드 창 10 / 칸 6 / 버튼 4
  · UI:Backdrop 이 SetBackdrop(nil) 뒤 모서리 4장 + 띠로 그림 (채움 조각 안 겹침 → 반투명도 이음새 없음) · CornerBorder4/6/10 · CornerFill (32² 무압축 32비트 TGA)
  · 세부 메뉴 쪽 본문 = 창 - 176 - 32 → 기본 812 · 최소 752 (2.14.0 은 984) → 오른쪽 열 474 → 382 · Navi 버튼 줄 왼쪽 22 로 내림 — 고정 x 520 넘는 곳 없음
  · 1220 으로 저장된 시험판 폭만 한 번 1020 (compactLayoutVersion) · 직접 SetBackdrop 하는 던전 대시보드 · 기록 창 · 진단 복사 창 · Navi 이동 손잡이는 아직 각진 모서리
- 12/12 게임 스샷 피드백: 가로 너무 김 → 1020×700 (시험판 폭 >1100 은 compactLayoutVersion 2 로 한 번 되돌림 · 1220 정확히가 아니라 소수점으로 저장돼 있었던 듯)
  · 제목/설명 줄 삭제 (host -50 → -8) · 사이드바 160 → 136 + 이름 줄임 · 상태 칸 색 통일 (bad 만 빨강) · 던전 기록 버튼 한 줄 · 포에버 주시 징표 8개 ChoiceRow · 포에버 자가진단 같은 줄
  · 12/12 18시: 크기 조절 없앰 · 960×670 고정 (게임 962×669) · 그립/저장/마이그레이션 제거 · 「기본 크기로 복원」→「배율 100%로」
  · 디자인 정리: 홈 recent/news 는 SetWordWrap(false) 한 칸에 \n 여러 줄 → 첫 줄만 보임 → fillRows 줄마다 · 버튼 24/26/32 (+목록 17 · 머리줄 20) · 여백 22→18 (접는 칸) · Section 내용 14 · READY 강조색
  · 12/13 포에버 귓: 선택 번호 nil (게임 /run) → idOf(.data/GetData/resultID) + 화면 줄 Selected:IsShown() 스캔 · LW.lastPath 진단
  · 귓 원인: NaowhForever 2.1.1 FinderRoles 가 LFGBrowseFrame 안에 자기 WowScrollBoxList(child.box) + 자기 selectedID → 블리자드 selectionBehavior 비어 있음. 자식 틀의 box/ScrollBox 도 훑게 함 (코드 복사 없음)
  · 퀘템 안내: KeepOrToss 1.2.0 Data.lua 그대로 + Core EvaluateItem 이식 (Modules/QuestItems) · 포에버 TOC 만 · 표시만 (팔기/버리기 없음) · 사용자가 GPL 표 넣기 선택 → LICENSE.txt · NOTICE.txt · X-License · 원본 대조 4222×4 차이 0 (/home/claude/work/qitest/parity.py) · KeepOrToss 새 버전 나오면 Data.lua 통째 교체
  · 2차 스샷: 버튼은 글자폭+24 로 늘어나 잘림 → 이름은 원래대로 · 여백 14(모자라면 8) · 간격 4 + drunLayout 줄바꿈 · 높이는 한 프레임 뒤 다시 잼 · 최근 기록 넘침 → SetBodyHeight · GTFO 210 → 176
- 게임 확인: 라운드 모서리 · 메뉴 아이콘이 깨지지 않는지 (본섭 · 포에버) · 세 페이지 세부 메뉴 · 스크롤해도 왼쪽 고정 · 검색 결과 「페이지 / 세부 메뉴」 · 홈 카드 이동 · 창 1220 (작은 화면에서 배율 맞춤) · 포에버 사운드 & Navi

## 2.14.0 (12/11) — 포에버 던전 기록 페이스 (기능 → 가운데 숫자 · 2.13.1 은 37f7cc3 그대로 따로 태그)
- 사용자 결정: 비교 기준 = 「최고 판」(같은 던전 · 날개, 보스 전부 잡은 가장 빠른 판 = 기록 창 「최고」 와 같은 판) · 2×2 칸 그대로 두고 위에 막대 + 처치 줄
- DungeonRunHistory.lua: DR:BestRun(run) (지금 판 · 기록 수로 캐시) · DR:BestSplit(best, boss, kill) · DR.SameDungeon
- DungeonRunPanel.lua: makeSegBar(보스 칸 · 16명 넘으면 비율 막대) · PaceModel / PaintPace · 칸 -186/-242 · 보스 목록 -331 · 예전 얇은 파란 막대 없앰 · 미니 높이 134
- 참고 로그 (사용자 11/27 · 11/28, 공대원 이름 있어 저장소에 안 넣음): 붉은십자군 수도원 대성당 두 판 (화이트메인 32:47 · 23:28) · 가시덩굴 구릉 5보스 38:19
- 외부 검수 반영: 「지금」 → 「현재 페이스」 (최근 처치 보스의 최고 판 대비 차이라서) · 상세 높이 598px(보스 8 · 배율 125% 면 748px) → 게임에서 보고 필요하면 페이스 칸 간격 줄이기
- 날개: 11/28 로그로 확인하니 수도원은 날개마다 instanceID 189 같음 → 15분 안 다른 날개 입장이 같은 판으로 이어져 도서관 판 하나에 5보스(70분)가 쌓였음
  → DR:SplitWing — 로딩 화면 입장 시각(CheckZone(true) markEntry)을 적어 두고 다른 날개 보스가 보이면 그 시각에서 판을 나눔 (처치 · 골드 · 경험치 · 죽음 같이 나눔)
  → AddLearnedExtras 가 다른 날개 보스를 「표에 없는 보스」 로 붙이던 것 (DR:InDataTable) · BestRun: 날개 모르는 판 · 기록은 비교 안 함
- 외부 검수: 기록 창 PaintHistory 「최고」 에도 날개 미확인 조건 (BestRun 과 같게 · 모르면 「날개 확인 중」)
- Navi 채팅 원본 배치 (사용자 12/11 · UntrueUI - Navi Cursor 4판을 풀어서 확인 — 「Chat Messages 3」 은 SoD판에만 있음):
  dynamicgroup x 0 · y -170 (바깥 그룹 y +3.2) · selfPoint BOTTOM · grow UP · align CENTER · space 2 · 자식 텍스트 13 OUTLINE · justify CENTER
  · Forever판엔 채팅 그룹 없음 (Loot Scroll 만) · Cataclysm판 AFK 「Messages 10 3」 은 y -470 · -488/202 는 네 판 어디에도 없음
  · 옮김 규칙: naviChatLayout ~= 2 이고 X/Y 가 정확히 -488/202(옮기면 소수점이라 안 겹침) → 0/-170 · Norm 지움 · 글자 14 → 13 · 가장 새 메시지 맨 아래
- 게임 확인: Navi 채팅 위치 · 가운데 정렬 · 위로 쌓이는지 · 옮겨 둔 사람은 그대로인지 · 상세 · 미니 모양 · 처음 도는 던전 안내 · 두 번째 판부터 차이 · 다음 보스 늦음 빨강 · 수도원 도서관 → 무기고 → 대성당이 판 3개로 나뉘는지

## 2.13.1 (12/11) — 고치기만 (끝자리) · 외부 검수 P1
- 본섭 차단 매크로 NiniKickFocus · NiniKickAuto 에 MacroOwner 연결: 니니툴이 쓴 본문 그대로일 때만 자동 갱신 · 직접 고친 것 / 기록 없는 같은 이름은 보호
- 기록 없는 기존 매크로: 니니툴이 만드는 본문(주시 = 징표 1~8 · 무징표 전담 9가지 · 오토 = 직업 차단 기술 틀)과 글자 하나까지 같을 때만 인정 → 기존 사용자 매크로가 멈추지 않음
- 강제 교체는 직접 누른 것만: 「주시 매크로 캐릭터용」 · 「오토 갱신」 · /nk focusmacro · /nk automacro
- 본문을 못 읽으면 "nil" 글자로 비교하던 것 → 못 읽음으로 보고 안 덮고 전투 끝난 뒤 다시
- 외부 검수 P2 · P3 도 2.13.1 에 (사용자 「P2·P3 완료하고 릴리스」):
  · DungeonSearch:SeasonCheck() — C_ChallengeMode.GetMapTable 과 버튼 8곳 대조 → 검색 창 열 때 채팅 한 번 + /nini check 경고 · 버튼 자동 추가는 안 함 (새 던전 그룹 번호는 게임 자료로 확인 뒤 손으로)
  · NaviChat — layoutDirty: 메시지 추가 · 삭제 · 글자 크기 변경 때만 줄 배치, 그 사이엔 바뀐 투명도만 SetAlpha
  · 보스 바인딩 = SmartRemindersProfile.lua abilityBindings(쐐기) + ROGUE_RAID_PROFILE_DEFAULTS(레이드) · ImportantCast.lua 와는 별개
    트리거는 bwtimer(BigWigs 막대 번호) → 전투 로그 시전 번호가 아니라 BigWigs · LittleWigs 모듈 번호와 대조: tools/check_bw_bindings.py <clone 폴더>
    12/11 결과: 레이드 19/19 BAR · 쐐기 68 BAR / 나머지는 피해·디버프 번호 짝 (시전 번호 확인된 것은 전부 시전 번호도 묶여 있음) → 바꾼 것 없음
    12/10 레이드 로그로 보면 레이드 줄 중 악성 촉매 · 악성 타액 · 사냥감 포위 등은 보스 「시전」 이 아니라 피해로만 찍힘 — BigWigs 가 그 번호를 막대 키로 씀 · 로그 시전 번호로 바꾸면 안 울림
- 12/11 게임 확인(118073c): 손대지 않은 매크로에 「NiniKickFocus 기록 없음」 · 「NiniKickAuto 직접 고침」 이 뜸
  → 본문을 글자 그대로 비교해서, 게임이 끝에 줄바꿈 등을 붙여 돌려주면 둘 다 잘못 판정 (테스트로 같은 두 문구 재현)
  → MacroOwner MO.Norm / MO.Same (\r\n · 끝 공백 · 끝 줄바꿈 무시) · Kick · Tricks · Forever 비교 전부 교체
  → 다시 확인: 접속 시 두 문구가 안 나와야 함 · 그래도 나오면 매크로 본문 그대로 받아서 비교
- 테스트: tests/test_regressions.py (94개)

## 2.13.0 (12/09 밤) — 포에버 던전 기록 대시보드 (외부에서 만든 zip 을 검토 후 반영)
- DungeonRunPanel.lua (미니/상세 · 8명씩 페이지 · 크기/불투명도) · DungeonRunHistory.lua (최근 30판 · 같은 던전 최고 = 보스 전부 잡은 판끼리)
- 검토로 고친 것: 「다음」 모든 던전에 다시 · 최고 기록에서 중간에 나온 판 제외 · 배율 ≠ 100% 에서 드래그하면 위치 튀던 것 · 지워진 설명 주석 되살림
- 대시보드 바탕은 클릭 안 받음 · 버튼만 클릭 · 위치 이동 중에만 바탕 마우스 (사용자 결정)
- v2.12.0 태그는 7e5997d (게임 확인 뒤) · 2.13.0 은 그 다음
- 테스트: tests/test_regressions.py (59개)

## 2.12.0 (12/09) — v2.11.0 태그(677b7da) 뒤 기능이라 가운데 숫자 올림
- 차단 징표 캐릭터별 (본섭 Kick Core · 포에버) · 이벤트 등록 실패 1·3·5초 자동 재시도 · 파티 찾기 귓 꺼짐 · 빈 이름 검사
- 12/09 밤 인게임: 게임에 2.11.0 이 깔려 있어 징표 캐릭터별이 안 된 것처럼 보였음 (버그 아님) · 포에버 귓 버튼이 창 밖에 가려짐 → 닫기 버튼 옆 · 포에버 /nini check 추가 (ForeverCheck.lua)
- 던전 보스 순서: Modules/Combat/DungeonRouteOrder.lua (손으로 고치는 표 · 공개 공략 기준 · NaowhForever 데이터는 안 씀) · 지금 줄파락만 · 다른 던전은 사용자가 돌다가 「다음」 이 틀리면 추가
- 테스트: tests/test_regressions.py (53개 · 2.13.0 에서 57개) · tests/check_lua51.py
- 다음 시즌 할 일: DungeonSearch.lua 6~9행 쐐기 던전 8곳(Challenge MapID → Activity GroupID)이 고정 → 시즌 바뀌면 새 던전 넣고,
  못 찾는 그룹은 지금처럼 꺼지기만 하니 새 던전 버튼이 안 생김 · C_ChallengeMode.GetMapTable 로 이번 시즌 목록과 대조하는 검사 넣기
- 게임 확인 (추가 검수 E): 위 6개 + 포에버 귓 버튼 표시 · 대상 · 실제 전송 · 본섭 차단/BigWigs · NSRT · Naowh 연동 중 오염 · Secret Value 로그

## 2.11.0 전체 검수 반영 (12/09) — 남은 것
- 외부 검수(H1~H4 · M1~M3 · P1~P3) 중 P2 빼고 반영 · 회귀 테스트: tests/test_regressions.py · 구문: tests/check_lua51.py (Lua 5.1)
- P2 NaviChat 0.03초마다 Layout: 페이드 · 위치가 같이 묶여 있어 게임에서 /nt 성능(AddonPerf)으로 전후를 재고 나서 고치기
- 본섭 차단 모듈(Modules/Kick/Core.lua)의 NiniKickFocus · NiniKickAuto 도 같은 이름 매크로를 소유권 확인 없이 고침 (포에버와 같은 문제)
  → 12/09 결정: 2.11.0 에는 안 넣고 2.11.1 (고치기) 후보. 게임 확인 없이 정식판 직전에 넣으면 길드원 기존 매크로가 「기록 없음」 으로 멈출 수 있음
  · 기준: ① MacroOwner 재사용 ② 기존 매크로는 지금 만들 수 있는 본문과 정확히 같을 때만 자동 승계
    (징표 1~8 × 무징표 전담 켬/끔 × 브리핑 등 focusMarkerMacroBody / 오토 본문이 낼 수 있는 경우를 다 만들어 비교)
    ③ 직접 고친 것 · 기록 없는 것은 자동 덮어쓰기 멈춤 ④ 징표 변경 · 무징표 전담 · 브리핑 전환은 지금처럼 자동
    ⑤ 강제 교체는 「지금 갱신」 만 · LEGACY_FOCUS_MACRO_NAME · 공용→개인 migrate 경로도 같이 확인
- 게임 확인: 1순위 탱커 사망 → 예비 탱커 · 직접 고친 매크로 유지 · 전투 끝난 뒤 갱신 · 도적 두 캐릭 번갈아 접속 · 포에버 징표 바꾸기

## 2.11.0 생존기 알림 표 대조 (12/08) — 남은 것
- Ninjarobot S2 표와 대조: 주문 ID · 영어 이름으로 찾은 규칙 140여 개 중 6곳만 고침 (CHANGELOG_2.11.0)
- 못 맞춘 것: 이름 없는 보스 바인딩 70여 줄 (Naowh 시전 ID ≠ 표의 피해 ID) → 그대로 둠
  · 맞추려면 게임/로그에서 시전 ID ↔ 피해 ID 짝을 모아야 함 (GOLD tools/build_rogue_defensives.py --logs 가 레이드는 한국어 이름으로 별칭을 모음)
- 울라텍 · 똬리 레이드 줄은 BigWigs(GitHub BigWigsMods/BigWigs · TheVenomousAbyss/Ulatek.lua · CoiledAltar.lua)의 타이머 번호로 넣음
  · 게임 확인: Raid Bosses → 울라텍에 5줄이 보이는지 · 심장 시작 때 「교란」 한 번 · 송곳니는 알림 없음(끊을 때 직접 그망)

## 2.10.0 포에버 던전 기록 창 새 디자인 (12/06) — 게임에서 확인할 것: 모험 안내서 보스 목록 · 초상화가 나오는지
- 12/06 울다만 테스트: 초상화 SetTexCoord(가림) 오류 · 한글 이름 툴팁 못 읽음 → 사용자 「초상화 · 킬 타임 없애자」 (줄 = ✓/점 + 이름)
  · 남은 확인: 보스 대상 잡고 /nt 던전 → GUID 가려짐 여부 (죽음의 폐광처럼 포에버가 전투 번호를 바꾼 던전 맞추기)
- 한글 이름 (사용자 「나오는 한글인데 왜 영어」): 툴팁 unit:Creature 링크는 포에버에서 못 읽음 → DungeonBossNamesKO.lua (AzerothCore koKR · GPL-2.0)
  · gen: python3 tools/gen_dr_bosses.py <classic-db.sql> <DungeonBossData.lua> <acore creature_template_locale.sql> <DungeonBossNamesKO.lua>
  · acore: git clone --depth 1 --filter=blob:none --sparse https://github.com/azerothcore/azerothcore-wotlk → data/sql/base/db_world/creature_template_locale.sql
- 파티 찾기 「귓」 (Modules/Social/LFGWhisper.lua · 사용자 「귓 누를 때만」): LFGBrowseFrame.selectionBehavior → resultID → leaderName
  · 게임 확인: 버튼 자리(SendMessageButton/GroupInviteButton 왼쪽) · 파티 고르면 켜지는지 · 귓 나가는지 · LFGBrowseFrame 이 늦게 로드되면 ADDON_LOADED 로 만듦
- 보스 표 (12/06 · 사용자 「목록 다 뜨게 해야지」): Modules/Combat/DungeonBossData.lua = tools/gen_dr_bosses.py 로 만듦
  · 원본 CMaNGOS classic-db Full_DB (git clone --depth 1 https://github.com/cmangos/classic-db) · instance_dungeon_encounters(순서)
    + instance_encounters(creditEntry = NPC) + creature_template(ModelId1) · 날개 나눔은 gen 스크립트의 WINGS
  · Naowh 데이터는 안 씀 (all rights reserved) · Questie 도 라이선스가 애매해서 안 씀
  · 게임 확인: 한글 이름이 툴팁(C_TooltipInfo.GetHyperlink unit:Creature-…)으로 읽히는지 · 수도원 날개가 이름 낱말로 정해지는지 ·
    GetInstanceInfo 10번째(파티 찾기 ID) · GetLFGDungeonEncounterInfo 가 있는지 → /nt 던전
  · 새 던전 9곳 표 넣기: 위키(warcraft.wiki.gg)에 보스 순서는 있음 (수몰 도시 · 크롤독 · 알카즈 · 사자왕 · 검은아귀) · NPC 번호는 보스 문서마다
    (예: Blazeroar 255702) · wowhead 는 글이 비어 읽히지 않음

## 2.9.0 Navi ← 포에버 위크오라 v1.0.11 (12/03)
- 사용자 「어두운 받침 원 · 반짝임 위치 · 파란 원 CircleGlow 60 · 원거리 링 70 · 감정표현 색 해 보자」
  · 위크오라 해독: /home/claude/work/wa1203 (decode.py · wa.json · diff_old_new.txt = v1.0.9 → v1.0.11)
- backdrop: Media/NaviBackdrop.tga (128 흰색 · 알파 원형) · BLEND · 색 (0, 0.008, 0.188) · 50px · NAVI_CENTER · 층 mouseFrame+0 · pulse
  · db.naviBackdrop 0~100 (기본 100) · NT:Get/SetNaviBackdrop · 죽은 모습에서는 숨김
- 감정표현: hooksecurefunc DoEmote · C_ChatInfo.PerformEmote (토큰) → EMOTE_GROUP/EMOTE_TINT · 4초 · orb · circle · coreGlow · db.naviEmoteColor
  · CursorOnUpdate 보다 위에 둬야 함 (local 앞 선언) · /nnavi emote <토큰>
  · 위크오라 「You raise your hand in the air」 는 토큰을 몰라 뺌
- circle 60 · (0, 0.0588, 1) / 포에버 spark (53, 25) · 본섭은 그대로 (53.6, 33.8) / swingRing 70
- SetNaviCursorRingEnabled · GlowEnabled 는 값 안 바꿈 (항상 켬 · 설정 칸 없음)
- 어그로 빨간 원 (사용자 「오! 넣자」 · 리치왕 Zelda UI v1.0.6 해독 /home/claude/work/dl10/zelda.json)
  · aggroGlow 60 · (1,0,0.141) · 층 +4 · UnitThreatSituation(player,target) ≥ 2 · UnitCanAttack · 비밀값이면 끔 · db.naviAggro
  · 이벤트 PLAYER_TARGET_CHANGED · UNIT_THREAT_SITUATION_UPDATE(player) · UNIT_THREAT_LIST_UPDATE(target) · REGEN · TickAggro 0.3초 페이드
  · 게임 확인: 본섭 전투 중 위협 값이 비밀값인지 (그러면 본섭에선 안 뜸) · 포에버
- 게임 확인: 받침 진하기 · 본섭에서도 보기 좋은지 · /웃기 등 한글 감정표현으로 색 바뀌는지 · 포에버 반짝임 자리

## 2.8.26 쐐기 격노 → 걸린 순간 소리 (12/01)
- 사용자 「표 10개를 다 잡자 · exboss 인레이지 음성 가져와서 · 격노 걸린 순간 소리나는 거로 정리」
- EnrageShiv.lua 새로: C_UnitAuras.AddAuraSound(Added, {unitToken, spellID, soundFileName, outputChannel}) · RemoveAuraSound
  · 유닛 = target · boss1~5 · nameplate1~40 (EXBoss AuraSound/Runtime.lua 와 같음) · instanceID 로 그 던전 격노만 (최대 2×46)
  · 등록/해제는 던전 안 · 전투 밖 (InCombatLockdown · C_RestrictedActions) · 던전 밖이면 바로 지움 · REGEN 때 다시
  · 해제 기술 IsPlayerSpell 5938 · 2908 · 19801 · 372048 · 끄면(enrageShiv=false) 지움
  · 소리 Media/Sounds/Enrage.ogg = EXBOSS-ENG/Sounds/enrage.ogg
  · instanceID: 죽음의 골목 2813 · 공허흉터 2923 · 날로라크 2825 · 송곳니 2993 · 왕들의 안식처 1762
  · 굶주림 1306338 은 EXBoss 에 해제 버프로 없음(1306333 贪婪爪击 은 패시브 같음) → 게임 확인
- 뺀 것: EXBoss 시전 → 이름표 단검(Media/EnrageDagger.tga) · TTS 「독칼」 · NSR Trash 예측 규칙(SmartRemindersProfile 2.8.25 로 되돌림)
- 게임 확인: 던전 들어가서 /nini shiv → 「등록 n」 · 실제 격노 때 소리 · 이름표 토큰 등록이 거절되는지
- 디스코드 체인지로그: .github/discord/post_changelog_embed.py (News.lua) · BLUE 는 post_blue_changelog_embed.py (WHATS_NEW)

## 2.8.25 명령어 탭 · TTS 목소리 (11/30)
- 사용자 「tts 선희로 못 바꾸나 · tts 고를 수 있는 칸」 · 「디버그 같은 명령어 탭 하나에 다 넣는 것 · 다 못 외워」
- TTS: Core.lua NT:GetTTSVoices · TTSVoiceID · SpeakTTS · db.ttsVoiceName(이름 저장) · Kick speakDefensive · EnrageShiv speak 가 씀
  · 목록은 C_VoiceChat.GetTtsVoices · 한국어만 보임 · 「Online」 이 든 이름은 뺌 (사용자 게임 확인: 현수 · 인준 · 선희 Online 은 소리 안 남)
  · 남는 것: Heami (Desktop) · InJoon (Natural) · SunHi (Natural) — 로컬 설치 목소리
  · 게임 확인: 선희 Online 목소리로 소리가 나는지 · 미리 듣기 · 목록 칸 위치
- 명령어 탭: CommandsUI.lua (UI.COMMAND_GROUPS) · SlashCmdList 에 없는 줄은 숨김 · 탭 폭 줄임(합 830 < 검색칸 848)

## 2.8.24 쐐기 격노 → 독칼 (11/30)
- 사용자 「니니툴에 알림 해보자 · exboss나 나오리마인더 연동」 · 인벤 도적 게시판 글(ChatGPT 정리, 틀릴 수 있음)은 참고만
- 한밤: 이름표 시전 주문 · 적 버프 = 비밀값 → EXBoss EXBOSS_TRASH_OBSERVED_CAST_START(spellID 실림)만 씀 · 시전 끝은 UNIT_SPELLCAST_SUCCEEDED 의 unit 만 봄
- EXBoss v26.11.28 소스 확인(사용자 업로드): TrashCDPreset 의 voice1Label 「激怒」 = 269976 · 1293464(세스랄리스 暴怒云气 积攒电荷) · TrashCDData 에 1294770(密谋小径 破坏魔惩罚者 魔化狂乱)
  · 이벤트 payload: spellID · unit(nameplateN) · npcID · mapID · totalDuration(남은 시전) → 시전 끝 창으로 씀
  · Fel Rage 1214922 · Bestial Wrath 1246865 · Ravenous Claws 1306338 · Mother's Wrath 1238053 은 EXBoss 데이터에 없음 → 못 잡음
  · 실행 중 _G.EXBOSS_TRASH_CD_PRESET 에서 「激怒」 항목을 더 읽음
- NSR 1.4.31 에는 격노 관련 기능 없음
- 이름표 밑 이펙트(밑불꽃) 만들었다가 사용자 「밑에 독칼 · 곧 격노 없애고 기존처럼 아이콘 · 배경 없앤 버전」(11/30) → 되돌림
  · 아이콘 = Media/EnrageDagger.tga (직접 그린 흰 단검 · 「!」 같은 광택 · 어두운 테두리) · 상태 색으로 물들임 · 고리 · 원형 마스크 · 글자 없앰
- 사용자 「이름표 위에 중요몹 느낌표처럼 아이콘」 → 이름표 체력바 위 「!」 오른쪽 46px · ImportantCast 의 체력바 찾기 · X · Y 를 NiniKick.ImportantCastHealthBar/Offsets 로 내보내 같이 씀
- 인게임 확인: 아이콘 위치 · 크기(40) · 시전 끝 이벤트가 같은 이름표의 다른 즉시 시전에 잘못 걸리는지 · 내 독칼 뒤 대상 비교(비밀값이면 최근 것 끔)

## 2.8.23 Navi 가운데 맞춤 (11/29 · 사용자 패치 NaviFix_Patcher 를 소스에 반영)
- 사용자가 만든 2.8.22 패처(Apply-NiniNaviFix.ps1)와 같은 바꿈 · 시전 링 직업색은 처음 쓸 때 읽음(접속 직후 직업을 못 읽어도 다음 시전에 반영) · CUSTOM_CLASS_COLORS 먼저
- 코스프레 무게중심 13개는 Media/NaviClassCosplay/*.tga 알파 무게중심과 일치 확인 (±0.1px)
- 사용자 「요정 싸고 있는 얇은 동그란 막 없어졌네」 → 2.8.21 dim=0 이 구슬까지 끔 · 구슬만 따로 naviFairyOrb (기본 켬) · 3D 빛은 계속 끔
- 인게임 확인 필요: 구슬 켠 채 요정이 하얗게 번지는지 · 직업 컬러 요정 위치 · 죽은 모습(가운데 기준이 모델 → 파란 원으로 바뀜) · 포에버 반짝임 −6px

## 2.8.22 따끔 (11/26~27 · 시험판 ouch-test1~3 · 로컬 브랜치 ouch-test)
- test1(공대): UNIT_COMBAT 은 비밀 값 아님 · 공대 쫄 광역 물리기(야만적인 고함 · 칼날 부채 · 피 채취)에도 울려 너무 잦음
- test3(송곳니의 제단 +12 · 11/27): UnitThreatSituation 비밀 아님 · 어그로 판단 정확(18:52 26초 몹에게 맞을 때만) · 적 이름표 대상은 전부 비밀
  · 쐐기 안 SendChatMessage SAY = ADDON_ACTION_BLOCKED 7/7 → 나만 보기(채팅창 + RaidNotice 가운데) · 소리 없음 (사용자)
  · 말하기는 쐐기 밖 5인 던전만 선택 · 막히면 그 접속 동안 말하기 끔
  · 사용자 「따끔!! 위치이동 안돼」 → RaidWarningFrame 대신 자체 글씨 NiniToolsOuchFrame (위치 이동 · 편집 모드 · 초기화 · 1.4초 + 0.6초 사라짐)
  · 사용자 「글자가 점점 커지네 · 크기조절」 → fontSize 14~60 (처음 26 · 34 → 26) · 설정 −/+ (누르면 바로 보여 줌)
- 남은 것: 「가운데 반짝임」 미리보기(UI.lua pvModel)는 2.8.23 으로

## 2.8.21 Navi 직업 요정 (11/23~24 · 시험판 test1~9 · wow-personal navi-class-mockup)
- 「가운데 요정」 = 요정(Aura87) · 직업 요정 코스프레(NaviClassCosplay · 시안 11 · 직접 그림) · 직업 요정 컬러(NaviClassColor · 사용자 제공 그림)
- 모든 요정: 3D 빛(모델) · 가운데 파란 구슬 끔 (dim 0) · 요정 +5 · 0.9 (사용자: 인게임에서 하얗게 묻힘 → 「가운데 빛 모두 끄기」)
- 컬러: BLEND · 1.4배 · 직업별 크기 보정(COLOR_CLASS_FIX) · 그림 무게중심으로 기본 요정 자리 맞춤(COLOR_CENTER)
- 죽은 8자: 화면 가운데 고정 · Spiral 프레임당 1번
- 시험판 값(class · class9 · class10 · class11)은 cosplay 로 · naviFairyTestClass 지움

## 2.8.21 (다음 버전업 때 넣기 · 2026-11-23 사용자 「다음버전업할때 넣자」)
다른 AI 검토(2.8.20) 중 맞는 것만. 모델 9개 「연구실」 · SetModel 결과 검사 · 임시값 저장은 안 함 (2.8.16 에 4개만 남기기로 정함)
- [x] 포에버 링 문구: UI.lua 3158 「Navi 둘레 시전바 · 자동공격 링」 → 「시전바 · 원거리 자동 사격 링」 · 1469 검색어 · NaviCursor.lua 머리 주석(8 · 378 · 476 · 683)
- [x] README_KO.txt: 첫 줄 2.8.16 → 현재 버전 · 「포에버는 자동공격 링도」 → 원거리 자동 사격 링
- [x] (2.18.1) 설정창 Navi 미리보기(UI.lua ~3214 pvModel 166890)에 고른 반짝임 모델도 그리기 (SparkModelID · 끄기면 안 그림 · 포에버 빛줄기 165816)
- [x] 죽은 나비 8자 좌표: 프레임마다 Spiral() 을 ApplyAnchor 마다 다시 계산 → 한 프레임에 한 번 계산해 같이 쓰기 (체감은 작음)
- [x] 계정 달력 ↔ 분석기 안내 (2026-11-23 사용자): NiniAnalyzer(BLUE 1.0.16~)와 같이 쓰면 계정 달력 공대 초대가 구글 캘린더 「니니 레이드 (WoW)」에 저장된다고 적기
      · README_KO.txt [계정 달력] 단락 끝 한 줄 · 2.8.21 새 소식 카드 (본섭만 · 포에버는 계정 달력 없음) · 디스코드 체인지로그 한 줄 (제품명 영어: NiniAnalyzer)

## 2.8.20
- 포에버 ADDON_ACTION_FORBIDDEN (CLEU 등록 막힘 · 22x) → CLEU 안 씀 · test6 근접 링 공격 속도 주기 → UnitAttackSpeed 비밀 값(232x) → 포에버 근접 링 뺌 · plainNum 으로 시전/원거리만

## 2.8.19
- 죽은 모습(166351) 가운데 너무 밝음 (사용자 스샷) → modelAlpha 1 → 0.45 · orb 흰 0.51 → 분홍 (1,0.62,0.78) 0.28 · 더 어둡게 원하면 modelAlpha 부터
  → test1(45%)도 하얗게 번짐 (모델이 빛을 겹쳐 그림) → 사용자: 「가운데 빛 아예 없애기」 → dead.model = nil (ClearModel) · orb 0
  → test2: 「링이 없어졌다」(신성 보호막 모델이 링 역할이었음) → deadRing: NaviRing.tga 분홍 46px ADD · 시전 링과 같은 자리
  → 사용자가 위크오라 문자열 다시 줌 → 풀어 보니 죽은 모습 겹침 순서가 다름: 모델 → 공 65 → 분홍 원 50 BLEND → Aura87 요정 → 분홍 빛 30 ADD .65
    니니툴: 요정(background) 맨 아래(+1) · 분홍 원 ADD → 하얗게 번짐. → 죽을 때 요정 +5 · 원 BLEND 50 · 공 65 · deadCore 추가 · 모델 0.9 · deadRing 뺌
    (위크오라 죽은 모습은 커서 한가운데 · 니니툴은 2.8.16 부터 평소 자리 유지)
  → 「원본은 죽으면 나비가 막 움직이지?」 → 위크오라 죽은 묶음 전부 preset spiralandpulse = 이동만 (6초 · x/y 100 · WeakAuras Prototypes.lua 의 식) → Shift() 에 Spiral() · 죽은 동안 매 프레임 ApplyGeometry

## 2.8.18
- /rl · /기 리로드 (UI.lua · PLAYER_LOGIN 때 다른 애드온이 안 쓰는 것만) · 사용자: 본섭은 되는데 포에버는 안 됨
- Navi 반짝임 -6px 는 포에버만 (사용자: 본섭은 2.8.16 이전 자리가 맞았음 · 반짝반짝 · 비전 모으기)

## 2.8.17
- 골드: 포에버 11/20 부터 GetRealmName() == "" → "-니니" 키로 따로 쌓임 (사용자 WTF: 171건 · 34g) → realmName() 빈 값 무시 · 같은 이름 하나면 기존 서버 키 이어 씀 · mergeBlankRealm (거래 char 옮김 · db.mergedKeys · goldBackupMerged)
  같은 이름 캐릭이 서버 여럿이면 고르지 않음 → "Unknown-이름" (포에버 서버 하나라 해당 없음)

## 대기 (버전 미정)
- [x] 포에버 UI 배율 자동: 2.18.1 에서 없앰 (사용자 12/31) · UIScale.lua 는 켜 뒀던 사람 배율 되돌리기만 → 몇 버전 뒤 파일 · Camelot TOC 줄 삭제
- 대기: 사용자가 포에버에 LittleWigs 설치 + BigWigs 승리·초읽기 소리를 뜌미로 설정함 (11/9) → 다음 인던에서 소리 나면 이 항목은 안 함
- 포에버 인던 네임드 킬 → 「뜌미 승리」 소리 (사용자 요청 · 2.8.4 의 「인던 관련」 한 가지가 이것)
  · 본섭은 이미 됨: 니니툴은 LSM 에 「뜌미 승리」만 등록하고, 소리는 BigWigs 승리 소리 설정이 냄 → 본섭은 건드리지 않음
  · 포에버 먼저 확인: BigWigs 옵션 승리 소리를 「뜌미 승리」로 고르면 되는지 (니니툴이 포에버에서도 등록함)
  · 인던 보스 모듈(LittleWigs)이 없어 BigWigs 가 안 울리면 → 니니툴 Camelot 전용으로 ENCOUNTER_END 성공 + 던전(party)일 때 재생
  · BigWigs 가 이미 울린 킬은 건너뛰어 두 번 안 나게 · 켜고 끄는 스위치

## 2.8.16
- coreGlow(가운데 하늘색 빛): 2.8.13 은 요정(+2) 위(+5) · 100% 라 요정 가운데를 파랗게 덮음 (11/20 사용자 스샷) → 요정 뒤(+1) · 45% (사용자: 「요정 뒤에 깔리게 약하게」) → 10% (사용자 11/20 릴리스 직전)
- 죽은 모습 shift=false (평소 자리 · 사용자 11/20) · 반짝임 숨김은 form.dead 로
- 포에버 = 2.8.12 + conjureitem 100% · 본섭 기본 = 끄기(2.8.12 모습) · 「가운데 반짝임 효과」 드롭다운으로 시험 (db.naviSparkModel · NT.NAVI_SPARK_CHOICES)
  후보 FileDataID 는 wowdev/wow-listfile community-listfile.csv 에서 찾음 (모델 위치 · 크기는 conjureitem 과 같게 시작 · 실게임에서 사용자가 골라 보고 알려 주기로)
  165816 conjureitem · 1709417 cfx_mage_arcaneprecastgeneric_precasthand · 1710678 cfx_priest_holyprecastbluegeneric_precasthand ·
  5054341 10gfx_arcane_precasthands · 3090068 cfx_kyrian_mage_arcane_precast · 794764 fill_arcane_precast_01 · 165817 conjureitemcast ·
  6907664 11fx_arcanesparkles01 · 5876234 11fx_sparklysparkles01
  (참고: Navi 요정 166890 = spells/slam_impact_chest.m2 · 죽은 모습 166351 = spells/holyprotection_chest.m2)
- 사용자 시험 후 (11/20): 끄기 · 반짝반짝(5876234) · 비전 양손 모으기(5054341) · 비전 반짝이(6907664)만 남김 · 포에버에도 같은 드롭다운 + 빛줄기(165816, 포에버 기본)
  예전 시험판에서 고른 값이 목록에 없으면 기본으로 (SPARK_OK) · 포에버 확인(11/20 영상): 비전 양손 모으기 · 반짝반짝 나옴 · 비전 반짝이는 텍스처 없어 체크무늬 → 포에버 목록에서 뺌(retailOnly)
- 사용자: 포에버 비전 양손 모으기 위치가 안 맞음 (11/20 영상: 고리가 요정보다 약간 아래) → 효과 위치 ←→ · ↓↑ 슬라이더 (db.naviSparkOffset[id], 픽셀)
  → 사용자: 「모두 0 / -6 으로 위치 고정」(11/20) · 슬라이더 빼고 SPARK_FIX (0, -6) 모든 효과 · 본섭 · 포에버
- 홈 부하 카드 숫자 먼저 · EllesmereUI → EUI

## 2.8.15
- 사용자: 시험판(효과 2배 · coreGlow 뺌 · 뒤 요정 겹) 폐기 → NaviCursor.lua · UI.lua 를 v2.8.13 으로 되돌림 (가운데 빛 슬라이더 제거)
- 본섭만 conjureitem 틀 1.3배 (RETAIL_SPARK_SCALE) · 빛 모이는 가운데(모델 baseY) 기준으로 위치 보정
  (사용자 뜻: 「요정 바깥 원 안으로 빛줄기가 모여 뱅그르 터지는 것」 크기만 조금 크게)
- CHANGELOG_2.8.14.txt 가 v2.8.14 에 빠져 있었음 → 지금 추가

## 2.8.14
- Navi 「가운데 빛」 밝기 슬라이더 (naviGlowAlpha 20~100 · 기본 60): background · orb · coreGlow 알파에 곱함 (11/19 본섭 영상: 파란 빛이 요정 모양 가림)
- 본섭에서 conjureitem(165816) 빛줄기가 포에버처럼 안 보임 (사용자 본섭 영상) · 포에버는 잘 나옴 → 본섭용 대체 효과는 미정

## 2.8.13
- v2.8.12 태그(1a5f2a2) 이후 고친 것들 (11/19)
- 검토 반영 (11/19 다른 AI 검토): 보관함 전문화 연결(PersonalReminderSpecs) · 고른 칸 보관 · 복원 /
  메모 전부 사라짐 = 덮어쓰기 (1개 프로필) / Navi 끌 때 꼬리 · 링 즉시 정리
- Navi 꼬리 굵게 (NaviSpark 44px · 0.7초 · 간격 12 · 드리프트 · 40개)
- Navi 가운데 반짝임 = spells/conjureitem.m2 (165816, 포에버 위크오라 Navi Glow Alive 11 과 같은 위치 · 크기) + CircleGlow 30 하늘색
  (처음 만든 자작 별빛 · 모이는 고리는 사용자 영상 보고 이걸로 바꿈)

## 2.8.12
- 홈 페이지(HomeUI.lua): 상태 카드(본섭 NSRT 메모 · 생존기 담당 · 골드 · 마지막 풀 부하 / 포에버 골드 · 던전 기록 · 전투 시간 · 매크로) · 빠른 실행 · 최근 기록 · 새 소식
- 위치 편집: 붙이기 8px · 화살표 1px(Shift 10px) · Tab · Ctrl+Z 되돌리기 · 고른 표시 테두리 · 가운데 안내선 · 좌표
- 화면 & 편의 세부 탭 (UI:AccordionGroups · db.subTabs)
- NSRT 보관함: 한꺼번에 사라지면(3개 이상 또는 2개 이상 & 절반 이상) 보관함에 남김 · 1~2개는 지운 것으로
- 포에버 던전 기록 (Modules/Combat/DungeonRun.lua · Camelot TOC 만)
- 마우스 Navi: 꼬리 · 죽은 모습(모델 166351 · 분홍) · 시전 링 / 포에버 자동공격 링(CLEU) · 그림 NaviRing/NaviDot 자체 제작
  (11/19 사용자: 포에버 UntrueUI Navi 위크오라는 안 쓰고 이것만. 위크오라 코드 · Fairy/NaviTarget 그림 · 젤다 소리는 안 넣음)
- Navi 출처 표기 (11/19 사용자 제안): NaviCursor/NaviChat 머리 주석 · README_KO 「출처 · 고마운 분」 · 설정 Navi 미리보기 아래 한 줄
- 포에버 UI 배율 자동 (Modules/Media/UIScale.lua · 768/세로 · 기본 꺼짐)
- 목조르기 커버리지에 파열 추가는 안 하기로 (11/19 · 추적하는 오라가 늘수록 이름표 오라 훑기가 늘어 부하 · Naowh Dot Coverage 끄고 끊김 없어짐)

## 2.8.11
- 부하 기록 PeakTime 은 세션 누적 → Snapshot 에 peak 저장 · 풀 끝에 더 커졌을 때만 r.peak · p.peakPerPull 없는 예전 기록은 최대 숨김
  (사용자 11/15 붙여 준 기록에서 707.7/235.2/183.2 가 모든 풀에 반복)

## 2.8.10
- 부하 기록 창 「복사용 글」 (사용자 11/15: 「부하 기록은 텍스트로 못 긁네」) · EditBox 읽기 전용 · 애드온 전부

## 2.8.9
- 사용자 11/13~14 스크린샷 예약 2건 + 「전체적으로 보완할 것 훑어보기 → 보완 ㄱㄱ」
  · UI:DropdownRow 한 줄 글 + width 인자 (글꼴 2줄만 240px) · 글꼴 항목 「자동」
  · UI:ScrollArea (작은 칸 공용 스크롤 · 가는 막대 · 내용 짧으면 숨김) → 골드 캐릭터 목록 · NSRT 메모 칸 · 메모 넣기 창
  · UI:CheckBox · 메모 넣기 창/자가진단 창 닫기 버튼 니니툴 모양
  · 페이지 이름 한글 (차단 & 쐐기 · 골드 내역) · 영어 채팅 안내 한글
  · 골드: 상점 방문(MERCHANT_SHOW~CLOSED) 한 번의 판매/구매를 한 줄로 (entry.visit · n · detail 「상점 · n건」)
  · 설정 & 진단: 「부하 기록 보기」 창 (UI:ShowPerfLog) · 유지관리 버튼 3개 (주문 경보 켜기 · 적 숫자 테스트 · 주시 매크로 캐릭터용)
  · 2.8.3 이전 CHANGELOG → docs/changelog (배포 ZIP 밖)
- 릴리스 후 보강 (사용자 11/14 「2.8.9로 작업 가능?」 · 같은 2.8.9 로 다시 냄)
  · UI:Toggle 흐림: row:SetAlpha 를 가로채 글자만 투명 · 스위치는 불투명 + 바탕색과 섞은 색 (원 겹침 수정)
  · 설정 & 진단 2단 배치 (왼쪽 버전 · 현재 환경 260px / 오른쪽 유지관리 · 글꼴 / 아래 기록 224) · contentHeight 약 514
- 안 한 것 (남김)
  · 슬라이더 2곳의 OptionsSliderTemplate: 끌기 안정성 때문에 일부러 쓰는 것 (손잡이 · 선은 이미 니니툴 모양) → 그대로
  · EXBoss 프로필 창 버튼: UI:Button 이 있으면 이미 니니툴 모양 (기본 버튼은 비상용) → 그대로
  · /nini check cpu: 부하 기록과 겹치지만 자가진단 코드에 깊이 섞여 있어 이번엔 그대로 둠 (다음에 정리할지 사용자 확인)
  · /nk debug · /nk kickstate: 개발용이라 버튼 안 만듦

## 2.8.8
- 보스 풀 애드온 부하 기록 (Modules/Perf/AddonPerf.lua · 본섭 TOC만 · 기본 켜짐): C_AddOnProfiler EncounterAverageTime 상위 8 · CountTimeOver5/50/100Ms 풀 전후 차이 · 전투 밖에서만 읽음
  (사용자 11/13: 울라텍 6·7트 암살 끊김 원인 확인 — 로그상 내 디버프 동시 90개 · 잠행 판 3배 → 이름표 애드온 의심 · 측정으로 확정하려고)
- 저장: NiniToolsDB.modules.addonPerf.pulls[] = {at, enc, name, diff, spec, char, success, dur, allAvg, appAvg, addons[{a, avg, peak, n5, n50, n100}]}
- 다음: GOLD 분석기에서 WTF 의 addonPerf 를 트라이에 붙여 보여 주기 (풀 시각으로 맞춤)
- 릴리스 전 보강 (사용자 11/13 「명령어 다 외워서 치기 어려움 · 박스나 온오프로」): 설정 & 진단(TOOLS) 페이지에
  「기록 (분석기용)」 스위치 3개(부하 기록 · 부하 알림 · 공대 메모 캡처) + 최근 기록 글 + 지우기 버튼(두 번 눌러야) ·
  「글꼴」 드롭다운 2개(본문 · 숫자 · 자동) · 「유지관리」 자가진단 버튼 · 채팅 안내에서 명령어 표시 뺌 (명령어 자체는 그대로 동작)

## 2.8.7
- NSRT 개인 메모 넣기: 같은 전문화라도 넣는 메모에 있는 줄 종류(스킬/글자)만 교체 (사용자 11/12: 울라텍 큰 알 글자 메모를 넣자 잠행·암살 쿨기 줄이 지워짐)
- 메모 캡처: NSRT_REMINDER_CHANGED 콜백이 (owner, 이벤트, 개인, 공유) 로 와서 개인 메모를 공유 메모로 적던 것 수정
- 참고 (안 고침 · NSRT 쪽): 풀 전 개인 메모 자동 불러오기는 NSRT 지역표(BossData PrePullEncounterZones) · 레디체크/풀카운트 때만. 못 찾으면 ENCOUNTER_START 때 불러옴

## 2.8.6
- NSRT 개인 메모: 보스 정보 없는 Lorrgs 메모(Name:Unknown · EncounterID 없음) → 보스 고르기 · 난이도 단추 · 기본값 = 이번 접속 마지막 레이드 풀 (사용자 11/10 스크린샷)

## 2.8.5
- 레이아웃 보완 (사용자 2026-11-09 「추천은 빼고 니니툴이랑 분석기 레이아웃 보완」)
  · 설정 검색 (UI.lua BuildSearchBox · 접는 항목 · 섹션 · SEARCH_KEYWORDS)
  · 새 소식 카드 (News.lua · modules.news.seen · 첫 설치는 안 띄움)
  · 위치 편집 모드 (EditMode.lua · 각 기능 잠금 API 호출 + 격자 · 전투 시작 시 자동 종료)

## 2.8.4
- 포에버 주시 · 차단 매크로 자동 생성 (Modules/Kick/ForeverMacros.lua · NiniKickFocus 징표 아이콘 고정 · NiniKickAuto)
- 포에버 파티 인사: 남의 파티에 들어갈 때만 (내가 파티장이면 안 함 · 인스턴스 그룹은 함)

## 2.8.3
- 포에버 파티 입장 인사 「안녕하세요.」 (Modules/Social/PartyGreeting.lua · Camelot TOC 전용 · 본섭 규칙과 같음)

## 2.8.2
- 포에버 전투 시간 (Modules/Combat/CombatTimer.lua · Camelot TOC 전용 · 화면&편의 「전투 시간」)

## 2.8.1
- 포에버 목적지 안내: showInGameNavigation=0 이어도 표시 (포에버 기본 0)

## 2.8.0
- WoW 포에버 지원: NiniTools_Camelot.toc (16001 · camelot) · NT.FOREVER · 포에버 메뉴 = Gold · 화면&편의 · 사운드&Navi
- 포에버 기능 추가는 플레이하면서 결정 (사용자 2026-11-07)

## 2.7.2
- NSRT 「메모 보관함」 (개인 + 공용): NSRT에 있는 개인 메모 · 공용 메모 사본을 NiniTools 계정 DB에 둠.
  NSRT 프로필이 바뀌어 없는 메모가 생기면(나오 /nui install 등) 접속 · /reload 때 「NSRT 메모 넣기」 창 → 넣을 메모만 체크.
  같은 이름은 덮어쓰지 않음 · 그 프로필에서 지운 메모는 보관함에서도 뺌 · 체크 해제한 메모는 그 프로필에서 다시 안 물음.
  NSRT 페이지 아래 「메모 고르기」 버튼으로 언제든 열기. (실제 저장 파일: Naowh → Naowh 2 2 개인 20 + 공용 2 확인)

## 2.7.1 에서 끝남 (2026-11-06)
- Navi 커서 링 · 반짝임 토글 없애고 항상 켬
- 버튼 이름: 「/nui install」 · 「그래픽 최적화」
- □ 기호: 검색 돋보기 · Navi 미리보기 커서 · 드롭다운 화살표 · NSRT 결과 ✓/✕
- NSRT 12.1.33 전문화별 개인 메모 대응
- 「!」 EllesmereUI 이름표 체력바에 직접 붙이기

## 보류
- EllesmereUI 차단 추적기(쐐기 · 기본 꺼짐)와 겹침 옵션: NiniTools 「Interrupt & M+」는 파티원별 쿨 막대가 아니라
  「내 차단 차례」 알림이라 겹치지 않음 → 넣지 않음. 길드원이 둘 다 켜서 헷갈린다고 하면 다시 보기.
