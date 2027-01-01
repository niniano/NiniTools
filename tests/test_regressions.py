# NiniTools 2.11.0 ~ 2.15.0 회귀 테스트 (가짜 WoW API · Lua 5.1)
# 실행: pip install lupa 후  python tests/test_regressions.py
# 실제 WoW 클라이언트 테스트가 아님 — 매크로 소유권 · 이벤트 분배기 오류 격리 · 포에버 매크로 보호 · NSRT 전문화 순서만 확인
import sys, lupa.lua51 as lupa
import os
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','NiniTools')+os.sep
def rd(p): return open(ROOT+p,encoding='utf-8').read()
fails=[]
def check(name,cond):
    print(('OK   ' if cond else 'FAIL ')+name)
    if not cond: fails.append(name)

MOCK=r'''
issecretvalue=function() return false end
NiniToolsDB={modules={}}
NT={ printed={} }
function NT:GetDB() return NiniToolsDB end
function NT:Print(m) table.insert(self.printed,m) end
timers={}
C_Timer={After=function() end, NewTimer=function(d,fn) local t={fn=fn}; t.Cancel=function(s) s.cancelled=true end; table.insert(timers,t); return t end}
function fire() local ts=timers; timers={}; local n=0; for _,t in ipairs(ts) do if not t.cancelled then t.fn(); n=n+1 end end; return n end
nativeReg={}; failRegister={}
CreateFrame=function()
  return {RegisterEvent=function(self,e) if failRegister[e] then error("unknown event "..e) end nativeReg[e]=true end,
          RegisterUnitEvent=function(self,e) nativeReg[e]=true end,
          UnregisterEvent=function(self,e) nativeReg[e]=nil end,
          SetScript=function(self,k,fn) self[k]=fn end}
end
errs={}
geterrorhandler=function() return function(e) table.insert(errs,tostring(e)) end end
CLASS="ROGUE"; GUID="Player-1-A"
UnitClass=function() return "x",CLASS end
UnitGUID=function() return GUID end
C_SpellBook={IsSpellKnown=function() return true end}
C_Spell={GetSpellInfo=function(id) return {name=(id==1766 and "발차기" or "속임수 거래"), iconID=1} end}
UNKNOWNOBJECT="?"; MAX_ACCOUNT_MACROS=120
-- 캐릭터 전용 매크로는 캐릭터마다 따로
charMacros={}; readFail=false
local function M() charMacros[GUID]=charMacros[GUID] or {}; return charMacros[GUID] end
GetNumMacros=function() local n=0 for _ in pairs(M()) do n=n+1 end return 0,n end
GetMacroInfo=function(i) local m=M()[i] if m then if readFail then return m.name,nil,nil end return m.name,m.icon,m.body end end
CreateMacro=function(n,ic,b) local t=M(); local i=121; while t[i] do i=i+1 end t[i]={name=n,icon=ic,body=b}; return i end
EditMacro=function(i,n,ic,b) M()[i]={name=n,icon=ic,body=b} end
function body(name) for _,m in pairs(M()) do if m.name==name then return m.body end end end
function setbody(name,b) for _,m in pairs(M()) do if m.name==name then m.body=b end end end
InCombatLockdown=function() return false end
IsInGroup=function() return true end; IsInRaid=function() return false end
GetNumSubgroupMembers=function() return 1 end
UnitGroupRolesAssigned=function() return "TANK" end
UnitFullName=function() return TANK end
UnitIsUnit=function() return false end
TANK="탱A"
'''
def runtime():
    L=lupa.LuaRuntime(); L.execute(MOCK)
    L.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd('EventDispatcher.lua'))
    L.execute('NT.EventDispatcher=NiniTools.EventDispatcher')
    return L
def load(L,p): L.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd(p))

# ---------- H2 · M3 이벤트 분배기 ----------
L=runtime(); ED=L.eval('NT.EventDispatcher')
L.execute('''
log={}
local a=NT.EventDispatcher:CreateProxy("A"); a:RegisterEvent("TEST"); a:SetScript("OnEvent",function() table.insert(log,"A"); error("A 오류") end)
local b=NT.EventDispatcher:CreateProxy("B"); b:RegisterEvent("TEST"); b:SetScript("OnEvent",function(_,e,x) table.insert(log,"B:"..tostring(x)) end)
NT.EventDispatcher._native.OnEvent(NT.EventDispatcher._native,"TEST",7)
''')
check('H2 A 오류 뒤에도 B 실행 · 인자 전달', L.eval('table.concat(log,",")')=='A,B:7')
check('H2 A 오류는 오류 처리기로 보고됨', L.eval('#errs')==1 and 'A 오류' in L.eval('errs[1]'))
check('H2 진단 숫자 callbackErrors=1', L.eval('NT.EventDispatcher:GetStats().callbackErrors')==1)
L.execute('''failRegister.BADEVT=true
c=NT.EventDispatcher:CreateProxy("C"); c:RegisterEvent("BADEVT")''')
check('M3 등록 실패 → 등록됨으로 기록 안 함', L.eval('NT.EventDispatcher._events.BADEVT.mode')==None and L.eval('NT.EventDispatcher:GetStats().registerFailures')==1)
L.execute('failRegister.BADEVT=nil; d=NT.EventDispatcher:CreateProxy("D"); d:RegisterEvent("BADEVT")')
check('M3 다음 등록 때 다시 시도해 성공', L.eval('NT.EventDispatcher._events.BADEVT.mode')=='global' and L.eval('nativeReg.BADEVT')==True)

# ---------- H1 속거 캐릭터별 기록 ----------
L=runtime(); load(L,'Modules/Kick/MacroOwner.lua'); load(L,'Modules/Kick/TricksMacro.lua')
TM=L.eval('NT.TricksMacro')
def upd(force=False): return tuple(TM.Update(TM,True,force))
L.execute('GUID="Player-1-A"; TANK="탱A"'); r=upd()
check('H1 도적A 생성', r[0]==True and '@탱A' in L.eval('body("NiniTricks")'))
L.execute('GUID="Player-1-B"; TANK="탱B"'); r=upd()
check('H1 도적B 생성', r[0]==True and '@탱B' in L.eval('body("NiniTricks")'))
L.execute('GUID="Player-1-A"; TANK="탱C"'); r=upd()
check('H1 도적A 복귀 · 탱커 바뀜 → 자동 갱신 (멈추지 않음)', r[0]==True and '@탱C' in L.eval('body("NiniTricks")'))
L.execute('setbody("NiniTricks","/cast [@내맘] 속임수 거래"); TANK="탱D"'); r=upd()
check('H1 도적A 직접 고침 → 멈춤(userEdited)', r[0]==False and '직접 고친' in r[1] and L.eval('body("NiniTricks")')=='/cast [@내맘] 속임수 거래')
L.execute('GUID="Player-1-B"; TANK="탱E"'); r=upd()
check('H1 도적B 는 A 의 수정과 무관하게 자동 갱신', r[0]==True and '@탱E' in L.eval('body("NiniTricks")'))
L.execute('GUID="Player-1-A"'); TM.SetEnabled(TM,False); TM.SetEnabled(TM,True)
check('H1 도적A 껐다 켜도 직접 고친 것 유지', L.eval('body("NiniTricks")')=='/cast [@내맘] 속임수 거래')
r=upd(True)
check('H1 「지금 갱신」 → 니니툴 내용으로', r[0]==True and '@탱E' in L.eval('body("NiniTricks")'))
# 예전 시험판 계정 공통 기록 인정
L2=runtime(); load(L2,'Modules/Kick/MacroOwner.lua'); load(L2,'Modules/Kick/TricksMacro.lua'); TM2=L2.eval('NT.TricksMacro')
L2.execute('GUID="Player-9-X"; TANK="탱A"')
b0=TM2.Body(TM2,'탱A',None)
L2.execute('CreateMacro("NiniTricks",nil,...); NT.TricksMacro:GetDB().written={NiniTricks=...}', b0)
L2.execute('TANK="탱B"'); r=tuple(TM2.Update(TM2,True))
check('H1 예전 공통 기록과 같은 본문은 니니툴 것으로 인정 후 갱신', r[0]==True and '@탱B' in L2.eval('body("NiniTricks")'))
L2.execute('GUID="Player-9-Y"; CreateMacro("NiniTricks",nil,"/cast 내것"); TANK="탱C"'); r=tuple(TM2.Update(TM2,True))
check('H1 공통 기록과 다른 본문(다른 캐릭)은 자동으로 안 고침', r[0]==False and L2.eval('body("NiniTricks")')=='/cast 내것')
# M1 재시도
L.execute('GUID="Player-1-A"; readFail=true; TANK="탱F"; timers={}'); r=upd()
n=sum(L.eval('fire()') for _ in range(9))
check('M1 본문 못 읽음 → 덮어쓰지 않고 5초 재시도 최대 6번', r[0]==False and n==6 and '@탱E' in L.eval('body("NiniTricks")'))
L.execute('readFail=false'); r=upd()
check('M1 읽기 회복 후 갱신', r[0]==True and '@탱F' in L.eval('body("NiniTricks")'))

# ---------- H3 포에버 매크로 ----------
L=runtime(); load(L,'Modules/Kick/MacroOwner.lua'); load(L,'Modules/Kick/ForeverMacros.lua'); FM=L.eval('NT.ForeverMacros')
L.execute('GUID="Player-2-A"; CreateMacro("NiniKickFocus",1,"/cast 사용자 전용 기술")')
r=tuple(FM.Ensure(FM,True))
check('H3 기록 없는 사용자 NiniKickFocus 는 안 덮어씀', L.eval('body("NiniKickFocus")')=='/cast 사용자 전용 기술' and r[0]==False)
check('H3 차단 매크로(NiniKickAuto)는 새로 만듦', (L.eval('body("NiniKickAuto")') or '').startswith('#showtooltip 발차기'))
check('H3 상태 줄에 멈춤 표시', '자동 갱신 멈춤' in FM.Status(FM))
r=tuple(FM.Ensure(FM,False,True))
check('H3 「지금 만들기 / 갱신」 → 니니툴 내용으로', r[0]==True and L.eval('body("NiniKickFocus")')==FM.FocusBody(FM,1))
FM.SetMarker(FM,3)
check('H3 징표 바꾸면 자동 갱신 (니니툴 기록과 같음)', L.eval('body("NiniKickFocus")')==FM.FocusBody(FM,3))
L.execute('setbody("NiniKickAuto","/cast 내 차단")'); FM.SetMarker(FM,4)
check('H3 직접 고친 NiniKickAuto 유지 · Focus 는 갱신', L.eval('body("NiniKickAuto")')=='/cast 내 차단' and L.eval('body("NiniKickFocus")')==FM.FocusBody(FM,4))
FM.SetEnabled(FM,False); FM.SetEnabled(FM,True)
check('H3 껐다 켜도 직접 고친 것 유지', L.eval('body("NiniKickAuto")')=='/cast 내 차단')
# 2.11.0 전에 만든 매크로(기록 없음) 호환
L.execute('GUID="Player-2-B"')
L.execute('CreateMacro("NiniKickFocus",1,...)', FM.FocusBody(FM,2))
L.execute('CreateMacro("NiniKickAuto",1,...)', FM.AutoBody(FM,'발차기'))
L.execute('NT.ForeverMacros:GetDB().marker=5'); r=tuple(FM.Ensure(FM,True))
check('H3 예전 판이 만든 매크로는 인정해서 자동 갱신', r[0]==True and L.eval('body("NiniKickFocus")')==FM.FocusBody(FM,5))
L.execute('readFail=true; timers={}; NT.ForeverMacros:GetDB().marker=6'); r=tuple(FM.Ensure(FM,True))
n=sum(L.eval('fire()') for _ in range(9))
check('H3 본문 못 읽음 → 안 덮어씀 · 재시도 최대 6번', r[0]==False and n==6 and L.eval('body("NiniKickFocus")')==FM.FocusBody(FM,5))

# ---------- M2 NSRT ----------
src=rd('Modules/NSRT/NSRTImport.lua')
i=src.index('local function applyOverride'); j=src.index('\nend',i)+4
k=src.index('local function restoreOverride'); kk=src.index('\nend',k)+4
L=lupa.LuaRuntime()
L.execute('''
SPEC=259
C_SpecializationInfo={GetSpecialization=function() return 1 end, GetSpecializationInfo=function() return SPEC end}
NSRT={PersonalReminders={nini_sub=true, user_assa=true}, PersonalReminderSpecs={nini_sub=261, user_assa=259},
      ActivePersonalReminder={ck={[3000]="user_legacy"}}, ActivePersonalReminderSpecs={ck={[259]={[3000]="user_assa"}}}}
local function getCharOverrides(db, ck) db.overrides=db.overrides or {}; db.overrides[ck]=db.overrides[ck] or {}; return db.overrides[ck] end
local function mySpecID() return SPEC end
local specPointerMap = function(ck, specID, create)
  local byChar = NSRT.ActivePersonalReminderSpecs[ck]; if not byChar then if not create then return nil end byChar={}; NSRT.ActivePersonalReminderSpecs[ck]=byChar end
  local map=byChar[specID]; if not map then if not create then return nil end map={}; byChar[specID]=map end; return map end
''' + src[k:kk] + '\n' + src[i:j] + '''
db={}
r1=applyOverride(db,"ck",3000,"nini_sub")
SPEC=261
r2=applyOverride(db,"ck",3000,"nini_sub")
r2slot=NSRT.ActivePersonalReminderSpecs.ck[261][3000]
SPEC=259
r3=applyOverride(db,"ck",3000,"nini_sub")
''')
check('M2 암살로 잠행 메모 적용 → false · 칸 안 바뀜', L.eval('r1')==False and L.eval('NSRT.ActivePersonalReminder.ck[3000]')=='user_legacy' and L.eval('NSRT.ActivePersonalReminderSpecs.ck[259][3000]')=='user_assa')
check('M2 잠행에서는 적용됨', L.eval('r2')==True and L.eval('r2slot')=='nini_sub')
check('M2 다시 암살 → 걸어 둔 것 되돌리고 사용자 칸 유지', L.eval('r3')==False and L.eval('NSRT.ActivePersonalReminder.ck[3000]')=='user_legacy' and L.eval('NSRT.ActivePersonalReminderSpecs.ck[261][3000]')==None and L.eval('NSRT.ActivePersonalReminderSpecs.ck[259][3000]')=='user_assa')

# ---------- 차단 징표 캐릭터별 (본섭 Kick Core · 포에버) ----------
src=rd('Modules/Kick/Core.lua')
a=src.index('local function markerCharKey()'); b=src.index('RDE.SetInterruptMarker=function')
L=runtime(); load(L,'Modules/Kick/MacroOwner.lua')
L.execute('_G.NiniTools=NT; RDE={}; db={interruptMarker=1}\n'+src[a:b])
L.execute('GUID="Player-3-NINI"; RDE.LoadCharacterMarker()')          # 처음: 지금 값(1)으로 시작
L.execute('db.interruptMarker=7; RDE.SaveCharacterMarker()')            # 니니 → 가위표
L.execute('GUID="Player-3-HARE"; RDE.LoadCharacterMarker()')           # 하레 처음: 지금 값(7)에서 시작
L.execute('db.interruptMarker=4; RDE.SaveCharacterMarker()')            # 하레 → 세모
L.execute('GUID="Player-3-NINI"; RDE.LoadCharacterMarker()')
check('징표 본섭: 니니 접속 → 가위표(7)', L.eval('db.interruptMarker')==7)
L.execute('GUID="Player-3-HARE"; RDE.LoadCharacterMarker()')
check('징표 본섭: 하레 접속 → 세모(4)', L.eval('db.interruptMarker')==4)
L.execute('db.briefingAutoActive=true; db.briefingSavedState={interruptMarker=4}; db.interruptMarker=2; RDE.SaveCharacterMarker()')
check('징표 본섭: 자동 브리핑이 잠깐 바꾼 징표는 저장 안 함 (기본값 4 유지)', L.eval('db.charInterruptMarker["Player-3-HARE"]')==4)
L.execute('GUID="Player-3-NINI"; RDE.LoadCharacterMarker()')
check('징표 본섭: 브리핑 중 접속하면 끝난 뒤 돌아올 값만 이 캐릭터 것으로', L.eval('db.briefingSavedState.interruptMarker')==7 and L.eval('db.interruptMarker')==2)
L=runtime(); load(L,'Modules/Kick/MacroOwner.lua'); load(L,'Modules/Kick/ForeverMacros.lua'); FM=L.eval('NT.ForeverMacros')
L.execute('GUID="Player-4-A"'); FM.LoadCharacterMarker(FM); FM.SetMarker(FM,7)
L.execute('GUID="Player-4-B"'); FM.LoadCharacterMarker(FM); FM.SetMarker(FM,4)
L.execute('GUID="Player-4-A"'); FM.LoadCharacterMarker(FM)
check('징표 포에버: A 접속 → 7 · 매크로도 7', L.eval('NT.ForeverMacros:GetDB().marker')==7)
L.execute('GUID="Player-4-B"'); FM.LoadCharacterMarker(FM); FM.Ensure(FM,True)
check('징표 포에버: B 접속 → 4 · B 매크로 4', L.eval('NT.ForeverMacros:GetDB().marker')==4 and L.eval('body("NiniKickFocus")')==FM.FocusBody(FM,4))

# ---------- 2.12.0 이벤트 등록 실패 → 추가 구독 없이 스스로 복구 ----------
L=runtime()
L.execute("""
after={}
C_Timer.After=function(d,fn) table.insert(after,{d=d,fn=fn}) end
function runAfter() local a=after; after={}; for _,t in ipairs(a) do t.fn() end; return #a end
failRegister.ONCE=true
local p=NT.EventDispatcher:CreateProxy("P"); p:RegisterEvent("ONCE")
failRegister.ONCE=nil
""")
check('2.12.0 첫 등록 실패 → 미등록 · 1초 뒤 재시도 예약', L.eval('nativeReg.ONCE')==None and L.eval('#after')==1 and L.eval('after[1].d')==1)
L.eval('runAfter()')
st=L.eval('NT.EventDispatcher:GetStats()')
check('2.12.0 추가 구독 없이 복구 · 진단 숫자', L.eval('nativeReg.ONCE')==True and st.registerRecovered==1 and st.failedEvents==0 and L.eval('#after')==0)
L.execute('failRegister.ALWAYS=true; local q=NT.EventDispatcher:CreateProxy("Q"); q:RegisterEvent("ALWAYS")')
d=[]
for _ in range(5):
    if L.eval('#after')==0: break
    d.append(L.eval('after[1].d')); L.eval('runAfter()')
st=L.eval('NT.EventDispatcher:GetStats()')
check('2.12.0 계속 실패하면 1·3·5초 세 번 뒤 포기', d==[1,3,5] and st.registerGaveUp==1 and st.failedEvents==1)
L.execute('failRegister.GONE=true; g=NT.EventDispatcher:CreateProxy("G"); g:RegisterEvent("GONE"); g:UnregisterEvent("GONE"); failRegister.GONE=nil')
L.eval('runAfter()')
check('2.12.0 그 사이 필요 없어진 이벤트는 다시 등록 안 함', L.eval('nativeReg.GONE')==None and L.eval('NT.EventDispatcher:GetStats().registerRecovered')==1)

# ---------- 2.12.0 추가 검수: 매크로 집기 실패 · 포에버 귓 공백 이름 ----------
L=runtime(); load(L,'Modules/Kick/MacroOwner.lua'); load(L,'Modules/Kick/TricksMacro.lua')
TM=L.eval('NT.TricksMacro')
L.execute('GUID="Player-91-P"; TANK="탱A"')
_ = tuple(TM.Update(TM,True))
L.execute('PickupMacro=function() error("protected pickup") end')
r=TM.PickUp(TM)
check('2.12 단축바 매크로 집기 실패 → 성공 안내 금지', r==False and '집지 못했어요' in L.eval('NT.printed[#NT.printed]'))
L.execute('pickedIndex=nil; PickupMacro=function(i) pickedIndex=i end')
r=TM.PickUp(TM)
check('2.12 단축바 매크로 집기 성공', r==True and L.eval('pickedIndex')==121)

L=runtime()
L.execute('''leader="   "; recipients={}; C_LFGList={GetSearchResultInfo=function(id) return {leaderName=leader} end};
C_ChatInfo={SendChatMessage=function(text,mode,language,to) table.insert(recipients,to) end};
UnitLevel=function() return 60 end; GetTime=function() return 100 end''')
load(L,'Modules/Social/LFGWhisper.lua')
LW=L.eval('NT.LFGWhisper')
r=LW.Whisper(LW,1)
check('2.12 포에버 귓 공백만 있는 파티장 차단', r==False and L.eval('#recipients')==0)
L.execute('leader="  탱커  "')
r=LW.Whisper(LW,1)
check('2.12 포에버 귓 이름 앞뒤 공백 정리', r==True and L.eval('recipients[1]')=='탱커')
LW.SetEnabled(LW,False)
r=LW.Whisper(LW,1)
check('2.12 포에버 귓 기능 OFF 시 전송 금지', r==False and L.eval('#recipients')==1)

# ---------- 2.15.0 인게임: 포에버에서 파티를 골라도 귓이 안 켜짐 (선택 번호 nil) ----------
def lw_case(setup):
    L=runtime()
    L.execute("""C_LFGList={GetSearchResultInfo=function(id) return {leaderName="파티장"..id} end}
local function mark(on) return {IsShown=function() return on end} end
function mkrow(id,on) return {resultID=id, Selected=mark(on), IsShown=function() return true end} end
LFGBrowseFrame={ScrollBox={rows={}, GetFrames=function(self) return self.rows end}}
"""+setup)
    load(L,'Modules/Social/LFGWhisper.lua')
    return L
L=lw_case('LFGBrowseFrame.selectionBehavior={GetSelectedElementData=function() return {{data={resultID=41}}} end}')
check('2.15 포에버 귓: 선택 목록 [1].data.resultID (포에버 원본 모양)', L.eval('NT.LFGWhisper.SelectedResultID()')==41 and L.eval('NT.LFGWhisper.lastPath')=='선택 목록')
L=lw_case('LFGBrowseFrame.selectionBehavior={GetFirstSelectedElementData=function() return {GetData=function() return {resultID=52} end} end}')
check('2.15 포에버 귓: 노드가 GetData() 로만 줄 때', L.eval('NT.LFGWhisper.SelectedResultID()')==52)
L=lw_case('LFGBrowseFrame.selectionBehavior={GetSelectedElementData=function() return {{}} end}; LFGBrowseFrame.ScrollBox.rows={mkrow(7,false),mkrow(9,true),mkrow(11,false)}')
check('2.15 포에버 귓: 선택 목록으로 못 읽으면 금색 선택 표시가 켜진 줄에서 찾음', L.eval('NT.LFGWhisper.SelectedResultID()')==9 and L.eval('NT.LFGWhisper.lastPath')=='선택된 줄')
L=lw_case('''LFGBrowseFrame.selectionBehavior={GetSelectedElementData=function() return {} end}
LFGBrowseFrame.ScrollBox.rows={mkrow(7,false)}
local other={IsShown=function() return true end, box={rows={mkrow(21,false),mkrow(23,true)}, GetFrames=function(self) return self.rows end}}
LFGBrowseFrame.GetChildren=function() return LFGBrowseFrame.ScrollBox, other end''')
check('2.15 포에버 귓: 다른 애드온이 창 안에 띄운 자기 목록(NaowhForever FinderRoles 모양)에서도 찾음', L.eval('NT.LFGWhisper.SelectedResultID()')==23 and L.eval('NT.LFGWhisper.lastPath')=='선택된 줄')
L=lw_case('LFGBrowseFrame.selectionBehavior={GetSelectedElementData=function() return {} end}; LFGBrowseFrame.ScrollBox.rows={mkrow(7,false),mkrow(9,false)}')
check('2.15 포에버 귓: 아무것도 안 골랐으면 nil (버튼 꺼짐)', L.eval('NT.LFGWhisper.SelectedResultID()') is None and L.eval('NT.LFGWhisper.lastPath')=='못 찾음')

