local ADDON_NAME, NT = ...
if not NT then return end

local UI = {}
NT.UI = UI

UI.pages = {}
UI.navButtons = {}
-- 2.15.0: 좁은 설정창 · 세부 메뉴에 맞춰 내용 폭도 줄인다.
-- 2.15.0: 창 크기 조절 없앰 · 960×670 고정 (사용자 「크기조절은 필요없을것같아. 이 창 크기로 고정」 · 게임에서 본 962×669)
--         크기는 창 배율(65~150%)로만 바꾼다. 예전 저장값(windowWidth/Height)은 지우지 않고 안 씀.
UI.MIN_WIDTH = 960
UI.DEFAULT_WIDTH = 960
UI.DEFAULT_HEIGHT = 670
UI.SIDEBAR_WIDTH = 136   -- 2.15.0: 세부 메뉴 칸이 너무 넓다는 의견 → 160 → 136
UI.SIDEBAR_OFFSET = 148
UI.MIN_BODY_WIDTH = 928
UI.MIN_GROUP_BODY_WIDTH = 780   -- 최소 창 960 - 148 - 32
-- 2.3.0: five primary tabs only.  Maintenance lives behind the title-bar gear.
UI.pageOrder = {"HOME","GOLD","KICK","NSRT","QOL","MEDIA","CAL","CMD"}
-- 2.8.0: 포에버에는 차단 · NSRT · 달력 모듈이 없다.
if NT.FOREVER then UI.pageOrder = {"HOME","GOLD","QOL","MEDIA","CMD"} end
UI.pageNames = {
  HOME="홈",
  KICK="차단 & 쐐기",
  GOLD="골드 내역",
  NSRT="NSRT 개인 메모",
  MEDIA="사운드 & Navi",
  QOL="화면 & 편의",
  CAL="계정 달력",
  CMD="명령어",   -- 2.8.25
  TOOLS="설정 & 진단",
}
UI.pageHints = {
  HOME="지금 상태 한눈에 · 카드를 누르면 그 페이지로",
  KICK="차단 · 쐐기 자동화 · 중요몹 표시 · 생존기 · 전투 표시",
  GOLD="현재 보유 골드 · 기간별 수입/지출 · 최근 거래 내역",
  NSRT="Lorrgs 등에서 복사한 메모를 전문화별 NSRT 개인 메모로 전달",
  MEDIA="GTFO · 효과음 · CallMe · 마우스 Navi",
  QOL="그래픽 · 목적지 · 말풍선 · 던전 검색 · 미니맵",
  CAL="캐릭별 달력 초대 모아보기 · 날짜 메모 · 각 캐릭 접속할 때 자동 동기화",
  TOOLS="버전 · 연동 상태 · 유지관리",
  CMD="테스트 · 상태 · 디버그 명령을 버튼으로 · 외울 필요 없음 (결과는 채팅창)",
}
if NT.FOREVER then UI.pageHints.QOL = "목적지 · 전투 시간 · 파티 인사 · 주시 매크로 · 말풍선 · 미니맵" end   -- 2.8.1: 포에버에 없는 그래픽 · 던전 검색 제외

local function RGB(hex)
  hex=hex:gsub("#","")
  return tonumber(hex:sub(1,2),16)/255, tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5,6),16)/255
end

local function clamp(v,lo,hi)
  v=tonumber(v) or lo
  if v<lo then return lo end
  if v>hi then return hi end
  return v
end

local BRAND_GOLD={RGB("F4B23A")}
local BRAND_LIGHT={RGB("E9EDF2")}

local C = {
  bg={RGB("0A0D11")},
  sidebar={RGB("131A22")},
  panel={RGB("151C24")},
  panel2={RGB("202934")},
  border={RGB("35414E")},
  navText={RGB("CBD4DE")},
  text={0.94,0.97,1},
  muted={0.62,0.69,0.75},
  accent={
    (NT.ACCENT and NT.ACCENT[1]) or 0,
    (NT.ACCENT and NT.ACCENT[2]) or 207/255,
    (NT.ACCENT and NT.ACCENT[3]) or 1
  },
  good={0.35,0.9,0.55},
  warn={1,0.72,0.25},
  bad={1,0.35,0.35},
}
UI.C = C -- 2.5.8: 계정 달력 화면이 같은 색을 쓴다

function UI:ColorText(text, color)
  local r,g,b=color[1],color[2],color[3]
  return string.format("|cff%02x%02x%02x%s|r", r*255,g*255,b*255,tostring(text))
end

-- Radius is measured in UI units and does not stretch when a panel resizes.
-- Four antialiased corner masks plus straight strips work on both retail and Forever.
local ROUND_MEDIA="Interface\\AddOns\\NiniTools\\Media\\UI\\"
local function roundPieces(frame,radius,border,layer,level)
  local parts={}
  local function piece(point,other,x,y,w,h,corner,flipX,flipY)
    local t=frame:CreateTexture(nil,layer,nil,level)
    t:SetPoint(point,frame,point,x,y)
    if other then t:SetPoint(other[1],frame,other[1],other[2],other[3]) end
    if w then t:SetWidth(w) end; if h then t:SetHeight(h) end
    if corner then
      t:SetTexture(ROUND_MEDIA..(border and ("CornerBorder"..radius) or "CornerFill")..".tga")
      t:SetTexCoord(flipX and 1 or 0,flipX and 0 or 1,flipY and 1 or 0,flipY and 0 or 1)
    else t:SetTexture("Interface\\Buttons\\WHITE8x8") end
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    parts[#parts+1]=t
  end
  local r=radius
  piece("TOPLEFT",nil,0,0,r,r,true,false,false)
  piece("TOPRIGHT",nil,0,0,r,r,true,true,false)
  piece("BOTTOMLEFT",nil,0,0,r,r,true,false,true)
  piece("BOTTOMRIGHT",nil,0,0,r,r,true,true,true)
  piece("TOPLEFT",{"TOPRIGHT",-r,0},r,0,nil,border and 1 or r)
  piece("BOTTOMLEFT",{"BOTTOMRIGHT",-r,0},r,0,nil,border and 1 or r)
  if border then
    piece("TOPLEFT",{"BOTTOMLEFT",0,r},0,-r,1,nil)
    piece("TOPRIGHT",{"BOTTOMRIGHT",0,r},0,-r,1,nil)
  else
    piece("TOPLEFT",{"BOTTOMRIGHT",0,r},0,-r,nil,nil)
  end
  return parts
end
local function tintPieces(parts,r,g,b,a)
  for _,t in ipairs(parts) do t:SetVertexColor(r,g,b,a or 1) end
end
-- 2.16.1: 테두리 없는 둥근 바탕 (던전 기록 패널 카드 · 버튼 · 칸)
--   owner 에 텍스처를 만들고 anchor(없으면 owner) 모서리에 붙임 · topOnly = 위 두 모서리만 둥글게
--   돌려주는 표는 텍스처처럼 SetColorTexture · SetVertexColor · Show · Hide · SetShown 을 받음
function UI:RoundFill(owner,radius,topOnly,anchor,layer,level)
  anchor=anchor or owner; radius=radius or 4
  local parts={}
  local function piece(point,other,x,y,w,h,corner,flipX,flipY)
    local t=owner:CreateTexture(nil,layer or "BACKGROUND",nil,level or 0)
    t:SetPoint(point,anchor,point,x,y)
    if other then t:SetPoint(other[1],anchor,other[1],other[2],other[3]) end
    if w then t:SetWidth(w) end; if h then t:SetHeight(h) end
    if corner then
      t:SetTexture(ROUND_MEDIA.."CornerFill.tga")
      t:SetTexCoord(flipX and 1 or 0,flipX and 0 or 1,flipY and 1 or 0,flipY and 0 or 1)
    else t:SetTexture("Interface\\Buttons\\WHITE8x8") end
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    parts[#parts+1]=t
  end
  local r=radius
  piece("TOPLEFT",nil,0,0,r,r,true,false,false)
  piece("TOPRIGHT",nil,0,0,r,r,true,true,false)
  piece("TOPLEFT",{"TOPRIGHT",-r,0},r,0,nil,r)
  if topOnly then
    piece("TOPLEFT",{"BOTTOMRIGHT",0,0},0,-r,nil,nil)
  else
    piece("BOTTOMLEFT",nil,0,0,r,r,true,false,true)
    piece("BOTTOMRIGHT",nil,0,0,r,r,true,true,true)
    piece("BOTTOMLEFT",{"BOTTOMRIGHT",-r,0},r,0,nil,r)
    piece("TOPLEFT",{"BOTTOMRIGHT",0,r},0,-r,nil,nil)
  end
  local obj={parts=parts}
  function obj:SetColorTexture(r2,g,b,a) tintPieces(parts,r2,g,b,a) end
  obj.SetVertexColor=obj.SetColorTexture
  function obj:Show() for _,t in ipairs(parts) do t:Show() end end
  function obj:Hide() for _,t in ipairs(parts) do t:Hide() end end
  function obj:SetShown(v) if v then self:Show() else self:Hide() end end
  function obj:SetAllPoints() end
  function obj:SetDrawLayer(l,sub) for _,t in ipairs(parts) do t:SetDrawLayer(l,sub) end end
  return obj
end
function UI:Backdrop(frame,color,border,radius)
  if not frame.niniRound then
    radius=radius or 6
    frame:SetBackdrop(nil)
    frame.niniRound={fill=roundPieces(frame,radius,false,"BACKGROUND",-8),edge=roundPieces(frame,radius,true,"BORDER",-1),radius=radius}
    frame.SetBackdropColor=function(f,r,g,b,a)
      f.niniRound.bgColor={r,g,b,a or 1}; tintPieces(f.niniRound.fill,r,g,b,a)
    end
    frame.SetBackdropBorderColor=function(f,r,g,b,a)
      f.niniRound.edgeColor={r,g,b,a or 1}; tintPieces(f.niniRound.edge,r,g,b,a)
    end
    frame.GetBackdropColor=function(f) return unpack(f.niniRound.bgColor or {1,1,1,1}) end
    frame.GetBackdropBorderColor=function(f) return unpack(f.niniRound.edgeColor or {1,1,1,1}) end
  end
  frame:SetBackdropColor(color[1],color[2],color[3],.96)
  frame:SetBackdropBorderColor(border[1],border[2],border[3],.90)
end

function UI:GoldColor(amount)
  amount = tonumber(amount) or 0
  if amount > 0 then return C.good end
  if amount < 0 then return C.bad end
  return C.muted
end

-- 2.19.0: 좁은 목록용 · 10만 골드부터는 코퍼를 빼서 끝이 「35…」 로 안 잘리게 (정확한 금액은 툴팁)
function UI:MoneyShort(copper)
  local text=self:MoneyInline(copper,false)
  if math.abs(tonumber(copper) or 0)>=1000000000 then text=text:gsub(" %d+ |T[^|]*CopperIcon[^|]*|t$","") end
  return text
end

function UI:MoneyInline(copper, signed)
  copper = tonumber(copper) or 0
  local sign = ""
  if signed then
    sign = copper > 0 and "+" or (copper < 0 and "-" or "")
  end
  local g = math.floor(math.abs(copper) / 10000)
  local s = math.floor((math.abs(copper) % 10000) / 100)
  local c = math.floor(math.abs(copper) % 100)
  return string.format("%s%s |TInterface\\MoneyFrame\\UI-GoldIcon:13:13:0:0|t %d |TInterface\\MoneyFrame\\UI-SilverIcon:13:13:0:0|t %d |TInterface\\MoneyFrame\\UI-CopperIcon:13:13:0:0|t", sign, NT:Comma(g), s, c)
end

function UI:SingleLine(fs)
  if not fs then return fs end
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(false) end
  if fs.SetMaxLines then fs:SetMaxLines(1) end
  return fs
end

function UI:Font(parent, size, text, color)
  size = size <= 9 and 12 or (size <= 11 and 14 or (size <= 13 and 15 or size))
  local fs=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
  local path = NT:BodyFont()
  if not pcall(fs.SetFont,fs,path,size,"OUTLINE") then pcall(fs.SetFont,fs,STANDARD_TEXT_FONT,size,"OUTLINE") end
  fs:SetText(text or "")
  local c=color or C.text
  fs:SetTextColor(c[1],c[2],c[3],1)
  return fs
end

function UI:SetAccentColor(r,g,b)
  C.accent[1],C.accent[2],C.accent[3]=r or C.accent[1],g or C.accent[2],b or C.accent[3]
end

function UI:GearButton(parent, tooltipText, fn)
  local b=CreateFrame("Button",nil,parent)
  b:SetSize(30,30)

  local icon=b:CreateTexture(nil,"ARTWORK")
  icon:SetSize(24,24)
  icon:SetPoint("CENTER")
  -- Brand-only settings button: transparent button surface + round N icon.
  icon:SetTexture((NT.GetBrandRoundIcon and NT:GetBrandRoundIcon()) or NT:GetBrandIcon(true))
  icon:SetTexCoord(0,1,0,1)
  icon:SetVertexColor(1,1,1,1)
  icon:SetAlpha(.90)
  b.icon=icon

  b:SetScript("OnEnter",function(self)
    self.icon:SetAlpha(1)
    if tooltipText and GameTooltip then
      GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
      GameTooltip:AddLine(tooltipText,1,1,1)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave",function(self)
    self.icon:SetAlpha(.90)
    if GameTooltip then GameTooltip:Hide() end
  end)
  b:SetScript("OnClick",fn)
  return b
end

function UI:BuildSubNav(parent, items, defaultId)
  -- The page itself is the scroll child of NewPage().  Keep the sub-navigation
  -- on the viewport so it stays visible while the settings on the right move.
  -- This also avoids a second nested scrollbar for the kick page.
  local host=parent.viewport or parent
  local nav=CreateFrame("Frame",nil,host,"BackdropTemplate")
  nav:SetPoint("TOPLEFT",host,"TOPLEFT",8,-8)
  nav:SetPoint("BOTTOMLEFT",host,"BOTTOMLEFT",8,8)
  nav:SetWidth(158)
  self:Backdrop(nav,C.sidebar,C.border)
  nav:SetBackdropColor(C.sidebar[1],C.sidebar[2],C.sidebar[3],0.70)
  nav:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],0.55)
  if nav.SetFrameLevel then nav:SetFrameLevel(20) end
  -- Do not let wheel input over the fixed menu move the right-hand page.
  if nav.EnableMouseWheel then
    nav:EnableMouseWheel(true)
    nav:SetScript("OnMouseWheel",function() end)
  end
  parent.subNav=nav

  local body=CreateFrame("Frame",nil,parent)
  -- Anchor both body edges to the scroll child itself.  Using the fixed nav as
  -- a vertical anchor would pin the body's top while the page is scrolling.
  body:SetPoint("TOPLEFT",parent,"TOPLEFT",174,-8)
  body:SetPoint("BOTTOMRIGHT",-8,8)

  parent.subPages={}
  parent.subButtons={}
  parent.currentSub=nil

  local caption=self:Font(nav,8,"세부 설정",C.muted)
  caption:SetPoint("TOPLEFT",12,-13)

  for i,item in ipairs(items) do
    local id,label=item[1],item[2]
    local b=CreateFrame("Button",nil,nav)
    b:SetPoint("TOPLEFT",6,-34-(i-1)*38)
    b:SetSize(146,36)
    b.id=id

    b.bg=b:CreateTexture(nil,"BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],0)
    b.label=self:Font(b,10,label,C.muted)
    b.label:SetPoint("LEFT",13,0)

    b.bar=b:CreateTexture(nil,"ARTWORK")
    b.bar:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],1)
    b.bar:SetPoint("TOPLEFT",2,-7)
    b.bar:SetPoint("BOTTOMLEFT",2,7)
    b.bar:SetWidth(2)
    b.bar:Hide()

    b:SetScript("OnClick",function(self) parent:ShowSub(self.id) end)
    b:SetScript("OnEnter",function(self)
      if parent.currentSub~=self.id then
        self.bg:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],0.42)
        self.label:SetTextColor(C.text[1],C.text[2],C.text[3],1)
      end
    end)
    b:SetScript("OnLeave",function() parent:RefreshSubNav() end)
    parent.subButtons[id]=b

    local pg=CreateFrame("Frame",nil,body)
    pg:SetAllPoints()
    pg:Hide()
    parent.subPages[id]=pg
  end

  function parent:RefreshSubNav()
    for id,b in pairs(self.subButtons) do
      local active=id==self.currentSub
      b.bar:SetShown(active)
      if active then
        b.bg:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0.10)
        b.label:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1)
      else
        b.bg:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],0)
        b.label:SetTextColor(C.muted[1],C.muted[2],C.muted[3],1)
      end
    end
  end

  function parent:ShowSub(id)
    id=self.subPages[id] and id or defaultId or items[1][1]
    for sid,pg in pairs(self.subPages) do pg:SetShown(sid==id) end
    self.currentSub=id
    self.contentHeight=self.subHeights and self.subHeights[id]
    if self.Layout then self.Layout() end
    if self.ScrollToTop then self.ScrollToTop() end
    self:RefreshSubNav()
    local db=NT:GetDB()
  end

  return body,parent.subPages
end

-- 2.8.9: 작은 칸용 스크롤 (블리자드 기본 막대 대신 큰 창 오른쪽 막대와 같은 모양 · 가늘게).
-- 막대는 스크롤 칸 오른쪽 바깥 6px 에 붙는다. 내용이 짧으면 막대를 숨긴다.
function UI:ScrollArea(parent)
  local scroll=CreateFrame("ScrollFrame",nil,parent)
  scroll:EnableMouseWheel(true)
  local bar=CreateFrame("Slider",nil,scroll,"BackdropTemplate")
  bar:SetPoint("TOPLEFT",scroll,"TOPRIGHT",6,0)
  bar:SetPoint("BOTTOMLEFT",scroll,"BOTTOMRIGHT",6,0)
  bar:SetWidth(10)
  bar:SetOrientation("VERTICAL")
  self:Backdrop(bar,C.sidebar,C.border)
  bar:SetThumbTexture("Interface\\Buttons\\WHITE8x8")
  local thumb=bar:GetThumbTexture()
  if thumb then thumb:SetSize(8,32); thumb:SetVertexColor(C.muted[1],C.muted[2],C.muted[3],1) end
  bar:SetMinMaxValues(0,0); bar:SetValueStep(1); bar:SetValue(0)
  bar:Hide()
  scroll.niniBar=bar
  local syncing=false
  local function range()
    local child=scroll:GetScrollChild()
    local view=scroll:GetHeight() or 0
    local total=child and child:GetHeight() or 0
    return math.max(0,(tonumber(total) or 0)-(tonumber(view) or 0)),tonumber(view) or 0,tonumber(total) or 0
  end
  local function update()
    local maximum,view,total=range()
    bar:SetMinMaxValues(0,maximum)
    if thumb and total>0 and view>0 then thumb:SetHeight(clamp(view*view/total,18,math.max(18,view-4))) end
    local cur=clamp(scroll:GetVerticalScroll() or 0,0,maximum)
    syncing=true
    scroll:SetVerticalScroll(cur); bar:SetValue(cur)
    syncing=false
    bar:SetShown(maximum>0.5)
  end
  scroll.NiniUpdate=update
  bar:SetScript("OnValueChanged",function(_,value)
    if syncing then return end
    syncing=true; scroll:SetVerticalScroll(value or 0); syncing=false
  end)
  local function wheel(_,delta)
    local maximum=range()
    scroll:SetVerticalScroll(clamp((scroll:GetVerticalScroll() or 0)-delta*48,0,maximum))
  end
  scroll:SetScript("OnMouseWheel",wheel)
  bar:EnableMouseWheel(true)
  bar:SetScript("OnMouseWheel",function(_,delta) local h=scroll:GetScript("OnMouseWheel"); if h then h(scroll,delta) end end)
  scroll:SetScript("OnVerticalScroll",function(_,offset)
    if syncing then return end
    syncing=true; bar:SetValue(offset or 0); syncing=false
  end)
  scroll:SetScript("OnScrollRangeChanged",update)
  scroll:SetScript("OnSizeChanged",update)
  scroll:SetScript("OnShow",update)
  return scroll
end

-- 2.8.9: 니니툴 모양 체크 상자 (블리자드 기본 체크 버튼 대신)
function UI:CheckBox(parent,size)
  size=size or 16
  local b=CreateFrame("CheckButton",nil,parent,"BackdropTemplate")
  b:SetSize(size,size)
  self:Backdrop(b,C.panel2,C.border)
  local mark=b:CreateTexture(nil,"OVERLAY")
  mark:SetPoint("TOPLEFT",3,-3); mark:SetPoint("BOTTOMRIGHT",-3,3)
  mark:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],1)
  b:SetCheckedTexture(mark)
  b:SetScript("OnEnter",function(self) self:SetBackdropBorderColor(C.accent[1],C.accent[2],C.accent[3],0.95) end)
  b:SetScript("OnLeave",function(self) self:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],1) end)
  return b
end

function UI:Button(parent, text, width, height, fn)
  local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
  b:SetSize(width or 130,height or 30)
  self:Backdrop(b,C.panel2,C.border,4)
  b:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],0.72)
  b:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],0.82)

  b.label=self:Font(b,11,text,C.text)
  b.label:SetPoint("CENTER")
  b:SetWidth(math.max(width or 130,b.label:GetStringWidth()+24))

  b:SetScript("OnEnter",function(self)
    self:SetBackdropColor(C.panel2[1]+.02,C.panel2[2]+.02,C.panel2[3]+.02,0.95)
    self:SetBackdropBorderColor(C.accent[1],C.accent[2],C.accent[3],0.95)
    self.label:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1)
  end)
  b:SetScript("OnLeave",function(self)
    self:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],0.72)
    self:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],0.82)
    self.label:SetTextColor(C.text[1],C.text[2],C.text[3],1)
    if self.activeStyle then self:activeStyle() end   -- 2.19.0: 선택된 버튼은 마우스를 떼도 선택 색 유지
  end)
  b:SetScript("OnClick",fn)
  return b
end

function UI:Toggle(parent, label, key, getDB, onChanged, y)
  local row=CreateFrame("Button",nil,parent)
  row:SetPoint("TOPLEFT",18,y)
  row:SetPoint("TOPRIGHT",-18,y)
  row:SetHeight(38)

  row.hover=row:CreateTexture(nil,"BACKGROUND")
  row.hover:SetAllPoints()
  row.hover:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],0)
  row.hover:Hide()

  row.text=self:Font(row,11,label,C.text)
  row.text:SetPoint("LEFT",4,0)

  row.divider=row:CreateTexture(nil,"BORDER")
  row.divider:SetColorTexture(C.border[1],C.border[2],C.border[3],0.48)
  row.divider:SetPoint("BOTTOMLEFT",4,0)
  row.divider:SetPoint("BOTTOMRIGHT",-4,0)
  row.divider:SetHeight(1)

  -- Rounded Smart-Reminders-style pill switch.
  row.switch=CreateFrame("Frame",nil,row)
  row.switch:SetSize(42,20)
  row.switch:SetPoint("RIGHT",-4,0)

  row.trackMid=row.switch:CreateTexture(nil,"BACKGROUND")
  row.trackMid:SetTexture("Interface\\Buttons\\WHITE8x8")
  row.trackMid:SetSize(24,18)
  row.trackMid:SetPoint("CENTER")

  row.trackLeft=row.switch:CreateTexture(nil,"BACKGROUND")
  row.trackLeft:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
  row.trackLeft:SetSize(18,18)
  row.trackLeft:SetPoint("LEFT",0,0)

  row.trackRight=row.switch:CreateTexture(nil,"BACKGROUND")
  row.trackRight:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
  row.trackRight:SetSize(18,18)
  row.trackRight:SetPoint("RIGHT",0,0)

  row.knob=row.switch:CreateTexture(nil,"ARTWORK")
  row.knob:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
  row.knob:SetSize(14,14)

  row.SetTrackColor=function(self,r,g,b,a)
    self.trackMid:SetVertexColor(r,g,b,a)
    self.trackLeft:SetVertexColor(r,g,b,a)
    self.trackRight:SetVertexColor(r,g,b,a)
  end

  row.GetValue=function()
    local db=getDB and getDB()
    return db and db[key]~=false
  end

  -- 2.8.9: 흐리게(비활성) 할 때 스위치는 투명하게 하지 않는다.
  -- 알약(가운데 + 양끝 원)과 손잡이가 겹쳐 있어서 투명해지면 겹친 곳이 비쳐 원이 두 개처럼 보였다.
  -- → 글자만 투명하게 하고, 스위치는 불투명한 채 색만 바탕색 쪽으로 섞는다.
  local rawSetAlpha=row.SetAlpha
  row.SetAlpha=function(self,alpha)
    self.dim=clamp(tonumber(alpha) or 1,0,1)
    rawSetAlpha(self,1)
    self.text:SetAlpha(self.dim)
    self.divider:SetAlpha(self.dim)
    self:Refresh()
  end
  local function mix(c,k)   -- 바탕색(C.panel)과 섞기 · k=1 이면 원래 색
    local bg=C.panel
    return bg[1]+(c[1]-bg[1])*k,bg[2]+(c[2]-bg[2])*k,bg[3]+(c[3]-bg[3])*k
  end

  row.Refresh=function(self)
    local on=self.GetValue()
    local k=self.dim or 1
    self.knob:ClearAllPoints()
    if on then
      self.knob:SetPoint("RIGHT",-3,0)
      local r,g,b=mix(C.accent,k); self:SetTrackColor(r,g,b,1)
      r,g,b=mix({1,1,1},k); self.knob:SetVertexColor(r,g,b,1)
      self.text:SetTextColor(C.text[1],C.text[2],C.text[3],1)
    else
      self.knob:SetPoint("LEFT",3,0)
      local r,g,b=mix({C.muted[1]*.55,C.muted[2]*.55,C.muted[3]*.55},k); self:SetTrackColor(r,g,b,1)
      r,g,b=mix({.78,.81,.84},k); self.knob:SetVertexColor(r,g,b,1)
      self.text:SetTextColor(C.muted[1]+.22,C.muted[2]+.22,C.muted[3]+.22,1)
    end
  end

  row:SetScript("OnEnter",function(self)
    self.hover:Show()
    self.hover:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],0.46)
  end)
  row:SetScript("OnLeave",function(self) self.hover:Hide() end)

  row:SetScript("OnClick",function(self)
    local db=getDB and getDB()
    if not db then NT:Print("설정 DB가 아직 준비되지 않았습니다."); return end
    local nv=not (db[key]~=false)
    db[key]=nv
    if onChanged then onChanged(nv,db) end
    self:Refresh()
    UI:RefreshVisiblePage()
  end)
  row:Refresh()
  return row
end

