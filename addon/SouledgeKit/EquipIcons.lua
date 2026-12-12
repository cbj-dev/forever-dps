-- 장비 세트 아이콘 지키기 — 서버가 아이콘을 물음표로 되돌려도 접속할 때마다 다시 넣는다
--   세트 이름 → 아이콘(Interface\Icons 아래 이름 또는 파일 번호) · 모든 캐릭터 공용
local ADDON, ST = ...
local M = {}
ST.EquipIcons = M

local DEFAULT_MAP = {
    ["야드"] = "Ability_Racial_BearForm",
    ["회드"] = "Spell_Nature_HealingTouch",
    ["조드"] = "Spell_Nature_StarFall",
}

local db
local tries = {}          -- 세트별 이번 접속에서 다시 넣은 횟수(서버가 계속 거절할 때 끝없이 돌지 않게)
local MAX_TRIES = 3

local function IconID(p)
    if type(p) == "number" then return p end
    if type(p) ~= "string" or p == "" then return nil end
    return GetFileIDFromPath and GetFileIDFromPath("Interface\\Icons\\" .. p)
end

function M.Apply(verbose)
    if not (db and db.on and C_EquipmentSet) then return 0 end
    if InCombatLockdown() then return 0 end
    local fixed = 0
    for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
        local name, icon = C_EquipmentSet.GetEquipmentSetInfo(id)
        local want = name and IconID(db.map[name])
        if want and icon ~= want and (tries[name] or 0) < MAX_TRIES then
            tries[name] = (tries[name] or 0) + 1
            C_EquipmentSet.ModifyEquipmentSet(id, name, want)
            fixed = fixed + 1
            if verbose then ST.Say("st", "장비 세트 「" .. name .. "」 아이콘을 다시 넣었습니다") end
        end
    end
    return fixed
end

-- /st 아이콘 세트이름 아이콘이름  (아이콘이름을 비우면 그 세트는 지키지 않음)
function M.Set(name, icon)
    name = ST.Trim(name)
    if name == "" then return end
    icon = ST.Trim(icon)
    db.map[name] = (icon ~= "") and icon or nil
    tries[name] = nil
    M.Apply(true)
end

ST.OnReady("장비 세트 아이콘", function()
    EquipIconDB = EquipIconDB or {}
    db = EquipIconDB
    if db.on == nil then db.on = (ADDON ~= "SouledgeKit") end -- 길드 팩 = 아이콘 지키기 기본 꺼짐(색 점만)
    if not db.map then
        db.map = {}
        for k, v in pairs(DEFAULT_MAP) do db.map[k] = v end
    end

    local pending = false
    local function Soon(delay)
        if pending then return end
        pending = true
        C_Timer.After(delay, function() pending = false; M.Apply(false) end)
    end

    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("EQUIPMENT_SETS_CHANGED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_ENTERING_WORLD" then Soon(3) else Soon(1) end
    end)
end)


-------------------------------------------------------------------------------
-- 세트 색 점(12-12 「장비 세트에 따라 장비 아이콘에 color dot · 조드 보라 · 회드 녹색 · 야드 앰버 ·
--   뭐가 장비 관리자에 소속된 아이템인지 잘 구분이 안 가」)
--   가방(엘스미어 가방 · 은행 포함) + 캐릭터 창 장비 칸 = 오른쪽 위에 세트마다 점 하나(여러 세트 = 점 여러 개)
--   세트 소속 = C_EquipmentSet.GetItemIDs(아이템 번호 · 포에버는 GetItemLocations 가 게임을 튕긴다 = 엘스미어 가방 주석)
--   ⓘ같은 번호 아이템 두 개(반지 둘 등) = 둘 다 점 · 색 = 세트 이름 → 아래 표 · 없으면 남은 색을 이름 순서로
-------------------------------------------------------------------------------
local DOT_COLORS = {
    ["조드"] = { 0.68, 0.42, 1.00 },   -- 보라
    ["회드"] = { 0.30, 0.88, 0.38 },   -- 녹색
    ["야드"] = { 1.00, 0.68, 0.12 },   -- 앰버
}
local SPARE = { { 0.30, 0.70, 1.00 }, { 1.00, 0.35, 0.45 }, { 0.95, 0.95, 0.95 }, { 0.30, 0.95, 0.90 } }
local DOT, GAP = 7, 2
local setOf = {}      -- 아이템 번호 → { 색, 색 … }
local setNames = {}   -- 아이템 번호 → 「조드 · 회드」
local bagDots = setmetatable({}, { __mode = "k" })

local function DotsOn() return db and db.dots ~= false end

