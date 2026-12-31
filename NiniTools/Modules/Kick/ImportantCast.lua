local ADDON_NAME = ...
local RDE = _G.NiniKick or {}
_G.NiniKick = RDE

-- NiniKick · Important Cast visibility
--
-- Midnight-safe 원칙
--   * C_Spell.IsSpellImportant / notInterruptible 값은 secret일 수 있다.
--   * Lua if/비교로 읽지 않고 EvaluateColorValueFromBoolean -> indicator:SetAlpha로만 전달한다.
--   * 느낌표/점멸은 indicator의 자식이라 secret alpha를 그대로 상속한다.
--   * "내 차단/백업"은 NiniKick이 직접 계산한 non-secret 상태만 별도 자식 레이어에서 처리한다.

local indicators = {}
local frame = _G.NiniTools.EventDispatcher:CreateProxy("Kick.ImportantCast")
local castEventsRegistered = false
local animationDriver = CreateFrame("Frame")
local activeVisuals = {}
local activeVisualCount = 0
local testState = {token=0}   -- 2.6.2: /nini bang test 상태
local CAST_EVENTS = {
  "NAME_PLATE_UNIT_ADDED",
  "NAME_PLATE_UNIT_REMOVED",
  "UNIT_SPELLCAST_START",
  "UNIT_SPELLCAST_STOP",
  "UNIT_SPELLCAST_INTERRUPTED",
  "UNIT_SPELLCAST_CHANNEL_START",
  "UNIT_SPELLCAST_CHANNEL_STOP",
}

local ALERT_TEXTURE = "Interface\\AddOns\\NiniTools\\Media\\ImportantAlert_White.tga"
local NT = _G.NiniTools or {}

local function framePreset()
  return NT.IMPORTANT_CAST_STYLES and NT.IMPORTANT_CAST_STYLES.PREMIUM or {}
end

local function noSnap(tex)
  -- 2.5.5: 크기가 부드럽게 변하도록 픽셀 맞춤을 끈다 (없는 클라이언트는 그냥 넘어감)
  if tex.SetSnapToPixelGrid then pcall(tex.SetSnapToPixelGrid,tex,false) end
  if tex.SetTexelSnappingBias then pcall(tex.SetTexelSnappingBias,tex,0) end
end

local function isSecret(v)
  return type(issecretvalue)=="function" and issecretvalue(v)
end

local function db()
  return type(RogueDefensivesDB)=="table" and RogueDefensivesDB or nil
end

-- 2.6.2: 추종자 던전(난이도 205)에서도 「!」를 켤 수 있다 (설정 · 기본 켬).
-- 차단 순번 · 파티 쿨 추적 · 차단 음성은 지금처럼 쐐기에서만 돈다 (Core의 activeMythicPlus 그대로).
local FOLLOWER_DIFFICULTY=205
local function inFollowerDungeon()
  if type(GetInstanceInfo)~="function" then return false end
  local ok,_,instanceType,difficultyID=pcall(GetInstanceInfo)
  if not ok or isSecret(instanceType) or isSecret(difficultyID) then return false end
  return instanceType=="party" and tonumber(difficultyID)==FOLLOWER_DIFFICULTY
end
RDE.IsFollowerDungeon=inFollowerDungeon

-- 2.6.9: 레이드에서도 「!」를 켤 수 있다 (설정 · 기본 켬). 표시 기준은 쐐기와 같다 (게임이 「중요」로 표시한 시전 · secret 그대로).
-- 차단 순번 · 파티 쿨 추적 · 차단 음성은 지금처럼 쐐기에서만 돈다.
local function inRaidInstance()
  if type(GetInstanceInfo)~="function" then return false end
  local ok,_,instanceType=pcall(GetInstanceInfo)
  if not ok or isSecret(instanceType) then return false end
  return instanceType=="raid"
end
RDE.IsRaidInstance=inRaidInstance

local function enabled()
  local d=db()
  if not d or d.enabled==false or d.importantCastMarkerEnabled==false then return false end
  if type(RDE.IsActiveMythicPlus)=="function" and RDE.IsActiveMythicPlus() then return true end
  if d.importantCastFollowerEnabled~=false and inFollowerDungeon() then return true end
  return d.importantCastRaidEnabled~=false and inRaidInstance()
end

local function stylePreset()
  local d=db() or {}
  -- 2.6.0: 고급형을 새 기본으로. 예전 기본(DEFAULT)이던 사람은 한 번만 고급형으로 바꾼다 (설정에서 되돌릴 수 있음).
  if db() and (tonumber(d.importantCastStyleRev) or 0)<262 then
    -- 2.6.2: 예전 그림의 기본형(DEFAULT)은 없어졌다 → 새 기본형(PREMIUM). 펄스형·강조형은 이름 그대로 새 그림.
    if d.importantCastMarkerStyle==nil or d.importantCastMarkerStyle=="DEFAULT" then d.importantCastMarkerStyle="PREMIUM" end
    d.importantCastStyleRev=262
  end
  local preset
  if type(NT.GetImportantCastStyle)=="function" then
    preset=NT:GetImportantCastStyle(d.importantCastMarkerStyle,d.importantCastMarkerShape,d.importantCastRim~=false)
  end
  preset=preset or framePreset()
  return preset, math.max(.70,math.min(1.40,tonumber(d.importantCastMarkerScale) or 1))
end

