-- Souledge Tools — 공용 뼈대
--   저장 이름은 옛 애드온 이름 그대로(InnervateWhisperDB · FishingHelperDB · RollResultsDB · QuickPostDB)
--   → 예전 설정을 그대로 이어 쓴다.
--   기능마다 따로 감싸서(pcall) 한 기능의 오류가 다른 기능을 멈추지 않게 한다.
local ADDON, ST = ...
_G.SouledgeTools = ST

ST.TAGS = {
    iw   = "|cff33ff99정신 자극 귓말|r ",
    fish = "|cff33ccff낚시 도우미|r ",
    rr   = "|cffffd200주사위|r ",
    qp   = "|cff0cd29f빠른 경매|r ",
    st   = "|cff0cd29fSouledge Tools|r ",
}
function ST.Say(tag, msg) print((ST.TAGS[tag] or "") .. msg) end

function ST.Secret(v) return issecretvalue and issecretvalue(v) end

-- 내 캐릭터 이름 · 저장 열쇠(12-17) — 포에버 이름 = 이름 + 성(Souledge Druid · Souledge Hunter)
--   UnitName 둘째 값 = 성 · 앞 이름만 쓰면 성만 다른 캐릭터끼리 기록이 섞인다(전문기술 쿨에서 드러남)
function ST.CharName()
    local nm, sur = (UnitNameUnmodified or UnitName)("player")
    if ST.Secret(nm) or type(nm) ~= "string" then nm = "?" end
    if ST.Secret(sur) or type(sur) ~= "string" or sur == "" then sur = nil end
    return nm, sur, sur and (nm .. " " .. sur) or nm
end
-- 열쇠 = 「이름-성」(성이 없으면 「이름-서버」) · 둘째 값 = 12-17 전 열쇠(「이름-서버」 · 성 있는 캐릭터는 다른 값)
function ST.CharKey()
    local nm, sur = ST.CharName()
    local realm = GetRealmName and GetRealmName()
    if ST.Secret(realm) or type(realm) ~= "string" then realm = "" end
    return nm .. "-" .. (sur or realm), nm .. "-" .. realm
end
function ST.Plain(v, kind)
    if ST.Secret(v) then return nil end
    if type(v) == kind then return v end
end

