-- 낚시 창(12-09 「조그맣게 낚시 ui · 지정해 둔 낚싯대 착용 · 지정한 찌 바르고 · 가방 스캔해서 아이콘으로」)
--   낚싯대 줄 = 가방 + 낀 것 중 낚싯대(무기 · 낚싯대) · 누르기 = 착용(+ 기본으로)
--   미끼 줄 = 가방 속 미끼(아는 번호 + 「미끼·낚시」 효과 이름) · 누르기 = 낀 낚싯대에 바르기(+ 기본으로) · 오른쪽 = 기본으로만
--   [낚시 준비] 한 단추 = 낚싯대 안 꼈으면 끼기 → 미끼 없으면 바르기 → 던지기 (단계마다 글이 바뀜)
--   [원래 무기로] = 낚싯대를 끼기 전 무기(캐릭터마다 기억)
--   착용·바르기 = 보안 단추 매크로(/equipslot · /use) — 전투 중엔 바꿀 수 없어 전투 끝나고 다시 맞춤
--   열기 = /낚시 · 낚싯대를 끼면 저절로 열림(설정) · 빼면 닫힘
local _, ST = ...
local M = {}
ST.FishPanel = M

local FISHING_NAME = "낚시"
-- 아는 미끼(오리지널 · 불타는 성전 · 리치 왕)
local LURES = { [6529] = true, [6530] = true, [6532] = true, [6533] = true, [6811] = true, [7307] = true,
    [34861] = true, [46006] = true, [62673] = true, [68049] = true }
local ICON = 36
local db, me
local frame, poleRow, lureRow, lureText, goBtn, backBtn, skillText
local poleBtns, lureBtns = {}, {}
local dirty = false

local function DB() return FishingHelperDB end
local function Info(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not f then return end
    return f(id)
end
local function IsPole(id)
    if not id then return false end
    local _, _, _, _, _, classID, subID = Info(id)
    return classID == 2 and subID == 20
end
local function IsLure(id)
    if not id then return false end
    if LURES[id] then return true end
    local sp = (C_Item and C_Item.GetItemSpell and C_Item.GetItemSpell(id)) or (GetItemSpell and GetItemSpell(id))
    if type(sp) == "string" and (sp:find("미끼") or sp:find("Lure")) then return true end
    return false
end
local function Count(id) return (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id)) or (GetItemCount and GetItemCount(id)) or 0 end
local function Icon(id) return ST.ItemIcon(id) end
local function MainHand() return GetInventoryItemID("player", 16) end