# ---------- FinderRoles 2.1.1 직접 조회 및 숨겨진 목록 오발송 방지 ----------
L=lw_case('LFGBrowseFrame.selectedResult=91; NaowhForever={FinderRolesSelected=function() return true,42 end}')
check('FinderRoles 자체 선택을 기본 목록보다 우선 사용', L.eval('NT.LFGWhisper.SelectedResultID()')==42 and L.eval('NT.LFGWhisper.lastPath')=='NaowhForever FinderRoles')
L.execute('NaowhForever.FinderRolesSelected=function() return true,nil end')
check('FinderRoles 선택 없음: 기본 목록의 남은 선택으로 보내지 않음', L.eval('NT.LFGWhisper.SelectedResultID()') is None and L.eval('NT.LFGWhisper.lastPath')=='FinderRoles 선택 없음')
L.execute('NaowhForever.FinderRolesSelected=function() error("unavailable") end')
check('FinderRoles 조회 실패: 다른 파티 ID로 넘어가지 않음', L.eval('NT.LFGWhisper.SelectedResultID()') is None)
L.execute('NaowhForever.FinderRolesSelected=function() return false,nil end')
check('FinderRoles 숨김: 기본 목록 호환', L.eval('NT.LFGWhisper.SelectedResultID()')==91)
L=lw_case('LFGBrowseFrame.selectionBehavior={GetSelectedElementData=function() return {resultID=61} end}')
check('선택 데이터가 직접 resultID를 가진 경우', L.eval('NT.LFGWhisper.SelectedResultID()')==61)
L=lw_case('LFGBrowseFrame.selectionBehavior={GetSelectedElementData=function() return 64 end}')
check('선택 데이터가 숫자 ID 자체인 경우', L.eval('NT.LFGWhisper.SelectedResultID()')==64)
L=lw_case('LFGBrowseFrame.selectedResult=91; NaowhForever={FinderRolesSelected=function() return true,0 end}')
check('FinderRoles 잘못된 ID 거부', L.eval('NT.LFGWhisper.SelectedResultID()') is None)

# ---------- 2.15.0 포에버 퀘스트 아이템 안내 (KeepOrToss 표 · 판정 이식) ----------
def qi_case(race, faction, level, setup=''):
    L=runtime()
    L.execute(f'RACE={race}; FACTION="{faction}"; LEVEL={level}')
    L.execute("""active, done = {}, {}
C_QuestLog={IsOnQuest=function(q) return active[q]==true end, IsQuestFlaggedCompleted=function(q) return done[q]==true end}
CLASS={}
C_Item={GetItemInfoInstant=function(id) return id,nil,nil,nil,nil,CLASS[id] or 0,0 end,
        GetItemInfo=function(id) return "item"..id,nil,1,nil,nil,nil,nil,nil,nil,nil,5,CLASS[id] or 0,0,1,nil,nil,false end}
UnitRace=function() return "x","x",RACE end; UnitClass=function() return "Rogue","ROGUE",4 end
UnitFactionGroup=function() return FACTION end; UnitLevel=function() return LEVEL end
"""+setup)
    load(L,'Modules/QuestItems/QuestItemData.lua'); load(L,'Modules/QuestItems/QuestItems.lua')
    return L
def qi(L,id): return L.eval(f'(function() local r=NT.QuestItems.EvaluateItem({id}); if not r then return "nil" end; local g=NT.QuestItems.Badge(r); return r.status.."|"..tostring(r.canCleanup).."|"..tostring(g) end)()')
check('2.15 퀘템 표: KeepOrToss 표가 니니툴 이름 공간으로 읽힘', qi_case(1,'Alliance',52).eval('NT.QuestItemData.ITEMS[182][2]==6 and NT.QuestItemData.QUESTS[6][1]=="Bounty on Garrick Padfoot"'))
L=qi_case(1,'Alliance',5,'CLASS[182]=12; active[6]=true')
check('2.15 퀘템: 진행 중 퀘스트 아이템 → 보관 · Q', qi(L,182)=='active|false|Q')
L=qi_case(1,'Alliance',5,'CLASS[182]=12; done[6]=true')
check('2.15 퀘템: 끝난 퀘스트의 순수 퀘템 → 버려도 됨 · X', qi(L,182)=='done|true|X')
L=qi_case(2,'Horde',5,'CLASS[182]=12')
check('2.15 퀘템: 다른 진영 퀘스트 → 버려도 됨 · 사유 얼라이언스 전용', qi(L,182)=='unusable|true|X' and L.eval('NT.QuestItems.EvaluateItem(182).quests[1].reasonKey')=='alliance')
L=qi_case(1,'Alliance',52,'done[16]=true; done[99050]=true')
check('2.15 퀘템: 퀘스트 보상 표시(flag 2) 아이템은 끝나도 버림 판정 안 함', qi(L,159).split('|')[1]=='false')
L=qi_case(1,'Alliance',52,'CLASS[999999]=0')
check('2.15 퀘템: 퀘스트와 상관없는 아이템은 판정 없음', qi(L,999999)=='nil')
L=qi_case(1,'Alliance',52,'CLASS[999998]=12')
check('2.15 퀘템: 표에 없는 퀘스트 분류 아이템 → 「모름」 · 표시 없음', qi(L,999998)=='unknown|false|nil')
L=qi_case(1,'Alliance',5,'CLASS[182]=12; done[6]=true; tip={lines={}}; function tip:AddLine(t) table.insert(self.lines,t) end; function tip:AddDoubleLine(a,b) table.insert(self.lines,a.."|"..b) end')
L.execute('NT.QuestItems.AppendTooltip(tip,{id=182})')
check('2.15 퀘템 툴팁: 판정 · 퀘스트 줄', L.eval('#tip.lines')>=3 and '팔거나 버려도 됨' in L.eval('tip.lines[2]') and '완료' in L.eval('tip.lines[3]'))
L.execute('tip.lines={}; NT:GetDB().modules.questItems.tooltip=false; NT.QuestItems.AppendTooltip(tip,{id=182})')
check('2.15 퀘템 툴팁: 끄면 아무것도 안 붙임', L.eval('#tip.lines')==0)
# 2.16.1 게임: 도적 도구가 「버려도 됨」 → 버렸더니 자물쇠 따기 못 함
L=qi_case(1,'Alliance',60,'CLASS[5060]=15; done[1999]=true; done[2282]=true; done[2381]=true')
L.execute('_r=NT.QuestItems.EvaluateItem(5060,nil,nil,{isBound=true,quality=1})')
check('2.16.1 퀘템: 도적 도구는 관련 퀘스트를 다 끝내도 「버려도 됨」 아님 (표시 없음)', L.eval('_r.canCleanup')==False and L.eval('NT.QuestItems.Badge(_r)') is None)
L=qi_case(1,'Alliance',60,'CLASS[6265]=12; done[4784]=true')
check('2.16.1 퀘템: 도구 · 재료 목록(영혼의 조각)은 퀘스트 분류로 와도 「버려도 됨」 아님', L.eval('NT.QuestItems.EvaluateItem(6265).canCleanup')==False)
L=qi_case(1,'Alliance',5,'CLASS[182]=12; done[6]=true')
check('2.16.1 퀘템: 진짜 퀘스트 잡동사니는 여전히 X', qi(L,182)=='done|true|X')

# 2.16.1 배포 전 안전 보완: 원본 표의 역할/플래그 또는 귀속만으로 버림을 권하지 않음.
L=qi_case(1,'Alliance',60,'CLASS[3985]=15; done[620]=true; done[8552]=true')
L.execute('_r=NT.QuestItems.EvaluateItem(3985,nil,nil,{isBound=true,quality=1})')
check('안전: 퀘스트 시작 역할이 있는 귀속 기타 아이템도 자동 폐기 안내 금지',
      L.eval('_r.canCleanup')==False and L.eval('NT.QuestItems.Badge(_r)') is None)
L=qi_case(1,'Alliance',60,'CLASS[2450]=15; done[4292]=true')
L.execute('_r=NT.QuestItems.EvaluateItem(2450,nil,nil,{isBound=true,quality=1})')
check('안전: 퀘스트 소지/사용 도구(역할 4)는 일반 아이템이면 버림 안내 금지',
      L.eval('_r.canCleanup')==False and L.eval('NT.QuestItems.Badge(_r)') is None)
L=qi_case(1,'Alliance',5,'CLASS[182]=15; done[6]=true')
check('안전: 외부 DB 퀘스트 플래그(1) 단독으로는 버림 권하지 않음',
      qi(L,182)=='done|false|nil')
L=qi_case(1,'Alliance',60,'CLASS[3985]=12; done[620]=true; done[8552]=true')
check('안전: 게임 분류가 실제 퀘스트 아이템이면 완료 뒤 X 후보 유지',
      qi(L,3985)=='done|true|X')
L=qi_case(1,'Alliance',60,'''CLASS[3985]=15; done[620]=true; done[8552]=true
C_Container={GetContainerItemQuestInfo=function() return {isQuestItem=true} end}''')
L.execute('_r=NT.QuestItems.EvaluateItem(3985,0,1,{isBound=true,quality=1})')
check('안전: 가방에서 퀘스트 아이템으로 확인되면 기존 판정 유지',L.eval('_r.canCleanup')==True)

# 2.16.1 사용자: 「던전 기록 패널에 1골 15실 30코는 와우코인모양으로」
_drs=rd('Modules/Combat/DungeonRun.lua'); _drp=rd('Modules/Combat/DungeonRunPanel.lua')
L=lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute('NT={}; NiniTools=NT; CreateFrame=function() return setmetatable({}, {__index=function() return function() end end}) end')
_cs=_drs[_drs.index('local function comma'):_drs.index('\nfunction DR.Money')] if 'local function comma' in _drs else None
_cc=_drs[_drs.index('local COIN = {'):_drs.index('local CHECK')]
_cf=_drs[_drs.index('function DR.Coins'):]; _cf=_cf[:_cf.index('\nend\n')+5]
L.execute('local DR={}; _DR=DR\n'+(_cs or 'local function comma(n) return tostring(n) end')+'\n'+_cc+'\n'+_cf)
_c=L.eval('_DR.Coins(11530)')
check('2.16.1 던전 골드: 1골 15실 30코 → 동전 그림 3개 (글자 없음)', _c.count('|T')==3 and 'GoldIcon' in _c and 'SilverIcon' in _c and 'CopperIcon' in _c and '골' not in _c and _c.startswith('1|T'))
check('2.16.1 던전 골드: 0 인 단위는 뺌 · 0 이면 0코퍼', L.eval('_DR.Coins(10030)').count('|T')==2 and 'Silver' not in L.eval('_DR.Coins(10030)') and L.eval('_DR.Coins(0)').startswith('0|T') and 'Copper' in L.eval('_DR.Coins(0)'))
check('2.16.1 던전 골드: 패널 카드 · 작은 창 · 지출은 동전 그림 · 카드는 12 까지 줄임', _drp.count('self.Coins(')>=3 and 'self.Money(' not in _drp and '{ 15, 13, 12 }' in _drp)
check('2.16.1 던전 패널: 1시간 인스턴스 네모 5칸 (쓴 만큼 채움 · 다 차면 빨강 · 미니에선 숨김)', 'p.hourSq[i] = sq' in _drp and 'i <= usage and (full and "bad" or "accent") or "line"' in _drp and 'ui.hourBox:SetShown(not mini)' in _drp)
_toc_f=rd('NiniTools_Camelot.toc'); _toc_r=rd('NiniTools.toc')
check('2.15 퀘템: 포에버 TOC 에만 (본섭 제외)', 'Modules\\QuestItems\\QuestItemData.lua' in _toc_f and 'Modules\\QuestItems\\QuestItems.lua' in _toc_f and 'QuestItems' not in _toc_r)
check('2.15 GPL-3.0 · 출처 표시', 'GNU GENERAL PUBLIC LICENSE' in rd('LICENSE.txt') and 'KeepOrToss' in rd('NOTICE.txt') and 'QuestieDB' in rd('NOTICE.txt'))

# ---------- 2.12.0 추가 검수: false 를 nil 로 바꾸지 않기 ----------
src=rd('Modules/Kick/Core.lua')
i=src.index('local function safeBool(v)'); j=src.index('\nlocal function safeText(v)',i)
k=src.index('  local timerFlag=payload and safeBool(payload.timerKnown)')
kk=src.index('\n  local dur=',k)
L=lupa.LuaRuntime()
L.execute('issecretvalue=function() return false end\n'+src[i:j]+'\nfunction EvalTimer(payload)\n'+src[k:kk]+'\nreturn timerKnown\nend')
check('2.12 timerKnown=false → 쿨다운 원형 비표시', L.eval('EvalTimer({timerKnown=false})')==False)
check('2.12 timerKnown=true · 미기록은 기존값 유지', L.eval('EvalTimer({timerKnown=true})')==True and L.eval('EvalTimer({})')==True)

src=rd('Modules/NSR/TrashAoEFallback.lua')
i=src.index('local function IsPlain(v)'); j=src.index('\nlocal function CurrentInstanceID()',i)
L=lupa.LuaRuntime()
L.execute('''issecretvalue=function() return false end
UnitIsLieutenant=function() return false end
UnitCreatureFamily=function() return nil end
UnitShouldDisplaySpellTargetName=function() return false end
''' + src[i:j] + '''
CheckSafeLieutenant=SafeLieutenant
CheckSafeFamilyPresence=SafeFamilyPresence
CheckSafeTargetAPI=SafeTargetAPI
''')
check('2.12 쫄 식별 API false 를 false 로 유지',L.eval('CheckSafeLieutenant("nameplate1")')==False and L.eval('CheckSafeFamilyPresence("nameplate1")')==False and L.eval('CheckSafeTargetAPI("nameplate1")')==False)
L.execute('''UnitIsLieutenant=function() return true end
UnitCreatureFamily=function() return "늑대" end
UnitShouldDisplaySpellTargetName=function() return true end''')
check('2.12 쫄 식별 API true 유지',L.eval('CheckSafeLieutenant("nameplate1")')==True and L.eval('CheckSafeFamilyPresence("nameplate1")')==True and L.eval('CheckSafeTargetAPI("nameplate1")')==True)
L.execute('''UnitIsLieutenant=function() error("unknown") end
UnitCreatureFamily=function() error("unknown") end
UnitShouldDisplaySpellTargetName=function() error("unknown") end''')
check('2.12 쫄 식별 API 조회 실패는 nil 유지',L.eval('CheckSafeLieutenant("nameplate1")')==None and L.eval('CheckSafeFamilyPresence("nameplate1")')==None and L.eval('CheckSafeTargetAPI("nameplate1")')==None)

# ---------- 2.12.0 인게임 확인 뒤: 포에버 귓 버튼 위치 · 포에버 자가진단 ----------
L=runtime()
L.execute("""
local function mkframe(name, w)
  local o={children={}, points={}, w=w or 30, level=5, name=name}
  function o:GetName() return self.name end
  function o:GetObjectType() return self.otype or "Frame" end
  function o:GetChildren() return unpack(self.children) end
  function o:SetPoint(...) table.insert(self.points,{...}) end
  function o:ClearAllPoints() self.points={} end
  function o:GetPoint(i) local p=self.points[i or 1]; if p then return p[1],p[2] end end
  function o:GetWidth() return self.w end
  function o:SetSize(w) self.w=w end
  function o:SetText(t) self.text=t end
  function o:SetScript(k,fn) self[k]=fn end
  function o:RegisterEvent() end
  function o:UnregisterAllEvents() end
  function o:SetEnabled(v) self.enabled=v end
  function o:Show() end
  function o:Hide() end
  function o:IsShown() return true end
  function o:GetFrameLevel() return self.level end
  function o:SetFrameLevel(l) self.level=l end
  return o
end
LFGParentFrame=mkframe("LFGParentFrame",384)
closeBtn=mkframe(nil,24); closeBtn.otype="Button"; closeBtn:SetPoint("TOPRIGHT",LFGParentFrame,"TOPRIGHT",-26,-8)
LFGParentFrame.children={closeBtn}
LFGBrowseFrame=mkframe("LFGBrowseFrame",384)
LFGBrowseFrame.SendMessageButton=mkframe(nil,111)
CreateFrame=function(kind,name,parent) local b=mkframe(name,0); b.otype=kind; if name then _G[name]=b end; lastFrame=b; return b end
C_LFGList={GetSearchResultInfo=function() return {leaderName="탱커"} end}
""")
load(L,'Modules/Social/LFGWhisper.lua')
L.execute('lastFrame.OnEvent(lastFrame,"PLAYER_LOGIN")')   # 이벤트 프레임이 마지막으로 만든 프레임 → 접속 이벤트로 버튼 만들기
pt=L.eval('_G.NiniToolsLFGWhisperButton and _G.NiniToolsLFGWhisperButton.points[1]')
check('포에버 귓 버튼: 닫기(×) 버튼 왼쪽에 붙음 (창 바깥 아님)', pt is not None and pt[1]=='RIGHT' and L.eval('NiniToolsLFGWhisperButton.points[1][2]==closeBtn') and pt[3]=='LEFT')
check('포에버 귓 버튼: 진단용 위치 기록', L.eval('NT.LFGWhisper.anchorInfo')=='닫기(×) 버튼 왼쪽')

L=runtime(); load(L,'Modules/Kick/MacroOwner.lua'); load(L,'Modules/Kick/ForeverMacros.lua'); load(L,'Modules/Social/LFGWhisper.lua'); load(L,'ForeverCheck.lua')
L.execute('NT.VERSION="2.12.0"; GUID="Player-5-A"; NT.ForeverMacros:LoadCharacterMarker(); NT.ForeverMacros:SetMarker(7); NT.printed={}; NT.Diagnostics:Run("")')
out=L.eval('table.concat(NT.printed,"\\n")')
check('포에버 자가진단: 버전 · 징표(가위표, 캐릭터별 저장됨) · 경고 0', 'v2.12.0' in out and '가위표 (캐릭터별 저장됨)' in out and '진단 경고 0' in out)

# ---------- 2.12.0 포에버 던전 보스 실제 도는 순서 ----------
L=runtime(); load(L,'Modules/Combat/DungeonBossData.lua'); load(L,'Modules/Combat/DungeonRouteOrder.lua')
order=[L.eval('NT.DungeonBossData[209].bosses[%d][2]'%i) for i in range(1,9)]
check('줄파락 순서: 안투술 → 데카 → 줌라 → 네크룸 → 세즈지즈 → 벨라타 → 가즈릴라 → 우코르즈',
      order==["Antu'sul","Theka the Martyr","Witch Doctor Zum'rah","Nekrum Gutchewer","Shadowpriest Sezz'ziz","Hydromancer Velratha","Ghaz'rilla","Chief Ukorz Sandscalp"])
check('다른 던전은 그대로 (죽음의 폐광 첫 줄 Rhahk\'zor)', L.eval('NT.DungeonBossData[36].bosses[1][2]')=="Rhahk'zor" and L.eval('#NT.DungeonBossData[209].bosses')==8)

# ---------- 2.13.0 포에버 던전 대시보드 ----------
def dash_runtime():
    D=lupa.LuaRuntime()
    D.execute(r"""
local function auto(name)
  local o={_name=name, _shown=false, _w=100, _scale=1, _cx=500, _cy=400}
  return setmetatable(o,{__index=function(t,k)
    if k=="IsShown" then return function(s) return s._shown end end
    if k=="Show" then return function(s) s._shown=true end end
    if k=="Hide" then return function(s) s._shown=false end end
    if k=="SetShown" then return function(s,v) s._shown=v and true or false end end
    if k=="CreateFontString" or k=="CreateTexture" then return function(s) return auto(k) end end
    if k=="GetCenter" then return function(s) return s._cx,s._cy end end
    if k=="GetScale" then return function(s) return s._scale end end
    if k=="SetScale" then return function(s,v) s._scale=v end end
    if k=="SetWidth" then return function(s,v) if type(v)~="number" then error("SetWidth "..tostring(v)) end s._w=v end end
    if k=="SetText" then return function(s,v) s._text=v end end
    if k=="SetScript" then return function(s,e,fn) s[e]=fn end end
    return function() end
  end})
end
CreateFrame=function(kind,name) local f=auto(name); if name then _G[name]=f end; return f end
UIParent=auto("UIParent"); UIParent._cx, UIParent._cy = 960, 540
STANDARD_TEXT_FONT="x"
NiniToolsDB={modules={}}
NT={printed={}, FOREVER=true}
function NT:GetDB() return NiniToolsDB end
function NT:Print(m) table.insert(self.printed,m) end
_G.NiniTools=NT
C_Timer={After=function() end, NewTimer=function() return {Cancel=function() end} end}
NOW=100000
GetTime=function() return NOW end; time=function() return NOW end; GetServerTime=time
GetMoney=function() return 0 end; UnitXP=function() return 0 end; UnitXPMax=function() return 1 end; UnitLevel=function() return 48 end
IsInInstance=function() return true,"party" end
date=os.date
""")
    for p in ['EventDispatcher.lua']:
        D.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd(p))
    D.execute('NT.EventDispatcher=NiniTools.EventDispatcher')
    for p in ['Modules/Combat/DungeonBossData.lua','Modules/Combat/DungeonRouteOrder.lua','Modules/Combat/DungeonBossNamesKO.lua',
              'Modules/Combat/DungeonRun.lua','Modules/Combat/DungeonRunPanel.lua','Modules/Combat/DungeonRunHistory.lua']:
        D.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd(p))
    return D