-- 2.6.3: 위치는 「체력바 위 가운데」 하나를 기준으로, 설정의 X · Y 막대로 옮긴다.
-- (2.6.1~2.6.2의 머리 위 · 이름 위 · 체력바 위 · 왼쪽 · 오른쪽 · 아래 고르기는 없앰)
local OFFSET_X_MIN,OFFSET_X_MAX=-200,200
local OFFSET_Y_MIN,OFFSET_Y_MAX=-80,160
RDE.IMPORTANT_CAST_OFFSET_RANGE={xMin=OFFSET_X_MIN,xMax=OFFSET_X_MAX,yMin=OFFSET_Y_MIN,yMax=OFFSET_Y_MAX}

local function clampOffset(v,lo,hi)
  v=math.floor((tonumber(v) or 0)+.5)
  if v<lo then return lo elseif v>hi then return hi end
  return v
end

-- 예전 위치를 쓰던 사람은 한 번만 비슷한 X · Y로 옮겨 준다. 머리 위 · 이름 위 · 체력바 위는 새 기준(0, 0)으로.
local function migratePosition(d)
  if not d or (tonumber(d.importantCastPosRev) or 0)>=263 then return end
  if d.importantCastOffsetX==nil and d.importantCastOffsetY==nil then
    local key=d.importantCastMarkerPosition
    local x,y=0,0
    if key=="LEFT" then x,y=-130,-24
    elseif key=="RIGHT" then x,y=130,-24
    elseif key=="BELOW" then x,y=0,-62 end
    d.importantCastOffsetX,d.importantCastOffsetY=x,y
  end
  d.importantCastPosRev=263
end
RDE.ImportantCastMigratePosition=function() migratePosition(db()) end

local function markerOffsets()
  local d=db() or {}
  migratePosition(db())
  return clampOffset(d.importantCastOffsetX,OFFSET_X_MIN,OFFSET_X_MAX), clampOffset(d.importantCastOffsetY,OFFSET_Y_MIN,OFFSET_Y_MAX)
end

local function deactivateVisual(ind)
  if not ind or not ind.visual then return end
  if ind.visualActive then
    ind.visualActive=false
    if activeVisuals[ind] then
      activeVisuals[ind]=nil
      activeVisualCount=math.max(0,activeVisualCount-1)
    end
  end
  ind.visual:Hide()
  if activeVisualCount==0 then animationDriver:SetScript("OnUpdate",nil) end
end

local function visualTick(ind,now)
  local visual=ind.visual
  if not visual then return end
  local preset=ind.stylePreset or framePreset()
  local fading=(ind.effectMode=="finish") and (now-(ind.finishAt or now)) or nil
  local f=NT.ImportantCastFrame and NT:ImportantCastFrame(preset,now,now-(ind.effectStartedAt or (now-1)),fading)
  if not f then return end
  local iconBase=ind.iconBase or 68
  local glowBase=ind.glowBase or 96
  ind.tex:SetSize(iconBase*f.iconScale,iconBase*f.iconScale)
  ind.tex:SetVertexColor(f.r,f.g,f.b,1)
  if ind.gloss and ind.gloss:IsShown() then ind.gloss:SetSize(iconBase*f.iconScale,iconBase*f.iconScale) end
  ind.tex:SetAlpha(f.iconAlpha)
  if ind.glow then
    if f.glowAlpha>0.01 then
      ind.glow:SetSize(glowBase*f.glowScale,glowBase*f.glowScale)
      ind.glow:SetVertexColor(f.gr or f.r,f.gg or f.g,f.gb or f.b,1)
      ind.glow:SetAlpha(f.glowAlpha)
      ind.glow:Show()
    else
      ind.glow:Hide()
    end
  end
  if ind.mine and ind.mine:IsShown() then
    -- 내 담당 강조는 같은 크기로 겹쳐서 아이콘 자체를 밝게 한다 (두 번째 느낌표처럼 안 보이게)
    ind.mine:SetSize(iconBase*f.iconScale,iconBase*f.iconScale)
  end
  if ind.ring then
    if f.ringScale and f.ringAlpha>0.01 then
      ind.ring:SetSize(iconBase*f.ringScale,iconBase*f.ringScale)
      ind.ring:SetVertexColor(f.r,f.g,f.b,1)
      ind.ring:SetAlpha(f.ringAlpha)
      ind.ring:Show()
    else
      ind.ring:Hide()
    end
  end
  visual:SetAlpha(f.alpha)
  if f.done then
    ind:SetAlpha(0)
    ind.effectMode="main"
    visual:SetAlpha(1)
    ind.deactivateNow=true
  end
end