-- 가방 훑기 → 낚싯대 · 미끼 번호 목록(같은 번호 한 번)
local function Scan()
    local poles, lures, seen = {}, {}, {}
    local mh = MainHand()
    if IsPole(mh) then poles[#poles + 1] = mh; seen[mh] = true end
    local num = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local get = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, (num(bag) or 0) do
            local id = get(bag, slot)
            if id and not seen[id] then
                seen[id] = true
                if IsPole(id) then poles[#poles + 1] = id
                elseif IsLure(id) then lures[#lures + 1] = id end
            end
        end
    end
    return poles, lures
end

-- 낚싯대를 끼기 전 무기(캐릭터마다) — 낚싯대가 아닐 때마다 적어 둔다
local function RememberWeapons()
    if not me then return end
    local mh = MainHand()
    if mh and not IsPole(mh) then
        me.weapons = { mh, GetInventoryItemID("player", 17) }
    end
end

-- 낚시 숙련(12-12 「낚시창에 현재 내 낚시숙련도 표기」) = 숙련 · 최대 · 더해진 몫(미끼 · 장비)
local FISHING_LINE = 356
local function FishSkill()
    if GetProfessions and GetProfessionInfo then
        local a, b, c, d, e = GetProfessions()
        for _, i in pairs({ a, b, c, d, e }) do
            local _, _, rank, max, _, _, line, mod = GetProfessionInfo(i)
            if line == FISHING_LINE then return rank, max, mod end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header, _, rank, _, mod, max = GetSkillLineInfo(i)
            if not header and (name == FISHING_NAME or name == "Fishing") then return rank, max, mod end
        end
    end
end
local function ShowSkill()
    if not skillText then return end
    local rank, max, mod = FishSkill()
    if not rank or ST.Secret(rank) then skillText:SetText("|cff999999낚시 안 배움|r") return end
    local t = ("숙련 |cffffffff%d|r / %d"):format(rank, max or 0)
    if type(mod) == "number" and mod > 0 then t = t .. (" |cff40ff40(+%d = %d)|r"):format(mod, rank + mod) end
    skillText:SetText(t)
end

local function LureLeft()
    if not GetWeaponEnchantInfo then return nil end
    local has, ms = GetWeaponEnchantInfo()
    if has and ms and not ST.Secret(ms) then return ms / 1000 end
    return nil
end

-------------------------------------------------------------------------------
-- 단추
-------------------------------------------------------------------------------
local function MakeIcon(parent, kind)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    b:SetSize(ICON, ICON)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.ring = b:CreateTexture(nil, "OVERLAY")
    b.ring:SetPoint("TOPLEFT", -2, 2)
    b.ring:SetPoint("BOTTOMRIGHT", 2, -2)
    b.ring:SetColorTexture(1, 0.82, 0.2, 1)
    b.ring:SetDrawLayer("BACKGROUND")
    b.n = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.n:SetPoint("BOTTOMRIGHT", -1, 2)
    b.on = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.on:SetPoint("TOP", b, "BOTTOM", 0, -2)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnEnter", function(self)
        if not self.id then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetItemByID(self.id)
        GameTooltip:AddLine(kind == "pole" and "누르기 = 착용 · 기본 낚싯대로" or "누르기 = 낀 낚싯대에 바르기 · 오른쪽 = 기본 미끼로만", 0.4, 0.8, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:HookScript("OnClick", function(self, button)
        if not self.id then return end
        if kind == "pole" then DB().pole = self.id else DB().lure = self.id end
        M.Refresh()
    end)
    return b
end

local function SetMacro(b, text)
    if InCombatLockdown() then dirty = true; return end
    b:SetAttribute("type1", text and "macro" or nil)
    b:SetAttribute("macrotext1", text)
end

local function Layout(row, btns, ids, kind, pref)
    for i, id in ipairs(ids) do
        local b = btns[i]
        if not b then
            b = MakeIcon(row, kind)
            b:SetPoint("LEFT", row, "LEFT", 62 + (i - 1) * (ICON + 8), 0)
            btns[i] = b
        end
        b.id = id
        b.tex:SetTexture(Icon(id))
        b.ring:SetShown(id == pref)
        if kind == "pole" then
            b.n:SetText("")
            b.on:SetText(id == MainHand() and "낌" or "")
            SetMacro(b, "/equipslot 16 item:" .. id)
        else
            local c = Count(id)
            b.n:SetText(c > 1 and c or "")
            b.on:SetText("")
            SetMacro(b, IsPole(MainHand()) and ("/use item:" .. id .. "\n/use 16") or nil)
        end
        if not InCombatLockdown() then b:Show() end
    end
    for i = #ids + 1, #btns do
        btns[i].id = nil
        if not InCombatLockdown() then btns[i]:Hide() end
    end
end

function M.Refresh()
    if not frame or not frame:IsShown() then return end
    if InCombatLockdown() then dirty = true; return end
    dirty = false
    local d = DB()
    local poles, lures = Scan()
    if not d.pole or Count(d.pole) == 0 and d.pole ~= MainHand() then d.pole = poles[1] end
    if not d.lure or Count(d.lure) == 0 then d.lure = lures[1] end
    Layout(poleRow, poleBtns, poles, "pole", d.pole)
    Layout(lureRow, lureBtns, lures, "lure", d.lure)
    frame:SetWidth(math.max(300, 86 + math.max(#poles, #lures) * (ICON + 8)))
    poleRow.none:SetShown(#poles == 0)
    lureRow.none:SetShown(#lures == 0)

    -- 한 단추 = 낚싯대 → 미끼 → 던지기
    local poleOn = IsPole(MainHand())
    local left = LureLeft()
    if not poleOn and d.pole then
        goBtn:SetText("낚싯대 끼기"); SetMacro(goBtn, "/equipslot 16 item:" .. d.pole)
    elseif poleOn and not left and d.lure and Count(d.lure) > 0 then
        goBtn:SetText("미끼 바르기"); SetMacro(goBtn, "/use item:" .. d.lure .. "\n/use 16")
    elseif poleOn then
        -- 한 키가 켜져 있으면 그 키도 같이 보여 준다(단추를 안 눌러도 키 하나로 던지기 · 낚기)
        local fdb = FishingHelperDB
        local k = fdb and fdb.oneKeyOn and type(fdb.oneKey) == "string" and fdb.oneKey ~= ""
            and ST.Fishing and ST.Fishing.KeyLabel and ST.Fishing.KeyLabel(fdb.oneKey:upper())
        goBtn:SetText(k and ("던지기 · 낚기 = [" .. k .. "]") or "던지기"); SetMacro(goBtn, "/cast " .. FISHING_NAME)
    else
        goBtn:SetText("낚싯대 없음"); SetMacro(goBtn, nil)
    end
    local w = me and me.weapons
    if w and w[1] and poleOn then
        local t = "/equipslot 16 item:" .. w[1]
        if w[2] then t = t .. "\n/equipslot 17 item:" .. w[2] end
        SetMacro(backBtn, t); backBtn:Enable()
    else
        SetMacro(backBtn, nil); backBtn:Disable()
    end
    M.Tick()
end

function M.Tick()
    if not frame or not frame:IsShown() then return end
    ShowSkill()
    local left = IsPole(MainHand()) and LureLeft()
    if left then
        lureText:SetText(("미끼 %d:%02d 남음"):format(math.floor(left / 60), math.floor(left % 60)))
        lureText:SetTextColor(left < 60 and 1 or 0.6, left < 60 and 0.5 or 0.9, left < 60 and 0.3 or 0.6)
    elseif IsPole(MainHand()) then
        lureText:SetText("미끼 없음"); lureText:SetTextColor(1, 0.6, 0.3)
    else
        lureText:SetText("낚싯대를 끼면 미끼를 바를 수 있음"); lureText:SetTextColor(0.6, 0.6, 0.6)
    end
end

-------------------------------------------------------------------------------
-- 창
-------------------------------------------------------------------------------
local function Row(parent, y, label, empty)
    local r = CreateFrame("Frame", nil, parent)
    r:SetPoint("TOPLEFT", 12, y)
    r:SetPoint("RIGHT", -12, 0)
    r:SetHeight(ICON + 14)
    local t = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("LEFT", 0, 0)
    t:SetText(label)
    ST.SkinIt("Font", t)
    r.none = r:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    r.none:SetPoint("LEFT", 62, 0)
    r.none:SetText(empty)
    return r
end

local function Build()
    frame = CreateFrame("Frame", "SouledgeFishPanel", UIParent, "BackdropTemplate")
    frame:SetSize(300, 206)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        DB().panelPos = { x, y }
    end)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        frame:SetBackdropColor(0.05, 0.06, 0.08, 0.92)
        frame:SetBackdropBorderColor(1, 1, 1, 0.12)
    end
    ST.SkinIt("Panel", frame)
    local p = DB().panelPos
    if p then frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p[1], p[2]) else frame:SetPoint("CENTER", UIParent, "CENTER", 360, 60) end

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("낚시")
    ST.SkinIt("Font", title)
    skillText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    skillText:SetPoint("LEFT", title, "RIGHT", 10, -1)
    ST.SkinIt("Font", skillText)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() M.Toggle(false) end)
    ST.SkinIt("CloseButton", close)

    poleRow = Row(frame, -36, "낚싯대", "가방에 낚싯대 없음")
    lureRow = Row(frame, -36 - (ICON + 18), "미끼", "가방에 미끼 없음")
    lureText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lureText:SetPoint("TOPLEFT", 12, -36 - 2 * (ICON + 18) + 2)
    ST.SkinIt("Font", lureText)

    goBtn = CreateFrame("Button", "SouledgeFishGo", frame, "SecureActionButtonTemplate, UIPanelButtonTemplate")
    goBtn:SetSize(150, 26)
    goBtn:SetPoint("BOTTOMLEFT", 12, 12)
    goBtn:RegisterForClicks("AnyUp")
    goBtn:SetAttribute("useOnKeyDown", false)
    goBtn:HookScript("OnClick", function() C_Timer.After(0.6, M.Refresh) end)
    ST.SkinIt("Button", goBtn)
    backBtn = CreateFrame("Button", "SouledgeFishBack", frame, "SecureActionButtonTemplate, UIPanelButtonTemplate")
    backBtn:SetSize(118, 26)
    backBtn:SetPoint("LEFT", goBtn, "RIGHT", 8, 0)
    backBtn:SetText("원래 무기로")
    backBtn:RegisterForClicks("AnyUp")
    backBtn:SetAttribute("useOnKeyDown", false)
    ST.SkinIt("Button", backBtn)

    frame:SetScript("OnShow", M.Refresh)
    local acc = 0
    frame:SetScript("OnUpdate", function(_, e) acc = acc + e; if acc >= 1 then acc = 0; M.Tick() end end)
    frame:Hide()
end

function M.Toggle(show)
    if InCombatLockdown() then ST.Say("fish", "전투 중에는 낚시 창을 열고 닫을 수 없습니다"); return end
    if not frame then Build() end
    if show == nil then show = not frame:IsShown() end
    if show then frame:Show() else frame:Hide() end
end

SLASH_SOULEDGEFISHPANEL1 = "/낚시"
SLASH_SOULEDGEFISHPANEL2 = "/fishui"
SlashCmdList.SOULEDGEFISHPANEL = function() M.Toggle() end

ST.OnReady("낚시 창", function()
    FishingHelperDB = FishingHelperDB or {}
    db = FishingHelperDB
    if db.autoPanel == nil then db.autoPanel = true end
    db.chars = db.chars or {}
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    ev:RegisterEvent("BAG_UPDATE_DELAYED")
    ev:RegisterEvent("UNIT_INVENTORY_CHANGED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event, a)
        if event == "PLAYER_LOGIN" then
            local key, old = ST.CharKey() -- 12-17 이름 + 성(전엔 성만 다른 캐릭터가 무기 기억을 같이 씀 → 그 줄은 버림)
            if old ~= key then db.chars[old] = nil end
            db.chars[key] = db.chars[key] or {}
            me = db.chars[key]
            RememberWeapons()
            if db.autoPanel and IsPole(MainHand()) then C_Timer.After(2, function() if not InCombatLockdown() then M.Toggle(true) end end) end
            return
        end
        if event == "PLAYER_EQUIPMENT_CHANGED" then
            if a == 16 or a == 17 then
                RememberWeapons()
                if db.autoPanel and not InCombatLockdown() then
                    if IsPole(MainHand()) then M.Toggle(true) elseif frame and frame:IsShown() then M.Toggle(false) end
                end
            end
        elseif event == "UNIT_INVENTORY_CHANGED" and a ~= "player" then
            return
        elseif event == "PLAYER_REGEN_ENABLED" then
            if not dirty then return end
        end
        if frame and frame:IsShown() then C_Timer.After(0.2, function() pcall(M.Refresh) end) end
    end)
end)