-- 2.0.20: 예전 니니차단 창의 "− 값 +" 조절 행을 니니툴즈 스타일로 옮긴 것.
-- 2.0.23: 스크롤되는 선택 목록. 음원/보이스처럼 항목 수를 알 수 없을 때 쓴다.
-- getItems 는 {text=,value=,selected=} 배열을 돌려준다.
function UI:PickList(parent, y, height, rowCount, getItems, onPick, onPreview)
  local list=CreateFrame("Frame",nil,parent)
  list:SetPoint("TOPLEFT",18,y)
  list:SetPoint("TOPRIGHT",-18,y)
  list:SetHeight(height)
  list:EnableMouseWheel(true)
  list.offset=0
  list.rows={}

  for i=1,rowCount do
    local row=CreateFrame("Button",nil,list,"BackdropTemplate")
    row:SetPoint("TOPLEFT",0,-(i-1)*22)
    row:SetPoint("TOPRIGHT",0,-(i-1)*22)
    row:SetHeight(21)
    self:Backdrop(row,C.panel2,C.border)
    row:SetBackdropColor(0,0,0,0)
    row:SetBackdropBorderColor(0,0,0,0)
    row.label=self:Font(row,11,"",C.text)
    row.label:SetPoint("LEFT",6,0)
    row.label:SetPoint("RIGHT",-58,0)
    row.label:SetJustifyH("LEFT")
    local play=self:Button(row,"듣기",46,17,function()
      if row.itemValue~=nil and onPreview then onPreview(row.itemValue) end
    end)
    play:SetPoint("RIGHT",-4,0)
    row.play=play
    row:SetScript("OnClick",function(self)
      if self.itemValue==nil then return end
      onPick(self.itemValue)
      list:JumpToSelected()
      UI:RefreshVisiblePage()
    end)
    row:SetScript("OnEnter",function(self)
      if self.itemValue~=nil and not self.isSelected then
        self:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],0.75)
      end
    end)
    row:SetScript("OnLeave",function(self)
      if not self.isSelected then self:SetBackdropColor(0,0,0,0) end
    end)
    list.rows[i]=row
  end

  list.empty=self:Font(list,11,"",C.muted)
  list.empty:SetPoint("TOPLEFT",6,-4)
  list.empty:SetPoint("RIGHT",-6,0)
  list.empty:SetJustifyH("LEFT")

  list:SetScript("OnMouseWheel",function(self,delta)
    local total=self.total or 0
    self.offset=clamp(self.offset-delta*3,0,math.max(0,total-rowCount))
    self:Render(true)
  end)

  -- 2.0.25: 선택된 항목으로 스크롤을 맞추는 시점을 명확히 나눴다.
  -- · 목록을 처음 열 때, 또는 새 항목을 고를 때 → 그 위치로 자동으로 맞춘다.
  -- · 휠로 직접 스크롤할 때, 또는 그냥 다시 그릴 때 → 지금 스크롤 위치를 그대로 둔다.
  -- (이전에는 매번 다시 그릴 때마다 선택 위치로 되돌아가서, 휠을 굴려도
  --  화면이 그 자리에서 튕겨 나오는 것처럼 안 움직이는 문제가 있었다.)
  list.JumpToSelected=function(self)
    local items=getItems() or {}
    for i,it in ipairs(items) do
      if it.selected then
        self.offset=clamp(i-1-math.floor(rowCount/2),0,math.max(0,#items-rowCount))
        return
      end
    end
  end

  list.Render=function(self, keepScroll)
    local items=getItems() or {}
    self.total=#items
    if not keepScroll and not self.opened then self:JumpToSelected() end
    self.opened=true
    self.offset=clamp(self.offset,0,math.max(0,#items-rowCount))
    for i=1,rowCount do
      local row=self.rows[i]
      local it=items[self.offset+i]
      if it then
        row.itemValue=it.value
        row.isSelected=it.selected and true or false
        row.label:SetText(it.text or "")
        if it.selected then
          row:SetBackdropColor(C.accent[1]*.20,C.accent[2]*.20,C.accent[3]*.20,1)
          row:SetBackdropBorderColor(C.accent[1],C.accent[2],C.accent[3],0.85)
          row.label:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1)
        else
          row:SetBackdropColor(0,0,0,0)
          row:SetBackdropBorderColor(0,0,0,0)
          row.label:SetTextColor(C.text[1],C.text[2],C.text[3],1)
        end
        row:Show()
      else
        row.itemValue=nil
        row.isSelected=false
        row:Hide()
      end
    end
    self.empty:SetShown(#items==0)
    if #items==0 then self.empty:SetText("고를 수 있는 항목이 없습니다.") end
    return #items
  end

  list.Refresh=list.Render
  return list
end

function UI:AdjustRow(parent, label, y, getText, onStep)
  local row=CreateFrame("Frame",nil,parent)
  row:SetPoint("TOPLEFT",18,y)
  row:SetPoint("TOPRIGHT",-18,y)
  row:SetHeight(30)

  local name=self:Font(row,11,label,C.text)
  name:SetPoint("LEFT",4,0)

  local value=self:Font(row,11,"",C.accent)
  value:SetPoint("RIGHT",-96,0)
  value:SetJustifyH("RIGHT")
  row.value=value

  local minus=self:Button(row,"−",34,24,function() onStep(-1); UI:RefreshVisiblePage() end)
  minus:SetPoint("RIGHT",-48,0)
  local plus=self:Button(row,"+",34,24,function() onStep(1); UI:RefreshVisiblePage() end)
  plus:SetPoint("RIGHT",-4,0)

  row.Refresh=function(self) self.value:SetText(getText() or "") end
  return row
end

-- 2.3.0 RC2.1: proposal-parity slider row with draggable thumb.
function UI:SliderRow(parent, label, y, minValue, maxValue, step, getValue, onValue, formatValue, opts)
  local row=CreateFrame("Frame",nil,parent)
  row:SetPoint("TOPLEFT",18,y)
  row:SetPoint("TOPRIGHT",-18,y)
  row:SetHeight(34)

  local name=self:Font(row,11,label,C.text)
  name:SetPoint("LEFT",4,0)

  local value=self:Font(row,10,"",C.text)
  value:SetPoint("RIGHT",-4,0)
  value:SetWidth(58)
  value:SetJustifyH("RIGHT")
  row.value=value

  -- 2.6.3: opts.editable → 오른쪽 숫자를 직접 입력하는 칸 (Naowh Smart Reminders처럼). Enter로 적용.
  local box
  if type(opts)=="table" and opts.editable then
    value:Hide()
    local bg=CreateFrame("Frame",nil,row,"BackdropTemplate")
    bg:SetPoint("RIGHT",-4,0); bg:SetSize(58,24)
    self:Backdrop(bg,C.panel2,C.border)
    box=CreateFrame("EditBox",nil,bg)
    box:SetPoint("TOPLEFT",4,-2); box:SetPoint("BOTTOMRIGHT",-4,2)
    box:SetAutoFocus(false); box:SetFontObject(ChatFontNormal); box:SetJustifyH("CENTER"); box:SetMaxLetters(5)
    row.box=box
    value=bg   -- 슬라이더 오른쪽 끝을 입력 칸에 맞춘다
  end

  -- Use Blizzard's proven slider template here.  The custom bare Slider used
  -- before could lose the cursor/drag relationship inside scaled/scrolling UI.
  local slider=CreateFrame("Slider",nil,row,"OptionsSliderTemplate")
  slider:SetOrientation("HORIZONTAL")
  slider:SetPoint("LEFT",112,0)
  slider:SetPoint("RIGHT",value,"LEFT",-14,0)
  slider:SetHeight(18)
  slider:SetMinMaxValues(minValue,maxValue)
  slider:SetValueStep(step or 1)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
  if slider.Low then slider.Low:SetText("") end
  if slider.High then slider.High:SetText("") end
  if slider.Text then slider.Text:SetText("") end

  local thumb=slider:CreateTexture(nil,"OVERLAY")
  thumb:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
  thumb:SetSize(16,16)
  thumb:SetVertexColor(.95,.97,1,1)
  slider:SetThumbTexture(thumb)
  row.slider=slider

  local thumbHalf=8
  local track=slider:CreateTexture(nil,"BACKGROUND")
  track:SetHeight(4)
  track:SetPoint("LEFT",thumbHalf,0)
  track:SetPoint("RIGHT",-thumbHalf,0)
  track:SetColorTexture(C.border[1]+.08,C.border[2]+.08,C.border[3]+.08,1)

  local fill=slider:CreateTexture(nil,"ARTWORK")
  fill:SetHeight(4)
  fill:SetPoint("LEFT",thumbHalf,0)
  fill:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],1)
  row.fill=fill

  local stepValue=tonumber(step) or 1
  local function normalize(v)
    v=tonumber(v) or minValue
    v=math.max(minValue,math.min(maxValue,v))
    if stepValue>0 then
      v=minValue+math.floor(((v-minValue)/stepValue)+.5)*stepValue
      v=math.max(minValue,math.min(maxValue,v))
    end
    return v
  end

  local function redraw(v)
    v=normalize(v)
    local lo,hi=slider:GetMinMaxValues()
    local frac=(hi>lo) and ((v-lo)/(hi-lo)) or 0
    frac=math.max(0,math.min(1,frac))
    local usable=math.max(1,(slider:GetWidth() or 1)-(thumbHalf*2))
    fill:SetWidth(math.max(1,usable*frac))
    if box then
      if not box:HasFocus() then box:SetText(tostring(math.floor(v+.5))) end
    else
      value:SetText(formatValue and formatValue(v) or tostring(v))
    end
  end
  if box then
    box:SetScript("OnEnterPressed",function(self)
      local v=tonumber((self:GetText() or ""):match("^%s*(-?%d+)"))
      self:ClearFocus()
      if v then slider:SetValue(normalize(v)) end   -- OnValueChanged가 onValue를 부른다
      redraw(slider:GetValue() or minValue)
    end)
    box:SetScript("OnEscapePressed",function(self) self:ClearFocus(); redraw(slider:GetValue() or minValue) end)
    box:SetScript("OnEditFocusLost",function() redraw(slider:GetValue() or minValue) end)
  end

  -- Never rebuild the whole page while the thumb is moving.  The value callback
  -- updates the live feature directly; only the lightweight text/fill is redrawn.
  slider:HookScript("OnValueChanged",function(self,v)
    local snapped=normalize(v)
    redraw(snapped)
    if row._refreshing then return end
    onValue(snapped)
  end)
  slider:HookScript("OnSizeChanged",function() redraw(slider:GetValue() or minValue) end)

  -- Refresh section summaries only after the drag has ended.  HookScript keeps
  -- the Blizzard template's own mouse handling intact.
  slider:HookScript("OnMouseUp",function()
    C_Timer.After(0,function()
      if UI.frame and UI.frame:IsShown() then UI:RefreshVisiblePage() end
    end)
  end)

  row.Refresh=function(self)
    local v=normalize(getValue())
    self._refreshing=true
    self.slider:SetValue(v)
    self._refreshing=false
    redraw(v)
  end
  row:Refresh()
  return row
end

-- Popup is parented to the main window, not the scroll child, so it never gets clipped.
-- 2.8.9: 버튼 글은 한 줄(넘치면 …) · width 로 버튼/목록 폭을 넓힐 수 있음 (글꼴 이름처럼 긴 항목)
local function oneLine(fs)
  if not fs then return end
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  if fs.SetMaxLines then fs:SetMaxLines(1) end
end
UI.OneLine=oneLine

function UI:DropdownRow(parent, label, y, items, getValue, onPick, width)
  width=tonumber(width) or 172
  local row=CreateFrame("Frame",nil,parent)
  row:SetPoint("TOPLEFT",18,y)
  row:SetPoint("TOPRIGHT",-18,y)
  row:SetHeight(34)

  local name=self:Font(row,11,label,C.text)
  name:SetPoint("LEFT",4,0)

  local btn
  btn=self:Button(row,"",width,28,function()
    if not UI.frame then return end
    if row.popup and row.popup:IsShown() then row.popup:Hide(); return end
    if UI.activeDropdown and UI.activeDropdown~=row.popup then UI.activeDropdown:Hide() end
    if not row.popup then
      local popup=CreateFrame("Frame",nil,UI.frame,"BackdropTemplate")
      popup:SetFrameStrata("DIALOG")
      popup:SetFrameLevel((UI.frame:GetFrameLevel() or 1)+80)
      UI:Backdrop(popup,C.panel2,C.border)
      popup:SetWidth(width)
      popup:SetHeight(#items*30+8)
      popup.rows={}
      for i,item in ipairs(items) do
        local opt=CreateFrame("Button",nil,popup,"BackdropTemplate")
        opt:SetPoint("TOPLEFT",4,-4-(i-1)*30)
        opt:SetPoint("TOPRIGHT",-4,-4-(i-1)*30)
        opt:SetHeight(28)
        UI:Backdrop(opt,C.panel2,C.border)
        opt:SetBackdropColor(0,0,0,0)
        opt:SetBackdropBorderColor(0,0,0,0)
        opt.label=UI:Font(opt,10,item.text or tostring(item.value),C.text)
        opt.label:SetPoint("LEFT",8,0); opt.label:SetPoint("RIGHT",-8,0); opt.label:SetJustifyH("LEFT"); oneLine(opt.label)
        opt.item=item
        opt:SetScript("OnEnter",function(self) self:SetBackdropColor(C.accent[1],C.accent[2],C.accent[3],0.12) end)
        opt:SetScript("OnLeave",function(self) self:SetBackdropColor(0,0,0,0) end)
        opt:SetScript("OnClick",function(self)
          onPick(self.item.value)
          popup:Hide()
          UI.activeDropdown=nil
          UI:RefreshVisiblePage()
        end)
        popup.rows[i]=opt
      end
      popup:SetScript("OnHide",function(self) if UI.activeDropdown==self then UI.activeDropdown=nil end end)
      row.popup=popup
    end
    row.popup:ClearAllPoints()
    row.popup:SetPoint("TOPRIGHT",btn,"BOTTOMRIGHT",0,-4)
    row.popup:Show()
    UI.activeDropdown=row.popup
  end)
  btn:SetPoint("RIGHT",-4,0)
  row.button=btn
  local arrow=self:Font(btn,8,"▼",C.muted)   -- 2.7.1: ⌄ 는 게임 글꼴에 없어 □ 로 보였음
  arrow:SetPoint("RIGHT",-9,0)
  btn.label:ClearAllPoints(); btn.label:SetPoint("LEFT",10,0); btn.label:SetPoint("RIGHT",-26,0); btn.label:SetJustifyH("LEFT"); oneLine(btn.label)
  btn:SetWidth(width)   -- UI:Button 은 글 길이에 맞춰 넓어지므로 폭을 다시 고정

  row.Refresh=function(self)
    local cur=getValue()
    local text=tostring(cur or "")
    for _,item in ipairs(items) do if item.value==cur then text=item.text or text break end end
    self.button.label:SetText(text)
  end
  row:Refresh()
  return row
end

-- Large visual choice cards used where the appearance matters more than the label.
function UI:StyleCardRow(parent, label, y, items, isActive, onPick)
  local row=CreateFrame("Frame",nil,parent)
  row:SetPoint("TOPLEFT",18,y)
  row:SetPoint("TOPRIGHT",-18,y)
  row:SetHeight(78)

  local name=self:Font(row,11,label,C.text)
  name:SetPoint("TOPLEFT",4,-2)
  row.cards={}
  local startX=112
  for i,item in ipairs(items) do
    local card=CreateFrame("Button",nil,row,"BackdropTemplate")
    card:SetSize(item.width or 96,66)
    card:SetPoint("TOPLEFT",startX+(i-1)*104,0)
    UI:Backdrop(card,C.panel2,C.border)
    card.itemValue=item.value
    card.preset=item.preset

    local iconHolder=CreateFrame("Frame",nil,card)
    iconHolder:SetSize(28,28)
    iconHolder:SetPoint("TOP",0,-7)
    local ring=iconHolder:CreateTexture(nil,"BACKGROUND")
    ring:SetTexture("Interface\\AddOns\\NiniTools\\Media\\ImportantAlert_White.tga")
    ring:SetPoint("CENTER"); ring:SetSize(28,28); ring:SetBlendMode("ADD"); ring:Hide()
    local glow=iconHolder:CreateTexture(nil,"ARTWORK")
    glow:SetTexture("Interface\\AddOns\\NiniTools\\Media\\ImportantAlert_White.tga")
    glow:SetPoint("CENTER"); glow:SetSize(34,34); glow:SetBlendMode("ADD")
    local icon=iconHolder:CreateTexture(nil,"OVERLAY")
    icon:SetTexture("Interface\\AddOns\\NiniTools\\Media\\ImportantAlert_White.tga")
    icon:SetPoint("CENTER"); icon:SetSize(28,28)
    for _,tx in ipairs({ring,glow,icon}) do
      if tx.SetSnapToPixelGrid then pcall(tx.SetSnapToPixelGrid,tx,false) end
      if tx.SetTexelSnappingBias then pcall(tx.SetTexelSnappingBias,tx,0) end
    end
    card.iconHolder=iconHolder; card.icon=icon; card.glow=glow; card.ring=ring
    -- 2.6.6: 그림(클래식/기울임)·광택·흰 외곽선을 나중에 바꿀 수 있게 SetPreset으로 다시 입힌다
    local gl=iconHolder:CreateTexture(nil,"OVERLAY",nil,7)
    gl:SetPoint("CENTER"); gl:SetSize(28,28); gl:Hide()
    card.gloss=gl
    card.SetPreset=function(self,preset)
      self.preset=preset
      if not preset then return end
      local texPath=preset.texture or "Interface\\AddOns\\NiniTools\\Media\\ImportantAlert_White.tga"
      self.icon:SetTexture(texPath); self.ring:SetTexture(texPath)
      if preset.gloss then self.gloss:SetTexture(preset.gloss); self.gloss:Show() else self.gloss:Hide() end
      if preset.rim then self.glow:SetTexture(preset.rim); self.glow:SetBlendMode("BLEND"); self.glow:Show() else self.glow:Hide() end
    end
    card:SetPreset(item.preset)

    card.label=UI:Font(card,9,item.text or "",C.text)
    card.label:SetPoint("BOTTOM",0,6)
    local dot=card:CreateTexture(nil,"OVERLAY")
    dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    dot:SetSize(9,9); dot:SetPoint("TOPRIGHT",-6,-6)
    card.dot=dot

    card:SetScript("OnClick",function(self) onPick(self.itemValue); UI:RefreshVisiblePage() end)
    card:SetScript("OnEnter",function(self) self:SetBackdropBorderColor(C.accent[1],C.accent[2],C.accent[3],.95) end)
    card:SetScript("OnLeave",function() row:Refresh() end)
    row.cards[i]=card
  end

  row:SetScript("OnUpdate",function(self)
    local now=GetTime()
    for _,card in ipairs(self.cards) do
      local preset=card.preset
      if preset and NT.ImportantCastFrame then
        -- 2.5.5: 카드도 실제 이름표와 같은 움직임 (기본형 숨쉬기 · 펄스형 박동 · 강조형 파동)
        -- 2.6.0: 카드도 2.5초마다 튀어나옴 → 사라짐을 반복 (고급형 움직임이 보이게)
        local cyc=now%2.5
        local f=NT:ImportantCastFrame(preset,now,cyc,cyc>=2.2 and (cyc-2.2) or nil)
        card.icon:SetSize(28*f.iconScale,28*f.iconScale)
        if card.gloss:IsShown() then card.gloss:SetSize(28*f.iconScale,28*f.iconScale); card.gloss:SetAlpha(f.iconAlpha*(f.alpha or 1)) end
        card.icon:SetVertexColor(f.r,f.g,f.b,1)
        card.icon:SetAlpha(f.iconAlpha*(f.alpha or 1))
        if card.glow:IsShown() and (f.glowAlpha or 0)>0.01 then
          local hs=28*(f.glowScale or 1)
          card.glow:SetSize(hs,hs); card.glow:SetVertexColor(f.gr or 1,f.gg or 1,f.gb or 1,1); card.glow:SetAlpha(f.glowAlpha*(f.alpha or 1))
        else
          card.glow:SetAlpha(0)
        end
        if f.ringScale and f.ringAlpha>0.01 then
          card.ring:SetSize(28*f.ringScale,28*f.ringScale)
          card.ring:SetVertexColor(f.r,f.g,f.b,1)
          card.ring:SetAlpha(f.ringAlpha)
          card.ring:Show()
        else
          card.ring:Hide()
        end
      end
    end
  end)

  row.Refresh=function(self)
    for _,card in ipairs(self.cards) do
      local on=isActive(card.itemValue)
      card:SetBackdropColor(on and C.accent[1]*.16 or C.panel2[1],on and C.accent[2]*.16 or C.panel2[2],on and C.accent[3]*.16 or C.panel2[3],1)
      card:SetBackdropBorderColor(on and C.accent[1] or C.border[1],on and C.accent[2] or C.border[2],on and C.accent[3] or C.border[3],on and 1 or .82)
      card.dot:SetVertexColor(on and C.accent[1] or C.muted[1],on and C.accent[2] or C.muted[2],on and C.accent[3] or C.muted[3],1)
      card.label:SetTextColor(on and C.accent[1] or C.text[1],on and C.accent[2] or C.text[2],on and C.accent[3] or C.text[3],1)
    end
  end
  row:Refresh()
  return row
end

-- 2.0.20: 여러 개 중 하나를 고르는 작은 버튼 묶음 (담당 징표, 로테 인원, 내 순서).
function UI:ChoiceRow(parent, label, y, items, isActive, onPick)
  local row=CreateFrame("Frame",nil,parent)
  row:SetPoint("TOPLEFT",18,y)
  row:SetPoint("TOPRIGHT",-18,y)
  row:SetHeight(34)

  local name
  if label and label~="" then
    name=self:Font(row,11,label,C.text)
    name:SetPoint("LEFT",4,0)
  end

  row.buttons={}
  local x=(label and label~="") and 96 or 4
  for i,item in ipairs(items) do
    local b=self:Button(row,item.text or "",item.width or 54,26,function()
      onPick(item.value); UI:RefreshVisiblePage()
    end)
    b:SetPoint("LEFT",x,0)
    x=x+(b:GetWidth() or 54)+6
    b.itemValue=item.value

    -- Raid marker choices are much easier to scan as the actual marker icon
    -- instead of Korean text such as 별/동글/다이아.
    if item.marker then
      b.label:SetText("")
      local icon=b:CreateTexture(nil,"ARTWORK")
      icon:SetSize(18,18)
      icon:SetPoint("CENTER")
      -- SetRaidTargetIconTexture only applies texture coordinates; the texture sheet
      -- itself must be assigned first or the button stays blank on Retail.
      icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
      if type(SetRaidTargetIconTexture)=="function" then
        SetRaidTargetIconTexture(icon,item.marker)
      else
        local idx=math.max(1,math.min(8,tonumber(item.marker) or 1))-1
        local col=idx%4
        local rowIndex=math.floor(idx/4)
        icon:SetTexCoord(col/4,(col+1)/4,rowIndex/4,(rowIndex+1)/4)
      end
      b.markerIcon=icon
      if item.tooltip then
        b:HookScript("OnEnter",function(self)
          if not GameTooltip then return end
          GameTooltip:SetOwner(self,"ANCHOR_TOP")
          GameTooltip:AddLine(item.tooltip,1,1,1)
          GameTooltip:Show()
        end)
        b:HookScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
      end
    end

    row.buttons[i]=b
  end

  row.Refresh=function(self)
    for _,b in ipairs(self.buttons) do
      local on=isActive(b.itemValue)
      b:SetBackdropColor(on and C.accent[1]*.22 or C.panel2[1],
                         on and C.accent[2]*.22 or C.panel2[2],
                         on and C.accent[3]*.22 or C.panel2[3], on and 1 or 0.72)
      b:SetBackdropBorderColor(on and C.accent[1] or C.border[1],
                               on and C.accent[2] or C.border[2],
                               on and C.accent[3] or C.border[3], on and 0.95 or 0.82)
      b.label:SetTextColor(on and C.accent[1] or C.text[1],
                           on and C.accent[2] or C.text[2],
                           on and C.accent[3] or C.text[3], 1)
    end
  end
  return row
end

function UI:Section(parent, title, subtitle, y, h)
  local f=CreateFrame("Frame",nil,parent,"BackdropTemplate")
  f:SetPoint("TOPLEFT",16,y)
  f:SetPoint("TOPRIGHT",-16,y)
  f:SetHeight(h)
  self:Backdrop(f,C.panel,C.border)
  f:SetBackdropColor(C.panel[1],C.panel[2],C.panel[3],0.68)
  f:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],0.54)

  local t=self:Font(f,10,string.upper(title or ""),C.accent)
  t:SetPoint("TOPLEFT",14,-11)

  local line=f:CreateTexture(nil,"ARTWORK")
  line:SetColorTexture(C.border[1],C.border[2],C.border[3],0.72)
  line:SetPoint("TOPLEFT",14,-30)
  line:SetPoint("TOPRIGHT",-14,-30)
  line:SetHeight(1)

  if subtitle then
    local s=self:Font(f,8,subtitle,C.muted)
    s:SetPoint("TOPLEFT",14,-36)
    s:SetPoint("RIGHT",-16,0)
    s:SetJustifyH("LEFT")
  end
  -- 2.8.5: 설정 검색 대상으로 등록
  f.searchTitle, f.searchSub = title, subtitle
  local owner=parent
  while owner and not owner.pageId do owner=owner.GetParent and owner:GetParent() or nil end
  if owner then owner.searchSections=owner.searchSections or {}; owner.searchSections[#owner.searchSections+1]=f end
  return f
end

-- 2.3.0: compact accordion used by feature-heavy pages.  The header stays
-- readable when collapsed and carries a short live state summary.
function UI:PrepareAccordionPage(page)
  if page._accordionReady then return end
  page._accordionReady=true
  page.accordions={}
  page.accordionGap=6

  function page:LayoutAccordions()
    local y=-8
    -- Fixed sidebar does not consume vertical space in the scroll child.
    if self.groups and self.LayoutGroupBar then self:LayoutGroupBar() end
    for _,section in ipairs(self.accordions) do
      section:ClearAllPoints()
      if section.forceHidden or (self.groups and section.group~=self.currentGroup) then
        section:Hide()
      else
      section:Show()
      section:SetPoint("TOPLEFT",16,y)
      section:SetPoint("TOPRIGHT",-16,y)
      local h=section.headerHeight+(section.expanded and section.bodyHeight or 0)
      section:SetHeight(h)
      section.body:SetShown(section.expanded)
      -- Expanded sections used to leave a large, heavy slab of panel background.
      -- Keep the header strong while letting the detail area breathe.
      section:SetBackdropColor(C.panel[1],C.panel[2],C.panel[3],section.expanded and 0.94 or 0.78)
      section:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],section.expanded and 0.90 or 0.70)
      if section.headerBase then
        if section.expanded then section.headerBase:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],.085)
        else section.headerBase:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],.45) end
      end
      if section.arrow then section.arrow:SetText(section.expanded and "▲" or "▼") end
      y=y-h-self.accordionGap
      end
    end
    self.contentHeight=math.max(1,-y+8)
    if self.Layout then self:Layout() end
  end

  function page:SetAccordion(id)
    local target
    for _,section in ipairs(self.accordions) do
      if section.id==id then target=section break end
    end
    if not target then return end
    if self.groups and target.group and target.group~=self.currentGroup then
      self.currentGroup=target.group
      if self.SaveGroup then self:SaveGroup() end
      target.expanded=false
    end
    local open=not target.expanded
    -- Classic accordion behavior: one detailed section at a time.
    for _,section in ipairs(self.accordions) do section.expanded=false end
    target.expanded=open
    self:LayoutAccordions()
  end
end

-- 2.15.0: 세로 세부 메뉴. 스크롤 영역과 형제 프레임으로 만들어 항상 고정한다.
-- 기존 그룹 id 및 subTabs 저장값은 그대로 사용한다.
function UI:AccordionGroups(page,groups,dbKey,map)
  self:PrepareAccordionPage(page)
  for _,section in ipairs(page.accordions) do
    if map and map[section.id] then section.group=map[section.id] end
  end
  page.groups=groups
  local bar=CreateFrame("Frame",nil,page.host,"BackdropTemplate")
  bar:SetPoint("TOPLEFT",8,-8)
  bar:SetPoint("BOTTOMLEFT",8,8)
  bar:SetWidth(self.SIDEBAR_WIDTH)
  self:Backdrop(bar,C.sidebar,C.border)
  bar:SetBackdropColor(C.sidebar[1],C.sidebar[2],C.sidebar[3],.98)
  bar:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],.88)
  bar:EnableMouse(true)
  bar:EnableMouseWheel(true)
  bar:SetScript("OnMouseWheel",function() end)
  page.groupBar=bar
  page.groupButtons={}
  page.groupNames={}
  page.viewport:ClearAllPoints()
  page.viewport:SetPoint("TOPLEFT",page.host,"TOPLEFT",self.SIDEBAR_OFFSET,0)
  page.viewport:SetPoint("BOTTOMRIGHT",page.host,"BOTTOMRIGHT",-32,0)
  if page.Layout then page:Layout() end

  local icons={screen=0,combat=1,party=2,nini=3,interrupt=4,alerts=5,sound=6,callme=7,navi=8}
  local function saved()
    local db=NT:GetDB()
    db.subTabs=type(db.subTabs)=="table" and db.subTabs or {}
    return db.subTabs
  end
  function page:SaveGroup() saved()[dbKey]=self.currentGroup end
  page.currentGroup=saved()[dbKey] or groups[1][1]
  for _,g in ipairs(groups) do
    local b=CreateFrame("Button",nil,bar,"BackdropTemplate")
    b.id=g[1]; page.groupNames[g[1]]=g[2]
    b:SetHeight(38)
    self:Backdrop(b,C.panel2,C.border,4)
    b:SetBackdropBorderColor(0,0,0,0)
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetTexture(ROUND_MEDIA.."MenuIcons.tga"); b.icon:SetSize(18,18); b.icon:SetPoint("LEFT",11,0)
    local idx=icons[b.id] or 3; local col,rr=idx%4,math.floor(idx/4)
    b.icon:SetTexCoord(col/4,(col+1)/4,rr/4,(rr+1)/4)
    b.label=self:Font(b,10,g[2],C.navText)
    b.label:SetPoint("LEFT",34,0); b.label:SetPoint("RIGHT",-4,0); b.label:SetJustifyH("LEFT")
    self:SingleLine(b.label)
    b.line=b:CreateTexture(nil,"ARTWORK")
    b.line:SetPoint("TOPLEFT",1,-6); b.line:SetPoint("BOTTOMLEFT",1,6); b.line:SetWidth(3)
    b:SetScript("OnClick",function(self) page:ShowGroup(self.id) end)
    b:SetScript("OnEnter",function(self)
      if page.currentGroup~=self.id then
        self:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],1)
        self.label:SetTextColor(C.text[1],C.text[2],C.text[3],1)
      end
    end)
    b:SetScript("OnLeave",function() page:LayoutGroupBar() end)
    page.groupButtons[#page.groupButtons+1]=b
  end
  local function hasVisible(id)
    for _,section in ipairs(page.accordions) do
      if section.group==id and not section.forceHidden then return true end
    end
    return false
  end
  function page:LayoutGroupBar()
    if not hasVisible(self.currentGroup) then
      for _,g in ipairs(self.groups) do if hasVisible(g[1]) then self.currentGroup=g[1]; break end end
    end
    local y=-8
    for _,b in ipairs(self.groupButtons) do
      local show=hasVisible(b.id)
      b:SetShown(show)
      if show then
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",bar,"TOPLEFT",6,y); b:SetPoint("TOPRIGHT",bar,"TOPRIGHT",-6,y)
        y=y-42
        local active=b.id==self.currentGroup
        b.line:SetShown(active)
        b.line:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],1)
        if active then b:SetBackdropColor(C.accent[1],C.accent[2],C.accent[3],.17)
        else b:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],.38) end
        local c=active and C.accent or C.navText
        b.label:SetTextColor(c[1],c[2],c[3],1)
        b.icon:SetVertexColor(c[1],c[2],c[3],1)
      end
    end
  end
  function page:ShowGroup(id)
    if not hasVisible(id) or self.currentGroup==id then return end
    self.currentGroup=id
    self:SaveGroup()
    if UI.activeDropdown then UI.activeDropdown:Hide() end
    self:LayoutAccordions()
    if self.ScrollToTop then self:ScrollToTop() end
    if UI.RefreshVisiblePage then UI:RefreshVisiblePage() end
  end
  page:LayoutAccordions()
end

function UI:AccordionSection(page,id,title,subtitle,bodyHeight,defaultOpen)
  self:PrepareAccordionPage(page)
  local f=CreateFrame("Frame",nil,page,"BackdropTemplate")
  f.id=id
  f.headerHeight=52
  f.bodyHeight=bodyHeight or 180
  f.expanded=defaultOpen and true or false
  self:Backdrop(f,C.panel,C.border)
  f:SetBackdropColor(C.panel[1],C.panel[2],C.panel[3],0.70)
  f:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],0.62)

  local header=CreateFrame("Button",nil,f)
  header:SetPoint("TOPLEFT",0,0); header:SetPoint("TOPRIGHT",0,0); header:SetHeight(f.headerHeight)
  f.header=header

  local base=header:CreateTexture(nil,"BACKGROUND",nil,-1)
  base:SetPoint("TOPLEFT",4,-3); base:SetPoint("BOTTOMRIGHT",-4,3); f.headerBase=base
  local hover=header:CreateTexture(nil,"BACKGROUND")
  hover:SetPoint("TOPLEFT",4,-3); hover:SetPoint("BOTTOMRIGHT",-4,3)
  hover:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0)
  f.headerHover=hover

  f.title=self:Font(header,11,title or "",C.text)
  f.title:SetPoint("TOPLEFT",18,-9)
  f.subtitle=self:Font(header,8,subtitle or "",C.muted)
  f.subtitle:SetPoint("TOPLEFT",18,-29); f.subtitle:SetPoint("TOPRIGHT",-320,-29); f.subtitle:SetJustifyH("LEFT")
  self:SingleLine(f.subtitle)

  f.state=CreateFrame("Frame",nil,header,"BackdropTemplate")
  f.state:SetHeight(24)
  f.state:SetPoint("RIGHT",-46,0)
  self:Backdrop(f.state,C.panel2,C.border)
  f.state:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],0.92)
  f.stateLabel=self:Font(f.state,9,"",C.muted)
  f.stateLabel:SetPoint("CENTER",0,0)

  f.enabledState=CreateFrame("Frame",nil,header,"BackdropTemplate")
  f.enabledState:SetSize(54,24)
  f.enabledState:SetPoint("RIGHT",-46,0)
  self:Backdrop(f.enabledState,C.panel2,C.border)
  f.enabledStateLabel=self:Font(f.enabledState,9,"ON",C.accent)
  f.enabledStateLabel:SetPoint("CENTER",0,0)
  f.enabledState:Hide()

  f.arrow=self:Font(header,14,f.expanded and "▲" or "▼",C.accent)
  f.arrow:SetPoint("RIGHT",-18,0)

  local divider=f:CreateTexture(nil,"ARTWORK")
  divider:SetColorTexture(C.border[1],C.border[2],C.border[3],0.58)
  divider:SetPoint("TOPLEFT",5,-f.headerHeight); divider:SetPoint("TOPRIGHT",-5,-f.headerHeight); divider:SetHeight(1)

  local body=CreateFrame("Frame",nil,f)
  body:SetPoint("TOPLEFT",0,-f.headerHeight)
  body:SetPoint("TOPRIGHT",0,-f.headerHeight)
  body:SetHeight(f.bodyHeight)
  f.body=body

  function f:SetState(text,tone)
    text=tostring(text or "")
    self.stateLabel:SetText(text)
    local widths={ON=54,OFF=54}
    local w=widths[text] or math.max(58,math.min(190,24+#text*7))
    self.state:SetWidth(w)
    self.state:ClearAllPoints()
    if self.enabledState:IsShown() then
      self.state:SetPoint("RIGHT",self.enabledState,"LEFT",-8,0)
    else
      self.state:SetPoint("RIGHT",-46,0)
    end
    -- 2.15.0: 상태 칸 색 통일 (사용자 「색통일」) — 전부 강조색 · 문제(bad)만 빨강
    local color=(tone=="bad") and C.bad or C.accent
    self.stateLabel:SetTextColor(color[1],color[2],color[3],1)
    self.state:SetBackdropBorderColor(color[1],color[2],color[3],0.55)
  end

  -- 2.15.0: 내용 길이에 맞춰 칸 높이를 바꿀 때 (던전 기록 목록 등)
  function f:SetBodyHeight(h)
    h=math.floor(tonumber(h) or self.bodyHeight)
    if math.abs(h-self.bodyHeight)<1 then return end
    self.bodyHeight=h; self.body:SetHeight(h)
    page:LayoutAccordions()
  end

  function f:SetEnabledState(on)
    self.enabledState:Show()
    local color=on and C.accent or C.muted
    self.enabledStateLabel:SetText(on and "ON" or "OFF")
    self.enabledStateLabel:SetTextColor(color[1],color[2],color[3],1)
    self.enabledState:SetBackdropBorderColor(color[1],color[2],color[3],.70)
    self.state:ClearAllPoints()
    self.state:SetPoint("RIGHT",self.enabledState,"LEFT",-8,0)
  end

  header:SetScript("OnEnter",function() hover:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0.055) end)
  header:SetScript("OnLeave",function() hover:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0) end)
  header:SetScript("OnClick",function() page:SetAccordion(id) end)

  page.accordions[#page.accordions+1]=f
  page:LayoutAccordions()
  return f
end

function UI:Card(parent, title, value, hint, x, y, w, h)
  local f=CreateFrame("Frame",nil,parent,"BackdropTemplate")
  f:SetPoint("TOPLEFT",x,y); f:SetSize(w,h)
  self:Backdrop(f,C.panel,C.border)
  f:SetBackdropColor(C.panel[1],C.panel[2],C.panel[3],0.74)
  f:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],0.68)

  local top=f:CreateTexture(nil,"ARTWORK")
  top:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0.82)
  top:SetPoint("TOPLEFT",7,-1); top:SetPoint("TOPRIGHT",-7,-1); top:SetHeight(2)

  f.title=self:Font(f,10,title,C.muted); f.title:SetPoint("TOPLEFT",14,-14)
  f.value=self:Font(f,18,value,C.text); f.value:SetPoint("TOPLEFT",14,-38)
  f.hint=self:Font(f,9,hint or "",C.muted); f.hint:SetPoint("BOTTOMLEFT",14,12); f.hint:SetPoint("RIGHT",-12,0); f.hint:SetJustifyH("LEFT")
  return f
end

function UI:BuildFrame()
  if self.frame then return self.frame end


  local TITLE_H=36
  local NAV_H=40

  local f=CreateFrame("Frame","NiniToolsMainFrame",UIParent,"BackdropTemplate")
  local db=NT:GetDB()
  f:SetSize(self.DEFAULT_WIDTH,self.DEFAULT_HEIGHT)
  f:SetPoint("CENTER")
  f:SetScale(1)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:SetMovable(true); f:EnableMouse(true)
  f:SetResizable(false)
  self:Backdrop(f,C.bg,C.border,10)
  f:SetBackdropColor(C.bg[1],C.bg[2],C.bg[3],0.985)
  f:Hide()
  self.frame=f

  f:SetScript("OnKeyDown",function(self,key)
    if InCombatLockdown and InCombatLockdown() then
      return
    end
    if key=="ESCAPE" then
      self:Hide()
      if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
    elseif self.SetPropagateKeyboardInput then
      self:SetPropagateKeyboardInput(true)
    end
  end)

  local titleBar=CreateFrame("Frame",nil,f,"BackdropTemplate")
  titleBar:SetPoint("TOPLEFT",5,-4); titleBar:SetPoint("TOPRIGHT",-5,-4); titleBar:SetHeight(TITLE_H-4)
  self:Backdrop(titleBar,C.sidebar,C.border)
  titleBar:SetBackdropColor(C.sidebar[1],C.sidebar[2],C.sidebar[3],0.99)
  titleBar:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],0.70)
  titleBar:EnableMouse(true); titleBar:RegisterForDrag("LeftButton")

  titleBar:SetScript("OnDragStart",function() f:StartMoving() end)
  titleBar:SetScript("OnDragStop",function()
    f:StopMovingOrSizing()
  end)

  -- Brand wordmark (2.7.0 Brand Kit R3): round N + "NiniTools", transparent background.
  -- Texture is 1024x256 (4:1) → 128x32 keeps the shape (148 stretched it sideways).
  local brand=titleBar:CreateTexture(nil,"ARTWORK")
  brand:SetTexture((NT.GetBrandWordmark and NT:GetBrandWordmark()) or NT:GetBrandIcon(true))
  brand:SetSize(128,32)
  brand:SetPoint("LEFT",4,0)
  brand:SetTexCoord(0,1,0,1)
  brand:SetAlpha(1)
  self.brandWordmark=brand
  -- Version stays at the right; maintenance moved behind a gear button.
  local ver=self:Font(titleBar,8,"v"..NT.VERSION,C.muted)
  ver:SetPoint("RIGHT",-82,0)
  ver:SetJustifyH("RIGHT")

  -- 2.8.5: 버전 글자를 누르면 새 소식 · 그 왼쪽에 위치 편집
  local verButton=CreateFrame("Button",nil,titleBar)
  verButton:SetPoint("TOPLEFT",ver,"TOPLEFT",-4,4); verButton:SetPoint("BOTTOMRIGHT",ver,"BOTTOMRIGHT",4,-4)
  verButton:SetScript("OnClick",function() if NT.News then NT.News:Show(true) end end)
  verButton:SetScript("OnEnter",function(self)
    ver:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1)
    GameTooltip:SetOwner(self,"ANCHOR_BOTTOM"); GameTooltip:AddLine("새 소식 보기",1,1,1); GameTooltip:Show()
  end)
  verButton:SetScript("OnLeave",function() ver:SetTextColor(C.muted[1],C.muted[2],C.muted[3],1); GameTooltip:Hide() end)
  local editButton=self:Button(titleBar,"위치 편집",88,24,function() if NT.EditMode then NT.EditMode:Toggle() end end)
  editButton:SetPoint("RIGHT",ver,"LEFT",-14,0)
  self.editButton=editButton

  local gear=self:GearButton(titleBar,"설정 & 진단",function() UI:ShowPage("TOOLS") end)
  gear:SetPoint("RIGHT",-40,0)
  gear:SetSize(28,28)
  self.gearButton=gear

  local close=CreateFrame("Button",nil,titleBar)
  close:SetSize(28,28); close:SetPoint("RIGHT",-6,0)
  close.label=self:Font(close,16,"×",C.muted); close.label:SetPoint("CENTER",0,1)
  close:SetScript("OnEnter",function(self) self.label:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1) end)
  close:SetScript("OnLeave",function(self) self.label:SetTextColor(C.muted[1],C.muted[2],C.muted[3],1) end)
  close:SetScript("OnClick",function() f:Hide() end)

  -- Main navigation is horizontal, matching the layout direction the user prefers.
  local navBar=CreateFrame("Frame",nil,f,"BackdropTemplate")
  navBar:SetPoint("TOPLEFT",5,-TITLE_H)
  navBar:SetPoint("TOPRIGHT",-5,-TITLE_H)
  navBar:SetHeight(NAV_H)
  self:Backdrop(navBar,C.sidebar,C.border)
  navBar:SetBackdropColor(C.sidebar[1],C.sidebar[2],C.sidebar[3],0.92)
  navBar:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],0.55)
  self.navBar=navBar

  local widths={HOME=46,GOLD=83,KICK=99,NSRT=116,QOL=99,MEDIA=107,CAL=85,CMD=70}   -- 2.8.25: 명령어 탭 자리 (오른쪽 검색칸과 안 겹치게 탭 폭을 조금씩 줄임)
  local x=8
  for _,id in ipairs(self.pageOrder) do
    local b=CreateFrame("Button",nil,navBar)
    local w=widths[id] or 110
    b:SetPoint("TOPLEFT",x,0)
    b:SetSize(w,NAV_H)
    x=x+w+2
    b.id=id

    b.bg=b:CreateTexture(nil,"BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],0)

    b.label=self:Font(b,10,self.pageNames[id],C.navText)
    b.label:SetPoint("CENTER",0,1)

    b.bar=b:CreateTexture(nil,"ARTWORK")
    b.bar:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],1)
    b.bar:SetPoint("BOTTOMLEFT",8,0)
    b.bar:SetPoint("BOTTOMRIGHT",-8,0)
    b.bar:SetHeight(2)
    b.bar:Hide()

    b:SetScript("OnClick",function(self) UI:ShowPage(self.id) end)
    b:SetScript("OnEnter",function(self)
      if UI.currentPage~=self.id then
        self.bg:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],0.34)
        self.label:SetTextColor(C.text[1],C.text[2],C.text[3],1)
      end
    end)
    b:SetScript("OnLeave",function() UI:RefreshNav() end)
    self.navButtons[id]=b
  end
  self:BuildSearchBox(navBar)

  local content=CreateFrame("Frame",nil,f)
  content:SetPoint("TOPLEFT",0,-TITLE_H-NAV_H)
  content:SetPoint("BOTTOMRIGHT",0,30)
  self.content=content

  -- 2.15.0: 페이지 위 제목 · 설명 줄은 지움 (위쪽 대분류 · 왼쪽 세부 메뉴로 충분) — 글자 객체는 남겨 두되 숨김
  self.pageTitle=self:Font(content,16,"",C.text)
  self.pageTitle:SetPoint("TOPLEFT",18,-8)
  self.pageHint=self:Font(content,9,"",C.muted)
  self.pageHint:SetPoint("TOPLEFT",18,-31); self.pageHint:SetPoint("TOPRIGHT",-18,-31); self.pageHint:SetJustifyH("LEFT"); self:SingleLine(self.pageHint)

  local headerLine=content:CreateTexture(nil,"ARTWORK")
  headerLine:SetColorTexture(C.border[1],C.border[2],C.border[3],0.58)
  headerLine:SetPoint("TOPLEFT",16,-47)
  headerLine:SetPoint("TOPRIGHT",-16,-47)
  headerLine:SetHeight(1)
  self.pageTitle:Hide(); self.pageHint:Hide(); headerLine:Hide()

  self:BuildPages()
  local footer=self:Font(f,9,"마우스 휠: 스크롤",C.muted)
  footer:SetPoint("BOTTOMLEFT",16,9)
  f:SetScript("OnShow",function()
    local db=NT:GetDB()
    UI:ApplyWindowScale(db.windowScale or 1)
    if UI.pages.GOLD then UI.pages.GOLD.charPicked=false end   -- 2.19.0: 창을 새로 열면 골드 내역은 접속한 캐릭부터
    if not (InCombatLockdown and InCombatLockdown()) then
      if f.EnableKeyboard then f:EnableKeyboard(true) end
      if f.SetPropagateKeyboardInput then f:SetPropagateKeyboardInput(true) end
    end
    local page=db.lastPage or "HOME"
    if page=="TOOLS" then page="HOME" end
    UI:ShowPage(page)
  end)
  f:SetScript("OnHide",function()
    -- SetPropagateKeyboardInput is protected during combat; do not call it from OnHide.
    -- 2.0.19: 전투 중 닫혔다면 전투가 끝난 뒤 아래 감시 프레임이 정리한다.
  end)

  -- 2.0.19: 전투 중에 창을 닫으면 키보드 후킹이 켜진 채 남는다.
  -- 전투가 끝나는 시점에 숨겨진 창의 키보드 상태를 되돌린다.
  local guard=_G.NiniTools.EventDispatcher:CreateProxy("UI.CombatGuard")
  guard:RegisterEvent("PLAYER_REGEN_ENABLED")
  guard:SetScript("OnEvent",function()
    if f:IsShown() then return end
    if f.SetPropagateKeyboardInput then f:SetPropagateKeyboardInput(true) end
    if f.EnableKeyboard then f:EnableKeyboard(false) end
  end)

  return f
end

function UI:ApplyWindowScale(value)
  local db=NT:GetDB()
  db.windowScale=clamp(value,0.65,1.5)
  local fit=math.min(UIParent:GetWidth()/self.frame:GetWidth(),UIParent:GetHeight()/self.frame:GetHeight())
  self.frame:SetScale(math.min(db.windowScale,fit))
  self.frame:ClearAllPoints()
  self.frame:SetPoint("CENTER")
  if self.scaleValue then
    local requested=math.floor(db.windowScale*100+.5)
    local actual=math.floor(self.frame:GetScale()*100+.5)
    self.scaleValue:SetText(requested==actual and (requested.."%") or (requested.."% (화면 맞춤 "..actual.."%)"))
  end
end

