-- NiniTools 2.8.5: 새 소식 카드.
-- 업데이트한 뒤 처음 접속하면 바뀐 내용을 카드로 한 번 보여 준다. 제목줄의 버전 글자를 누르면 다시 볼 수 있다.
-- 처음 설치한 사람에게는 띄우지 않는다 (저장된 설정이 하나도 없으면 첫 설치로 본다).
-- 내용은 CHANGELOG_x.txt 를 줄인 것. flavor: "forever" 는 포에버에서만, "retail" 은 본섭에서만 보인다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools

local NEWS = {
  { version = "2.20.1", flavor = "retail", cards = {
    { title = "쐐기: 중요 시전 「차단」 음성", lines = {
      "맡은 징표 주시가 없을 때 나오는 중요 시전(「!」) 「차단」 음성이 이제 내 차단 기술이 쿨이어도 나옵니다.",
      "징표 있는 주시를 잡으면 예전처럼 내 순번에만, 내 차단이 준비됐을 때만 알립니다.",
    } },
  } },
  { version = "2.20.0", flavor = "retail", cards = {
    { title = "블러드 음악", lines = {
      "블러드가 걸리면 내 음악 파일을 틀고, 도는 그림과 남은 시간을 보여 줍니다.",
      "음악과 그림은 들어 있지 않습니다. 사운드 & Navi › 경고·효과음 › 블러드 음악에 적힌 폴더에 직접 넣어 주세요. 파일이 없으면 아무것도 나오지 않습니다.",
    } },
  } },
  { version = "2.19.0", flavor = "retail", cards = {
    { title = "골드 내역: Loot", lines = {
      "주운 아이템을 상점에 팔면 얼마인지 따로 보여 줍니다. 골드 내역의 「Loot」 버튼을 누르면 값이 큰 순서로 나오고, 오늘 · 7일 · 30일 · 90일을 누르면 거래 내역으로 돌아갑니다.",
      "상점가 기준이고 골드 합계에는 더하지 않습니다. 이 버전부터 줍는 아이템만 셉니다.",
      "골드 페이지는 이제 위쪽 금액 칸까지 접속한 캐릭부터 나옵니다. 「전체 캐릭터」 나 다른 캐릭 이름을 누르면 바뀝니다.",
    } },
  } },
  { version = "2.19.0", flavor = "forever", cards = {
    { title = "골드 내역: Loot", lines = {
      "주운 아이템을 상점에 팔면 얼마인지 따로 보여 줍니다. 골드 내역의 「Loot」 버튼을 누르면 값이 큰 순서로 나오고, 오늘 · 7일 · 30일 · 90일을 누르면 거래 내역으로 돌아갑니다.",
      "상점가 기준이고 골드 합계에는 더하지 않습니다. 이 버전부터 줍는 아이템만 셉니다.",
      "골드 페이지는 이제 위쪽 금액 칸까지 접속한 캐릭부터 나옵니다. 「전체 캐릭터」 나 다른 캐릭 이름을 누르면 바뀝니다.",
    } },
    { title = "던전 기록: 아이템까지 넣은 수익", lines = {
      "패널에 주운 아이템 값과, 골드까지 합친 시간당 금액이 한 줄로 나옵니다. 마우스를 올리면 아이템 목록이 보입니다.",
      "최근 기록의 골드도 주운 아이템 값을 더한 금액입니다.",
    } },
  } },
  { version = "2.18.2", flavor = "retail", cards = {
    { title = "쐐기 차단 알림: 놓치던 시전 고침", lines = {
      "이미 시전 중인 몹을 주시로 잡으면 차단 알림이 안 나오던 문제를 고쳤습니다.",
      "쐐기에서 내 차단이 쿨인데도 Kick 소리가 나던 문제를 고쳤습니다.",
      "쐐기에서 스턴으로만 끊는 시전에는 이제 조용합니다. 차단 소리는 Kick 대신 TTS 「차단」 으로 나옵니다.",
      "예전 Kick 소리로 돌아가려면 설정 › 차단 알림 / 쐐기 자동화 › 「차단 되는 시전만 알림 (음성)」 을 끄면 됩니다.",
    } },
    { title = "주시 없을 때: 「!」 시전에 차단 음성", lines = {
      "맡은 주시가 없으면 이름표에 「!」 가 뜨는 시전(중요하고 차단 되는 시전)이 시작될 때 TTS 로 「차단」 이라고 알립니다. 내 차단 기술이 쿨이면 조용합니다.",
      "중요 시전 표시 설정의 「주시 없을 때 「!」 시전에 「차단」 음성」 (기본 켬).",
    } },
    { title = "쐐기 차단 알림: 징표 주시 · 내 순번", lines = {
      "NiniKick 은 징표가 있는 주시만 맡습니다. 주시가 없거나 징표가 없으면 EXBoss 프로필 소리 그대로입니다 (「징표 있는 주시만 내가 맡음」 · 기본 켬).",
      "던전 안에서 정한 로테 인원 · 내 순서가 /reload 뒤 쐐기를 시작하면 단독으로 초기화되던 문제를 고쳤습니다.",
      "파티원이 끊었는데 누군지 알 수 없을 때 내 차례로 안 넘어오던 문제를 고쳤습니다.",
    } },
  } },
  { version = "2.18.1", flavor = "retail", cards = {
    { title = "쐐기 Kick 소리: 주시가 있으면 내 순번에만", lines = {
      "내가 맡은 주시 몹이 있으면 다른 몹이 시전할 때 나던 EXBoss Kick 소리도 끕니다. 차단 소리는 주시 몹 시전에서 내 순번(또는 백업)일 때만 납니다.",
      "주시를 안 잡았거나, 주시 몹이 죽었거나, 담당 징표가 아닌 몹을 주시하면 EXBoss 소리는 예전처럼 납니다.",
    } },
    { title = "계정 달력 접속 카드 고침", lines = {
      "카드가 떠 있을 때 전투가 시작되면 사라지고 다시 안 나오던 것을, 전투가 끝나면 다시 보여 줍니다.",
      "기본 자리를 화면 위쪽 가운데로 옮겼습니다. 직접 옮겨 둔 자리는 그대로입니다.",
    } },
    { title = "Navi 미리보기", lines = {
      "설정창의 실시간 Navi 미리보기에 고른 「가운데 반짝임 효과」 도 나옵니다.",
    } },
  } },
  { version = "2.18.1", flavor = "forever", cards = {
    { title = "정리 · 고침", lines = {
      "「UI 배율 자동」 을 없앴습니다. 켜 뒀다면 접속할 때 켜기 전 배율로 한 번 되돌립니다.",
      "서버 이름이 비어 따로 쌓인 골드 기록을 합칠 때 90일보다 오래된 누적 합계가 사라지던 문제를 고쳤습니다.",
      "설정창의 실시간 Navi 미리보기에 고른 「가운데 반짝임 효과」 도 나옵니다.",
    } },
  } },
  { version = "2.18.0", flavor = "retail", cards = {
    { title = "계정 달력: 접속 알림 카드", lines = {
      "접속하면 이 캐릭의 답하지 않은 초대와 계정 전체 캐릭의 오늘 일정을 화면에 잠깐 보여 줍니다. 누르면 계정 달력이 열립니다.",
      "계정 달력 탭 아래 「접속 알림 카드」 로 끄고 켜며, 「카드 미리보기」 로 바로 볼 수 있습니다.",
    } },
    { title = "쐐기 Kick 소리: 주시 몹은 내 순번에만", lines = {
      "EXBoss(Naowh 프로필)가 쓰레기 시전마다 내던 Kick 소리를, 주시 몹이 시전할 때는 끄고 NiniKick 이 내 순번(또는 백업)일 때만 냅니다.",
      "주시를 안 잡았거나 다른 몹이 시전하면 EXBoss Kick 소리는 예전처럼 납니다.",
      "설정 › 차단 알림 / 쐐기 자동화 › 「EXBoss Kick 소리 · 주시 몹은 내 순번에만」 (기본 켬).",
      "NiniKick 이 맡지 않은 주시 시전(담당 징표가 아님 등) · 주시 몹이 죽었거나 시전이 끝난 뒤에는 EXBoss Kick 소리를 끄지 않습니다.",
    } },
  } },
  { version = "2.17.1", cards = {
    { title = "골드 내역: 품목을 아이템처럼", lines = {
      "「상대 · 내용」 칸의 품목이 아이콘과 품질 색 이름으로 나옵니다 (경매장 판매 · 상점).",
      "품목이 하나인 줄에 마우스를 올리면 게임 아이템 툴팁이 뜨고, 그 아래에 판매가 · 수수료 · 보증금이 붙습니다.",
      "내용이 길면 두 줄로 넘치지 않고 한 줄에서 … 으로 줄입니다.",
    } },
  } },
  { version = "2.17.0", cards = {
    { title = "골드 내역: 무엇을 사고팔았는지", lines = {
      "상점 줄에 판 물건 · 산 물건이 붙습니다 (예: 상점 · 리넨 천 ×20 외 2종). 줄에 마우스를 올리면 품목별 수량과 금액이 나옵니다.",
      "경매장 판매 우편은 품목 · 수량과 함께, 툴팁에 판매가 · 수수료 · 돌려받은 보증금이 나옵니다.",
      "퀘스트 보상 골드는 「기타」 대신 「퀘스트」와 퀘스트 이름으로 적습니다. 위쪽 필터에 「퀘스트」가 생겼습니다.",
      "우편으로 보낸 골드는 「우편 보냄」(보낸 골드 + 우편료)으로, 부캐와 주고받은 우편은 「부캐」로 표시합니다. 여러 통을 한꺼번에 받아도 합이 맞으면 한 통씩 적습니다.",
      "검색창에 품목 이름을 넣어도 찾습니다. 이전 기록은 그대로입니다.",
    } },
  } },
  { version = "2.16.2", flavor = "forever", cards = {
    { title = "가볍게 정리 (기능 변화 없음)", lines = {
      "퀘스트 아이템 안내: 몹을 잡을 때마다 가방 전체를 다시 판정하지 않습니다. 퀘스트를 받거나 끝내거나 완료될 때만 다시 봅니다. 꺼 두면 아무것도 하지 않습니다.",
      "던전 기록: 던전 밖에서는 대상 · 이름표 이벤트를 받지 않고, 패널의 보스 목록은 매초가 아니라 일이 생기거나 5초마다 새로 만듭니다.",
      "전멸한 보스 뒤에는 전리품 기록을 다시 훑지 않습니다 (주사위가 없어서).",
    } },
  } },
  { version = "2.16.1", flavor = "forever", cards = {
    { title = "퀘스트 아이템 안내 고침", lines = {
      "도적 도구가 「버려도 됨(X)」으로 잘못 나오던 문제를 고쳤습니다. 버리면 자물쇠 따기를 못 합니다.",
      "직업 · 전문기술 · 주문에 쓰는 도구와 재료(도적 도구 · 낚싯대 · 곡괭이 · 영혼의 조각 · 토템 등)는 이제 어떤 경우에도 「버려도 됨」으로 안 나옵니다.",
    } },
    { title = "던전 기록 패널: 동전 그림 · 인스턴스 칸", lines = {
      "던전 기록 패널의 획득 골드 · 지출을 와우 동전 그림(금 · 은 · 동)으로, 코퍼까지 보여 줍니다.",
      "「이번 1시간 인스턴스」 앞 네모 5칸으로 몇 번 들어갔는지 한눈에 보입니다 (다 차면 빨강).",
      "던전 기록 패널과 기록 창도 니니툴 창처럼 모서리가 둥글어졌습니다.",
    } },
  } },
  { version = "2.16.0", flavor = "forever", cards = {
    { title = "퀘스트 아이템 안내", lines = {
      "가방의 퀘스트 아이템이 아직 필요한지, 이제 팔거나 버려도 되는지 가방 칸 왼쪽 위 글자와 툴팁으로 알려 줍니다.",
      "X 버려도 됨 · ! 퀘스트 시작 · Q 진행 중 · ? 아직 안 받음 · R 반복. 팔기 · 버리기는 직접 합니다.",
      "화면 & 편의 → 화면 표시 → 퀘스트 아이템에서 끄고 켭니다. 표는 KeepOrToss (QuestieDB Forever) 것을 씁니다.",
    } },
    { title = "던전 기록 · 입찰 획득", lines = {
      "던전 패널 보스 목록 아래에 굴려서 얻은 아이템이 나오고, 아래 줄에 입찰(Need) 이긴 수 / 굴린 수가 나옵니다. 던전이 끝나면 채팅창에 아이템 링크로 정리해 줍니다.",
      "위쪽 처치 줄과 아래 보스 목록을 하나로 합쳤습니다. 보스 목록 줄에 잡은 시각과 최고 판 대비 차이가 붙고, 패널 폭도 조금 줄였습니다.",
      "파티 찾기 「귓」 버튼이 NaowhForever 목록에서도 켜지도록 고쳤습니다.",
    } },
  } },
  { version = "2.15.0", flavor = "retail", cards = {
    { title = "설정창 세로 메뉴", lines = {
      "위쪽은 큰 메뉴, 왼쪽은 세부 메뉴, 오른쪽은 설정입니다. 세부 메뉴는 왼쪽에 고정되고 오른쪽 설정만 스크롤됩니다.",
      "화면 & 편의 · 차단 & 쐐기 · 사운드 & Navi 에 세부 메뉴가 생겼습니다. 고른 메뉴는 테마 색 배경과 왼쪽 강조선으로 보입니다.",
      "설정 검색 결과에 세부 메뉴 이름도 나오고, 누르면 그 메뉴와 항목으로 바로 갑니다. 홈의 던전 기록 · 전투 시간 · 주시 매크로 · 생존기 카드도 해당 항목을 엽니다.",
      "창은 960×670 고정 (크게 보려면 창 배율) · 페이지 위 제목 줄을 없애 설정이 바로 보입니다. 창과 카드 모서리를 부드럽게 다듬었습니다.",
    } },
  } },
  { version = "2.15.0", flavor = "forever", cards = {
    { title = "설정창 세로 메뉴", lines = {
      "위쪽은 큰 메뉴, 왼쪽은 세부 메뉴, 오른쪽은 설정입니다. 세부 메뉴는 왼쪽에 고정되고 오른쪽 설정만 스크롤됩니다.",
      "화면 & 편의 · 사운드 & Navi 에 세부 메뉴가 생겼습니다. 고른 메뉴는 테마 색 배경과 왼쪽 강조선으로 보입니다.",
      "설정 검색 결과에 세부 메뉴 이름도 나오고, 누르면 그 메뉴와 항목으로 바로 갑니다. 홈의 던전 기록 · 전투 시간 · 주시 매크로 · 생존기 카드도 해당 항목을 엽니다.",
      "창은 960×670 고정 (크게 보려면 창 배율) · 페이지 위 제목 줄을 없애 설정이 바로 보입니다. 창과 카드 모서리를 부드럽게 다듬었습니다.",
    } },
  } },
  { version = "2.14.0", flavor = "forever", cards = {
    { title = "던전 기록: 최고 판과 보스별 비교", lines = {
      "대시보드 맨 위에 보스 수만큼 나눈 막대가 생겼습니다. 잡은 보스는 초록, 다음 보스는 금색입니다.",
      "보스를 잡을 때마다 처치 시각과, 같은 던전에서 보스를 전부 잡은 가장 빠른 판보다 몇 초 빠른지 늦은지(현재 페이스) 적습니다.",
      "붉은십자군 수도원처럼 날개가 있는 던전은 다른 날개로 들어가면 기록을 날개별로 나눕니다.",
      "다음 보스는 최고 판에서 잡은 시각을 보여 주고, 그 시각을 넘기면 얼마나 늦었는지 빨갛게 표시합니다. 시간 · 경험치 · 골드 칸은 그대로입니다.",
    } },
    { title = "Navi 채팅을 원본 위크오라 배치로", lines = {
      "Navi 채팅이 화면 가운데 아래에서 위로 쌓이고 가운데 정렬됩니다 (원본 위크오라와 같게 · 글자 13). 가장 새 메시지가 맨 아래입니다.",
      "위치를 직접 옮긴 적이 있으면 그대로입니다. 「처음 위치로」 를 누르면 새 위치로 갑니다.",
    } },
  } },
  { version = "2.14.0", flavor = "retail", cards = {
    { title = "Navi 채팅을 원본 위크오라 배치로", lines = {
      "Navi 채팅이 화면 가운데 아래에서 위로 쌓이고 가운데 정렬됩니다 (원본 위크오라와 같게 · 글자 13). 가장 새 메시지가 맨 아래입니다.",
      "위치를 직접 옮긴 적이 있으면 그대로입니다. 「처음 위치로」 를 누르면 새 위치로 갑니다.",
    } },
  } },
  { version = "2.13.1", flavor = "retail", cards = {
    { title = "직접 고친 차단 매크로는 그대로 둠", lines = {
      "NiniKickFocus(주시+징표) · NiniKickAuto(오토) 매크로를 직접 고쳤으면 니니툴이 더 이상 자동으로 덮어쓰지 않습니다. 속임수 거래 매크로와 같은 방식입니다.",
      "니니툴이 만든 그대로인 매크로는 지금처럼 징표 · 브리핑이 바뀔 때마다 알아서 고칩니다.",
      "니니툴 내용으로 되돌리고 싶으면 「주시 매크로 캐릭터용」 · 「오토 갱신」 버튼을 누르세요.",
    } },
    { title = "던전 검색 시즌 확인 · Navi 채팅 가볍게", lines = {
      "니니 던전 검색 버튼이 이번 시즌 쐐기 던전과 다르면 검색 창을 열 때 한 번 알려 줍니다. 「전체 던전」 은 지금처럼 다 검색합니다.",
      "Navi 채팅은 메시지가 들어오거나 사라질 때만 다시 그립니다. 보이는 모습은 같고 덜 무겁습니다.",
    } },
  } },
  { version = "2.13.0", flavor = "forever", cards = {
    { title = "던전 기록 대시보드 개편", lines = {
      "줄파락 같은 던전에서 시간 · 경험치 · 골드 · 진행 보스를 한눈에 봅니다. 전투 중에는 「미니」로 줄이고 필요할 때 「상세」를 누르면 됩니다.",
      "보스 목록이 길면 8명씩 페이지로 나눕니다. 「다음」은 마지막으로 잡은 보스 다음 줄에 붙고, 줄파락은 실제 도는 순서로 맞췄습니다.",
      "기록 버튼을 누르면 최근 30판과 같은 던전의 최고 기록(보스를 전부 잡은 판끼리)을 볼 수 있습니다. 기존 기록은 그대로 유지됩니다.",
      "설정 → 던전 기록에서 모드 · 크기 · 투명도를 조절할 수 있습니다. 위치 편집 모드도 지원합니다.",
    } },
  } },
  { version = "2.12.0", cards = {
    { title = "차단 징표를 캐릭터마다 따로 기억", lines = {
      "차단 담당 징표를 캐릭터마다 따로 저장합니다. 한 캐릭터는 가위표, 다른 캐릭터는 세모처럼 정해 두면 접속할 때마다 그 징표로 주시 매크로를 만듭니다.",
      "처음 접속하는 캐릭터는 지금 징표에서 시작합니다. 자동 브리핑이 잠깐 바꾼 징표는 기억하지 않고, 브리핑이 끝나면 그 캐릭터 징표로 돌아옵니다.",
      "로테 인원 · 차단 순서 같은 나머지 차단 설정은 지금처럼 모든 캐릭터가 같이 씁니다.",
    } },
  } },
  { version = "2.11.0", flavor = "retail", cards = {
    { title = "속임수 거래 · 눈속임 매크로 (도적 · 사냥꾼)", lines = {
      "도적은 NiniTricks, 사냥꾼은 NiniMisdirect 매크로를 자동으로 만들어 줍니다. 마우스오버한 아군 → 탱커 → 지금 대상 순서로 겁니다 (사냥꾼은 아무도 없으면 소환수).",
      "레이드에서는 내 파티 탱커 → 같은 편 파티 탱커(공대 나누기 12·34 / 13·24 설정) → 방어 전담 → 가까운 파티 번호 순서로 고릅니다.",
      "파티가 바뀌면 알아서 고치고, 전투 중이면 전투가 끝난 뒤 고칩니다. 설정의 「단축바에 놓기」 로 단축바에 올리세요.",
    } },
    { title = "생존기 알림을 새 표로 다시 맞춤", lines = {
      "도적 생존기 알림(Naowh Smart Reminders 니니 프로필)을 Ninjarobot 의 S2 생존기 표와 하나씩 맞춰 봤습니다. 대부분 그대로 맞고 6곳을 고쳤습니다.",
      "레이드: 길 잃은 탐험가 「강력한 후려치기」는 교란 · 그망 · 회피 모두 안 통해서 알림을 끕니다. 악성 촉매는 「교란 → 쿨이면 그망」, 냉혹한 단두대(3페)는 그망입니다. 1·2페 단두대는 물리라 그망이 안 통해 교란 그대로입니다.",
      "울라텍 알림을 새로 넣었습니다: 심장 · 꼬리 휩쓸기 · 바닥 밟기 · 악성 타액 · 발판 무너짐은 교란. 똬리는 유독한 폭우 · 송곳니 · 그림자폭탄에 교란을 더했습니다. 그망은 단두대와 움켜쥐는 송곳니(끊을 때)용으로 아껴 두고 알림을 걸지 않습니다.",
      "쐐기: Voidscar Arena 에기라의 Aftershock 은 그망이 안 통해 교란으로, Murder Row 의 Fel-Infused Freight 는 교란만, 루비 생명의 웅덩이 Inferno Spit 은 통하는 생존기가 없어 끕니다.",
      "레이드 줄은 예전 기본값 그대로인 것만 바꿉니다. 직접 바꿔 둔 줄은 그대로 둡니다.",
    } },
  } },
  { version = "2.10.0", flavor = "forever", cards = {
    { title = "파티 찾기 「귓」 버튼", lines = {
      "파티 찾기 창에서 파티를 고르고 「귓」 을 누르면 파티장에게 한글 귓속말을 보냅니다. 누를 때만 보냅니다.",
      "기본 문구는 「안녕하세요! 47레벨 도적인데 자리 있을까요?」 입니다. 설정 → 파티 & 매크로 → 파티 찾기 귓 에서 바꿀 수 있어요 ({레벨} {직업} {역할} {던전}).",
    } },
    { title = "던전 기록 창 새 디자인", lines = {
      "위에 던전 이름과 잡은 보스 수(보스 2/5), 그 밑에 이번 한 시간에 들어간 인스턴스 칸(5칸)과 다음 칸이 비는 시간이 나옵니다.",
      "시간 · 골드 · 경험치를 세 칸으로 크게 보여 주고, 밑에 시간당 골드 · 경험치를 적습니다. 골드는 동전 그림으로 나옵니다.",
      "보스를 줄로 보여 줍니다. 잡은 보스는 ✓, 다음 보스는 「다음」, 남은 보스는 흐리게 나옵니다.",
      "클래식 던전 19곳은 니니툴 보스 표로 첫 판부터 보스 목록이 나옵니다. 수도원 · 검은바위 첨탑 · 혈투의 전장은 날개 보스를 보면 그 날개만 남깁니다 (그 전에는 보스 0/7?).",
      "한글 이름은 게임의 NPC 정보에서 읽고, 잡을 때 나온 이름을 배워 둡니다. 포에버 새 던전 9곳은 한 번 돌면 순서를 배워 다음 판부터 나옵니다 (보스 3/7*).",
      "/nt 던전 으로 지금 목록을 어디서 읽었는지 볼 수 있습니다.",
      "맨 아래에 죽은 횟수와 밖에 나가 있던 시간(시체 찾기 · 수리)이 나옵니다.",
    } },
  } },
  { version = "2.9.0", cards = {
    { title = "Navi 다듬기 (포에버 Navi 위크오라 v1.0.11 맞춤)", lines = {
      "요정 뒤에 어두운 받침 원이 생겨 밝은 곳에서도 Navi 가 잘 보입니다. 사운드 & Navi → Navi 「어두운 받침」 에서 진하기를 바꾸거나 0 으로 끕니다.",
      "감정표현을 하면 4초 동안 빛 색이 바뀝니다: 웃기 노랑 · 울기 회색 · 화내기 빨강 · 박수 · 사랑 분홍 · 잠 남색. 한글 클라이언트에서도 됩니다 (/nnavi emote laugh 로 미리 보기).",
      "파란 원을 60px 로 키우고 색을 위크오라와 같게 맞췄습니다. 포에버는 가운데 반짝임 자리도 위크오라와 같게, 원거리 자동 사격 링은 70px 입니다.",
      "내가 대상의 위협 1순위(어그로)가 되면 파란 원 자리에 빨간 원이 나타납니다.",
      "Navi 설정의 켜기/끄기 6줄(꼬리 · 죽은 모습 · 시전 링 · 둘레 구슬 · 감정표현 색 · 어그로 원)을 없애고 모두 늘 켰습니다. 예전에 꺼 뒀어도 켜집니다.",
    } },
  } },
  { version = "2.8.26", flavor = "retail", cards = {
    { title = "쐐기 격노 → 걸린 순간 소리", lines = {
      "쐐기 몹에 격노가 걸린 순간 「Enrage」 소리가 납니다. 독칼 · 달래기 · 평정의 사격 · 탄압의 포효가 있는 직업만 들립니다.",
      "대상 · 보스 · 이름표가 보이는 몹 10종: 죽음의 골목 2 · 공허흉터 투기장 3 · 날로라크의 소굴 2 · 송곳니의 제단 1 · 왕들의 안식처 2 (/nini shiv list).",
      "게임이 직접 소리를 내는 방식이라 화면 표시는 없습니다. 2.8.24 의 이름표 단검 · 「독칼」 음성은 10종 중 1종만 잡혀서 이걸로 바꿨습니다.",
      "차단 & 쐐기 → 생존기 알림에서 켜고 끄고 「격노 소리 듣기」로 들어 볼 수 있습니다. 소리는 EXBoss 영어 음성 팩의 enrage 입니다.",
    } },
  } },
  { version = "2.8.25", cards = {
    { title = "명령어 탭", lines = {
      "위쪽 메뉴 맨 끝에 「명령어」 탭이 생겼습니다. 테스트 · 상태 · 디버그 명령을 외우지 않고 버튼으로 실행합니다. 결과는 예전처럼 채팅창에 나옵니다.",
      "값을 넣어야 하는 명령(CallMe 별명 · 글자 크기 등)은 「채팅에」 를 누르면 채팅칸에 명령이 들어가니 뒤에 값만 적고 엔터.",
      "/nini cmd 로도 열립니다.",
    } },
  } },
  { version = "2.8.25", flavor = "retail", cards = {
    { title = "TTS 목소리 고르기", lines = {
      "차단 & 쐐기 → 생존기 알림 → 「TTS 목소리」 에서 생존기 · 독칼 음성 목소리를 고릅니다 (해미 · 인준 · 선희 등 윈도우에 깔린 한국어 목소리 · 게임에서 소리가 안 나는 Online 목소리는 뺌).",
      "기본은 예전과 같은 목소리입니다. 「미리 듣기」 로 들어 보세요. 차단 「차단」 소리는 그대로입니다.",
    } },
  } },
  { version = "2.8.24", cards = {
    { title = "쐐기 격노 → 독칼", lines = {
      "EXBoss가 격노로 표시한 쐐기 잡몹 시전(죽음의 골목 · 왕들의 안식처 · 세스랄리스 사원)이 시작되면 그 몹 이름표 위(「!」 오른쪽)에 배경 없는 단검 그림이 노랗게 뜨고, 격노가 걸리면 빨갛게 깜빡이며 「독칼」 음성이 나옵니다. 내가 독칼을 쓰면 꺼집니다. EXBoss 데이터에 없는 격노(Fel Rage · 어미 곰 등)는 못 잡습니다.",
      "독칼 · 달래기 · 평정의 사격을 가진 직업만 뜹니다. 끊기면 알림이 사라집니다.",
      "켜고 끄기: Interrupt & M+ → 생존기 알림 → 「쐐기 격노 알림」 · /nini shiv test",
    } },
  } },
  { version = "2.8.23", cards = {
    { title = "Navi 가운데 맞춤", lines = {
      "요정(기본 · 직업 코스프레 · 직업 컬러)을 그림의 투명 여백이 아니라 실제로 보이는 몸통 기준으로 파란 원 한가운데에 맞췄습니다. 3D 모델 · 구슬 · 시전 링도 같은 가운데입니다.",
      "시전 링이 내 직업색으로 바뀝니다 (포에버 원거리 자동 사격 링은 그대로).",
      "「가운데 효과」 이름을 끄기 / 효과 1 / 효과 2 / 효과 3 으로 바꿨습니다. 전에 고른 효과는 그대로입니다.",
      "요정을 감싸던 얇은 동그란 막(구슬)을 다시 켰습니다. 「요정 둘레 구슬」에서 끌 수 있습니다.",
    } },
  } },
  { version = "2.8.22", flavor = "retail", cards = {
    { title = "따끔", lines = {
      "쐐기 · 5인 던전에서 딜러·힐러가 어그로를 먹고 적에게 맞으면 내 채팅창과 화면에 빨간 「따끔!!」이 뜹니다. 소리는 없고 3초에 한 번까지입니다.",
      "탱커 · 공격대 · 전장에서는 울리지 않고, 지나가다 한두 대 맞은 것(어그로 아님)이나 광역 물리기에도 안 울립니다.",
      "쐐기 안에서는 애드온이 말하기(/s)를 못 해서 나만 봅니다. 쐐기 밖 5인 던전은 말하기로도 보낼 수 있습니다.",
      "차단 & 쐐기 → 「따끔」에서 켜고 끄고 미리보기 합니다. 화면 글씨는 「위치 이동」이나 위치 편집 모드로 옮기고, 크기는 「화면 글씨 크기」 −/+ 로 바꿉니다.",
    } },
  } },
  { version = "2.8.21", cards = {
    { title = "Navi 가운데 요정 고르기", lines = {
      "사운드 & Navi → Navi · 마우스 커서 → 「가운데 요정」에서 요정 · 직업 요정 코스프레 · 직업 요정 컬러 중에 고릅니다. 직업은 접속한 캐릭터를 따라갑니다.",
      "가운데 하얀 빛 덩어리와 파란 구슬을 끄고 요정을 위에 진하게 그려서 모양이 또렷합니다.",
      "죽었을 때 8자 비행은 마우스를 따라가지 않고 화면 가운데에서 날아다닙니다.",
    } },
  } },
  { version = "2.8.21", flavor = "forever", cards = {
    { title = "링 이름", lines = {
      "「Navi 둘레 시전바 · 원거리 자동 사격 링」으로 이름을 바꿨습니다 (근접 자동공격 링은 2.8.20 부터 없음).",
    } },
  } },
  { version = "2.8.21", flavor = "retail", cards = {
    { title = "계정 달력 + NiniAnalyzer", lines = {
      "NiniAnalyzer(공대 로그 분석기)와 같이 쓰면 계정 달력의 공대 초대를 구글 캘린더에 저장할 수 있습니다.",
    } },
  } },
  { version = "2.8.20", flavor = "forever", cards = {
    { title = "보호된 함수 오류", lines = {
      "포에버에서 「보호된 함수 UNKNOWN() 호출」 오류가 계속 뜨던 것을 고쳤습니다.",
      "포에버가 전투 정보를 막아서 근접 자동공격 링은 뺐습니다. 원거리 자동 사격 링은 그대로입니다.",
    } },
  } },
  { version = "2.8.19", cards = {
    { title = "죽었을 때 Navi", lines = {
      "죽었을 때 가운데가 하얗게 번져 요정이 안 보이던 것을 고쳤습니다. 분홍 원이 가운데를 덮고, 링과 요정이 보입니다.",
      "죽으면 요정이 커서 둘레를 8자로 날아다닙니다.",
    } },
  } },
  { version = "2.8.18", flavor = "forever", cards = {
    { title = "/rl · /기 로 리로드", lines = {
      "포에버에서도 /rl 이나 /기(한글 자판으로 /rl)로 UI를 다시 불러옵니다.",
    } },
  } },
  { version = "2.8.18", flavor = "retail", cards = {
    { title = "Navi 반짝임 자리", lines = {
      "본섭에서 가운데 반짝임 효과가 요정보다 아래로 내려가 보이던 것을 원래 자리로 돌렸습니다.",
    } },
  } },
  { version = "2.8.17", flavor = "forever", cards = {
    { title = "골드 내역: 같은 캐릭터가 두 줄로 나오던 것", lines = {
      "포에버가 접속할 때 서버 이름을 비워 보내서 같은 캐릭터가 따로 쌓였습니다. 한 줄로 합쳤고 거래 내역도 그대로 옮겼습니다.",
    } },
  } },
  { version = "2.8.16", cards = {
    { title = "Navi 가운데 반짝임 효과 고르기", lines = {
      "요정 가운데를 파랗게 덮던 빛을 요정 뒤로 옮기고 약하게 해서 요정 모양이 또렷합니다.",
      "사운드 & Navi → Navi · 마우스 커서 → 「가운데 반짝임 효과」에서 끄기 · 반짝반짝 · 비전 양손 모으기 · 비전 반짝이(본섭만) 중에 고릅니다 (고르면 바로 바뀜).",
    } },
  } },
  { version = "2.8.16", flavor = "forever", cards = {
    { title = "포에버도 반짝임 고르기", lines = {
      "포에버 기본은 지금까지의 빛줄기(물건 창조) 그대로이고, 같은 칸에서 다른 반짝임이나 끄기를 고를 수 있습니다.",
    } },
  } },
  { version = "2.8.16", flavor = "retail", cards = {
    { title = "본섭 기본은 반짝임 없음", lines = {
      "본섭은 기본으로 가운데 반짝임이 없습니다 (2.8.12 모습). 원하면 위 칸에서 골라 켭니다.",
    } },
  } },
  { version = "2.8.16", cards = {
    { title = "홈 부하 카드", lines = {
      "「애드온 부하」 카드가 숫자를 먼저 보여 줍니다 (이름이 길어도 ms 가 잘리지 않음).",
    } },
  } },
  { version = "2.8.15", flavor = "retail", cards = {
    { title = "Navi 반짝임 조금 크게", lines = {
      "요정 바깥 원 안으로 빛줄기가 모여 뱅그르 터지는 효과를 조금 키웠습니다. 2.8.14 의 「가운데 빛」 슬라이더는 뺐습니다.",
    } },
  } },
  { version = "2.8.13", cards = {
    { title = "Navi 가운데 반짝임 · 굵은 꼬리", lines = {
      "Navi 가운데로 빛 알갱이가 빨려 들며 반짝입니다 (포에버 Navi 위크오라와 같은 게임 주문 효과).",
      "꼬리가 굵고 길어졌습니다 (빛 점 44px · 0.7초 · 천천히 흩어지며 작아짐). Navi 를 끄면 남은 꼬리 · 링도 바로 지웁니다.",
    } },
  } },
  { version = "2.8.13", flavor = "retail", cards = {
    { title = "NSRT 전문화 전용 메모도 보관함에서 그대로", lines = {
      "보관함에서 되살린 메모가 전문화 연결과 고른 칸까지 돌아옵니다 (전문화 전용 메모가 일반 메모로 바뀌지 않음).",
      "메모 1개짜리 프로필을 덮어써도 보관함에 남깁니다.",
    } },
  } },
  { version = "2.8.12", cards = {
    { title = "홈 페이지", lines = {
      "창 맨 앞 「홈」 탭에서 지금 상태를 카드로 한눈에 봅니다. 카드를 누르면 그 페이지로 갑니다.",
      "아래에는 자주 쓰는 버튼(위치 편집 · 새 소식 · UI 다시 불러오기 등)과 최근 기록이 있습니다.",
    } },
    { title = "위치 편집 · 붙이기 · 화살표 · 되돌리기", lines = {
      "옮긴 표시는 8px 칸에 맞춰 붙습니다 (도구 막대 「붙이기」로 끄고 켜기). 고른 표시는 테두리와 가운데 안내선이 보이고, 화면 가운데에 맞으면 선이 초록이 됩니다.",
      "화살표 키로 1px, Shift+화살표로 10px 옮깁니다. Tab 은 다음 표시 고르기, Ctrl+Z 또는 「되돌리기」는 한 단계 되돌리기, Esc 는 끝내기.",
    } },
    { title = "화면 & 편의 · 세부 탭", lines = {
      "칸이 많아 길던 「화면 & 편의」를 위쪽 세부 탭(화면 표시 · 전투 & 던전 · 파티 & 매크로 · NiniTools 창)으로 나눴습니다. 마지막에 본 탭을 기억합니다.",
    } },
  } },
  { version = "2.8.12", cards = {
    { title = "마우스 Navi · 꼬리 · 죽은 모습 · 둘레 링", lines = {
      "Navi 가 날아간 자리에 꼬리가 남고, 죽으면 분홍빛 다른 모습으로 커서 가운데에 붙습니다.",
      NT.FOREVER and "Navi 둘레에 시전바 링(안쪽)과 자동공격 · 자동 사격 링(바깥쪽)이 돕니다. 사운드 & Navi → Navi · 마우스 커서에서 끄고 켭니다."
        or "Navi 둘레에 시전바 링이 돕니다. 사운드 & Navi → Navi · 마우스 커서에서 끄고 켭니다.",
    } },
  } },
  { version = "2.8.12", flavor = "forever", cards = {
    { title = "UI 배율 자동", lines = {
      "화면 & 편의 → 화면 표시 → 「UI 배율 자동」을 켜면 해상도에 맞춰 픽셀 퍼펙트 배율(FHD 0.711 · QHD 0.533)로 맞춥니다. 기본은 꺼짐, 끄면 원래대로.",
    } },
  } },
  { version = "2.8.12", flavor = "retail", cards = {
    { title = "NSRT 메모 · 한꺼번에 사라지면 보관함에 남김", lines = {
      "같은 이름 NSRT 프로필을 덮어써서 메모가 한꺼번에 사라지면, 지운 게 아니라 프로필이 바뀐 것으로 보고 보관함에 남겨 둡니다. 「메모 고르기」에서 다시 넣을 수 있습니다.",
      "한두 개만 없어진 것은 예전처럼 직접 지운 것으로 봅니다. 홈의 「NSRT 개인 메모」 카드에 빠진 메모 수가 보이고, 누르면 고르는 창이 뜹니다.",
    } },
  } },
  { version = "2.8.12", flavor = "forever", cards = {
    { title = "던전 기록", lines = {
      "파티 던전에 들어가면 판을 시작해 걸린 시간 · 얻은 골드 · 경험치(시간당) · 보스 잡은 시각 · 죽은 횟수를 셉니다. 던전 안에서는 작은 패널로 보입니다.",
      "밖에 나갔다 15분 안에 다시 들어오면 같은 판으로 이어집니다. 지난 판은 화면 & 편의 → 전투 & 던전 → 던전 기록에서 봅니다 (최근 30판).",
    } },
  } },
  { version = "2.8.11", flavor = "retail", cards = {
    { title = "부하 기록 「최대」 숫자 고침", lines = {
      "예전 「최대」는 접속 후 가장 큰 값이라 풀마다 같은 숫자가 반복됐습니다. 이제 그 풀에서 새로 커졌을 때만 「이번 풀 최대」로 보입니다.",
    } },
  } },
  { version = "2.8.10", flavor = "retail", cards = {
    { title = "부하 기록 복사", lines = {
      "「부하 기록 보기」 창 오른쪽 위 「복사용 글」을 누르면 글이 전체 선택됩니다. Ctrl+C 로 복사해서 붙여 넣으면 됩니다 (모든 애드온 숫자 포함).",
    } },
  } },
  { version = "2.8.9", cards = {
    { title = "화면 다듬기", lines = {
      "작은 스크롤 막대(골드 캐릭터 목록 · NSRT 메모 칸 · 메모 넣기 창)를 니니툴 모양으로 바꿨습니다. 내용이 짧으면 막대가 숨습니다.",
      "글꼴 고르기 버튼에서 글자가 삐져나오던 것을 고쳤습니다. 페이지 이름은 「차단 & 쐐기」 · 「골드 내역」으로 한글로 맞췄습니다.",
      "「설정 & 진단」은 칸 여백을 줄여 스크롤 없이 한 화면에 보입니다. 흐려진 스위치에서 원이 겹쳐 보이던 것도 고쳤습니다.",
    } },
    { title = "골드 내역 · 상점 판매 한 줄로", lines = {
      "상점을 한 번 열고 닫는 동안 판 물건은 한 줄(합계 · n건)로 묶입니다. 이전에 쌓인 기록은 그대로입니다.",
    } },
  } },
  { version = "2.8.9", flavor = "retail", cards = {
    { title = "부하 기록 보기 · 버튼 추가", lines = {
      "설정 & 진단 → 「기록」 칸의 「부하 기록 보기」로 풀마다 어떤 애드온이 무거웠는지(끊김 횟수) 게임 안에서 바로 봅니다.",
      "「유지관리」 칸에 주문 경보 켜기 · 적 숫자 테스트 · 주시 매크로 캐릭터용 버튼이 생겼습니다.",
    } },
  } },
  { version = "2.8.8", flavor = "retail", cards = {
    { title = "보스 풀마다 애드온 부하 기록", lines = {
      "보스 전투가 끝나면 어떤 애드온이 얼마나 무거웠는지(보스 전투 평균 · 한 프레임 50ms 넘은 횟수)를 저장합니다. 화면이 끊긴 판의 원인 애드온을 찾는 데 씁니다.",
      "한 애드온이 한 풀에 50ms 넘은 프레임이 5번 이상이면 채팅에 한 줄 알려 줍니다.",
    } },
    { title = "명령어 대신 스위치", lines = {
      "NiniTools 창 오른쪽 위 톱니(설정 & 진단) → 「기록 (분석기용)」에서 애드온 부하 기록 · 부하 알림 · 공대 메모 캡처를 스위치로 켜고 끕니다. 기록 지우기 버튼 · 최근 기록도 여기서 봅니다.",
      "같은 화면에 글꼴(본문 · 숫자) 고르기와 자가진단 버튼도 있습니다. 명령어는 몰라도 됩니다.",
    } },
  } },
  { version = "2.8.7", flavor = "retail", cards = {
    { title = "NSRT 메모 · 글자 메모를 넣어도 쿨기 유지", lines = {
      "같은 전문화 메모를 다시 넣을 때, 넣는 메모에 있는 줄 종류만 바꿉니다. 스킬 줄(Lorrgs 쿨기)은 스킬 줄끼리, 글자 줄(직접 쓴 안내)은 글자 줄끼리.",
      "예전에는 울라텍 큰 알 같은 글자 메모를 넣으면 그 전문화 쿨기 줄이 모두 지워졌습니다. 지워진 메모는 다시 넣어 주세요.",
    } },
  } },
  { version = "2.8.6", flavor = "retail", cards = {
    { title = "NSRT 메모 · 보스 정보 없는 메모", lines = {
      "Lorrgs 메모가 「Name:Unknown;」으로 시작해 보스 정보가 없으면, 판별 결과 칸의 「보스 고르기」와 난이도 단추로 정해서 넣을 수 있습니다.",
      "고르지 않으면 이번 접속에서 마지막으로 풀한 레이드 보스가 기본으로 채워집니다. 적용 전에 판별 결과를 확인하세요.",
    } },
  } },
  { version = "2.8.5", cards = {
    { title = "설정 검색", lines = {
      "창 위 메뉴 줄 오른쪽 「설정 검색」 칸에 이름이나 설명을 쓰면 맞는 설정이 바로 아래에 뜹니다.",
      "누르면 그 페이지로 가서 항목을 펼치고 그 위치로 스크롤합니다. Enter 는 첫 번째 결과로 이동.",
    } },
    { title = "새 소식", lines = {
      "업데이트한 뒤 처음 접속하면 이 카드가 한 번 뜹니다.",
      "제목줄의 버전 글자(v" .. tostring(NT.VERSION or "") .. ")를 누르면 언제든 다시 볼 수 있습니다.",
    } },
    { title = "위치 편집", lines = {
      "제목줄 「위치 편집」 또는 /nt 편집 — 움직일 수 있는 니니툴 표시를 한꺼번에 잠금 해제하고 화면에 격자를 띄웁니다.",
      "드래그해서 옮긴 뒤 「완료」. 전투가 시작되면 자동으로 끝나고 잠깁니다.",
    } },
  } },
  { version = "2.8.4", flavor = "forever", cards = {
    { title = "주시 · 차단 매크로 자동 생성", lines = {
      "NiniKickFocus(주시 + 담당 징표)와 NiniKickAuto(주시 차단 → 없으면 가까운 적)를 캐릭터 전용 매크로로 만들어 둡니다.",
      "/m → 캐릭터 전용 탭에서 단축바로 끌어 놓으세요. 화면 & 편의 → 주시 · 차단 매크로에서 징표를 고를 수 있습니다.",
    } },
    { title = "파티 입장 인사", lines = {
      "남의 파티에 들어갈 때만 「안녕하세요.」를 보냅니다. 내가 만든 파티에서는 인사하지 않습니다.",
    } },
  } },
  { version = "2.8.2", flavor = "forever", cards = {
    { title = "전투 시간", lines = {
      "전투를 시작하면 화면에 경과 시간이 뜨고, 끝나면 걸린 시간을 2.5초 보여 줍니다. 화면 & 편의 → 전투 시간.",
    } },
  } },
  { version = "2.7.2", flavor = "retail", cards = {
    { title = "NSRT 메모 보관함", lines = {
      "나오 프로필을 새로 받아 NSRT 메모가 사라지면 「NSRT 메모 넣기」 창에서 골라 다시 넣을 수 있습니다.",
    } },
  } },
}

