NiniTools 2.11.0

NiniTools는 차단/M+, 골드 기록, NSRT 개인 메모, 화면 편의, 사운드/Navi, Naowh Smart Reminders 연동을 한 창에 모은 WoW 통합 편의 애드온입니다.

[메인 메뉴]
- 홈 (2.8.12): 지금 상태 카드 · 빠른 실행 · 최근 기록 · 새 소식
- 골드 내역
- 차단 & 쐐기
- NSRT 개인 메모
- 화면 & 편의
- 사운드 & Navi
- 계정 달력 (2.5.8)
- 명령어 (2.8.25): 테스트 · 상태 · 디버그 명령을 버튼으로
- 우측 상단 버튼: 버전/상태/기본 설정

[주요 기능]
- 차단 담당 징표/로테이션, 중요 시전·생존기 알림, 중요몹 ! 표시
- 중요몹 ! 표시: 그림 클래식(기본)/기울임 · 흰 외곽선 · 주황↔핫핑크 · 기본형/펄스형/강조형, 크기 · 위치(체력바 위 기준 X·Y 이동) + 실시간 미리보기
- 「!」는 쐐기 · 추종자 던전에서 표시 · /nini bang test 로 어디서나 모양 확인
- NiniTools N 브랜드: 설정창 왼쪽 상단은 배경 없는 Wordmark, 우측 설정 버튼은 배경 없는 Round, 미니맵은 설정 버튼과 같은 두 줄 N(미니맵용 굵은 선) 사용
- 전투시간 및 주변 적 숫자 표시
- 따끔 (2.8.22 · 본섭): 쐐기 · 5인 던전에서 딜러·힐러가 어그로를 먹고 적에게 맞으면 내 채팅창 · 화면에 「따끔!!」 (소리 없음 · 화면 글씨 위치 이동)
- Lorrgs 등 메모를 NSRT 개인 메모로 가져오기
- NSRT 메모 보관함: NSRT 프로필이 바뀌어도(나오 /nui install 등) 개인·공용 메모를 골라서 다시 넣기
- 목적지 안내, 채팅 말풍선, 던전 검색, 미니맵/창 설정 (화면 & 편의는 세부 탭으로 나눔 · 2.8.12)
- 위치 편집: 격자 · 붙이기(8px) · 화살표 1px(Shift 10px) · 되돌리기(Ctrl+Z) · 가운데 안내선 (2.8.12)
- 포에버 던전 기록: 판마다 시간 · 골드 · XP · 보스 스플릿 · 화면 패널 (2.8.12) · 새 디자인 · 클래식 던전 보스 목록 (2.10.0)
- 포에버 파티 찾기 「귓」 버튼: 고른 파티의 파티장에게 한글 귓속말 · 문구 바꾸기 (2.10.0)
- 마우스 Navi: 꼬리(궤적) · 죽으면 모습 바뀜 · 둘레 시전바 링 (포에버는 원거리 자동 사격 링도) · 포에버 UI 배율 자동 (2.8.12) · 가운데 반짝임 · 굵은 꼬리 (2.8.13) · 가운데 요정 고르기: 요정 / 직업 요정 코스프레 / 직업 요정 컬러 (2.8.21) · 요정 · 링을 파란 원 한가운데로 · 시전 링 직업색 · 가운데 효과 끄기/효과 1~3 · 요정 둘레 구슬 켜고 끄기 (2.8.23)
- GTFO, 효과음, CallMe 이름 호출, Navi 마우스 커서
- 골드 내역: 현재 소지금 스냅샷, 거래 기록, 필터/검색, 전투부대 은행