-------------------------------------------------------------------------------
-- 엘스미어 공식 꾸미기 API (없거나 꺼져 있으면 블리자드 기본 모양)
-------------------------------------------------------------------------------
local pendingSkin = {}
function ST.SkinIt(kind, ...)
    local S = ST.skin
    if S then
        local fn = S[kind]
        if fn then pcall(fn, ...) end
    else
        pendingSkin[#pendingSkin + 1] = { kind, ... }
    end
end
if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin("SouledgeTools", function(S)
        ST.skin = S
        for _, job in ipairs(pendingSkin) do
            local fn = S[job[1]]
            if fn then pcall(fn, unpack(job, 2)) end
        end
        wipe(pendingSkin)
    end)
end

-------------------------------------------------------------------------------
-- 기능 등록 · 저장값 준비 뒤 한 번에 시작
-------------------------------------------------------------------------------
ST.readyFns = {}
function ST.OnReady(name, fn) ST.readyFns[#ST.readyFns + 1] = { name, fn } end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    for _, r in ipairs(ST.readyFns) do
        local ok, err = pcall(r[2])
        if not ok then ST.Say("st", r[1] .. " 시작 실패: " .. tostring(err)) end
    end
end)

-------------------------------------------------------------------------------
-- 오류 모으기(12-11 「애드온끼리 충돌난 것 같은데」 · 「애드온 자체에 로그를 수집하도록」)
--   모든 애드온의 Lua 오류 + 「애드온 동작 막힘」(ADDON_ACTION_BLOCKED/FORBIDDEN)을 SouledgeLogDB 에 모은다
--   같은 오류는 한 줄 + 횟수 · 최근 150가지 · 화면에는 아무것도 안 띄움(원래 오류 처리는 그대로 이어 받음)
--   파일 = WTF\Account\<계정>\SavedVariables\SouledgeTools.lua (/reload · 접속 종료 때) → 분석은 Claude 가 읽는다
-------------------------------------------------------------------------------
local ERR_MAX = 150
local early = {} -- 저장값이 아직 없을 때(로딩 중) 난 오류
local function Str(v)
    if issecretvalue and issecretvalue(v) then return "<가려짐>" end
    local ok, s = pcall(tostring, v)
    return ok and s or "?"
end
local function Record(kind, msg, stack)
    local now = date("%m-%d %H:%M:%S")
    local inInst, iType = IsInInstance()
    local where = (inInst and iType or "밖") .. (InCombatLockdown() and "·전투" or "")
    local db = SouledgeLogDB
    if not db then early[#early + 1] = { kind, msg, stack, now, where }; return end
    db.errors = db.errors or {}
    db.order = db.order or {}
    local key = kind .. ":" .. msg:sub(1, 240)
    local e = db.errors[key]
    if e then
        e.count = e.count + 1; e.last = now; e.lastWhere = where
    else
        db.errors[key] = { kind = kind, msg = msg:sub(1, 600), stack = stack and stack:sub(1, 900) or nil, count = 1, first = now, last = now, lastWhere = where }
        db.order[#db.order + 1] = key
        while #db.order > ERR_MAX do db.errors[table.remove(db.order, 1)] = nil end
    end
end
ST.RecordError = Record

if geterrorhandler and seterrorhandler then
    local orig = geterrorhandler()
    seterrorhandler(function(msg, ...)
        pcall(function()
            local stack = debugstack and debugstack(3, 12, 0) or nil
            Record("Lua", Str(msg), stack)
        end)
        if orig then return orig(msg, ...) end
    end)
end

local errEv = CreateFrame("Frame")
errEv:RegisterEvent("ADDON_ACTION_BLOCKED")
errEv:RegisterEvent("ADDON_ACTION_FORBIDDEN")
errEv:RegisterEvent("ADDON_LOADED")
errEv:SetScript("OnEvent", function(self, ev, a1, a2)
    if ev == "ADDON_LOADED" then
        if a1 ~= ADDON then return end
        SouledgeLogDB = SouledgeLogDB or {}
        for _, e in ipairs(early) do
            pcall(Record, e[1], e[2] .. " (로딩 중 " .. e[4] .. ")", e[3])
        end
        early = {}
        return
    end
    pcall(Record, ev == "ADDON_ACTION_BLOCKED" and "막힘" or "금지", Str(a1) .. " → " .. Str(a2))
end)

-------------------------------------------------------------------------------
-- 짧은 공용 도구
-------------------------------------------------------------------------------
function ST.Trim(s) return ((s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

function ST.Money(c)
    if not c then return "?" end
    if GetMoneyString then return GetMoneyString(c, true) end
    return ("%dg %ds %dc"):format(c / 10000, (c / 100) % 100, c % 100)
end

-- 동 → 입력칸 글자 "1g20s" · "35s" (ParseMoney 로 그대로 되읽힌다)
function ST.MoneyText(c)
    if not c then return "" end
    local g, s = math.floor(c / 10000), math.floor((c % 10000) / 100)
    if g > 0 and s > 0 then return g .. "g" .. s .. "s" end
    if g > 0 then return g .. "g" end
    return s .. "s"
end

-- "1g20s" · "35s" · "2"(골드) → 동
function ST.ParseMoney(s)
    s = (s or ""):lower()
    local g = tonumber(s:match("(%d+)%s*g")) or 0
    local sv = tonumber(s:match("(%d+)%s*s")) or 0
    if g == 0 and sv == 0 then
        local n = tonumber(s)
        if n then return math.floor(n * 10000) end
        return nil
    end
    return g * 10000 + sv * 100
end

function ST.ItemName(id)
    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id))
        or (GetItemInfo and (GetItemInfo(id)))
    return name or ("아이템 " .. id)
end

function ST.ItemIcon(id)
    return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id))
        or (GetItemIcon and GetItemIcon(id)) or 134400
end