def states(D): return [D.eval('NiniToolsDungeonRunPanel.rows[%d] and NiniToolsDungeonRunPanel.rows[%d]:IsShown() and NiniToolsDungeonRunPanel.rows[%d].state._text'%(i,i,i)) for i in range(1,9)]
D=dash_runtime()
D.execute('local DR=NT.DungeonRun; DR:Begin("줄파락",209,"일반",nil); DR:OnBoss(595,"안투술",1,{8127}); DR:RefreshPanel()')
st=states(D)
check('2.13 대시보드 줄파락: 안투술 잡으면 데카에 「다음」', st[0]=='' and st[1]=='다음' and st.count('다음')==1)
D.execute('local DR=NT.DungeonRun; DR:Finish("manual"); DR:Begin("죽음의 폐광",36,"일반",nil); DR:OnBoss(nil,"Rhahk\'zor",1,{644}); DR:RefreshPanel()')
st=states(D)
check('2.13 대시보드 다른 던전(죽음의 폐광)도 「다음」 표시', st[1]=='다음' and st.count('다음')==1)
# 최고 기록: 보스 일부만 잡은 짧은 판은 빼고 전부 잡은 판끼리
D.execute('''local DR=NT.DungeonRun; DR:Finish("manual"); NiniToolsDB.modules.dungeonRun.runs={}
NOW=200000; DR:Begin("줄파락",209,"일반",nil); NOW=200100; DR:OnBoss(595,"안투술",1,{8127}); NOW=200300; DR:Finish("manual")
NOW=300000; DR:Begin("줄파락",209,"일반",nil)
local ids={8127,7272,7271,7796,7275,7795,7273,7267}
for i,id in ipairs(ids) do NOW=300000+i*200; DR:OnBoss(nil,"B"..i,1,{id}) end
NOW=302000; DR:Finish("manual"); DR:ToggleHistory(); DR:PaintHistory()''')
best=D.eval('NiniToolsDungeonHistoryPanel.best._text')
check('2.13 최근 기록 「최고」: 중간에 나온 5분 판은 빼고 전부 잡은 33:20 판', best is not None and '전부 잡은 판 1' in best and '최고 33:20' in best)
# 드래그 위치: 창 배율 1.15 에서 놓았을 때 저장값이 화면 위치와 맞는지
D.execute('''local DR=NT.DungeonRun; DR:SetUnlocked(true); local p=DR:PanelFrame(); p._scale=1.15; p._cx=600; p._cy=500
p.OnDragStop(p)''')
x=D.eval('NiniToolsDB.modules.dungeonRun.x'); y=D.eval('NiniToolsDB.modules.dungeonRun.y')
check('2.13 창 배율 115%에서 옮겨도 저장 위치가 맞음', x==round(600-960/1.15) and y==round(500-540/1.15))
D=dash_runtime()
D.execute('''_G.mouseLog={}
local cf=CreateFrame
CreateFrame=function(kind,name,...) local f=cf(kind,name,...); local orig=f.EnableMouse
  rawset(f,"EnableMouse",function(s,v) s._mouse=v end); return f end
local DR=NT.DungeonRun; DR:Begin("줄파락",209,"일반",nil); DR:RefreshPanel()''')
check('2.13 대시보드 바탕은 클릭 안 받음 (버튼만)', D.eval('NiniToolsDungeonRunPanel._mouse')==False)
D.execute('NT.DungeonRun:SetUnlocked(true)')
on=D.eval('NiniToolsDungeonRunPanel._mouse')
D.execute('NT.DungeonRun:SetUnlocked(false)')
check('2.13 위치 이동 중에만 바탕이 마우스를 받음', on==True and D.eval('NiniToolsDungeonRunPanel._mouse')==False)

# ---------- 2.13.1: 본섭 차단 매크로(NiniKickFocus · NiniKickAuto) 소유권 보호 ----------
src=rd('Modules/Kick/Core.lua')
def kick_runtime():
    L=runtime(); load(L,'Modules/Kick/MacroOwner.lua')
    st=src.index('local function safeText(v)'); en=src.index('\n',src.index('return',src.index('local function safeText(v)')))
    safe=src[st:src.index('\nend\n',st)+5]
    a=src.index('local function focusMarkerMacroBody(marker)')
    b=src.index('local function spellTexture(id)')
    L.execute('_G.NiniTools=NT; RDE={}; printed={}\n'
              'DEFAULT_CHAT_FRAME={AddMessage=function(_,m) table.insert(printed,m) end}\n'
              'DeleteMacro=function(i) charMacros[GUID][i]=nil end\n'
              'GetFileIDFromPath=function(p) return 9000+tonumber(p:match("(%d)$")) end\n'
              'local function safeNum(v) local ok,n=pcall(tonumber,v); return ok and n or nil end\n'
              'local function P(msg) DEFAULT_CHAT_FRAME:AddMessage(tostring(msg)) end\n'
              'local MS={}; local FOCUS_MACRO_NAME="NiniKickFocus"; local LEGACY_FOCUS_MACRO_NAME="RogueDefFocus"; local MARKER_NAMES={"별","동그라미","다이아","세모","달","네모","가위표","해골"}\n'
              'db={interruptMarker=7, focusMacroName="NiniKickFocus", autoInterruptMacroName="NiniKickAuto"}\n'
              'local ensureFocusMarkerMacro\n'
              + safe + '\n' + src[a:b] +
              '\nFocus=function(s,f) return ensureFocusMarkerMacro(s,f) end\nKMS=MS\n'
              'Migrate=migrateSharedFocusMacroToCharacter\n')
    return L
FOCUS7="#showtooltip\n/focus [@mouseover,harm,nodead][harm,nodead]\n/tm [@mouseover,harm,nodead][harm,nodead] ~7"
FOCUS4=FOCUS7[:-1]+"4"

L=kick_runtime(); L.execute('GUID="Player-9-K1"')
L.execute('r1=Focus(true)')
check('2.13.1 주시: 처음 만들고 기록', L.eval('r1')==True and L.eval('body("NiniKickFocus")')==FOCUS7 and L.eval('NT.MacroOwner.Get(db,"NiniKickFocus")')==FOCUS7)
L.execute('db.interruptMarker=4; r2=Focus(true)')
check('2.13.1 주시: 니니툴 본문이면 징표 바뀔 때 자동 갱신', L.eval('r2')==True and L.eval('body("NiniKickFocus")')==FOCUS4)
L.execute('setbody("NiniKickFocus","#showtooltip\\n/focus [@mouseover]\\n/tm 4\\n/say 내 것"); db.interruptMarker=1; r3,w3=Focus(true)')
check('2.13.1 주시: 직접 고친 매크로는 자동으로 안 덮음', L.eval('r3')==False and L.eval('w3')=='userEdited' and '내 것' in L.eval('body("NiniKickFocus")'))
check('2.13.1 주시: 멈춤 안내는 한 번만', L.eval('(function() Focus(true); local n=0 for _,m in ipairs(printed) do if m:find("자동 갱신을 멈췄") then n=n+1 end end return n end)()')==1)
L.execute('r4=Focus(false,true)')
check('2.13.1 주시: 직접 누른 갱신(force)은 덮고 다시 기록', L.eval('r4')==True and L.eval('body("NiniKickFocus")')==FOCUS7[:-1]+"1" and L.eval('NT.MacroOwner.Get(db,"NiniKickFocus")')==FOCUS7[:-1]+"1")
L.execute('setbody("NiniKickFocus","#showtooltip\\n/focus [@mouseover]\\n/say 내 것"); Migrate()')
check('2.13.1 주시: 「주시 매크로 캐릭터용」 버튼도 force', L.eval('body("NiniKickFocus")')==FOCUS7[:-1]+"1")

# 기록 없는 기존 매크로 (2.13.0 이전에 만든 것): 니니툴 본문과 똑같으면 인정, 아니면 보호
for m,bodytxt,expect,label in [
    (3, FOCUS7, True,  '기록 없음 + 니니툴 본문(징표 7) → 니니툴 것으로 인정, 징표 3으로 갱신'),
    (3, "#showtooltip\n/focus [@mouseover,harm,nodead][harm,nodead]", True, '기록 없음 + 무징표 전담 본문 → 인정'),
    (3, FOCUS7+"\n/run print(1)", False, '기록 없음 + 한 줄 더 붙인 본문 → 보호'),
]:
    L=kick_runtime(); L.execute('GUID="Player-9-OLD"')
    L.eval('CreateMacro')("NiniKickFocus",1,bodytxt)
    L.execute('db.interruptMarker=%d; rr,ww=Focus(true)'%m)
    want=FOCUS7[:-1]+str(m)
    ok=(L.eval('body("NiniKickFocus")')==want) if expect else (L.eval('body("NiniKickFocus")')==bodytxt and L.eval('ww')=='notOwned')
    check('2.13.1 주시: '+label, ok)

L=kick_runtime(); L.execute('GUID="Player-9-RD"; CreateMacro("NiniKickFocus",1,"x"); readFail=true; rr,ww=Focus(true); readFail=false')
check('2.13.1 주시: 본문 못 읽으면 안 덮고 대기(전투 끝나고 다시)', L.eval('ww')=='unreadable' and L.eval('body("NiniKickFocus")')=='x' and L.eval('KMS.focusMacroUpdatePending')==True)

# 캐릭터별 기록: 다른 캐릭터에서 쓴 기록으로 이 캐릭터 매크로를 판단하지 않음
L=kick_runtime(); L.execute('GUID="Player-9-A"; Focus(true); GUID="Player-9-B"; CreateMacro("NiniKickFocus",1,"#showtooltip\\n/say B 캐릭 것"); rr,ww=Focus(true)')
check('2.13.1 주시: 캐릭터별 기록 (A 기록으로 B 매크로 안 덮음)', L.eval('ww')=='notOwned' and L.eval('body("NiniKickFocus")')=='#showtooltip\n/say B 캐릭 것')

# NiniKickAuto
L=kick_runtime(); L.execute('GUID="Player-9-AU"; a1=RDE.UpdateAutoInterruptMacro(true)')
AUTO=L.eval('(RDE.GetAutoInterruptMacroBody())')
check('2.13.1 오토: 처음 만들고 기록', L.eval('a1')==True and L.eval('body("NiniKickAuto")')==AUTO and L.eval('NT.MacroOwner.Get(db,"NiniKickAuto")')==AUTO)
L.execute('setbody("NiniKickAuto","#showtooltip 발차기\\n/cast 발차기"); a2,w2=RDE.UpdateAutoInterruptMacro(true)')
check('2.13.1 오토: 직접 고친 매크로는 자동으로 안 덮음 + 상태 표시', L.eval('a2')==False and L.eval('w2')=='userEdited' and L.eval('body("NiniKickAuto")')=="#showtooltip 발차기\n/cast 발차기" and '자동 갱신 멈춤' in L.eval('RDE.GetAutoInterruptMacroStatus()'))
L.execute('a3=RDE.UpdateAutoInterruptMacro(false,true)')
check('2.13.1 오토: 「오토 갱신」(force)은 덮음 · 상태 준비됨', L.eval('a3')==True and L.eval('body("NiniKickAuto")')==AUTO and L.eval('RDE.GetAutoInterruptMacroStatus()')=='NiniKickAuto 준비됨')
# 기록 없는 기존 오토: 다른 직업 차단 기술 틀이면 인정 (전사 → 도적 바꾼 경우 등)
L=kick_runtime(); L.execute('GUID="Player-9-AO"')
old=AUTO.replace('발차기','자루 공격')
L.eval('CreateMacro')("NiniKickAuto",1,old)
L.execute('a4=RDE.UpdateAutoInterruptMacro(true)')
check('2.13.1 오토: 기록 없음 + 니니툴 틀 → 인정해서 갱신', L.eval('a4')==True and L.eval('body("NiniKickAuto")')==AUTO)
L=kick_runtime(); L.execute('GUID="Player-9-AX"; CreateMacro("NiniKickAuto",1,"#showtooltip\\n/cast 내 차단"); a5,w5=RDE.UpdateAutoInterruptMacro(true)')
check('2.13.1 오토: 기록 없음 + 다른 본문 → 보호', L.eval('w5')=='notOwned' and L.eval('body("NiniKickAuto")')=="#showtooltip\n/cast 내 차단")
ui=rd('UI.lua')
check('2.13.1 「오토 갱신」 버튼 = force', 'UpdateAutoInterruptMacro(false,true)' in ui)
check('2.13.1 /nk focusmacro · /nk automacro = force', 'ok=ensureFocusMarkerMacro(false,true)' in src and 'RDE.UpdateAutoInterruptMacro(false,true)' in src)

# ---------- 2.13.1: 게임이 본문 끝에 줄바꿈 · \r 을 붙여 돌려줘도 「직접 고침」 으로 안 봄 ----------
TRAIL_MOCK = """
local ce,ee=CreateMacro,EditMacro
CreateMacro=function(n,ic,b,...) return ce(n,ic,(b or "")..TRAIL,...) end
EditMacro=function(i,n,ic,b) return ee(i,n,ic,(b or "")..TRAIL) end
"""
for trail,label in [('\\n','끝 줄바꿈'),('\\r\\n','\\r\\n')]:
    L=kick_runtime(); L.execute('TRAIL="%s"'%trail); L.execute(TRAIL_MOCK)
    L.execute('GUID="Player-9-TR"; t1=Focus(true); db.interruptMarker=4; t2,tw2=Focus(true); a1=RDE.UpdateAutoInterruptMacro(true); a2,aw2=RDE.UpdateAutoInterruptMacro(true)')
    check('2.13.1 게임이 %s 붙여도 주시 매크로 자동 갱신 계속'%label, L.eval('t2')==True and L.eval('body("NiniKickFocus")').startswith(FOCUS4))
    check('2.13.1 게임이 %s 붙여도 오토 매크로 「직접 고침」 아님'%label, L.eval('a2')==True and L.eval('aw2')!='userEdited')
# 기록 없는 기존 매크로가 끝 줄바꿈과 함께 돌아와도 니니툴 것으로 인정
L=kick_runtime(); L.execute('GUID="Player-9-TN"')
L.eval('CreateMacro')("NiniKickFocus",1,FOCUS7+"\n")
L.execute('db.interruptMarker=2; rr,ww=Focus(true)')
check('2.13.1 기록 없음 + 니니툴 본문 + 끝 줄바꿈 → 인정해서 갱신', L.eval('rr')==True and L.eval('body("NiniKickFocus")')==FOCUS7[:-1]+"2")
L=kick_runtime(); L.execute('GUID="Player-9-TX"')
L.eval('CreateMacro')("NiniKickFocus",1,FOCUS7+"\n/say 내 줄")
L.execute('rr,ww=Focus(true)')
check('2.13.1 끝 공백만 봐 줌 · 줄을 더 붙인 건 여전히 보호', L.eval('ww')=='notOwned')
L=runtime(); load(L,'Modules/Kick/MacroOwner.lua')
check('2.13.1 MO.Same: \\r\\n · 끝 공백 무시 · 내용 다르면 다름',
      L.eval('NT.MacroOwner.Same("a\\r\\nb \\n","a\\nb")')==True and L.eval('NT.MacroOwner.Same("a\\nb","a\\nc")')==False and L.eval('NT.MacroOwner.Same(nil,nil)')==False)

# ---------- 2.13.1: 던전 검색 ↔ 이번 시즌 쐐기 던전 ----------
DS_MOCK = """
bit={bor=function(a,b,c) return (a or 0)+(b or 0)+(c or 0) end}
Enum={LFGListFilter={CurrentSeason=1,CurrentExpansion=2,NotCurrentSeason=4,PvE=8}}
C_LFGList={GetAvailableActivityGroups=function(cat,filter) if filter==9 then return GROUPS else return {} end end}
C_ChallengeMode={GetMapTable=function() return MAPS end, GetMapUIInfo=function(id) return NAMES[id] end}
NAMES={[999]="새 던전"}
"""
def ds_runtime(maps, groups):
    L=runtime(); L.execute(DS_MOCK); L.execute("_G.NiniTools=NT")
    L.execute('MAPS={%s}; GROUPS={%s}'%(','.join(map(str,maps)),','.join(map(str,groups))))
    load(L,'DungeonSearch.lua')
    return L
SEASON=[588,249,586,584,250,585,587,399]; GROUPS=[420,141,392,382,139,398,396,306]
L=ds_runtime(SEASON,GROUPS)
check('2.13.1 던전 검색: 시즌과 버튼 8곳이 같으면 경고 없음', L.eval('#NT.DungeonSearch:SeasonCheck()')==0)
L=ds_runtime([588,249,586,584,250,585,587,999],GROUPS)
w=list(L.eval('NT.DungeonSearch:SeasonCheck()').values())
check('2.13.1 던전 검색: 시즌에서 빠진 버튼 · 새 던전 알려 줌', len(w)==2 and '루비' in w[0] and '새 던전' in w[1] and '전체 던전' in w[1])
L=ds_runtime(SEASON,[420,141,392,382,139,398,396])
w=list(L.eval('NT.DungeonSearch:SeasonCheck()').values())
check('2.13.1 던전 검색: 파티 찾기 그룹 번호가 안 맞는 버튼', len(w)==1 and '루비' in w[0] and '그룹 번호' in w[0])
L=ds_runtime([],GROUPS)
check('2.13.1 던전 검색: 시즌 정보 못 받았으면 경고 안 함', L.eval('#NT.DungeonSearch:SeasonCheck()')==0)
check('2.13.1 /nini check 에 던전 검색 경고 연결', 'NT.DungeonSearch.SeasonCheck' in rd('Diagnostics.lua'))

# ---------- 2.13.1: NaviChat 은 메시지가 늘거나 줄 때만 줄 배치 ----------
NAVI_MOCK = """
calls={SetFont=0,SetAlpha=0}
local function mk()
  return setmetatable({},{__index=function(t,k)
    if k=="CreateFontString" then return function() return mk() end end
    if k=="SetScript" then return function(self,n,fn) rawset(self,"_"..n,fn or false) end end
    if calls[k] then return function() calls[k]=calls[k]+1 end end
    if k=="GetFont" then return function() return "font" end end
    return function() return nil end
  end})
end
FRAMES={}
CreateFrame=function() local f=mk(); table.insert(FRAMES,f); return f end
UIParent=mk(); GameFontNormal=mk()
NOW=100; GetTime=function() return NOW end
wipe=function(t) for k in pairs(t) do t[k]=nil end return t end
C_Timer={After=function() end}
hooksecurefunc=function() end
NiniToolsDB={modules={media={naviChatEnabled=true}}}
SlashCmdList={}
_G.NiniTools=NT
"""
NAVI_RUN = """
driver=FRAMES[1]
function tick(dt) NOW=NOW+dt; if driver._OnUpdate then driver._OnUpdate(driver,dt) end end
NT:TestNaviChat()
tick(0.04)
afterPush=calls.SetFont
for i=1,40 do tick(0.04) end      -- 1.6초: 아직 아무것도 안 사라짐 (보스 줄 2초)
idleFont=calls.SetFont-afterPush
"""
L=runtime(); L.execute(NAVI_MOCK); load(L,'Modules/Media/NaviChat.lua'); L.execute(NAVI_RUN)
check('2.13.1 NaviChat: 메시지 들어오면 줄 배치 (4줄 글꼴)', L.eval('afterPush')==4)
check('2.13.1 NaviChat: 그 뒤 0.03초마다 다시 만들지 않음 (글꼴 0번)', L.eval('idleFont')==0)
L.execute('a0=calls.SetAlpha; s0=calls.SetFont; for i=1,5 do tick(0.04) end; a1=calls.SetAlpha-a0; s1=calls.SetFont-s0')   # 1.64→1.84초: 보스 줄 사라지는 중
check('2.13.1 NaviChat: 사라질 때는 투명도만 바꿈', L.eval('a1')>0 and L.eval('s1')==0)
L.execute('f0=calls.SetFont; for i=1,6 do tick(0.04) end; f1=calls.SetFont-f0')   # 2초 지남: 보스 줄 사라짐
check('2.13.1 NaviChat: 메시지가 줄면 남은 3줄만 다시 배치', L.eval('f1')==3)
L.execute('for i=1,200 do tick(0.04) end')
check('2.13.1 NaviChat: 다 사라지면 갱신 멈춤', L.eval('driver._OnUpdate')==False)

# ---------- 2.14.0: 던전 대시보드 페이스 (최고 판 · 보스별 차이 · 보스 칸 막대) ----------
ZF=[8127,7272,7271,7796,7275,7795,7273,7267]
def zf_run(D, times, end, start=100000):
    D.execute('NOW=%d; NT.DungeonRun:Begin("줄파락",209,"일반",nil)'%start)
    for i,t in enumerate(times):
        D.execute('NOW=%d; NT.DungeonRun:OnBoss(%d,"보스%d",1,{%d})'%(start+t, 9000+i, i, ZF[i]))
    if end: D.execute('NOW=%d; NT.DungeonRun:Finish("new")'%(start+end))
D=dash_runtime()
D.execute('NT.DungeonRun:Begin("줄파락",209,"일반",nil); NT.DungeonRun:RefreshPanel()')
check('2.14 처음 도는 던전: 비교 판 없음 안내', '전부 잡은 판이 생기면' in (D.eval('NiniToolsDungeonRunPanel.paceInfo._text') or ''))
D.execute('NT.DungeonRun:Finish("new")')
zf_run(D,[200,400,600,800,1000,1200,1400,1600],1700,  200000)   # 전부 잡음 28:20
zf_run(D,[180,360,560,740,920,1100,1260,1380],1400,   300000)   # 전부 잡음 23:20 ← 최고
zf_run(D,[100,200,300],310,                           400000)   # 세 마리만 (더 빠르지만 비교에서 뺌)
zf_run(D,[170,380,550],None,                          500000)   # 지금 판: 3마리
D.execute('NOW=500800; NT.DungeonRun:RefreshPanel()')
best=D.eval('select(2, NT.DungeonRun:BestRun(NT.DungeonRun:Current()))')
check('2.14 최고 판 = 보스 전부 잡은 판 중 가장 빠른 판 (23:20 · 3마리 판 제외)', best==1400)
P='NiniToolsDungeonRunPanel'
info=D.eval(P+'.paceInfo._text')
check('2.14 기준 줄: 최고 23:20 · 현재 페이스 -0:10', info=='최고 23:20 · 현재 페이스 -0:10')
# 2.15.0: 위 처치 줄을 없애고 아래 보스 목록 한 곳에 (잡은 시각 · 차이 / 다음 보스 비교)
rws=[(D.eval(P+'.rows[%d].time._text'%i),D.eval(P+'.rows[%d].name._text'%i),D.eval(P+'.rows[%d].state._text'%i)) for i in range(1,5)]
check('2.15 보스 목록 한 곳: 잡은 줄 = 시각 · 보스별 차이 (-0:10 · +0:20 · -0:10)', [r[0] for r in rws[:3]]==['2:50','6:20','9:10'] and [r[2] for r in rws[:3]]==['-0:10','+0:20','-0:10'])
check('2.15 보스 목록 한 곳: 다음 보스 = 「다음」 + 최고 판보다 늦은 시간 (13:20 - 12:20 = +1:00)', rws[3][2]=='다음' and rws[3][0]=='+1:00')
D.execute('NOW=500700; NT.DungeonRun:RefreshPanel()')
check('2.15 보스 목록 한 곳: 아직이면 다음 보스 줄에 최고 판 그 보스 시각', D.eval(P+'.rows[4].time._text')=='최고 12:20')
check('2.15 위쪽 처치 줄은 없음 (중복)', D.eval('rawget('+P+',"lines")')==None and 'ui.lines' not in rd('Modules/Combat/DungeonRunPanel.lua'))
check('2.14 보스 칸 막대 8칸', all(D.eval(P+'.seg.segs[%d]._shown'%i) for i in range(1,9)))
D.execute('NT.DungeonRun:SetMode("mini")')
mini=D.eval(P+'.mini.pace._text') or ''
check('2.14 미니: 현재 페이스 + 다음 보스', mini.startswith('현재 페이스 -0:10') and '다음 ' in mini)
check('2.14 미니도 보스 칸 막대', all(D.eval(P+'.mini.seg.segs[%d]._shown'%i) for i in range(1,9)))
D.execute('NT.DungeonRun:SetMode("full")')
src_panel=rd('Modules/Combat/DungeonRunPanel.lua')
check('2.14 2×2 칸은 그대로 (진행 시간 · 획득 경험치 · 획득 골드 · 시간당 경험치)', all(x in src_panel for x in ['"진행 시간"','"획득 경험치"','"획득 골드"','"시간당 경험치"']))