local function Rebuild()
    wipe(setOf); wipe(setNames)
    if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs) then return end
    local sets = {}
    for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
        local name = C_EquipmentSet.GetEquipmentSetInfo(id)
        if name then sets[#sets + 1] = { id = id, name = name } end
    end
    table.sort(sets, function(a, b) return a.name < b.name end)
    local spare = 0
    for _, s in ipairs(sets) do
        local col = DOT_COLORS[s.name]
        if not col then spare = spare % #SPARE + 1; col = SPARE[spare] end
        local ok, ids = pcall(C_EquipmentSet.GetItemIDs, s.id)
        local seen = {}
        if ok and type(ids) == "table" then
            for _, itemID in pairs(ids) do
                if type(itemID) == "number" and itemID > 0 and not seen[itemID] then
                    seen[itemID] = true
                    setOf[itemID] = setOf[itemID] or {}
                    table.insert(setOf[itemID], col)
                    setNames[itemID] = setNames[itemID] and (setNames[itemID] .. " · " .. s.name) or s.name
                end
            end
        end
    end
end

local function NewDot(host)
    local ring = host:CreateTexture(nil, "OVERLAY", nil, 6)
    ring:SetColorTexture(0, 0, 0, 0.9)
    ring:SetSize(DOT + 2, DOT + 2)
    local fill = host:CreateTexture(nil, "OVERLAY", nil, 7)
    fill:SetColorTexture(1, 1, 1, 1)
    fill:SetSize(DOT, DOT)
    fill:SetPoint("CENTER", ring, "CENTER")
    if host.CreateMaskTexture then
        for _, t in ipairs({ ring, fill }) do
            local m = host:CreateMaskTexture()
            m:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(t)
            t:AddMaskTexture(m)
        end
    end
    return { ring = ring, fill = fill }
end

-- host 위 오른쪽 위 모서리에 점(오른쪽부터 왼쪽으로)
local function Paint(list, host, itemID)
    local cols = DotsOn() and itemID and setOf[itemID]
    local n = cols and #cols or 0
    for i = 1, math.max(n, #list) do
        local d = list[i]
        if i <= n then
            if not d then d = NewDot(host); list[i] = d end
            d.ring:ClearAllPoints()
            d.ring:SetPoint("TOPRIGHT", host, "TOPRIGHT", -1 - (i - 1) * (DOT + GAP), -1)
            d.fill:SetVertexColor(cols[i][1], cols[i][2], cols[i][3], 1)
            d.ring:Show(); d.fill:Show()
        elseif d then
            d.ring:Hide(); d.fill:Hide()
        end
    end
end

-- 가방(엘스미어 가방 공개 자리 · 은행 · 목록 보기 포함)
local function BagPaint(btn, data)
    local host = btn._textOverlay or btn
    local list = bagDots[btn]
    if not list then list = {}; bagDots[btn] = list end
    local info = data and data.info
    Paint(list, host, info and info.itemID)
end
local function RefreshBags()
    local B = _G.EUI_Bags
    if B and B.IsShown and B:IsShown() and B.RefreshInventory then pcall(B.RefreshInventory, B) end
end
local function HookBags()
    local B = _G.EUI_Bags
    if not (B and B.RegisterItemOverlayIcon) then return false end
    if DotsOn() then B.RegisterItemOverlayIcon("SouledgeSetDots", BagPaint)
    else B.UnregisterItemOverlayIcon("SouledgeSetDots"); for _, l in pairs(bagDots) do Paint(l, nil, nil) end end
    return true
end

-- 캐릭터 창 장비 칸
local SLOTS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs",
    "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged" }
local dollDots = {}
local function PaintDoll()
    for _, s in ipairs(SLOTS) do
        local b = _G["Character" .. s .. "Slot"]
        if b then
            local e = dollDots[s]
            if not e then
                local ov = CreateFrame("Frame", nil, b)
                ov:SetAllPoints()
                ov:SetFrameLevel(b:GetFrameLevel() + 5)
                e = { ov = ov, list = {} }
                dollDots[s] = e
            end
            local slotID = GetInventorySlotInfo(s .. "Slot")
            Paint(e.list, e.ov, slotID and GetInventoryItemID("player", slotID))
        end
    end
end

-- 마우스 올리면 툴팁 끝에 「장비 세트: 조드 · 회드」
local tipHooked = false
local function HookTip()
    if tipHooked or not (TooltipDataProcessor and Enum and Enum.TooltipDataType) then return end
    tipHooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
        if not DotsOn() or tip ~= GameTooltip then return end
        local id = data and data.id
        if type(id) ~= "number" or (ST.Secret and ST.Secret(id)) then return end
        local names = setNames[id]
        if names then tip:AddLine("장비 세트: " .. names, 0.55, 0.8, 1) end
    end)
end

function M.DotsApply()
    Rebuild()
    HookBags()
    RefreshBags()
    pcall(PaintDoll)
end

ST.OnReady("세트 색 점", function()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("EQUIPMENT_SETS_CHANGED")
    f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    local pend = false
    f:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_EQUIPMENT_CHANGED" then pcall(PaintDoll); return end
        if pend then return end
        pend = true
        C_Timer.After(ev == "PLAYER_ENTERING_WORLD" and 2 or 0.5, function()
            pend = false
            pcall(HookTip)
            M.DotsApply()
        end)
    end)
    local cf = _G.CharacterFrame
    if cf then cf:HookScript("OnShow", function() pcall(PaintDoll) end) end
end)