local function animationOnUpdate()
  if activeVisualCount<=0 then
    animationDriver:SetScript("OnUpdate",nil)
    return
  end
  local now=GetTime()
  local finished
  for ind in pairs(activeVisuals) do
    visualTick(ind,now)
    if ind.deactivateNow then
      finished=finished or {}
      finished[#finished+1]=ind
    end
  end
  if finished then
    for _,ind in ipairs(finished) do
      ind.deactivateNow=nil
      deactivateVisual(ind)
    end
  end
end

local function activateVisual(ind)
  if not ind or not ind.visual then return end
  if not ind.visualActive then
    ind.visualActive=true
    activeVisuals[ind]=true
    activeVisualCount=activeVisualCount+1
  end
  ind.visual:Show()
  if activeVisualCount>0 and not animationDriver:GetScript("OnUpdate") then
    animationDriver:SetScript("OnUpdate",animationOnUpdate)
  end
end

-- 2.6.2: 왼쪽 · 오른쪽은 이름표 애드온의 실제 체력바 옆에 붙인다.
-- Ellesmere(220px) · Plater 등은 체력바가 우리 틀(118px)보다 넓어서, 틀 기준으로 붙이면 막대 안쪽에 겹쳐 보였다.
-- 이름표 안의 보이는 StatusBar 중 가장 넓은 것(같으면 위쪽 = 체력바)을 찾는다. 못 찾으면 예전 위치.
local function safeCall(obj,method,...)
  if not obj then return nil end
  local fn=obj[method]
  if type(fn)~="function" then return nil end
  local ok,v=pcall(fn,obj,...)
  if not ok or isSecret(v) then return nil end
  return v
end

local function findHealthBar(plate,skip)
  if not plate then return nil end
  local best,bestW,bestTop
  local function visit(f,depth)
    if depth>4 or f==skip then return end
    local okC,kids=pcall(function() return {f:GetChildren()} end)
    if not okC or type(kids)~="table" then return end
    for _,c in ipairs(kids) do
      if c~=skip and safeCall(c,"IsShown")==true then
        if safeCall(c,"GetObjectType")=="StatusBar" then
          local w=tonumber(safeCall(c,"GetWidth")) or 0
          local top=tonumber(safeCall(c,"GetTop")) or 0
          if w>=40 and w<=500 then
            if not best or w>bestW+2 or (math.abs(w-bestW)<=2 and top>bestTop) then
              best,bestW,bestTop=c,w,top
            end
          end
        end
        visit(c,depth+1)
      end
    end
  end
  visit(plate,1)
  return best
end

-- 2.7.1: EllesmereUI 이름표는 체력바를 직접 알려 준다 (EUI 차단 추적기와 같은 방법).
-- 이름표 텍스처 · 크기가 바뀌어도 「!」가 체력바 위에 그대로 붙는다. EUI가 없거나 못 찾으면 nil → 예전 방식.
local function euiHealthBar(unit)
  if type(unit)~="string" then return nil end
  local eui=_G.EllesmereUI
  local reg=type(eui)=="table" and eui._ModuleNS
  local np=type(reg)=="table" and reg.EllesmereUINameplates
  local plates=type(np)=="table" and np.plates
  local plate=type(plates)=="table" and plates[unit]
  local bar=type(plate)=="table" and plate.health
  if type(bar)=="table" and safeCall(bar,"IsShown")==true then return bar end
  return nil
end

-- 2.8.24: 격노 아이콘(EnrageShiv)이 「!」와 같은 체력바 · 같은 X · Y 기준을 쓰게 내보냄
RDE.ImportantCastHealthBar=function(unit,plate)
  return euiHealthBar(unit) or findHealthBar(plate)
end
RDE.ImportantCastOffsets=function() return markerOffsets() end

local function anchorVisual(ind)
  if not ind or not ind.visual then return end
  local iconSize=ind.iconBase or 68
  local visual=ind.visual
  local ox,oy=markerOffsets()
  visual:ClearAllPoints()
  local bar=euiHealthBar(ind.unit)
  if bar then
    ind.barRef=bar
  else
    bar=ind.barRef
    if not bar or safeCall(bar,"IsShown")~=true then
      bar=findHealthBar(ind.plate,ind)
      ind.barRef=bar
    end
  end
  if bar then
    -- 그림 아래 여백(점 아래 14%)만큼 내려서, X·Y가 0이면 느낌표 점이 체력바 윗변에 딱 닿게
    local pad=tonumber((ind.stylePreset or {}).bottomPad) or 0.13   -- 2.6.6: 그림마다 아래 빈칸이 다름
    if pcall(visual.SetPoint,visual,"BOTTOM",bar,"TOP",ox,oy-iconSize*pad) then return end
    visual:ClearAllPoints()
  end
  visual:SetPoint("BOTTOM",ind,"TOP",ox,oy-28)   -- 체력바를 못 찾는 이름표: 예전 「체력바 위」 자리 기준
end

RDE.RefreshImportantCastAnchor=function()
  for _,ind in pairs(indicators) do anchorVisual(ind) end
end

local function applyVisualStyle(ind)
  if not ind or not ind.visual then return end
  local preset,scale=stylePreset()
  ind.stylePreset=preset
  ind.markerScale=scale
  local iconSize=(tonumber(preset.iconSize) or 68)*scale
  local glowSize=iconSize   -- 2.6.6 흰 테두리는 글자와 같은 칸
  ind.iconBase=iconSize
  ind.glowBase=glowSize
  -- 바깥 틀은 크기 고정 · 그림은 가운데 기준으로만 커지고 작아진다 (위치가 흔들리지 않음)
  ind.visual:SetSize(iconSize,iconSize)
  ind.visual:SetScale(1)
  ind.barRef=nil
  anchorVisual(ind)
  local texPath=preset.texture or ALERT_TEXTURE
  for _,key in ipairs({"tex","ring"}) do
    local tex=ind[key]
    if tex and tex.SetTexture then tex:SetTexture(texPath) end
  end
  if ind.glow then
    -- 2.6.6: 흰 테두리 그림 (흰색 그대로 · 끄면 숨김)
    if preset.rim then ind.glow:SetTexture(preset.rim); ind.glow:SetBlendMode("BLEND"); ind.glow:SetAlpha(0); ind.glow:Show()
    else ind.glow:Hide() end
  end
  if ind.mine and ind.mine.tex then ind.mine.tex:SetTexture(texPath) end
  if ind.gloss then
    if preset.gloss then
      ind.gloss:SetTexture(preset.gloss)
      ind.gloss:ClearAllPoints()
      ind.gloss:SetPoint("CENTER",ind.visual,"CENTER",0,0)
      ind.gloss:SetSize(iconSize,iconSize)
      ind.gloss:Show()
    else
      ind.gloss:Hide()
    end
  end
  for _,tex in ipairs({ind.tex,ind.glow,ind.ring}) do
    if tex then
      tex:ClearAllPoints()
      tex:SetPoint("CENTER",ind.visual,"CENTER",0,0)
    end
  end
  if ind.tex then ind.tex:SetSize(iconSize,iconSize) end
  if ind.glow then ind.glow:SetSize(glowSize,glowSize) end
  if ind.ring then ind.ring:SetSize(iconSize,iconSize); ind.ring:Hide() end
  if ind.mine then ind.mine:SetSize(iconSize,iconSize) end
end

local function hostileUnit(unit)
  if type(UnitCanAttack)~="function" then return false end
  local ok,value=pcall(UnitCanAttack,"player",unit)
  if not ok or isSecret(value) then return false end
  return value==true
end

local function makePulse(region,lowAlpha,highAlpha,duration)
  region:SetAlpha(lowAlpha)
  local pulse=region:CreateAnimationGroup()
  local up=pulse:CreateAnimation("Alpha")
  up:SetFromAlpha(lowAlpha)
  up:SetToAlpha(highAlpha)
  up:SetDuration(duration)
  up:SetSmoothing("IN_OUT")
  up:SetOrder(1)
  local down=pulse:CreateAnimation("Alpha")
  down:SetFromAlpha(highAlpha)
  down:SetToAlpha(lowAlpha)
  down:SetDuration(duration)
  down:SetSmoothing("IN_OUT")
  down:SetOrder(2)
  pulse:SetLooping("REPEAT")
  pulse:Play()
  return pulse
end

local function getIndicator(nameplate)
  local ind=indicators[nameplate]
  if ind then return ind end

  -- 기존 V가 있던 위치를 그대로 사용한다. 중요 여부는 이 부모 alpha만 secret-safe로 바뀐다.
  ind=CreateFrame("Frame",nil,nameplate)
  ind:SetFrameStrata("TOOLTIP")
  ind:SetFrameLevel(math.max((nameplate.GetFrameLevel and nameplate:GetFrameLevel() or 0)+20,100))
  ind:SetSize(118,52)
  ind:SetPoint("CENTER",nameplate,"CENTER",0,0)
  ind:SetAlpha(0)

  -- RC9: dark-red/fast-scale pulse -> bright scarlet/orange breathing glow.
  -- Default style stays steady; the optional pulse preset can add a small scale pulse.
  local visual=CreateFrame("Frame",nil,ind)
  visual:SetSize(68,68)
  visual:SetPoint("BOTTOM",ind,"TOP",0,-4)
  visual:SetAlpha(1)
  visual:SetScale(1)
  visual:Hide()

  -- 퍼지는 파동 고리 (강조형만 보임): 아이콘 복사본이 커지며 사라진다.
  local ring=visual:CreateTexture(nil,"BACKGROUND")
  ring:SetTexture(ALERT_TEXTURE)
  ring:SetPoint("CENTER",visual,"CENTER",0,0)
  ring:SetSize(68,68)
  ring:SetBlendMode("ADD")
  ring:Hide()
  noSnap(ring)

  -- Slightly enlarged additive copy behind the icon: visible glowing edge/halo.
  local glow=visual:CreateTexture(nil,"ARTWORK")
  glow:SetTexture(ALERT_TEXTURE)
  glow:SetPoint("CENTER",visual,"CENTER",0,0)
  glow:SetSize(96,96)
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(1,0.12,0.04,1)
  glow:SetAlpha(0.30)
  noSnap(glow)

  local tex=visual:CreateTexture(nil,"OVERLAY")
  tex:SetTexture(ALERT_TEXTURE)
  tex:SetPoint("CENTER",visual,"CENTER",0,0)
  tex:SetSize(68,68)
  tex:SetBlendMode("BLEND")
  tex:SetVertexColor(1,0.12,0.04,1)
  noSnap(tex)

  -- 2.6.1: 고급형 흰 광택 (색을 입히지 않고 느낌표 위에 덮음)
  local gloss=visual:CreateTexture(nil,"OVERLAY",nil,7)
  gloss:SetPoint("CENTER",visual,"CENTER",0,0)
  gloss:SetSize(68,68)
  gloss:SetBlendMode("BLEND")
  gloss:Hide()
  noSnap(gloss)

  ind.visual=visual
  ind.plate=nameplate
  ind.gloss=gloss
  ind.tex=tex
  ind.glow=glow
  ind.ring=ring
  ind.effectMode="main"
  ind.effectStartedAt=GetTime()
  ind.effectToken=0
  ind.visualActive=false

  -- 내 담당/백업 레이어는 기존 기능을 유지한다.
  -- 메인 느낌표의 밝은 주홍↔주황 + 외곽광 위에 담당 여부만 추가 강조한다.
  local mine=CreateFrame("Frame",nil,ind)
  mine:SetSize(74,74)
  mine:SetPoint("CENTER",visual,"CENTER",0,0)
  mine:Hide()

  local mineTex=mine:CreateTexture(nil,"OVERLAY")
  mineTex:SetTexture(ALERT_TEXTURE)
  mineTex:SetAllPoints()
  mineTex:SetBlendMode("ADD")
  mineTex:SetVertexColor(1,.88,.12,1)
  mine.tex=mineTex
  mine.pulse=makePulse(mineTex,.25,.95,.40)  -- 2.5.5: 내 담당 강조도 부드럽게 (예전 0.18초 깜빡임)

  ind.mine=mine
  applyVisualStyle(ind)
  indicators[nameplate]=ind
  return ind
end

local function startImportantEffect(ind)
  if not ind or not ind.visual then return end
  ind.effectToken=(ind.effectToken or 0)+1
  ind.effectMode="start"
  ind.effectStartedAt=GetTime()
  ind.finishAt=nil
  ind.deactivateNow=nil
  ind.visual:SetScale(1)
  ind.visual:SetAlpha(0)
  anchorVisual(ind)   -- 2.6.2: 이름표가 재사용되면 체력바 크기가 바뀔 수 있어 시전마다 다시 붙인다
  activateVisual(ind)
  visualTick(ind,GetTime())
end

local function finishImportantEffect(ind)
  if not ind or not ind.visual then return end
  ind.effectToken=(ind.effectToken or 0)+1
  local token=ind.effectToken
  if ind.mine then ind.mine:Hide() end
  if not ind.visualActive then
    ind:SetAlpha(0)
    return
  end

  -- 2.5.5: 0.18초 동안 부드럽게 사라진 뒤 애니메이션 목록에서 빠진다 (visualTick이 처리)
  if ind.effectMode~="finish" then
    ind.effectMode="finish"
    ind.finishAt=GetTime()
  end
  local _=token
end

local function updateAssignmentOverlay(unit,ind)
  if not ind or not ind.mine then return end
  local fn=RDE.GetInterruptVisualState
  if type(fn)~="function" then ind.mine:Hide(); return end

  local ok,active,assigned,backup=pcall(fn,unit)
  if not ok or active~=true or (assigned~=true and backup~=true) then
    ind.mine:Hide()
    return
  end

  if backup==true then
    ind.mine.tex:SetVertexColor(1,.16,.72,1)
  else
    ind.mine.tex:SetVertexColor(1,.88,.12,1)
  end
  ind.mine:Show()
end

local function hideForUnit(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
  local ok,plate=pcall(C_NamePlate.GetNamePlateForUnit,unit)
  if ok and plate and indicators[plate] then
    local ind=indicators[plate]
    ind.effectToken=(ind.effectToken or 0)+1
    ind:SetAlpha(0)
    if ind.mine then ind.mine:Hide() end
    ind.effectMode="main"
    ind.visual:SetAlpha(1)
    ind.visual:SetScale(1)
    deactivateVisual(ind)
  end
end

local function finishForUnit(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
  local ok,plate=pcall(C_NamePlate.GetNamePlateForUnit,unit)
  if ok and plate and indicators[plate] then
    finishImportantEffect(indicators[plate])
  end
end

local function applySourceAlpha(unit,indicator,channel)
  if not (C_Spell and type(C_Spell.IsSpellImportant)=="function") then return false end
  if not (C_CurveUtil and type(C_CurveUtil.EvaluateColorValueFromBoolean)=="function") then return false end

  local values
  local notInterruptible,spellID
  if channel then
    if type(UnitChannelInfo)~="function" then return false end
    values={pcall(UnitChannelInfo,unit)}
    if values[1]~=true then return false end
    -- pcall success is [1]; UnitChannelInfo notInterruptible=[7], spellID=[8]
    notInterruptible=values[8]
    spellID=values[9]
  else
    if type(UnitCastingInfo)~="function" then return false end
    values={pcall(UnitCastingInfo,unit)}
    if values[1]~=true then return false end
    -- pcall success is [1]; UnitCastingInfo notInterruptible=[8], spellID=[9]
    notInterruptible=values[9]
    spellID=values[10]
  end

  -- spellID / isImportant / notInterruptible는 secret일 수 있다.
  -- 검사/비교하지 않고 secret-safe API 체인으로만 SetAlpha까지 전달한다.
  local okImp,isImportant=pcall(C_Spell.IsSpellImportant,spellID)
  if not okImp then return false end
  local okA,importantAlpha=pcall(C_CurveUtil.EvaluateColorValueFromBoolean,isImportant,1,0)
  if not okA then return false end
  local okF,finalAlpha=pcall(C_CurveUtil.EvaluateColorValueFromBoolean,notInterruptible,0,importantAlpha)
  if not okF then return false end
  return pcall(indicator.SetAlpha,indicator,finalAlpha) and true or false
end

local function updateDisplay(unit,preferChannel,restartEffect)
  if type(unit)~="string" or not unit:match("^nameplate%d+$") then return end
  if not enabled() or not UnitAffectingCombat("player") or not hostileUnit(unit) then
    hideForUnit(unit)
    return
  end
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
  local ok,plate=pcall(C_NamePlate.GetNamePlateForUnit,unit)
  if not ok or not plate then return end
  local ind=getIndicator(plate)
  if ind.unit~=unit then ind.unit=unit; ind.barRef=nil end   -- 2.7.1: EUI 이름표 체력바를 찾으려고 유닛 토큰 기억
  ind:SetAlpha(0)

  -- START 자체는 공개 이벤트다. 중요 여부는 계속 secret-safe alpha 체인만 결정한다.
  -- 따라서 START 때만 애니메이션 드라이버에 올리고, 실제 표시 여부는 부모 alpha에 맡긴다.
  if restartEffect==true then startImportantEffect(ind) end
  updateAssignmentOverlay(unit,ind)

  local handled=false
  -- START 이벤트 종류를 알면 해당 API를 먼저 사용한다. NAME_PLATE_UNIT_ADDED처럼
  -- 종류를 모를 때는 cast -> channel 순으로 시도한다. 성공 여부는 pcall 결과뿐이라 secret 분기가 아니다.
  if preferChannel==true then
    handled=applySourceAlpha(unit,ind,true)
    if not handled then handled=applySourceAlpha(unit,ind,false) end
  else
    handled=applySourceAlpha(unit,ind,false)
    if not handled then handled=applySourceAlpha(unit,ind,true) end
  end

  if handled then
    if restartEffect~=true and not ind.visualActive then
      ind.effectMode="main"
      ind.effectStartedAt=GetTime()-1   -- 시전 도중 보인 이름표는 튀어나오는 연출 없이
      ind.finishAt=nil
      ind.visual:SetAlpha(1)
      ind.visual:SetScale(1)
      activateVisual(ind)
    end
  elseif restartEffect~=true then
    -- START 직후 API 갱신 지연은 다음 프레임 재시도가 처리한다.
    -- 그 뒤에도 cast source가 없으면 CPU를 쓰지 않도록 즉시 드라이버에서 내린다.
    if ind.mine then ind.mine:Hide() end
    ind:SetAlpha(0)
    deactivateVisual(ind)
  end
end

local function hideAll()
  for _,ind in pairs(indicators) do
    if ind and ind~=testState.ind then
      ind.effectToken=(ind.effectToken or 0)+1
      ind:SetAlpha(0)
      if ind.mine then ind.mine:Hide() end
      ind.effectMode="main"
      if ind.visual then
        ind.visual:SetAlpha(1)
        ind.visual:SetScale(1)
      end
      deactivateVisual(ind)
    end
  end
end

local function refreshAll()
  if not enabled() then hideAll(); return end
  for i=1,40 do
    local unit="nameplate"..i
    local ok,exists=pcall(UnitExists,unit)
    if ok and exists==true then updateDisplay(unit,nil) end
  end
end

local function setCastEvents(flag)
  flag=flag and true or false
  if flag==castEventsRegistered then return end
  castEventsRegistered=flag
  for _,event in ipairs(CAST_EVENTS) do
    if flag then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
  end
  if not flag then hideAll() end
end

-- 2.18.2: 음성은 「!」 그림과 따로 켜고 끈다 (그림은 Frogv 같은 다른 애드온으로 보고 음성만 쓰는 경우)
local function voiceWanted()
  local d=db()
  if not d or d.enabled==false or not d.interruptEnabled or d.kickImportantNoFocus==false then return false end
  if type(RDE.IsActiveMythicPlus)=="function" and RDE.IsActiveMythicPlus() then return true end
  return inFollowerDungeon()
end
RDE.ImportantVoiceWanted=voiceWanted

local function syncListening()
  setCastEvents(enabled() or voiceWanted())
  if castEventsRegistered then refreshAll() end
end

-- 디버그 요약: 중요 여부가 비밀값이라 어느 시전을 말했는지는 모르지만, TTS 가 실제로 재생됐는지는 게임 이벤트로 알 수 있다.
--   (우리가 부른 직후 1.5초 안에 시작해서 0.2초 넘게 이어진 재생만 셈 · 다른 애드온 TTS 가 겹치면 조금 섞일 수 있음)
local voiceStats={}
local utterances={}
local function countVoice(key) voiceStats[key]=(voiceStats[key] or 0)+1 end
local function onTTS(event,utteranceID)
  if event=="VOICE_CHAT_TTS_PLAYBACK_STARTED" then
    if utteranceID and GetTime()-(RDE.lastVoiceAt or -99)<=1.5 then utterances[utteranceID]=GetTime() end
  elseif event=="VOICE_CHAT_TTS_PLAYBACK_FINISHED" then
    local t=utteranceID and utterances[utteranceID]
    if t then utterances[utteranceID]=nil; if GetTime()-t>=.2 then countVoice("spoken") end end
  elseif event=="VOICE_CHAT_TTS_PLAYBACK_FAILED" then
    if GetTime()-(RDE.lastVoiceAt or -99)<=1.5 then countVoice("ttsFailed") end
  end
end
local function voiceSummary()
  local s=voiceStats
  voiceStats={}
  local bad=(s["voice-failed"] or 0)+(s["voice-unavailable"] or 0)+(s.api or 0)+(s.ttsFailed or 0)
  local total=0
  for _,n in pairs(s) do total=total+n end
  if total==0 then return nil end
  return string.format("「!」 음성 요약: 몹 시전 %d번 확인 · 실제로 말함 %d · 내 차단 쿨 %d · 주시 중 %d · 실패 %d",
    s.voice or 0,(s.spoken or 0)+(s.sound or 0),s.cooldown or 0,s.focus or 0,bad)
end
RDE.ImportantVoiceSummary=voiceSummary
RDE.ImportantVoiceOnTTS=onTTS

-- 2.18.2: 맡은 주시가 없을 때 「!」 시전을 음성으로도 알림. 시전 시작에만 한 번 (쐐기 · 추종자 던전)
-- 같은 시전인지는 시작/끝 이벤트마다 올리는 번호로만 안다 (주문 값은 비밀이라 비교 불가)
local castNo={}
local function markCast(unit)
  if type(unit)=="string" and unit:match("^nameplate%d+$") then castNo[unit]=(castNo[unit] or 0)+1 end
end
RDE.ImportantVoiceMarkCast=markCast
local VOICE_RETRY_WINDOW,VOICE_RETRY_MAX=3,4
local speakForUnit
function speakForUnit(unit,channel,try)
  if type(unit)~="string" or not unit:match("^nameplate%d+$") then return end
  if not voiceWanted() or not UnitAffectingCombat("player") or not hostileUnit(unit) then return end
  if type(RDE.SpeakImportantCast)~="function" then return end
  local ok,why=pcall(RDE.SpeakImportantCast,unit,channel)
  why=ok and tostring(why) or "api"
  if why=="off" then return end
  try=try or 0
  if why=="cooldown" and try<VOICE_RETRY_MAX then
    -- 시전 도중 내 차단이 돌아오면 그때 말한다
    local left=RDE.PlayerKickRemaining and RDE.PlayerKickRemaining()
    if left and left<=VOICE_RETRY_WINDOW then
      local no=castNo[unit]
      C_Timer.After(left+.05,function()
        if castNo[unit]==no then speakForUnit(unit,channel,try+1) end
      end)
    end
  end
  if why=="cooldown" and try>0 then return end
  countVoice(why)
  -- 시전마다 한 줄은 기록에만 · 대화창에는 전투가 끝날 때 한 줄 요약
  if why~="focus" and RDE.DebugLog then RDE.DebugLog("「!」 음성 · "..unit.." · "..why) end
end
RDE.SpeakForUnit=speakForUnit

-- 2.6.2: 확인용 테스트 (/nini bang test)
-- 쐐기 밖에서도 「!」를 몇 초 동안 띄운다. 대상 이름표가 있으면 거기에, 없으면 화면 가운데 가짜 이름표에.
-- 중요 여부를 secret 값으로 판단하지 않고 그냥 보이게 하는 것뿐이라 전투 판정과 상관없다.
-- 띄워 둔 동안 설정에서 위치 · 스타일 · 크기를 바꾸면 바로 반영된다.
local fakePlate

local function getFakePlate()
  if fakePlate then return fakePlate end
  local f=CreateFrame("Frame",nil,UIParent)
  f:SetSize(150,40)
  f:SetPoint("CENTER",UIParent,"CENTER",0,140)
  f:SetFrameStrata("HIGH")
  local name=f:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
  name:SetPoint("TOP",0,-2)
  name:SetText("테스트 몹 (니니툴)")
  name:SetTextColor(1,.82,.2,1)
  local bar=CreateFrame("StatusBar",nil,f)   -- 진짜 이름표처럼 StatusBar (왼쪽·오른쪽 위치 확인용)
  bar:SetPoint("BOTTOMLEFT",4,6); bar:SetPoint("BOTTOMRIGHT",-4,6); bar:SetHeight(12)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
  bar:SetStatusBarColor(.86,.08,.05,1)
  bar:SetMinMaxValues(0,1); bar:SetValue(1)
  local bg=f:CreateTexture(nil,"BACKGROUND")
  bg:SetPoint("TOPLEFT",bar,"TOPLEFT",-1,1); bg:SetPoint("BOTTOMRIGHT",bar,"BOTTOMRIGHT",1,-1)
  bg:SetColorTexture(0,0,0,.85)
  f:Hide()
  fakePlate=f
  return f
end

local function testTarget()
  if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
    local okE,exists=pcall(UnitExists,"target")
    if okE and exists==true then
      local ok,plate=pcall(C_NamePlate.GetNamePlateForUnit,"target")
      if ok and plate then return plate,"대상 이름표" end
    end
  end
  local f=getFakePlate()
  f:Show()
  return f,"화면 가운데 가짜 이름표"
end

local function stopTest()
  testState.token=testState.token+1
  local ind=testState.ind
  testState.ind=nil
  if ind then
    ind:SetAlpha(0)
    if ind.mine then ind.mine:Hide() end
    ind.effectMode="main"
    if ind.visual then ind.visual:SetAlpha(1); ind.visual:SetScale(1) end
    deactivateVisual(ind)
  end
  if fakePlate then fakePlate:Hide() end
end

local function runTest(seconds)
  stopTest()
  seconds=math.max(3,math.min(30,tonumber(seconds) or 10))
  local plate,where=testTarget()
  local realPlate=(plate~=fakePlate)
  local ind=getIndicator(plate)
  if realPlate then
    local tok=type(plate.namePlateUnitToken)=="string" and plate.namePlateUnitToken or nil   -- 2.7.1: EUI 이름표 체력바용
    if ind.unit~=tok then ind.unit=tok; ind.barRef=nil end
  end
  applyVisualStyle(ind)
  if ind.mine then ind.mine:Hide() end
  testState.ind=ind
  local token=testState.token
  local cycle=3.0
  local function loop(started)
    if testState.token~=token or testState.ind~=ind then return end
    if GetTime()-started>=seconds then stopTest(); return end
    if realPlate then
      -- 대상이 바뀌거나 이름표가 사라지면(다른 몹에 재사용될 수 있음) 바로 끈다
      local ok,cur=pcall(C_NamePlate.GetNamePlateForUnit,"target")
      if not ok or cur~=plate then stopTest(); return end
    end
    ind:SetAlpha(1)
    startImportantEffect(ind)
    C_Timer.After(cycle-0.45,function()
      if testState.token~=token then return end
      finishImportantEffect(ind)
    end)
    C_Timer.After(cycle,function() loop(started) end)
  end
  loop(GetTime())
  local preset=select(1,stylePreset())
  local ox,oy=markerOffsets()
  return where,(preset and preset.label or "기본형"),string.format("체력바 위 X %+d · Y %+d",ox,oy),seconds
end

RDE.ImportantCastTest=function(arg)
  arg=tostring(arg or ""):lower()
  if arg=="stop" or arg=="off" or arg=="끄기" then
    stopTest()
    return "테스트를 껐습니다."
  end
  local where,label,pos,secs=runTest(tonumber(arg))
  return string.format("「!」 테스트 %d초 · %s · %s · %s (띄워 둔 동안 설정을 바꾸면 바로 보입니다 · 끄기: /nini bang stop)",secs,where,label,pos)
end

RDE.ImportantCastStatus=function()
  local d=db() or {}
  local where
  if type(RDE.IsActiveMythicPlus)=="function" and RDE.IsActiveMythicPlus() then where="쐐기 진행 중 → 표시"
  elseif inFollowerDungeon() then where=(d.importantCastFollowerEnabled~=false) and "추종자 던전 → 표시" or "추종자 던전 → 설정에서 꺼 둠"
  elseif inRaidInstance() then where=(d.importantCastRaidEnabled~=false) and "레이드 → 표시" or "레이드 → 설정에서 꺼 둠"
  else where="쐐기·추종자 던전·레이드 밖 → 표시 안 함 (/nini bang test 로 모양만 확인)" end
  local preset=select(1,stylePreset())
  return string.format("중요몹 「!」 %s · %s · %s",(d.importantCastMarkerEnabled==false) and "꺼짐" or "켜짐",preset and preset.label or "기본형",where)
end

RDE.ImportantCastRefreshAll=syncListening
RDE.RefreshImportantCastStyle=function()
  for _,ind in pairs(indicators) do applyVisualStyle(ind) end
end

-- 필요한 상황에서만 고빈도 시전 이벤트를 듣는다.
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("CHALLENGE_MODE_START")
frame:RegisterEvent("CHALLENGE_MODE_COMPLETED")
for _,ev in ipairs({"VOICE_CHAT_TTS_PLAYBACK_STARTED","VOICE_CHAT_TTS_PLAYBACK_FINISHED","VOICE_CHAT_TTS_PLAYBACK_FAILED"}) do
  frame:RegisterEvent(ev)   -- 디버그 요약용
end
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")   -- 2.6.2: 추종자 던전 입장 확인 · 2.6.9: 레이드 입장 확인
frame:SetScript("OnEvent",function(_,event,unit)
  if event=="PLAYER_LOGIN" then
    local d=db()
    if d and d.importantCastMarkerEnabled==nil then d.importantCastMarkerEnabled=true end
    migratePosition(d)
    C_Timer.After(.2,syncListening)
    return
  elseif event=="PLAYER_ENTERING_WORLD" then
    hideAll()
    C_Timer.After(.5,syncListening)
    return
  elseif event=="ZONE_CHANGED_NEW_AREA" then
    C_Timer.After(.5,syncListening)
    return
  elseif event=="CHALLENGE_MODE_START" then
    C_Timer.After(.05,syncListening)
    return
  elseif event=="CHALLENGE_MODE_COMPLETED" then
    setCastEvents(false)
    return
  elseif event=="PLAYER_REGEN_ENABLED" then
    hideAll()
    C_Timer.After(1,function()   -- 마지막 음성이 끝나는 것까지 세고 요약
      local line=voiceSummary()
      if line and RDE.DebugPrint then RDE.DebugPrint(line) end
    end)
    return
  elseif event:find("^VOICE_CHAT_TTS_") then
    onTTS(event,unit)
    return
  elseif event=="PLAYER_REGEN_DISABLED" then
    if castEventsRegistered then C_Timer.After(.05,refreshAll) end
    return
  elseif event=="NAME_PLATE_UNIT_REMOVED" then
    markCast(unit)
    hideForUnit(unit)
    return
  elseif event=="UNIT_SPELLCAST_CHANNEL_START" then
    markCast(unit)
    updateDisplay(unit,true,true)
    C_Timer.After(0,function() updateDisplay(unit,true,false); speakForUnit(unit,true) end)
    return
  elseif event=="UNIT_SPELLCAST_START" then
    markCast(unit)
    updateDisplay(unit,false,true)
    -- Kick Core의 focus 상태가 같은 이벤트에서 먼저/나중에 갱신될 수 있으므로 다음 프레임에 한 번 더 담당 레이어만 맞춘다.
    C_Timer.After(0,function() updateDisplay(unit,false,false); speakForUnit(unit,false) end)
    return
  elseif event=="UNIT_SPELLCAST_STOP" or event=="UNIT_SPELLCAST_INTERRUPTED" or event=="UNIT_SPELLCAST_CHANNEL_STOP" then
    markCast(unit)
    finishForUnit(unit)
    return
  elseif event=="NAME_PLATE_UNIT_ADDED" then
    updateDisplay(unit,nil)
  end
end)