# ---------- 2.15.0: 입찰 획득 (C_LootHistory) ----------
D=dash_runtime()
D.execute("""
DROPS={}
C_LootHistory={GetSortedInfoForDrop=function(e,k) return DROPS[e..":"..k] end}
local function me(state,win) return {playerName="나",isSelf=true,state=state,isWinner=win or false} end
local function other(win) return {playerName="딴사람",isSelf=false,state=0,isWinner=win or false} end
-- 1: 입찰(주 특성) 이김 · 2: 입찰(보조 특성) 짐 · 3: 차비 이김 · 4: 포기 · 5: 아직 굴리는 중
DROPS["601:1"]={itemHyperlink="[검]",playerRollState=0,winner={isSelf=true},rollInfos={me(0,true),other()}}
DROPS["601:2"]={itemHyperlink="[방패]",playerRollState=1,winner={isSelf=false},rollInfos={me(1),other(true)}}
DROPS["602:1"]={itemHyperlink="[반지]",playerRollState=3,winner={isSelf=true},rollInfos={me(3,true),other()}}
DROPS["602:2"]={itemHyperlink="[목걸이]",playerRollState=5,winner={isSelf=false},rollInfos={me(5),other(true)}}
DROPS["602:3"]={itemHyperlink="[망토]",playerRollState=0,rollInfos={me(0),other()}}
local DR=NT.DungeonRun
DR:Begin("줄파락",209,"일반",nil)
for _,k in ipairs({"601:1","601:2","602:1","602:2","602:3","601:1"}) do local e,l=k:match("(%d+):(%d+)"); DR:OnLootDrop(tonumber(e),tonumber(l)) end
DR:RefreshPanel()
""")
s=D.eval('(function() local a,b,c=NT.DungeonRun:RollStats(NT.DungeonRun:Current()); return a..","..b..","..table.concat(c,"|") end)()')
check('2.15 입찰: 입찰 이김 1 / 입찰 2 · 굴려서 얻은 것 검 · 반지 (포기 · 굴리는 중 · 같은 아이템 두 번은 안 셈)', s=='1,2,[검]|[반지]')
check('2.15 입찰: 패널 아래 줄에 「입찰 획득 1/2」', '입찰 획득 1/2' in (D.eval('NiniToolsDungeonRunPanel.footer._text') or ''))
P='NiniToolsDungeonRunPanel'
check('2.15 입찰: 패널에 「획득한 아이템 2」 + 검(입찰) · 반지(차비)', '획득한 아이템   2' in (D.eval(P+'.itemHeader._text') or '')
      and D.eval(P+'.itemRows[1].name._text')=='[검]' and D.eval(P+'.itemRows[1].kind._text')=='입찰'
      and D.eval(P+'.itemRows[2].name._text')=='[반지]' and D.eval(P+'.itemRows[2].kind._text')=='차비')
check('2.15 입찰: 설정 · 홈 한 줄 요약에 「입찰 1/2」', '입찰 1/2' in D.eval('NT.DungeonRun:Line(NT.DungeonRun:Current())'))
D.execute('DROPS["602:3"].winner={isSelf=true}; DROPS["602:3"].rollInfos[1].isWinner=true; NT.DungeonRun:OnLootDrop(602,3)')
check('2.15 입찰: 굴리던 아이템은 결과가 나온 뒤에 셈 (망토 이김 → 2/3)', D.eval('(function() local a,b=NT.DungeonRun:RollStats(NT.DungeonRun:Current()); return a.."/"..b end)()')=='2/3')
D.execute('NT.printed={}; NOW=NOW+1800; NT.DungeonRun:Finish("manual")')
msg=D.eval('NT.printed[#NT.printed]') or ''
check('2.15 입찰: 던전 끝나면 채팅에 요약 + 얻은 아이템 링크', msg.startswith('던전 기록: 줄파락') and '입찰 획득 2/3' in msg and '[검]' in msg and '[반지]' in msg and '[망토]' in msg and '[방패]' not in msg)
D.execute('NT.printed={}; NT.DungeonRun:Begin("줄파락",209,"일반",nil); NOW=NOW+1800; NT.DungeonRun:Finish("manual")')
check('2.15 입찰: 굴린 게 없으면 채팅 요약 없음', D.eval('#NT.printed')==0)
D.execute('NT.DungeonRun:ToggleHistory(); NT.DungeonRun:PaintHistory()')
check('2.15 입찰: 최근 기록 창 줄에 「입찰 2/3」', any('입찰 2/3' in (D.eval('NiniToolsDungeonHistoryPanel.rows[%d]._text'%i) or '') for i in range(1,4)))

# 2.15.0 게임 확인: 이벤트로는 결과를 못 받아 0/0 → 전리품 기록 전체 훑기 (게임 「전리품 기록」 창과 같은 방법)
D=dash_runtime()
D.execute("""
LHT=5000
local function me(state,win) return {playerName="나",isSelf=true,state=state,isWinner=win or false} end
local function other(win) return {playerName="딴사람",isSelf=false,state=0,isWinner=win or false} end
ENCS={ {encounterID=700,startTime=3000}, {encounterID=701,startTime=4300}, {encounterID=702,startTime=4800} }
DROPSBY={
  [700]={ {lootListKey=1,itemHyperlink="[지난 판 칼]",playerRollState=0,winner={isSelf=true},rollInfos={me(0,true)}} },
  [701]={ {lootListKey=1,itemHyperlink="[올빼미의 피매듭 복면]",playerRollState=0,winner={isSelf=true},rollInfos={me(0,true),other()}} },
  [702]={ {lootListKey=1,itemHyperlink="[카테리나의 단도]",playerRollState=4,winner={isSelf=true},rollInfos={me(0,true),other()}},
          {lootListKey=2,itemHyperlink="[남의 장화]",playerRollState=5,winner={isSelf=false},rollInfos={me(5),other(true)}} },
}
C_LootHistory={GetLootHistoryTime=function() return LHT end,
  GetAllEncounterInfos=function() return ENCS end,
  GetSortedDropsForEncounter=function(e) return DROPSBY[e] end,
  GetSortedInfoForDrop=function() return nil end}
NOW=200000; NT.DungeonRun:Begin("알카즈 감옥",nil,"일반",nil)
NOW=200000+1000   -- 판 시작 = 전리품 시계 4000 (5000 - 1000)
""")
D.execute('NT.DungeonRun:ScanLoot()')
s=D.eval('(function() local a,b,c=NT.DungeonRun:RollStats(NT.DungeonRun:Current()); return a.."/"..b.." "..table.concat(c,"|") end)()')
check('2.15 입찰 훑기: 이 판 시작 뒤 전투만 · 이벤트 없이도 2/2 (지난 판 칼 · 포기한 장화 제외)', s=='2/2 [올빼미의 피매듭 복면]|[카테리나의 단도]')
D.execute('NT.DungeonRun:ScanLoot(); NT.DungeonRun:ScanLoot()')
check('2.15 입찰 훑기: 여러 번 훑어도 한 번씩만', D.eval('#NT.DungeonRun:Current().rolls')==2)
check('2.15 입찰 훑기: playerRollState 가 「안 굴림」이어도 내 굴림 목록의 입찰로 셈', D.eval('NT.DungeonRun:Current().rolls[2].kind')=='need')
# 게임 확인: 전리품 시계가 밀리초 (41914941) · GetTime 은 초
D.execute("""local cur=NT.DungeonRun:Current(); cur.rolls=nil; cur.rollKeys=nil
GT=41914.9; GetTime=function() return GT end; LHT=41914941
ENCS={ {encounterID=700,startTime=LHT-2*3600*1000}, {encounterID=701,startTime=LHT-900*1000}, {encounterID=702,startTime=LHT-120*1000} }
NT.DungeonRun:ScanLoot()""")
check('2.15 입찰 훑기: 전리품 시계가 밀리초여도 이 판 전투만 (2시간 전 지난 판 제외 · 2/2)', D.eval('(function() local a,b=NT.DungeonRun:RollStats(NT.DungeonRun:Current()); return a.."/"..b end)()')=='2/2')
D.execute('NT.printed={}; NT.DungeonRun:Current().rolls=nil; NT.DungeonRun:Current().rollKeys=nil; NT.DungeonRun:Finish("manual")')
check('2.15 입찰 훑기: 판이 끝날 때도 한 번 더 훑어서 요약', '입찰 획득 2/2' in (D.eval('NT.printed[#NT.printed]') or ''))

# ---------- 2.14.0: 날개 있는 던전 (붉은십자군 수도원) — 11/28 실제 로그 순서 그대로 ----------
# 10:00:41 입장 도서관 · 록시 +7:00 · 도안 +19:38 · 10:22:46 나감 · 10:22:55 무기고 입장 · 헤로드 +17:00
# 10:42:09 대성당 (나가지 않고 로딩) · 페어뱅크스 +20:34 · 화이트메인 +27:51
D=dash_runtime()
D.execute('''
INST="party"
GetInstanceInfo=function() return "붉은십자군 수도원",INST,1,"일반",5,0,false,189,5,0 end
local DR=NT.DungeonRun
T0=600000
function at(s) NOW=T0+s end
at(0); DR:CheckZone(true)
DR:BindWing(DR:Current(),3974)
at(420); DR:OnBoss(446,"사냥개조련사 록시",1,{3974})
at(1178); DR:OnBoss(447,"신비술사 도안",1,{6487})
DR:Current().gold=1000; DR:Current().xp=5000
at(1325); INST="none"; DR:CheckZone(false)
at(1334); INST="party"; DR:CheckZone(true)
at(1400); DR:Current().gold=1300; DR:Current().xp=7000
DR:BindWing(DR:Current(),3975)
at(1334+1020); DR:OnBoss(448,"헤로드",1,{3975})
at(2488); DR:CheckZone(true)
DR:BindWing(DR:Current(),4542)
at(2488+1234); DR:OnBoss(449,"종교재판관 페어뱅크스",1,{4542})
at(2488+1671); DR:OnBoss(450,"종교재판관 화이트메인",1,{3977})
''')
runs=D.eval('NiniToolsDB.modules.dungeonRun and NiniToolsDB.modules.dungeonRun.runs or NT.DungeonRun:GetDB().runs')
D.execute('R=NT.DungeonRun:GetDB().runs; C=NT.DungeonRun:Current()')
lib=('R[1].wing','#R[1].bosses','NT.DungeonRun:Elapsed(R[1])','R[1].gold','R[1].xp')
check('2.14 날개: 도서관 판 = 록시 · 도안만, 22:14 에서 끝 (무기고 입장 시각)',
      D.eval('R[1].wing')=='library' and D.eval('#R[1].bosses')==2 and D.eval('NT.DungeonRun:Elapsed(R[1])')==1334)
check('2.14 날개: 도서관 판 골드 · 경험치는 입장 전까지만', D.eval('R[1].gold')==1000 and D.eval('R[1].xp')==5000)
check('2.14 날개: 무기고 판 = 헤로드 +17:00 · 무기고 안에서 번 골드 · 경험치',
      D.eval('R[2].wing')=='armory' and D.eval('#R[2].bosses')==1 and D.eval('R[2].bosses[1].t')==1020
      and D.eval('R[2].gold')==300 and D.eval('R[2].xp')==2000 and D.eval('NT.DungeonRun:Elapsed(R[2])')==1154)
check('2.14 날개: 대성당 판 = 페어뱅크스 +20:34 · 화이트메인 +27:51 (지금 판)',
      D.eval('C.wing')=='cathedral' and D.eval('C.bosses[1].t')==1234 and D.eval('C.bosses[2].t')==1671)
# 대성당을 한 번 더: 지난 대성당 판(27:51 끝)이 최고 판이 되고 비교됨
D.execute('''
local DR=NT.DungeonRun
at(2488+1800); DR:Finish("new")
T0=700000; at(0); DR:CheckZone(true); DR:BindWing(DR:Current(),4542)
at(1160); DR:OnBoss(449,"종교재판관 페어뱅크스",1,{4542})
at(1200)
B, BT = DR:BestRun(DR:Current())
''')
check('2.14 날개: 다음 대성당 판은 대성당 기록끼리 비교 (최고 30:00)', D.eval('BT')==1800 and D.eval('B.wing')=='cathedral')
D.execute('NT.DungeonRun:RefreshPanel()')
check('2.14 날개: 페어뱅크스 -1:14 (19:20 vs 20:34)', D.eval('NiniToolsDungeonRunPanel.paceInfo._text')=='최고 30:00 · 현재 페이스 -1:14')
D.execute('''
local DR=NT.DungeonRun
DR:Finish("new"); T0=800000; at(0); DR:CheckZone(true)
B2 = DR:BestRun(DR:Current())
''')
check('2.14 날개: 날개 모르는 판은 비교 안 함', D.eval('B2')==None)

# ---------- 2.14.0: Navi 채팅 원본 배치 (SoD판 「Chat Messages 3」 · 가운데 0,-170 · 위로 · 가운데 정렬 · 13) ----------
NAVI_PTS = NAVI_MOCK.replace('if k=="GetFont"', 'if k=="SetPoint" then return function(self,...) rawset(self,"_pt",{...}) end end\n    if k=="SetJustifyH" then return function(self,v) rawset(self,"_just",v) end end\n    if k=="GetFont"')
def navi_rt(media):
    L=runtime(); L.execute(NAVI_PTS); L.execute('NiniToolsDB.modules.media=' + media); load(L,'Modules/Media/NaviChat.lua'); return L
L=navi_rt('{naviChatEnabled=true, naviChatX=-488, naviChatY=202, naviChatFontSize=14, naviChatNormX=0.2458, naviChatNormY=0.687}')
L.execute('NT:GetNaviChatFontSize(); M=NiniToolsDB.modules.media')
check('2.14 Navi: 옮긴 적 없는 예전 기본값(-488·202·14) → 원본 0·-170·13 (한 번)',
      L.eval('M.naviChatX')==0 and L.eval('M.naviChatY')==-170 and L.eval('M.naviChatFontSize')==13 and L.eval('M.naviChatNormX')==None and L.eval('M.naviChatLayout')==2)
L=navi_rt('{naviChatEnabled=true, naviChatX=-471.3, naviChatY=188.25, naviChatFontSize=16, naviChatNormX=0.25, naviChatNormY=0.67}')
L.execute('NT:GetNaviChatFontSize(); M=NiniToolsDB.modules.media')
check('2.14 Navi: 직접 옮긴 위치 · 고른 글자 크기는 그대로',
      L.eval('M.naviChatX')==-471.3 and L.eval('M.naviChatY')==188.25 and L.eval('M.naviChatFontSize')==16 and L.eval('M.naviChatNormX')==0.25)
L.execute('NT:ResetNaviChatPosition()')
check('2.14 Navi: 「처음 위치로」 = 원본 0·-170', L.eval('M.naviChatX')==0 and L.eval('M.naviChatY')==-170)
L=navi_rt('{naviChatEnabled=true}')
L.execute('''
driver=FRAMES[1]; NOW=100
NT:TestNaviChat(); NOW=NOW+0.04; driver._OnUpdate(driver,0.04)
rows={}
for _,f in ipairs(FRAMES) do local t=rawget(f,"text"); if t and rawget(f,"_pt") then rows[#rows+1]=f end end
''')
n=L.eval('#rows')
pts=[(L.eval('rows[%d]._pt[1]'%i),L.eval('rows[%d]._pt[3]'%i),L.eval('rows[%d]._pt[5]'%i),L.eval('rows[%d].text._just'%i)) for i in range(1,n+1)]
ys=sorted(p[2] for p in pts)
check('2.14 Navi: 줄은 아래쪽 가운데 기준 · 위로 쌓임 · 가운데 정렬', n==4 and all(p[0]=='BOTTOM' and p[1]=='CENTER' and p[3]=='CENTER' for p in pts) and ys[0]==0 and ys==sorted(set(ys)))
check('2.14 Navi: 새 설치 기본 글자 13', L.eval('NT:GetNaviChatFontSize()')==13 and 'naviChatFontSize=13' in rd('Bootstrap.lua').replace(' ',''))

# ---------- 2.14.0: 기록 창 「최고」 도 날개 미확인이면 안 셈 (BestRun 과 같은 규칙) ----------
D=dash_runtime()
D.execute('''
INST="party"
GetInstanceInfo=function() return "붉은십자군 수도원",INST,1,"일반",5,0,false,189,5,0 end
local DR=NT.DungeonRun
NOW=900000; DR:CheckZone(true)
local ids={{444,3983},{445,4543},{446,3974},{447,6487},{448,3975},{449,4542},{450,3977}}
for i,e in ipairs(ids) do NOW=900000+i*60; DR:OnBoss(e[1],"s"..i,1,{e[2]}) end
DR:Current().wing=nil
NOW=900600; DR:Finish("new")
NOW=910000; DR:CheckZone(true)
DR:ToggleHistory(); DR:PaintHistory()
''')
txt=D.eval('NiniToolsDungeonHistoryPanel.best._text') or ''
check('2.14 기록 창: 날개 모르는 판이면 날개 섞인 완주 기록을 「최고」 로 안 셈', '날개 확인 중' in txt and '10:00' not in txt)
D.execute('NT.DungeonRun:BindWing(NT.DungeonRun:Current(),4542); NT.DungeonRun:PaintHistory()')
txt2=D.eval('NiniToolsDungeonHistoryPanel.best._text') or ''
check('2.14 기록 창: 대성당으로 정해지면 대성당 기록만 (아직 없음)', '아직 없음' in txt2)

# ---------- 2.15.0: 설정창 세로 세부 메뉴 ----------
import re as _re
ui=rd('UI.lua')
def builder(name):
    a=ui.index('function UI:'+name+'(')
    b=ui.index('\nfunction UI:',a+10)
    return ui[a:b]
ok_map=True; missing=[]
for name in ['BuildKick','BuildMedia','BuildQOL']:
    src_b=builder(name)
    ids=_re.findall(r'AccordionSection\(p,"([A-Za-z_]+)"',src_b)
    m=_re.search(r'AccordionGroups\(p,.*?,"[A-Z]+",\{(.*?)\}\)',src_b,_re.S)
    mapped=set(_re.findall(r'([A-Za-z_]+)\s*=\s*"',m.group(1))) if m else set()
    for i in ids:
        if i not in mapped: ok_map=False; missing.append(name+':'+i)
check('2.15 세부 메뉴: 화면 · 차단 · 사운드 페이지의 모든 칸이 세부 메뉴에 들어 있음 (빠지면 안 보임) '+(' '.join(missing)), ok_map)
check('2.15 창 960×670 고정 · 크기 조절 없음 (배율만)', 'UI.DEFAULT_WIDTH = 960' in ui and 'UI.DEFAULT_HEIGHT = 670' in ui
      and 'f:SetSize(self.DEFAULT_WIDTH,self.DEFAULT_HEIGHT)' in ui and 'f:SetResizable(false)' in ui
      and 'StartSizing' not in ui and 'SetResizeBounds' not in ui and 'db.windowWidth' not in ui and '창 크기 ·' not in ui)
check('2.15 세부 메뉴 136 · 최소 본문 폭 = 최소 창 폭 - 148 - 32', 'UI.SIDEBAR_WIDTH = 136' in ui and 'UI.MIN_GROUP_BODY_WIDTH = 780' in ui and 'UI.SIDEBAR_OFFSET = 148' in ui)
check('2.15 페이지 제목 · 설명 줄 숨김 · 페이지는 -8 부터', 'self.pageTitle:Hide(); self.pageHint:Hide(); headerLine:Hide()' in ui and 'host:SetPoint("TOPLEFT",0,-8)' in ui)
check('2.15 상태 칸 색 통일 (강조색 · 문제만 빨강)', 'local color=(tone=="bad") and C.bad or C.accent' in ui)
_q=builder('BuildQOL')
_labels=_re.findall(r'p\.drun(?:New|Move|Reset|Clear|View|History|Scale|Opacity)=self:Button\(drun\.body,"([^"]+)",(\d+),26',_q)
def _tw(t): return sum(15 if ord(c)>0x3000 else (4 if c==' ' else 8) for c in t)  # 게임 스샷: 한글 한 자 ≈ 15px
_row=sum(_tw(t)+8 for t,w in _labels)+7*3   # 고정 창에서는 좁은 여백(8) · 간격 3 으로 배치됨
_avail=960-148-32-32-44   # 고정 창 - 세부 메뉴 - 스크롤 - 칸 여백 - 버튼 여백
check('2.15 던전 기록 버튼 8개 (원래 이름) · 960 고정 창에서 한 줄 (%d/%dpx)'%(_row,_avail), len(_labels)==8 and _row<=_avail
      and '"패널 위치 이동"' in _q and '"투명도 변경"' in _q and 'local pad,gap=14,4' in _q and 'if total>avail then pad,gap=8,3 end' in _q
      and 'if x>0 and x+w>avail then x=0; extra=extra+31 end' in _q)
check('2.15 던전 기록 칸 높이 = 최근 기록 글 길이에 맞춤', 'drun:SetBodyHeight(146+extra+(p.drunText:GetStringHeight() or 0)+18)' in _q
      and 'if self.drunLayoutSoon then self.drunLayoutSoon() end' in _q and 'C_Timer.After(0,function() p.drunLayout() end)' in _q and 'function f:SetBodyHeight(h)' in ui)
check('2.15 기록 지우기 확인 문구가 바뀔 때마다 버튼 다시 배치', _q.count('p.drunClear.label:SetText(')==3 and _q.count('p.drunLayoutSoon() end end)')==1
      and 'p.drunClear.label:SetText("한 번 더 누르기"); p.drunLayoutSoon()' in _q and 'p.drunClear.label:SetText("기록 지우기"); p.drunLayoutSoon()\n      DRM:ClearHistory()' in _q)
_home=rd('HomeUI.lua')
check('2.15 홈 최근 던전 · 새 소식: 줄마다 따로 그림 (첫 줄만 보이고 칸이 비던 문제)', 'local function fillRows(section, rows, lines)' in _home
      and 'local rh=fillRows(recent, self.recentRows, lines)' in _home and 'local nh=fillRows(news, self.newsRows, newsLines)' in _home and 'recentText' not in _home)
