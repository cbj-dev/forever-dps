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
