-- NiniTools 2.11.0: 자동 매크로 「니니툴이 쓴 내용」 기록 (캐릭터별).
-- 캐릭터 전용 매크로는 캐릭터마다 따로라서, 기록도 캐릭터마다 따로 둔다.
--   db.writtenByCharacter[캐릭터 키][매크로 이름] = 니니툴이 마지막으로 쓴 본문
-- 지금 매크로 본문이 이 기록과 같을 때만 니니툴 것으로 보고 자동으로 고친다.
-- 기록이 없거나 다르면(직접 고침 · 다른 데서 만든 같은 이름) 「지금 갱신」 을 눌렀을 때만 바꾼다.
local ADDON_NAME, NT = ...
NT = NT or _G.NiniTools

local MO = NT.MacroOwner or {}
NT.MacroOwner = MO

local function plain(v)
  if type(v) ~= "string" or v == "" then return nil end
  if type(issecretvalue) == "function" then
    local ok, secret = pcall(issecretvalue, v)
    if not ok or secret then return nil end
  end
  return v
end
MO.Plain = plain

-- 2.13.1: 본문 비교는 줄바꿈 모양(\r\n) · 끝 공백 · 끝 줄바꿈을 빼고 한다.
-- 게임이 저장하면서 끝에 줄바꿈을 붙이거나 \r 을 섞어 돌려주면, 글자는 같은데 「직접 고침」 으로 잘못 보던 것 방지.
function MO.Norm(v)
  v = plain(v)
  if not v then return nil end
  v = v:gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("[ \t]+\n", "\n"):gsub("%s+$", "")
  return v
end
function MO.Same(a, b)
  local x, y = MO.Norm(a), MO.Norm(b)
  return x ~= nil and x == y
end

-- 캐릭터 키: GUID(가장 안정적) → 이름-서버 → 못 얻으면 nil (매크로를 쓸 때만 불러서 따로 저장해 두지 않음)
function MO.CharKey()
  local key
  if type(UnitGUID) == "function" then
    local ok, guid = pcall(UnitGUID, "player")
    key = ok and plain(guid) or nil
  end
  if not key and type(UnitFullName) == "function" then
    local ok, name, realm = pcall(UnitFullName, "player")
    name = ok and plain(name) or nil
    realm = ok and plain(realm) or nil
    if not realm and type(GetNormalizedRealmName) == "function" then
      local ok2, r = pcall(GetNormalizedRealmName)
      realm = ok2 and plain(r) or nil
    end
    if name and realm then key = name .. "-" .. realm end
  end
  return key
end

local function charTable(db, create)
  local key = MO.CharKey()
  if not key or type(db) ~= "table" then return nil end
  if type(db.writtenByCharacter) ~= "table" then
    if not create then return nil end
    db.writtenByCharacter = {}
  end
  local t = db.writtenByCharacter[key]
  if type(t) ~= "table" then
    if not create then return nil end
    t = {}
    db.writtenByCharacter[key] = t
  end
  return t
end

-- 이 캐릭터에서 니니툴이 마지막으로 쓴 본문 (없으면 nil)
function MO.Get(db, name)
  local t = charTable(db, false)
  return t and t[name] or nil
end

function MO.Set(db, name, body)
  local t = charTable(db, true)
  if t then t[name] = body end
end

-- 자동으로 고쳐도 되는지
--   recognize(oldBody) : 기록이 없을 때 「니니툴이 만든 본문이 확실한지」 보는 함수 (예전 판 호환 · 선택)
-- 반환: true | false, "userEdited"(이 캐릭터 기록과 다름) | "notOwned"(기록 없음)
function MO.CanAutoEdit(db, name, oldBody, recognize)
  local rec = MO.Get(db, name)
  if rec ~= nil then
    if MO.Same(rec, oldBody) then return true end
    return false, "userEdited"
  end
  if type(recognize) == "function" then
    local ok, yes = pcall(recognize, MO.Norm(oldBody) or oldBody)
    if ok and yes then return true end
  end
  return false, "notOwned"
end