_allui=ui+_home+rd('CommandsUI.lua')
_hs=sorted(set(int(h) for h in _re.findall(r'[:.]Button\(\s*[^,\n]+,[^,\n]+,\s*[0-9]+,\s*([0-9]+)\s*[,)]',_allui)))
check('2.15 버튼 높이: 칩 24 · 칸 안 26 · 큰 동작 32 (목록 줄 안 17 · 머리줄 20 만 예외) %s'%_hs, set(_hs)<={17,20,24,26,32})
check('2.15 칸 안 여백: 접는 칸 본문 18 · 일반 칸 14 (22 없음)', not _re.search(r'"(TOPLEFT|BOTTOMLEFT)",22,',ui) and 'SetPoint("TOPLEFT",18+x,-88-extra)' in ui)
check('2.15 애드온 상태 READY = 테마 강조색', 'word=="READY" and hex(C.accent)' in ui and '로드됨|r' not in ui)
check('2.15 GTFO 칸 아래 빈 줄 없음 (176 · 정보 상자 높이 고정)', '"바닥 위험 경고 종류 · BigWigs 발밑음 브리지",176,true)' in ui and 'gtfoInfo:SetHeight(108)' in ui)
check('2.15 포에버 주시 징표: 8개 나열 (ChoiceRow)', 'p.fmacMarker=self:ChoiceRow(fmac.body,"주시 징표",-50,fmItems,' in _q)
_t=builder('BuildTools')
check('2.15 포에버 유지관리: 자가진단 같은 줄', 'if NT.FOREVER then chk:SetPoint("LEFT",back,"RIGHT",10,0)' in _t and 'NT.FOREVER and 104 or 146' in _t)
import glob as _glob
radii=set(_re.findall(r':Backdrop\([^\n]*?,(\d+)\)',ui+rd('HomeUI.lua')+rd('CommandsUI.lua')+rd('Modules/Calendar/CalendarUI.lua')))|{'6'}
check('2.15 라운드: 쓰는 반지름마다 모서리 텍스처 있음 '+','.join(sorted(radii)), all(os.path.isfile(os.path.join(ROOT,'Media/UI/CornerBorder%s.tga'%r)) for r in radii) and os.path.isfile(os.path.join(ROOT,'Media/UI/CornerFill.tga')))
def _tga_ok(path):
    b=open(path,'rb').read(); import struct as _st
    w,h=_st.unpack('<HH',b[12:16]); return b[2]==2 and b[16]==32 and w==h and (w & (w-1))==0
check('2.15 라운드 · 아이콘 텍스처: 무압축 32비트 TGA · 2의 거듭제곱 크기', all(_tga_ok(f) for f in _glob.glob(os.path.join(ROOT,'Media/UI/*.tga'))) and len(_glob.glob(os.path.join(ROOT,'Media/UI/*.tga')))==5)

check('2.15 세부 메뉴는 스크롤 밖(host)에 고정 · 페이지 전환은 host 로', 'CreateFrame("Frame",nil,page.host,"BackdropTemplate")' in ui and '(p.host or p.viewport):SetShown(pid==id)' in ui)
check('2.15 검색 → 세부 메뉴 이동은 ShowGroup (저장 포함)', 'p:ShowGroup(entry.frame.group)' in ui and 'function page:SaveGroup() saved()[dbKey]=self.currentGroup end' in ui)
home=rd('HomeUI.lua')
for cid,page in [('defensive','BuildKick'),('drun','BuildQOL'),('ctimer','BuildQOL'),('fmacro','BuildQOL')]:
    check('2.15 홈 카드 %s → 실제 칸 있음'%cid, ('AccordionSection(p,"%s"'%cid) in builder(page) and cid+'="'+cid+'"' in home)

# 2.16.1 사용자: 「창이랑 안에 네모칸들 모서리 라운드」 → 던전 기록 패널 · 기록 창도 니니툴 창처럼 둥글게
_ui=rd('UI.lua'); _rs=_ui[_ui.index('local ROUND_MEDIA='):]; _rs=_rs[:_rs.index('\nfunction UI:GoldColor')]
_rs=_rs.replace('if not frame.niniRound then','if not rawget(frame,"niniRound") then')  # 가짜 프레임은 없는 키도 함수를 돌려줌
D=dash_runtime()
D.execute('local UI={}; NT.UI=UI; unpack=unpack or table.unpack\n'+_rs)
_ok=D.eval("""(function()
  local DR=NT.DungeonRun; DR:Begin("줄파락",209,"일반",nil); DR:OnBoss(595,"안투술",1,{8127}); DR:RefreshPanel()
  DR:SetMode("mini"); DR:RefreshPanel(); DR:SetMode("full"); DR:RefreshPanel()
  DR:Finish("manual"); DR:ToggleHistory(); DR:PaintHistory()
  local p=NiniToolsDungeonRunPanel
  return rawget(p,'niniRound') and p.niniRound.radius==6 and type(p.header)=="table" and p.header.parts and #p.header.parts==4
    and p.cards[3].bg.parts and #p.cards[3].bg.parts==7 and p.hourSq[1].fill.parts and rawget(NiniToolsDungeonHistoryPanel,'niniRound') and true or false
end)()""")
check('2.16.1 던전 패널: 창 · 기록 창 둥근 모서리(6) · 머리 띠 위만 둥글게 · 카드 · 네모 칸도 둥근 바탕', _ok is True)
# ---------- 2.16.2 성능 정리 (AllTheThings 방식 참고 · 코드 복사 없음) ----------
# NT.Callback: 같은 함수는 기다리는 동안 한 번만 · 인자 전달 · 오류는 그 함수만
_core=rd('Core.lua'); _cb=_core[_core.index('-- 2.16.2: 같은 함수가'):]; _cb=_cb[:_cb.index('\nend\n',_cb.index('function NT.IsCallbackPending'))+5]
L=lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute("""NT={}; queue={}; errs={}
C_Timer={After=function(sec,fn) table.insert(queue,{sec=sec,fn=fn}) end}
geterrorhandler=function() return function(e) table.insert(errs,tostring(e)) end end
function flush() local q=queue; queue={}; for _,t in ipairs(q) do t.fn() end; return #q end
""")
L.execute(_cb)
L.execute("""hits=0; last=nil
function work(a,b) hits=hits+1; last=tostring(a)..tostring(b) end
r1=NT.Callback(work,1,2); r2=NT.Callback(work,3,4); r3=NT.DelayedCallback(work,5,9,9)
n1=flush(); after1=hits; last1=last
r4=NT.DelayedCallback(work,2,"x","y"); delay=queue[1].sec; flush()
function bad() error("boom") end
NT.Callback(bad); NT.Callback(work,"ok",""); flush()""")
check('2.16.2 NT.Callback: 같은 프레임에 세 번 불러도 한 번 (첫 인자)', L.eval('r1==true and r2==false and r3==false and n1==1 and after1==1 and last1=="12"'))
check('2.16.2 NT.Callback: 인자 그대로 · DelayedCallback 초 전달', L.eval('delay')==2 and L.eval('last')=='ok')
check('2.16.2 NT.Callback: 오류난 함수만 오류 창으로 · 다른 예약은 실행', L.eval('#errs')==1 and L.eval('hits')==3 and not L.eval('NT.IsCallbackPending(bad)'))

# 퀘템: 몹 잡을 때마다 오는 QUEST_LOG_UPDATE 는 무시 · 퀘스트 받기/완료 표시가 바뀔 때만 다시 판정
L=qi_case(1,'Alliance',5,"""CLASS[182]=12; active[6]=true
LOG={{title="x",header=false,complete=nil,id=6}}
GetNumQuestLogEntries=function() return #LOG, #LOG end
GetQuestLogTitle=function(i) local q=LOG[i]; return q.title,1,0,q.header,false,q.complete,0,q.id end
""")
L.execute("""local QI=NT.QuestItems
QI.QuestLogChanged()
calls=0; local orig=QI.EvaluateItem; QI.EvaluateItem=function(...) calls=calls+1; return orig(...) end
r1=QI.EvaluateCached(182); r2=QI.EvaluateCached(182); c_after_two=calls""")
check('2.16.2 퀘템: 같은 아이템 두 번 판정 → 한 번만 계산 (기억)', L.eval('c_after_two')==1 and L.eval('r1~=nil and r1==r2'))
check('2.16.2 퀘템: 진행도만 바뀐 QUEST_LOG_UPDATE → 바뀐 것 없음', L.eval('NT.QuestItems.QuestLogChanged()')==False)
L.execute('LOG[1].complete=1')
check('2.16.2 퀘템: 완료 표시가 생기면 바뀐 것으로 봄', L.eval('NT.QuestItems.QuestLogChanged()')==True and L.eval('NT.QuestItems.QuestLogChanged()')==False)
L.execute('NT.QuestItems.Invalidate(); r3=NT.QuestItems.EvaluateCached(182)')
check('2.16.2 퀘템: Invalidate 뒤에는 다시 계산', L.eval('calls')==2)
_qsrc=rd('Modules/QuestItems/QuestItems.lua')
check('2.16.2 퀘템: 꺼 두면 이벤트 무시 · 가방 칸/Baganator/세기 모두 기억된 판정 사용',
      'if not QI:IsEnabled() then return end' in _qsrc and _qsrc.count('QI.EvaluateCached(')>=4
      and 'pcall(QI.EvaluateItem, itemID, bag, slot, info)\n      local glyph' not in _qsrc
      and 'if QI.QuestLogChanged() then QI.Invalidate(); QI.ScheduleRefresh(.3) end' in _qsrc)

# 던전 기록: 대상 · 마우스오버 · 이름표 이벤트는 던전 안에서만 · 매초 그리기는 5초 동안 보스 줄 표 다시 씀
D=dash_runtime()
D.execute("""local DR=NT.DungeonRun
DR:SyncHotEvents(); off0=DR:HotEventsOn(); DR:Begin("줄파락",209,"일반",nil); DR:RefreshPanel(); on1=DR:HotEventsOn()
rowsCalls=0; local orig=DR.DashboardRows; DR.DashboardRows=function(...) rowsCalls=rowsCalls+1; return orig(...) end
DR:PaintPanel(false); DR:PaintPanel(false); DR:PaintPanel(false); tick3=rowsCalls
DR:PaintPanel(true); full1=rowsCalls
NOW=NOW+6; DR:PaintPanel(false); ttl=rowsCalls
DR:Finish("manual"); DR:RefreshPanel(); off2=DR:HotEventsOn()""")
check('2.16.2 던전 기록: 던전 밖엔 대상/이름표 이벤트 안 받음 · 안에선 받음 · 끝나면 다시 끔', D.eval('off0')==False and D.eval('on1')==True and D.eval('off2')==False)
check('2.16.2 던전 기록: 매초 그리기 3번 → 보스 줄 표 0~1번 · 전체 그리기는 새로 · 5초 지나면 새로',
      D.eval('tick3')<=1 and D.eval('full1')==D.eval('tick3')+1 and D.eval('ttl')==D.eval('full1')+1)
_drsrc=rd('Modules/Combat/DungeonRun.lua')
check('2.16.2 던전 기록: 전리품 다시 훑기는 보스를 잡았을 때만', '(success == 1 or success == true)' in _drsrc)

# ---------- 2.17.0 골드 장부: 퀘스트 보상 · 상점 품목 · 경매장 판매 우편 (GoldNote 방식 참고 · 코드 복사 없음) ----------
def gold_runtime():
    G=lupa.LuaRuntime(unpack_returned_tuples=True)
    G.execute(r"""
issecretvalue=function() return false end
NOW=1000; CLOCK=100
GetTime=function() return CLOCK end; GetServerTime=function() return NOW end; time=function(t) if t then return os.time(t) end return NOW end
date=os.date
wipe=function(t) for k in pairs(t) do t[k]=nil end return t end
C_Timer={After=function(_,fn) fn() end}
MONEY=100000
GetMoney=function() return MONEY end
UnitName=function() return "니니" end; GetRealmName=function() return "서버" end; UnitClass=function() return "도적","ROGUE" end
UnitFullName=function() return nil end; GetUnitName=function() return nil end
CreateFrame=function() return {RegisterEvent=function() end, UnregisterEvent=function() end, SetScript=function(s,k,fn) s[k]=fn end, Show=function() end, Hide=function() end} end
NT={VERSION="test"}; NiniToolsDB={modules={}}; SlashCmdList={}
function NT:GetDB() return NiniToolsDB end
function NT:BindModuleDB() end
HOOKS={}
hooksecurefunc=function(a,b,c) local name=c and b or a; local fn=c or b; HOOKS[name]=fn end
function call(name,...) if HOOKS[name] then HOOKS[name](...) end end
-- 우편
INBOX={}
GetInboxNumItems=function() return #INBOX end
GetInboxHeaderInfo=function(i) local m=INBOX[i]; return nil,nil,m.sender,m.subject,m.money end
GetInboxInvoiceInfo=function(i) local m=INBOX[i]; if not m.inv then return nil end; return unpack(m.inv) end
TakeInboxMoney=function() end
SEND={money=0,price=30}
SendMail=function() end; GetSendMailMoney=function() return SEND.money end; GetSendMailPrice=function() return SEND.price end
Enum={BankType={Account=2}}; C_Bank={DepositMoney=function() end, WithdrawMoney=function() end}
-- 상점
BUYBACK={}
GetNumBuybackItems=function() return #BUYBACK end
GetBuybackItemInfo=function(i) local b=BUYBACK[i]; return b.name,1,b.price,b.n end
GetBuybackItemLink=function(i) return "item:"..BUYBACK[i].id end
MERCHANT={[3]={"빵",1,100,5}}
GetMerchantItemInfo=function(i) local m=MERCHANT[i]; return m[1],m[2],m[3],m[4] end
GetMerchantItemLink=function(i) return "item:44" end
BuyMerchantItem=function() end
-- 퀘스트
REWARD=0; TITLE=""
GetRewardMoney=function() return REWARD end; GetTitleText=function() return TITLE end
GetQuestReward=function() end
C_QuestLog={GetTitleForQuestID=function(id) return id==77 and "늑대 사냥" or nil end}
""")
    G.execute('NiniTools=NT')
    G.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd('EventDispatcher.lua'))
    G.execute('''NT.EventDispatcher=NiniTools.EventDispatcher
local cp=NT.EventDispatcher.CreateProxy
NT.EventDispatcher.CreateProxy=function(self,owner) local p=cp(self,owner); if owner=="Gold" then GOLD=p end; return p end''')
    G.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd('Modules/Gold/Gold.lua'))
    G.execute('''function ev(e,...) GOLD:GetScript("OnEvent")(GOLD,e,...) end
function money(delta) MONEY=MONEY+delta; ev("PLAYER_MONEY") end
function entries() local d=NiniGoldDB.days[date("%Y-%m-%d",NOW)]; return d and d.entries or {} end
function last() local e=entries(); return e[#e] end
ev("ADDON_LOADED","NiniTools"); ev("PLAYER_LOGIN")''')
    return G
G=gold_runtime()
# 퀘스트: 보상 창 → 완료 → 골드 (보상 창 순서)
G.execute('REWARD=1500; TITLE="빵 배달"; ev("QUEST_COMPLETE"); call("GetQuestReward"); money(1500); ev("QUEST_TURNED_IN",77,0,1500)')
check('2.17.0 골드: 퀘스트 보상 → 「퀘스트」 · 제목 · 퀘스트 번호', G.eval('last().kind')=='quest' and G.eval('last().detail')=='늑대 사냥' and G.eval('last().questID')==77 and G.eval('#entries()')==1)
# 골드가 먼저 → 기타 수입 → QUEST_TURNED_IN 이 퀘스트로 바꿈
G.execute('CLOCK=200; NOW=NOW+100; money(700); k1=last().kind; ev("QUEST_TURNED_IN",78,0,700)')
check('2.17.0 골드: 골드가 먼저 와서 기타 수입 → 퀘스트로 바꿈', G.eval('k1')=='other_in' and G.eval('last().kind')=='quest' and G.eval('last().detail')=='퀘스트' and G.eval('last().questID')==78)
# QUEST_TURNED_IN 이 먼저 → 대기 → 골드 들어오면 퀘스트
G.execute('CLOCK=300; NOW=NOW+100; ev("QUEST_TURNED_IN",77,0,900); money(900)')
check('2.17.0 골드: 퀘스트 완료 알림이 먼저 와도 퀘스트', G.eval('last().kind')=='quest' and G.eval('last().amount')==900)
# 10초 지난 대기는 버림
G.execute('CLOCK=400; NOW=NOW+100; ev("QUEST_TURNED_IN",77,0,333); CLOCK=420; NOW=NOW+20; money(333)')
check('2.17.0 골드: 10초 지난 퀘스트 대기는 안 씀 (기타 수입)', G.eval('last().kind')=='other_in')
check('2.17.0 골드: 이름표 「퀘스트」 · 필터', 'quest="퀘스트"' in rd('Core.lua') and '{id="QUEST",text="퀘스트"}' in rd('UI.lua') and 'if filter=="QUEST" then return kind=="quest" end' in rd('UI.lua'))

# 상점: 판 물건 2개 · 산 물건 1개 (방문 한 줄씩 · 품목 붙음)
G=gold_runtime()
G.execute('''BUYBACK={}; ev("MERCHANT_SHOW")
BUYBACK[1]={name="리넨 천",price=40,n=20,id=2589}; money(40); ev("MERCHANT_UPDATE")
ev("MERCHANT_UPDATE"); BUYBACK[2]={name="늑대 고기",price=12,n=4,id=750}; ev("MERCHANT_UPDATE"); money(12)
s1=last()
call("BuyMerchantItem",3,10); money(-200); boughtBeforeClose=(last().items and #last().items or 0)
ev("MERCHANT_CLOSED")''')
check('2.17.0 골드: 상점 판매 한 줄에 판 품목 2개 (골드가 먼저든 나중이든)', G.eval('s1.kind')=='vendor_in' and G.eval('#s1.items')==2 and G.eval('s1.items[1].name')=='리넨 천' and G.eval('s1.items[1].n')==20 and G.eval('s1.items[2].money')==12 and G.eval('s1.amount')==52)
check('2.17.0 골드: 상점 판매 내용 「상점 · 리넨 천 ×20 외 1종」', G.eval('s1.detail')=='상점 · 리넨 천 ×20 외 1종')
check('2.17.0 골드: 상점 구매 품목 · 수량 · 금액 (5개 묶음 100 → 10개 200)', G.eval('boughtBeforeClose')==1 and G.eval('last().kind')=='vendor_out' and G.eval('last().items[1].name')=='빵' and G.eval('last().items[1].n')==10 and G.eval('last().items[1].money')==200 and G.eval('last().detail')=='상점 · 빵 ×10')
check('2.17.0 골드: 같은 재매입 칸을 다시 읽어도 두 번 안 붙음', G.eval('#entries()')==2 and G.eval('s1.items[1].n')==20)
G.execute('''ev("MERCHANT_SHOW"); BUYBACK[3]={name="리넨 천",price=40,n=20,id=2589}; ev("MERCHANT_UPDATE"); money(40); s2=last()''')
check('2.17.0 골드: 다음 방문은 새 줄 · 같은 묶음을 또 팔아도 잡힘', G.eval('#entries()')==3 and G.eval('s2.items[1].name')=='리넨 천' and G.eval('#s2.items')==1)

# 경매장 판매 우편: 품목 · 판매가 · 수수료 · 보증금
G=gold_runtime()
G.execute('''INBOX={{sender="경매장",subject="경매 판매 완료: 은광석",money=1910000,inv={"seller","은광석 (5)","구매자",2000000,2000000,10000,100000}},
               {sender="친구",subject="용돈",money=50000}}
ev("MAIL_SHOW"); call("TakeInboxMoney",1); call("TakeInboxMoney",1); money(1910000); a=last()
call("TakeInboxMoney",2); money(50000); b=last(); n=#entries()''')
check('2.17.0 골드: 경매장 판매 우편 → 품목 · 수량 · 판매가 · 수수료 · 보증금', G.eval('a.kind')=='auction' and G.eval('a.sale')==True and G.eval('a.item')=='은광석' and G.eval('a.count')==5 and G.eval('a.gross')==2000000 and G.eval('a.fee')==100000 and G.eval('a.deposit')==10000)
check('2.17.0 골드: 경매장 판매 내용 「경매장 판매 · 은광석 ×5」 · 일반 우편은 그대로', G.eval('a.detail')=='경매장 판매 · 은광석 ×5' and G.eval('b.kind')=='mail' and G.eval('b.who')=='친구' and G.eval('n')==2)
_ui=rd('UI.lua')
check('2.17.0 골드 화면: 줄에 마우스 → 상세 툴팁 · 휠은 목록으로 · 품목 이름으로도 검색',
      'row:SetScript("OnEnter",showGoldEntryTip)' in _ui and 'row:EnableMouseWheel(true)' in _ui and 'parts[#parts+1]=tostring(it.name or "")' in _ui and 'row.entry=e' in _ui)

# 2.17.0 (GoldNote 0.4.0 참고): 일괄 우편 나눠 적기 · 우편 보냄 · 부캐 · 전투부대 은행
G=gold_runtime()
G.execute("""NiniGoldDB.characters["부캐-서버"]={gold=1}
INBOX={{sender="경매장",subject="s",money=300,inv={"seller","약초 (2)","x",330,330,0,30}},{sender="부캐",subject="용돈",money=700},{sender="친구",subject="빚",money=55}}
ev("MAIL_SHOW"); call("TakeInboxMoney",1); call("TakeInboxMoney",2); money(1000)
e=entries(); n1=#e; a1,a2=e[1],e[2]""")
check('2.17.0 골드: 두 통을 한꺼번에 받아 합계가 맞으면 한 통씩 (경매장 판매 · 부캐 우편)',
      G.eval('n1')==2 and G.eval('a1.kind')=='auction' and G.eval('a1.amount')==300 and G.eval('a1.batch')==2 and G.eval('a2.kind')=='mail' and G.eval('a2.amount')==700 and G.eval('a2.alt')==True and G.eval('a2.detail')=='부캐 · 용돈')
G.execute("""call("TakeInboxMoney",3); money(40); n2=#entries(); x=last()""")
check('2.17.0 골드: 합계가 안 맞으면 나누지 않음 (금액을 지어내지 않음)', G.eval('n2')==3 and G.eval('x.amount')==40 and G.eval('x.batch')==None)
G.execute("""SEND.money=5000; SEND.price=30; call("SendMail","부캐","선물",""); money(-5030); s1=last()
SEND.money=0; call("SendMail","친구","x",""); money(-30); s2=last()
SEND.money=100; call("SendMail","남","x",""); ev("MAIL_FAILED"); money(-130); s3=last()""")
check('2.17.0 골드: 우편 보냄 = 보낸 골드 + 우편료 · 부캐 송금 표시', G.eval('s1.kind')=='mail_out' and G.eval('s1.who')=='부캐' and G.eval('s1.detail')=='부캐 송금' and G.eval('s1.sent')==5000 and G.eval('s1.postage')==30 and G.eval('s1.alt')==True)
check('2.17.0 골드: 물건만 보내면 「우편료」 · 보내기 실패하면 기다리던 것 지움', G.eval('s2.detail')=='우편료' and G.eval('s2.sent')==None and G.eval('s3.kind')=='other_out')
G.execute("""ev("MAIL_CLOSED"); call("DepositMoney",2,10000); money(-10000); b1=last(); call("WithdrawMoney",2,500); money(500); b2=last(); call("DepositMoney",1,77); money(-77); b3=last()""")
check('2.17.0 골드: 전투부대 은행 입금 · 출금 (개인 은행 번호는 아님)', G.eval('b1.kind')=='bank_out' and G.eval('b2.kind')=='bank_in' and G.eval('b3.kind')=='other_out')
_c=rd('Core.lua'); _u=rd('UI.lua')
check('2.17.0 골드 화면: 우편 보냄은 우편 필터 · 은행은 기타 필터 · 툴팁에 우편료/일괄', 'mail_out="우편 보냄"' in _c and 'kind=="mail" or kind=="mail_out"' in _u and 'kind=="bank_in" or kind=="bank_out"' in _u and '"우편료",UI:MoneyInline(e.postage,false)' in _u)

