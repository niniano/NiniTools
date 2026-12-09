# NiniTools Lua 파일 전체 구문 검사 (WoW 와 같은 Lua 5.1) · 실행: python tests/check_lua51.py
import glob, os, sys, lupa.lua51 as lupa
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'NiniTools')
L = lupa.LuaRuntime(); f = L.eval('function(s,n) local x,e=loadstring(s,n) return e end')
ps = sorted(glob.glob(os.path.join(root, '**', '*.lua'), recursive=True)); bad = 0
for p in ps:
    e = f(open(p, encoding='utf-8').read(), os.path.relpath(p, root))
    if e: bad += 1; print(e)
# TOC 에 적힌 파일이 다 있는지
for toc in glob.glob(os.path.join(root, '*.toc')):
    for line in open(toc, encoding='utf-8'):
        line = line.strip()
        if line and not line.startswith('#') and line.endswith('.lua'):
            if not os.path.exists(os.path.join(root, *line.split('\\'))): bad += 1; print('TOC 누락', os.path.basename(toc), line)
print(f'Lua {len(ps)}개 · 문제 {bad}개'); sys.exit(1 if bad else 0)