local News = { list = NEWS }
NT.News = News

local function forThisClient(entry)
  if entry.flavor == "forever" then return NT.FOREVER and true or false end
  if entry.flavor == "retail" then return not NT.FOREVER end
  return true
end

local function versionKey(v)
  local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.(%d+)")
  return (tonumber(a) or 0) * 1000000 + (tonumber(b) or 0) * 1000 + (tonumber(c) or 0)
end

function News:GetDB()
  local main = NT:GetDB()
  main.modules = type(main.modules) == "table" and main.modules or {}
  local db = main.modules.news
  if type(db) ~= "table" then db = {}; main.modules.news = db end
  return db
end

-- 보여 줄 버전 목록. sinceVersion 이 있으면 그보다 새 것만, 없으면 최근 3개.
function News:Entries(sinceVersion)
  local out = {}
  local since = sinceVersion and versionKey(sinceVersion) or nil
  for _, entry in ipairs(NEWS) do
    if forThisClient(entry) and versionKey(entry.version) <= versionKey(NT.VERSION) then
      if since then
        if versionKey(entry.version) > since then out[#out + 1] = entry end
      elseif #out < 3 then
        out[#out + 1] = entry
      end
    end
  end
  return out
end

local frame

local function build()
  if frame then return frame end
  local UI = NT.UI
  local C = UI.C
  frame = CreateFrame("Frame", "NiniToolsNewsFrame", UIParent, "BackdropTemplate")
  frame:SetSize(520, 300)
  frame:SetPoint("CENTER", 0, 60)
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  UI:Backdrop(frame, C.bg, C.border)
  frame:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], .985)
  tinsert(UISpecialFrames, "NiniToolsNewsFrame")   -- ESC 로 닫기

  local top = frame:CreateTexture(nil, "ARTWORK")
  top:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], .9)
  top:SetPoint("TOPLEFT", 0, 0); top:SetPoint("TOPRIGHT", 0, 0); top:SetHeight(2)

  frame.title = UI:Font(frame, 13, "NiniTools 새 소식", C.text)
  frame.title:SetPoint("TOPLEFT", 18, -14)
  frame.sub = UI:Font(frame, 8, "", C.muted)
  frame.sub:SetPoint("TOPLEFT", 18, -36)

  local close = CreateFrame("Button", nil, frame)
  close:SetSize(28, 28); close:SetPoint("TOPRIGHT", -6, -6)
  close.label = UI:Font(close, 16, "×", C.muted); close.label:SetPoint("CENTER", 0, 1)
  close:SetScript("OnClick", function() frame:Hide() end)

  frame.ok = UI:Button(frame, "확인", 96, 26, function() frame:Hide() end)
  frame.ok:SetPoint("BOTTOMRIGHT", -16, 14)
  frame.open = UI:Button(frame, "NiniTools 열기", 130, 26, function() frame:Hide(); NT:ToggleUI() end)
  frame.open:SetPoint("RIGHT", frame.ok, "LEFT", -8, 0)

  frame.body = CreateFrame("Frame", nil, frame)
  frame.body:SetPoint("TOPLEFT", 16, -58)
  frame.body:SetPoint("TOPRIGHT", -16, -58)
  frame.pool = {}
  return frame