# 2.17.1: 골드 내역 「상대 · 내용」 칸 · 툴팁 = 아이템 툴팁 모양 (아이콘 + 품질 색 이름)
_ui=rd('UI.lua')
_snip=_ui[_ui.index('  -- 2.17.1: 품목은 아이템 툴팁처럼'):_ui.index('  NT.GoldEntryItemText=goldEntryItemText')+len('  NT.GoldEntryItemText=goldEntryItemText')]
L=lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute("""NT={}
C_Item={GetItemIconByID=function(id) return id==2589 and 132889 or nil end}
GetItemInfo=function(name) if name=="은광석" then return "은광석","|cff1eff00|Hitem:2775::::::::60:::::|h[은광석]|h|r" end end
""")
L.execute('do\n'+_snip+'\nend')
L.execute('''t1=NT.GoldItemText("리넨 천","|cffffffff|Hitem:2589::::::::60:::::|h[리넨 천]|h|r",20)
t2=NT.GoldItemText("고대 검","|cnIQ4:|Hitem:999::::|h[고대 검]|h|r",1)
t3=NT.GoldItemText("이름만",nil,3)
e1={kind="vendor_in",items={{name="리넨 천",link="|cffffffff|Hitem:2589::|h[리넨 천]|h|r",n=4},{name="빵",n=1}},itemsMore=6}
v1=NT.GoldEntryItemText(e1)
e2={kind="auction",sale=true,item="은광석",count=5}
v2=NT.GoldEntryItemText(e2)
e3={kind="mail",detail="용돈",who="친구"}
v3=NT.GoldEntryItemText(e3)''')
check('2.17.1 골드: 품목 = 아이콘 + 품질 색 이름 · [ ] · |H 링크는 벗김', L.eval('t1')=='|T132889:14:14|t |cffffffff리넨 천|r|cffd8dde6 ×20|r')
check('2.17.1 골드: 본섭 새 색 형식(|cnIQ4:)도 그대로 · 아이콘 없으면 이름만', L.eval('t2')=='|cnIQ4:고대 검|r' and L.eval('t3')=='|cffffffff이름만|r|cffd8dde6 ×3|r')
check('2.17.1 골드: 상점 줄 = 첫 품목 + 외 n종 (「상점 ·」 은 뺌)', L.eval('v1')=='|T132889:14:14|t |cffffffff리넨 천|r|cffd8dde6 ×4|r|cff9aa3ad  외 7종|r')
check('2.17.1 골드: 경매장 판매 = 이름으로 찾은 링크 (상대 「경매장」 은 뺌) · 찾은 링크 기억 · 일반 우편은 예전대로',
      L.eval('v2')=='|cff1eff00은광석|r|cffd8dde6 ×5|r' and L.eval('e2.link')=='|cff1eff00|Hitem:2775::::::::60:::::|h[은광석]|h|r' and L.eval('v3') is None)
check('2.17.1 골드: 품목 하나면 게임 아이템 툴팁 + 거래 내용 · 내용 칸 한 줄 (넘치면 …)',
      'pcall(GameTooltip.SetHyperlink,GameTooltip,single)' in _ui and 'row.who:SetWordWrap(false)' in _ui and 'local itemText=goldEntryItemText(e)' in _ui)
G=gold_runtime()
G.execute('''GetItemInfo=function(name) if name=="은광석" then return "은광석","|cff1eff00|Hitem:2775|h[은광석]|h|r" end end
INBOX={{sender="경매장",subject="s",money=300,inv={"seller","은광석 (2)","x",330,330,0,30}}}
ev("MAIL_SHOW"); call("TakeInboxMoney",1); money(300); s1=last()''')
check('2.17.1 골드: 경매장 판매 우편 기록 때 아이템 링크도 저장', G.eval('s1.link')=='|cff1eff00|Hitem:2775|h[은광석]|h|r' and G.eval('s1.item')=='은광석')

# ---------- 2.17.2: EXBoss 쓰레기 시전 「Kick」 소리 — 주시 몹은 NiniKick 순번에 맡김 ----------
_k=rd('Modules/Kick/Core.lua')
_a=_k.index('function RDE.DebugPrint(msg)'); _b=_k.index('function RDE.ApplyBriefingAssignment(result)')
L=lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute("""RDE={}; db={interruptEnabled=true, exbossKickFocusGate=true}
MPLUS=true; FOCUS=true; DEAD=false; ENEMY=true; RULE={}
local function P(m) end
local function activeMythicPlus() return MPLUS end
local function resolveInterruptRuleForFocus() return RULE end
UnitExists=function(u) return FOCUS end
UnitIsDead=function(u) return DEAD end
UnitCanAttack=function() return ENEMY end
""" + _k[_a:_b] + "\nShould=RDE.ShouldMuteExternalKick")
def mute(sid='nil'):
    return L.eval('(function() local m,w=Should(%s); return tostring(m)..":"..tostring(w) end)()' % sid)
check('2.17.2 Kick 판단: 주시 없음 → EXBoss 소리 그대로', (L.execute('FOCUS=false'), mute())[1]=='false:no-focus')
check('2.18.1 Kick 판단: 맡은 주시가 있으면 주시 · 다른 몹 · 시전 중 아님 모두 끔 (내 순번에만)',
      (L.execute('FOCUS=true'), mute())[1]=='true:focus' and mute(222)=='true:focus')
check('2.18.1 Kick 판단: 담당 징표가 아닌 주시 · 죽은 주시 · 아군 주시 → 그대로',
      (L.execute('RULE=nil'), mute())[1]=='false:not-assigned' and (L.execute('RULE={}; DEAD=true'), mute())[1]=='false:focus-dead'
      and (L.execute('DEAD=false; ENEMY=false'), mute())[1]=='false:focus-friendly')
check('2.17.2 Kick 판단: 쐐기 밖 · 차단 알림 끔 · 설정 끔 → 그대로',
      (L.execute('ENEMY=true; MPLUS=false'), mute())[1]=='false:not-mplus' and (L.execute('MPLUS=true; db.interruptEnabled=false'), mute())[1]=='false:off'
      and (L.execute('db.interruptEnabled=true; db.exbossKickFocusGate=false'), mute())[1]=='false:off')

G=lupa.LuaRuntime(unpack_returned_tuples=True)
G.execute("""played={}; MUTE=false; seen={}
NiniKick={ShouldMuteExternalKick=function(sid) table.insert(seen,tostring(sid)); return MUTE,"t" end}
local engine={}
function engine:TryPlayStandaloneSound(cfg,key) table.insert(played,key); return true end
local sched={}
function sched:PlayTrashObservedCastStartVoice(runtime,spellID,cfg) return ExBoss.Voice.Engine:TryPlayStandaloneSound(cfg,"trash-cast:r:"..spellID) end
ExBoss={Voice={Engine=engine}, Timeline={Scheduler=sched}}
FR={}
CreateFrame=function() local f={RegisterEvent=function() end, UnregisterAllEvents=function() end}; f.SetScript=function(s,k,fn) s[k]=fn end; table.insert(FR,f); return f end
""")
G.execute('local f=assert(loadstring(...)); f("NiniTools", {})', rd('Modules/Kick/ExBossKickGate.lua'))
G.execute('''FR[1].OnEvent(FR[1],"PLAYER_LOGIN")
local S=ExBoss.Timeline.Scheduler
KICK={sourceType="lsm",customLSM="|cff0091edKick -Naowh|r",label="打断",enabled=true}
AOE={sourceType="pack",label="AOE",enabled=true}
MUTE=true; r1=S:PlayTrashObservedCastStartVoice({},4242,KICK); r2=S:PlayTrashObservedCastStartVoice({},77,AOE)
MUTE=false; r3=S:PlayTrashObservedCastStartVoice({},4243,KICK)
r4=ExBoss.Voice.Engine:TryPlayStandaloneSound(KICK,"boss:1")
n=#played; s1=seen[1]''')
check('2.17.2 EXBoss 감싸기: 주시 몹이면 Kick 소리 안 냄(낸 것으로 돌려줌 · 재시도 없음) · 주문 번호 넘김', G.eval('r1')==True and G.eval('played[1]')=='trash-cast:r:77' and G.eval('s1')=='4242')
check('2.17.2 EXBoss 감싸기: Kick 아닌 음성(AOE) · 다른 몹 Kick · 보스 음성은 그대로', G.eval('r2')==True and G.eval('r3')==True and G.eval('r4')==True and G.eval('n')==3)
check('2.17.2 EXBoss 감싸기: Kick 소리 알아보기 (LSM · 파일 · 음성팩 「打断」 · TTS)',
      G.eval('NiniKick.ExBossKickGate.IsKickTrigger({sourceType="file",customPath="x\\\\Kick.ogg"})')==True
      and G.eval('NiniKick.ExBossKickGate.IsKickTrigger({sourceType="pack",label="打断"})')==True
      and G.eval('NiniKick.ExBossKickGate.IsKickTrigger({sourceType="tts",ttsText="차단"})')==True
      and G.eval('NiniKick.ExBossKickGate.IsKickTrigger({sourceType="lsm",customLSM="Sonar"})')==False)
_ui=rd('UI.lua'); _toc=rd('NiniTools.toc'); _ctoc=rd('NiniTools_Camelot.toc')
check('2.17.2 설정: 「EXBoss Kick 소리 · 주시가 있으면 내 순번에만」 스위치 (기본 켬) · 본섭 toc 에만',
      '"exbossKickFocusGate",get' in _ui and 'exbossKickFocusGate=true' in _k and 'Modules\\Kick\\ExBossKickGate.lua' in _toc and 'ExBossKickGate' not in _ctoc)

# ---------- 2.18.0: 계정 달력 접속 알림 카드 (WeeklyChecklist 2.30 방식 참고 · 코드 복사 없음) ----------
def cal_runtime():
    C=lupa.LuaRuntime(unpack_returned_tuples=True)
    C.execute("""
issecretvalue=function() return false end
NT={}; ROOT={modules={}}
function NT:GetDB() return ROOT end
PRINTS={}; function NT:Print(m) table.insert(PRINTS,m) end
OPENED=nil; function NT:ToggleUI(p) OPENED=p end
TIMERS={}
C_Timer={After=function(s,fn) table.insert(TIMERS,{s=s,fn=fn}) end, NewTimer=function(s,fn) return {Cancel=function() end} end}
function runTimers() local q=TIMERS; TIMERS={}; for _,t in ipairs(q) do t.fn() end end
NOW={year=2026,month=12,monthDay=29,hour=19,minute=50}
C_DateAndTime={GetCurrentCalendarTime=function() return NOW end}
UnitFullName=function() return "니니","서버" end
COMBAT=false; InCombatLockdown=function() return COMBAT end
RAID_CLASS_COLORS={ROGUE={r=1,g=.96,b=.41},MAGE={r=.25,g=.78,b=.92}}
local function fs() local f={}; f.SetPoint=function() end; f.ClearAllPoints=function() end; f.SetText=function(s,t) s.text=t end
  f.Show=function(s) s.shown=true end; f.Hide=function(s) s.shown=false end; f.SetWidth=function() end; f.SetJustifyH=function() end
  f.SetWordWrap=function() end; f.SetTextColor=function() end; f.GetFont=function() return nil end; return f end
FRAMES={}
CreateFrame=function(kind,name)
  local f={shown=false, scripts={}}
  for _,m in ipairs({"SetSize","SetFrameStrata","SetClampedToScreen","SetMovable","RegisterForDrag","RegisterForClicks","SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetPoint","ClearAllPoints","UnregisterEvent","StartMoving","StopMovingOrSizing"}) do f[m]=function() end end
  f.RegisterEvent=function() end
  f.SetScript=function(s,k,fn) s.scripts[k]=fn end
  f.Show=function(s) s.shown=true end; f.Hide=function(s) s.shown=false end; f.IsShown=function(s) return s.shown end
  f.SetHeight=function(s,h) s.h=h end
  f.CreateFontString=function() return fs() end
  table.insert(FRAMES,f); if name then _G[name]=f end
  return f
end
UIParent={}
""")
    C.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd('Modules/Calendar/AccountCalendar.lua'))
    C.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd('Modules/Calendar/CalendarAlert.lua'))
    C.execute('''M=NT.AccountCalendar; A=M.Alert
local db=M:DB()
local function ev(y,m,d,h,mi,title,status,id,ctype) return {y=y,m=m,d=d,h=h,mi=mi,title=title,status=status,id=id,ctype=ctype or "PLAYER"} end
db.chars["니니-서버"]={name="니니",class="ROGUE",events={
  ev(2026,12,29,20,0,"화요 공대",0,"10"),           -- 오늘 · 응답 전 (내 캐릭만) → 미응답에만
  ev(2026,12,29,21,0,"쐐기 파티",1,"11"),           -- 오늘 · 수락
  ev(2026,12,31,20,0,"송년 레이드",0,"12"),          -- 앞으로 · 응답 전
  ev(2026,12,29,10,0,"아침 일정",0,"13"),            -- 이미 지남
  ev(2026,12,30,20,0,"길드 공지",0,"14","GUILD_ANNOUNCEMENT")}}
db.chars["부캐-서버"]={name="부캐",class="MAGE",events={
  ev(2026,12,29,21,0,"쐐기 파티",3,"11"),           -- 같은 일정 · 확정
  ev(2026,12,29,22,0,"거절한 일정",2,"15")}}          -- 거절 → 오늘 목록에서 빠짐
''')
    return C
C=cal_runtime()
C.execute('pend=A:PendingList(); today=A:TodayList()')
check('2.18.0 달력 알림: 미응답 = 이 캐릭 · 지금 이후 · 길드 공지 뺌', C.eval('#pend')==2 and C.eval('pend[1].e.title')=='화요 공대' and C.eval('pend[2].e.title')=='송년 레이드')
check('2.18.0 달력 알림: 오늘 일정 = 계정 전체 · 같은 일정은 한 줄 · 거절/지난 일정 뺌',
      C.eval('#today')==2 and C.eval('today[1].e.title')=='화요 공대' and C.eval('today[2].e.title')=='쐐기 파티' and C.eval('#today[2].people')==2)
C.execute('A:_TestReset(true,false); r1=A:Check(); card=NiniToolsCalendarCard; shown1=card and card.shown; n1=0; for _,l in ipairs(card.lines) do if l.shown then n1=n1+1 end end')
check('2.18.0 달력 알림: 카드 = 미응답 2 + 오늘 1 (내 캐릭 혼자 응답 전인 오늘 일정은 위와 겹쳐 뺌)',
      C.eval('r1')==True and C.eval('shown1')==True and C.eval('card.lines[1].text')=='|cfff4b23a답하지 않은 초대 2개|r' and C.eval('card.lines[6].text')=='|cff38d6c4오늘 일정 1개|r')
check('2.18.0 달력 알림: 오늘 일정 줄 = 시간 · 제목 / 캐릭(직업색) [응답]',
      C.eval('card.lines[7].text')=='|cffd8dde621:00|r  |cffffffff쐐기 파티|r' and '부캐|r |cff9aa3ad[확정]|r' in C.eval('card.lines[8].text') and '니니|r |cff9aa3ad[수락]|r' in C.eval('card.lines[8].text'))
C.execute('card:Hide(); r2,w2=A:Check()')
check('2.18.0 달력 알림: 이번 접속에 보여 준 건 다시 안 띄움', C.eval('r2')==False and C.eval('w2')=='none' and C.eval('card.shown')==False)
C.execute('table.insert(M:DB().chars["니니-서버"].events,{y=2027,m=1,d=2,h=20,mi=0,title="새해 공대",status=0,id="16",ctype="PLAYER"}); r3=A:Check()')
check('2.18.0 달력 알림: 새 초대만 새로 띄움', C.eval('r3')==True and C.eval('card.lines[1].text')=='|cfff4b23a답하지 않은 초대 1개|r' and C.eval('card.lines[2].text')=='|cffffffff새해 공대|r')
C.execute('card.scripts.OnClick(card,"LeftButton")')
check('2.18.0 달력 알림: 카드 누르면 계정 달력 탭', C.eval('OPENED')=='CAL' and C.eval('card.shown')==False)
C=cal_runtime()
C.execute('A:_TestReset(true,true); s1,w1=A:Check(); A:_TestReset(true,false); COMBAT=true; s2,w2=A:Check(); COMBAT=false')
C.execute('M:DB().settings.loginCard=false; s3,w3=A:Check()')
check('2.18.0 달력 알림: /reload 직후 조용히 · 전투 중엔 미룸 · 끄면 안 띄움', C.eval('w1')=='silent' and C.eval('w2')=='combat' and C.eval('w3')=='off')
_ac=rd('Modules/Calendar/AccountCalendar.lua'); _cu=rd('Modules/Calendar/CalendarUI.lua'); _toc=rd('NiniTools.toc')
check('2.18.0 달력 알림: 달력 읽은 뒤 알림 · 설정 「접속 알림 카드」(기본 켬) · 미리보기 · 본섭 toc',
      'pcall(self.Alert.Check, self.Alert)' in _ac and 'if s.loginCard == nil then s.loginCard = true end' in _ac
      and 'check("접속 알림 카드", "loginCard"' in _cu and 'M.Alert:Preview()' in _cu and 'Modules\\Calendar\\CalendarAlert.lua' in _toc)


# ---------- 2.18.1 ----------
C=cal_runtime()
C.execute('''A:_TestReset(true,false); A:Check(); card=NiniToolsCalendarCard; s1=card.shown; n1=card.lines[1].text
for _,f in ipairs(FRAMES) do if f.scripts.OnEvent then E=f end end
local function ev(e) E.scripts.OnEvent(E,e) end
COMBAT=true; ev("PLAYER_REGEN_DISABLED"); s2=card.shown
COMBAT=false; ev("PLAYER_REGEN_ENABLED"); COMBAT=true; runTimers(); s3=card.shown
COMBAT=false; ev("PLAYER_REGEN_ENABLED"); runTimers(); s4=card.shown; n4=card.lines[1].text
card:Hide(); COMBAT=true; ev("PLAYER_REGEN_DISABLED"); COMBAT=false; ev("PLAYER_REGEN_ENABLED"); runTimers(); s5=card.shown''')
check('2.18.1 달력 카드: 전투로 닫히면 전투 끝나고 다시 (곧바로 또 전투면 그다음에) · 내용 같음', C.eval('s1')==True and C.eval('s2')==False and C.eval('s3')==False and C.eval('s4')==True and C.eval('n1')==C.eval('n4'))
check('2.18.1 달력 카드: 직접 닫은 카드는 전투 뒤에 다시 안 띄움', C.eval('s5')==False)
C.execute('''P={}; card.SetPoint=function(s,...) P={...} end
M:DB().settings.cardPos={x=0,y=-150}; A:Preview(); p1=P[1]; p1y=P[5]
M:DB().settings.cardPos={x=30,y=200}; A:Preview(); p2=P[1]; p2x=P[4]''')
check('2.18.1 달력 카드: 기본 자리 = 화면 위쪽 (예전 기본값 0/-150 도) · 옮긴 자리는 그대로', C.eval('p1')=='TOP' and C.eval('p1y')==-150 and C.eval('p2')=='CENTER' and C.eval('p2x')==30)
G=gold_runtime()
G.execute('''local s=NiniGoldDB.stats
s.lifetime={income=900,expense=100,net=800,repair=0,byChar={["-니니"]={income=700,net=700},["서버-니니"]={income=200,expense=100,net=100}}}
s.months={["2026-01"]={income=700,net=700,byChar={["-니니"]={income=700,net=700}}}}
NiniGoldDB.characters["-니니"]={name="니니",gold=1,lastSeen=1}
ev("PLAYER_LOGIN"); st=NiniGoldDB.stats; me=st.lifetime.byChar["서버-니니"]''')
check('2.18.1 골드: 빈 서버 기록을 합쳐도 90일 지난 누적 · 월별 합계 그대로 · 캐릭터 몫만 옮김',
      G.eval('st.lifetime.income')==900 and G.eval('st.months["2026-01"].income')==700 and G.eval('me.income')==900 and G.eval('me.net')==800
      and G.eval('me.expense')==100 and G.eval('st.lifetime.byChar["-니니"]') is None and G.eval('st.months["2026-01"].byChar["서버-니니"].income')==700
      and G.eval('NiniGoldDB.characters["-니니"]') is None)
def uiscale_run(setup):
    U=lupa.LuaRuntime(unpack_returned_tuples=True)
    U.execute("""CV={}; ROOT={modules={}}; COMBAT=false; NT={}; SAID=0
function NT:GetDB() return ROOT end
function NT:Print() SAID=SAID+1 end
SetCVar=function(k,v) CV[k]=v end; InCombatLockdown=function() return COMBAT end
CreateFrame=function() F={ev={}}; F.RegisterEvent=function(s,e) s.ev[e]=true end; F.UnregisterAllEvents=function(s) s.ev={} end; F.SetScript=function(s,k,fn) s[k]=fn end; return F end
"""+setup)
    U.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd('Modules/Media/UIScale.lua'))
    U.execute('F:OnEvent("PLAYER_LOGIN")'); return U
U=uiscale_run('ROOT.modules.uiScale={enabled=true,prev={use="0",scale="0.9"}}; COMBAT=true')
_w=U.eval('CV.uiScale') is None and U.eval('F.ev.PLAYER_REGEN_ENABLED')==True
U.execute('COMBAT=false; F:OnEvent("PLAYER_REGEN_ENABLED")')
check('2.18.1 포에버 UI 배율 자동 없앰: 켜 뒀으면 켜기 전 값으로 한 번 (전투 중이면 끝나고)', _w and U.eval('CV.uiScale')=='0.9' and U.eval('CV.useUiScale')=='0' and U.eval('ROOT.modules.uiScale.enabled')==False and U.eval('next(F.ev)') is None)
U=uiscale_run('')
check('2.18.1 포에버 UI 배율 자동: 켠 적 없으면 아무것도 안 바꿈 · 설정 칸 없음', U.eval('next(CV)') is None and U.eval('SAID')==0 and 'uiscale' not in rd('UI.lua').lower().replace('ui_scale',''))
_ui=rd('UI.lua'); _nc=rd('Modules/Media/NaviCursor.lua')
check('2.18.1 Navi 미리보기: 고른 반짝임 = 실제 커서와 같은 함수', 'NT.NaviConfigureSparkModel(sm,id)' in _ui and 'NT.NaviConfigureSparkModel(sparkModel, id)' in _nc and 'function NT.NaviSparkLook()' in _nc)