[출처 · 고마운 분]
- 마우스 Navi 커서 · Navi 채팅: Untrue 님의 「UntrueUI - Navi Cursor」 위크오라(wago.io · 포에버판 https://wago.io/p7q_rWVGh)의
  모양 · 위치 · 색 · 모델 번호를 참고해 니니툴 코드로 새로 만들었습니다. 위크오라 코드 · 그림 · 소리는 들어 있지 않습니다.
- Navi 꼬리(궤적): Lumen 애드온의 꼬리에서 아이디어를 얻었습니다 (그림은 니니툴이 직접 만듦).
- Navi 는 닌텐도 「젤다의 전설」 캐릭터 이름입니다. 니니툴은 닌텐도 · Untrue · Lumen 과 관계없습니다.
- 포에버 던전 기록의 보스 표(Modules/Combat/DungeonBossData.lua): 지도 번호 · 보스 순서 · NPC 번호 · 영어 이름 · 모델 번호를
  CMaNGOS classic-db (https://github.com/cmangos/classic-db, GPL-3.0) 에서 뽑았습니다. 이 파일은 GPL-3.0 을 따릅니다.
  보스 이름 · 모델은 Blizzard Entertainment 의 것입니다.
- 포에버 던전 보스 한글 이름 표(Modules/Combat/DungeonBossNamesKO.lua): AzerothCore (https://github.com/azerothcore/azerothcore-wotlk, GPL-2.0) 의
  creature_template_locale koKR 에서 뽑았습니다. 이 파일은 GPL-2.0 을 따릅니다.

[Naowh Smart Reminders]
- 도적 프로필: Nini Rogue M+ S2 - Safe Alpha
- 암살/무법/잠행 3특성에 같은 프로필을 연결합니다.
- 쐐기 기본 규칙과 Raid S2 Safe Alpha 기본 체크를 같은 프로필에 구성합니다.
- 레이드 기본 체크는 숫자 seed version으로 최초 필요한 항목만 채우며, 이후 사용자가 Raid Bosses에서 추가한 수동 체크는 보존합니다.
- 레이드 기본값은 교란 중심이며, 영혼살무사 네크잘리의 기원은 그림자 망토로 시드합니다. 자동 회피 레이드 바인딩은 넣지 않습니다.
- Naowh Smart Reminders의 활성 프로필이 실제 ON일 때만 Naowh가 생존기 알림 담당으로 판정됩니다.
- Smart Reminders OFF/미설치/API 준비 전에는 NiniTools 경로를 유지합니다.
- 설정 > 차단 > 생존기 알림에서 'Naowh가 켜져 있어도 NiniTools 생존기 알림 유지'를 선택할 수 있습니다.
- /nini check에서 현재 담당과 판정 근거를 확인할 수 있습니다.
- EXBoss 사용 시 도적 AoE는 EXBoss 음성 뒤 생존기 TTS가 이어집니다.
- EXBoss 미사용/미설치 시 검증된 AoE fallback을 NiniTools가 추적합니다.
- NiniTools 자체 Media/Sounds/Sonar.ogg를 포함합니다.
- 테스트: /nininsr sonar
- 상태: /nininsr status 또는 /nininsr fallbackstatus
- (2.5.7) 내가 고른 Smart Reminders 프로필은 건드리지 않습니다.
  - 기본(auto): 활성 프로필이 비었거나 기본·니니 프로필일 때만 니니 프로필로 맞춥니다. 다른 프로필이 켜져 있으면 그대로 두고, 니니 생존기 알림도 끕니다.
  - /nininsr use (또는 설정 「니니 프로필 쓰기」): 늘 니니 프로필을 씁니다 (예전 동작).
  - /nininsr off (또는 설정 「안 씀」): 니니 프로필을 설치·전환하지 않습니다. /nininsr auto 로 기본으로 돌아갑니다.
  - 니니 프로필 안의 관리 항목(presets·규칙·전문화 연결)은 접속 때마다 NiniTools 기본값으로 다시 맞춰집니다. 내 설정은 니니 프로필을 복사한 다른 이름의 프로필에 하세요.

[전용 매크로]
- NiniTools는 차단 흐름에 필요한 NiniKickFocus / NiniKickAuto 두 개만 관리합니다.
- 범용 매크로 제작은 EllesmereUI 등 외부 편의 기능에 맡깁니다.
- 기존 NiniPotion 매크로는 삭제하지 않지만 NiniTools가 더 이상 생성/수정하지 않습니다.

[설치]
1. 게임을 종료합니다.
2. ZIP 안의 NiniTools 폴더를 World of Warcraft/_retail_/Interface/AddOns/에 넣습니다.
3. 기존 NiniTools를 덮어쓸 때 WTF의 NiniToolsDB는 삭제하지 마세요.
4. 게임 실행 후 NiniTools 설정창과 /nini check로 상태를 확인하세요.

[업데이트 주의]
- 기존 NiniToolsDB를 유지하면 설정과 골드 기록이 보존됩니다.
- 기존 Raid Bosses 수동 체크는 2.5.2의 보존 병합 구조에서 유지됩니다.
- 레이드 seed version은 애드온 문자열 버전과 별개이므로 2.5.2 정식 전환만으로 재시드/초기화되지 않습니다.

[2.5.2 안정성 확인]
- EventDispatcher의 미등록 이벤트 UnregisterEvent 경로 수정 후 ADDON_ACTION_FORBIDDEN 재발 0회 확인.
- /reload, 전투 진입/종료, 쐐기 시작, 특성 변경, 지역 이동 흐름에서 사용 확인.
- Naowh 레이드 기본 체크와 이후 수동 체크 보존 확인.

[배포]
- 현재 정식 버전: 2.8.16
- 최신 변경사항: CHANGELOG_2.8.16.txt (2.8.15: CHANGELOG_2.8.15.txt · 2.8.14: CHANGELOG_2.8.14.txt · 2.8.13: CHANGELOG_2.8.13.txt · 2.8.12: CHANGELOG_2.8.12.txt · 2.8.8: CHANGELOG_2.8.8.txt · 2.8.7: CHANGELOG_2.8.7.txt · 2.8.6: CHANGELOG_2.8.6.txt · 2.8.5: CHANGELOG_2.8.5.txt · 2.8.4: CHANGELOG_2.8.4.txt · 2.8.3: CHANGELOG_2.8.3.txt · 2.8.2: CHANGELOG_2.8.2.txt · 2.8.1: CHANGELOG_2.8.1.txt · 2.8.0: CHANGELOG_2.8.0.txt · 2.7.2: CHANGELOG_2.7.2.txt · 2.7.1: CHANGELOG_2.7.1.txt · 2.7.0: CHANGELOG_2.7.0.txt · 2.6.9: CHANGELOG_2.6.9.txt · 2.6.8: CHANGELOG_2.6.8.txt · 2.6.7: CHANGELOG_2.6.7.txt · 2.6.6: CHANGELOG_2.6.6.txt · 2.6.5: CHANGELOG_2.6.5.txt · 2.6.4: CHANGELOG_2.6.4.txt · 2.6.3: CHANGELOG_2.6.3.txt · 2.6.0 ~ 2.6.2는 2.6.3에 포함 · 2.5.9: CHANGELOG_2.5.9.txt · 2.5.8: CHANGELOG_2.5.8.txt · 2.5.7: CHANGELOG_2.5.7.txt · 2.5.6: CHANGELOG_2.5.6.txt · 2.5.5: CHANGELOG_2.5.5.txt · 2.5.4: CHANGELOG_2.5.4.txt)

[계정 달력 (2.5.8)]
- NiniTools 창 「계정 달력」 탭 · /nini cal
- 각 캐릭이 접속할 때 와우 달력에서 이번 달·다음 달 초대를 읽어 계정 전체를 한 달력에 모읍니다.
- 날짜 칸: 금색 = 받은 초대 · 청록 점 = 내 메모 · 글자색 = 수락/미정/응답 전/거절
- 초대를 누르면 받은 캐릭 · 초대한 사람 · 상태 · 참가자(직업·응답)를 봅니다.
- (2.5.9) 오른쪽 위 초대 목록은 그날 초대 수만큼만 차지하고, 오른쪽 아무 곳에서나 마우스 휠로 참가자 목록을 넘깁니다.
- 접속한 캐릭의 초대는 창에서 바로 수락·미정·거절 (신청형 일정은 신청·미정).
- 참가자 목록은 그 캐릭으로 접속했을 때 읽습니다 (2주 안 일정은 접속할 때 몇 개 미리 읽음).
- 로그 주소: 길드 일정은 길드 로그, 개인 초대는 초대한 사람 로그 · 참가자 이름을 누르면 그 캐릭 로그 (복사 창).
- 날짜 메모는 계정 공용입니다. 지난 초대는 120일까지 남깁니다.
- 와우 기본 달력 창이 열려 있거나 전투 중에는 달력을 건드리지 않고, 닫히거나 전투가 끝나면 읽습니다.
- (2.8.21) NiniAnalyzer(공대 로그 분석기)와 같이 쓰면 계정 달력의 공대 초대를 구글 캘린더 「니니 레이드 (WoW)」에 저장할 수 있습니다.

[WoW 포에버 (2.8.0)]
- 같은 NiniTools 폴더를 포에버 AddOns 폴더에도 넣으면 됩니다. 포에버에서는 NiniTools_Camelot.toc 가 대신 읽힙니다.
- 포에버에서 되는 것: 골드 내역 · 사운드 & Navi(GTFO · 효과음 · CallMe · Navi 커서 · Navi 채팅) · 화면 & 편의(목적지 안내 · 전투 시간 · 파티 입장 인사 · 주시 · 차단 매크로 · 채팅 말풍선 · 미니맵 버튼 · 창 설정)
- 포에버에서 빠진 것: 차단 · 쐐기 · 중요몹 · 주변 적 숫자 · NSRT · Smart Reminders · EXBoss · NaowhUI 연동 · 계정 달력 · 던전 검색 · 전투부대 은행 · 진단
- 목적지 안내: NaowhForever(QoL)가 켜져 있으면 웨이포인트 핀과 겹치므로 처음엔 꺼짐 · 화면 & 편의에서 켜고 끄기

[NSRT 메모 보관함 (2.7.2)]
- NSRT는 메모를 프로필마다 따로 저장합니다. 나오 프로필을 새로 받으면 빈 프로필로 바뀌어 메모가 안 보입니다 (지워진 것은 아님).
- NiniTools가 접속 · /reload 때 지금 NSRT 프로필의 개인 메모 · 공용 메모 사본을 NiniTools.lua(계정 공용)에 남깁니다.
- 지금 프로필에 없는 메모가 있으면 「NSRT 메모 넣기」 창이 뜹니다. 넣을 메모만 체크하고 「선택한 메모 넣기」.
- 같은 이름 메모는 덮어쓰지 않습니다 · 그 프로필에서 지운 메모는 보관함에서도 빠집니다 · 체크 해제한 메모는 그 프로필에서 다시 묻지 않습니다.
- NiniTools 「NSRT」 페이지 아래 「메모 고르기」로 언제든 열 수 있습니다.

[공대 메모 캡처 (2.5.3)]
- 기본은 꺼짐. 설정 & 진단 → 「기록 (분석기용)」에서 「공대 메모 캡처」를 켠 캐릭터만 저장합니다.
- 공대장이 보낸 NSRT 공유 메모를 받은 시각과, 보스를 풀 때마다 그때 켜져 있던 NSRT 공유 메모·MRT 메모를 NiniTools.lua(SavedVariables)에 남깁니다.
- 메모를 읽기만 하고 바꾸거나 다시 보내지 않습니다. 같은 메모는 한 번만 저장(최대 메모 80개 · 기록 600개).
- 켜고 끄기 · 지우기: 설정 & 진단 → 「기록 (분석기용)」 (명령어 /nini memo 도 그대로 됨)
- 저장 파일은 게임 종료나 /reload 때 디스크에 써집니다.

[보스 풀 애드온 부하 기록 (2.8.8 · 본섭)]
- 기본 켜짐. 보스 전투가 끝나고 전투에서 빠지면, 그 풀에서 애드온마다 얼마나 무거웠는지 NiniTools.lua 에 남깁니다.
- 적는 것: 보스 전투 평균(ms/프레임) 상위 8개 · 한 프레임에 5/50/100ms 넘은 횟수(풀 전후 차이) · 애드온 합계 · 그 풀의 전문화.
- 게임 기본 애드온 측정(C_AddOnProfiler)을 전투 밖에서만 읽습니다. 다른 애드온은 건드리지 않습니다. 최근 300풀까지.
- 한 애드온이 한 풀에 50ms 넘은 프레임이 5번 이상이면 채팅에 한 줄 알려 줍니다.
- 켜고 끄기 · 지우기 · 최근 기록: NiniTools 창 오른쪽 위 톱니(설정 & 진단) → 「기록 (분석기용)」

[글꼴 (2.5.4)]
- SharedMedia에 NaowhKR(본문)·GothamNarrowUltraKR(숫자)가 있으면 자동으로 씁니다. 없으면 EllesmereUI 글꼴 → 게임 기본 글꼴.
- 설정 & 진단 → 「글꼴」에서 본문 · 숫자 글꼴을 고릅니다 (자동 포함). UI 다시 불러오기 후 적용.
- 글꼴 파일은 애드온에 들어 있지 않습니다.

[EXBoss · Nini_S2 (2.5.5)]
- 니니의 EXBoss 쐐기 프로필(Naowh 프로필 바탕, 음성만 EXBoss 음성팩으로 교체)을 고를 수 있습니다. 처음 접속 때 한 번 묻습니다.
- /nini exboss (창) · /nini exboss on · off · status · eng
- off 를 쓰면 쓰기 전 쐐기 선택과 음성팩으로 돌아갑니다. 예전 선택이 없던 역할은 EXBoss 설정에서 직접 골라 주세요.
- (2.5.7) 가져온 뒤 새로 생긴 Nini_S2를 이름으로 찾아 탱커·딜러·힐러 세 칸을 직접 맞추고 확인합니다. 이름이 Nini_S2가 아닌 프로필은 절대 이름을 바꾸지 않습니다.
- (2.5.7) 영어 음성팩(EXBOSS-ENG)이 애드온 목록에서 꺼져 있으면 바꾸지 않고 알려 줍니다.
- 한국어 클라이언트는 EXBoss 음성이 기본 중국어입니다. /nini exboss eng 로 영어로 바꿀 수 있습니다.

[/nui install (2.5.5 · 2.7.1 버튼 이름 변경)]
- NaowhUI를 설치한 사람은 「/nui install」 버튼 또는 /nini naowh 로 NaowhUI 설치기를 열어 프로필(EXBoss·BigWigs·Ellesmere·NSRT·Smart Reminders·편집 모드 등)을 적용할 수 있습니다.
- NiniTools에는 Naowh 프로필이 들어 있지 않습니다. NaowhUI(와 NaowhUI_Media)를 먼저 설치하세요.

[진단]
- /nini check
- /nini check copy
- /nini check cpu start [메모]
- /nini check cpu stop
- Enemy Count 암살 목조르기 커버리지: /nec garrote on | off
- 목조르기 커버리지 디버그: /nec garrote debug
