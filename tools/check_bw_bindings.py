"""생존기 알림 보스 바인딩 ↔ BigWigs / LittleWigs 타이머 번호 대조 (배포 ZIP 에 안 들어감).

바인딩은 Naowh Smart Reminders 의 bwtimer 트리거 = BigWigs 막대의 주문 번호로 울린다.
그래서 「전투 로그의 시전 번호」 가 아니라 「BigWigs 모듈이 막대에 쓰는 번호」 와 맞는지 본다.

  git clone --depth 1 https://github.com/BigWigsMods/BigWigs.git    <dir>/BigWigs
  git clone https://github.com/BigWigsMods/LittleWigs.git           <dir>/LittleWigs   (이력까지 보려면 전체)
  python tools/check_bw_bindings.py <dir>

분류: BAR = 타이머 번호 · AURA = 모듈에 디버프(SetAuraData)로만 있음 (같은 기술 시전 번호가 따로 묶여 있는지 같이 표시)
      NONE = 모듈에 없음 (Naowh 프로필에서 온 피해/디버프 번호 짝일 가능성 · 그 자체로 틀렸다는 뜻 아님)
"""
import json, os, re, sys

PROFILE = os.path.join(os.path.dirname(__file__), '..', 'NiniTools', 'Modules', 'NSR', 'SmartRemindersProfile.lua')


def index_modules(root):
    idx = {}
    for sub in ('LittleWigs', 'BigWigs'):
        for dp, _, fs in os.walk(os.path.join(root, sub)):
            for f in fs:
                if not f.endswith('.lua'):
                    continue
                s = open(os.path.join(dp, f), encoding='utf-8', errors='replace').read()
                m = re.search(r'SetEncounterID\(\s*(\{[^}]*\}|\d+)\s*\)', s)
                if not m:
                    continue
                code = re.sub(r'--[^\n]*', '', s)
                bars = set()
                rm = re.search(r'SetRenames\(\{(.*?)\n\}\)', code, re.S)
                if rm:
                    bars |= {int(x) for x in re.findall(r'\[(\d{5,})\]\s*=', rm.group(1))}
                bars |= {int(x) for x in re.findall(r'(?:CDBar|Bar|CastBar|TargetBar)\(\s*(\d{5,})', code)}
                aura = {}
                am = re.search(r'SetAuraData\(\{(.*?)\n\}\)', s, re.S)
                if am:
                    for line in am.group(1).splitlines():
                        a = re.search(r'\{(\d{5,})', line)
                        c = re.search(r'SpellName\((\d+)\)', line)
                        if a:
                            aura[int(a.group(1))] = int(c.group(1)) if c and c.group(1) != a.group(1) else None
                name = re.search(r'NewBoss\("([^"]+)"', s)
                for e in (int(x) for x in re.findall(r'\d+', m.group(1))):
                    idx[e] = {'name': name.group(1) if name else f, 'bars': bars, 'aura': aura}
    return idx


def read_bindings():
    s = open(PROFILE, encoding='utf-8').read()
    out = []
    a = s.index('    abilityBindings = {')
    spec = enc = None
    depth = 0
    for line in s[a:].splitlines():
        depth += line.count('{') - line.count('}')
        m = re.match(r'\s{8}\["(\d+)"\] = \{', line)
        if m:
            spec = m.group(1)
        m = re.match(r'\s{12}\["(\d+)"\] = \{', line)
        if m:
            enc = int(m.group(1))
        m = re.match(r'\s{16}\[(\d+)\] = \{', line)
        if m and spec == '259':
            out.append(('M+', enc, int(m.group(1))))
        if depth <= 0:
            break
    r0 = s.index('local ROGUE_RAID_PROFILE_DEFAULTS = {')
    r1 = s.index('local ROGUE_RAID_PROFILE_SEED_VERSION')
    for line in s[r0:r1].splitlines():
        m = re.match(r'\s{4}\[(\d+)\] = \{', line)
        if m:
            enc = int(m.group(1))
        m = re.match(r'\s{8}\[(\d+)\] = \{', line)
        if m:
            out.append(('레이드', enc, int(m.group(1))))
    return out


def main(root):
    idx = index_modules(root)
    rows = read_bindings()
    bound = {}
    for kind, e, sid in rows:
        bound.setdefault(e, set()).add(sid)
    counts = {}
    for kind, e, sid in rows:
        mod = idx.get(e)
        if not mod:
            cls, note = 'NOMOD', ''
        elif sid in mod['bars']:
            cls, note = 'BAR', ''
        elif sid in mod['aura']:
            cast = mod['aura'][sid]
            cls = 'AURA'
            note = '' if cast is None else f'시전 {cast} ' + ('묶여 있음' if cast in bound[e] else '안 묶임 ← 확인')
        else:
            cls, note = 'NONE', ''
        counts[(kind, cls)] = counts.get((kind, cls), 0) + 1
        if cls != 'BAR':
            print(f'{kind:3} {e:5} {(mod or {}).get("name", "?")[:24]:24} {sid:8} {cls:5} {note}')
    print()
    for k in sorted(counts):
        print(k, counts[k])


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else '.')