# ---------- 2.18.2: 차단 되는 시전만 (비밀값 → TTS) · 시전 중인 몹을 주시 ----------
_k=rd('Modules/Kick/Core.lua')
_a=_k.index('local function interruptibleText('); _b=_k.index("local function setFontSize(")
V=lupa.LuaRuntime(unpack_returned_tuples=True)
V.execute("""now=function() return 0 end; RDE={BUILTIN_KICK_SOUND_PATH="kick"}; db={kickOnlyInterruptible=true}
SAID={}; PLAYED=0; SECRET=true; NI=false; CAST=true; CHAN=false; STRIP=true
local function safeNum(v) if type(v)=="number" then return v end end
-- 비밀값 흉내: 표로 감싸고, 값을 직접 보면(비교 · 분기) 알 수 없게 S 로만 풀 수 있음
local function S(v) return {secret=true,v=v} end
issecretvalue=function(v) return type(v)=="table" and v.secret==true end
local function un(v) if issecretvalue(v) then return v.v,true end return v,false end
local function re(v,s) if s then return S(v) end return v end
C_CurveUtil={EvaluateColorValueFromBoolean=function(b,t,f) local x,s=un(b); if x==nil then error("nil") end return re(x and t or f,s) end}
C_StringUtil={TruncateWhenZero=function(n) local x,s=un(n); return re(x==0 and "" or tostring(x),s) end,
  WrapString=function(i,p,q) local x,s=un(i); return re(x=="" and "" or p..x..q,s) end,
  StripHyperlinks=function(t) local x,s=un(t); if STRIP then x=x:gsub("|H.-|h(.-)|h","%1") end return re(x,s) end}
C_VoiceChat={SpeakText=function(id,t) table.insert(SAID,(un(t))) end}
PlaySoundFile=function() PLAYED=PLAYED+1 end
UnitCastingInfo=function() if CAST then return S("x"),"","",1,2,false,S("g"),SECRET and S(NI) or NI,S(5),nil end end
UnitChannelInfo=function() if CHAN then return S("x"),"","",1,2,false,SECRET and S(NI) or NI,S(5) end end
""" + _k[_a:_b] + "\nGO=function() SAID={}; PLAYED=0; speakInterrupt('x'); return #SAID, SAID[1], PLAYED end")
def go(x): V.execute(x); return tuple(V.eval('{GO()}').values())
check('2.18.2 차단 되는 시전만: 쐐기(비밀값) · 차단 가능 → TTS 「차단」 · Kick 소리 없음', go('NI=false')==(1,'차단',0))
check('2.18.2 차단 되는 시전만: 쐐기(비밀값) · 차단 불가 → 빈 글자(조용)', go('NI=true')==(1,'',0))
check('2.18.2 차단 되는 시전만: 채널링도 같음', go('CAST=false; CHAN=true')==(1,'',0) and go('NI=false')==(1,'차단',0))
check('2.18.2 차단 되는 시전만: 값이 안 숨겨져 있으면 가능 = Kick 소리 · 불가 = 조용', V.execute('CAST=true; CHAN=false; SECRET=false; NI=false; SAID={}; PLAYED=0; speak=GO') is None and V.eval('(function() GO(); return #SAID..":"..PLAYED end)()')=='0:1' and (V.execute('NI=true'),V.eval('(function() GO(); return #SAID..":"..PLAYED end)()'))[1]=='0:0')
check('2.18.2 차단 되는 시전만: 글자 바꾸기가 기대와 다르면 · 꺼 두면 예전 Kick 소리',
      (V.execute('SECRET=true; NI=true; STRIP=false'),V.eval('(function() GO(); return #SAID..":"..PLAYED end)()'))[1]=='0:1'
      and (V.execute('STRIP=true; db.kickOnlyInterruptible=false'),V.eval('(function() GO(); return #SAID..":"..PLAYED end)()'))[1]=='0:1')
_a=_k.index('function RDE.CheckFocusMidCast()'); _b=_k.index('local interruptEventFrame=')
V=lupa.LuaRuntime(unpack_returned_tuples=True)
V.execute("""RDE={FocusCastState=function() return CAST end}; db={interruptEnabled=true}; CAST=true; ENEMY=true; MP=true; N=0; Q={}
C_Timer={After=function(_,fn) table.insert(Q,fn) end}
interruptState={serial=1,active=false}
local function activeMythicPlus() return MP end
UnitExists=function() return true end; UnitCanAttack=function() return ENEMY end
local function beginFocusInterruptCast() N=N+1 end
function RUN() N=0; RDE.CheckFocusMidCast(); if MID then MID() end; for _,f in ipairs(Q) do f() end; Q={}; return N end
""" + _k[_a:_b])
check('2.18.2 주시 변경: 이미 시전 중인 몹이면 바로 알림 판단', V.eval('RUN()')==1)
check('2.18.2 주시 변경: 시전 안 함 · 아군 · 쐐기 밖 · 그 사이 시작 이벤트/주시 바뀜 → 안 함',
      (V.execute('CAST=false'),V.eval('RUN()'))[1]==0 and (V.execute('CAST=true; ENEMY=false'),V.eval('RUN()'))[1]==0
      and (V.execute('ENEMY=true; MP=false'),V.eval('RUN()'))[1]==0
      and (V.execute('MP=true; MID=function() interruptState.active=true end'),V.eval('RUN()'))[1]==0
      and (V.execute('interruptState.active=false; MID=function() interruptState.serial=interruptState.serial+1 end'),V.eval('RUN()'))[1]==0)
check('2.18.2 설정: 「차단 되는 시전만 알림 (음성)」 스위치 (기본 켬) · 주시 변경에 연결', '"kickOnlyInterruptible",get' in rd('UI.lua') and 'kickOnlyInterruptible=true' in _k and 'RDE.CheckFocusMidCast()\n    return' in _k)


_k=rd('Modules/Kick/Core.lua')
def cut(a,b): i=_k.index(a); return _k[i:_k.index(b,i)]
R=lupa.LuaRuntime(unpack_returned_tuples=True)
R.execute("""RDE={}; db={interruptMarker=7,interruptOrder=2,interruptSize=2,rotationEnabled=true}; MS={}; rotationRoster={{},{unit="player"}}; partyKickState={}
interruptState={currentOrder=1,expectedOrder=1,myOrder=2}; STATE="none"; MARK=nil; WHO=nil
local SEC={}; issecretvalue=function(v) return v==SEC end; SECRET=SEC
local function now() return 0 end
local function readFocusMarker() return MARK,STATE end
local function currentRotationSize(r) return r.size end
local function currentInterruptOrder(r) return r.order end
local function resolveActualInterrupter() return WHO end
local function orderForUnit(u) for i,e in ipairs(rotationRoster) do if e.unit==u then return i end end end
""" + cut('local function baseInterruptRule()','local function groupUnits()') + cut('local function nextOrder(','local function normalizeInterruptUnit(') + cut('local function setCurrentOrder(','local function alertDecision(') + """
RES=function() local r=resolveInterruptRuleForFocus(); return r and r.source or "none" end
UPD=function(exp,intr,by,who) interruptState.activeRule=nil; interruptState.expectedOrder=exp; WHO=who; updateOrderAfterCast(intr,"x",by); return interruptState.currentOrder end
function Z() rebuilt=(rebuilt or 0)+1 end
rebuildRotationRoster=Z; resetInterruptState=function() end; RDE.MarkBriefingSessionConfigured=function(s) SRC=s end
""" + cut('function RDE.ApplyManualRotation()','-- ImportantCast.lua가'))
check('2.18.2 징표 있는 주시만: 징표 없음 → 안 맡음 · 비밀값(징표 있음) → 맡음 · 끄면 예전대로 · 무징표 전담 브리핑은 그대로',
      R.eval('RES()')=='none' and (R.execute('STATE="secret"'),R.eval('RES()'))[1]=='base'
      and (R.execute('STATE="none"; db.kickMarkedFocusOnly=false'),R.eval('RES()'))[1]=='base'
      and (R.execute('db.kickMarkedFocusOnly=true; db.briefingAssignmentActive=true; db.briefingUnmarkedSoloEnabled=true'),R.eval('RES()'))[1]=='unmarked')
check('2.18.2 순번: 앞 순번 차례에 누군가 끊음(누군지 숨김 · 로테 명단에 없음) → 내 차례로',
      R.eval('UPD(1,true,SECRET,nil)')==2 and R.eval('UPD(1,true,"guid","party3")')==2)
check('2.18.2 순번: 내 차례에 남이 끊음 → 그대로 내 차례 · 내가 끊음 → 1번으로 · 스턴/끝까지 시전 → 그대로',
      R.eval('UPD(2,true,SECRET,nil)')==2 and R.eval('UPD(2,true,SECRET,"player")')==1 and R.eval('UPD(1,true,nil,nil)')==1 and R.eval('UPD(1,false,nil,nil)')==1)
check('2.18.2 순번: 앞 순번 차례에 내가 끊음 → 실제 순번 기준으로 넘어감', R.eval('UPD(1,true,SECRET,"player")')==1)
R.execute('db={freeFocusSolo=true,interruptOrder=1}; RDE.SetRotationSize(2); RDE.SetInterruptOrder(2)')
check('2.18.2 설정창 로테: 손으로 맞춘 배정으로 표시  · 「없음」 은 단독으로',
      R.eval('SRC')=='manual-rotation' and R.eval('db.freeFocusSolo')==False and R.eval('db.interruptOrder')==2 and R.eval('rebuilt')==2
      and (R.execute('RDE.SetRotationSize(1)'),R.eval('db.freeFocusSolo'))[1]==True)
check('2.18.2 설정: 「징표 있는 주시만 내가 맡음」 스위치 (기본 켬)', '"kickMarkedFocusOnly",get' in rd('UI.lua') and 'kickMarkedFocusOnly=true' in _k)

_b=rd('Modules/Kick/Briefing.lua'); _i=_b.index('  elseif event=="PLAYER_ENTERING_WORLD" then',_b.index('elseif event=="CHALLENGE_MODE_COMPLETED"')); _j=_b.index('    refreshListening()',_i)
P=lupa.LuaRuntime(unpack_returned_tuples=True)
P.execute("""RDE={ResetUnassignedInterruptSession=function() RESET=RESET+1 end}; ID=10; DB={briefingSessionInstanceID=10,rotationEnabled=true}
local function activeChallenge() return false end
local function partyInstanceInfo() return true,ID end
local function getDB() return DB end
sessionConfigured=false; unassignedResetDone=false
function PEW(...) RESET=0; sessionConfigured=false; unassignedResetDone=false
""" + _b[_i:_j].replace('  elseif event=="PLAYER_ENTERING_WORLD" then','') + """
return sessionConfigured,RESET end""")
check('2.18.2 순번: 같은 던전 /reload → 정한 순번 유지 · 새로 입장/다른 던전 → 예전처럼 비움',
      tuple(P.eval('{PEW(false,true)}').values())==(True,0) and tuple(P.eval('{PEW(false,false)}').values())==(False,1)
      and (P.execute('ID=11'),tuple(P.eval('{PEW(false,true)}').values()))[1][0]==False)


_a=_k.index('local function interruptibleText('); _b=_k.index("local function setFontSize(")
V=lupa.LuaRuntime(unpack_returned_tuples=True)
V.execute("""now=function() return 0 end; RDE={BUILTIN_KICK_SOUND_PATH="kick"}; db={interruptEnabled=true}; SAID={}; PLAYED=0; MINE=false; LEFT=0; SEC=true; NI=false; IMP=true; CH=false
local function safeNum(v) if type(v)=="number" then return v end end
local function S(v) if SEC then return {secret=true,v=v} end return v end
issecretvalue=function(v) return type(v)=="table" and v.secret==true end
local function un(v) if issecretvalue(v) then return v.v,true end return v,false end
local function W(v,s) if s then return {secret=true,v=v} end return v end
C_CurveUtil={EvaluateColorValueFromBoolean=function(b,t,f) local x,s=un(b); local r=x and t or f; if not x then r=f else r=t end; local rv,rs=un(r); return W(rv,s or rs) end}
C_StringUtil={TruncateWhenZero=function(n) local x,s=un(n); return W(x==0 and "" or tostring(x),s) end,
  WrapString=function(i,p,q) local x,s=un(i); return W(x=="" and "" or p..x..q,s) end,
  StripHyperlinks=function(t) local x,s=un(t); x=x:gsub("|H.-|h(.-)|h","%1"); return W(x,s) end}
C_VoiceChat={SpeakText=function(id,t) table.insert(SAID,(un(t))) end}
PlaySoundFile=function() PLAYED=PLAYED+1 end
C_Spell={IsSpellImportant=function() return S(IMP) end}
UnitCastingInfo=function() if not CH then return S("x"),"","",1,2,false,S("g"),S(NI),S(5) end end
UnitChannelInfo=function() if CH then return S("x"),"","",1,2,false,S(NI),S(5) end end
RDE.FocusIsMine=function() return MINE end; RDE.PlayerKickRemaining=function() return LEFT end
""" + _k[_a:_b] + "\nGO=function() SAID={}; PLAYED=0; local w=RDE.SpeakImportantCast('nameplate1',CH); return w..':'..#SAID..':'..tostring(SAID[1])..':'..PLAYED end")
def imp(x): V.execute(x); return V.eval('GO()')
check('2.18.2 「!」 음성: 중요 + 차단 가능 → 「차단」 · 중요 아님 / 차단 불가 → 빈 글자', imp('')=='voice:1:차단:0' and imp('IMP=false')=='voice:1::0' and imp('IMP=true; NI=true')=='voice:1::0' and imp('IMP=false; NI=true')=='voice:1::0')
check('2.18.2 「!」 음성: 채널링도 같음 · 값이 안 숨겨졌으면 Kick 소리', imp('IMP=true; NI=false; CH=true')=='voice:1:차단:0' and imp('CH=false; SEC=false')=='sound:0:nil:1' and imp('NI=true')=='not-important:0:nil:0')
check('2.18.2 「!」 음성: 맡은 주시 있음 · 내 차단 쿨 · 설정 끔 → 안 함', imp('NI=false; SEC=true; MINE=true')=='focus:0:nil:0' and imp('MINE=false; LEFT=5')=='cooldown:0:nil:0' and imp('LEFT=0; db.kickImportantNoFocus=false')=='off:0:nil:0')
_a=_k.index('RDE.DEBUG_LOG_MAX=800'); _b=_k.index('local function copyDefaultValue(')
D=lupa.LuaRuntime(unpack_returned_tuples=True)
D.execute("""RDE={}; RogueDefensivesDB={debug=true}; date=function() return "12/31 20:00:00" end; CHAT=0
DEFAULT_CHAT_FRAME={AddMessage=function() CHAT=CHAT+1 end}; BAD={}; issecretvalue=function(v) return v==BAD end
""" + _k[_a:_b] + """
P("첫 줄"); RDE.DebugLog(BAD); n1=#RogueDefensivesDB.debugLog; l1=RogueDefensivesDB.debugLog[1]
for i=1,900 do RDE.DebugLog("x"..i) end; n2=#RogueDefensivesDB.debugLog; l2=RogueDefensivesDB.debugLog[800]
RogueDefensivesDB={debug=false}; P("y"); n3=RogueDefensivesDB.debugLog""")
check('2.18.2 디버그 기록: 시각 붙여 저장 · 800줄까지 · 비밀값/꺼짐이면 저장 안 함', D.eval('n1')==1 and D.eval('l1')=='12/31 20:00:00 첫 줄' and D.eval('n2')==800 and D.eval('l2').endswith('x900') and D.eval('n3') is None and D.eval('CHAT')==2)
check('2.18.2 설정: 「!」 음성 스위치 (기본 켬) · 기록 보기 명령', '"kickImportantNoFocus",get' in rd('UI.lua') and 'kickImportantNoFocus=true' in _k and 'function UI:ShowKickLog()' in rd('UI.lua') and '"/nk log"' in rd('CommandsUI.lua') and 'speakForUnit(unit,false) end)' in rd('Modules/Kick/ImportantCast.lua'))

# ---------- 2.18.2: 쐐기에서 내 차단 쿨 (비밀값) · 「!」 음성은 그림과 따로 ----------
_a=_k.index('local function playerKickRemaining()'); _b=_k.index('RDE.PlayerKickRemaining=playerKickRemaining')
C=lupa.LuaRuntime(unpack_returned_tuples=True)
C.execute("""SEC={}; issecretvalue=function(v) return v==SEC end; T=100; partyKickState={}
local function now() return T end
local function safeNum(v) if v==SEC then return nil end return tonumber(v) end
local function safeBool(v) if type(v)=="boolean" then return v end end
local function playerInterruptSpellID() return 1766 end
C_Spell={GetSpellCooldown=function() return INFO end}
""" + _k[_a:_b] + "\nGO=playerKickRemaining")
def kcd(x): C.execute(x); return C.eval('GO()')
check('2.18.2 차단 쿨: 쐐기(비밀값) · 방금 씀 → 남은 초 · 쿨 아님 → 0',
      kcd('INFO={startTime=SEC,duration=SEC,modRate=SEC,isEnabled=true,isActive=true,isOnGCD=false}; partyKickState.player={readyAt=108}')==8
      and kcd('INFO.isActive=false')==0)
check('2.18.2 차단 쿨: 쓴 걸 못 봤어도 쿨이면 조용 · 글쿨만이면 준비 · isActive 없는 클라이언트는 본 시각으로',
      kcd('INFO.isActive=true; partyKickState={}')==1 and kcd('INFO.isOnGCD=true')==0 and kcd('INFO.isActive=nil; INFO.isOnGCD=nil; partyKickState={player={readyAt=103}}')==3)
check('2.18.2 차단 쿨: 안 숨겨진 값이면 예전 계산 그대로', kcd('INFO={startTime=95,duration=15,modRate=1,isEnabled=true,isActive=true}')==10 and kcd('INFO.duration=0')==0)
_i=rd('Modules/Kick/ImportantCast.lua')
_a=_i.index('local function voiceWanted()'); _b=_i.index('local function syncListening()'); _c=_i.index('local voiceStats={}'); _d=_i.index('RDE.SpeakForUnit=speakForUnit')
W=lupa.LuaRuntime(unpack_returned_tuples=True)
W.execute("""T=100; GetTime=function() return T end; MP=true; WHY="voice"; D={interruptEnabled=true,importantCastMarkerEnabled=false}
RDE={IsActiveMythicPlus=function() return MP end,SpeakImportantCast=function() RDE.lastVoiceAt=T; CALLS=(CALLS or 0)+1; return WHY end}
local function db() return D end
local function inFollowerDungeon() return FOL==true end
local function hostileUnit() return true end
UnitAffectingCombat=function() return true end
""" + _i[_a:_b] + _i[_c:_d] + "\nGO=speakForUnit; SUM=voiceSummary; TTS=onTTS")
W.execute("""GO("nameplate1"); TTS("VOICE_CHAT_TTS_PLAYBACK_STARTED",1); T=T+.6; TTS("VOICE_CHAT_TTS_PLAYBACK_FINISHED",1)
GO("nameplate2"); TTS("VOICE_CHAT_TTS_PLAYBACK_STARTED",2); T=T+.05; TTS("VOICE_CHAT_TTS_PLAYBACK_FINISHED",2)
WHY="cooldown"; GO("nameplate3"); T=T+10; TTS("VOICE_CHAT_TTS_PLAYBACK_STARTED",3); T=T+1; TTS("VOICE_CHAT_TTS_PLAYBACK_FINISHED",3)
L1=SUM(); L2=SUM(); N=CALLS; MP=false; GO("nameplate1"); D.kickImportantNoFocus=false; MP=true; GO("nameplate1")""")
check('2.18.2 「!」 음성: 「!」 그림을 꺼도(Frogv 등) 나옴 · 쐐기/추종자 밖 · 스위치 끔 → 안 함', W.eval('N')==3 and W.eval('CALLS')==3)
check('2.18.2 「!」 음성 요약: 실제 재생만 셈 (빈 글자 · 남의 TTS 빼고) · 비우고 다시', '확인 · 실제로 말함 1 · 내 차단 쿨 1' in W.eval('L1') and '몹 시전 2번' in W.eval('L1') and W.eval('L2') is None)
check('2.18.2 「!」 음성: 그림이 꺼져 있어도 시전 이벤트를 들음', 'setCastEvents(enabled() or voiceWanted())' in _i)

_a=_k.index('function RDE.MigrateKickOnly(d)'); _b=_k.index('local function safeNum(v)')
G=lupa.LuaRuntime(unpack_returned_tuples=True)
G.execute('RDE={}\n'+_k[_a:_b]+"""
a={kickOnlyInterruptible=false}; RDE.MigrateKickOnly(a); r1=a.kickOnlyInterruptible; a.kickOnlyInterruptible=false; RDE.MigrateKickOnly(a); r2=a.kickOnlyInterruptible""")
check('2.18.2 차단 되는 시전만: 시험판에서 꺼진 채 저장된 값 한 번 켬 · 그 뒤 직접 끄면 유지', G.eval('r1') is True and G.eval('r2') is False)
# 시전 도중 쿨이 돌아옴
W.execute("""Q={}; C_Timer={After=function(s,f) Q[#Q+1]={T+s,f} end}
RUN=function() while #Q>0 do local x=table.remove(Q,1); T=math.max(T,x[1]); x[2]() end end
D.kickImportantNoFocus=true; MP=true; SUM(); MARK=RDE.ImportantVoiceMarkCast
RDE.PlayerKickRemaining=function() return math.max(0,READY-T) end
RDE.SpeakImportantCast=function() CALLS=CALLS+1; if READY-T>.05 then return "cooldown" end SPOKE=T return "voice" end
TRY=function(ready,stop) CALLS=0; SPOKE=nil; T=100; READY=100+ready; Q={}; MARK("nameplate1"); GO("nameplate1"); if stop then MARK("nameplate1") end; RUN(); return SPOKE and SPOKE-100 or -1, CALLS end""")
check('2.18.2 「!」 음성: 시전 도중 쿨이 돌아오면 그때 말함', abs(W.eval('(TRY(1.7))')-1.75)<.001)
check('2.18.2 「!」 음성: 그 시전이 끝났으면 · 3초 넘게 남았으면 → 안 함', W.eval('(TRY(1.7,true))')==-1 and W.eval('(TRY(8))')==-1 and W.eval('CALLS')==1)
W.execute('RDE.PlayerKickRemaining=function() return 1 end; RDE.SpeakImportantCast=function() CALLS=CALLS+1; return "cooldown" end; CALLS=0; Q={}; GO("nameplate1"); RUN()')
check('2.18.2 「!」 음성: 쿨이 안 풀리면 4번까지만 다시 봄', W.eval('CALLS')==5)
_a=_k.index('local function scheduleCooldownRechecks('); _b=_k.index('local function evaluateFocusInterruptCast(')
X=lupa.LuaRuntime(unpack_returned_tuples=True)
X.execute("""T=0; Q={}; C_Timer={After=function(s,f) Q[#Q+1]={T+s,f} end}; db={interruptEnabled=true}; interruptState={serial=1,active=true}; RDE={}
local function playerKickRemaining() return T<LATE and math.max(1,2-T) or 0 end
RDE.ReevaluateActiveInterrupt=function() N=(N or 0)+1; if T>=LATE then interruptState.alertPlayed=true; AT=T end end
RUN=function() while #Q>0 do local x=table.remove(Q,1); T=x[1]; x[2]() end end
"""+_k[_a:_b]+"\nLATE=2.5; scheduleCooldownRechecks({}); RUN()")
check('2.18.2 주시: 쿨이 계산보다 늦게 풀려도 다시 보고 알림', X.eval('AT')<3.2 and X.eval('N')==2)