-- 2.8.5: 설정 검색 ---------------------------------------------------------
-- 메뉴 줄 오른쪽 검색 칸. 모든 페이지의 접는 항목(제목 · 설명)과 섹션 제목에서 찾아
-- 아래 목록으로 보여 주고, 누르면 그 페이지로 가서 항목을 펼치고 그 위치로 스크롤한다.
local SEARCH_MAX=8
-- 제목 · 설명에 없는 말로도 찾을 수 있게 (접는 항목 id → 덧붙일 검색어)
local SEARCH_KEYWORDS={
  assign="차단 담당 로테이션 순서",
  automation="주시 매크로 차단 매크로 인사 안녕하세요 오토 브리핑",
  important="느낌표 ! bang 중요 시전",
  defensive="생존기 쿨기 Naowh TTS 목소리 음성 선희 SunHi 격노 독칼",
  combat="전투시간 전투 시간 타이머 적 숫자",
  gtfo="바닥 경고음 GTFO BigWigs",
  effects="뜌미 승리 초읽기 점프 소리",
  callme="이름 호출 니니 별명",
  lust="블러드 블러드러스트 영웅심 피의욕망 시간왜곡 음악 페드로 pedro lust bloodlust heroism 위크오라",
  navi="커서 마우스 Navi 채팅 꼬리 궤적 시전바 원거리 자동 사격 링 죽음 반짝임 효과 요정 직업 코스프레 컬러",
  drun="던전 기록 런 스플릿 경험치 XP 골드",
  graphics="그래픽 CVar 최적화",
  waypoint="웨이포인트 길안내 기둥 목적지 핀",
  ctimer="전투 시간 타이머",
  greet="안녕하세요 인사 파티",
  lfgw="파티 찾기 귓 귓속말 자리 있나요 LFG 파티장",
  qitems="퀘스트 아이템 퀘템 가방 정리 버리기 팔기 KeepOrToss 툴팁",
  fmacro="주시 차단 매크로 징표 focus",
  tricks="속임수 거래 속거 눈속임 사냥꾼 냥꾼 탱커 매크로 마우스오버 도적 tricks misdirection",
  bubble="말풍선 채팅 글자",
  finder="던전 찾기 LFG 참가 신청",
  minimap="미니맵 버튼 아이콘",
  window="창 배율 크기 스케일 초기화",
}

local function searchNorm(text)
  return (tostring(text or ""):lower():gsub("%s+",""))
end

function UI:CollectSearchEntries()
  local entries={}
  for _,id in ipairs(self.pageOrder) do
    local p=self.pages[id]
    if p then
      entries[#entries+1]={page=id,title=self.pageNames[id] or id,sub=self.pageHints[id] or ""}
      for _,section in ipairs(p.accordions or {}) do
        if not section.forceHidden then
          entries[#entries+1]={page=id,frame=section,accordion=section.id,keys=(SEARCH_KEYWORDS[section.id] or "").." "..(p.groupNames and p.groupNames[section.group] or ""),
            title=section.title and section.title:GetText() or "",sub=section.subtitle and section.subtitle:GetText() or "",group=p.groupNames and p.groupNames[section.group]}
        end
      end
      for _,section in ipairs(p.searchSections or {}) do
        if not section.forceHidden then entries[#entries+1]={page=id,frame=section,title=section.searchTitle or "",sub=section.searchSub or ""} end
      end
    end
  end
  -- 설정 & 진단(톱니바퀴)도 찾을 수 있게
  local tools=self.pages.TOOLS
  if tools then
    entries[#entries+1]={page="TOOLS",title=self.pageNames.TOOLS,sub=self.pageHints.TOOLS or ""}
    for _,section in ipairs(tools.searchSections or {}) do
      entries[#entries+1]={page="TOOLS",frame=section,title=section.searchTitle or "",sub=section.searchSub or ""}
    end
  end
  return entries
end

function UI:RunSearch(text)
  local q=searchNorm(text)
  if q=="" then return {} end
  local hits={}
  for _,e in ipairs(self:CollectSearchEntries()) do
    local t,sub=searchNorm(e.title),searchNorm(e.sub)
    local score=t:find(q,1,true) and (t:sub(1,#q)==q and 0 or 1) or (sub:find(q,1,true) and 2 or nil)
    if not score and e.keys and searchNorm(e.keys):find(q,1,true) then score=2 end
    if not score and searchNorm(self.pageNames[e.page]):find(q,1,true) and e.frame then score=3 end
    if score then e.score=score; hits[#hits+1]=e end
  end
  table.sort(hits,function(a,b)
    if a.score~=b.score then return a.score<b.score end
    return (a.title or "")<(b.title or "")
  end)
  return hits
end

function UI:GoToSearch(entry)
  if not entry then return end
  self:ShowPage(entry.page)
  local p=self.pages[entry.page]
  if not (p and entry.frame) then return end
  if p.groups and entry.frame.group and p.currentGroup~=entry.frame.group then
    p:ShowGroup(entry.frame.group)
  end
  if entry.accordion and p.SetAccordion and not entry.frame.expanded then p:SetAccordion(entry.accordion) end
  if p.ScrollTo and p.GetTop and entry.frame.GetTop then
    local top,frameTop=p:GetTop(),entry.frame:GetTop()
    if top and frameTop then p.ScrollTo(top-frameTop-8) end
  end
  -- 잠깐 강조해서 어디로 왔는지 보이게
  local f=entry.frame
  if f.SetBackdropBorderColor then
    f:SetBackdropBorderColor(C.accent[1],C.accent[2],C.accent[3],1)
    C_Timer.After(1.2,function() if p.LayoutAccordions and entry.accordion then p:LayoutAccordions() elseif f.SetBackdropBorderColor then f:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],.54) end end)
  end
end

function UI:BuildSearchBox(navBar)
  local bg=CreateFrame("Frame",nil,navBar,"BackdropTemplate")
  bg:SetPoint("RIGHT",-12,0); bg:SetSize(156,26)   -- 본섭 메뉴 6개(약 840px) 오른쪽 빈자리에 맞춤
  self:Backdrop(bg,C.panel2,C.border)
  local icon=bg:CreateTexture(nil,"ARTWORK"); icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
  icon:SetSize(14,14); icon:SetPoint("LEFT",7,-1); icon:SetVertexColor(.7,.74,.8,1)
  local box=CreateFrame("EditBox",nil,bg)
  box:SetPoint("LEFT",icon,"RIGHT",6,0); box:SetPoint("RIGHT",-8,0); box:SetHeight(24)
  box:SetAutoFocus(false); box:SetFontObject("GameFontHighlight"); box:SetTextInsets(0,0,0,0)
  local hint=self:Font(bg,9,"설정 검색",C.muted); hint:SetPoint("LEFT",icon,"RIGHT",7,0)
  self.searchBox=box

  local list=CreateFrame("Frame",nil,self.frame,"BackdropTemplate")
  list:SetPoint("TOPRIGHT",bg,"BOTTOMRIGHT",0,-4); list:SetWidth(360)
  list:SetFrameStrata("DIALOG")
  self:Backdrop(list,C.sidebar,C.border)
  list:SetBackdropColor(C.sidebar[1],C.sidebar[2],C.sidebar[3],.98)
  list:Hide()
  list.rows={}
  for i=1,SEARCH_MAX do
    local r=CreateFrame("Button",nil,list)
    r:SetHeight(40); r:SetPoint("TOPLEFT",4,-4-(i-1)*40); r:SetPoint("TOPRIGHT",-4,-4-(i-1)*40)
    r.bg=r:CreateTexture(nil,"BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0)
    r.title=self:SingleLine(self:Font(r,10,"",C.text)); r.title:SetPoint("TOPLEFT",10,-5); r.title:SetPoint("RIGHT",-10,0); r.title:SetJustifyH("LEFT")
    r.sub=self:SingleLine(self:Font(r,8,"",C.muted)); r.sub:SetPoint("TOPLEFT",10,-23); r.sub:SetPoint("RIGHT",-10,0); r.sub:SetJustifyH("LEFT")
    r:SetScript("OnEnter",function(self) self.bg:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],.10) end)
    r:SetScript("OnLeave",function(self) self.bg:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0) end)
    r:SetScript("OnClick",function(self) list:Hide(); box:ClearFocus(); UI:GoToSearch(self.entry) end)
    list.rows[i]=r
  end
  list.empty=self:Font(list,9,"찾는 설정이 없어요",C.muted); list.empty:SetPoint("TOPLEFT",14,-12)
  self.searchList=list

  local function show(text)
    local hits=UI:RunSearch(text)
    list.hits=hits
    if searchNorm(text)=="" then list:Hide(); return end
    local n=math.min(#hits,SEARCH_MAX)
    for i,r in ipairs(list.rows) do
      local e=hits[i]
      r.entry=e
      if e then
        r.title:SetText(e.title~="" and e.title or (UI.pageNames[e.page] or e.page))
        local where=UI.pageNames[e.page] or e.page
        if e.group then where=where.." / "..e.group end
        r.sub:SetText(e.frame and (where..(e.sub~="" and (" · "..e.sub) or "")) or ("페이지 · "..(e.sub or "")))
        r:Show()
      else
        r:Hide()
      end
    end
    list.empty:SetShown(n==0)
    list:SetHeight(n==0 and 36 or (8+n*40))
    list:Show()
  end
  box:SetScript("OnTextChanged",function(self)
    local text=self:GetText() or ""
    hint:SetShown(text=="")
    show(text)
  end)
  box:SetScript("OnEnterPressed",function(self)
    local first=list.hits and list.hits[1]
    list:Hide(); self:ClearFocus()
    if first then UI:GoToSearch(first) end
  end)
  box:SetScript("OnEscapePressed",function(self) self:SetText(""); list:Hide(); self:ClearFocus() end)
  box:SetScript("OnEditFocusLost",function() C_Timer.After(0.2,function() if not box:HasFocus() then list:Hide() end end) end)
  box:SetScript("OnEditFocusGained",function(self) show(self:GetText() or "") end)
  self.frame:HookScript("OnHide",function() list:Hide(); box:ClearFocus() end)
end

function UI:RefreshNav()
  for id,b in pairs(self.navButtons) do
    local active=id==self.currentPage
    b.bar:SetShown(active)
    if active then
      b.bg:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0.13)
      b.bar:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],1)
      b.label:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1)
    else
      b.bg:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],0.20)
      b.label:SetTextColor(C.navText[1],C.navText[2],C.navText[3],1)
    end
  end
end

function UI:NewPage(id)
  local host=CreateFrame("Frame",nil,self.content)
  host:SetPoint("TOPLEFT",0,-8); host:SetPoint("BOTTOMRIGHT",0,0)   -- 2.15.0: 제목 줄 없앰 (-50 → -8)
  local view=CreateFrame("ScrollFrame",nil,host)
  view:SetPoint("TOPLEFT",0,0)
  view:SetPoint("BOTTOMRIGHT",-32,0)
  view:EnableMouseWheel(true)
  local p=CreateFrame("Frame",nil,view)
  p:SetSize(self.MIN_BODY_WIDTH,self.DEFAULT_HEIGHT)
  view:SetScrollChild(p)
  p.viewport=view
  p.host=host
  local bar=CreateFrame("Slider",nil,view,"BackdropTemplate")
  bar:SetPoint("TOPLEFT",view,"TOPRIGHT",8,-22)
  bar:SetPoint("BOTTOMLEFT",view,"BOTTOMRIGHT",8,22)
  bar:SetWidth(14)
  bar:SetOrientation("VERTICAL")
  self:Backdrop(bar,C.sidebar,C.border)
  bar:SetThumbTexture("Interface\\Buttons\\WHITE8x8")
  bar:GetThumbTexture():SetSize(12,40)
  bar:GetThumbTexture():SetVertexColor(C.muted[1],C.muted[2],C.muted[3],1)
  bar:SetMinMaxValues(0,0)
  bar:SetValueStep(1)
  bar:SetValue(0)
  bar:SetScript("OnValueChanged",function(_,value) view:SetVerticalScroll(value) end)
  local function wheel(_,delta)
    local _,maximum=bar:GetMinMaxValues()
    bar:SetValue(clamp(bar:GetValue()-delta*48,0,maximum))
  end
  view:SetScript("OnMouseWheel",wheel)
  bar:EnableMouseWheel(true)
  bar:SetScript("OnMouseWheel",wheel)
  for _,direction in ipairs({1,-1}) do
    local b=CreateFrame("Button",nil,view)
    b:SetSize(24,22)
    b:SetPoint(direction==1 and "BOTTOM" or "TOP",bar,direction==1 and "TOP" or "BOTTOM")
    b.label=self:Font(b,16,direction==1 and "▲" or "▼",C.muted)
    b.label:SetPoint("CENTER")
    b:SetScript("OnClick",function() wheel(nil,direction) end)
  end
  local function layout()
    p:SetWidth(math.max(p.groups and UI.MIN_GROUP_BODY_WIDTH or UI.MIN_BODY_WIDTH,view:GetWidth()))
    p:SetHeight(math.max(p.contentHeight or 1,view:GetHeight()))
    local maximum=math.max(0,p:GetHeight()-view:GetHeight())
    bar:SetMinMaxValues(0,maximum)
    bar:SetValue(clamp(bar:GetValue(),0,maximum))
    view:SetVerticalScroll(bar:GetValue())
  end
  p.Layout=layout
  p.pageId=id   -- 2.8.5: 설정 검색이 어느 페이지인지 찾을 때 씀
  p.ScrollToTop=function() bar:SetValue(0) end
  p.ScrollTo=function(offset)
    layout()
    local _,maximum=bar:GetMinMaxValues()
    bar:SetValue(clamp(offset or 0,0,maximum))
  end
  p.ScrollBy=function(delta) wheel(nil,delta) end
  view:SetScript("OnSizeChanged",layout)
  view:SetScript("OnShow",layout)
  host:Hide()
  self.pages[id]=p
  return p
end

function UI:BuildPages()
  if type(self.BuildHome)=="function" then self:BuildHome() end   -- 2.8.12 (HomeUI.lua)
  if not NT.FOREVER then self:BuildKick() end
  self:BuildGold()
  if not NT.FOREVER then self:BuildNSRT() end
  self:BuildMedia()
  self:BuildQOL()
  self:BuildTools()
  -- 2.5.8: 계정 달력 (Modules/Calendar/CalendarUI.lua)
  if not NT.FOREVER and type(self.BuildCalendar)=="function" then self:BuildCalendar() end
  if type(self.BuildCommands)=="function" then self:BuildCommands() end   -- 2.8.25 (CommandsUI.lua)
end

