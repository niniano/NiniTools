# NiniTools 던전 보스 표 만들기: CMaNGOS classic-db (GPL-3.0) 의 instance_dungeon_encounters · instance_encounters · creature_template 에서
# 지도 ID · 보스 순서 · 보스 NPC ID · 영어 이름 · 모델(디스플레이) ID 만 뽑는다.
import sys, mysqldump_rows as M
SQL = sys.argv[1]; OUT = sys.argv[2]
PARTY = [389, 43, 36, 33, 34, 48, 189, 90, 47, 129, 70, 209, 349, 109, 230, 229, 429, 289, 329]
WINGS = {
  189: [("graveyard", "Graveyard", {"묘지"}, [3983, 4543]),
        ("library", "Library", {"도서관"}, [3974, 6487]),
        ("armory", "Armory", {"무기고"}, [3975]),
        ("cathedral", "Cathedral", {"대성당"}, [4542, 3977])],
  229: [("lower", "Lower", {"하층", "하부"}, [9196, 9236, 9237, 10596, 10584, 9736, 10268, 10220, 9568]),
        ("upper", "Upper", {"상층", "상부"}, [9816, 10264, 10429, 10430, 10363])],
  429: [("east", "East", {"동쪽", "동부"}, [11490, 13280, 14327, 11492]),
        ("west", "West", {"서쪽", "서부"}, [11488, 11487, 11496, 11489, 11486]),
        ("north", "North", {"북쪽", "북부"}, [14326, 14322, 14321, 14323, 14325, 14324, 11501])],
}
# 한 전투에 여럿이 나오는 보스: 같이 잡히는 NPC 도 줄에 이어 둠 (대상으로 잡았을 때 같은 줄로 알아봄)
EXTRA_NPCS = {3977: [3976]}   # 화이트메인 ↔ 붉은십자군 사령관 모그레인
e = [r for r in M.table(SQL, 'instance_dungeon_encounters') if r['Difficulty'] == 0]
ie = {r['entry']: r for r in M.table(SQL, 'instance_encounters')}
ct = {r['Entry']: r for r in M.table(SQL, 'creature_template')}
def lua(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
out = ["-- NiniTools: 포에버 던전 보스 표 (tools/gen_dr_bosses.py 로 만듦 · 손으로 고치지 말 것)",
       "-- 지도 ID · 보스 순서 · NPC ID · 영어 이름 · 모델 ID 는 CMaNGOS classic-db (https://github.com/cmangos/classic-db, GPL-3.0) 에서 뽑음.",
       "-- 게임 속 이름 · 모델은 Blizzard Entertainment 의 것. 한글 이름은 게임 안에서 NPC 정보로 채움.",
       "local ADDON_NAME, NT = ...", "NT = NT or _G.NiniTools", "",
       "-- [지도 ID] = { bosses = { { NPC ID, 영어 이름, 모델 ID, 전투(encounter) ID, 같이 잡히는 NPC... }, ... } }",
       "-- 전투 ID 는 클래식 번호 · 포에버가 번호를 바꾼 던전(죽음의 폐광 등)은 잡을 때 NPC · 이름으로 배움",
       "-- 날개가 있는 던전은 wings = { { key, 영어, { 한글 낱말 }, { NPC ID... } } } 로 나눔",
       "NT.DungeonBossData = {"]
for m in PARTY:
    rs = sorted([r for r in e if r['MapId'] == m], key=lambda x: x['EncounterIndex'])
    it = [r for r in M.table(SQL, 'instance_template') if r['map'] == m] if False else None
    out.append("  [%d] = { bosses = {" % m)
    for r in rs:
        npc = ie[r['Id']]['creditEntry']
        disp = ct.get(npc, {}).get('ModelId1') or 0
        extra = "".join(", %d" % x for x in EXTRA_NPCS.get(npc, []))
        out.append("    { %d, %s, %d, %d%s }," % (npc, lua(r['EncounterName']), disp, r['Id'], extra))
    out.append("  },")
    if m in WINGS:
        out.append("  wings = {")
        for key, en, ko, npcs in WINGS[m]:
            allnpc = {ie[r['Id']]['creditEntry'] for r in rs}
            assert set(npcs) <= allnpc, (m, key, set(npcs) - allnpc)
            out.append("    { %s, %s, { %s }, { %s } }," % (lua(key), lua(en), ", ".join(lua(k) for k in sorted(ko)), ", ".join(map(str, npcs))))
        out.append("  },")
    out.append("  },")
out.append("}")
open(OUT, "w", encoding="utf-8").write("\n".join(out) + "\n")
print("ok", len(PARTY))