end

local function card(i)
  local UI, C = NT.UI, NT.UI.C
  local c = frame.pool[i]
  if not c then
    c = CreateFrame("Frame", nil, frame.body, "BackdropTemplate")
    UI:Backdrop(c, C.panel, C.border)
    c:SetBackdropColor(C.panel[1], C.panel[2], C.panel[3], .74)
    c:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], .68)
    c.badge = UI:Font(c, 8, "", C.accent)
    c.badge:SetPoint("TOPRIGHT", -12, -10)
    c.title = UI:Font(c, 10, "", C.text)
    c.title:SetPoint("TOPLEFT", 12, -9)
    c.text = UI:Font(c, 9, "", C.muted)
    c.text:SetPoint("TOPLEFT", 12, -30)
    c.text:SetPoint("RIGHT", -12, 0)
    c.text:SetJustifyH("LEFT")
    c.text:SetSpacing(3)
    frame.pool[i] = c
  end
  return c
end

-- entries: News:Entries(...) 결과
function News:ShowEntries(entries, subtitle)
  if not (NT.UI and NT.UI.C) or #entries == 0 then return false end
  build()
  frame:Show()   -- 보이는 상태에서 글자 폭 · 높이를 재야 카드 높이가 맞는다
  for _, c in ipairs(frame.pool) do c:Hide() end
  local y, i = 0, 0
  for _, entry in ipairs(entries) do
    for _, item in ipairs(entry.cards) do
      i = i + 1
      local c = card(i)
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", 0, -y); c:SetPoint("TOPRIGHT", 0, -y)
      c.badge:SetText("v" .. entry.version)
      c.title:SetText(item.title)
      c.text:SetWidth(frame.body:GetWidth() > 0 and frame.body:GetWidth() - 24 or 464)
      c.text:SetText("· " .. table.concat(item.lines, "\n· "))
      local h = 40 + math.ceil(tonumber(c.text:GetStringHeight()) or 14)
      c:SetHeight(h)
      c:Show()
      y = y + h + 8
    end
  end
  frame.sub:SetText(subtitle or ("v" .. tostring(NT.VERSION)))
  frame:SetHeight(math.min(640, 58 + y + 50))
  return true