# ---------- 2.19.0: 주운 아이템 값 (상점가) ----------
def loot_runtime():
    D=dash_runtime()
    D.execute(r"""
LOOT_ITEM_SELF="아이템을 획득했습니다: %s"; LOOT_ITEM_SELF_MULTIPLE="아이템을 획득했습니다: %sx%d"
LOOT_ITEM_PUSHED_SELF="아이템을 획득했습니다: %s"; LOOT_ITEM_PUSHED_SELF_MULTIPLE="아이템을 획득했습니다: %sx%d"
LOOT_ITEM_BONUS_ROLL_SELF="추가 전리품을 획득했습니다: %s"
SECRET={}; issecretvalue=function(v) return v==SECRET end
NOW=1798718400; time=function(t) return t and os.time(t) or NOW end
PRICE={[4306]=600,[9375]=18400,[7]=0}
GetItemInfo=function(link) local id=tonumber(link:match("item:(%d+)")); local p=PRICE[id]; if not p then return nil end
  return "이름",link,2,1,1,"","",1,"",1,p end
Q={}; C_Timer.After=function(s,f) Q[#Q+1]=f end
RUNQ=function() local q=Q; Q={}; for _,f in ipairs(q) do f() end end
Enum={PlayerInteractionType={Merchant=5,MailInfo=17,Gossip=3}}
NiniGoldDB={}; function NT:GetGoldDB() return NiniGoldDB end
CHAR="아즈샤라-하레"; NT.GoldCharKey=function() return CHAR end
A="|cffffffff|Hitem:4306::::::::|h[비단 옷감]|h|r"; B="|cff1eff00|Hitem:9375::::::::|h[초록 투구]|h|r"; N="|cff0070dd|Hitem:555::::::::|h[처음 보는 검]|h|r"
""")
    D.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd('Modules/Gold/LootValue.lua'))
    D.execute('LV=NT.LootValue; LV:OnEvent("PLAYER_LOGIN"); function say(m) LV:OnEvent("CHAT_MSG_LOOT",m) end; function sum(d,c) local l,n,v=LV:Recent(d or 1,c); return n..":"..v..":"..#l end')
    return D
D=loot_runtime()
D.execute('say("아이템을 획득했습니다: "..A.."x3"); say("아이템을 획득했습니다: "..A); say("추가 전리품을 획득했습니다: "..B); say("왕밤바-하이잘 님이 아이템을 획득했습니다: "..B); say("아이템을 제작했습니다: "..B); say(SECRET); say("아이템을 획득했습니다: |cff0070dd|Hbattlepet:12:1|h[펫]|h|r")')
check('2.19.0 주운 아이템: 내가 주운 것만 (여러 개 · 추가 전리품 O · 남의 것 · 제작 · 비밀값 · 펫 X)', D.eval('sum()')=='5:20800:2')
check('2.19.0 주운 아이템: 값이 큰 순서', D.eval('(function() local l=LV:Recent(1); return l[1].id..","..l[2].id..","..l[2].n end)()')=='9375,4306,4')
D.execute('NOW=NOW+10; say("아이템을 획득했습니다: "..N.."x2"); s1=sum(); PRICE[555]=1000; RUNQ(); s2=sum()')
check('2.19.0 주운 아이템: 정보가 늦게 온 아이템도 개수는 바로 · 값은 나중에', D.eval('s1')=='7:20800:3' and D.eval('s2')=='7:22800:3')
D.execute('''LV:OnEvent("MERCHANT_SHOW"); LV:OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW",5); say("아이템을 획득했습니다: "..A); a1=sum()
LV:OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE",5); LV:OnEvent("MERCHANT_CLOSED"); say("아이템을 획득했습니다: "..A); a2=sum()
NOW=NOW+2; say("아이템을 획득했습니다: "..A); a3=sum()
LV:OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW",3); say("아이템을 획득했습니다: "..A); a4=sum()
LV:OnEvent("MAIL_SHOW"); LV:OnEvent("PLAYER_REGEN_DISABLED"); say("아이템을 획득했습니다: "..A); a5=sum()''')
check('2.19.0 주운 아이템: 상점 · 우편 창이 열린 동안과 닫은 직후는 안 셈 · 대화 창은 셈 · 전투가 시작되면 다시 셈',
      [D.eval('a%d'%i).split(':')[0] for i in range(1,6)]==['7','7','8','9','10'])
D.execute('''local t=date("%Y-%m-%d",NOW-86400*3); NiniGoldDB.loot[t]={["다른-캐릭"]={[4306]={n=10,v=6000,link=A}}}; b1=sum(1); b7=sum(7); bc=sum(7,"다른-캐릭")
for i=1,120 do NiniGoldDB.loot[string.format("2020-%03d",i)]={} end; LV:Prune(); local k=0; for _ in pairs(NiniGoldDB.loot) do k=k+1 end; kept=k''')
check('2.19.0 주운 아이템: 기간 · 캐릭터로 보기 · 90일만 보관', D.eval('b1').split(':')[0]=='10' and D.eval('b7').split(':')[0]=='20' and D.eval('bc')=='10:6000:1' and D.eval('kept')==90)
D.execute('LV.MAX_ITEMS=3; for i=1000,1009 do PRICE[i]=10; say("아이템을 획득했습니다: |cffffffff|Hitem:"..i.."::|h[잡템]|h|r") end; local l,n=LV:Recent(1,CHAR); o1=#l; o2=0; for _,e in ipairs(l) do if e.id==0 then o2=e.n end end')
check('2.19.0 주운 아이템: 종류 상한을 넘으면 「그 밖의 아이템」 한 줄로', D.eval('o1')==4 and D.eval('o2')==10)
# 던전 기록
D=loot_runtime()
D.execute('''DR=NT.DungeonRun; DR:Begin("줄파락",209,"일반",nil); DR:Current().gold=5000; say("아이템을 획득했습니다: "..B); say("아이템을 획득했습니다: "..A.."x2"); NOW=NOW+1800; DR:RefreshPanel()
lt=NiniToolsDungeonRunPanel.loot.label._text; v1=DR:LootStats(DR:Current()); ln=DR:Line(DR:Current())''')
check('2.19.0 던전 기록: 주운 아이템 값 + 골드로 시간당 (19600 + 5000 → 30분 = 시간당 49200)', D.eval('v1')==19600 and D.eval('lt')==D.eval('"Loot + "..DR.Coins(19600).." · 합쳐서 시간당 "..DR.Coins(49200)') and 'Loot +1골 96실' in D.eval('ln'))
D.execute('''DR:Finish("manual"); DR:ToggleHistory(); DR:PaintHistory(); h=NiniToolsDungeonHistoryPanel.rows[1]._text; keep=NiniToolsDB.modules.dungeonRun.runs[1].entryLoot
say("아이템을 획득했습니다: "..B); after=DR:LootStats(NiniToolsDB.modules.dungeonRun.runs[1])''')
check('2.19.0 최근 기록: 골드 + 주운 아이템 값 · 끝난 판에는 더 안 쌓임', '+2골 46실' in D.eval('h') and D.eval('keep') is None and D.eval('after')==19600)
D.execute('''local L=NT.LootValue; local b={[1]={n=3,v=30,link="a"},[2]={n=1,v=5,link="b"}}; local m=L.CopyCounts(b); b[1].n=5; b[1].v=50; b[3]={n=1,v=7,link="c"}
local x,y=L.SplitSince(b,m); sp=x[1].n..x[1].v..x[2].n..tostring(x[3]).."/"..y[1].n..y[1].v..tostring(y[2])..y[3].v; p0,p1=L.SplitSince(nil,nil)''')
check('2.19.0 던전 날개가 바뀌면 주운 아이템도 앞 판 · 새 판으로 나눔', D.eval('sp')=='3301nil/220nil7' and D.eval('p0') is None and D.eval('p1') is None)
check('2.19.0 본섭 · 포에버 둘 다 실음 (골드 다음)', all('Modules\\Gold\\Gold.lua\nModules\\Gold\\LootValue.lua' in rd(t).replace('\r','') for t in('NiniTools.toc','NiniTools_Camelot.toc')))
# 설정창 골드 페이지: 거래 내역 ↔ 주운 아이템
_u=rd('UI.lua').replace('\r','')
_a=_u.index('  p.RefreshLedger=function(self,summary)'); _b=_u.index('  local function setCard(card,amount,income',_a)
D.execute(r"""
local function w() local o; o=setmetatable({_shown=true},{__index=function(t,k) return function(s,v) if k=="SetText" then s._t=v elseif k=="Show" then s._shown=true elseif k=="Hide" then s._shown=false elseif k=="SetShown" then s._shown=v and true or false end end end}); return o end
C={muted={1,1,1},text={1,1,1},accent={1,1,1},warn={1,1,1}}
UI={MoneyInline=function(_,v) return tostring(v) end,GoldColor=function() return {1,1,1} end,ColorText=function(_,t) return t end}
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local function setButtonActive(b,on) b.on=on end
local function filterMatch() return true end
local function goldItemText(n,l) return l and l:match("%[(.-)%]") or n end
local function goldEntryItemText() end
function NT:GetGoldSummary() return {characters={}} end
function NT:GetRecentGoldEntries() return {{t=NOW,kind="quest",amount=5,detail="퀘"}} end
function NT:GetGoldKindLabel() return "퀘스트" end
p={goldDays=1,goldFilter="ALL",goldSearch="",ledgerVisibleRows=2,periodButtons={w()},filterButtons={w()},ledgerRows={},ledgerTitle=w(),lootButton=w(),lootNote=w(),ledgerTitleText=w(),ledgerHeads={w(),w(),w(),w()},ledgerEmpty=w(),ledgerMore=w()}
for i=1,3 do local r=w(); r.time,r.kind,r.amount,r.who=w(),w(),w(),w(); p.ledgerRows[i]=r end
"""+_u[_a:_b]+r"""
NiniGoldDB.loot={}; NOW=NOW+5; say("아이템을 획득했습니다: "..A.."x2"); say("아이템을 획득했습니다: "..B)
p:RefreshLedger(); g1=p.ledgerRows[1].who._t..tostring(p.filterButtons[1]._shown)..p.ledgerHeads[1]._t
p.periodButtons[1].periodDays=1; p.goldLootView=true; p:RefreshLedger(); g2=p.ledgerRows[1].who._t.."|"..p.ledgerRows[1].kind._t.."|"..p.ledgerRows[2].time._t.."|"..tostring(p.filterButtons[1]._shown).."|"..p.ledgerHeads[1]._t.."|"..tostring(rawget(p.ledgerRows[1],"entry"))
on1=tostring(p.lootButton.on)..tostring(p.periodButtons[1].on)..p.ledgerTitleText._t; p.goldSearch="비단"; p:RefreshLedger(); g3=p.ledgerRows[1].who._t..tostring(p.ledgerRows[2]._shown)
p.goldSearch=""; p.goldLootView=false; p:RefreshLedger(); g4=p.ledgerRows[1].who._t..tostring(rawget(p.ledgerRows[1],"loot"))..tostring(p.lootNote._shown)""")
check('2.19.0 골드 페이지: Loot 을 누르면 Loot 만 · 기간을 누르면 거래 내역으로 (기간 버튼만 켜짐)',
      D.eval('on1')=='truefalseLoot · 오늘' and D.eval('p.lootButton.on')==False and D.eval('p.periodButtons[1].on')==True
      and 'p.goldDays=days; p.goldLootView=false' in _u and 'p.goldLootView=true; p.ledgerOffset=0' in _u and '"거래 내역",84' not in _u)
_x=_u.index('function UI:Button(parent, text, width, height, fn)'); _y=_u.index('function UI:Toggle(',_x)
B2=lupa.LuaRuntime(unpack_returned_tuples=True)
B2.execute("""C={panel2={0,0,0},border={1,1,1},accent={.5,.5,.5},text={1,1,1}}
CreateFrame=function() return setmetatable({},{__index=function(t,k) if k=="activeStyle" then return nil end return function(s,a,b) if k=="SetScript" then rawset(s,a,b) end end end}) end
UI={Backdrop=function() end,Font=function() return {SetPoint=function() end,GetStringWidth=function() return 10 end,SetTextColor=function() end} end}
"""+_u[_x:_y]+"""
b=UI:Button(nil,"x",1,1,function() end); n=0; b.OnLeave(b); n0=n; b.activeStyle=function() n=n+1 end; b.OnLeave(b)""")
_g1=_u[_u.index('    local function known(key)'):_u.index('    -- 위쪽 네 칸: 고른 캐릭')]
V2=lupa.LuaRuntime(unpack_returned_tuples=True)
V2.execute("""ME="서버-하레"; NT={GoldCharKey=function() return ME end}; g={characters={{key="서버-부캐"},{key="서버-하레"}}}; p={}
GO=function() local self=p; """+_g1+""" return tostring(p.selectedChar) end
a1=GO(); p.charPicked=true; p.selectedChar=nil; a2=GO(); p.selectedChar="서버-부캐"; a3=GO(); p.charPicked=false; a4=GO()
p.charPicked=true; p.selectedChar="없는-캐릭"; a5=GO(); ME="서버-새캐릭"; a6=GO()""")
check('2.19.0 골드 내역: 기본 = 접속 캐릭 · 전체/다른 캐릭을 고르면 유지 · 창을 새로 열면 다시 접속 캐릭',
      [V2.eval('a%d'%i) for i in range(1,7)]==['서버-하레','nil','서버-부캐','서버-하레','서버-하레','nil'] and 'UI.pages.GOLD.charPicked=false' in _u and 'p.charPicked=true; p.selectedChar=nil' in _u and 'p.charPicked=true; p.selectedChar=self.charKey' in _u)
_g2=_u[_u.index('function UI:MoneyShort(copper)'):_u.index('function UI:SingleLine(fs)')]
M2=lupa.LuaRuntime(unpack_returned_tuples=True)
M2.execute('UI={}; NT={Comma=function(_,n) return tostring(n) end}\n'+_g2)
check('2.19.0 캐릭터 목록 골드: 10만 골드부터 코퍼만 뺌', 'CopperIcon' not in M2.eval('UI:MoneyShort(25610247435)') and 'SilverIcon' in M2.eval('UI:MoneyShort(25610247435)') and 'CopperIcon' in M2.eval('UI:MoneyShort(780098006)') and M2.eval('select("#",UI:MoneyShort(25610247435))')==1)
_g3=_u[_u.index('    -- 위쪽 네 칸: 고른 캐릭'):_u.index('    self:EnsureGoldRows(#(g.characters')]
N2=lupa.LuaRuntime(unpack_returned_tuples=True)
N2.execute("""C={warn={1,1,1}}; UI={MoneyInline=function(_,v) return tostring(v) end}
local function t() return {SetText=function(s,v) s.v=v end,SetTextColor=function() end} end
local function card() return {title=t(),value=t(),income=t(),expense=t()} end
p={cardToday=card(),cardWeek=card(),cardMonth=card(),cardTotal=card()}
NT={GetGoldCharSummary=function(_,k) return {net=1,income=2,expense=1},{net=3,income=3,expense=0},{net=-4,income=0,expense=4} end}
g={characters={{key="서버-하레",name="하레",gold=500}},todayNet=10,todayIncome=10,todayExpense=0,weekNet=20,weekIncome=20,weekExpense=0,monthNet=30,monthIncome=30,monthExpense=0,tracked=900,warbandGold=100,totalWithBank=1000}
local function setCard(c,a) c.value:SetText(tostring(a)) end
GO=function(k) p.selectedChar=k; local self=p; """+_g3+""" return p.cardToday.title.v.."/"..p.cardToday.value.v.."/"..p.cardWeek.value.v.."/"..p.cardMonth.value.v.."/"..p.cardTotal.title.v.."/"..p.cardTotal.value.v end""")
check('2.19.0 위쪽 칸: 고른 캐릭 금액 · 전체 캐릭터면 계정 전체', N2.eval('GO("서버-하레")')=='오늘 순증감 · 하레/1/3/-4/보유 골드 · 하레/500' and N2.eval('GO(nil)')=='오늘 순증감 · 전체/10/20/30/총 보유 골드 · 전체/1000')
_f=_u[_u.index('  p.filterButtons={}\n'):]; _f=_f[:_f.index('\n  end\n')+7]
F2=lupa.LuaRuntime(unpack_returned_tuples=True)
F2.execute("""p={}; right={}; FILTERS={{id="AUCTION",text="경매장"},{id="QUEST",text="퀘스트"},{id="OTHER",text="기타"}}; self={Button=function(_,_,t,w) local b={w=math.max(w,t=="퀘스트" and 70 or 40)}; function b:GetWidth() return self.w end; function b:SetPoint(_,x) self.x=x end; return b end}
"""+_f)
check('2.19.0 골드 구분 버튼: 글자 때문에 넓어져도 다음 버튼과 안 겹침', all(F2.eval('p.filterButtons[%d].x+p.filterButtons[%d].w'%(i,i))<F2.eval('p.filterButtons[%d].x'%(i+1)) for i in(1,2)))
check('2.19.0 버튼: 선택된 버튼은 마우스를 떼도 선택 색 유지', B2.eval('n0')==0 and B2.eval('n')==1)
check('2.19.0 골드 페이지: 「주운 아이템」 보기 ↔ 거래 내역 · 검색', D.eval('g1')=='퀘true날짜/시간' and D.eval('g2')=='초록 투구|93.9%|2개|false|개수|nil' and D.eval('g3')=='비단 옷감false' and D.eval('g4')=='퀘nilfalse')

# ---------- 2.20.0: 블러드 음악 ----------
U=lupa.LuaRuntime(unpack_returned_tuples=True)
U.execute("""
NOW=1000; GetTime=function() return NOW end; SECRET={}; issecretvalue=function(v) return v==SECRET end
TIMERS={}; C_Timer={After=function(s,f) TIMERS[#TIMERS+1]={NOW+s,f} end}
function tick(to) while true do local b; for i,t in ipairs(TIMERS) do if t[1]<=to and (not b or t[1]<TIMERS[b][1]) then b=i end end
  if not b then break end local t=table.remove(TIMERS,b); NOW=math.max(NOW,t[1]); t[2]() end NOW=to end
local function w() return setmetatable({},{__index=function(t,k) return function(s,...) if k=="Show" then s._s=true elseif k=="Hide" then s._s=false elseif k=="SetScript" then s["on"..(...)]=select(2,...) elseif k=="SetText" then s._t=... elseif k=="SetTexCoord" then s._c={...} elseif k=="CreateTexture" or k=="CreateFontString" then local x=w(); s._last=x; return x end end end}) end
FR={}; CreateFrame=function(_,n) local f=w(); f._s=true; if n then FR[n]=f end return f end; UIParent=w(); STANDARD_TEXT_FONT="x"
HAVE=true; PLAYED={}; STOPPED=0; PlaySoundFile=function(p,c) if not HAVE then return nil end PLAYED[#PLAYED+1]=p.."|"..c; return true,#PLAYED end; StopSound=function(h) STOPPED=STOPPED+1 end
AURA={}; C_UnitAuras={GetPlayerAuraBySpellID=function(id) return AURA[id] end}
DB={}; NT={GetDB=function() return DB end,Print=function(_,m) MSG=m end,EventDispatcher={CreateProxy=function() EV=w(); return EV end}}; NiniTools=NT
""")
U.execute('local f=assert(loadstring(...)); f("NiniTools", NT)', rd('Modules/Media/Lust.lua'))
U.execute('''L=NT.Lust; function ev(e) EV.onOnEvent(EV,e) end
AURA[57724]={expirationTime=NOW+300,duration=600}; ev("PLAYER_ENTERING_WORLD"); tick(NOW+1); r1=#PLAYED
AURA={}; ev("UNIT_AURA"); tick(NOW+1); AURA[80354]={expirationTime=NOW+600,duration=600}; T0=NOW; for i=1,5 do ev("UNIT_AURA") end; tick(NOW+.5); r2=#PLAYED; p2=PLAYED[1]
ev("UNIT_AURA"); tick(NOW+5); r3=#PLAYED; s3=FR.NiniToolsLustFrame._s; on3=L:Playing(); tick(T0+39); on4=L:Playing(); tick(T0+41); on5=L:Playing(); s5=FR.NiniToolsLustFrame._s; st5=STOPPED''')
check('2.20.0 블러드: 접속 때 남은 디버프로는 안 울림 · 새로 걸리면 한 번만 (효과음 채널)', U.eval('r1')==0 and U.eval('r2')==1 and U.eval('r3')==1 and U.eval('p2')=='Interface\\pedrolust\\pedrolust.mp3|SFX')
check('2.20.0 블러드: 그림 표시 · 걸린 지 40초에 음악과 그림 끝', U.eval('s3') is True and U.eval('on3') is True and U.eval('on4') is True and U.eval('on5') is False and U.eval('s5') is False and U.eval('st5')==1)
U.execute('''AURA={}; ev("UNIT_AURA"); tick(NOW+1); n0=#PLAYED; AURA[57723]={expirationTime=SECRET,duration=SECRET}; ev("UNIT_AURA"); tick(NOW+1); n1=#PLAYED; ev("UNIT_AURA"); tick(NOW+1); n2=#PLAYED
ev("PLAYER_DEAD"); dead=L:Playing(); AURA={[57724]=SECRET}; ev("UNIT_AURA"); tick(NOW+1); n3=#PLAYED''')
check('2.20.0 블러드: 시각이 비밀값이면 「없다가 생김」 으로 한 번 · 오라 자체가 비밀이면 조용 · 죽으면 멈춤', U.eval('n1-n0')==1 and U.eval('n2')==U.eval('n1') and U.eval('dead') is False and U.eval('n3')==U.eval('n2'))
U.execute('''AURA={}; ev("UNIT_AURA"); tick(NOW+1); HAVE=false; FR.NiniToolsLustFrame:Hide(); AURA[57724]={expirationTime=NOW+600,duration=600}; ev("UNIT_AURA"); tick(NOW+1); m1=tostring(L:Playing())..tostring(FR.NiniToolsLustFrame._s)..tostring(L.missing); L:Test(); m2=MSG~=nil
HAVE=true; AURA={}; ev("UNIT_AURA"); tick(NOW+1); L:SetEnabled(false); c=#PLAYED; AURA[57724]={expirationTime=NOW+600,duration=600}; ev("UNIT_AURA"); tick(NOW+1); off=#PLAYED==c; L:Test(); t1=L:Playing(); L:Test(); t2=L:Playing()''')
check('2.20.0 블러드: 파일이 없으면 그림도 안 띄움 · 안내 · 끄면 안 울림 · 미리보기는 다시 누르면 멈춤', U.eval('m1')=='falsefalsetrue' and U.eval('m2') is True and U.eval('off') is True and U.eval('t1') is True and U.eval('t2') is False)
_c=U.eval('{L.Coords(0)}'); _d=U.eval('{L.Coords(31)}'); _e=U.eval('{L.Coords(5)}')
check('2.20.0 블러드 그림: 32장 = 4열 8줄 192px', abs(_c[2]-190/1024)<1e-9 and abs(_d[2]-766/1024)<1e-9 and abs(_d[4]-1534/2048)<1e-9 and abs(_e[1]-194/1024)<1e-9 and abs(_e[3]-194/2048)<1e-9)
check('2.20.0 블러드: 본섭만 · 음악/그림 파일은 안 들어 있음', 'Lust.lua' in rd('NiniTools.toc') and 'Lust.lua' not in rd('NiniTools_Camelot.toc') and not any('pedro' in f.lower() for _,_,fs in os.walk(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),'NiniTools')) for f in fs))

print('\n결과:', 'ALL OK' if not fails else f'{len(fails)} FAIL')
sys.exit(1 if fails else 0)