function UI:BuildNSRT()
  local p=self:NewPage("NSRT")
  p.contentHeight=540
  local NR=NT.NSRTImport
  local DIFF_LABEL={[14]="일반",[15]="영웅",[16]="신화"}

  local function currentSpecLabel()
    if type(GetSpecialization)~="function" or type(GetSpecializationInfo)~="function" then return "-" end
    local okIndex,specIndex=pcall(GetSpecialization)
    if not okIndex or not specIndex then return "-" end
    local okInfo,_,specName=pcall(GetSpecializationInfo,specIndex)
    if okInfo and type(specName)=="string" and specName~="" then return specName end
    return "-"
  end

  -- Main work area: paste once, inspect the automatic detection, then apply.
  local sec=self:Section(p,"NSRT 개인 메모","Lorrgs 등에서 복사한 메모를 붙여넣으면 보스 · 난이도 · 전문화를 자동 판별합니다.",-8,410)

  local conn=CreateFrame("Frame",nil,sec,"BackdropTemplate")
  conn:SetPoint("TOPRIGHT",-18,-9); conn:SetSize(112,22)
  self:Backdrop(conn,C.panel2,C.border)
  conn.label=self:Font(conn,8,"",C.muted); conn.label:SetPoint("CENTER")
  p.nsrtConnection=conn

  local pasteTitle=self:Font(sec,11,"메모 붙여넣기",C.text)
  pasteTitle:SetPoint("TOPLEFT",18,-56)
  local pasteHint=self:Font(sec,8,"Lorrgs · 공대 메모 · NSRT 형식 텍스트",C.muted)
  pasteHint:SetPoint("TOPRIGHT",-18,-58)

  local boxFrame=CreateFrame("Frame",nil,sec,"BackdropTemplate")
  boxFrame:SetPoint("TOPLEFT",18,-76); boxFrame:SetPoint("TOPRIGHT",-18,-76); boxFrame:SetHeight(216)
  self:Backdrop(boxFrame,C.panel2,C.border)
  boxFrame:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],0.76)

  local scroll=self:ScrollArea(boxFrame)   -- 2.8.9: 기본 스크롤 막대 → 니니툴 막대
  scroll:SetPoint("TOPLEFT",10,-10); scroll:SetPoint("BOTTOMRIGHT",-26,26)
  local edit=CreateFrame("EditBox",nil,scroll)
  edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject(ChatFontNormal)
  edit:SetWidth(820); scroll:HookScript("OnSizeChanged",function(self) edit:SetWidth(math.max(1,self:GetWidth())) end); edit:SetHeight(176); edit:SetTextInsets(4,4,4,4)
  edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
  scroll:SetScrollChild(edit)
  p.nsrtPaste=edit

  local countText=self:Font(boxFrame,8,"0줄",C.muted)
  countText:SetPoint("BOTTOMRIGHT",-12,7)
  p.nsrtCountText=countText

  -- Primary action button: intentionally large because this page has one main action.
  local applyBtn=CreateFrame("Button",nil,sec,"BackdropTemplate")
  applyBtn:SetPoint("TOPLEFT",18,-306); applyBtn:SetSize(310,66)
  self:Backdrop(applyBtn,C.panel2,C.border)
  applyBtn.bg=applyBtn:CreateTexture(nil,"BACKGROUND")
  applyBtn.bg:SetPoint("TOPLEFT",4,-3); applyBtn.bg:SetPoint("BOTTOMRIGHT",-4,3); applyBtn.bg:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0.18)
  applyBtn.title=self:Font(applyBtn,14,"NSRT 개인 메모에 적용",C.text)
  applyBtn.title:SetPoint("CENTER",0,8)
  applyBtn.sub=self:Font(applyBtn,8,"붙여넣기 → 자동 판별 → 개인 메모 저장",C.muted)
  applyBtn.sub:SetPoint("CENTER",0,-16)
  applyBtn:SetScript("OnEnter",function(self)
    self:SetBackdropBorderColor(C.accent[1],C.accent[2],C.accent[3],1)
    self.bg:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0.28)
  end)
  applyBtn:SetScript("OnLeave",function(self)
    self:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],0.9)
    self.bg:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],0.18)
  end)
  p.nsrtApplyButton=applyBtn

  -- Live detection card.  This does not write anything to NSRT; it only parses.
  local result=CreateFrame("Frame",nil,sec,"BackdropTemplate")
  result:SetPoint("TOPLEFT",344,-306); result:SetPoint("TOPRIGHT",-18,-306); result:SetHeight(66)
  self:Backdrop(result,C.panel2,C.border)
  result:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],0.72)
  p.nsrtResultCard=result

  local resultTitle=self:Font(result,9,"판별 결과",C.text)
  resultTitle:SetPoint("TOPLEFT",12,-6)

  local labels={"보스","난이도","전문화","적용 상태"}
  local fields={}
  for i,label in ipairs(labels) do
    local x=12+(i-1)*120
    local l=self:Font(result,7,label,C.muted); l:SetPoint("TOPLEFT",x,-23)
    local v=self:Font(result,9,"-",C.text); v:SetPoint("TOPLEFT",x,-41); v:SetWidth(i==4 and 96 or 100); v:SetJustifyH("LEFT")
    fields[i]=v
    if i<4 then
      local line=result:CreateTexture(nil,"ARTWORK")
      line:SetColorTexture(C.border[1],C.border[2],C.border[3],0.48)
      line:SetPoint("TOPLEFT",x+110,-24); line:SetSize(1,32)
    end
  end
  p.nsrtFields=fields

  -- 2.8.6: 보스 정보 없는 메모(Lorrgs 「Name:Unknown;」)용 보스 · 난이도 고르기. 그런 메모일 때만 보인다.
  local pickBoss, pickDiff
  local function bossPopup()
    if not UI.frame then return end
    if p.nsrtBossPopup and p.nsrtBossPopup:IsShown() then p.nsrtBossPopup:Hide(); return end
    if UI.activeDropdown and UI.activeDropdown~=p.nsrtBossPopup then UI.activeDropdown:Hide() end
    local list=NR and NR:RaidEncounters() or {}
    if #list==0 and NR and NR.lastEncounter then list={NR.lastEncounter} end
    if #list==0 then
      NT:Print("레이드 보스 목록을 못 읽었어요. 레이드에서 보스를 한 번 풀하면 그 보스가 기본으로 잡혀요.")
      return
    end
    local popup=p.nsrtBossPopup
    if not popup then
      popup=CreateFrame("Frame",nil,UI.frame,"BackdropTemplate")
      popup:SetFrameStrata("DIALOG")
      popup:SetFrameLevel((UI.frame:GetFrameLevel() or 1)+80)
      UI:Backdrop(popup,C.panel2,C.border)
      popup:SetWidth(240)
      popup.rows={}
      popup:SetScript("OnHide",function(self) if UI.activeDropdown==self then UI.activeDropdown=nil end end)
      p.nsrtBossPopup=popup
    end
    for _,r in ipairs(popup.rows) do r:Hide() end
    for i,item in ipairs(list) do
      local opt=popup.rows[i]
      if not opt then
        opt=CreateFrame("Button",nil,popup,"BackdropTemplate")
        opt:SetHeight(24)
        UI:Backdrop(opt,C.panel2,C.border)
        opt:SetBackdropColor(0,0,0,0); opt:SetBackdropBorderColor(0,0,0,0)
        opt.label=UI:Font(opt,9,"",C.text); opt.label:SetPoint("LEFT",8,0); opt.label:SetPoint("RIGHT",-8,0); opt.label:SetJustifyH("LEFT")
        opt:SetScript("OnEnter",function(self) self:SetBackdropColor(C.accent[1],C.accent[2],C.accent[3],0.12) end)
        opt:SetScript("OnLeave",function(self) self:SetBackdropColor(0,0,0,0) end)
        opt:SetScript("OnClick",function(self)
          local cur=NR:GetManualTarget()
          NR:SetManualTarget(self.item.encounterID,self.item.name,(cur and cur.difficultyID) or NR.manualDifficulty or 16)
          popup:Hide()
          p.nsrtResult=nil
          if p.nsrtRefreshPreview then p.nsrtRefreshPreview(false) end
        end)
        popup.rows[i]=opt
      end
      opt:ClearAllPoints()
      opt:SetPoint("TOPLEFT",4,-4-(i-1)*26); opt:SetPoint("TOPRIGHT",-4,-4-(i-1)*26)
      opt.item=item
      opt.label:SetText(item.name or tostring(item.encounterID))
      opt:Show()
    end
    popup:SetHeight(#list*26+8)
    popup:ClearAllPoints()
    popup:SetPoint("TOPRIGHT",pickBoss,"BOTTOMRIGHT",0,-4)
    popup:Show()
    UI.activeDropdown=popup
  end
  pickBoss=self:Button(result,"보스 고르기 ▼",120,20,bossPopup)
  pickBoss:SetPoint("TOPRIGHT",-74,-4)
  pickDiff=self:Button(result,"신화",56,20,function()
    local t=NR and NR:GetManualTarget()
    local cur=(t and t.difficultyID) or NR.manualDifficulty or 16
    local nxt=(cur==16 and 15) or (cur==15 and 14) or 16   -- 신화 → 영웅 → 일반
    NR:SetManualDifficulty(nxt)
    p.nsrtResult=nil
    if p.nsrtRefreshPreview then p.nsrtRefreshPreview(false) end
  end)
  pickDiff:SetPoint("TOPRIGHT",-12,-4)
  pickBoss:Hide(); pickDiff:Hide()
  p.nsrtPickBoss, p.nsrtPickDiff = pickBoss, pickDiff

  p.nsrtResultText=self:Font(sec,8,"",C.muted)
  p.nsrtResultText:SetPoint("TOPLEFT",344,-376)
  p.nsrtResultText:SetPoint("RIGHT",-18,0)
  p.nsrtResultText:SetJustifyH("LEFT")

  local refreshPreview
  refreshPreview=function(fromEdit)
    if not NR then return end
    local text=edit:GetText() or ""
    local _,lines=text:gsub("\n","\n")
    lines=(text=="" and 0 or lines+1)
    countText:SetText(tostring(lines).."줄")

    if fromEdit then
      p.nsrtResult=nil
      p.nsrtLastOK=nil
      p.nsrtAppliedText=nil
      p.nsrtLastApplied=nil
    end

    local status=NR:GetStatus() or ""
    local connected=(status=="NSRT 연결됨")
    conn.label:SetText(connected and "NSRT 연결됨" or "NSRT 미연결")
    local cc=connected and C.good or C.warn
    conn.label:SetTextColor(cc[1],cc[2],cc[3],1)
    conn:SetBackdropBorderColor(cc[1],cc[2],cc[3],0.55)

    local parsed,err,errCode=NR:ParsePaste(text)
    -- 2.8.6: 보스 정보 없는 메모면 보스 · 난이도 고르기 단추를 보인다
    local needPick=(parsed and parsed.manual) or errCode=="needBoss"
    pickBoss:SetShown(needPick and true or false); pickDiff:SetShown(needPick and true or false)
    if needPick then
      local t=NR:GetManualTarget()
      pickDiff.label:SetText(DIFF_LABEL[(t and t.difficultyID) or NR.manualDifficulty or 16] or "신화")
    elseif p.nsrtBossPopup then
      p.nsrtBossPopup:Hide()
    end
    if parsed then
      fields[1]:SetText(parsed.name or "-")
      fields[2]:SetText(DIFF_LABEL[parsed.difficultyID] or tostring(parsed.difficultyID or "-"))
      fields[3]:SetText((parsed.spec and parsed.spec.label) or currentSpecLabel())
      if p.nsrtLastOK and p.nsrtAppliedText==text then
        fields[4]:SetText("적용 완료")
        fields[4]:SetTextColor(C.good[1],C.good[2],C.good[3],1)
      else
        fields[4]:SetText("적용 대기")
        fields[4]:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1)
      end
      if p.nsrtResult and p.nsrtResult~="" then
        p.nsrtResultText:SetText(p.nsrtResult)
      elseif parsed.manual then
        p.nsrtResultText:SetText(string.format("|cffffd27a보스 정보가 없는 메모예요 · %s|r · %d개 리마인더 줄 · 맞는지 확인하고 적용하세요.",
          parsed.auto and "마지막 풀 보스로 채움 (다르면 「보스 고르기」)" or "고른 보스로 채움",#(parsed.rawLines or {})))
      else
        p.nsrtResultText:SetText(string.format("%d개 리마인더 줄 인식 · 원문 필드는 유지하고 전문화 tag만 정리합니다.",#(parsed.rawLines or {})))
      end
      applyBtn.title:SetTextColor(C.text[1],C.text[2],C.text[3],1)
      applyBtn.sub:SetTextColor(C.muted[1],C.muted[2],C.muted[3],1)
    else
      fields[1]:SetText("-"); fields[2]:SetText("-"); fields[3]:SetText("-")
      local last=p.nsrtLastApplied
      if text=="" and last then
        -- 2.6.7: 적용 성공 뒤 붙여넣기 칸은 비우고, 방금 적용한 결과는 그대로 보여 준다
        fields[1]:SetText(last.name or "-"); fields[2]:SetText(last.diff or "-"); fields[3]:SetText(last.spec or "-")
        fields[4]:SetText("적용 완료")
        fields[4]:SetTextColor(C.good[1],C.good[2],C.good[3],1)
        p.nsrtResultText:SetText((p.nsrtResult or "").."  |cff9aa4b2· 칸을 비웠어요 · 다음 메모를 바로 붙여넣으세요|r")
      elseif text=="" then
        fields[4]:SetText("붙여넣기 대기")
        fields[4]:SetTextColor(C.muted[1],C.muted[2],C.muted[3],1)
        p.nsrtResultText:SetText("메모를 붙여넣으면 이곳에 자동 판별 결과가 표시됩니다.")
      else
        fields[4]:SetText("확인 필요")
        fields[4]:SetTextColor(C.warn[1],C.warn[2],C.warn[3],1)
        p.nsrtResultText:SetText("|cffffaa55"..tostring(err or "형식을 확인해 주세요.").."|r")
      end
    end
  end

  p.nsrtRefreshPreview=refreshPreview

  edit:SetScript("OnTextChanged",function(self)
    local text=self:GetText() or ""
    local _,lines=text:gsub("\n","\n")
    lines=(text=="" and 0 or lines+1)
    self:SetHeight(math.max(176,lines*15+18))
    scroll:UpdateScrollChildRect()
    scroll.NiniUpdate()
    refreshPreview(not p.nsrtClearing)
  end)

  applyBtn:SetScript("OnClick",function()
    local text=edit:GetText() or ""
    local ok,msg=NR:Apply(text)
    p.nsrtResult=(ok and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t " or "|TInterface\\RaidFrame\\ReadyCheck-NotReady:12:12|t ")..tostring(msg or "")   -- 2.7.1: ✓ ✕ → 준비 확인 아이콘
    p.nsrtLastOK=ok and true or false
    p.nsrtAppliedText=ok and text or nil
    if ok then
      -- 2.6.7: 성공하면 붙여넣기 칸을 비우고 커서를 넣어 둔다 → 다음 메모를 바로 Ctrl+V (실패하면 고칠 수 있게 그대로 둠)
      local parsed=NR:ParsePaste(text)
      p.nsrtLastApplied=parsed and {
        name=parsed.name,
        diff=DIFF_LABEL[parsed.difficultyID] or tostring(parsed.difficultyID or "-"),
        spec=(parsed.spec and parsed.spec.label) or currentSpecLabel(),
      } or {name="-",diff="-",spec="-"}
      -- 2.8.6: 고른 보스는 한 번 쓰고 비운다 (다음 메모가 다른 보스인데 그대로 들어가지 않게 · 난이도는 기억)
      if NR.manualTarget then NR.manualTarget=nil end
      p.nsrtClearing=true
      edit:SetText("")
      p.nsrtClearing=nil
      edit:SetFocus()
    end
    refreshPreview(false)
  end)

  -- Slim one-line guide: keep the help visible without stealing paste-box height.
  local guide=CreateFrame("Frame",nil,p,"BackdropTemplate")
  guide:SetPoint("TOPLEFT",16,-426); guide:SetPoint("TOPRIGHT",-16,-426); guide:SetHeight(46)
  self:Backdrop(guide,C.panel,C.border)
  guide:SetBackdropColor(C.panel[1],C.panel[2],C.panel[3],0.60)
  local guideTitle=self:Font(guide,9,"이렇게 사용하세요",C.text); guideTitle:SetPoint("LEFT",14,0)
  local guideFlow=self:Font(guide,9,"1  붙여넣기    →    2  자동 판별    →    3  NSRT 적용",C.muted)
  guideFlow:SetPoint("LEFT",guideTitle,"RIGHT",24,0)
  guideFlow:SetPoint("RIGHT",-14,0)
  guideFlow:SetJustifyH("LEFT")

  -- 2.7.2: NSRT 메모 보관함 (개인 + 공용). 나오 프로필을 새로 받아 NSRT 프로필이 바뀌면 넣을지 고르는 창을 띄운다.
  local vault=CreateFrame("Frame",nil,p,"BackdropTemplate")
  vault:SetPoint("TOPLEFT",16,-480); vault:SetPoint("TOPRIGHT",-16,-480); vault:SetHeight(46)
  self:Backdrop(vault,C.panel,C.border)
  vault:SetBackdropColor(C.panel[1],C.panel[2],C.panel[3],0.60)
  local vaultTitle=self:Font(vault,9,"메모 보관함",C.text); vaultTitle:SetPoint("LEFT",14,0)
  local vaultText=self:Font(vault,8,"",C.muted)
  vaultText:SetPoint("LEFT",vaultTitle,"RIGHT",24,0)
  vaultText:SetPoint("RIGHT",-150,0)
  vaultText:SetJustifyH("LEFT")
  p.nsrtVaultText=vaultText
  local vaultBtn=self:Button(vault,"메모 고르기",120,24,function()
    if not NR or type(NR.OpenRestorePicker)~="function" or not NR:IsNSRTLoaded() then return end
    pcall(NR.SnapshotVault,NR)
    local ok,n=pcall(NR.OpenRestorePicker,NR,true)
    if ok and n==0 then NT:Print("지금 NSRT 프로필에 보관한 메모가 모두 있어요.") end
    if p.RefreshVault then p.RefreshVault() end
  end)
  vaultBtn:SetPoint("RIGHT",-14,0)
  p.RefreshVault=function()
    if not NR or type(NR.VaultCount)~="function" or not NR:IsNSRTLoaded() then
      vaultText:SetText("NSRT가 켜져 있을 때 사용할 수 있어요.")
      return
    end
    local personal,shared,prof=NR:VaultCount()
    local missing=#NR:MissingNotes(true)
    vaultText:SetText(string.format("개인 %d · 공용 %d 보관 중 · NSRT 프로필: %s · 이 프로필에 없는 메모 %d개",personal,shared,tostring(prof),missing))
  end

  p.Refresh=function()
    refreshPreview(false)
    p.RefreshVault()
  end
  refreshPreview(false)
  p.RefreshVault()
end

-- 2.18.2: 차단 디버그 기록 (저장됨 · 복사용)
function UI:ShowKickLog()
  local d=NT:GetKickDB()
  local log=d and type(d.debugLog)=="table" and d.debugLog or {}
  local f=self.kickLogFrame
  if not f then
    f=CreateFrame("Frame","NiniToolsKickLog",UIParent,"BackdropTemplate")
    f:SetSize(620,460); f:SetPoint("CENTER",0,40)
    f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",f.StartMoving); f:SetScript("OnDragStop",f.StopMovingOrSizing)
    self:Backdrop(f,C.bg,C.border)
    tinsert(UISpecialFrames,"NiniToolsKickLog")
    local title=self:Font(f,13,"차단 디버그 기록",C.text); title:SetPoint("TOPLEFT",16,-14)
    f.sub=self:Font(f,8,"",C.muted); f.sub:SetPoint("TOPLEFT",16,-36); f.sub:SetPoint("RIGHT",-16,0); f.sub:SetJustifyH("LEFT")
    local close=self:Button(f,"×",24,24,function() f:Hide() end); close:SetWidth(24); close:SetPoint("TOPRIGHT",-8,-8)
    local clear=self:Button(f,"비우기",72,24,function() local k=NT:GetKickDB(); if k then k.debugLog={} end; UI:ShowKickLog() end)
    clear:SetPoint("TOPRIGHT",-40,-8)
    local box=CreateFrame("Frame",nil,f,"BackdropTemplate")
    box:SetPoint("TOPLEFT",14,-58); box:SetPoint("BOTTOMRIGHT",-14,14)
    self:Backdrop(box,C.panel,C.border)
    local scroll=self:ScrollArea(box)
    scroll:SetPoint("TOPLEFT",8,-8); scroll:SetPoint("BOTTOMRIGHT",-22,8)
    local edit=CreateFrame("EditBox",nil,scroll)
    edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(556); edit:SetTextInsets(2,2,2,2)
    edit:SetScript("OnEscapePressed",function(s) s:ClearFocus() end)
    edit:SetScript("OnTextChanged",function(s,user) if user and s:GetText()~=f.copyText then s:SetText(f.copyText); s:HighlightText() end end)
    scroll:SetScrollChild(edit)
    f.scroll,f.edit=scroll,edit
    self.kickLogFrame=f
  end
  f.sub:SetText((d and d.debug) and "디버그 켜짐 · 최근 800줄까지 저장 · 전체 선택됨 → Ctrl+C" or "디버그 꺼짐 · 「차단 디버그」 를 켜면 그때부터 저장됩니다")
  f.copyText=#log>0 and ("NiniTools "..tostring(NT.VERSION).." 차단 디버그 기록\n"..table.concat(log,"\n")) or "저장된 기록이 없습니다."
  f:Show()
  f.edit:SetText(f.copyText); f.edit:SetHeight(math.max(10,(#log+3)*16))
  f.edit:SetFocus(); f.edit:HighlightText()
  f.scroll:SetVerticalScroll(0); if f.scroll.NiniUpdate then f.scroll.NiniUpdate() end
end

-- 2.7.2: NSRT 메모 넣기 창. 지금 NSRT 프로필에 없는 보관 메모를 골라서 넣는다.
-- 2.8.9: 보스 풀 애드온 부하 기록 보기 (최근 풀부터 · 풀마다 부하 큰 애드온 5개)
function UI:ShowPerfLog()
  local AP=NT.AddonPerf
  if not AP or type(AP.GetDB)~="function" then return end
  local f=self.perfLogFrame
  if not f then
    f=CreateFrame("Frame","NiniToolsPerfLog",UIParent,"BackdropTemplate")
    f:SetSize(620,460); f:SetPoint("CENTER",0,40)
    f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",f.StartMoving); f:SetScript("OnDragStop",f.StopMovingOrSizing)
    self:Backdrop(f,C.bg,C.border)
    tinsert(UISpecialFrames,"NiniToolsPerfLog")
    f.title=self:Font(f,13,"보스 풀 애드온 부하 기록",C.text); f.title:SetPoint("TOPLEFT",16,-14)
    f.sub=self:Font(f,8,"",C.muted); f.sub:SetPoint("TOPLEFT",16,-36); f.sub:SetPoint("RIGHT",-44,0); f.sub:SetJustifyH("LEFT")
    local close=self:Button(f,"×",24,24,function() f:Hide() end); close:SetWidth(24); close:SetPoint("TOPRIGHT",-8,-8)
    local box=CreateFrame("Frame",nil,f,"BackdropTemplate")
    box:SetPoint("TOPLEFT",14,-58); box:SetPoint("BOTTOMRIGHT",-14,14)
    self:Backdrop(box,C.panel,C.border)
    local scroll=self:ScrollArea(box)
    scroll:SetPoint("TOPLEFT",8,-8); scroll:SetPoint("BOTTOMRIGHT",-22,8)
    local content=CreateFrame("Frame",nil,scroll); content:SetSize(560,10)
    scroll:SetScrollChild(content)
    f.scroll=scroll; f.content=content
    f.text=self:Font(content,9,"",C.text)
    f.text:SetPoint("TOPLEFT",2,-2); f.text:SetWidth(552); f.text:SetJustifyH("LEFT"); f.text:SetJustifyV("TOP")
    if f.text.SetSpacing then f.text:SetSpacing(3) end
    -- 2.8.10: 복사용 글 — 색 없는 글을 고를 수 있는 글 칸에 넣어 Ctrl+A · Ctrl+C 로 복사
    local edit=CreateFrame("EditBox",nil,scroll)
    edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(556); edit:SetTextInsets(2,2,2,2)
    edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    edit:SetScript("OnTextChanged",function(self,user)   -- 읽기 전용: 고쳐도 원래 글로 되돌림
      if user and f.copyText and self:GetText()~=f.copyText then self:SetText(f.copyText); self:HighlightText() end
    end)
    edit:Hide()
    f.edit=edit
    local copyBtn
    copyBtn=self:Button(f,"복사용 글",96,24,function()
      f.copyMode=not f.copyMode
      if f.copyMode then
        f.text:Hide(); scroll:SetScrollChild(edit); edit:Show()
        edit:SetText(f.copyText or ""); edit:SetHeight(math.max(10,(f.text:GetStringHeight() or 0)*1.6+40))
        edit:SetFocus(); edit:HighlightText()
        copyBtn.label:SetText("보기로 돌아가기")
        f.sub:SetText("전체 선택됨 · Ctrl+C 로 복사 (선택이 풀리면 Ctrl+A) · 모든 애드온이 들어 있습니다")
      else
        edit:ClearFocus(); edit:Hide(); scroll:SetScrollChild(content); f.text:Show()
        copyBtn.label:SetText("복사용 글")
        f.sub:SetText(f.subText or "")
      end
      scroll:SetVerticalScroll(0); if scroll.NiniUpdate then scroll.NiniUpdate() end
    end)
    copyBtn:SetWidth(120); copyBtn:SetPoint("TOPRIGHT",-40,-8)
    f.copyBtn=copyBtn
    self.perfLogFrame=f
  end
  local DIFF={[14]="일반",[15]="영웅",[16]="신화",[17]="공찾"}
  local pulls=AP.GetDB().pulls or {}
  local lines={}
  local plain={}   -- 2.8.10: 복사용 (색 없음 · 애드온 전부)
  local shown=0
  for i=#pulls,math.max(1,#pulls-39),-1 do
    local pl=pulls[i]
    shown=shown+1
    plain[#plain+1]=string.format("%s  %s %s · %s · %s초 · 애드온 합계 평균 %.1fms · %s %s",
      tostring(pl.at or "?"),tostring(pl.name or pl.enc or "?"),DIFF[tonumber(pl.diff) or 0] or "",
      pl.success and "킬" or "전멸",tostring(pl.dur or "?"),tonumber(pl.allAvg) or 0,tostring(pl.char or ""),tostring(pl.spec or ""))
    lines[#lines+1]=string.format("|cffF4B23A%s|r  %s %s · %s · %s초 · 애드온 합계 평균 %.1fms",
      tostring(pl.at or "?"),tostring(pl.name or pl.enc or "?"),DIFF[tonumber(pl.diff) or 0] or "",
      pl.success and "|cff59e58c킬|r" or "|cffff8a80전멸|r",tostring(pl.dur or "?"),tonumber(pl.allAvg) or 0)
    if pl.spec or pl.char then lines[#lines+1]="   |cff7d94a8"..tostring(pl.char or "").." "..tostring(pl.spec or "").."|r" end
    if pl.error then
      lines[#lines+1]="   |cffffc857"..tostring(pl.error).."|r"
      plain[#plain+1]="   "..tostring(pl.error)
    elseif type(pl.addons)~="table" or #pl.addons==0 then
      lines[#lines+1]="   |cff7d94a8눈에 띄는 부하 없음|r"
      plain[#plain+1]="   눈에 띄는 부하 없음"
    else
      local rows={}
      for _,r in ipairs(pl.addons) do rows[#rows+1]=r end
      table.sort(rows,function(x,y)   -- 끊김(50ms 넘음) 많은 순 → 평균 큰 순
        local a50,b50=tonumber(x.n50) or 0,tonumber(y.n50) or 0
        if a50~=b50 then return a50>b50 end
        return (tonumber(x.avg) or 0)>(tonumber(y.avg) or 0)
      end)
      for j,r in ipairs(rows) do
        plain[#plain+1]=string.format("   %d. %s  평균 %.2fms%s · 5ms 넘음 %d · 50ms 넘음 %d · 100ms 넘음 %d",
          j,tostring(r.a or "?"),tonumber(r.avg) or 0,(pl.peakPerPull and r.peak) and string.format(" · 이번 풀 최대 %.1fms",tonumber(r.peak) or 0) or "",
          tonumber(r.n5) or 0,tonumber(r.n50) or 0,tonumber(r.n100) or 0)
      end
      for j,r in ipairs(rows) do
        if j>5 then break end
        local n50,n100=tonumber(r.n50) or 0,tonumber(r.n100) or 0
        local spike=""
        if n50>0 or n100>0 then
          spike=string.format("  |cffff8a80끊김: 50ms 넘음 %d번%s|r",n50,n100>0 and (" · 100ms 넘음 "..n100.."번") or "")
        elseif (tonumber(r.n5) or 0)>0 then
          spike=string.format("  |cff7d94a85ms 넘음 %d번|r",tonumber(r.n5) or 0)
        end
        lines[#lines+1]=string.format("   %d. %s  평균 %.2fms%s%s",j,tostring(r.a or "?"),tonumber(r.avg) or 0,
          (pl.peakPerPull and r.peak) and string.format(" · 이번 풀 최대 %.1fms",tonumber(r.peak) or 0) or "",spike)
      end
    end
    lines[#lines+1]=" "
    plain[#plain+1]=""
  end
  if shown==0 then lines[1]="아직 기록이 없습니다. 기록을 켜 두면 보스 풀이 끝날 때마다 한 줄씩 쌓입니다." end
  f.copyText="NiniTools 보스 풀 애드온 부하 기록 ("..tostring(NT.VERSION)..")\n\n"..table.concat(plain,"\n")
  f.subText=string.format("최근 풀부터 %d개 (저장 %d개) · 「끊김」 = 그 애드온 때문에 한 프레임이 50ms 넘게 걸린 횟수",shown,#pulls)
  if f.copyMode then f.copyBtn:GetScript("OnClick")(f.copyBtn) end   -- 다시 열면 보기 화면부터
  f.sub:SetText(f.subText)
  f.text:SetText(table.concat(lines,"\n"))
  f.content:SetHeight(math.max(10,(f.text:GetStringHeight() or 0)+8))
  f:Show()
  if f.scroll.NiniUpdate then f.scroll:SetVerticalScroll(0); f.scroll.NiniUpdate() end
end

function UI:ShowNoteRestore(list, profileName)
  local NR=NT.NSRTImport
  if not NR or type(list)~="table" or #list==0 then return end
  local f=self.noteRestoreFrame
  if not f then
    f=CreateFrame("Frame","NiniToolsNoteRestore",UIParent,"BackdropTemplate")
    f:SetSize(460,420); f:SetPoint("CENTER",0,60)
    f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",f.StartMoving); f:SetScript("OnDragStop",f.StopMovingOrSizing)
    self:Backdrop(f,C.bg,C.border)
    tinsert(UISpecialFrames,"NiniToolsNoteRestore")
    f.title=self:Font(f,13,"NSRT 메모 넣기",C.text); f.title:SetPoint("TOPLEFT",16,-14)
    f.sub=self:Font(f,8,"",C.muted); f.sub:SetPoint("TOPLEFT",16,-36); f.sub:SetPoint("RIGHT",-16,0); f.sub:SetJustifyH("LEFT")
    local close=self:Button(f,"×",24,24,function() f:Hide() end); close:SetWidth(24); close:SetPoint("TOPRIGHT",-8,-8)   -- 2.8.9

    local box=CreateFrame("Frame",nil,f,"BackdropTemplate")
    box:SetPoint("TOPLEFT",14,-58); box:SetPoint("BOTTOMRIGHT",-14,86)
    self:Backdrop(box,C.panel,C.border)
    local scroll=self:ScrollArea(box)   -- 2.8.9
    scroll:SetPoint("TOPLEFT",6,-6); scroll:SetPoint("BOTTOMRIGHT",-22,6)
    f.scroll=scroll
    local content=CreateFrame("Frame",nil,scroll); content:SetSize(380,10)
    scroll:SetScrollChild(content)
    f.content=content; f.rows={}

    f.allBtn=self:Button(f,"모두 선택",96,24,function()
      local any=false
      for _,r in ipairs(f.rows) do if r:IsShown() and not r.check:GetChecked() then any=true end end
      for _,r in ipairs(f.rows) do if r:IsShown() then r.check:SetChecked(any) end end
      f.UpdateCount()
    end)
    f.allBtn:SetPoint("BOTTOMLEFT",14,52)
    f.count=self:Font(f,8,"",C.muted); f.count:SetPoint("LEFT",f.allBtn,"RIGHT",12,0)

    f.okBtn=self:Button(f,"선택한 메모 넣기",200,32,function()
      local chosen={}
      for i,item in ipairs(f.items or {}) do
        local r=f.rows[i]
        if r and r.check:GetChecked() then chosen[item.key]=true end
      end
      local ok,put,skip=pcall(NR.RestoreNotes,NR,chosen,f.items)
      if ok then
        NT:Print(string.format("NSRT 프로필 「%s」에 메모 %d개를 넣었어요%s.",tostring(f.profile),put,skip>0 and (" · "..skip.."개는 이 프로필에서 안 넣기로 둠") or ""))
        if type(NR.SyncActivePointers)=="function" then pcall(NR.SyncActivePointers) end
      else
        NT:Print("메모 넣기 실패: "..tostring(put))
      end
      f:Hide()
      local page=UI.pages and UI.pages.NSRT
      if page and page.RefreshVault then page.RefreshVault() end
    end)
    f.okBtn:SetPoint("BOTTOMRIGHT",-14,14)
    f.laterBtn=self:Button(f,"나중에",96,32,function() f:Hide() end)
    f.laterBtn:SetPoint("RIGHT",f.okBtn,"LEFT",-8,0)
    f.hint=self:Font(f,7,"체크 해제한 메모는 이 프로필에서 다시 묻지 않아요 · 「나중에」는 다음 접속 때 다시 물어요",C.muted)
    f.hint:SetPoint("BOTTOMLEFT",14,20); f.hint:SetPoint("RIGHT",f.laterBtn,"LEFT",-8,0); f.hint:SetJustifyH("LEFT")
    f:SetScript("OnHide",function(self) if NR.DismissPrompt then NR.DismissPrompt(self.profile) end end)

    f.UpdateCount=function()
      local n=0
      for _,r in ipairs(f.rows) do if r:IsShown() and r.check:GetChecked() then n=n+1 end end
      f.count:SetText(string.format("%d / %d개 선택",n,#(f.items or {})))
    end
    self.noteRestoreFrame=f
  end

  local DIFF={[14]="일반",[15]="영웅",[16]="신화"}
  f.items=list; f.profile=profileName
  f.sub:SetText(string.format("지금 NSRT 프로필 「%s」에 없는 메모예요. 넣을 메모만 체크하세요. 같은 이름 메모는 덮어쓰지 않아요.",tostring(profileName)))
  local ROW=24
  for i,item in ipairs(list) do
    local r=f.rows[i]
    if not r then
      r=CreateFrame("Frame",nil,f.content); r:SetSize(380,ROW)
      r:SetPoint("TOPLEFT",0,-(i-1)*ROW)
      r.check=self:CheckBox(r,16)   -- 2.8.9
      r.check:SetPoint("LEFT",5,0)
      r.check:SetScript("OnClick",function() f.UpdateCount() end)
      r.tag=self:Font(r,8,"",C.muted); r.tag:SetPoint("LEFT",30,0); r.tag:SetWidth(34); r.tag:SetJustifyH("LEFT")
      r.name=self:Font(r,9,"",C.text); r.name:SetPoint("LEFT",66,0); r.name:SetPoint("RIGHT",-4,0); r.name:SetJustifyH("LEFT")
      f.rows[i]=r
    end
    r.tag:SetText(item.kind=="s" and self:ColorText("공용",C.warn) or self:ColorText("개인",C.accent))
    local extra=item.diff and DIFF[item.diff] and (" |cff7d94a8· "..DIFF[item.diff].."|r") or ""
    if item.skipped then extra=extra.." |cff7d94a8· 안 넣기로 둔 메모|r" end
    r.name:SetText(item.name..extra)
    r.check:SetChecked(not item.skipped)
    r:Show()
  end
  for i=#list+1,#f.rows do f.rows[i]:Hide() end
  f.content:SetHeight(math.max(10,#list*ROW))
  if f.scroll and f.scroll.NiniUpdate then f.scroll.NiniUpdate() end
  f.UpdateCount()
  f:Show()
end

function UI:BuildKick()
  local p=self:NewPage("KICK")
  p.kickRows={}
  local get=function() return NT:GetKickDB() end
  self:PrepareAccordionPage(p)

  -- 1) Interrupt assignment / rotation -------------------------------------------------
  local assign=self:AccordionSection(p,"assign","차단 담당 / 로테이션","브리핑을 받으면 자동 반영 · 필요하면 직접 수정",172,true)
  p.kickEnabled=self:Toggle(assign.body,"NiniKick 사용","enabled",get,nil,-8)
  p.kickRows[#p.kickRows+1]=p.kickEnabled

  local markerItems={}
  for i=1,8 do
    local names=(_G.NiniKick and _G.NiniKick.MARKER_NAMES) or {}
    markerItems[i]={text="",value=i,width=36,marker=i,tooltip=names[i] or tostring(i)}
  end
  p.markerRow=self:ChoiceRow(assign.body,"담당 징표",-50,markerItems,
    function(v) local c=_G.NiniKick and _G.NiniKick.GetInterruptConfig and _G.NiniKick.GetInterruptConfig(); return c and c.marker==v end,
    function(v) if _G.NiniKick and _G.NiniKick.SetInterruptMarker then _G.NiniKick.SetInterruptMarker(v) end end)
  p.rotaSizeRow=self:ChoiceRow(assign.body,"로테 인원",-90,{{text="없음",value=1,width=62},{text="2인",value=2},{text="3인",value=3}},
    function(v)
      local c=_G.NiniKick and _G.NiniKick.GetInterruptConfig and _G.NiniKick.GetInterruptConfig()
      if not c then return false end
      if v==1 then return c.rotationEnabled==false end
      return c.rotationEnabled==true and c.size==v
    end,
    function(v) if _G.NiniKick and _G.NiniKick.SetRotationSize then _G.NiniKick.SetRotationSize(v) end end)
  p.rotaOrderRow=self:ChoiceRow(assign.body,"내 순서",-130,{{text="1차단",value=1},{text="2차단",value=2},{text="3차단",value=3}},
    function(v) local c=_G.NiniKick and _G.NiniKick.GetInterruptConfig and _G.NiniKick.GetInterruptConfig(); return c and c.order==v end,
    function(v) if _G.NiniKick and _G.NiniKick.SetInterruptOrder then _G.NiniKick.SetInterruptOrder(v) end end)

  -- 2) M+ automation / interrupt --------------------------------------------------------
  local automation=self:AccordionSection(p,"automation","차단 알림 / 쐐기 자동화","브리핑 감지 · 인사 · 오토",372,false)
  -- These are grouped together because they all automate the M+ flow.
  local autoRows={}
  autoRows[1]=self:Toggle(automation.body,"자동 브리핑 감지","autoBriefing",get,nil,-8)
  autoRows[2]=self:Toggle(automation.body,"NiniKick 차단 알림 사용","interruptEnabled",get,nil,-48)
  autoRows[3]=self:Toggle(automation.body,"파티 입장 인사 · 안녕하세요.","partyGreetingEnabled",get,nil,-88)
  autoRows[4]=self:Toggle(automation.body,"쐐기 완료 인사 · 수고하셨습니다.","goodbyeEnabled",get,nil,-128)
  for _,row in ipairs(autoRows) do p.kickRows[#p.kickRows+1]=row end
  p.autoMacroRow=self:Toggle(automation.body,"오토","autoInterruptMacroEnabled",get,function(v)
    if v and _G.NiniKick and _G.NiniKick.UpdateAutoInterruptMacro then _G.NiniKick.UpdateAutoInterruptMacro(true) end
  end,-168)
  p.autoMacroRow.sub=self:Font(p.autoMacroRow,8,"브리핑 감지 시 차단 오더 자동 갱신",C.muted)
  p.autoMacroRow.sub:SetPoint("LEFT",p.autoMacroRow.text,"RIGHT",12,0)
  p.autoMacroRow.sub:SetPoint("RIGHT",p.autoMacroRow.switch,"LEFT",-14,0)
  p.autoMacroRow.sub:SetJustifyH("LEFT")
  p.kickRows[#p.kickRows+1]=p.autoMacroRow
  -- 2.17.2: EXBoss(Naowh 프로필) 쓰레기 시전 Kick 소리 — 2.18.1: 주시가 있으면 내 순번에만
  p.exbossKickGateRow=self:Toggle(automation.body,"EXBoss Kick 소리 · 주시가 있으면 내 순번에만","exbossKickFocusGate",get,nil,-208)
  p.exbossKickGateRow.sub=self:Font(p.exbossKickGateRow,8,"주시 없을 때는 그대로",C.muted)
  p.exbossKickGateRow.sub:SetPoint("LEFT",p.exbossKickGateRow.text,"RIGHT",12,0)
  p.exbossKickGateRow.sub:SetPoint("RIGHT",p.exbossKickGateRow.switch,"LEFT",-14,0)
  p.exbossKickGateRow.sub:SetJustifyH("LEFT")
  p.kickRows[#p.kickRows+1]=p.exbossKickGateRow
  -- 2.18.2: 끊을 수 없는(스턴으로만 끊는) 시전에는 조용히
  p.kickOnlyRow=self:Toggle(automation.body,"차단 되는 시전만 알림 (음성)","kickOnlyInterruptible",get,nil,-248)
  p.kickOnlyRow.sub=self:Font(p.kickOnlyRow,8,"스턴으로만 끊는 시전엔 조용 · 쐐기에선 Kick 소리 대신 TTS 「차단」",C.muted)
  p.kickOnlyRow.sub:SetPoint("LEFT",p.kickOnlyRow.text,"RIGHT",12,0)
  p.kickOnlyRow.sub:SetPoint("RIGHT",p.kickOnlyRow.switch,"LEFT",-14,0)
  p.kickOnlyRow.sub:SetJustifyH("LEFT")
  p.kickRows[#p.kickRows+1]=p.kickOnlyRow
  p.kickMarkedRow=self:Toggle(automation.body,"징표 있는 주시만 내가 맡음","kickMarkedFocusOnly",get,nil,-288)
  p.kickMarkedRow.sub=self:Font(p.kickMarkedRow,8,"징표 없는 주시 · 주시 없음 = EXBoss 프로필 소리 그대로",C.muted)
  p.kickMarkedRow.sub:SetPoint("LEFT",p.kickMarkedRow.text,"RIGHT",12,0)
  p.kickMarkedRow.sub:SetPoint("RIGHT",p.kickMarkedRow.switch,"LEFT",-14,0)
  p.kickMarkedRow.sub:SetJustifyH("LEFT")
  p.kickRows[#p.kickRows+1]=p.kickMarkedRow
  p.autoMacroRefresh=self:Button(automation.body,"오토 갱신",112,26,function()
    if _G.NiniKick and _G.NiniKick.UpdateAutoInterruptMacro then _G.NiniKick.UpdateAutoInterruptMacro(false,true) end   -- 2.13.1: 직접 누름 = 덮어쓰기 허용
    UI:RefreshVisiblePage()
  end)
  p.autoMacroRefresh:SetPoint("BOTTOMLEFT",18,12)
  local autoNote=self:Font(automation.body,8,"차단음: NiniTools Naowh Kick 고정 · 액션바 배치는 변경하지 않습니다.",C.muted)
  autoNote:SetPoint("BOTTOMLEFT",216,18); autoNote:SetPoint("RIGHT",-18,0); autoNote:SetJustifyH("LEFT")

  -- 3) Important mob marker -------------------------------------------------------------
  local important=self:AccordionSection(p,"important","중요몹 ! 표시","쐐기 · 추종자 던전 · 레이드 중요 시전을 이름표 느낌표로 강조",516,false)
  local impLeft=CreateFrame("Frame",nil,important.body)
  impLeft:SetPoint("TOPLEFT",0,0); impLeft:SetPoint("BOTTOMLEFT",0,0); impLeft:SetWidth(450)
  p.importantRow=self:Toggle(impLeft,"중요몹 ! 표시 사용","importantCastMarkerEnabled",get,function(v)
    if _G.NiniKick and _G.NiniKick.SetDisplayOption then _G.NiniKick.SetDisplayOption("importantCastMarkerEnabled",v) end
  end,-8)

  p.importantSizeRow=self:SliderRow(impLeft,"아이콘 크기",-50,70,140,5,function()
    return math.floor((tonumber(get().importantCastMarkerScale) or 1)*100+.5)
  end,function(v)
    local d=get(); d.importantCastMarkerScale=math.max(.70,math.min(1.40,(tonumber(v) or 100)/100))
    if _G.NiniKick and _G.NiniKick.RefreshImportantCastStyle then _G.NiniKick.RefreshImportantCastStyle() end
  end,function(v) return math.floor((tonumber(v) or 100)+.5).."%" end)

  -- 2.6.3: 위치 = 체력바 위 가운데 기준 + X · Y 이동 (막대 · 숫자 입력)
  local range=(_G.NiniKick and _G.NiniKick.IMPORTANT_CAST_OFFSET_RANGE) or {xMin=-200,xMax=200,yMin=-80,yMax=160}
  local function offsetGetter(key)
    return function()
      if _G.NiniKick and _G.NiniKick.ImportantCastMigratePosition then pcall(_G.NiniKick.ImportantCastMigratePosition) end
      local d=get() or {}
      return math.floor((tonumber(d[key]) or 0)+.5)
    end
  end
  local function offsetSetter(key)
    return function(v)
      local d=get(); if not d then return end
      d[key]=math.floor((tonumber(v) or 0)+.5)
      if _G.NiniKick and _G.NiniKick.RefreshImportantCastAnchor then pcall(_G.NiniKick.RefreshImportantCastAnchor) end
      if p.importantPreview then p.importantPreview:Refresh() end
    end
  end
  p.importantOffsetXRow=self:SliderRow(impLeft,"좌우 (X)",-90,range.xMin,range.xMax,1,offsetGetter("importantCastOffsetX"),offsetSetter("importantCastOffsetX"),nil,{editable=true})
  p.importantOffsetYRow=self:SliderRow(impLeft,"위아래 (Y)",-126,range.yMin,range.yMax,1,offsetGetter("importantCastOffsetY"),offsetSetter("importantCastOffsetY"),nil,{editable=true})

  -- 2.6.6: 느낌표 그림(클래식/기울임)과 움직임(스타일)을 따로 고른다 · 카드도 지금 고른 조합으로 보여 줌
  local function curStyle() local d=get() or {}; return d.importantCastMarkerStyle, d.importantCastMarkerShape, d.importantCastRim~=false end
  local function refreshMarker() if _G.NiniKick and _G.NiniKick.RefreshImportantCastStyle then _G.NiniKick.RefreshImportantCastStyle() end end
  local shapeItems={}
  for _,id in ipairs(NT.IMPORTANT_CAST_SHAPE_ORDER or {"CLASSIC","SLANT"}) do
    local sh=NT.IMPORTANT_CAST_SHAPES and NT.IMPORTANT_CAST_SHAPES[id]
    local st,_,halo=curStyle()
    shapeItems[#shapeItems+1]={text=(sh and sh.label) or id,value=id,width=96,preset=NT:GetImportantCastStyle(st,id,halo)}
  end
  p.importantShapeRow=self:StyleCardRow(impLeft,"느낌표 그림",-164,shapeItems,
    function(v) return select(3,NT:GetImportantCastStyle(curStyle()))==v end,
    function(v) get().importantCastMarkerShape=v; refreshMarker() end)
  local styleItems={}
  for _,id in ipairs(NT.IMPORTANT_CAST_STYLE_ORDER or {"PREMIUM","PULSE","EMPHASIS"}) do
    local base=NT.IMPORTANT_CAST_STYLES and NT.IMPORTANT_CAST_STYLES[id]
    local _,sh,halo=curStyle()
    styleItems[#styleItems+1]={text=(base and base.label) or id,value=id,width=96,preset=NT:GetImportantCastStyle(id,sh,halo)}
  end
  p.importantStyleRow=self:StyleCardRow(impLeft,"표시 스타일",-248,styleItems,
    function(v) return select(2,NT:GetImportantCastStyle(get().importantCastMarkerStyle))==v end,
    function(v) get().importantCastMarkerStyle=v; refreshMarker() end)
  local impNote=self:Font(impLeft,8,"기본형=제자리 · 펄스형=박동 · 강조형=팽창",C.muted)
  impNote:SetPoint("TOPLEFT",18,-330); impNote:SetPoint("RIGHT",-12,0); impNote:SetJustifyH("LEFT")
  p.importantHaloRow=self:Toggle(impLeft,"「!」 흰 외곽선 (아주 얇게 · 60%)","importantCastRim",get,function() refreshMarker() end,-348)

  -- 2.6.2: 추종자 던전에서도 표시 (차단 순번·음성은 쐐기에서만) + 이름표에 띄워 보는 테스트
  p.importantFollowerRow=self:Toggle(impLeft,"추종자 던전에서도 표시","importantCastFollowerEnabled",get,function()
    if _G.NiniKick and _G.NiniKick.ImportantCastRefreshAll then pcall(_G.NiniKick.ImportantCastRefreshAll) end
  end,-390)
  -- 2.6.9: 레이드에서도 표시 (게임이 「중요」로 표시한 시전 · 차단 순번·음성은 쐐기에서만)
  p.importantRaidRow=self:Toggle(impLeft,"레이드에서도 표시","importantCastRaidEnabled",get,function()
    if _G.NiniKick and _G.NiniKick.ImportantCastRefreshAll then pcall(_G.NiniKick.ImportantCastRefreshAll) end
  end,-412)
  -- 2.18.2: 맡은 주시가 없을 때 「!」 시전에 음성
  p.importantVoiceRow=self:Toggle(impLeft,"주시 없을 때 「!」 시전에 「차단」 음성","kickImportantNoFocus",get,function(v)
    if _G.NiniKick and _G.NiniKick.SetDisplayOption then _G.NiniKick.SetDisplayOption("kickImportantNoFocus",v) end
  end,-434)
  local bangTest=self:Button(impLeft,"이름표에 띄워 보기 (10초)",186,24,function()
    NT:CallSlash("NINIKICK","bang test 10")
  end)
  bangTest:SetPoint("TOPLEFT",18,-480)
  local posReset=self:Button(impLeft,"위치 초기화",96,24,function()
    local d=get(); if not d then return end
    d.importantCastOffsetX,d.importantCastOffsetY=0,0
    if _G.NiniKick and _G.NiniKick.RefreshImportantCastAnchor then pcall(_G.NiniKick.RefreshImportantCastAnchor) end
    UI:RefreshVisiblePage()
  end)
  posReset:SetPoint("LEFT",bangTest,"RIGHT",8,0)
  local bangHint=self:Font(impLeft,8,"X·Y로 위치 조절",C.muted)
  bangHint:SetPoint("LEFT",posReset,"RIGHT",8,0); bangHint:SetPoint("RIGHT",impLeft,"RIGHT",-8,0); bangHint:SetJustifyH("LEFT"); bangHint:SetWordWrap(true)

  local preview=CreateFrame("Frame",nil,important.body,"BackdropTemplate")
  preview:SetPoint("TOPRIGHT",-16,-12); preview:SetSize(242,260)
  self:Backdrop(preview,C.sidebar,C.border)
  preview:SetBackdropColor(C.sidebar[1],C.sidebar[2],C.sidebar[3],0.88)
  preview.title=self:Font(preview,8,"실시간 애니메이션 미리보기",C.muted); preview.title:SetPoint("TOPLEFT",12,-10)

  if preview.SetClipsChildren then preview:SetClipsChildren(true) end
  local fakeName=self:Font(preview,9,"분노한 전쟁군주",C.text)
  fakeName:SetPoint("BOTTOM",0,54)
  local fakePct=self:Font(preview,9,"100%",C.text)
  local fakeBar=CreateFrame("Frame",nil,preview,"BackdropTemplate")
  fakeBar:SetSize(210,15); fakeBar:SetPoint("BOTTOM",0,30)
  self:Backdrop(fakeBar,{0.20,0.03,0.03},{0.05,0.05,0.05})
  fakeBar:SetBackdropColor(.55,.05,.04,1); fakeBar:SetBackdropBorderColor(.05,.05,.05,1)
  local hp=fakeBar:CreateTexture(nil,"ARTWORK"); hp:SetPoint("TOPLEFT",2,-2); hp:SetPoint("BOTTOMRIGHT",-50,2); hp:SetColorTexture(.86,.08,.05,1)

  preview.iconHolder=CreateFrame("Frame",nil,preview)
  preview.iconHolder:SetPoint("BOTTOM",fakeName,"TOP",0,8)
  preview.ring=preview.iconHolder:CreateTexture(nil,"BACKGROUND")
  preview.ring:SetTexture("Interface\\AddOns\\NiniTools\\Media\\ImportantAlert_White.tga")
  preview.ring:SetPoint("CENTER")
  preview.ring:SetBlendMode("ADD")
  preview.glow=preview.iconHolder:CreateTexture(nil,"ARTWORK")
  preview.glow:SetTexture("Interface\\AddOns\\NiniTools\\Media\\ImportantAlert_White.tga")
  preview.glow:SetPoint("CENTER")
  preview.glow:SetBlendMode("ADD")
  preview.icon=preview.iconHolder:CreateTexture(nil,"OVERLAY")
  preview.icon:SetTexture("Interface\\AddOns\\NiniTools\\Media\\ImportantAlert_White.tga")
  preview.icon:SetPoint("CENTER")
  preview.icon:SetBlendMode("BLEND")
  preview.gloss=preview.iconHolder:CreateTexture(nil,"OVERLAY",nil,7)
  preview.gloss:SetPoint("CENTER")
  preview.gloss:Hide()
  for _,tx in ipairs({preview.ring,preview.glow,preview.icon}) do
    if tx.SetSnapToPixelGrid then pcall(tx.SetSnapToPixelGrid,tx,false) end
    if tx.SetTexelSnappingBias then pcall(tx.SetTexelSnappingBias,tx,0) end
  end
  preview.styleLabel=self:Font(preview,8,"",C.muted); preview.styleLabel:SetPoint("BOTTOMRIGHT",-10,8)

  function preview:Refresh()
    local d=get()
    local preset=NT:GetImportantCastStyle(d.importantCastMarkerStyle,d.importantCastMarkerShape,d.importantCastRim~=false)
    local scale=math.max(.70,math.min(1.40,tonumber(d.importantCastMarkerScale) or 1))
    local iconSize=(tonumber(preset.iconSize) or 68)*scale*.72
    local glowSize=iconSize
    self.iconHolder:SetSize(iconSize,iconSize)
    self.iconBase,self.glowBase=iconSize,glowSize
    self.icon:SetSize(iconSize,iconSize)
    self.glow:SetSize(glowSize,glowSize)
    self.stylePreset=preset
    local texPath=preset.texture or "Interface\\AddOns\\NiniTools\\Media\\ImportantAlert_White.tga"
    for _,tx in ipairs({self.ring,self.icon}) do tx:SetTexture(texPath) end
    if preset.gloss then self.gloss:SetTexture(preset.gloss); self.gloss:Show() else self.gloss:Hide() end
    if preset.rim then self.glow:SetTexture(preset.rim); self.glow:SetBlendMode("BLEND"); self.glow:Show() else self.glow:Hide() end
    self:SetAlpha(d.importantCastMarkerEnabled==false and .42 or 1)
    -- 2.6.3: 실제와 같은 기준 · 체력바 위 가운데 + X · Y (미리보기는 0.72배)
    local ox=math.floor((tonumber(d.importantCastOffsetX) or 0)+.5)
    local oy=math.floor((tonumber(d.importantCastOffsetY) or 0)+.5)
    local shp=NT.IMPORTANT_CAST_SHAPES and NT.IMPORTANT_CAST_SHAPES[preset.shape or "CLASSIC"]
    self.styleLabel:SetText((shp and shp.label or "클래식").." · "..(preset.label or "기본형").." · "..math.floor(scale*100+.5).."% · X "..ox.." · Y "..oy)
    local k=.72
    local barBottom=44
    if oy<0 then barBottom=math.min(150,44+(-oy*k)+iconSize*.35) end
    fakeBar:ClearAllPoints(); fakeBar:SetPoint("BOTTOM",0,barBottom)
    fakeName:ClearAllPoints(); fakeName:SetPoint("BOTTOMLEFT",fakeBar,"TOPLEFT",2,2)
    fakePct:ClearAllPoints(); fakePct:SetPoint("BOTTOMRIGHT",fakeBar,"TOPRIGHT",-2,2)
    self.iconHolder:ClearAllPoints()
    self.iconHolder:SetPoint("BOTTOM",fakeBar,"TOP",ox*k,oy*k-iconSize*(tonumber(preset.bottomPad) or 0.13))
  end
  preview:SetScript("OnUpdate",function(self)
    if not self.stylePreset or not NT.ImportantCastFrame then return end
    -- 2.5.5: 실제 이름표와 같은 계산 · 3초마다 시전 시작(튀어나옴) → 끝(사라짐)을 반복해서 보여 준다
    local now=GetTime()
    local cyc=now%3.0
    local fading=cyc>=2.55 and (cyc-2.55) or nil
    local f=NT:ImportantCastFrame(self.stylePreset,now,cyc,fading)
    local ib,gb=self.iconBase or 48,self.glowBase or 68
    self.icon:SetSize(ib*f.iconScale,ib*f.iconScale)
    if self.gloss:IsShown() then self.gloss:SetSize(ib*f.iconScale,ib*f.iconScale); self.gloss:SetAlpha(f.iconAlpha*f.alpha) end
    self.icon:SetVertexColor(f.r,f.g,f.b,1)
    self.icon:SetAlpha(f.iconAlpha*f.alpha)
    if self.glow:IsShown() and (f.glowAlpha or 0)>0.01 then
      self.glow:SetSize(gb*(f.glowScale or 1),gb*(f.glowScale or 1))
      self.glow:SetVertexColor(f.gr or 1,f.gg or 1,f.gb or 1,1)
      self.glow:SetAlpha(f.glowAlpha*f.alpha)
    else
      self.glow:SetAlpha(0)
    end
    if f.ringScale and f.ringAlpha>0.01 then
      self.ring:SetSize(ib*f.ringScale,ib*f.ringScale)
      self.ring:SetVertexColor(f.r,f.g,f.b,1)
      self.ring:SetAlpha(f.ringAlpha*f.alpha)
      self.ring:Show()
    else
      self.ring:Hide()
    end
  end)
  p.importantPreview=preview

  -- 4) Naowh Smart Reminders -----------------------------------------------------------
  local defensive=self:AccordionSection(p,"defensive","생존기 알림","Naowh Smart Reminders 연동 · 담당 자동 판정 / 필요 시 NiniTools 강제 유지 · 쐐기 격노 소리 · TTS 목소리",262,false)
  local modeTitle=self:Font(defensive.body,11,"EXBoss 있음: AOE → 도적 생존기   ·   EXBoss 없음: AoE18 → Sonar",C.text)
  modeTitle:SetPoint("TOPLEFT",18,-18)
  p.smartStatus=self:Font(defensive.body,9,"",C.muted); p.smartStatus:SetPoint("TOPLEFT",18,-48); p.smartStatus:SetPoint("RIGHT",-18,0); p.smartStatus:SetJustifyH("LEFT"); p.smartStatus:SetWordWrap(true)
  p.keepNiniDefensiveRow=self:Toggle(defensive.body,"Naowh가 켜져 있어도 NiniTools 생존기 알림 유지","keepDefensiveWithNaowh",get,nil,-78)
  p.kickRows[#p.kickRows+1]=p.keepNiniDefensiveRow
  -- 2.8.26: 쐐기 격노가 걸린 순간 소리 (게임 AddAuraSound · 표 10개 · 해제 기술이 있는 직업만)
  p.enrageShivRow=self:Toggle(defensive.body,"쐐기 격노 걸리면 소리 (독칼 · 달래기 · 평정의 사격 · 탄압의 포효)","enrageShiv",get,
    function() if NT.EnrageShiv and NT.EnrageShiv.Refresh then NT.EnrageShiv:Refresh() end end,-112)
  p.kickRows[#p.kickRows+1]=p.enrageShivRow
  -- 2.8.25: NiniTools 음성(생존기 · 독칼) 목소리 고르기 (사용자 「tts 선희로 못 바꾸나 · 고를 수 있는 칸」)
  do
    local voices=NT.GetTTSVoices and NT:GetTTSVoices() or {}
    local first=voices[1] and NT:ShortVoiceName(voices[1].name) or "0번"
    local items={ {value="",text="기본 · "..first}, {value="@game",text="게임 TTS 설정 따라가기"} }
    -- 한국어 목소리만 (영어 목소리는 한글을 못 읽음) · 하나도 없으면 전부 · 지금 고른 건 늘 보이게
    local cur=NT:GetDB().ttsVoiceName or ""
    local anyKo=false
    for _,v in ipairs(voices) do if v.name:find("Korean",1,true) or v.name:find("한국어",1,true) then anyKo=true end end
    for _,v in ipairs(voices) do
      local ko=v.name:find("Korean",1,true) or v.name:find("한국어",1,true)
      if not anyKo or ko or v.name==cur then items[#items+1]={value=v.name,text=NT:ShortVoiceName(v.name)} end
    end
    p.ttsVoiceRow=self:DropdownRow(defensive.body,"TTS 목소리 (생존기 음성)",-148,items,
      function() return NT:GetDB().ttsVoiceName or "" end,
      function(v) NT:GetDB().ttsVoiceName=v; if NT.SpeakTTS then NT:SpeakTTS("교란",true) end end,300)
    local listen=self:Button(p.ttsVoiceRow,"미리 듣기",86,26,function() if NT.SpeakTTS then NT:SpeakTTS("교란. 회피",true) end end)
    listen:SetPoint("RIGHT",p.ttsVoiceRow.button,"LEFT",-8,0)
  end
  local openNSR=self:Button(defensive.body,"Naowh 리마인더 열기",150,26,function()
    if NT.NSRBridge then NT.NSRBridge:OpenNaowh() end
  end); openNSR:SetPoint("BOTTOMLEFT",18,12)
  local reinstallNSR=self:Button(defensive.body,"니니 프로필 쓰기",130,26,function()
    if NT.NSRBridge then NT.NSRBridge:Reinstall() end
    UI:RefreshVisiblePage()
  end); reinstallNSR:SetPoint("LEFT",openNSR,"RIGHT",8,0)
  local sonarTest=self:Button(defensive.body,"Sonar 테스트",116,26,function()
    if NT.NSRBridge then NT.NSRBridge:TestSonar() end
  end); sonarTest:SetPoint("LEFT",reinstallNSR,"RIGHT",8,0)
  -- 2.5.7: 내 Smart Reminders 프로필을 쓰는 사람은 니니 프로필 관리를 끈다.
  local stopNSR=self:Button(defensive.body,"안 씀",72,26,function()
    if NT.NSRBridge and NT.NSRBridge.StopManaging then NT.NSRBridge:StopManaging() end
    UI:RefreshVisiblePage()
  end); stopNSR:SetPoint("LEFT",sonarTest,"RIGHT",8,0)
  local shivTest=self:Button(defensive.body,"격노 소리 듣기",118,26,function()
    if NT.EnrageShiv then NT.EnrageShiv:Test() end
  end); shivTest:SetPoint("LEFT",stopNSR,"RIGHT",8,0)
  p.smartOpenButton=openNSR; p.smartReinstallButton=reinstallNSR; p.smartSonarButton=sonarTest; p.smartStopButton=stopNSR; p.shivTestButton=shivTest

  -- 5) Combat overlays -----------------------------------------------------------------
  local combat=self:AccordionSection(p,"combat","전투 시간 / 주변 적 숫자","전투 중 필요한 정보만 화면에 간단히 표시",206,false)
  local left=CreateFrame("Frame",nil,combat.body,"BackdropTemplate")
  left:SetPoint("TOPLEFT",14,-10); left:SetPoint("BOTTOMLEFT",14,12); left:SetPoint("TOPRIGHT",combat.body,"TOP",-5,-10)
  self:Backdrop(left,C.sidebar,C.border); left:SetBackdropColor(C.sidebar[1],C.sidebar[2],C.sidebar[3],.45)
  local right=CreateFrame("Frame",nil,combat.body,"BackdropTemplate")
  right:SetPoint("TOPRIGHT",-14,-10); right:SetPoint("BOTTOMRIGHT",-14,12); right:SetPoint("TOPLEFT",combat.body,"TOP",5,-10)
  self:Backdrop(right,C.sidebar,C.border); right:SetBackdropColor(C.sidebar[1],C.sidebar[2],C.sidebar[3],.45)

  local leftTitle=self:Font(left,9,"전투시간",C.accent); leftTitle:SetPoint("TOPLEFT",14,-10)
  p.combatTimerRow=self:Toggle(left,"전투시간 표시","combatTimerEnabled",get,function(v)
    NT:CallSlash("NINIKICK",v and "combattime on" or "combattime off")
  end,-32)
  p.combatSize=self:AdjustRow(left,"글자 크기",-74,function()
    return tostring(math.floor((get().combatTimerTextSize or 24)+.5))
  end,function(dir) if _G.NiniKick and _G.NiniKick.AdjustAlertSize then _G.NiniKick.AdjustAlertSize("combat",dir) end end)
  p.timerPosButton=self:Button(left,"전투시간 위치 이동",152,26,function() NT:CallSlash("NINIKICK","combattime move"); UI:RefreshVisiblePage() end)
  p.timerPosButton:SetPoint("BOTTOMLEFT",18,12)

  local function enemyDB()
    if _G.NiniEnemyCount and _G.NiniEnemyCount.GetDB then return _G.NiniEnemyCount.GetDB() end
    local main=NT:GetDB()
    main.modules=main.modules or {}
    main.modules.enemyCount=main.modules.enemyCount or {enabled=true,fontSize=28,garroteCoverage=true}
    return main.modules.enemyCount
  end
  local rightTitle=self:Font(right,9,"주변 적 숫자",C.accent); rightTitle:SetPoint("TOPLEFT",14,-10)
  p.enemyCountRow=self:Toggle(right,"주변 적 숫자 표시 · 8야드","enabled",enemyDB,function(v)
    if _G.NiniEnemyCount and _G.NiniEnemyCount.SetEnabled then _G.NiniEnemyCount.SetEnabled(v) end
  end,-32)
  p.enemyCountSize=self:AdjustRow(right,"적 숫자 크기",-74,function()
    local api=_G.NiniEnemyCount
    return api and api.GetFontSize and (math.floor((api.GetFontSize() or 28)+.5).." px") or ((enemyDB().fontSize or 28).." px")
  end,function(dir)
    local api=_G.NiniEnemyCount
    if api and api.AdjustFontSize then api.AdjustFontSize(dir) end
  end)
  p.enemyGarroteRow=self:Toggle(right,"암살 목조르기 커버리지 (7/12)","garroteCoverage",enemyDB,function(v)
    local api=_G.NiniEnemyCount
    if api and api.SetGarroteCoverage then api.SetGarroteCoverage(v) end
  end,-116)
  p.enemyPosButton=self:Button(right,"위치 이동",94,26,function()
    local api=_G.NiniEnemyCount; if api and api.SetUnlocked and api.IsUnlocked then api.SetUnlocked(not api.IsUnlocked()) end; UI:RefreshVisiblePage()
  end); p.enemyPosButton:SetPoint("BOTTOMLEFT",18,12)
  p.enemyResetButton=self:Button(right,"초기화",78,26,function()
    local api=_G.NiniEnemyCount; if api and api.ResetPosition then api.ResetPosition() end; UI:RefreshVisiblePage()
  end); p.enemyResetButton:SetPoint("LEFT",p.enemyPosButton,"RIGHT",8,0)
  p.enemyTestButton=self:Button(right,"3타겟 테스트",106,26,function()
    local api=_G.NiniEnemyCount
    if api and api.SetTestCount then
      local testing=api.GetTestCount and api.GetTestCount()~=nil
      if testing then api.SetTestCount(nil) else api.SetTestCount(3) end
    end
    UI:RefreshVisiblePage()
  end); p.enemyTestButton:SetPoint("LEFT",p.enemyResetButton,"RIGHT",8,0)

  -- 6) 2.8.22 따끔 (쐐기 · 5인 던전 · 딜러/힐러가 어그로 먹고 맞으면) --------------------------
  local function ouchDB()
    if NT.Ouch and NT.Ouch.GetDB then return NT.Ouch:GetDB() end
    local main=NT:GetDB(); main.modules=main.modules or {}
    main.modules.ouch=main.modules.ouch or {enabled=true,center=true,say=false}
    return main.modules.ouch
  end
  local ouch=self:AccordionSection(p,"ouch","따끔","쐐기 · 5인 던전에서 딜러·힐러가 어그로를 먹고 맞으면 「따끔!!」 (소리 없음)",216,false)
  p.ouchRow=self:Toggle(ouch.body,"따끔 켜기 (탱커는 안 울림 · 3초에 한 번)","enabled",ouchDB,nil,-8)
  p.ouchCenterRow=self:Toggle(ouch.body,"화면 글씨도 (끄면 내 채팅창에만 · 위치 이동 가능)","center",ouchDB,nil,-48)
  p.ouchSayRow=self:Toggle(ouch.body,"말하기(/s)로도 — 쐐기 밖 5인 던전만 (쐐기 안은 애드온 말하기가 막힘)","say",ouchDB,nil,-88)
  p.ouchSizeRow=self:AdjustRow(ouch.body,"화면 글씨 크기",-130,function()
    return ((NT.Ouch and NT.Ouch.GetFontSize and NT.Ouch:GetFontSize()) or 26).." px"
  end,function(dir) if NT.Ouch and NT.Ouch.AdjustFontSize then NT.Ouch:AdjustFontSize(dir) end end)
  p.ouchTestButton=self:Button(ouch.body,"따끔 미리보기",120,26,function() if NT.Ouch and NT.Ouch.Test then NT.Ouch:Test() end end)
  p.ouchTestButton:SetPoint("BOTTOMLEFT",18,12)
  p.ouchMoveButton=self:Button(ouch.body,"위치 이동",94,26,function()
    if NT.Ouch and NT.Ouch.SetUnlocked then NT.Ouch:SetUnlocked(not NT.Ouch:IsUnlocked()) end; UI:RefreshVisiblePage()
  end); p.ouchMoveButton:SetPoint("LEFT",p.ouchTestButton,"RIGHT",8,0)
  p.ouchResetButton=self:Button(ouch.body,"초기화",78,26,function()
    if NT.Ouch and NT.Ouch.ResetPosition then NT.Ouch:ResetPosition() end; UI:RefreshVisiblePage()
  end); p.ouchResetButton:SetPoint("LEFT",p.ouchMoveButton,"RIGHT",8,0)
  p.ouchSection=ouch

  self:AccordionGroups(p,{{"interrupt","차단·브리핑"},{"alerts","중요몹·생존기"},{"combat","전투 표시"}},"KICK",{
    assign="interrupt",automation="interrupt",important="alerts",defensive="alerts",combat="combat",ouch="combat",
  })

  p.Refresh=function(self)
    for _,r in ipairs(self.kickRows) do if r and r.Refresh then r:Refresh() end end
    self.markerRow:Refresh(); self.rotaSizeRow:Refresh(); self.rotaOrderRow:Refresh()
    self.importantRow:Refresh(); self.importantStyleRow:Refresh(); self.importantSizeRow:Refresh()
    if self.importantOffsetXRow then self.importantOffsetXRow:Refresh(); self.importantOffsetYRow:Refresh() end
    if self.importantHaloRow then self.importantHaloRow:Refresh() end
    do -- 2.6.6: 카드 그림을 지금 고른 그림·스타일·흰 외곽선으로 다시 입힘
      local kd=NT:GetKickDB() or {}
      local halo=kd.importantCastRim~=false
      for _,card in ipairs((self.importantShapeRow and self.importantShapeRow.cards) or {}) do
        card:SetPreset(NT:GetImportantCastStyle(kd.importantCastMarkerStyle,card.itemValue,halo))
      end
      for _,card in ipairs((self.importantStyleRow and self.importantStyleRow.cards) or {}) do
        card:SetPreset(NT:GetImportantCastStyle(card.itemValue,kd.importantCastMarkerShape,halo))
      end
      if self.importantShapeRow then self.importantShapeRow:Refresh() end
    end
    if self.importantFollowerRow then self.importantFollowerRow:Refresh() end
    if self.importantRaidRow then self.importantRaidRow:Refresh() end
    self.combatTimerRow:Refresh(); self.combatSize:Refresh(); self.enemyCountRow:Refresh(); self.enemyCountSize:Refresh(); self.enemyGarroteRow:Refresh()

    local nsrStatus=(NT.NSRBridge and NT.NSRBridge:GetStatus()) or "Naowh Smart Reminders 연결 대기"
    if self.smartStatus then self.smartStatus:SetText(nsrStatus) end

    local k=get() or {}
    local cfg=_G.NiniKick and _G.NiniKick.GetInterruptConfig and _G.NiniKick.GetInterruptConfig() or {}
    local markerNames=(_G.NiniKick and _G.NiniKick.MARKER_NAMES) or {"별","동그라미","다이아","세모","달","네모","가위표","해골"}
    local rotationOn=cfg.rotationEnabled==true
    if self.rotaOrderRow then
      self.rotaOrderRow:SetAlpha(rotationOn and 1 or .34)
      for _,b in ipairs(self.rotaOrderRow.buttons or {}) do b:EnableMouse(rotationOn) end
    end
    assign:SetEnabledState(k.enabled~=false)
    if rotationOn then
      assign:SetState(string.format("%s · %d인 · %d차단",markerNames[cfg.marker or 1] or "징표",cfg.size or 2,cfg.order or 1),"accent")
    else
      assign:SetState((markerNames[cfg.marker or 1] or "징표").." · 로테 없음","accent")
    end
    automation:SetState((k.interruptEnabled~=false and "차단 ON" or "차단 OFF").." · "..(k.autoBriefing~=false and "자동" or "수동"),k.interruptEnabled~=false and "good" or "warn")
    local preset=NT:GetImportantCastStyle(k.importantCastMarkerStyle,k.importantCastMarkerShape,k.importantCastRim~=false)
    local shp=NT.IMPORTANT_CAST_SHAPES and NT.IMPORTANT_CAST_SHAPES[preset.shape or "CLASSIC"]
    important:SetState((k.importantCastMarkerEnabled~=false and "ON" or "OFF").." · "..(shp and shp.label or "클래식").." "..(preset.label or "기본형").." · "..math.floor((tonumber(k.importantCastMarkerScale) or 1)*100+.5).."%",k.importantCastMarkerEnabled~=false and "accent" or "warn")
    local A=NT.Adapters
    local state=A and type(A.GetNaowhReminderState)=="function" and A:GetNaowhReminderState() or nil
    if state and state.owner=="naowh" then
      defensive:SetState("Naowh 담당","good")
    elseif state and state.override then
      defensive:SetState("NiniTools 강제","accent")
    else
      defensive:SetState("NiniTools 담당","accent")
    end
    local enemy=enemyDB()
    combat:SetState("시간 "..(k.combatTimerEnabled~=false and "ON" or "OFF").." · 적 "..(enemy.enabled~=false and "ON" or "OFF"),"accent")
    if self.ouchRow then
      self.ouchRow:Refresh(); self.ouchCenterRow:Refresh(); self.ouchSayRow:Refresh()
      if self.ouchSizeRow and self.ouchSizeRow.Refresh then self.ouchSizeRow:Refresh() end
      if self.ouchMoveButton and self.ouchMoveButton.label then
        self.ouchMoveButton.label:SetText(NT.Ouch and NT.Ouch.IsUnlocked and NT.Ouch:IsUnlocked() and "위치 고정" or "위치 이동")
      end
      local od=ouchDB()
      ouch:SetState(od.enabled~=false and ("ON"..(od.center~=false and " · 화면" or " · 채팅창")..(od.say and " · 말하기" or "")) or "OFF",od.enabled~=false and "accent" or "warn")
    end

    if self.importantPreview then self.importantPreview:Refresh() end
    if self.timerPosButton and self.timerPosButton.label then self.timerPosButton.label:SetText(k.combatTimerUnlocked and "전투시간 위치 고정" or "전투시간 위치 이동") end
    local enemyAPI=_G.NiniEnemyCount
    if self.enemyPosButton and self.enemyPosButton.label then self.enemyPosButton.label:SetText(enemyAPI and enemyAPI.IsUnlocked and enemyAPI.IsUnlocked() and "위치 고정" or "위치 이동") end
    if self.enemyTestButton and self.enemyTestButton.label then self.enemyTestButton.label:SetText(enemyAPI and enemyAPI.GetTestCount and enemyAPI.GetTestCount() and "테스트 종료" or "3타겟 테스트") end
    self:LayoutAccordions()
  end
end

function UI:BuildGold()
  local p=self:NewPage("GOLD")
  p.contentHeight=540
  p.selectedChar=nil
  p.goldDays=7
  p.goldFilter="ALL"
  p.goldSearch=""

  local FILTERS={
    {id="ALL",text="전체"},
    {id="REPAIR",text="수리"},
    {id="MAIL",text="우편"},
    {id="AUCTION",text="경매장"},
    {id="TRADE",text="거래"},
    {id="VENDOR",text="상점"},
    {id="QUEST",text="퀘스트"},   -- 2.17.0
    {id="OTHER",text="기타"},
  }
  local PERIODS={{1,"오늘"},{7,"7일"},{30,"30일"},{90,"90일"}}

  local function filterMatch(kind,filter)
    if filter=="ALL" then return true end
    if filter=="REPAIR" then return kind=="repair" end
    if filter=="MAIL" then return kind=="mail" or kind=="mail_out" end
    if filter=="AUCTION" then return kind=="auction" end
    if filter=="TRADE" then return kind=="trade_in" or kind=="trade_out" end
    if filter=="VENDOR" then return kind=="vendor_in" or kind=="vendor_out" end
    if filter=="QUEST" then return kind=="quest" end
    if filter=="OTHER" then return kind=="other_in" or kind=="other_out" or kind=="bank_in" or kind=="bank_out" end
    return true
  end

  -- 2.17.0: 거래 줄에 마우스를 올리면 상점 품목 · 경매장 판매 상세 · 퀘스트
  -- 2.17.1: 품목은 아이템 툴팁처럼 (아이콘 + 품질 색 이름). 링크가 없으면 캐시에 있는 이름으로 찾아봄
  local function goldItemID(link)
    return type(link)=="string" and tonumber(link:match("item:(%d+)")) or nil
  end
  local function goldItemIcon(link)
    local id=goldItemID(link)
    if not id then return nil end
    if C_Item and type(C_Item.GetItemIconByID)=="function" then
      local ok,icon=pcall(C_Item.GetItemIconByID,id); if ok and icon then return icon end
    end
    if type(GetItemIcon)=="function" then
      local ok,icon=pcall(GetItemIcon,id); if ok and icon then return icon end
    end
  end
  local function goldItemLink(name,link)
    if type(link)=="string" and link:find("item:",1,true) then return link end
    if type(name)~="string" or name=="" or type(GetItemInfo)~="function" then return nil end
    local ok,_,found=pcall(GetItemInfo,name)
    if ok and type(found)=="string" then return found end
  end
  -- 링크의 색 코드는 그대로 두고 |H..|h 와 [ ] 만 벗김 (본섭 새 색 형식 |cnIQ4: 도 그대로)
  local function goldItemText(name,link,n,iconSize)
    local text
    if type(link)=="string" then
      text=link:gsub("|H.-|h(.-)|h","%1"):gsub("%[(.-)%]","%1",1)
    end
    if not text or text=="" then text="|cffffffff"..tostring(name or "?").."|r" end
    local icon=goldItemIcon(link)
    n=tonumber(n) or 1
    return (icon and ("|T"..icon..":"..(iconSize or 14)..":"..(iconSize or 14).."|t ") or "")..text..(n>1 and ("|cffd8dde6 ×"..n.."|r") or "")
  end
  NT.GoldItemText=goldItemText
  -- 거래 줄 「상대 · 내용」 칸: 품목이 있으면 아이템 모양으로 (상대 이름 · 「상점」 같은 말은 구분 칸과 겹쳐서 뺌)
  local function goldEntryItemText(e)
    if type(e.items)=="table" and #e.items>0 then
      local first=e.items[1]
      local more=#e.items-1+(tonumber(e.itemsMore) or 0)
      return goldItemText(first.name,first.link,first.n)..(more>0 and ("|cff9aa3ad  외 "..more.."종|r") or "")
    end
    if e.sale and e.item then
      local link=goldItemLink(e.item,e.link)
      if link and not e.link then e.link=link end
      return goldItemText(e.item,link,e.count)
    end
  end
  NT.GoldEntryItemText=goldEntryItemText

  local function goldEntryTipLines(e,skipSaleItem)
    local lines={}
    if type(e.items)=="table" and #e.items>0 then
      for _,it in ipairs(e.items) do
        lines[#lines+1]={goldItemText(it.name,it.link,it.n),UI:MoneyInline(tonumber(it.money) or 0,false)}
      end
      if (tonumber(e.itemsMore) or 0)>0 then lines[#lines+1]={"외 "..e.itemsMore.."종 (줄이 길어 생략)"} end
    end
    if e.sale then
      if e.item and not skipSaleItem then lines[#lines+1]={goldItemText(e.item,goldItemLink(e.item,e.link),e.count)} end
      if e.gross then lines[#lines+1]={"판매가",UI:MoneyInline(e.gross,false)} end
      if e.fee then lines[#lines+1]={"수수료",UI:MoneyInline(e.fee,false)} end
      if e.deposit and e.deposit>0 then lines[#lines+1]={"보증금 반환",UI:MoneyInline(e.deposit,false)} end
      lines[#lines+1]={"받은 금액",UI:MoneyInline(e.amount,false)}
    end
    if e.kind=="quest" then lines[#lines+1]={"퀘스트 보상",tostring(e.detail or "")} end
    if e.kind=="mail_out" then
      if e.who then lines[#lines+1]={"받는 사람",tostring(e.who)..(e.alt and " (부캐)" or "")} end
      if e.sent then lines[#lines+1]={"보낸 골드",UI:MoneyInline(e.sent,false)} end
      if e.postage then lines[#lines+1]={"우편료",UI:MoneyInline(e.postage,false)} end
    end
    if e.kind=="mail" and e.alt then lines[#lines+1]={"부캐에게서 받은 우편"} end
    if (tonumber(e.batch) or 0)>1 then lines[#lines+1]={"한꺼번에 받은 우편 "..e.batch.."통 중 하나 (합계가 맞아 나눠 적음)"} end
    return lines
  end
  local function showGoldEntryTip(row)
    local l=row.loot   -- 2.19.0: 주운 아이템 줄 = 게임 아이템 툴팁 + 개수 · 값
    if l and GameTooltip then
      GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
      if l.link and pcall(GameTooltip.SetHyperlink,GameTooltip,l.link) and GameTooltip:NumLines()>0 then GameTooltip:AddLine(" ")
      else GameTooltip:AddLine("그 밖의 아이템",1,1,1) end
      GameTooltip:AddDoubleLine("주운 개수",tostring(l.n),1,1,1,1,1,1)
      GameTooltip:AddDoubleLine("상점가 합계",UI:MoneyInline(l.v,false),1,1,1,1,1,1)
      GameTooltip:Show()
      return
    end
    local e=row.entry
    if not e or not GameTooltip then return end
    -- 2.17.1: 품목이 하나면 게임 아이템 툴팁을 그대로 띄우고 그 아래에 거래 내용을 붙임
    local single
    if e.sale and e.item then single=goldItemLink(e.item,e.link)
    elseif type(e.items)=="table" and #e.items==1 and (tonumber(e.itemsMore) or 0)==0 then single=goldItemLink(e.items[1].name,e.items[1].link) end
    GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
    local shownItem=false
    if single then
      shownItem=pcall(GameTooltip.SetHyperlink,GameTooltip,single) and GameTooltip:NumLines()>0
    end
    local lines
    if shownItem then
      lines={}
      if e.sale then lines=goldEntryTipLines(e,true)
      elseif e.items then
        local it=e.items[1]
        lines={{"수량 "..(tonumber(it.n) or 1),UI:MoneyInline(tonumber(it.money) or 0,false)}}
      end
      GameTooltip:AddLine(" ")
    else
      lines=goldEntryTipLines(e)
      if #lines==0 then GameTooltip:Hide(); return end
    end
    GameTooltip:AddLine(NT:GetGoldKindLabel(e.kind).."  "..UI:MoneyInline(e.amount,true))
    for _,l in ipairs(lines) do
      if l[2] then GameTooltip:AddDoubleLine(l[1],l[2],1,1,1,1,1,1) else GameTooltip:AddLine(l[1],1,1,1) end
    end
    GameTooltip:Show()
  end
  NT.GoldEntryTipLines=goldEntryTipLines

  local function makeCard(x,w,title)
    local card=CreateFrame("Frame",nil,p,"BackdropTemplate")
    card:SetPoint("TOPLEFT",x,-8)
    card:SetSize(w,105)
    UI:Backdrop(card,C.panel,C.border)
    card:SetBackdropColor(C.panel[1],C.panel[2],C.panel[3],0.86)
    card.title=UI:Font(card,10,title,C.muted)
    card.title:SetPoint("TOPLEFT",14,-12)
    card.value=UI:SingleLine(UI:Font(card,17,"",C.text))
    card.value:SetPoint("TOPLEFT",14,-34)
    card.value:SetPoint("RIGHT",-12,0)
    card.value:SetJustifyH("LEFT")
    card.income=UI:SingleLine(UI:Font(card,9,"",C.muted))
    card.income:SetPoint("TOPLEFT",14,-62)
    card.income:SetPoint("RIGHT",-12,0)
    card.income:SetJustifyH("LEFT")
    card.expense=UI:SingleLine(UI:Font(card,9,"",C.muted))
    card.expense:SetPoint("TOPLEFT",14,-82)
    card.expense:SetPoint("RIGHT",-12,0)
    card.expense:SetJustifyH("LEFT")
    return card
  end

  local cardW=216
  p.cardToday=makeCard(16,cardW,"오늘 순증감")
  p.cardWeek=makeCard(16+(cardW+10),cardW,"최근 7일")
  p.cardMonth=makeCard(16+(cardW+10)*2,cardW,"이번 달")
  p.cardTotal=makeCard(16+(cardW+10)*3,cardW,"총 보유 골드")
  local function layoutGoldCards()
    local w=math.floor((math.max(UI.MIN_BODY_WIDTH,p:GetWidth())-32-30)/4)
    for i,c in ipairs({p.cardToday,p.cardWeek,p.cardMonth,p.cardTotal}) do
      c:ClearAllPoints(); c:SetPoint("TOPLEFT",16+(i-1)*(w+10),-8); c:SetWidth(w)
    end
  end
  p.viewport:HookScript("OnSizeChanged",layoutGoldCards)
  p.viewport:HookScript("OnShow",layoutGoldCards)
  layoutGoldCards()

  local left=CreateFrame("Frame",nil,p,"BackdropTemplate")
  left:SetPoint("TOPLEFT",16,-121)
  left:SetSize(326,408)
  self:Backdrop(left,C.panel,C.border)
  left:SetBackdropColor(C.panel[1],C.panel[2],C.panel[3],0.76)
  p.charPanel=left

  local lt=self:Font(left,14,"캐릭터별 현재 골드",C.text)
  lt:SetPoint("TOPLEFT",14,-14)
  p.charCount=self:Font(left,9,"",C.muted)
  p.charCount:SetPoint("TOPRIGHT",-14,-17)
  p.charCount:SetJustifyH("RIGHT")

  local allBtn=self:Button(left,"전체 캐릭터",104,24,function()
    p.charPicked=true; p.selectedChar=nil
    p.ledgerOffset=0
    p:Refresh()
  end)
  allBtn:SetPoint("TOPLEFT",14,-42)
  p.allButton=allBtn

  p.charSelected=self:Font(left,9,"전체 거래 내역 표시",C.accent)
  p.charSelected:SetPoint("LEFT",allBtn,"RIGHT",10,0)
  p.charSelected:SetPoint("RIGHT",-12,0)
  p.charSelected:SetJustifyH("LEFT")

  local charScroll=self:ScrollArea(left)   -- 2.8.9: 기본 스크롤 막대 → 니니툴 막대
  -- Keep a little breathing room above the first character row. Inline money
  -- textures/font ascenders can otherwise be clipped by the ScrollFrame's top edge.
  charScroll:SetPoint("TOPLEFT",12,-76)
  charScroll:SetPoint("BOTTOMRIGHT",-24,68)
  charScroll:EnableMouseWheel(true)
  local charChild=CreateFrame("Frame",nil,charScroll)
  charChild:SetWidth(286)
  charChild:SetHeight(1)
  charScroll:SetScrollChild(charChild)
  p.charScroll=charScroll
  p.charChild=charChild
  p.goldRows={}

  local GOLD_ROW_STEP=30
  local GOLD_ROW_HEIGHT=28
  local GOLD_LIST_TOP_PAD=5

  local function createGoldRow(i)
    local row=CreateFrame("Button",nil,charChild,"BackdropTemplate")
    local y=-(GOLD_LIST_TOP_PAD+(i-1)*GOLD_ROW_STEP)
    row:SetPoint("TOPLEFT",0,y)
    row:SetPoint("TOPRIGHT",0,y)
    row:SetHeight(GOLD_ROW_HEIGHT)
    UI:Backdrop(row,C.panel2,C.border)
    row:SetBackdropColor(0,0,0,0)
    row:SetBackdropBorderColor(0,0,0,0)
    row.rank=UI:SingleLine(UI:Font(row,9,"",C.muted)); row.rank:SetPoint("LEFT",5,0); row.rank:SetWidth(24); row.rank:SetJustifyH("LEFT")
    row.name=UI:SingleLine(UI:Font(row,10,"",C.text)); row.name:SetPoint("LEFT",31,0); row.name:SetWidth(100); row.name:SetJustifyH("LEFT")
    row.amount=UI:SingleLine(UI:Font(row,10,"",C.text)); row.amount:SetPoint("RIGHT",-4,0); row.amount:SetWidth(152); row.amount:SetJustifyH("RIGHT")
    row:SetScript("OnClick",function(self)
      if not self.charKey then return end
      p.charPicked=true; p.selectedChar=self.charKey   -- 2.19.0: 다시 눌러도 그대로 (전체는 「전체 캐릭터」 로)
      p.ledgerOffset=0
      p:Refresh()
    end)
    row:SetScript("OnEnter",function(self)
      if self.charKey and p.selectedChar~=self.charKey then self:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],.78) end
      if self.charKey and GameTooltip then
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:AddLine(self.charName or "",1,1,1)
        if self.realm and self.realm~="" then GameTooltip:AddLine(self.realm,.7,.75,.82) end
        if self.gold then GameTooltip:AddLine(UI:MoneyInline(self.gold,false),1,1,1) end
        if self.lastSeen and self.lastSeen>0 then GameTooltip:AddLine("마지막 확인: "..date("%m/%d %H:%M",self.lastSeen),.7,.75,.82) end
        if self.verified==false then GameTooltip:AddLine("현재 골드가 아직 검증되지 않은 기록입니다.",1,.72,.25) end
        GameTooltip:Show()
      end
    end)
    row:SetScript("OnLeave",function(self)
      if p.selectedChar~=self.charKey then self:SetBackdropColor(0,0,0,0) end
      if GameTooltip then GameTooltip:Hide() end
    end)
    return row
  end

  function p:EnsureGoldRows(count)
    for i=#self.goldRows+1,count do self.goldRows[i]=createGoldRow(i) end
  end

  charScroll:SetScript("OnMouseWheel",function(_,delta)
    local summary=NT:GetGoldSummary() or {}
    local count=type(summary.characters)=="table" and #summary.characters or 0
    local viewHeight=charScroll:GetHeight() or 1
    local maximum=math.max(0,GOLD_LIST_TOP_PAD + count*GOLD_ROW_STEP + 4 - viewHeight)
    local current=charScroll.GetVerticalScroll and (charScroll:GetVerticalScroll() or 0) or 0
    if charScroll.SetVerticalScroll then charScroll:SetVerticalScroll(clamp(current-delta*56,0,maximum)) end
  end)

  local bankLine=left:CreateTexture(nil,"ARTWORK")
  bankLine:SetColorTexture(C.border[1],C.border[2],C.border[3],.62)
  bankLine:SetPoint("BOTTOMLEFT",12,56); bankLine:SetPoint("BOTTOMRIGHT",-12,56); bankLine:SetHeight(1)
  p.totalLine=self:Font(left,11,"",C.warn)
  p.totalLine:SetPoint("BOTTOMLEFT",14,34); p.totalLine:SetPoint("BOTTOMRIGHT",-14,34); p.totalLine:SetJustifyH("LEFT")
  p.bankLine=self:Font(left,9,"",C.muted)
  p.bankLine:SetPoint("BOTTOMLEFT",14,12); p.bankLine:SetPoint("BOTTOMRIGHT",-14,12); p.bankLine:SetJustifyH("LEFT")

  local right=CreateFrame("Frame",nil,p,"BackdropTemplate")
  right:SetPoint("TOPLEFT",left,"TOPRIGHT",10,0)
  right:SetPoint("TOPRIGHT",p,"TOPRIGHT",-16,-121)
  right:SetHeight(408)
  self:Backdrop(right,C.panel,C.border)
  right:SetBackdropColor(C.panel[1],C.panel[2],C.panel[3],0.76)
  p.ledgerPanel=right

  local rt=self:Font(right,14,"최근 거래 내역",C.text)
  rt:SetPoint("TOPLEFT",14,-14)
  p.ledgerTitle=self:Font(right,9,"",C.accent)
  p.ledgerTitle:SetPoint("TOPRIGHT",-14,-17)
  p.ledgerTitle:SetJustifyH("RIGHT")

  local refresh=self:Button(right,"새로고침",82,24,function()
    NT:SyncGoldBackup()
    if type(NT.RefreshWarbandMoney)=="function" then pcall(NT.RefreshWarbandMoney) end
    p:Refresh()
  end)
  refresh:SetPoint("TOPRIGHT",-14,-40)

  p.periodButtons={}
  local px=14
  for _,it in ipairs(PERIODS) do
    local days,label=it[1],it[2]
    local b=self:Button(right,label,48,24,function()
      p.goldDays=days; p.goldLootView=false; p.ledgerOffset=0; p:RefreshLedger()   -- 2.19.0: 기간 = 거래 내역으로
    end)
    b:SetPoint("TOPLEFT",px,-40)
    b.periodDays=days
    p.periodButtons[#p.periodButtons+1]=b
    px=px+math.max(48,b:GetWidth() or 48)+6   -- 2.19.0: 글자에 맞춰 넓어진 폭으로 (겹침 방지)
  end

  -- 2.19.0: Loot = 주운 아이템 · 오늘/7일/30일/90일 = 거래 내역 (사용자 12/31) · Loot 은 마지막에 고른 기간을 씀
  if NT.LootValue then
    p.lootButton=self:Button(right,"Loot",60,24,function()
      p.goldLootView=true; p.ledgerOffset=0; p:RefreshLedger()
    end)
    p.lootButton:SetPoint("TOPLEFT",px+12,-40)
    p.lootNote=self:Font(right,9,"상점에 팔 때의 값이에요 · 경매장 시세가 아니고, 골드 합계에는 더하지 않아요.",C.muted)
    p.lootNote:SetPoint("TOPLEFT",16,-77); p.lootNote:SetPoint("RIGHT",-14,0); p.lootNote:SetJustifyH("LEFT")
    p.lootNote:Hide()
  end

  p.filterButtons={}
  local fx=14
  for _,it in ipairs(FILTERS) do
    local item=it
    local w=(item.id=="AUCTION") and 64 or 52
    local b=self:Button(right,item.text,w,23,function()
      p.goldFilter=item.id; p.ledgerOffset=0; p:RefreshLedger()
    end)
    b:SetPoint("TOPLEFT",fx,-72)
    b.filterId=item.id
    p.filterButtons[#p.filterButtons+1]=b
    fx=fx+math.max(w,b:GetWidth() or w)+5   -- 2.19.0: 「퀘스트」 가 넓어져 「기타」 와 겹치던 것
  end

  local searchBg=CreateFrame("Frame",nil,right,"BackdropTemplate")
  searchBg:SetPoint("TOPLEFT",14,-104); searchBg:SetPoint("TOPRIGHT",-14,-104); searchBg:SetHeight(28)
  self:Backdrop(searchBg,C.panel2,C.border)
  -- 2.7.1: ⌕ 는 게임 글꼴에 없어 □ 로 보였음 → 게임 검색 아이콘
  local searchIcon=searchBg:CreateTexture(nil,"ARTWORK"); searchIcon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
  searchIcon:SetSize(14,14); searchIcon:SetPoint("LEFT",7,-1); searchIcon:SetVertexColor(.7,.74,.8,1)
  local search=CreateFrame("EditBox",nil,searchBg)
  search:SetPoint("LEFT",searchIcon,"RIGHT",6,0); search:SetPoint("RIGHT",-8,0); search:SetHeight(24)
  search:SetAutoFocus(false); search:SetFontObject("GameFontHighlight")
  search:SetTextInsets(0,0,0,0)
  p.searchBox=search
  p.searchPlaceholder=self:Font(searchBg,9,"상대 / 내용 / 아이템 검색",C.muted)
  p.searchPlaceholder:SetPoint("LEFT",searchIcon,"RIGHT",7,0)
  search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
  search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
  search:SetScript("OnTextChanged",function(self)
    p.goldSearch=self:GetText() or ""
    p.searchPlaceholder:SetShown(p.goldSearch=="")
    p.ledgerOffset=0
    if p.RefreshLedger then p:RefreshLedger() end
  end)

  local headLine=right:CreateTexture(nil,"ARTWORK")
  headLine:SetColorTexture(C.border[1],C.border[2],C.border[3],.60)
  headLine:SetPoint("TOPLEFT",14,-140); headLine:SetPoint("TOPRIGHT",-14,-140); headLine:SetHeight(1)
  local headTime=self:Font(right,9,"날짜/시간",C.muted); headTime:SetPoint("TOPLEFT",18,-149); headTime:SetWidth(84); headTime:SetJustifyH("LEFT")
  local headKind=self:Font(right,9,"구분",C.muted); headKind:SetPoint("TOPLEFT",105,-149); headKind:SetWidth(82); headKind:SetJustifyH("LEFT")
  local headAmount=self:Font(right,9,"금액",C.muted); headAmount:SetPoint("TOPLEFT",191,-149); headAmount:SetWidth(142); headAmount:SetJustifyH("LEFT")
  local headWho=self:Font(right,9,"상대 · 내용",C.muted); headWho:SetPoint("TOPLEFT",338,-149); headWho:SetPoint("RIGHT",-16,0); headWho:SetJustifyH("LEFT")
  p.ledgerTitleText,p.ledgerHeads=rt,{headTime,headKind,headAmount,headWho}

  local list=CreateFrame("Frame",nil,right)
  list:SetPoint("TOPLEFT",14,-172); list:SetPoint("TOPRIGHT",-14,-172); list:SetHeight(192); list:EnableMouseWheel(true)
  p.ledgerVisibleRows=8
  p.ledgerList=list
  p.ledgerRows={}
  for i=1,10 do
    local row=CreateFrame("Frame",nil,list)
    row:SetPoint("TOPLEFT",0,-(i-1)*24); row:SetPoint("TOPRIGHT",0,-(i-1)*24); row:SetHeight(23)
    if i%2==0 then
      row.bg=row:CreateTexture(nil,"BACKGROUND"); row.bg:SetAllPoints(); row.bg:SetColorTexture(C.panel2[1],C.panel2[2],C.panel2[3],.18)
    end
    row.time=self:Font(row,9,"",C.muted); row.time:SetPoint("LEFT",4,0); row.time:SetWidth(84); row.time:SetJustifyH("LEFT")
    row.kind=self:Font(row,9,"",C.text); row.kind:SetPoint("LEFT",91,0); row.kind:SetWidth(82); row.kind:SetJustifyH("LEFT")
    row.amount=self:Font(row,9,"",C.text); row.amount:SetPoint("LEFT",177,0); row.amount:SetWidth(143); row.amount:SetJustifyH("LEFT")
    row.who=self:Font(row,9,"",C.muted); row.who:SetPoint("LEFT",324,0); row.who:SetPoint("RIGHT",-4,0); row.who:SetJustifyH("LEFT")
    row.who:SetWordWrap(false); if row.who.SetMaxLines then row.who:SetMaxLines(1) end   -- 2.17.1: 두 줄로 넘치지 않게 (넘치면 …)
    -- 2.17.0: 상세 툴팁 · 휠은 목록으로 넘김
    row:EnableMouse(true); row:EnableMouseWheel(true)
    row:SetScript("OnEnter",showGoldEntryTip)
    row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    row:SetScript("OnMouseWheel",function(_,delta) local fn=list:GetScript("OnMouseWheel"); if fn then fn(list,delta) end end)
    p.ledgerRows[i]=row
  end
  p.ledgerEmpty=self:Font(right,10,"",C.muted); p.ledgerEmpty:SetPoint("TOPLEFT",20,-198); p.ledgerEmpty:SetPoint("RIGHT",-18,0); p.ledgerEmpty:SetJustifyH("LEFT")
  p.ledgerMore=self:Font(right,9,"",C.muted); p.ledgerMore:SetPoint("BOTTOMLEFT",14,12)

  list:SetScript("OnMouseWheel",function(_,delta)
    local total=p.ledgerTotal or 0
    local visible=p.ledgerVisibleRows or 8
    local maximum=math.max(0,total-visible)
    p.ledgerOffset=clamp((p.ledgerOffset or 0)-delta*3,0,maximum)
    if p.RefreshLedger then p:RefreshLedger() end
  end)

  local function activeStyle(b)
    b:SetBackdropColor(C.accent[1]*.16,C.accent[2]*.16,C.accent[3]*.16,1)
    b:SetBackdropBorderColor(C.accent[1],C.accent[2],C.accent[3],.95)
    b.label:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1)
  end
  local function setButtonActive(b,on)
    b.activeStyle=on and activeStyle or nil
    if on then activeStyle(b)
    else
      b:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],.72)
      b:SetBackdropBorderColor(C.border[1],C.border[2],C.border[3],.82)
      b.label:SetTextColor(C.text[1],C.text[2],C.text[3],1)
    end
  end

  p.RefreshLedger=function(self,summary)
    local g=summary or NT:GetGoldSummary()
    local label
    if self.selectedChar then
      for _,c in ipairs(g.characters or {}) do if c.key==self.selectedChar then label=c.name break end end
    end
    self.ledgerTitle:SetText(label and (label.."만 보기") or "전체 캐릭터")

    local loot=self.goldLootView and NT.LootValue~=nil or false   -- 2.19.0
    for _,b in ipairs(self.periodButtons) do setButtonActive(b,not loot and b.periodDays==self.goldDays) end
    for _,b in ipairs(self.filterButtons) do setButtonActive(b,b.filterId==self.goldFilter) end

    local query=(self.goldSearch or ""):lower()
    -- 2.19.0: 주운 아이템 보기 (기간 · 캐릭터 · 검색은 거래 내역과 같이 씀)
    if self.lootButton then
      setButtonActive(self.lootButton,loot)
      self.lootNote:SetShown(loot)
      for _,b in ipairs(self.filterButtons) do b:SetShown(not loot) end
      self.ledgerTitleText:SetText(loot and ("Loot · "..(self.goldDays==1 and "오늘" or "최근 "..self.goldDays.."일")) or "최근 거래 내역")
      for i,t in ipairs(loot and {"개수","비중","상점가 합계","아이템"} or {"날짜/시간","구분","금액","상대 · 내용"}) do self.ledgerHeads[i]:SetText(t) end
    end
    if loot then
      local list,totalN,totalV=NT.LootValue:Recent(self.goldDays,self.selectedChar)
      local items={}
      for _,l in ipairs(list) do
        if query=="" or tostring(l.link or "그 밖의 아이템"):lower():find(query,1,true) then items[#items+1]=l end
      end
      self.ledgerTotal=#items
      local visible=self.ledgerVisibleRows or 8
      self.ledgerOffset=clamp(self.ledgerOffset or 0,0,math.max(0,#items-visible))
      for i,row in ipairs(self.ledgerRows) do
        local l=(i<=visible) and items[self.ledgerOffset+i] or nil
        row.entry=nil; row.loot=l
        if l then
          row.time:SetText(l.n.."개")
          row.kind:SetText(totalV>0 and string.format("%.1f%%",l.v/totalV*100) or "-")
          row.kind:SetTextColor(C.muted[1],C.muted[2],C.muted[3],1)
          row.amount:SetText(UI:MoneyInline(l.v,false))
          row.amount:SetTextColor(C.text[1],C.text[2],C.text[3],1)
          row.who:SetText(goldItemText("그 밖의 아이템",l.link,1))
          row:Show()
        else row:Hide() end
      end
      self.ledgerEmpty:SetShown(#items==0)
      if #items==0 then self.ledgerEmpty:SetText(query~="" and "검색에 맞는 아이템이 없어요." or "아직 주운 아이템 기록이 없어요. 이 버전부터 줍는 아이템을 셉니다.") end
      self.ledgerMore:SetText(#items>0 and string.format("%d ~ %d / %d종 · 전체 %d개 · 합계 %s",self.ledgerOffset+1,math.min(self.ledgerOffset+visible,#items),#items,totalN,UI:MoneyInline(totalV,false)) or "")
      return
    end
    local entries={}
    for _,e in ipairs(NT:GetRecentGoldEntries(self.goldDays,self.selectedChar)) do
      if filterMatch(e.kind,self.goldFilter) then
        local matched=true
        if query~="" then
          local parts={tostring(e.who or ""),tostring(e.detail or ""),tostring(NT:GetGoldKindLabel(e.kind) or ""),tostring(e.item or "")}
          if type(e.items)=="table" then for _,it in ipairs(e.items) do parts[#parts+1]=tostring(it.name or "") end end   -- 2.17.0: 상점 품목으로도 검색
          local hay=table.concat(parts," "):lower()
          matched=hay:find(query,1,true)~=nil
        end
        if matched then entries[#entries+1]=e end
      end
    end

    self.ledgerTotal=#entries
    local visible=self.ledgerVisibleRows or 8
    local maximum=math.max(0,#entries-visible)
    self.ledgerOffset=clamp(self.ledgerOffset or 0,0,maximum)
    local offset=self.ledgerOffset
    for i,row in ipairs(self.ledgerRows) do
      row.loot=nil
      local e=(i<=visible) and entries[offset+i] or nil
      if e then
        row.time:SetText(date("%m/%d %H:%M",e.t))
        row.kind:SetText(NT:GetGoldKindLabel(e.kind))
        if e.kind=="trade_in" or e.kind=="trade_out" then row.kind:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1)
        else row.kind:SetTextColor(C.text[1],C.text[2],C.text[3],1) end
        row.amount:SetText(UI:MoneyInline(e.amount,true))
        local col=UI:GoldColor(e.amount); row.amount:SetTextColor(col[1],col[2],col[3],1)
        local who=e.who; local detail=e.detail; local isTrade=e.kind=="trade_in" or e.kind=="trade_out"
        local text=""
        local itemText=goldEntryItemText(e)   -- 2.17.1
        if itemText then text=itemText
        elseif who and who~="" then
          local shown=isTrade and UI:ColorText(who,C.accent) or who
          text=(detail and detail~="") and (shown.." · "..detail) or shown
        elseif isTrade then text=UI:ColorText("상대 확인 불가",C.warn)
        else text=detail or "" end
        row.who:SetText(text); row.entry=e; row:Show()
      else row.entry=nil; row:Hide() end
    end
    self.ledgerEmpty:SetShown(#entries==0)
    if #entries==0 then self.ledgerEmpty:SetText("조건에 맞는 골드 기록이 아직 없어요.") end
    if #entries>0 then
      self.ledgerMore:SetText(string.format("%d ~ %d / %d건 · 마우스휠로 스크롤",offset+1,math.min(offset+visible,#entries),#entries))
    else self.ledgerMore:SetText("") end
  end

  local function setCard(card,amount,income,expense,colorAmount)
    card.value:SetText(UI:MoneyInline(amount,true))
    local col=UI:GoldColor(colorAmount==nil and amount or colorAmount)
    card.value:SetTextColor(col[1],col[2],col[3],1)
    card.income:SetText("수입  "..UI:MoneyInline(income,false))
    card.expense:SetText("지출  "..UI:MoneyInline(expense,false))
  end

  p.Refresh=function(self)
    local g=NT:GetGoldSummary()
    -- 2.19.0 (사용자 1/1): 기본은 지금 접속한 캐릭 · 「전체 캐릭터」 나 다른 캐릭을 누르면 그때만 바뀜
    local function known(key)
      for _,c in ipairs(g.characters or {}) do if c.key==key then return true end end
      return false
    end
    if self.selectedChar and not known(self.selectedChar) then self.charPicked=false end
    if not self.charPicked then
      local me=NT.GoldCharKey and NT.GoldCharKey() or nil
      if not known(me) then me=nil end
      if me~=self.selectedChar then self.selectedChar=me; self.ledgerOffset=0 end
    end

    -- 위쪽 네 칸: 고른 캐릭 (없으면 계정 전체)
    local picked
    for _,c in ipairs(g.characters or {}) do if c.key==self.selectedChar then picked=c break end end
    local who=" · "..(picked and picked.name or "전체")
    self.cardToday.title:SetText("오늘 순증감"..who); self.cardWeek.title:SetText("최근 7일"..who)
    self.cardMonth.title:SetText("이번 달"..who); self.cardTotal.title:SetText((picked and "보유 골드" or "총 보유 골드")..who)
    local bankText="전투부대  "..(g.warbandGold~=nil and UI:MoneyInline(g.warbandGold,false) or "미확인")
    self.cardTotal.value:SetTextColor(C.warn[1],C.warn[2],C.warn[3],1)
    if picked then
      local today,week,month=NT:GetGoldCharSummary(picked.key)
      setCard(self.cardToday,today.net,today.income,today.expense)
      setCard(self.cardWeek,week.net,week.income,week.expense)
      setCard(self.cardMonth,month.net,month.income,month.expense)
      self.cardTotal.value:SetText(UI:MoneyInline(picked.gold,false))
      self.cardTotal.income:SetText(bankText)
      self.cardTotal.expense:SetText("계정 합계  "..UI:MoneyInline(g.totalWithBank,false))
    else
      setCard(self.cardToday,g.todayNet,g.todayIncome,g.todayExpense)
      setCard(self.cardWeek,g.weekNet,g.weekIncome,g.weekExpense)
      setCard(self.cardMonth,g.monthNet,g.monthIncome,g.monthExpense)
      self.cardTotal.value:SetText(UI:MoneyInline(g.totalWithBank,false))
      self.cardTotal.income:SetText("캐릭터  "..UI:MoneyInline(g.tracked,false))
      self.cardTotal.expense:SetText(bankText)
    end

    self:EnsureGoldRows(#(g.characters or {}))
    for _,row in ipairs(self.goldRows) do
      row.charKey=nil; row.rank:SetText(""); row.name:SetText(""); row.amount:SetText(""); row:Hide()
      row:SetBackdropColor(0,0,0,0); row:SetBackdropBorderColor(0,0,0,0)
    end
    local viewHeight=self.charScroll:GetHeight() or 1
    self.charChild:SetWidth(math.max(1,(self.charScroll:GetWidth() or 334)-4))
    self.charChild:SetHeight(math.max(viewHeight,GOLD_LIST_TOP_PAD + #g.characters*GOLD_ROW_STEP + 4))
    -- Never allow a stale fractional/negative scroll position to cut into row 1.
    if self.charScroll and self.charScroll.GetVerticalScroll and self.charScroll.SetVerticalScroll then
      local maxScroll=math.max(0,(self.charChild:GetHeight() or viewHeight)-viewHeight)
      local current=self.charScroll:GetVerticalScroll() or 0
      self.charScroll:SetVerticalScroll(clamp(current,0,maxScroll))
    end
    if self.charScroll.NiniUpdate then self.charScroll.NiniUpdate() end
    for i,c in ipairs(g.characters or {}) do
      local row=self.goldRows[i]
      row.charKey=c.key; row.charName=c.name; row.realm=c.realm; row.lastSeen=c.lastSeen; row.verified=c.goldVerified
      row.rank:SetText(i..".")
      row.name:SetText(c.name or "?")
      local classColor=c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
      if classColor then row.name:SetTextColor(classColor.r,classColor.g,classColor.b,1) else row.name:SetTextColor(C.text[1],C.text[2],C.text[3],1) end
      row.amount:SetText(UI:MoneyShort(c.gold)); row.gold=c.gold
      row.amount:SetTextColor(C.text[1],C.text[2],C.text[3],1)
      row:Show()
      if self.selectedChar==c.key then
        row:SetBackdropColor(C.accent[1]*.18,C.accent[2]*.18,C.accent[3]*.18,1)
        row:SetBackdropBorderColor(C.accent[1],C.accent[2],C.accent[3],.88)
        row.amount:SetTextColor(C.accent[1],C.accent[2],C.accent[3],1)
      end
    end
    self.charCount:SetText(#g.characters.."캐릭터")
    self.totalLine:SetText("캐릭터 합계  "..UI:MoneyInline(g.tracked,false))
    if g.warbandGold~=nil then
      local updated=g.warbandUpdated and date("%m/%d %H:%M",g.warbandUpdated) or "-"
      self.bankLine:SetText("전투부대 은행  "..UI:MoneyInline(g.warbandGold,false).."  ·  "..updated)
    else self.bankLine:SetText("전투부대 은행 · 은행을 한 번 열면 잔액을 저장합니다.") end
    if self.selectedChar then
      local selected=""
      for _,c in ipairs(g.characters) do if c.key==self.selectedChar then selected=c.name or "" break end end
      self.charSelected:SetText(selected~="" and (selected.." 거래만 표시") or "전체 거래 내역 표시")
    else self.charSelected:SetText("전체 거래 내역 표시") end
    setButtonActive(self.allButton,self.selectedChar==nil)
    self:RefreshLedger(g)
  end
end
function UI:BuildMedia()
  local p=self:NewPage("MEDIA")
  self:PrepareAccordionPage(p)
  local function mediaDB() return NT:GetDB().modules.media end

  local function setControlEnabled(control,enabled)
    if not control then return end
    control:SetAlpha(enabled and 1 or .34)
    if control.EnableMouse then control:EnableMouse(enabled) end
    if control.slider and control.slider.EnableMouse then control.slider:EnableMouse(enabled) end
    if control.button and control.button.EnableMouse then control.button:EnableMouse(enabled) end
  end

  -- 1) GTFO · 위험 경고음 -----------------------------------------------------------
  local gtfo=self:AccordionSection(p,"gtfo","GTFO · 위험 경고음","바닥 위험 경고 종류 · BigWigs 발밑음 브리지",176,true)   -- 2.15.0: 아래 빈 줄 없앰 (210 → 176)
  p.gtfoRows={}
  local function proxy()
    local m=NT:GetMediaStatus(); if not m.gtfoReady then return nil end
    return {high=m.gtfoHigh,low=m.gtfoLow,fail=m.gtfoFail,friendly=m.gtfoFriendly}
  end
  local function setLevel(level,on)
    if type(_G.NiniMedia_SetGTFOCategory)~="function" or not _G.NiniMedia_SetGTFOCategory(level,on) then
      NT:Print("GTFO가 설치/로드되어 있는지 확인하세요.")
    end
  end
  local labels={{"큰 피해 · High Damage","high",1},{"낮은 피해 · Low Damage","low",2},{"실수 / 실패 · Fail","fail",3},{"아군 피해 · Friendly Fire","friendly",4}}
  for i,it in ipairs(labels) do
    local row=self:Toggle(gtfo.body,it[1],it[2],proxy,function(v) setLevel(it[3],v) end,-16-(i-1)*38)
    row:ClearAllPoints(); row:SetPoint("TOPLEFT",18,-12-(i-1)*38); row:SetSize(348,36)
    p.gtfoRows[#p.gtfoRows+1]=row
  end

  local gtfoInfo=CreateFrame("Frame",nil,gtfo.body,"BackdropTemplate")
  gtfoInfo:SetPoint("TOPLEFT",382,-14); gtfoInfo:SetPoint("TOPRIGHT",-18,-14); gtfoInfo:SetHeight(108)
  self:Backdrop(gtfoInfo,C.panel2,C.border)
  gtfoInfo:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],0.52)
  p.mediaStatus=self:Font(gtfoInfo,10,"",C.text)
  p.mediaStatus:SetPoint("TOPLEFT",14,-14); p.mediaStatus:SetPoint("RIGHT",-14,0); p.mediaStatus:SetJustifyH("LEFT")

  local b1=self:Button(gtfo.body,"발밑 소리 테스트",144,26,function()
    if type(_G.NiniMedia_TestFloorSound)=="function" then _G.NiniMedia_TestFloorSound() end
    C_Timer.After(.15,function() UI:RefreshVisiblePage() end)
  end); b1:SetPoint("TOPLEFT",382,-130)
  local b2=self:Button(gtfo.body,"GTFO 소리 재적용",144,26,function()
    if type(_G.NiniMedia_ReapplyGTFO)=="function" then _G.NiniMedia_ReapplyGTFO() end
    C_Timer.After(.15,function() UI:RefreshVisiblePage() end)
  end); b2:SetPoint("LEFT",b1,"RIGHT",10,0)

  -- 2) 효과음 ------------------------------------------------------------------------
  local effects=self:AccordionSection(p,"effects","효과음","뜌미 초읽기/승리 · 점프 WaterDrop",182,false)
  local voiceCard=CreateFrame("Frame",nil,effects.body,"BackdropTemplate")
  voiceCard:SetPoint("TOPLEFT",18,-16); voiceCard:SetSize(348,150)
  self:Backdrop(voiceCard,C.panel2,C.border)
  voiceCard:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],0.52)
  local voiceTitle=self:Font(voiceCard,11,"뜌미 음성",C.text); voiceTitle:SetPoint("TOPLEFT",14,-14)
  p.voiceStatus=self:Font(voiceCard,9,"",C.muted); p.voiceStatus:SetPoint("TOPLEFT",14,-44); p.voiceStatus:SetPoint("RIGHT",-14,0)
  local vb=self:Button(voiceCard,"승리 소리 테스트",140,26,function() NT:TestVictorySound() end); vb:SetPoint("BOTTOMLEFT",14,14)

  local jumpCard=CreateFrame("Frame",nil,effects.body,"BackdropTemplate")
  jumpCard:SetPoint("TOPLEFT",382,-16); jumpCard:SetPoint("TOPRIGHT",-18,-16); jumpCard:SetHeight(150)
  self:Backdrop(jumpCard,C.panel2,C.border)
  jumpCard:SetBackdropColor(C.panel2[1],C.panel2[2],C.panel2[3],0.52)
  local jumpTitle=self:Font(jumpCard,11,"점프 효과음",C.text); jumpTitle:SetPoint("TOPLEFT",14,-14)
  p.jumpRow=self:Toggle(jumpCard,"점프 소리 사용","jumpSoundEnabled",mediaDB,function() NT:RefreshJumpSound() end,-42)
  p.jumpRow:ClearAllPoints(); p.jumpRow:SetPoint("TOPLEFT",10,-36); p.jumpRow:SetPoint("TOPRIGHT",-10,-36)
  local jumpTest=self:Button(jumpCard,"점프 소리 테스트",140,26,function() NT:TestJumpSound() end); jumpTest:SetPoint("BOTTOMLEFT",14,14)

  -- 3) CallMe · 이름 호출 -------------------------------------------------------------
  local callme=self:AccordionSection(p,"callme","CallMe · 이름 호출","'니니' · 캐릭터 이름 · 등록 별명 감지 후 Navi Hey",224,false)
  p.callMeRow=self:Toggle(callme.body,"내 이름 / 별명 호출 알림","callMeEnabled",mediaDB,nil,-12)
  p.callMeRow:ClearAllPoints(); p.callMeRow:SetPoint("TOPLEFT",18,-10); p.callMeRow:SetPoint("TOPRIGHT",-180,-10); p.callMeRow:SetHeight(38)
  local callTest=self:Button(callme.body,"Hey 소리 테스트",142,26,function() NT:TestCallMeSound() end); callTest:SetPoint("TOPRIGHT",-18,-14)

  p.callMeVolumeRow=self:SliderRow(callme.body,"Hey 소리 크기",-54,50,250,10,
    function() return NT.GetCallMeVolume and NT:GetCallMeVolume() or (mediaDB().callMeVolume or 160) end,
    function(v) if NT.SetCallMeVolume then NT:SetCallMeVolume(v) else mediaDB().callMeVolume=math.floor(v+.5) end end,
    function(v) return math.floor(v+.5).."%" end)

  local aliasLabel=self:Font(callme.body,10,"별명",C.text); aliasLabel:SetPoint("TOPLEFT",18,-106)
  local aliasFrame=CreateFrame("Frame",nil,callme.body,"BackdropTemplate")
  aliasFrame:SetPoint("TOPLEFT",78,-100); aliasFrame:SetPoint("TOPRIGHT",-174,-100); aliasFrame:SetHeight(30)
  self:Backdrop(aliasFrame,C.panel2,C.border)
  local aliasEdit=CreateFrame("EditBox",nil,aliasFrame)
  aliasEdit:SetPoint("TOPLEFT",8,-3); aliasEdit:SetPoint("BOTTOMRIGHT",-8,3)
  aliasEdit:SetAutoFocus(false); aliasEdit:SetFontObject(ChatFontNormal); aliasEdit:SetTextInsets(2,2,0,0); aliasEdit:SetMaxLetters(300)
  p.callMeAliasEdit=aliasEdit
  local function saveAliases()
    local ok,text=NT:SetCallMeAliasesText(aliasEdit:GetText() or "")
    if ok then
      aliasEdit:SetText(text or ""); aliasEdit:ClearFocus()
      NT:Print("CallMe 별명 저장: "..((text and text~="") and text or "없음"))
    end
  end
  aliasEdit:SetScript("OnEnterPressed",saveAliases)
  aliasEdit:SetScript("OnEscapePressed",function(self) self:SetText(NT:GetCallMeAliasesText() or ""); self:ClearFocus() end)
  local aliasSave=self:Button(callme.body,"별명 저장",128,26,saveAliases); aliasSave:SetPoint("TOPRIGHT",-18,-101)
  local callNote=self:Font(callme.body,9,"쉼표로 여러 개 등록 · '니니'와 현재 캐릭터 이름은 자동 포함",C.muted)
  callNote:SetPoint("TOPLEFT",18,-143); callNote:SetPoint("RIGHT",-18,0)
  local callNote2=self:Font(callme.body,9,"내가 직접 보낸 채팅은 제외 · 호출 시 Navi 채팅에도 ★ 강조 표시",C.muted)
  callNote2:SetPoint("TOPLEFT",18,-170); callNote2:SetPoint("RIGHT",-18,0)
  local callNote3=self:Font(callme.body,9,"Hey 음량은 50~250% · 기본 160% · Master 채널로 재생",C.muted)
  callNote3:SetPoint("TOPLEFT",18,-197); callNote3:SetPoint("RIGHT",-18,0)

  -- 4) Navi · 마우스 커서 -------------------------------------------------------------
  local ND=6   -- 2.9.0: 켜기/끄기 6줄 없앰 (가운데 효과 · 가운데 요정 · 어두운 받침만 남음)
  local navi=self:AccordionSection(p,"navi","Navi · 마우스 커서","커서 강조 효과 · 실시간 미리보기 · Navi 채팅",354+ND,false)
  p.naviCursorRow=self:Toggle(navi.body,"마우스 Navi 사용","naviCursorEnabled",mediaDB,function(v) NT:SetNaviCursorEnabled(v) end,-10)
  p.naviCursorRow:ClearAllPoints(); p.naviCursorRow:SetPoint("TOPLEFT",18,-8); p.naviCursorRow:SetSize(348,36)
  -- 2.7.1: 커서 링 · 반짝임 효과는 항상 켬 (토글 없음)
  p.naviScaleRow=self:SliderRow(navi.body,"크기",-50,70,140,5,
    function() return NT.GetNaviCursorScale and NT:GetNaviCursorScale() or (mediaDB().naviCursorScale or 100) end,
    function(v) if NT.SetNaviCursorScale then NT:SetNaviCursorScale(v) else mediaDB().naviCursorScale=math.floor(v+.5) end end,
    function(v) return math.floor(v+.5).."%" end)
  p.naviScaleRow:ClearAllPoints(); p.naviScaleRow:SetPoint("TOPLEFT",18,-46); p.naviScaleRow:SetSize(348,34)
  -- 2.9.0: 꼬리 · 죽은 모습 · 시전 링 · 둘레 구슬 · 감정표현 색 · 어그로 원 = 메뉴 없이 항상 켬
  p.naviOptRows={}
  if NT.NAVI_SPARK_CHOICES then
    local sitems={}
    for _,c in ipairs(NT.NAVI_SPARK_CHOICES) do sitems[#sitems+1]={value=c.id,text=c.name} end
    p.naviSparkRow=self:DropdownRow(navi.body,"가운데 효과",-84,sitems,
      function() return NT.NaviSparkModelID and NT.NaviSparkModelID() or (NT.FOREVER and 165816 or 0) end,
      function(v) if NT.SetNaviSparkModel then NT:SetNaviSparkModel(v) end; if UI.RefreshVisiblePage then UI:RefreshVisiblePage() end end,200)
    p.naviSparkRow:ClearAllPoints(); p.naviSparkRow:SetPoint("TOPLEFT",18,-84); p.naviSparkRow:SetSize(348,34)
  end
  if NT.NAVI_FAIRY_CHOICES then   -- 2.8.21: 가운데 요정 = 요정 / 내 직업 요정
    p.naviFairyRow=self:DropdownRow(navi.body,"가운데 요정",-122,NT.NAVI_FAIRY_CHOICES,
      function() local d=mediaDB(); return (d and d.naviFairyStyle) or "fairy" end,
      function(v) if NT.SetNaviFairyStyle then NT:SetNaviFairyStyle(v) end; if UI.RefreshVisiblePage then UI:RefreshVisiblePage() end end,200)
    p.naviFairyRow:ClearAllPoints(); p.naviFairyRow:SetPoint("TOPLEFT",18,-122); p.naviFairyRow:SetSize(348,34)
  end
  -- 2.9.0: 어두운 받침 원 진하기 (포에버 위크오라 v1.0.11 · 0 = 끔)
  p.naviBackdropRow=self:SliderRow(navi.body,"어두운 받침",-160,0,100,5,
    function() return NT.GetNaviBackdrop and NT:GetNaviBackdrop() or 100 end,
    function(v) if NT.SetNaviBackdrop then NT:SetNaviBackdrop(v) end end,
    function(v) v=math.floor(v+.5); return v==0 and "끔" or (v.."%") end)
  p.naviBackdropRow:ClearAllPoints(); p.naviBackdropRow:SetPoint("TOPLEFT",18,-160); p.naviBackdropRow:SetSize(348,34)

  -- Animated preview using the same geometry/offsets as NaviCursor.lua.
  -- Keep a dedicated preview scale instead of collapsing every layer onto one center point.
  local preview=CreateFrame("Frame",nil,navi.body,"BackdropTemplate")
  preview:SetPoint("TOPLEFT",382,-12); preview:SetPoint("TOPRIGHT",-18,-12); preview:SetHeight(178)
  self:Backdrop(preview,C.panel2,C.border)
  preview:SetBackdropColor(.025,.045,.070,.92)
  local previewTitle=self:Font(preview,9,"실시간 Navi 미리보기",C.muted); previewTitle:SetPoint("TOPLEFT",12,-10)
  local center=CreateFrame("Frame",nil,preview); center:SetSize(1,1); center:SetPoint("CENTER",-34,-24)
  local PREVIEW_SCALE=.82

  local function makePreviewTexture(name,w,h,x,y,textureOrAtlas,color,alpha)
    local region=CreateFrame("Frame",nil,center)
    region.name=name; region.baseWidth=w; region.baseHeight=h; region.baseX=x; region.baseY=y; region.baseAlpha=alpha or 1
    region:SetSize(w*PREVIEW_SCALE,h*PREVIEW_SCALE)
    region:SetPoint("CENTER",center,"CENTER",x*PREVIEW_SCALE,y*PREVIEW_SCALE)
    local tex=region:CreateTexture(nil,"ARTWORK"); tex:SetAllPoints(region)
    local atlas=false
    if type(textureOrAtlas)=="string" then
      if C_Texture and C_Texture.GetAtlasInfo then local ok,info=pcall(C_Texture.GetAtlasInfo,textureOrAtlas); atlas=ok and info and true or false end
      if not atlas and GetAtlasInfo then local ok,info=pcall(GetAtlasInfo,textureOrAtlas); atlas=ok and info and true or false end
    end
    if atlas and tex.SetAtlas then
      pcall(tex.SetAtlas,tex,textureOrAtlas)
    else
      local ok=pcall(tex.SetTexture,tex,textureOrAtlas,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
      if not ok then pcall(tex.SetTexture,tex,textureOrAtlas) end
    end
    if tex.SetDesaturated then tex:SetDesaturated(false) end
    tex:SetBlendMode("ADD")
    local r,g,b,a=unpack(color); tex:SetVertexColor(r,g,b,a)
    region.texture=tex; region:SetAlpha(region.baseAlpha)
    return region
  end

  local pvBackground=makePreviewTexture("background",30,30,56.817220306396,48.241638183594,"Interface\\AddOns\\NiniTools\\Media\\Aura87.tga",{1,1,1,1},.6)
  p.naviPvFairy=pvBackground.texture   -- 2.8.21: 미리보기도 고른 요정
  p.naviPvBackground=pvBackground; p.naviPvCenter=center; p.naviPvScale=PREVIEW_SCALE
  local pvModelRegion=CreateFrame("Frame",nil,center)
  pvModelRegion.baseWidth=76.449096679688; pvModelRegion.baseHeight=79.665534973145; pvModelRegion.baseX=53.602864837646; pvModelRegion.baseY=45.025573730469; pvModelRegion.baseAlpha=.5
  pvModelRegion:SetSize(pvModelRegion.baseWidth*PREVIEW_SCALE,pvModelRegion.baseHeight*PREVIEW_SCALE)
  pvModelRegion:SetPoint("CENTER",center,"CENTER",pvModelRegion.baseX*PREVIEW_SCALE,pvModelRegion.baseY*PREVIEW_SCALE); pvModelRegion:SetAlpha(.5)
  local pvModel=CreateFrame("PlayerModel",nil,pvModelRegion); pvModel:SetAllPoints(pvModelRegion)
  if pvModel.SetKeepModelOnHide then pcall(pvModel.SetKeepModelOnHide,pvModel,true) end
  pcall(pvModel.SetModel,pvModel,166890); if pvModel.SetPortraitZoom then pcall(pvModel.SetPortraitZoom,pvModel,0) end; if pvModel.ClearTransform then pcall(pvModel.ClearTransform,pvModel) end; if pvModel.SetPosition then pcall(pvModel.SetPosition,pvModel,-5.05,0,-1.9) end; if pvModel.SetFacing then pcall(pvModel.SetFacing,pvModel,0) end
  local pvOrb=makePreviewTexture("orb",60,60,53.602864837646,45.025573730469,"Artifacts-Anim-Orb",{0.462745,0.549020,1,.65},1)
  p.naviPvOrb=pvOrb; p.naviPvModel=pvModelRegion
  -- 2.18.1: 고른 「가운데 반짝임 효과」 도 미리보기에 (실제 커서와 같은 모델 · 자리 · 크기 · 층)
  local pvSpark
  if NT.NaviSparkLook then
    pvSpark=CreateFrame("Frame",nil,center); pvSpark.baseX=0; pvSpark.baseY=0; pvSpark.baseWidth=1; pvSpark.baseHeight=1
    local sm=CreateFrame("PlayerModel",nil,pvSpark); sm:SetAllPoints(pvSpark)
    if sm.SetKeepModelOnHide then pcall(sm.SetKeepModelOnHide,sm,true) end
    pvSpark:SetFrameLevel(center:GetFrameLevel()+6); pvSpark:Hide()
    preview:HookScript("OnShow",function() pvSpark.modelID=nil end)
    pvSpark.Sync=function(s)
      local id,w,h,x,y=NT.NaviSparkLook()
      s.baseWidth,s.baseHeight,s.baseX,s.baseY=w,h,x,y
      if id~=s.modelID then s.modelID=id; if id~=0 then NT.NaviConfigureSparkModel(sm,id) end end
      return id~=0
    end
    p.naviPvSpark=pvSpark
  end
  local pvCircle=makePreviewTexture("circle",60,60,53.602864837646,45.025573730469,"BonusChest-CircleGlow",{0,0.05882353335619,1,1},1)   -- 2.9.0: 60 · 위크오라 색
  -- 2.9.0: 어두운 받침 (맨 아래 · 덮는 색)
  local pvBackdrop=makePreviewTexture("backdrop",50,50,53.602864837646,45.025573730469,"Interface\\AddOns\\NiniTools\\Media\\NaviBackdrop.tga",{0,0.0078431377187371,0.18823529779911,1},1)
  pvBackdrop.texture:SetBlendMode("BLEND"); pvBackdrop:SetFrameLevel(center:GetFrameLevel())
  -- 2.8.16: 실제 커서와 같게 요정 뒤 하늘색 빛 10% (NaviCursor.lua coreGlow)
  local pvCore=makePreviewTexture("core",30,30,53.602864837646,45.025573730469,"BonusChest-CircleGlow",{0,0.72156864404678,1,1},.10)
  pvBackground:SetFrameLevel(center:GetFrameLevel()+1); pvCore:SetFrameLevel(center:GetFrameLevel()+1); pvModelRegion:SetFrameLevel(center:GetFrameLevel()+2); pvOrb:SetFrameLevel(center:GetFrameLevel()+3); pvCircle:SetFrameLevel(center:GetFrameLevel()+4)
  -- 2.7.1: ✥ 는 게임 글꼴에 없어 □ 로 보였음 → 실제 마우스 커서 그림 (커서 끝이 가운데)
  local cursorHolder=CreateFrame("Frame",nil,preview); cursorHolder:SetAllPoints(preview); cursorHolder:SetFrameLevel(center:GetFrameLevel()+10)
  local cursorGlyph=cursorHolder:CreateTexture(nil,"OVERLAY"); cursorGlyph:SetTexture("Interface\\Cursor\\Point")
  cursorGlyph:SetSize(24,24); cursorGlyph:SetPoint("TOPLEFT",center,"CENTER",-1,1); cursorGlyph:SetAlpha(.88)
  local pvBorn=GetTime()
  preview:SetScript("OnUpdate",function()
    local db=mediaDB(); if not db then return end
    local enabled=db.naviCursorEnabled~=false
    local ring,glow=true,true   -- 2.7.1: 항상 켬
    local scale=math.max(.7,math.min(1.4,(tonumber(db.naviCursorScale) or 100)/100))*PREVIEW_SCALE
    local age=GetTime()-pvBorn
    local progress=((age%0.75)/0.75)
    local angle=(progress*2*math.pi)-(math.pi/2)
    local pulse=1+(((math.sin(angle)+1)/2)*.05)
    local function geometry(region,factor)
      region:SetSize(region.baseWidth*scale*factor,region.baseHeight*scale*factor)
      region:ClearAllPoints()
      region:SetPoint("CENTER",center,"CENTER",region.baseX*scale,region.baseY*scale)
    end
    pvBackground:SetShown(enabled and glow); pvCore:SetShown(enabled and glow); pvOrb:SetShown(enabled and glow); pvCircle:SetShown(enabled and ring); pvModelRegion:SetShown(enabled); cursorGlyph:SetShown(enabled)
    geometry(pvBackground,pulse); geometry(pvCore,pulse); geometry(pvOrb,pulse); geometry(pvCircle,pulse); geometry(pvModelRegion,1); geometry(pvBackdrop,pulse)
    if pvSpark then local on=pvSpark:Sync(); pvSpark:SetShown(enabled and on); geometry(pvSpark,1) end
    local bd=(tonumber(db.naviBackdrop) or 100)/100
    pvBackdrop:SetShown(enabled and bd>0); pvBackdrop:SetAlpha(bd)
    pvBackground:SetAlpha(enabled and pvBackground.baseAlpha or .15); pvCore:SetAlpha(enabled and pvCore.baseAlpha or .1); pvOrb:SetAlpha(enabled and (pvOrb.baseAlpha or 1) or .15); pvCircle:SetAlpha(enabled and 1 or .15); pvModelRegion:SetAlpha(enabled and pvModelRegion.baseAlpha or .15)
    cursorGlyph:SetAlpha(enabled and .88 or .18)
  end)
  local pvNote=self:Font(preview,8,"실제 Navi 오프셋 · 비율 · 알파를 그대로 축소 재현",C.muted); pvNote:SetPoint("BOTTOMLEFT",8,22); pvNote:SetPoint("BOTTOMRIGHT",-8,22); self:SingleLine(pvNote)
  -- 2.8.12: 출처 표기
  local pvCredit=self:Font(preview,7,"모양 참고: Untrue 「UntrueUI - Navi Cursor」 · 꼬리 아이디어: Lumen",C.muted); pvCredit:SetPoint("BOTTOMLEFT",8,8); pvCredit:SetPoint("BOTTOMRIGHT",-8,8); self:SingleLine(pvCredit)
  p.naviPreview=preview

  local sep=navi.body:CreateTexture(nil,"ARTWORK"); sep:SetColorTexture(C.border[1],C.border[2],C.border[3],.6); sep:SetPoint("TOPLEFT",18,-202-ND); sep:SetPoint("TOPRIGHT",-18,-202-ND); sep:SetHeight(1)
  local chatTitle=self:Font(navi.body,10,"Navi 채팅",C.text); chatTitle:SetPoint("TOPLEFT",18,-220-ND)
  p.naviChatRow=self:Toggle(navi.body,"Navi 채팅창 사용","naviChatEnabled",mediaDB,function(v) NT:SetNaviChatEnabled(v) end,-236-ND)
  p.naviChatRow:ClearAllPoints(); p.naviChatRow:SetPoint("TOPLEFT",18,-234-ND); p.naviChatRow:SetSize(348,36)
  p.naviFontRow=self:SliderRow(navi.body,"채팅 글자 크기",-276-ND,8,32,1,function() return NT:GetNaviChatFontSize() end,function(v) NT:SetNaviChatFontSize(v) end,function(v) return math.floor(v+.5).." px" end)
  p.naviFontRow:ClearAllPoints(); p.naviFontRow:SetPoint("TOPLEFT",18,-272-ND); p.naviFontRow:SetSize(348,34)
  p.naviMove=self:Button(navi.body,"채팅 위치 이동",130,26,function() NT:SetNaviChatUnlocked(not NT:IsNaviChatUnlocked()); UI:RefreshVisiblePage() end); p.naviMove:SetPoint("TOPLEFT",18,-314-ND)
  local naviTest=self:Button(navi.body,"채팅 테스트",112,26,function() NT:TestNaviChat() end); naviTest:SetPoint("LEFT",p.naviMove,"RIGHT",8,0)
  local naviReset=self:Button(navi.body,"위치 초기화",112,26,function() NT:ResetNaviChatPosition(); UI:RefreshVisiblePage() end); naviReset:SetPoint("LEFT",naviTest,"RIGHT",8,0)
  local naviNote=self:Font(navi.body,8,"일반 채팅은 휴식/비전투에서 간헐 표시 · 이름/별명 호출은 항상 강조",C.muted); naviNote:SetPoint("TOPLEFT",382,-242-ND); naviNote:SetPoint("RIGHT",-18,0); naviNote:SetJustifyH("LEFT"); naviNote:SetWordWrap(true)

  -- 2.20.0: 블러드 음악 (본섭 · 음악/그림 파일은 사용자 것)
  if NT.Lust then
    local L=NT.Lust
    local function lustDB() return L:GetDB() end
    local lust=self:AccordionSection(p,"lust","블러드 음악","블러드가 걸리면 내 음악 + 도는 그림 + 남은 시간 40초",286,false)
    p.lustSection=lust
    p.lustRow=self:Toggle(lust.body,"블러드 음악 켜기","enabled",lustDB,function(v) L:SetEnabled(v) end,-8)
    p.lustImageRow=self:Toggle(lust.body,"그림과 남은 시간도 보이기","image",lustDB,function(v) L:SetImage(v) end,-48)
    p.lustChannelRow=self:DropdownRow(lust.body,"소리 채널",-90,
      {{value="SFX",text="효과음"},{value="Master",text="주 음량"},{value="Music",text="음악"},{value="Dialog",text="대화"}},
      function() return lustDB().channel end,function(v) lustDB().channel=v end)
    p.lustSizeRow=self:SliderRow(lust.body,"그림 크기",-130,80,400,8,function() return lustDB().size end,function(v) L:SetSize(v) end,
      function(v) return math.floor(v+.5).." px" end)
    p.lustTest=self:Button(lust.body,"미리보기",110,26,function() L:Test(); UI:RefreshVisiblePage() end); p.lustTest:SetPoint("TOPLEFT",18,-176)
    p.lustMove=self:Button(lust.body,"위치 이동",94,26,function() L:SetUnlocked(not L:IsUnlocked()); UI:RefreshVisiblePage() end); p.lustMove:SetPoint("LEFT",p.lustTest,"RIGHT",8,0)
    local lustReset=self:Button(lust.body,"위치 초기화",104,26,function() L:ResetPosition() end); lustReset:SetPoint("LEFT",p.lustMove,"RIGHT",8,0)
    local lustNote=self:Font(lust.body,9,"음악과 그림은 들어 있지 않아요. 와우 폴더 _retail_\\Interface\\pedrolust 안에 pedrolust.mp3 와 pedro.x8y4f32w192h192W1024H2048.tga 를 넣어 주세요.\n파일을 새로 넣거나 바꾸면 게임을 완전히 껐다 켜야 읽힙니다. 다른 음악을 쓰려면 같은 이름으로 바꿔 넣으면 됩니다.",C.muted)
    lustNote:SetPoint("TOPLEFT",18,-216); lustNote:SetPoint("RIGHT",-18,0); lustNote:SetJustifyH("LEFT"); lustNote:SetWordWrap(true)
    L.onChange=function() UI:RefreshVisiblePage() end
  end

  self:AccordionGroups(p,{{"sound","경고·효과음"},{"callme","이름 호출"},{"navi","Navi"}},"MEDIA",{
    gtfo="sound",effects="sound",lust="sound",callme="callme",navi="navi",
  })

  p.Refresh=function(self)
    local m=NT:GetMediaStatus()
    local db=mediaDB()

    for _,row in ipairs(self.gtfoRows) do row:Refresh() end
    local enabledCount=0
    for _,v in ipairs({m.gtfoHigh,m.gtfoLow,m.gtfoFail,m.gtfoFriendly}) do if v then enabledCount=enabledCount+1 end end
    if not m.gtfoLoaded then
      gtfo:SetState("미설치","bad")
      self.mediaStatus:SetText("GTFO 미설치/미로드\nBigWigs 발밑음 브리지는 GTFO 로드 후 적용됩니다.")
    else
      gtfo:SetState(string.format("%d/4 · v%s",enabledCount,m.gtfoVersion),m.gtfoReady and "good" or "warn")
      self.mediaStatus:SetText(string.format("GTFO v%s\nBigWigs 발밑음 %s\nVolume %s · %s",m.gtfoVersion,m.gtfoOverride and "적용됨" or "미적용",tostring(m.gtfoVolume),m.gtfoChannel))
    end

    self.jumpRow:Refresh()
    self.voiceStatus:SetText(string.format("초읽기 1~5  %s\n승리 사운드  %s",m.countdown and "등록됨" or "미등록",m.victory and "등록됨" or "미등록"))
    effects:SetState(string.format("카운트 %s · 점프 %s",m.countdown and "OK" or "-",db.jumpSoundEnabled~=false and "ON" or "OFF"),m.countdown and "good" or "warn")

    if self.lustSection then
      local L=NT.Lust; local ldb=L:GetDB()
      self.lustRow:Refresh(); self.lustImageRow:Refresh(); self.lustChannelRow:Refresh(); self.lustSizeRow:Refresh()
      self.lustTest.label:SetText(L:Playing() and "멈추기" or "미리보기")
      self.lustMove.label:SetText(L:IsUnlocked() and "위치 고정" or "위치 이동")
      self.lustSection:SetEnabledState(ldb.enabled)
      self.lustSection:SetState(L.missing and "음악 파일 없음" or (ldb.enabled and "켜짐" or "꺼짐"),L.missing and "warn" or (ldb.enabled and "accent" or nil))
    end

    self.callMeRow:Refresh(); self.callMeVolumeRow:Refresh()
    callme:SetEnabledState(db.callMeEnabled~=false)
    local aliases=NT:GetCallMeAliasesText() or ""
    local aliasCount=0
    for _ in aliases:gmatch("[^,]+") do aliasCount=aliasCount+1 end
    local callVolume=NT.GetCallMeVolume and NT:GetCallMeVolume() or (tonumber(db.callMeVolume) or 160)
    callme:SetState(string.format("%s · Hey %d%%",aliasCount>0 and (aliasCount.."개 별명") or "기본 이름",callVolume),db.callMeEnabled~=false and "accent" or nil)
    if self.callMeAliasEdit and not self.callMeAliasEdit:HasFocus() and self.callMeAliasEdit:GetText()~=aliases then self.callMeAliasEdit:SetText(aliases) end
    local callEnabled=db.callMeEnabled~=false
    setControlEnabled(self.callMeVolumeRow,callEnabled)
    aliasEdit:SetAlpha(callEnabled and 1 or .34); aliasEdit:EnableMouse(callEnabled); aliasSave:SetAlpha(callEnabled and 1 or .34); aliasSave:EnableMouse(callEnabled)

    self.naviCursorRow:Refresh(); self.naviScaleRow:Refresh(); self.naviChatRow:Refresh(); self.naviFontRow:Refresh()
    local cursorOn=db.naviCursorEnabled~=false
    for _,row in ipairs(self.naviOptRows or {}) do row:Refresh(); setControlEnabled(row,cursorOn) end
    if self.naviSparkRow then self.naviSparkRow:Refresh(); setControlEnabled(self.naviSparkRow,cursorOn) end
    if self.naviFairyRow then self.naviFairyRow:Refresh(); setControlEnabled(self.naviFairyRow,cursorOn) end
    if self.naviPvFairy and NT.NaviFairyTexture then pcall(self.naviPvFairy.SetTexture,self.naviPvFairy,NT.NaviFairyTexture()) end
    if self.naviPvBackground and NT.NaviFairyLook then   -- 미리보기도 실제 커서와 같은 크기 · 투명도 · 겹침
      local pv=self.naviPvBackground; local lk=NT.NaviFairyLook()
      pcall(pv.texture.SetBlendMode,pv.texture,lk.blend); pv.baseWidth,pv.baseHeight,pv.baseAlpha=lk.size,lk.size,lk.alpha; if lk.x then pv.baseX,pv.baseY=lk.x,lk.y end
      pv:SetSize(lk.size*(self.naviPvScale or 1),lk.size*(self.naviPvScale or 1)); pv:SetAlpha(lk.alpha)
      if self.naviPvCenter then pv:SetFrameLevel(self.naviPvCenter:GetFrameLevel()+(lk.level or 1)) end
      local dim=lk.dim or 1
      if self.naviPvModel then self.naviPvModel.baseAlpha=.5*dim; self.naviPvModel:SetAlpha(.5*dim) end
      local orbA=NT.NaviOrbAlpha and NT.NaviOrbAlpha() or dim   -- 2.8.23: 구슬은 따로 (기본 켬)
      if self.naviPvOrb then self.naviPvOrb.baseAlpha=orbA; self.naviPvOrb:SetAlpha(orbA) end
    end
    local chatOn=db.naviChatEnabled~=false
    navi:SetEnabledState(cursorOn)
    navi:SetState(string.format("커서 %d%% · 채팅 %s",tonumber(db.naviCursorScale) or 100,chatOn and "ON" or "OFF"),cursorOn and "accent" or nil)
    setControlEnabled(self.naviScaleRow,cursorOn)
    setControlEnabled(self.naviFontRow,chatOn); self.naviMove:SetAlpha(chatOn and 1 or .34); self.naviMove:EnableMouse(chatOn); naviTest:SetAlpha(chatOn and 1 or .34); naviTest:EnableMouse(chatOn); naviReset:SetAlpha(chatOn and 1 or .34); naviReset:EnableMouse(chatOn)
    if self.naviMove and self.naviMove.label then self.naviMove.label:SetText(NT:IsNaviChatUnlocked() and "채팅 위치 고정" or "채팅 위치 이동") end
  end

  p:LayoutAccordions()
end

function UI:BuildQOL()
  local p=self:NewPage("QOL")
  self:PrepareAccordionPage(p)
  local mainDB=function() return NT:GetDB() end
  -- 2.8.0: 포에버는 Waypoints 모듈을 싣지 않는다 (NaowhForever 웨이포인트 핀과 겹침) → 빈 설정으로 대신
  local waypointStub={enabled=false,showName=true,glow=true,alwaysShow=false,scale=1}
  local waypointDB=function() return NT.Waypoints and NT.Waypoints:GetDB() or waypointStub end

  local function setControlEnabled(control,enabled)
    if not control then return end
    control:SetAlpha(enabled and 1 or .34)
    if control.EnableMouse then control:EnableMouse(enabled) end
    if control.slider and control.slider.EnableMouse then control.slider:EnableMouse(enabled) end
    if control.button and control.button.EnableMouse then control.button:EnableMouse(enabled) end
  end

  -- 1) Graphics / display -------------------------------------------------------------
  local graphics=self:AccordionSection(p,"graphics","그래픽 / 표시","그래픽 최적화 · 전투 CVar 프리셋과 현재값 백업",116,false)
  p.optimizeStatus=self:Font(graphics.body,9,"",C.muted)
  p.optimizeStatus:SetPoint("TOPLEFT",18,-12)
  p.optimizeStatus:SetPoint("RIGHT",-22,0)
  p.optimizeStatus:SetJustifyH("LEFT")

  local g1=self:Button(graphics.body,"그래픽 최적화",160,32,function()
    if _G.NiniKick and _G.NiniKick.ApplyNaowhGraphicsPreset then _G.NiniKick.ApplyNaowhGraphicsPreset() end
    C_Timer.After(.1,function() UI:RefreshVisiblePage() end)
  end)
  g1:SetPoint("TOPLEFT",18,-42)
  local g2=self:Button(graphics.body,"전투 옵션 적용",145,32,function()
    if _G.NiniKick and _G.NiniKick.ApplyNaowhCombatPreset then _G.NiniKick.ApplyNaowhCombatPreset() end
    C_Timer.After(.1,function() UI:RefreshVisiblePage() end)
  end)
  g2:SetPoint("LEFT",g1,"RIGHT",10,0)
  local g3=self:Button(graphics.body,"현재값 백업",130,32,function()
    if _G.NiniKick and _G.NiniKick.BackupOptimizationCVars then _G.NiniKick.BackupOptimizationCVars(true) end
    C_Timer.After(.1,function() UI:RefreshVisiblePage() end)
  end)
  g3:SetPoint("LEFT",g2,"RIGHT",10,0)
  local g4=self:Button(graphics.body,"백업 복원",120,32,function()
    if _G.NiniKick and _G.NiniKick.RestoreGraphicsBackup then _G.NiniKick.RestoreGraphicsBackup() end
    C_Timer.After(.1,function() UI:RefreshVisiblePage() end)
  end)
  g4:SetPoint("LEFT",g3,"RIGHT",10,0)
  local optNote=self:Font(graphics.body,8,"100% 렌더 · D3D12 · 저지연 3 · 레이드 그래픽 최적화 / 전투 옵션은 별도 적용",C.muted)
  optNote:SetPoint("BOTTOMLEFT",18,10); optNote:SetPoint("RIGHT",-18,0)
  graphics.forceHidden=NT.FOREVER   -- 2.8.0: 그래픽 프리셋은 차단 모듈(본섭) 기능

  -- 2) Waypoint guide ----------------------------------------------------------------
  local waypoint=self:AccordionSection(p,"waypoint","목적지 안내","지도 목적지를 이름 · 금빛 기둥으로 더 잘 보이게 표시",278,true)
  waypoint.forceHidden=not NT.Waypoints
  local wayLeft=CreateFrame("Frame",nil,waypoint.body)
  wayLeft:SetPoint("TOPLEFT",0,0); wayLeft:SetPoint("BOTTOMLEFT",0,0); wayLeft:SetWidth(412)

  p.waypointRows={}
  p.waypointRows[1]=self:Toggle(wayLeft,"목적지 안내 강화","enabled",waypointDB,function() NT.Waypoints:Refresh() end,-8)
  p.waypointRows[2]=self:Toggle(wayLeft,"목적지 이름 표시","showName",waypointDB,function() NT.Waypoints:Refresh() end,-48)
  p.waypointRows[3]=self:Toggle(wayLeft,"금빛 기둥 표시","glow",waypointDB,function() NT.Waypoints:Refresh() end,-88)
  p.waypointRows[4]=self:Toggle(wayLeft,"안내가 흐려져도 강조 표시 유지","alwaysShow",waypointDB,function() NT.Waypoints:Refresh() end,-128)
  p.waypointScale=self:SliderRow(wayLeft,"목적지 표시 크기",-170,65,150,5,function()
    return math.floor((tonumber(waypointDB().scale) or 1)*100+.5)
  end,function(v)
    local db=waypointDB()
    db.scale=math.max(.65,math.min(1.50,(tonumber(v) or 100)/100))
    NT.Waypoints:Refresh()
  end,function(v) return math.floor((tonumber(v) or 100)+.5).."%" end)

  local wayHelpText=NT.FOREVER
    and "NaowhForever 웨이포인트 핀과 겹칠 수 있어요 (Naowh가 있으면 처음엔 꺼짐). 전투 중 처음 켜면 전투 종료 후 표시됩니다."
    or "WilduTools의 같은 기능과는 한쪽만 켜세요. 전투 중 처음 켜면 전투 종료 후 표시됩니다."
  local wayHelp=self:Font(wayLeft,8,wayHelpText,C.muted)
  wayHelp:SetPoint("BOTTOMLEFT",18,14); wayHelp:SetPoint("RIGHT",-10,0); wayHelp:SetJustifyH("LEFT")

  local wayPreview=CreateFrame("Frame",nil,waypoint.body,"BackdropTemplate")
  wayPreview:SetPoint("TOPRIGHT",-16,-12); wayPreview:SetSize(274,258)
  self:Backdrop(wayPreview,C.sidebar,C.border)
  wayPreview:SetBackdropColor(.025,.045,.065,.96)
  wayPreview.title=self:Font(wayPreview,8,"시뮬레이션 미리보기",C.muted); wayPreview.title:SetPoint("TOPLEFT",12,-10)
  local previewNote=self:Font(wayPreview,7,"SuperTrackedFrame 실제 구성 기준",C.muted); previewNote:SetPoint("TOPRIGHT",-12,-11)

  -- Preview the same ingredients used by Waypoints.lua rather than a decorative
  -- fake landscape.  This keeps icon / label / legacy glow placement honest.
  local previewSpec=(NT.Waypoints and NT.Waypoints.GetVisualSpec and NT.Waypoints:GetVisualSpec()) or {}
  local previewScale=.60
  wayPreview.marker=CreateFrame("Frame",nil,wayPreview)
  wayPreview.marker:SetSize(1,1)
  wayPreview.marker:SetPoint("BOTTOM",0,82)

  wayPreview.icon=wayPreview.marker:CreateTexture(nil,"OVERLAY")
  local atlasOK=false
  if wayPreview.icon.SetAtlas then atlasOK=pcall(wayPreview.icon.SetAtlas,wayPreview.icon,previewSpec.pinAtlas or "Waypoint-MapPin-Tracked",true) end
  if not atlasOK then wayPreview.icon:SetTexture("Interface\\MINIMAP\\TRACKING\\None") end
  wayPreview.icon:SetPoint("CENTER")

  wayPreview.beam=wayPreview.marker:CreateTexture(nil,"ARTWORK")
  local glowAtlasOK=false
  if wayPreview.beam.SetAtlas and previewSpec.glowAtlas then
    glowAtlasOK=pcall(wayPreview.beam.SetAtlas,wayPreview.beam,previewSpec.glowAtlas)
  end
  if glowAtlasOK then
    wayPreview.beam:SetRotation(math.pi/2)
    wayPreview.beamUsesAtlas=true
  else
    wayPreview.beam:SetTexture(previewSpec.fallbackTexture or "Interface\\AddOns\\NiniTools\\Media\\waypoint_beam.tga")
    wayPreview.beam:SetBlendMode("ADD")
    wayPreview.beamUsesAtlas=false
  end

  wayPreview.name=self:Font(wayPreview,10,"울둠의 관문",{1,.82,0})
  wayPreview.distance=self:Font(wayPreview,9,"425 m",C.text)
  wayPreview.hold=self:Font(wayPreview,7,"강조 유지",C.accent)
  wayPreview.hold:SetPoint("BOTTOMRIGHT",-14,16)
  wayPreview.disabled=self:Font(wayPreview,10,"목적지 안내 OFF",C.muted)
  wayPreview.disabled:SetPoint("CENTER",0,-6)

  function wayPreview:Refresh()
    local db=waypointDB()
    local enabled=db.enabled~=false
    local scale=math.max(.65,math.min(1.50,tonumber(db.scale) or 1))
    local s=previewScale*scale
    local iconSize=(tonumber(previewSpec.targetIconSize) or 35)*1.2*s
    self.icon:SetSize(iconSize,iconSize)
    self.beam:ClearAllPoints()
    if self.beamUsesAtlas then
      self.beam:SetPoint("TOP",self.icon,"TOP",0,(tonumber(previewSpec.glowOffsetY) or 82)*s)
      self.beam:SetSize((tonumber(previewSpec.glowWidth) or 300)*s,(tonumber(previewSpec.glowHeight) or 32)*s)
      self.beam:SetRotation(math.pi/2)
    else
      self.beam:SetPoint("BOTTOM",self.icon,"TOP",0,(tonumber(previewSpec.fallbackOffsetY) or -6)*s)
      self.beam:SetSize((tonumber(previewSpec.fallbackWidth) or 64)*s,(tonumber(previewSpec.fallbackHeight) or 190)*s)
      self.beam:SetRotation(0)
    end
    self.name:ClearAllPoints()
    self.name:SetPoint("TOP",self.icon,"BOTTOM",0,(tonumber(previewSpec.labelOffsetY) or -22)*s)
    self.distance:ClearAllPoints()
    self.distance:SetPoint("TOP",self.name,"BOTTOM",0,-2)
    self.name:SetShown(enabled and db.showName~=false)
    self.beam:SetShown(enabled and db.glow~=false)
    self.hold:SetShown(enabled and db.alwaysShow==true)
    self.icon:SetShown(enabled)
    self.distance:SetShown(enabled)
    self.disabled:SetShown(not enabled)
    self:SetAlpha(enabled and 1 or .55)
  end
  p.waypointPreview=wayPreview

  -- 2.8.2: 포에버 전투 시간 (본섭은 차단 모듈의 「전투 시간 / 주변 적 숫자」를 씀)
  local CTM=NT.CombatTimer
  local ctimer=self:AccordionSection(p,"ctimer","전투 시간","전투를 시작하면 화면에 경과 시간 표시 · 끝나면 2.5초 유지",136,false)
  ctimer.forceHidden=not CTM
  if CTM then
    p.ctimerRow=self:Toggle(ctimer.body,"전투 시간 표시","enabled",function() return CTM:GetDB() end,function(v) CTM:SetEnabled(v) end,-12)
    p.ctimerSize=self:AdjustRow(ctimer.body,"글자 크기",-50,function() return CTM:GetSize().." px" end,function(dir) CTM:AdjustSize(dir); UI:RefreshVisiblePage() end)
    p.ctimerMove=self:Button(ctimer.body,"위치 이동",94,26,function() CTM:SetUnlocked(not CTM:IsUnlocked()); UI:RefreshVisiblePage() end)
    p.ctimerMove:SetPoint("BOTTOMLEFT",18,12)
    p.ctimerReset=self:Button(ctimer.body,"초기화",78,26,function() CTM:ResetPosition() end)
    p.ctimerReset:SetPoint("LEFT",p.ctimerMove,"RIGHT",8,0)
    p.ctimerTest=self:Button(ctimer.body,"테스트",78,26,function() CTM:Test() end)
    p.ctimerTest:SetPoint("LEFT",p.ctimerReset,"RIGHT",8,0)
  end

  -- 2.8.3: 포에버 파티 입장 인사 (본섭은 차단 → 쐐기 자동화의 같은 기능)
  local PGM=NT.PartyGreeting
  local greet=self:AccordionSection(p,"greet","파티 입장 인사","남의 파티에 들어가면 1초 뒤 파티 채팅에 「안녕하세요.」 · 내가 만든 파티 · 공격대는 제외",90,false)
  greet.forceHidden=not PGM
  if PGM then
    p.greetRow=self:Toggle(greet.body,"파티 입장 인사 · 안녕하세요.","enabled",function() return PGM:GetDB() end,function(v) PGM:SetEnabled(v); UI:RefreshVisiblePage() end,-12)
    local greetNote=self:Font(greet.body,8,"내가 초대해서 만든 파티(내가 파티장)는 인사 안 함 · 던전 찾기 그룹은 인사 · /reload · 지역 이동으로는 다시 안 함",C.muted)
    greetNote:SetPoint("BOTTOMLEFT",18,12); greetNote:SetPoint("RIGHT",-18,0); greetNote:SetJustifyH("LEFT")
  end

  -- 2.8.4: 포에버 주시 · 차단 매크로 자동 생성 (본섭은 차단 모듈이 관리)
  local FMM=NT.ForeverMacros
  local fmac=self:AccordionSection(p,"fmacro","주시 · 차단 매크로","NiniKickFocus(주시 + 징표) · NiniKickAuto(주시 차단 → 없으면 가까운 적) 캐릭터 전용 자동 생성",136,false)
  fmac.forceHidden=not FMM
  if FMM then
    p.fmacRow=self:Toggle(fmac.body,"매크로 자동 생성 · 갱신","enabled",function() return FMM:GetDB() end,function(v) FMM:SetEnabled(v); UI:RefreshVisiblePage() end,-12)
    -- 2.15.0: −/+ 대신 징표 8개를 나열 (본섭 「담당 징표」 와 같은 줄)
    local fmItems={}
    for i=1,8 do fmItems[i]={text="",value=i,width=36,marker=i,tooltip=(FMM.MARKER_NAMES and FMM.MARKER_NAMES[i]) or tostring(i)} end
    p.fmacMarker=self:ChoiceRow(fmac.body,"주시 징표",-50,fmItems,
      function(v) return FMM:GetDB().marker==v end,
      function(v) FMM:SetMarker(v) end)
    p.fmacMake=self:Button(fmac.body,"지금 만들기 / 갱신",150,26,function() FMM:Ensure(false,true); UI:RefreshVisiblePage() end)
    p.fmacMake:SetPoint("BOTTOMLEFT",18,12)
    p.fmacStatus=self:Font(fmac.body,8,"",C.muted)
    p.fmacStatus:SetPoint("LEFT",p.fmacMake,"RIGHT",12,0); p.fmacStatus:SetPoint("RIGHT",-22,0); p.fmacStatus:SetJustifyH("LEFT")
  end

  -- 2.11.0: 본섭 속임수 거래(도적 · NiniTricks) / 눈속임(사냥꾼 · NiniMisdirect) 매크로 · 마우스오버 → 탱커 → 대상
  local TMM=NT.TricksMacro
  local tricks=self:AccordionSection(p,"tricks","속임수 거래 · 눈속임 매크로","도적 NiniTricks · 사냥꾼 NiniMisdirect · 마우스오버(아군) → 탱커 → 대상 · 레이드는 내 파티 → 같은 편 파티 탱커",236,false)
  tricks.forceHidden=not (TMM and TMM.ClassDef())
  if TMM then
    p.tricksRow=self:Toggle(tricks.body,"매크로 자동 생성 · 탱커 바뀌면 갱신","enabled",function() return TMM:GetDB() end,function(v) TMM:SetEnabled(v); UI:RefreshVisiblePage() end,-12)
    p.tricksMouse=self:Toggle(tricks.body,"마우스오버한 아군에게 먼저","mouseover",function() return TMM:GetDB() end,function(v) TMM:SetMouseover(v); UI:RefreshVisiblePage() end,-50)
    p.tricksAnnounce=self:Toggle(tricks.body,"대상이 바뀌면 채팅창에 알려 줌","announce",function() return TMM:GetDB() end,function(v) TMM:SetAnnounce(v); UI:RefreshVisiblePage() end,-88)
    p.tricksSplit=self:AdjustRow(tricks.body,"공대 나누기 (내 파티에 탱커 없을 때)",-126,function()
      return TMM.SPLIT_TEXT[TMM:GetDB().split] or "12 · 34"
    end,function() TMM:CycleSplit(); UI:RefreshVisiblePage() end)
    p.tricksMake=self:Button(tricks.body,"지금 갱신",100,26,function() TMM:Update(false,true); UI:RefreshVisiblePage() end)
    p.tricksMake:SetPoint("BOTTOMLEFT",18,12)
    p.tricksPick=self:Button(tricks.body,"단축바에 놓기",116,26,function() TMM:PickUp(); UI:RefreshVisiblePage() end)
    p.tricksPick:SetPoint("LEFT",p.tricksMake,"RIGHT",8,0)
    p.tricksStatus=self:Font(tricks.body,8,"",C.muted)
    p.tricksStatus:SetPoint("LEFT",p.tricksPick,"RIGHT",12,0); p.tricksStatus:SetPoint("RIGHT",-22,0); p.tricksStatus:SetJustifyH("LEFT")
  end

  -- 2.10.0: 포에버 파티 찾기 「귓」 버튼 (누를 때만 보냄)
  local LWM=NT.LFGWhisper
  local lfgw=self:AccordionSection(p,"lfgw","파티 찾기 귓","파티 찾기 창에서 파티를 고르고 「귓」 을 누르면 파티장에게 한글 귓속말",178,false)
  lfgw.forceHidden=not LWM
  if LWM then
    p.lfgwRow=self:Toggle(lfgw.body,"파티 찾기 창에 「귓」 버튼","enabled",function() return LWM:GetDB() end,function(v) LWM:SetEnabled(v); UI:RefreshVisiblePage() end,-8)
    local lbl=self:Font(lfgw.body,9,"보낼 문구 (Enter 로 저장)",C.muted); lbl:SetPoint("TOPLEFT",18,-52)
    local bg=CreateFrame("Frame",nil,lfgw.body,"BackdropTemplate")
    bg:SetPoint("TOPLEFT",18,-68); bg:SetPoint("RIGHT",-110,0); bg:SetHeight(26)
    self:Backdrop(bg,C.panel2,C.border)
    local box=CreateFrame("EditBox",nil,bg)
    box:SetPoint("TOPLEFT",6,-2); box:SetPoint("BOTTOMRIGHT",-6,2)
    box:SetAutoFocus(false); box:SetFontObject(ChatFontNormal); box:SetMaxLetters(120)
    local function save() LWM:SetText(box:GetText()); box:SetText(LWM:GetDB().text); box:ClearFocus(); UI:RefreshVisiblePage() end
    box:SetScript("OnEnterPressed",save)
    box:SetScript("OnEscapePressed",function() box:SetText(LWM:GetDB().text); box:ClearFocus() end)
    p.lfgwBox=box
    p.lfgwDefault=self:Button(lfgw.body,"기본 문구",84,26,function() LWM:SetText(LWM.DEFAULT_TEXT); box:SetText(LWM:GetDB().text); UI:RefreshVisiblePage() end)
    p.lfgwDefault:SetPoint("LEFT",bg,"RIGHT",8,0)
    p.lfgwPreview=self:Font(lfgw.body,9,"",C.text)
    p.lfgwPreview:SetPoint("TOPLEFT",18,-104); p.lfgwPreview:SetPoint("RIGHT",-18,0); p.lfgwPreview:SetJustifyH("LEFT")
    local lfgwNote=self:Font(lfgw.body,8,"{레벨} {직업} {역할} {던전} 을 채워 넣음 · 누를 때만 보냄 · 같은 파티장에게 20초 안에 다시 안 보냄",C.muted)
    lfgwNote:SetPoint("BOTTOMLEFT",18,12); lfgwNote:SetPoint("RIGHT",-18,0); lfgwNote:SetJustifyH("LEFT")
  end

  -- 2.15.0: 포에버 퀘스트 아이템 안내 (KeepOrToss 표 · 가방 칸 표시 · 툴팁)
  local QIM=NT.QuestItems
  local qitems=self:AccordionSection(p,"qitems","퀘스트 아이템","가방의 퀘스트 아이템이 아직 필요한지 · 버려도 되는지 표시",204,false)
  qitems.forceHidden=not QIM
  if QIM then
    local function qdb() return QIM:GetDB() end
    p.qiRow=self:Toggle(qitems.body,"퀘스트 아이템 안내 켜기","enabled",qdb,function(v) QIM:Set("enabled",v); UI:RefreshVisiblePage() end,-8)
    p.qiTipRow=self:Toggle(qitems.body,"아이템 툴팁에 퀘스트 · 판정 보이기","tooltip",qdb,function(v) QIM:Set("tooltip",v); UI:RefreshVisiblePage() end,-46)
    p.qiBadgeRow=self:Toggle(qitems.body,"가방 칸 왼쪽 위에 글자 표시","badges",qdb,function(v) QIM:Set("badges",v); UI:RefreshVisiblePage() end,-84)
    p.qiLegend=self:Font(qitems.body,9,"|cff5ae673X|r 팔거나 버려도 됨   |cffffd633!|r 퀘스트 시작   |cff4fc7ffQ|r 진행 중   |cffffb84d?|r 아직 안 받음   |cff80d9ccR|r 반복",C.text)
    p.qiLegend:SetPoint("TOPLEFT",18,-128); p.qiLegend:SetPoint("RIGHT",-18,0); p.qiLegend:SetJustifyH("LEFT")
    p.qiCount=self:Font(qitems.body,9,"",C.muted)
    p.qiCount:SetPoint("TOPLEFT",18,-150); p.qiCount:SetPoint("RIGHT",-18,0); p.qiCount:SetJustifyH("LEFT")
    local qiNote=self:Font(qitems.body,8,"표시만 함 · 팔기 · 버리기는 직접 · 표 출처: KeepOrToss (QuestieDB Forever, GPL-3.0)",C.muted)
    qiNote:SetPoint("BOTTOMLEFT",18,12); qiNote:SetPoint("RIGHT",-18,0); qiNote:SetJustifyH("LEFT")
  end

  -- 2.8.12: 포에버 던전 기록 (판마다 시간 · 골드 · XP · 보스 스플릿)
  local DRM=NT.DungeonRun
  local drun=self:AccordionSection(p,"drun","던전 기록","던전 대시보드 · 미니/상세 · 최근 기록 · 보스 진행",337,false)
  drun.forceHidden=not DRM
  if DRM then
    p.drunRow=self:Toggle(drun.body,"던전 기록 켜기","enabled",function() return DRM:GetDB() end,function(v) DRM:SetEnabled(v); UI:RefreshVisiblePage() end,-8)
    p.drunPanelRow=self:Toggle(drun.body,"던전 안에서 화면 패널 보이기","panel",function() return DRM:GetDB() end,function(v) DRM:SetPanel(v); UI:RefreshVisiblePage() end,-46)
    -- 2.15.0: 버튼 8개 한 줄 (사용자 「한줄로」 · 「가로 간격 줄여서 창에 다 들어오게」)
    --         이름은 그대로 · 버튼 안 여백 24 → 14 (모자라면 8) · 사이 간격 4 · 그래도 안 들어가면 그때만 다음 줄
    --         칸 높이는 최근 기록 글 길이에 맞춤 (배경 안에 글)
    p.drunNew=self:Button(drun.body,"새 판 시작",60,26,function() DRM:NewRun(); UI:RefreshVisiblePage() end)
    p.drunMove=self:Button(drun.body,"패널 위치 이동",60,26,function() DRM:SetUnlocked(not DRM:IsUnlocked()); UI:RefreshVisiblePage() end)
    p.drunReset=self:Button(drun.body,"위치 초기화",60,26,function() DRM:ResetPosition() end)
    local armed=false
    p.drunClear=self:Button(drun.body,"기록 지우기",60,26,function()
      -- 문구가 바뀌면 버튼 폭도 바로 다시 계산 (간격을 좁혀서 옆 버튼과 겹칠 수 있음)
      if not armed then
        armed=true; p.drunClear.label:SetText("한 번 더 누르기"); p.drunLayoutSoon()
        C_Timer.After(3,function() armed=false; if p.drunClear.label then p.drunClear.label:SetText("기록 지우기"); p.drunLayoutSoon() end end)
        return
      end
      armed=false; p.drunClear.label:SetText("기록 지우기"); p.drunLayoutSoon()
      DRM:ClearHistory(); UI:RefreshVisiblePage()
    end)
    -- 2.13.0: 대시보드 미니·상세 전환 / 최근 판 / 크기 / 배경 투명도
    p.drunView=self:Button(drun.body,"미니 보기",60,26,function()
      local d=DRM:GetDB(); DRM:SetMode(d.mode=="mini" and "full" or "mini"); UI:RefreshVisiblePage()
    end)
    p.drunHistory=self:Button(drun.body,"최근 기록",60,26,function() DRM:ToggleHistory() end)
    p.drunScale=self:Button(drun.body,"크기 변경",52,26,function() DRM:CycleScale(); UI:RefreshVisiblePage() end)
    p.drunOpacity=self:Button(drun.body,"투명도 변경",60,26,function() DRM:CycleOpacity(); UI:RefreshVisiblePage() end)
    p.drunButtons={p.drunNew,p.drunMove,p.drunReset,p.drunClear,p.drunView,p.drunHistory,p.drunScale,p.drunOpacity}
    p.drunInfo=self:Font(drun.body,9,"",C.muted)
    p.drunText=self:Font(drun.body,9,"",C.text)
    p.drunText:SetJustifyH("LEFT"); p.drunText:SetJustifyV("TOP")
    if p.drunText.SetSpacing then p.drunText:SetSpacing(3) end
    p.drunLayout=function()
      local avail=(drun.body:GetWidth() or 0)-36
      if avail<200 then avail=700 end
      local function tw(btn) return (btn.label and btn.label:GetStringWidth()) or 60 end
      local pad,gap=14,4
      local total=0
      for i,btn in ipairs(p.drunButtons) do total=total+tw(btn)+pad+(i>1 and gap or 0) end
      if total>avail then pad,gap=8,3 end
      local x,extra=0,0
      for _,btn in ipairs(p.drunButtons) do
        local w=math.max(48,tw(btn)+pad); btn:SetWidth(w)
        if x>0 and x+w>avail then x=0; extra=extra+31 end
        btn:ClearAllPoints(); btn:SetPoint("TOPLEFT",18+x,-88-extra)
        x=x+w+gap
      end
      p.drunInfo:ClearAllPoints(); p.drunInfo:SetPoint("TOPLEFT",18,-124-extra)
      p.drunText:ClearAllPoints(); p.drunText:SetPoint("TOPLEFT",18,-146-extra); p.drunText:SetPoint("RIGHT",-18,0)
      drun:SetBodyHeight(146+extra+(p.drunText:GetStringHeight() or 0)+18)
    end
    -- 줄바꿈 폭은 화면에 그려진 뒤에야 정해지므로 한 프레임 뒤에 한 번 더 잼
    p.drunLayoutSoon=function()
      p.drunLayout()
      if C_Timer and C_Timer.After then C_Timer.After(0,function() p.drunLayout() end) end
    end
    p.drunLayout()
    drun.body:HookScript("OnSizeChanged",function() p.drunLayout() end)
    drun.body:HookScript("OnShow",function() p.drunLayoutSoon() end)
  end

  -- 3) Chat bubbles -------------------------------------------------------------------
  local bubble=self:AccordionSection(p,"bubble","채팅 말풍선","머리 위 채팅 말풍선 글자 크기를 8~20px 사이에서 조절",100,false)
  p.bubbleSlider=self:SliderRow(bubble.body,"말풍선 글자 크기",-16,8,20,1,function()
    local m=NT:GetMediaStatus()
    return math.floor((tonumber(m.bubbleSize) or 10)+.5)
  end,function(v)
    local size=math.floor((tonumber(v) or 10)+.5)
    if type(_G.NiniMedia_SetBubbleFontSize)=="function" then _G.NiniMedia_SetBubbleFontSize(size) end
  end,function(v) return math.floor((tonumber(v) or 10)+.5).." px" end)
  local bubbleNote=self:Font(bubble.body,8,"필드 · 쐐기 · 레이드 존 진입 시 저장된 크기를 다시 적용합니다.",C.muted)
  bubbleNote:SetPoint("BOTTOMLEFT",18,18); bubbleNote:SetPoint("RIGHT",-18,0)

  -- 4) Dungeon search -----------------------------------------------------------------
  local finder=self:AccordionSection(p,"finder","던전 검색","참가 신청 창 아래에 한글 던전 선택 패널 표시",106,false)
  p.finderRow=self:Toggle(finder.body,"한글 던전 검색 패널","dungeonSearchEnabled",mainDB,function()
    if NT.DungeonSearch then NT.DungeonSearch:Initialize(); NT.DungeonSearch:Refresh() end
  end,-12)
  p.finderReset=self:Button(finder.body,"검색 패널 위치 초기화",176,26,function()
    local db=NT:GetDB(); db.dungeonSearchPosition=nil
    if NT.DungeonSearch and NT.DungeonSearch.Place then NT.DungeonSearch:Place() end
    UI:RefreshVisiblePage()
  end)
  p.finderReset:SetPoint("BOTTOMLEFT",18,16)
  local finderNote=self:Font(finder.body,8,"기본 검색 필터는 유지하고, 던전 선택만 빠르게 바꿉니다.",C.muted)
  finderNote:SetPoint("LEFT",p.finderReset,"RIGHT",14,0); finderNote:SetPoint("RIGHT",-20,0); finderNote:SetJustifyH("LEFT")
  finder.forceHidden=NT.FOREVER     -- 2.8.0: 던전 검색 패널은 본섭 파티 찾기용

  -- 5) Minimap button -----------------------------------------------------------------
  local mini=self:AccordionSection(p,"minimap","미니맵 버튼","NiniTools 바로가기 버튼 표시 여부와 현재 상태",90,false)
  local miniProxy=setmetatable({}, {
    __index=function(_,key) if key=="visible" then return not NT:GetDB().minimapHide end end,
    __newindex=function(_,key,value) if key=="visible" then NT:SetMinimapVisible(value and true or false) end end,
  })
  p.miniRow=self:Toggle(mini.body,"NiniTools 미니맵 버튼","visible",function() return miniProxy end,function() UI:RefreshVisiblePage() end,-12)
  local miniNote=self:Font(mini.body,8,"왼쪽 클릭: NiniTools 열기 · 오른쪽 클릭: 화면 & 편의 바로 열기",C.muted)
  miniNote:SetPoint("BOTTOMLEFT",18,16); miniNote:SetPoint("RIGHT",-18,0)

  -- 6) NiniTools window ---------------------------------------------------------------
  local window=self:AccordionSection(p,"window","NiniTools 창 설정","설정창 배율 · 창 크기는 960×670 고정",136,false)
  local scale=CreateFrame("Slider",nil,window.body,"OptionsSliderTemplate")
  scale:SetPoint("TOPLEFT",18,-54); scale:SetWidth(330); scale:SetMinMaxValues(65,150); scale:SetValueStep(5)
  if scale.SetObeyStepOnDrag then scale:SetObeyStepOnDrag(true) end
  if scale.Low then scale.Low:SetText("65%") end; if scale.High then scale.High:SetText("150%") end; if scale.Text then scale.Text:SetText("") end
  p.windowScaleSlider=scale
  p.scaleValue=self:Font(window.body,11,"100%",C.accent); p.scaleValue:SetPoint("LEFT",scale,"RIGHT",24,0)
  local scaleLabel=self:Font(window.body,10,"창 배율",C.text); scaleLabel:SetPoint("BOTTOMLEFT",scale,"TOPLEFT",0,8)
  scale:SetScript("OnMouseDown",function(s) s.adjusting=true end)
  scale:SetScript("OnValueChanged",function(s,value)
    local chosen=math.floor((tonumber(value) or 100)/5+.5)*.05
    if s.adjusting or (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then
      s.adjusting=true; s.pendingScale=chosen
      p.scaleValue:SetText(math.floor(chosen*100+.5).."% · 놓으면 적용")
    else
      UI:ApplyWindowScale(chosen)
    end
  end)
  local function commitScale(s)
    s.adjusting=false
    if s.pendingScale then local value=s.pendingScale; s.pendingScale=nil; UI:ApplyWindowScale(value) end
  end
  scale:SetScript("OnMouseUp",commitScale); scale:SetScript("OnHide",commitScale)
  scale:SetScript("OnUpdate",function(s) if s.adjusting and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then commitScale(s) end end)
  p.windowReset=self:Button(window.body,"배율 100%로",120,26,function()
    scale:SetValue(100); UI:ApplyWindowScale(1); UI:RefreshVisiblePage()
  end)
  p.windowReset:SetPoint("BOTTOMLEFT",18,14)
  p.windowSize=self:Font(window.body,9,"",C.muted); p.windowSize:SetPoint("LEFT",p.windowReset,"RIGHT",16,0)

  -- 2.8.12: 칸이 많아 길던 페이지를 세부 탭으로 나눔 (칸이 없는 탭은 숨김)
  self:AccordionGroups(p,{
    {"screen","화면 표시"},{"combat","전투·던전"},{"party","파티·매크로"},{"nini","NiniTools 창"},
  },"QOL",{
    graphics="screen",waypoint="screen",bubble="screen",qitems="screen",
    ctimer="combat",drun="combat",
    greet="party",lfgw="party",fmacro="party",tricks="party",finder="party",
    minimap="nini",window="nini",
  })

  p.Refresh=function(self)
    local wdb=waypointDB()
    for _,row in ipairs(self.waypointRows) do if row and row.Refresh then row:Refresh() end end
    if self.waypointScale then self.waypointScale:Refresh() end
    local wayEnabled=wdb.enabled~=false
    for i=2,#self.waypointRows do setControlEnabled(self.waypointRows[i],wayEnabled) end
    setControlEnabled(self.waypointScale,wayEnabled)
    if self.waypointPreview then self.waypointPreview:Refresh() end

    if self.bubbleSlider then self.bubbleSlider:Refresh() end
    if CTM and self.ctimerRow then
      self.ctimerRow:Refresh(); self.ctimerSize:Refresh()
      if self.ctimerMove.label then self.ctimerMove.label:SetText(CTM:IsUnlocked() and "위치 고정" or "위치 이동") end
      ctimer:SetEnabledState(CTM:IsEnabled())
      ctimer:SetState((CTM:IsEnabled() and "ON" or "OFF").." · "..CTM:GetSize().."px",CTM:IsEnabled() and "accent" or "warn")
    end
    if FMM and self.fmacRow then
      self.fmacRow:Refresh(); self.fmacMarker:Refresh()
      self.fmacStatus:SetText(FMM:Status())
      local on=FMM:GetDB().enabled~=false
      fmac:SetEnabledState(on)
      fmac:SetState(on and (FMM.MARKER_NAMES[FMM:GetDB().marker] or "ON") or "OFF",on and "accent" or "warn")
    end
    if TMM and self.tricksRow then
      self.tricksRow:Refresh(); self.tricksMouse:Refresh(); self.tricksAnnounce:Refresh(); self.tricksSplit:Refresh()
      self.tricksStatus:SetText(TMM:Status())
      local on=TMM:GetDB().enabled~=false
      setControlEnabled(self.tricksMouse,on); setControlEnabled(self.tricksAnnounce,on); setControlEnabled(self.tricksSplit,on)
      tricks:SetEnabledState(on)
      local st=TMM.state
      if on and st.userEdited then tricks:SetState("자동 갱신 멈춤 · 지금 갱신으로 교체","warn")
      else tricks:SetState(on and (st.label or "ON") or "OFF",on and "accent" or "warn") end
    end
    if DRM and self.drunRow then
      self.drunRow:Refresh(); self.drunPanelRow:Refresh()
      local ddb=DRM:GetDB()
      local on=ddb.enabled~=false
      drun:SetEnabledState(on)
      if self.drunMove.label then self.drunMove.label:SetText(DRM:IsUnlocked() and "패널 위치 고정" or "패널 위치 이동") end
      if self.drunView and self.drunView.label then self.drunView.label:SetText(ddb.mode == "mini" and "상세 보기" or "미니 보기") end
      if self.drunInfo then self.drunInfo:SetText(string.format("크기 %d%% · 불투명도 %d%%", math.floor((ddb.scale or 1)*100+.5), math.floor((ddb.opacity or .95)*100+.5))) end
      local lines={}
      local cur=DRM:Current()
      if cur then
        lines[#lines+1]=UI:ColorText((cur.left and "잠시 나감 · " or "지금 · ")..DRM:Line(cur),C.accent)
        if #(cur.bosses or {})>0 then lines[#lines+1]="   "..DRM:Splits(cur) end
      end
      for i=#ddb.runs,math.max(1,#ddb.runs-5),-1 do
        local run=ddb.runs[i]
        lines[#lines+1]=DRM:Line(run)
        if #(run.bosses or {})>0 then lines[#lines+1]=UI:ColorText("   "..DRM:Splits(run),C.muted) end
      end
      if #lines==0 then lines[1]=UI:ColorText("아직 기록이 없어요. 파티 던전에 들어가면 자동으로 시작합니다.",C.muted) end
      self.drunText:SetText(table.concat(lines,"\n"))
      if self.drunLayoutSoon then self.drunLayoutSoon() end
      drun:SetState(cur and (cur.left and "잠시 나감" or "기록 중") or (#ddb.runs.."판"),cur and "good" or "accent")
    end
    if QIM and self.qiRow then
      self.qiRow:Refresh(); self.qiTipRow:Refresh(); self.qiBadgeRow:Refresh()
      local on=QIM:IsEnabled()
      qitems:SetEnabledState(on)
      local ok,n=pcall(QIM.CountBags)
      if ok and n then
        self.qiCount:SetText(string.format("지금 가방: 버려도 되는 퀘템 %d개 · 아직 필요한 퀘템 %d개",n.toss,n.keep))
        qitems:SetState(on and (n.toss>0 and ("X "..n.toss) or "ON") or "OFF",on and "accent" or "warn")
      else
        self.qiCount:SetText("")
        qitems:SetState(on and "ON" or "OFF",on and "accent" or "warn")
      end
    end
    if LWM and self.lfgwRow then
      self.lfgwRow:Refresh()
      lfgw:SetEnabledState(LWM:IsEnabled())
      lfgw:SetState(LWM:IsEnabled() and "ON" or "OFF",LWM:IsEnabled() and "accent" or "warn")
      if self.lfgwBox and not self.lfgwBox:HasFocus() then self.lfgwBox:SetText(LWM:GetDB().text) end
      self.lfgwPreview:SetText("미리 보기: "..LWM:Fill(LWM:GetDB().text,nil))
    end
    if PGM and self.greetRow then
      self.greetRow:Refresh()
      greet:SetEnabledState(PGM:IsEnabled())
      greet:SetState(PGM:IsEnabled() and "ON" or "OFF",PGM:IsEnabled() and "accent" or "warn")
    end
    if self.finderRow then self.finderRow:Refresh() end
    if self.miniRow then self.miniRow:Refresh() end

    local summary=(_G.NiniKick and _G.NiniKick.GetOptimizationSummary and _G.NiniKick.GetOptimizationSummary()) or "최적화 상태 준비 중"
    self.optimizeStatus:SetText(summary)
    graphics:SetState("프리셋 · 백업","accent")

    local parts={}
    if wdb.showName~=false then parts[#parts+1]="이름" end
    if wdb.glow~=false then parts[#parts+1]="기둥" end
    parts[#parts+1]=math.floor((tonumber(wdb.scale) or 1)*100+.5).."%"
    waypoint:SetEnabledState(wayEnabled)
    waypoint:SetState(table.concat(parts," · "),wayEnabled and "accent" or "warn")

    local m=NT:GetMediaStatus()
    local bubbleSize=math.floor((tonumber(m.bubbleSize) or 10)+.5)
    bubble:SetState(bubbleSize.." px","accent")

    local finderOn=NT:GetDB().dungeonSearchEnabled~=false
    finder:SetEnabledState(finderOn)
    finder:SetState(NT:GetDB().dungeonSearchPosition and "사용자 위치" or "기본 위치",finderOn and "good" or "warn")

    local miniOn=not NT:GetDB().minimapHide
    mini:SetEnabledState(miniOn)
    mini:SetState(miniOn and "표시 중" or "숨김","accent")

    local db=NT:GetDB()
    local requested=math.floor((tonumber(db.windowScale) or 1)*100+.5)
    if self.windowScaleSlider and not self.windowScaleSlider.adjusting then
      local current=math.floor((self.windowScaleSlider:GetValue() or 0)+.5)
      if current~=requested then self.windowScaleSlider:SetValue(requested) end
    end
    if self.scaleValue and not self.windowScaleSlider.adjusting then self.scaleValue:SetText(requested.."%") end
    if self.windowSize then self.windowSize:SetText("창 크기는 960×670 고정 · 크게 보려면 배율을 올리세요") end
    window:SetState(string.format("%d%%",requested),"accent")

    self:LayoutAccordions()
  end
end

function UI:BuildTools()
  local p=self:NewPage("TOOLS")
  p.contentHeight=510

  -- 2.8.9: 칸 여백 줄이기 — 왼쪽(버전 · 현재 환경) / 오른쪽(유지관리 · 글꼴) 2단 + 아래 기록 한 칸.
  -- 기본 창 크기에서 스크롤 없이 다 보이게 (예전에는 칸마다 전체 폭 + 높이가 넉넉해서 내려야 했음).
  local LEFT_W=228
  local function leftCol(sec,y) sec:ClearAllPoints(); sec:SetPoint("TOPLEFT",16,y); sec:SetWidth(LEFT_W) end
  local function rightCol(sec,y) sec:ClearAllPoints(); sec:SetPoint("TOPLEFT",16+LEFT_W+8,y); sec:SetPoint("TOPRIGHT",-16,y) end

  local versions=self:Section(p,"버전","현재 NiniTools 버전",-8,82); leftCol(versions,-8)
  p.versionText=self:Font(versions,12,"",C.text); p.versionText:SetPoint("TOPLEFT",14,-58); p.versionText:SetPoint("RIGHT",-14,0); p.versionText:SetJustifyH("LEFT")

  local addons=self:Section(p,"현재 환경","주요 연동 애드온 로드 상태",-98,172); leftCol(addons,-98)
  p.addonText=self:Font(addons,10,"",C.text); p.addonText:SetPoint("TOPLEFT",14,-58); p.addonText:SetPoint("RIGHT",-14,0); p.addonText:SetJustifyH("LEFT")

  local actions=self:Section(p,"유지관리","자주 쓰는 공통 작업 · 명령어를 외우지 않아도 됩니다",-8,NT.FOREVER and 104 or 146); rightCol(actions,-8)
  local b1=self:Button(actions,"UI 다시 불러오기",130,32,function() ReloadUI() end); b1:SetPoint("TOPLEFT",14,-58)
  local back=self:Button(actions,"메인 설정으로",130,32,function() UI:ShowPage(NT:GetDB().lastPage or "HOME") end); back:SetPoint("LEFT",b1,"RIGHT",10,0)
  local exb=self:Button(actions,"EXBoss 프로필",130,32,function() if NT.ExbossS2 then NT.ExbossS2:OpenDialog() end end); exb:SetPoint("LEFT",back,"RIGHT",10,0)
  local nui=self:Button(actions,"/nui install",130,32,function() if NT.NaowhUILink then NT.NaowhUILink:OpenInstaller() end end); nui:SetPoint("LEFT",exb,"RIGHT",10,0)
  if NT.FOREVER then exb:Hide(); nui:Hide() end   -- 2.8.0: 포에버에는 EXBoss · NaowhUI 연동 모듈이 없음
  -- 2.8.9: /nini check 대신 버튼 (결과는 채팅에)
  local chk=self:Button(actions,"자가진단",130,32,function()
    if NT.Diagnostics and type(NT.Diagnostics.Run)=="function" then NT.Diagnostics:Run("") else NT:Print("자가진단 모듈을 찾지 못했습니다.") end
  end)
  -- 2.15.0: 포에버는 EXBoss · /nui 버튼이 없어 자가진단을 같은 줄에 (사용자 「한줄로」)
  if NT.FOREVER then chk:SetPoint("LEFT",back,"RIGHT",10,0) else chk:SetPoint("TOPLEFT",b1,"BOTTOMLEFT",0,-10) end
  -- 2.8.9: 명령어로만 되던 것 (/nk overlays · /nec test · /nk focusmacro migrate) → 버튼
  if not NT.FOREVER then
    local ov=self:Button(actions,"주문 경보 켜기",130,32,function() NT:CallSlash("NINIKICK","overlays") end)
    ov:SetPoint("LEFT",chk,"RIGHT",10,0)
    local ecOn=false
    local ec
    ec=self:Button(actions,"적 숫자 테스트",130,32,function()
      ecOn=not ecOn
      NT:CallSlash("NINITOOLSENEMYCOUNT",ecOn and "test 5" or "test off")
      ec.label:SetText(ecOn and "적 숫자 테스트 끝" or "적 숫자 테스트")
    end)
    ec:SetPoint("LEFT",ov,"RIGHT",10,0)
    local fm=self:Button(actions,"주시 매크로 캐릭터용",130,32,function() NT:CallSlash("NINIKICK","focusmacro migrate") end)
    fm:SetPoint("LEFT",ec,"RIGHT",10,0)
  end

  -- 2.8.9: 기록 (분석기용) — /nini memo · /nini perf 를 켜고 끄는 칸으로
  local y=-278
  local rec=self:Section(p,"기록 (분석기용)","보스 풀마다 이 PC 안에 남기는 기록 · NiniAnalyzer(GOLD)가 읽습니다. 기록은 게임 종료나 /reload 때 저장됩니다.",y,224)
  local ry=-58
  local recRows={}
  local function confirmButton(parent,text,fn)
    local b
    b=self:Button(parent,text,150,26,function()
      if b.armed then
        b.armed=nil; b.label:SetText(text); fn()
        UI:RefreshVisiblePage()
      else
        b.armed=true; b.label:SetText("한 번 더 누르면 지움")
        if C_Timer and C_Timer.After then C_Timer.After(3,function() if b.armed then b.armed=nil; b.label:SetText(text) end end) end
      end
    end)
    return b
  end
  local NC,AP=NT.NoteCapture,NT.AddonPerf
  if AP then
    recRows[#recRows+1]=self:Toggle(rec,"보스 풀 애드온 부하 기록 (어떤 애드온이 화면을 끊었나)","enabled",function() return AP.GetDB() end,
      function(nv) AP:Slash(nv and "on" or "off") end,ry); ry=ry-38
    recRows[#recRows+1]=self:Toggle(rec,"   └ 부하가 크면 풀이 끝날 때 채팅에 한 줄 알림","announce",function() return AP.GetDB() end,nil,ry); ry=ry-38
  end
  if NC then
    recRows[#recRows+1]=self:Toggle(rec,"공대 메모 캡처 (풀마다 켜져 있던 NSRT · MRT 공유 메모)","enabled",function() return NC.GetDB() end,
      function(nv) NC:Slash(nv and "on" or "off") end,ry); ry=ry-38
  end
  p.recRows=recRows
  -- 2.8.9: 스위치는 칸 왼쪽 절반, 최근 기록 글은 오른쪽 절반 (아래로 길어지지 않게)
  for i,row in ipairs(recRows) do
    row:ClearAllPoints(); row:SetPoint("TOPLEFT",18,-58-(i-1)*38); row:SetPoint("RIGHT",rec,"CENTER",-12,0)
  end
  p.recText=self:Font(rec,9,"",C.muted)
  p.recText:SetPoint("TOPLEFT",rec,"TOP",12,-62); p.recText:SetPoint("RIGHT",-22,0); p.recText:SetJustifyH("LEFT"); p.recText:SetJustifyV("TOP")
  p.recText:SetHeight(112)
  local lastBtn
  if AP then
    local clr=confirmButton(rec,"부하 기록 지우기",function() AP:Slash("clear") end); clr:SetPoint("BOTTOMLEFT",18,14); lastBtn=clr
  end
  if NC then
    local clr2=confirmButton(rec,"메모 기록 지우기",function() NC:Slash("clear") end)
    if lastBtn then clr2:SetPoint("LEFT",lastBtn,"RIGHT",10,0) else clr2:SetPoint("BOTTOMLEFT",18,14) end
    lastBtn=clr2
  end
  if AP then   -- 2.8.9: 풀별 부하 기록을 게임 안에서 보기
    local view=self:Button(rec,"부하 기록 보기",150,26,function() UI:ShowPerfLog() end)
    if lastBtn then view:SetPoint("LEFT",lastBtn,"RIGHT",10,0) else view:SetPoint("BOTTOMLEFT",18,14) end
  end
  if not AP and not NC then
    rec:Hide(); rec.forceHidden=true; p.recShort=true
  end

  -- 2.8.9: 글꼴 — /nini font body · num · auto 대신 고르기 (SharedMedia 한글 글꼴만)
  local fy=NT.FOREVER and -120 or -162
  local fsec=self:Section(p,"글꼴","바꾸면 UI 다시 불러오기 후 적용 · 자동 = NaowhKR → EllesmereUI → 기본 순서",fy,108); rightCol(fsec,fy)
  local function fontItems()
    local items={{text="자동",value=false}}
    local lsm=LibStub and select(2,pcall(LibStub.GetLibrary,LibStub,"LibSharedMedia-3.0",true))
    if type(lsm)=="table" and type(lsm.List)=="function" then
      for _,name in ipairs(lsm:List("font") or {}) do
        local l=name:lower()
        if l:find("naowh") or l:find("gotham") or l:find("kr") or l:find("asia") or l:find("korean") then
          items[#items+1]={text=name,value=name}
        end
        if #items>=12 then break end
      end
    end
    return items
  end
  local fitems=fontItems()
  local function fontPick(kind)
    return function(v)
      local prefs=NT.GetFontPrefs and NT.GetFontPrefs()
      if not prefs then return end
      prefs[kind]=v or nil
      NT:Print((kind=="num" and "숫자" or "본문").." 글꼴 = "..(v or "자동")..". 「UI 다시 불러오기」 후 적용됩니다.")
    end
  end
  local function fontGet(kind)
    return function() local prefs=NT.GetFontPrefs and NT.GetFontPrefs(); return (prefs and prefs[kind]) or false end
  end
  p.fontBody=self:DropdownRow(fsec,"본문 글꼴",-50,fitems,fontGet("body"),fontPick("body"),164)
  p.fontNum=self:DropdownRow(fsec,"숫자 글꼴",-50,fitems,fontGet("num"),fontPick("num"),164)
  -- 한 줄에 나란히: 본문은 왼쪽 절반, 숫자는 오른쪽 절반
  p.fontBody:ClearAllPoints(); p.fontBody:SetPoint("TOPLEFT",14,-50); p.fontBody:SetPoint("RIGHT",fsec,"CENTER",-10,0)
  p.fontNum:ClearAllPoints(); p.fontNum:SetPoint("TOPLEFT",fsec,"TOP",10,-50); p.fontNum:SetPoint("RIGHT",-14,0)
  p.fontNow=self:Font(fsec,8,"",C.muted)
  p.fontNow:SetPoint("BOTTOMLEFT",14,9); p.fontNow:SetPoint("RIGHT",-14,0); p.fontNow:SetJustifyH("LEFT")
  p.contentHeight=p.recShort and 282 or (-y+224+12)

  p.Refresh=function(self)
    self.versionText:SetText("NiniTools  "..tostring(NT.VERSION))
    local lines={}
    if NT.Adapters and type(NT.Adapters.GetAllStates)=="function" then
      for _,state in ipairs(NT.Adapters:GetAllStates()) do
        local word=NT.Adapters:StatusWord(state)
        local hex=function(c) return string.format("|cff%02x%02x%02x",math.floor(c[1]*255+.5),math.floor(c[2]*255+.5),math.floor(c[3]*255+.5)) end
        local color=(word=="READY" and hex(C.accent)) or (word=="LOADED*" and hex(C.warn)) or (word=="ENABLED" and hex(C.text)) or hex(C.muted)   -- 2.15.0: 상태 색 통일
        lines[#lines+1]=string.format("%-24s %s%s|r",state.label,color,word)
      end
    else
      local names={"BigWigs","LittleWigs","NorthernSkyRaidTools","EllesmereUI","EXBoss"}
      for _,name in ipairs(names) do
        lines[#lines+1]=string.format("%-24s %s",name,NT:IsAddonLoaded(name) and UI:ColorText("로드됨",C.accent) or UI:ColorText("미로드",C.muted))
      end
    end
    self.addonText:SetText(table.concat(lines,"\n"))
    -- 2.8.9: 기록 · 글꼴 칸
    for _,row in ipairs(self.recRows or {}) do if row.Refresh then row:Refresh() end end
    if NT.AddonPerf or NT.NoteCapture then
      local t={}
      if NT.AddonPerf then
        for i,line in ipairs(NT.AddonPerf:SummaryLines(1)) do t[#t+1]=(i==1 and "애드온 부하: " or "  ")..line end
      end
      if NT.NoteCapture then t[#t+1]="공대 메모: "..NT.NoteCapture:SummaryLine() end
      self.recText:SetText(table.concat(t,"\n"))
    end
    if self.fontBody then self.fontBody:Refresh(); self.fontNum:Refresh() end
    if self.fontNow and NT.ResolveFont then
      local _,bs=NT:ResolveFont("body"); local _,ns=NT:ResolveFont("num")
      self.fontNow:SetText("지금 쓰는 글꼴 · 본문 "..tostring(bs).." · 숫자 "..tostring(ns))
    end
  end
end

function UI:ShowPage(id)
  id=self.pages[id] and id or (self.pages.HOME and "HOME" or "GOLD")
  local changed=(self.currentPage~=id)
  if changed and self.activeDropdown then self.activeDropdown:Hide() end
  for pid,p in pairs(self.pages) do (p.host or p.viewport):SetShown(pid==id) end
  self.currentPage=id
  if changed then
    local page=self.pages[id]
    if page and page.ScrollToTop then page:ScrollToTop() end
  end
  if id~="TOOLS" then NT:GetDB().lastPage=id end
  self:RefreshPageTitle()
  self.pageTitle:SetTextColor(C.text[1],C.text[2],C.text[3],1)
  self.pageHint:SetText(self.pageHints[id] or "")
  self:RefreshNav()
  self:RefreshVisiblePage()
end

function UI:RefreshPageTitle()
  local id=self.currentPage
  local p=id and self.pages[id]
  local title=self.pageNames[id] or id or ""
  local sub=p and p.groupNames and p.groupNames[p.currentGroup]
  self.pageTitle:SetText(sub and (title.."  /  "..sub) or title)
end
function UI:RefreshVisiblePage()
  if self.pageTitle then self:RefreshPageTitle() end
  local p=self.currentPage and self.pages[self.currentPage]
  if p and p.Refresh then p:Refresh() end
end

_G.NiniTools_RefreshVisiblePage=function()
  if UI and UI.frame and UI.frame:IsShown() then
    UI:RefreshVisiblePage()
  end
end

function NT:ToggleUI(page)
  local f=UI:BuildFrame()
  if f:IsShown() and not page then f:Hide(); return end
  f:Show()
  local target=page or NT:GetDB().lastPage or "HOME"
  if target=="TOOLS" and not page then target="HOME" end
  UI:ShowPage(target)
end

-- 2.8.18: /rl · /기 (한글 자판으로 /rl 을 치면 /기) = UI 다시 불러오기.
--   본섭은 다른 애드온이 이미 넣어 둔 경우가 많아, 아무도 안 쓰고 있을 때만 넣는다 (포에버에는 없었음).
do
  local function taken(cmd)
    for key in pairs(SlashCmdList) do
      local i=1
      while true do
        local v=_G["SLASH_"..key..i]
        if not v then break end
        if type(v)=="string" and v:lower()==cmd then return true end
        i=i+1
      end
    end
    return false
  end
  local function addReload()
    local n=0
    for _,cmd in ipairs({"/rl","/기"}) do
      if not taken(cmd) then n=n+1; _G["SLASH_NINITOOLSRELOAD"..n]=cmd end
    end
    if n>0 then SlashCmdList.NINITOOLSRELOAD=function() ReloadUI() end end
  end
  local f=CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN")
  f:SetScript("OnEvent",function(self) self:UnregisterAllEvents(); addReload() end)
end

SLASH_NINITOOLS1="/nini"
SLASH_NINITOOLS2="/nt"
SlashCmdList.NINITOOLS=function(msg)
  local rawMsg=(msg or ""):match("^%s*(.-)%s*$")
  msg=rawMsg:lower()
  if msg=="font" or msg:match("^font%s+") or msg=="글꼴" or msg:match("^글꼴%s+") then
    -- 2.5.4: 글꼴 확인/지정 (SharedMedia 이름은 대소문자 그대로 저장)
    NT:FontSlash(msg:match("^%S+%s*(.-)$") or "", rawMsg:match("^%S+%s*(.-)$") or "")
    return
  end
  if msg=="dungeon" or msg=="던전" then
    -- 2.10.0: 포에버 던전 기록 창의 보스 목록 확인
    if NT.DungeonRun and type(NT.DungeonRun.Slash)=="function" then NT.DungeonRun:Slash() else NT:Print("던전 기록은 포에버에서만 있어요.") end
    return
  end
  if msg=="memo" or msg:match("^memo%s+") then
    -- 2.5.3: 공대 메모 캡처 (분석기용, 기본 꺼짐)
    if NT.NoteCapture and type(NT.NoteCapture.Slash)=="function" then
      NT.NoteCapture:Slash(msg:match("^memo%s*(.-)%s*$") or "")
    else
      NT:Print("메모 캡처 모듈을 찾지 못했습니다.")
    end
    return
  end
  if msg=="perf" or msg:match("^perf%s+") or msg=="부하" then
    -- 2.8.8: 보스 풀마다 애드온 부하 기록 (C_AddOnProfiler · 기본 켜짐)
    if NT.AddonPerf and type(NT.AddonPerf.Slash)=="function" then
      NT.AddonPerf:Slash(msg:match("^%S+%s*(.-)%s*$") or "")
    else
      NT:Print("애드온 부하 기록 모듈을 찾지 못했습니다.")
    end
    return
  end
  if msg=="naowh" or msg:match("^naowh%s+") or msg=="나오" then
    -- 2.5.5: /nui install = 각자 설치한 NaowhUI 설치기 열기 (2.7.1 버튼 이름 변경)
    if NT.NaowhUILink and type(NT.NaowhUILink.Slash)=="function" then
      NT.NaowhUILink:Slash(msg:match("^naowh%s*(.-)%s*$") or "")
    else
      NT:Print("NaowhUI 연결 모듈을 찾지 못했습니다.")
    end
    return
  end
  if msg=="shiv" or msg:match("^shiv%s+") or msg=="독칼" or msg:match("^독칼%s+") or msg=="격노" then
    -- 2.8.26: 쐐기 격노가 걸린 순간 소리
    if NT.EnrageShiv and type(NT.EnrageShiv.Slash)=="function" then
      NT.EnrageShiv:Slash(msg:match("^%S+%s*(.-)%s*$") or "")
    else
      NT:Print("격노 알림 모듈을 찾지 못했습니다.")
    end
    return
  end
  if msg=="exboss" or msg:match("^exboss%s+") then
    -- 2.5.5: Nini_S2 EXBoss 프로필 · 음성팩
    if NT.ExbossS2 and type(NT.ExbossS2.Slash)=="function" then
      NT.ExbossS2:Slash(msg:match("^exboss%s*(.-)%s*$") or "")
    else
      NT:Print("EXBoss 프로필 모듈을 찾지 못했습니다.")
    end
    return
  end
  if msg=="bang" or msg:match("^bang%s+") or msg=="!" or msg:match("^!%s+") or msg=="느낌표" or msg:match("^느낌표%s+") then
    -- 2.6.2: 중요몹 「!」 확인 · /nini bang (상태) · /nini bang test [초] · /nini bang stop
    local arg=msg:match("^%S+%s*(.-)%s*$") or ""
    NT:CallSlash("NINIKICK","bang "..arg)
    return
  end
  -- 2.8.5: 위치 편집 · 새 소식
  if msg=="edit" or msg=="move" or msg=="편집" or msg=="위치" then
    if NT.EditMode then NT.EditMode:Toggle() end
    return
  end
  if msg=="news" or msg=="소식" or msg=="새소식" then
    if NT.News then NT.News:Show(true) end
    return
  end
  if msg=="check" or msg:match("^check%s+") then
    local arg=msg:match("^check%s*(.-)%s*$") or ""
    if NT.Diagnostics and type(NT.Diagnostics.Run)=="function" then
      NT.Diagnostics:Run(arg)
    else
      NT:Print("자가진단 모듈을 찾지 못했습니다.")
    end
    return
  end
  local map={kick="KICK",gold="GOLD",media="MEDIA",sound="MEDIA",qol="QOL",tools="TOOLS",home="HOME",["홈"]="HOME",nsrt="NSRT",cal="CAL",calendar="CAL",["달력"]="CAL",
    cmd="CMD",help="CMD",["명령어"]="CMD",["명령"]="CMD",["도움"]="CMD"}
  NT:ToggleUI(map[msg] or nil)
end

function NT:CreateMinimapButton()
  if self.minimapButton or not Minimap then return self.minimapButton end
  local db=self:GetDB()
  local b=CreateFrame("Button","NiniToolsMinimapButton",Minimap)
  self.minimapButton=b
  b:SetSize(32,32); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel((Minimap:GetFrameLevel() or 0)+8)
  b:RegisterForClicks("LeftButtonUp","RightButtonUp"); b:RegisterForDrag("LeftButton")

  -- 2.5.3 RC1 R3: 메인 창 설정 버튼과 같은 두 줄 N(굵게 다듬은 미니맵 전용). 아이콘 자체에 어두운 원이 있으니
  -- 바탕 칸·직업색 덧칠 없이 버튼을 꽉 채운다 (미니맵 버튼 모음 애드온 칸에서도 다른 아이콘과 같은 크기).
  local icon=b:CreateTexture(nil,"ARTWORK"); icon:SetAllPoints()
  icon:SetTexture((NT.GetBrandMinimapIcon and NT:GetBrandMinimapIcon()) or (NT.GetBrandRoundIcon and NT:GetBrandRoundIcon()) or NT:GetBrandIcon(true)); icon:SetTexCoord(0,1,0,1)
  local hl=b:CreateTexture(nil,"HIGHLIGHT"); hl:SetAllPoints()
  hl:SetTexture((NT.GetBrandMinimapIcon and NT:GetBrandMinimapIcon()) or NT:GetBrandIcon(true)); hl:SetBlendMode("ADD"); hl:SetAlpha(.25)

  local function position()
    local a=math.rad(db.minimapAngle or 225)
    b:ClearAllPoints(); b:SetPoint("CENTER",Minimap,"CENTER",math.cos(a)*80,math.sin(a)*80)
  end
  position()

  b:SetScript("OnClick",function(_,button)
    if button=="RightButton" then NT:ToggleUI("QOL") else NT:ToggleUI() end
  end)
  b:SetScript("OnDragStart",function(self)
    self:SetScript("OnUpdate",function()
      local mx,my=Minimap:GetCenter(); local x,y=GetCursorPosition(); local scale=UIParent:GetEffectiveScale()
      if not mx or not my or not x or not y or not scale or scale==0 then return end
      db.minimapAngle=math.deg(math.atan2(y/scale-my,x/scale-mx)); position()
    end)
  end)
  b:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
  b:SetScript("OnEnter",function(self)
    GameTooltip:SetOwner(self,"ANCHOR_LEFT")
    GameTooltip:AddLine("NiniTools",1,1,1)
    local gs=NT:GetGoldSummary()
    local k=NT:GetKickDB() or {}
    GameTooltip:AddLine("차단 "..(k.enabled~=false and "|cff59e58cON|r" or "|cff999999OFF|r").." · 자동 브리핑 "..(k.autoBriefing~=false and "ON" or "OFF"),.72,.82,.9)
    GameTooltip:AddLine("총 골드 "..NT:MoneyShort(gs.tracked),1,.82,0)
    GameTooltip:AddLine("좌클릭: 통합 메뉴",.6,.7,.78)
    GameTooltip:AddLine("우클릭: 화면 & 편의",.6,.7,.78)
    GameTooltip:AddLine("드래그: 위치 이동",.45,.55,.62)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave",function() GameTooltip:Hide() end)
  b:SetShown(not db.minimapHide)
  return b
end

function NT:SetMinimapVisible(show)
  local db=self:GetDB()
  db.minimapHide=not show
  local b=self:CreateMinimapButton()
  if b then b:SetShown(show) end
end

_G.NiniTools_SetMinimapVisible=function(show) NT:SetMinimapVisible(show) end

function NiniTools_AddonCompartmentClick()
  NT:ToggleUI()
end
function NiniTools_AddonCompartmentOnEnter(button)
  GameTooltip:SetOwner(button,"ANCHOR_LEFT")
  GameTooltip:AddLine("NiniTools",1,1,1)
  GameTooltip:AddLine("클릭: 통합 메뉴 열기",.7,.8,.9)
  GameTooltip:Show()
end
function NiniTools_AddonCompartmentOnLeave()
  GameTooltip:Hide()
end