end

-- manual: 제목줄 버전 글자를 눌렀을 때 (최근 3개 버전)
function News:Show(manual)
  if manual then
    return self:ShowEntries(self:Entries(nil), "최근 바뀐 내용 · 현재 v" .. tostring(NT.VERSION))
  end
  local db = self:GetDB()
  local seen = db.seen
  db.seen = tostring(NT.VERSION)
  if seen == tostring(NT.VERSION) then return false end
  if not seen then
    -- 2.8.5 처음 깐 기존 사용자 vs 새로 설치한 사람: 다른 저장된 설정이 있으면 업데이트로 본다
    local main = NT:GetDB()
    local hasOther = false
    for k in pairs(main.modules or {}) do if k ~= "news" then hasOther = true; break end end
    if not hasOther and main.lastPage == nil then return false end
    seen = "2.8.4"
  end
  local entries = self:Entries(seen)
  return self:ShowEntries(entries, "v" .. tostring(seen) .. " → v" .. tostring(NT.VERSION) .. " 에서 바뀐 내용")
end

local proxy = NT.EventDispatcher and NT.EventDispatcher.CreateProxy and NT.EventDispatcher:CreateProxy("News")
  or CreateFrame("Frame")
proxy:RegisterEvent("PLAYER_LOGIN")
proxy:SetScript("OnEvent", function()
  -- 접속 직후 다른 창 · 채팅이 정리될 시간을 두고, 전투 중이면 전투 뒤로 미룬다
  local function try()
    if InCombatLockdown and InCombatLockdown() then C_Timer.After(5, try); return end
    pcall(News.Show, News, false)
  end
  C_Timer.After(6, try)
end)
