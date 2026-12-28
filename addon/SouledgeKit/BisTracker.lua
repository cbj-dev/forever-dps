-- 비스 트래커 — /st 비스
--   전 직업 28 특성 가이드(와우헤드 포에버 · 12-09 전 직업 확장)의 부위별 순위(BiS → 2순위 → 3순위 → 기타)를 보여 주고,
--   창의 탭 = 이 캐릭터 직업의 특성만 · 처음 켜짐 = 지금 특성(특성 점수가 가장 많은 쪽) 하나 · 특성을 바꾸면 따라감(손으로 체크하면 그 값)
--   지금 낀 것 · 가방·은행에 있는 것 · 다음 목표(지금 것보다 높은 순위 중 아직 없는 첫 번째)를 표시한다.
--   얻는 곳 = 종류 아이콘(던전 입구 · 퀘스트 · 전문기술 · 주화 · 평판 · 전장 · 필드) + 장소 + 네임드
--   아이템 툴팁에 한 줄 · 주사위·전리품 창에 비스 아이템이 뜨면 화면 알림 + 채팅 한 줄.
--   데이터 = BisData.lua
local _, ST = ...
local M = {}
ST.Bis = M

local SLOTS = {
    { "HEAD", "머리", { 1 } }, { "NECK", "목", { 2 } }, { "SHOULDER", "어깨", { 3 } }, { "BACK", "등", { 15 } },
    { "CHEST", "가슴", { 5 } }, { "WRIST", "손목", { 9 } }, { "HANDS", "손", { 10 } }, { "WAIST", "허리", { 6 } },
    { "LEGS", "다리", { 7 } }, { "FEET", "발", { 8 } }, { "RING", "반지", { 11, 12 } },
    { "TRINKET", "장신구", { 13, 14 } }, { "MAINHAND", "한손 무기", { 16 } }, { "OFFHAND", "보조장비", { 17 } },
    { "TWOHAND", "양손 무기", { 16 } }, { "WEAPON", "무기", { 16 } }, { "ONEHAND", "한손 무기", { 16, 17 } },
    { "RANGED", "원거리 무기", { 18 } }, { "IDOL", "우상", { 18 } }, { "LIBRAM", "성서", { 18 } }, { "TOTEM", "성물", { 18 } },
}
local SLOT_DEF = {}
for _, s in ipairs(SLOTS) do SLOT_DEF[s[1]] = s end
local TIER_NAME = { "BiS", "2순위", "3순위", "기타" }
local TIER_RGB = { { 1, 0.5, 0 }, { 0.64, 0.21, 0.93 }, { 0.2, 0.55, 1 }, { 0.6, 0.6, 0.6 } }
-- 특성 = 데이터에 있는 것(BisData.lua 가 먼저 읽힌다) · 켜고 끄기 = 창의 탭 체크(캐릭터마다)
-- SPECS = 이 캐릭터 직업의 특성(특성 창 순서) · 접속 때 채운다(OnReady) · 데이터 = BisData.lua(ST.BisOrder)
local SPECS = {}
local SHORT = setmetatable({}, { __index = function(_, k) local d = ST.BisData and ST.BisData[k]; return d and d.title or tostring(k) end })
local SPEC_ICON = setmetatable({}, { __index = function(_, k) local d = ST.BisData and ST.BisData[k]; return d and d.icon or "Interface\\Icons\\INV_Misc_QuestionMark" end })
local GREEN, YELLOW, ORANGE, GREY = { 0.2, 0.9, 0.3 }, { 1, 0.82, 0 }, { 1, 0.55, 0.2 }, { 0.62, 0.62, 0.62 }

local db, frame

local function MyClass() local _, c = UnitClass("player"); return c end
-- 이 캐릭터 직업의 특성인가(아니면 착용 비교·업그레이드 판정을 안 한다)
local function OwnSpec(spec) return ST.BisData[spec].class == MyClass() end
-- 12-17 이름 + 성(ST.CharKey) · 처음 한 번 = 옛 열쇠(앞 이름) 설정을 이어받는다
local function CharKey()
    local key, old = ST.CharKey()
    local t = db and db.specOn
    if t and old ~= key and t[key] == nil and type(t[old]) == "table" then t[key] = CopyTable(t[old]) end
    return key
end
local curSpec -- 지금 특성(특성 점수가 가장 많은 쪽) · 특성을 바꾸면 다시 잼
local function SpecOn(spec)
    local t = db and db.specOn and db.specOn[CharKey()]
    if t and t[spec] ~= nil then return t[spec] end
    return spec == curSpec -- 처음(손으로 안 건드림) = 지금 특성 하나만 · 특성을 바꾸면 따라감(12-09)
end
-- 켜 둔 특성만(툴팁 · 드랍 알림 · 던전 도감 표시)
local function Active()
    local out = {}
    for _, spec in ipairs(SPECS) do if SpecOn(spec) then out[#out + 1] = spec end end
    return out
end
local function ClassName(spec)
    local c = ST.BisData[spec].class
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c]) or c
end
local function Zero(v) local t = {} for _, spec in ipairs(SPECS) do t[spec] = v end return t end

local function Hex(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
local function TierText(t, tag)
    return Hex(TIER_RGB[t]) .. TIER_NAME[t] .. "|r" .. ((tag and tag ~= "") and ("|cff9d9d9d " .. tag .. "|r") or "")
end
local function Accent()
    if EllesmereUI and EllesmereUI.GetAccentColor then
        local ok, r, g, b = pcall(EllesmereUI.GetAccentColor)
        if ok and r then return r, g, b end
    end
    return 0.05, 0.82, 0.61
end
local function FileIcon(f, size) return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t"):format(f, size or 14, size or 14) end

-------------------------------------------------------------------------------
-- 얻는 곳 — { 종류, ... } → 아이콘 + 큰 글(장소·이름) + 작은 글(네임드·조건)
-------------------------------------------------------------------------------
local CURRENCY = 3469 -- 가시덤불 골짜기 픽스 시직스가 받는 주화
local PROF_ICON = {
    ["가죽세공"] = "Interface\\Icons\\Trade_LeatherWorking", ["재봉술"] = "Interface\\Icons\\Trade_Tailoring",
    ["마법부여"] = "Interface\\Icons\\Trade_Engraving", ["기계공학"] = "Interface\\Icons\\Trade_Engineering",
    ["대장기술"] = "Interface\\Icons\\Trade_BlackSmithing",
}
local PROF_RECIPE = { ["가죽세공"] = "도안", ["재봉술"] = "도안", ["마법부여"] = "주문식", ["기계공학"] = "설계도", ["대장기술"] = "설계도" }
local BG_ICON = { ["알터랙 계곡"] = "Interface\\Icons\\Achievement_BG_winAV", ["전쟁노래 협곡"] = "Interface\\Icons\\Achievement_BG_winWSG" }

local function HasAtlas(a) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(a) ~= nil end

local currencyName, currencyIcon
local function Currency()
    if not currencyName and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, CURRENCY)
        if ok and info and info.name and info.name ~= "" then currencyName, currencyIcon = info.name, info.iconFileID end
    end
    return currencyName or "주화", currencyIcon or "Interface\\Icons\\INV_Misc_Coin_01"
end

-- 돌려줌 = atlas 또는 file, 큰 글, 작은 글
local function Source(s)
    if type(s) ~= "table" then return nil, "Interface\\Icons\\INV_Misc_QuestionMark", tostring(s or ""), nil end
    local k = s[1]
    if k == "d" then
        return HasAtlas("Dungeon") and "Dungeon", "Interface\\Icons\\Achievement_Dungeon_ClassicDungeonMaster",
            s[2] .. (s[3] and (" " .. s[3]) or ""), s[4]
    elseif k == "q" then
        local name = s[2]:find("퀘스트") and s[2] or ("「" .. s[2] .. "」")
        return HasAtlas("QuestNormal") and "QuestNormal", "Interface\\GossipFrame\\AvailableQuestIcon", name, s[3]
    elseif k == "c" then
        return nil, PROF_ICON[s[2]] or "Interface\\Icons\\INV_Misc_Note_01", s[2], (PROF_RECIPE[s[2]] or "제작법") .. " 배워서 제작"
    elseif k == "v" then
        local cname, cicon = Currency()
        local sub = {}
        if s[3] then sub[#sub + 1] = cname .. " " .. s[3] end
        if s[4] then sub[#sub + 1] = s[4] end
        if s[5] then sub[#sub + 1] = s[5] end
        return nil, cicon, s[2], table.concat(sub, " · ")
    elseif k == "r" then
        return nil, "Interface\\Icons\\Achievement_Reputation_08", s[2], s[3] and (s[3] .. " 평판") or nil
    elseif k == "p" then
        return nil, BG_ICON[s[2]] or "Interface\\Icons\\INV_BannerPVP_02", s[2], s[3]
    elseif k == "w" then
        return nil, "Interface\\Icons\\INV_Misc_Map_01", "필드 드랍", "아무 몹 · 경매장에도 나옴"
    elseif k == "z" then
        return nil, "Interface\\Icons\\INV_Misc_Map_01", s[2], s[3]
    elseif k == "e" then
        return nil, "Interface\\Icons\\INV_Misc_Ticket_Darkmoon_01", s[2], s[3]
    end
    return nil, "Interface\\Icons\\INV_Misc_QuestionMark", "가이드에 출처 없음", nil
end

local function SetSrcIcon(tex, s)
    local atlas, file = Source(s)
    if atlas and pcall(tex.SetAtlas, tex, atlas) then tex:SetTexCoord(0, 1, 0, 1) return end
    tex:SetTexture(file); tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function SourceMarkup(s, size)
    local atlas, file, main, sub = Source(s)
    local icon = atlas and ("|A:%s:%d:%d|a"):format(atlas, size or 14, size or 14) or FileIcon(file, size)
    return icon .. " " .. main .. (sub and sub ~= "" and ("|cff8a8a8a  " .. sub .. "|r") or ""), main, sub
end

-------------------------------------------------------------------------------
-- 판정
-------------------------------------------------------------------------------
local function Info(id)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, link, quality, _, _, _, _, _, _, icon = getInfo(id)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    if not icon and C_Item and C_Item.GetItemIconByID then icon = C_Item.GetItemIconByID(id) end
    return name, link, quality, icon
end

-- 가진 곳: "착용" · "가방" · "은행" · nil
local function Where(id, equippedSet)
    if equippedSet[id] then return "착용" end
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    if (count(id, false) or 0) > 0 then return "가방" end
    if (count(id, true) or 0) > 0 then return "은행" end
end

local function Equipped()
    local set, bySlot = {}, {}
    for inv = 1, 19 do
        local id = GetInventoryItemID("player", inv)
        if id then set[id] = true; bySlot[inv] = id end
    end
    return set, bySlot
end

-- 한 부위: 낀 것들의 목록 위치 · 기준(반지·장신구 = 두 칸 중 약한 쪽 · 목록 밖/빈칸 = 맨 아래)
local function Judge(list, invSlots, bySlot)
    local pos = {}
    for i, e in ipairs(list) do pos[e[3]] = pos[e[3]] or i end
    local worn, floorAt = {}, 0
    for _, inv in ipairs(invSlots) do
        local id = bySlot[inv]
        local at = id and pos[id] or nil
        worn[#worn + 1] = { id = id, at = at }
        local a = at or (#list + 1)
        if a > floorAt then floorAt = a end
    end
    return worn, floorAt, pos
end

-- 아이템 하나가 두 특성 목록에서 어떤 자리인지 + 지금 것보다 나은지
--   돌려줌 = { { spec, slotKey, tier, tag, verdict("업그레이드"|"이미 있음"|"낮음"), nowTier, src }, ... }
function M.Evaluate(itemID)
    local out = {}
    if not (ST.BisData and itemID) then return out end
    local set, bySlot = Equipped()
    for _, spec in ipairs(Active()) do
        local data = ST.BisData[spec]
        local own = OwnSpec(spec)
        for _, s in ipairs(SLOTS) do
            local list = data[s[1]]
            if list then
                local _, floorAt, pos = Judge(list, s[3], own and bySlot or {})
                local at = pos[itemID]
                if at then
                    local verdict
                    if Where(itemID, set) then verdict = "이미 있음"
                    elseif not own then verdict = "다른 직업"; floorAt = #list + 1
                    elseif at < floorAt then verdict = "업그레이드"
                    else verdict = "낮음" end
                    local nowTier
                    if floorAt <= #list then nowTier = list[floorAt][1] end
                    out[#out + 1] = { spec, s[1], list[at][1], list[at][2], verdict, nowTier, list[at][5] }
                end
            end
        end
    end
    return out
end

-- 한 줄의 두 쪽: 왼쪽 = [특성 아이콘] 회드 머리 BiS · 오른쪽 = 판정
local function HitLeft(e)
    return FileIcon(SPEC_ICON[e[1]], 13) .. " " .. SHORT[e[1]] .. " " .. SLOT_DEF[e[2]][2] .. "  " .. TierText(e[3], e[4])
end
local function HitRight(e)
    if e[5] == "업그레이드" then
        return Hex(GREEN) .. "업그레이드|r|cff8a8a8a  지금 " .. (e[6] and TIER_NAME[e[6]] or "목록 밖") .. "|r"
    elseif e[5] == "이미 있음" then return "|cffc8c8c8보유 중|r"
    elseif e[5] == "다른 직업" then return "|cff8a8a8a" .. ClassName(e[1]) .. " 캐릭터용|r"
    else return "|cff8a8a8a지금 것이 더 좋음|r" end
end

-------------------------------------------------------------------------------
-- 창 — 머리(제목·특성 탭) / 요약 카드 3 / 칸 이름 줄 / 부위별 묶음(띠 + 아이템 줄)
-------------------------------------------------------------------------------
local W, H = 860, 660
local COL_TIER, COL_ICON, COL_NAME, COL_STATE, COL_SRC = 12, 92, 116, 384, 492
local HEAD_H, ITEM_H = 28, 24
local rows, content, scroll, tabs, tiles, hideLow

local function NewFS(parent, template, size)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    fs:SetWordWrap(false)
    ST.SkinIt("Font", fs)
    if size then local f, _, fl = fs:GetFont(); if f then fs:SetFont(f, size, fl) end end
    return fs
end

-- 칩(옅은 색 바탕 + 같은 색 글)
local function Chip(row, tex, fs, x, text, c)
    if not text or text == "" then tex:Hide(); fs:Hide() return end
    fs:ClearAllPoints(); fs:SetPoint("LEFT", row, "LEFT", x + 6, 0)
    fs:SetWidth(0); fs:SetText(text); fs:SetTextColor(c[1], c[2], c[3]); fs:Show()
    local w = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or fs:GetStringWidth() or 30
    tex:ClearAllPoints(); tex:SetPoint("LEFT", row, "LEFT", x, 0); tex:SetSize(w + 12, 16)
    tex:SetColorTexture(c[1], c[2], c[3], 0.16); tex:Show()
end

local function RowAt(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, content)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bar = r:CreateTexture(nil, "BORDER")
    r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(2)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.05)
    r.tierBg = r:CreateTexture(nil, "BORDER")
    r.stateBg = r:CreateTexture(nil, "BORDER")
    r.iconBorder = r:CreateTexture(nil, "ARTWORK", nil, 1)
    r.iconBorder:SetColorTexture(0, 0, 0, 1)
    r.icon = r:CreateTexture(nil, "ARTWORK", nil, 2)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.srcIcon = r:CreateTexture(nil, "ARTWORK")
    r.tier = NewFS(r); r.tier:SetJustifyH("LEFT")
    r.name = NewFS(r); r.name:SetJustifyH("LEFT")
    r.state = NewFS(r); r.state:SetJustifyH("LEFT")
    r.src = NewFS(r); r.src:SetJustifyH("LEFT")
    r:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID) then GameTooltip:Hide() return end
        if self.srcData then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine((SourceMarkup(self.srcData, 16)), 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        if self.itemID and IsModifiedClick("CHATLINK") then
            local _, link = Info(self.itemID)
            if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
        end
    end)
    rows[i] = r
    return r
end

local function PlaceRow(r, y, h)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    r:SetHeight(h)
end

local function HeadRow(i, y, label, status)
    local r = RowAt(i)
    PlaceRow(r, y, HEAD_H)
    local ar, ag, ab = Accent()
    r.bg:SetColorTexture(ar, ag, ab, 0.10); r.bar:SetColorTexture(ar, ag, ab, 0.9); r.bar:Show()
    r.icon:Hide(); r.iconBorder:Hide(); r.tier:Hide(); r.src:Hide(); r.srcIcon:Hide(); r.tierBg:Hide(); r.stateBg:Hide()
    r.name:ClearAllPoints(); r.name:SetPoint("LEFT", 12, 0); r.name:SetWidth(200)
    r.name:SetText("|cffffd200" .. label .. "|r")
    r.state:ClearAllPoints(); r.state:SetPoint("RIGHT", -10, 0); r.state:SetWidth(420); r.state:SetJustifyH("RIGHT")
    r.state:SetText(status); r.state:SetTextColor(1, 1, 1); r.state:Show()
    r.itemID, r.srcData = nil, nil
    r:Show()
    return HEAD_H
end

local function ItemRow(i, y, odd, a)
    local r = RowAt(i)
    PlaceRow(r, y, ITEM_H)
    r.bg:SetColorTexture(1, 1, 1, odd and 0.025 or 0); r.bar:Hide()
    Chip(r, r.tierBg, r.tier, COL_TIER, a.tierText, a.tierColor)
    r.icon:Show(); r.iconBorder:Show(); r.src:Show(); r.srcIcon:Show()
    r.iconBorder:ClearAllPoints(); r.iconBorder:SetPoint("LEFT", COL_ICON, 0); r.iconBorder:SetSize(20, 20)
    r.icon:ClearAllPoints(); r.icon:SetPoint("CENTER", r.iconBorder); r.icon:SetSize(18, 18)
    r.name:ClearAllPoints(); r.name:SetPoint("LEFT", COL_NAME, 0); r.name:SetWidth(COL_STATE - COL_NAME - 8)
    r.state:SetJustifyH("LEFT")
    Chip(r, r.stateBg, r.state, COL_STATE, a.state, a.stateColor or GREY)
    r.srcIcon:ClearAllPoints(); r.srcIcon:SetPoint("LEFT", COL_SRC, 0); r.srcIcon:SetSize(15, 15)
    SetSrcIcon(r.srcIcon, a.srcData)
    r.src:ClearAllPoints(); r.src:SetPoint("LEFT", COL_SRC + 20, 0); r.src:SetPoint("RIGHT", r, "RIGHT", -8, 0)
    local _, _, main, sub = Source(a.srcData)
    r.src:SetText((a.dim and "|cff8a8a8a" or "|cffe6e6e6") .. main .. "|r" .. (sub and sub ~= "" and ("|cff7a7a7a  " .. sub .. "|r") or ""))
    r.icon:SetTexture(a.icon or 134400)
    r.icon:SetDesaturated(a.dim and true or false); r.icon:SetAlpha(a.dim and 0.6 or 1)
    r.srcIcon:SetAlpha(a.dim and 0.5 or 1)
    r.name:SetText(a.name)
    r.itemID, r.srcData = a.id, a.srcData
    r:Show()
    return ITEM_H
end

local function Refresh()
    if not (frame and frame:IsShown()) then return end
    local data = ST.BisData and ST.BisData[db.spec]
    if not data then return end
    local ar, ag, ab = Accent()
    for _, t in ipairs(tabs) do
        local on = t.spec == db.spec
        local c = on and 1 or (SpecOn(t.spec) and 0.62 or 0.38)
        t.text:SetTextColor(c, c, c)
        t.line:SetColorTexture(ar, ag, ab, 1); t.line:SetShown(on)
        t.check:SetChecked(SpecOn(t.spec))
    end
    hideLow:SetChecked(db.hideLow and true or false)

    local set, bySlot = Equipped()
    local own = OwnSpec(db.spec)
    if not own then bySlot = {} end -- 다른 직업 = 착용 비교 없이 목록과 가방·은행만
    local n, y, upgrades, wearReady, done, total = 0, 0, 0, 0, 0, 0
    for _, s in ipairs(SLOTS) do
        local key, label, inv = s[1], s[2], s[3]
        local list = data[key] or {}
        if #list > 0 then
            total = total + 1
            local worn, floorAt = Judge(list, inv, bySlot)
            local parts, allBis = {}, true
            for _, w in ipairs(worn) do
                if not (w.at and list[w.at][1] == 1) then allBis = false end
                if not w.id then parts[#parts + 1] = "|cff707070빈칸|r"
                elseif w.at then parts[#parts + 1] = TierText(list[w.at][1])
                else parts[#parts + 1] = "|cff707070목록 밖|r" end
            end
            if allBis then done = done + 1 end
            n = n + 1
            y = y + HeadRow(n, y, label .. (#inv > 1 and " |cff9d9d9d· 2칸|r" or ""),
                own and ((allBis and (Hex(GREEN) .. "완성|r   ") or "") .. "|cff9d9d9d지금 착용|r  " .. table.concat(parts, "  "))
                    or ("|cff6a6a6a" .. ClassName(db.spec) .. " 목록 · 착용 비교 없음|r"))
            local targetSet, odd = false, false
            for i, e in ipairs(list) do
                local tierN, tag, id, gname, src = e[1], e[2], e[3], e[4], e[5]
                local where = Where(id, set)
                local low = i > floorAt and where ~= "착용"
                if not (low and db.hideLow) then
                    local name, _, quality, icon = Info(id)
                    local state, stateColor
                    if where == "착용" then state, stateColor = "착용 중", GREEN
                    elseif where then
                        if i < floorAt then
                            wearReady = wearReady + 1
                            state, stateColor = where .. "에서 끼기", YELLOW
                        else state, stateColor = where .. "에 있음", GREY end
                    elseif own and i < floorAt and not targetSet then
                        state, stateColor = "다음 목표", ORANGE; targetSet = true; upgrades = upgrades + 1
                    end
                    local shown = name or gname
                    local color = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
                    if low then shown = "|cff6a6a6a" .. shown .. "|r"
                    elseif color and color.hex then shown = color.hex .. shown .. "|r" end
                    odd = not odd
                    n = n + 1
                    y = y + ItemRow(n, y, odd, {
                        id = id, icon = icon, dim = low, srcData = src, state = state, stateColor = stateColor, name = shown,
                        tierText = TIER_NAME[tierN] .. (tag ~= "" and (" " .. tag) or ""),
                        tierColor = low and GREY or TIER_RGB[tierN],
                    })
                end
            end
            y = y + 6
        end
    end
    for i = n + 1, #rows do rows[i]:Hide() end
    content:SetHeight(math.max(1, y))
    if own then
        tiles[1].value:SetText(upgrades .. "|cff9d9d9d 부위|r")
        tiles[2].value:SetText(wearReady .. "|cff9d9d9d 개|r")
        tiles[3].value:SetText(done .. "|cff9d9d9d / " .. total .. "|r")
    else
        for i = 1, 3 do tiles[i].value:SetText("|cff6a6a6a—|r") end
    end
end
M.Refresh = Refresh

local function Build()
    frame = CreateFrame("Frame", "SouledgeBisFrame", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true); frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, yy = self:GetPoint()
        db.pos = { p, rp, x, yy }
    end)
    if db.pos then frame:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
    else frame:SetPoint("CENTER") end
    if ST.skin then ST.SkinIt("Panel", frame)
    else
        frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        frame:SetBackdropColor(0.05, 0.05, 0.06, 0.96); frame:SetBackdropBorderColor(0, 0, 0, 1)
    end
    tinsert(UISpecialFrames, "SouledgeBisFrame")

    local title = NewFS(frame, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText("비스 트래커")

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    ST.SkinIt("CloseButton", close)

    -- 특성 탭(엘스미어 대화창 탭처럼 · 선택 = 흰 글자 + 강조색 밑줄)
    --   탭 왼쪽 체크 = 이 특성을 툴팁·드랍 알림·던전 도감에 보이기(캐릭터마다 · 처음 = 이 캐릭터 직업만)
    tabs = {}
    local x = 140
    for _, spec in ipairs(SPECS) do
        local t = CreateFrame("Button", nil, frame)
        t:SetSize(108, 26)
        t:SetPoint("TOPLEFT", x + 22, -10)
        t.text = NewFS(t, "GameFontNormal")
        t.text:SetPoint("CENTER")
        t.text:SetText(FileIcon(SPEC_ICON[spec], 16) .. " " .. ST.BisData[spec].title)
        t.line = t:CreateTexture(nil, "OVERLAY")
        t.line:SetPoint("BOTTOMLEFT", 8, 0); t.line:SetPoint("BOTTOMRIGHT", -8, 0); t.line:SetHeight(2)
        t.spec = spec
        t:SetScript("OnClick", function() db.spec = spec; Refresh(); if scroll then scroll:SetVerticalScroll(0) end end)
        local c = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        c:SetSize(20, 20)
        c:SetPoint("RIGHT", t, "LEFT", 0, 0)
        ST.SkinIt("Checkbox", c)
        c:SetScript("OnClick", function(self) M.SetSpecOn(spec, self:GetChecked() and true or false) end)
        c:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(ST.BisData[spec].title .. " 켜기")
            GameTooltip:AddLine("켜면 아이템 툴팁 · 드랍 알림 · 던전 도감에 이 특성 표시 (이 캐릭터만)", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() GameTooltip:Hide() end)
        t.check = c
        tabs[#tabs + 1] = t
        x = x + 136
    end

    -- 요약 카드 3(이름 + 큰 숫자)
    tiles = {}
    local TILE = { { "다음 목표", ORANGE }, { "가방·은행에서 낄 것", YELLOW }, { "BiS 완성 부위", GREEN } }
    for i, d in ipairs(TILE) do
        local t = CreateFrame("Frame", nil, frame)
        t:SetSize(180, 46)
        t:SetPoint("TOPLEFT", 16 + (i - 1) * 188, -46)
        local bg = t:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, 0.04)
        local bar = t:CreateTexture(nil, "BORDER"); bar:SetPoint("TOPLEFT"); bar:SetPoint("BOTTOMLEFT"); bar:SetWidth(2)
        bar:SetColorTexture(d[2][1], d[2][2], d[2][3], 0.9)
        t.label = NewFS(t, "GameFontDisableSmall"); t.label:SetPoint("TOPLEFT", 12, -7); t.label:SetText(d[1])
        t.value = NewFS(t, "GameFontNormalLarge"); t.value:SetPoint("BOTTOMLEFT", 12, 6)
        t.value:SetTextColor(d[2][1], d[2][2], d[2][3])
        tiles[i] = t
    end

    hideLow = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    hideLow:SetSize(22, 22)
    hideLow:SetPoint("TOPRIGHT", -170, -58)
    ST.SkinIt("Checkbox", hideLow)
    local hl = NewFS(frame, "GameFontHighlightSmall")
    hl:SetPoint("LEFT", hideLow, "RIGHT", 2, 0)
    hl:SetText("지금 것보다 낮은 것 숨기기")
    hideLow:SetScript("OnClick", function(self) db.hideLow = self:GetChecked() and true or false; Refresh() end)

    -- 칸 이름 줄
    local cols = CreateFrame("Frame", nil, frame)
    cols:SetPoint("TOPLEFT", 10, -102); cols:SetPoint("TOPRIGHT", -30, -102); cols:SetHeight(18)
    for _, c in ipairs({ { COL_TIER, "순위" }, { COL_NAME, "아이템" }, { COL_STATE, "상태" }, { COL_SRC, "얻는 곳" } }) do
        local fs = NewFS(cols, "GameFontDisableSmall")
        fs:SetPoint("LEFT", c[1] + 2, 0); fs:SetText(c[2])
    end
    local sep = cols:CreateTexture(nil, "ARTWORK")
    sep:SetPoint("BOTTOMLEFT"); sep:SetPoint("BOTTOMRIGHT"); sep:SetHeight(1); sep:SetColorTexture(1, 1, 1, 0.08)

    scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -124)
    scroll:SetPoint("BOTTOMRIGHT", -30, 30)
    if scroll.ScrollBar then ST.SkinIt("ScrollBar", scroll.ScrollBar) end
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - 40, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, w) content:SetWidth(w) end)
    rows = {}

    -- 아래 줄 = 아이콘 뜻 + 출처
    local legend = {}
    for _, k in ipairs({ { "d", "던전" }, { "q", "퀘스트" }, { "c", "제작" }, { "v", "상인" }, { "r", "평판" }, { "p", "전장" }, { "w", "필드" } }) do
        local sample = ({ d = { "d", "" }, q = { "q", "" }, c = { "c", "재봉술" }, v = { "v", "" }, r = { "r", "" },
            p = { "p", "알터랙 계곡" }, w = { "w" } })[k[1]]
        local atlas, file = Source(sample)
        legend[#legend + 1] = (atlas and ("|A:%s:12:12|a"):format(atlas) or FileIcon(file, 12)) .. " " .. k[2]
    end
    local hint = NewFS(frame, "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 16, 10); hint:SetPoint("RIGHT", -16, 0); hint:SetJustifyH("LEFT")
    hint:SetText(table.concat(legend, "   ") .. "      |cff6a6a6a시프트 클릭 = 채팅에 링크 · 와우헤드 포에버 1페이즈 가이드|r")

    local pending
    local function Soon()
        if pending or not frame:IsShown() then return end
        pending = true
        C_Timer.After(0.3, function() pending = false; pcall(Refresh) end)
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED",
        "PLAYERBANKSLOTS_CHANGED", "GET_ITEM_INFO_RECEIVED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", Soon)
    frame:SetScript("OnShow", function() pcall(Refresh) end)
end

-- 특성 점수가 많은 쪽으로 처음 고르기(1 조화 · 3 회복) · 냥꾼 = 야냥
local function GuessSpec()
    -- 특성 탭마다 점수 → 가장 많은 탭 = 그 탭 번호의 특성(같은 탭에 둘 = 야성(표범)·야성(곰) → 먼저 것)
    local best, bestPts = nil, -1
    if GetTalentTabInfo then
        for tab = 1, 3 do
            local ok, r = pcall(function() return { GetTalentTabInfo(tab) } end)
            if ok and r then
                local v = (type(r[1]) == "string") and r[3] or r[5] -- 옛 꼴 = 이름, 아이콘, 점수 · 새 꼴 = 번호, 이름, 설명, 아이콘, 점수
                v = (type(v) == "number" and not ST.Secret(v)) and v or 0
                if v > bestPts then best, bestPts = tab, v end
            end
        end
    end
    if bestPts <= 0 then best = nil end
    for _, spec in ipairs(SPECS) do
        if not best or ST.BisData[spec].tab == best then return spec end
    end
    return SPECS[1]
end

function M.Toggle()
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() else frame:Show() end
end

-------------------------------------------------------------------------------
-- 툴팁 — 특성마다 한 줄: [아이콘] 회드 머리 BiS          업그레이드  지금 3순위
-------------------------------------------------------------------------------
local inList = {} -- itemID → true
local function OnTooltip(tt, data)
    if not (db and db.tooltip) or not data then return end
    local id = data.id
    if type(id) ~= "number" or ST.Secret(id) or not inList[id] then return end
    local hits = M.Evaluate(id)
    if #hits == 0 then return end
    tt:AddLine(" ")
    for _, e in ipairs(hits) do tt:AddDoubleLine(HitLeft(e), HitRight(e), 1, 1, 1, 1, 1, 1) end
end

-------------------------------------------------------------------------------
-- 드랍 알림 — 주사위가 뜨거나(START_LOOT_ROLL) 전리품 창을 열 때(LOOT_OPENED) 비스 아이템이면
--   화면 알림(주사위가 끝나면 사라짐 · 클릭 = 닫기 · 마우스 = 툴팁) + 채팅 한 줄
-------------------------------------------------------------------------------
local alertAnchor, alerts = nil, {}
local AW = 400

local function ItemIDOf(link)
    if not link or ST.Secret(link) or type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

local function LayoutAlerts()
    local yy = 0
    for _, a in ipairs(alerts) do
        a:ClearAllPoints()
        a:SetPoint("TOP", alertAnchor, "TOP", 0, -yy)
        yy = yy + a:GetHeight() + 6
    end
end

local function RemoveAlert(a)
    for i, x in ipairs(alerts) do if x == a then table.remove(alerts, i) break end end
    a:Hide(); a.free = true
    LayoutAlerts()
end

local alertPool = {}
local function NewAlert()
    for _, a in ipairs(alertPool) do if a.free then a.free = false; return a end end
    local a = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
    a:SetWidth(AW)
    a:SetFrameStrata("DIALOG")
    a:RegisterForClicks("AnyUp")
    a:RegisterForDrag("LeftButton")
    if ST.skin then ST.SkinIt("Panel", a)
    else
        a:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        a:SetBackdropColor(0.06, 0.06, 0.06, 0.94); a:SetBackdropBorderColor(0, 0, 0, 1)
    end
    a.bar = a:CreateTexture(nil, "ARTWORK")
    a.bar:SetPoint("TOPLEFT", 1, -1); a.bar:SetPoint("BOTTOMLEFT", 1, 1); a.bar:SetWidth(3)
    a.iconBorder = a:CreateTexture(nil, "ARTWORK", nil, 1)
    a.iconBorder:SetPoint("TOPLEFT", 12, -10); a.iconBorder:SetSize(38, 38); a.iconBorder:SetColorTexture(0, 0, 0, 1)
    a.icon = a:CreateTexture(nil, "ARTWORK", nil, 2)
    a.icon:SetPoint("CENTER", a.iconBorder); a.icon:SetSize(36, 36); a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    a.head = NewFS(a, "GameFontNormalSmall"); a.head:SetPoint("TOPLEFT", 60, -9); a.head:SetJustifyH("LEFT")
    a.title = NewFS(a, "GameFontNormal"); a.title:SetPoint("TOPLEFT", 60, -23); a.title:SetPoint("RIGHT", -12, 0)
    a.title:SetJustifyH("LEFT")
    a.sep = a:CreateTexture(nil, "ARTWORK"); a.sep:SetHeight(1); a.sep:SetColorTexture(1, 1, 1, 0.08)
    a.sep:SetPoint("TOPLEFT", 60, -42); a.sep:SetPoint("TOPRIGHT", -12, -42)
    a.L, a.R = {}, {}
    a:SetScript("OnClick", function(self) RemoveAlert(self) end)
    a:SetScript("OnEnter", function(self)
        if not self.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
        GameTooltip:Show()
    end)
    a:SetScript("OnLeave", function() GameTooltip:Hide() end)
    a:SetScript("OnDragStart", function() alertAnchor:StartMoving() end)
    a:SetScript("OnDragStop", function()
        alertAnchor:StopMovingOrSizing()
        local p, _, rp, x, yy = alertAnchor:GetPoint()
        db.alertPos = { p, rp, x, yy }
    end)
    alertPool[#alertPool + 1] = a
    return a
end

local function ShowAlert(link, hits, rollID, how)
    if not alertAnchor then
        alertAnchor = CreateFrame("Frame", nil, UIParent)
        alertAnchor:SetSize(AW, 1)
        alertAnchor:SetMovable(true); alertAnchor:SetClampedToScreen(true)
        local p = db.alertPos
        if p then alertAnchor:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        else alertAnchor:SetPoint("CENTER", UIParent, "CENTER", 0, 220) end
    end
    local up = false
    for _, e in ipairs(hits) do if e[5] == "업그레이드" then up = true end end
    local a = NewAlert()
    a.link, a.rollID = link, rollID
    local _, _, _, icon = Info(ItemIDOf(link))
    a.icon:SetTexture(icon or 134400)
    if up then a.bar:SetColorTexture(GREEN[1], GREEN[2], GREEN[3], 1)
    else a.bar:SetColorTexture(TIER_RGB[1][1], TIER_RGB[1][2], TIER_RGB[1][3], 1) end
    a.head:SetText((up and (Hex(GREEN) .. "비스 업그레이드|r") or "|cffff8000비스 목록|r") .. "|cff8a8a8a  ·  " .. how .. "|r")
    a.title:SetText(link)
    -- 특성마다 한 줄(왼쪽 = 특성·부위·순위 · 오른쪽 = 판정)
    for _, fs in ipairs(a.L) do fs:Hide() end
    for _, fs in ipairs(a.R) do fs:Hide() end
    local yy = -50
    for i, e in ipairs(hits) do
        a.L[i] = a.L[i] or NewFS(a, "GameFontHighlightSmall")
        a.R[i] = a.R[i] or NewFS(a, "GameFontHighlightSmall")
        local L, R = a.L[i], a.R[i]
        L:ClearAllPoints(); L:SetPoint("TOPLEFT", 60, yy); L:SetJustifyH("LEFT"); L:SetText(HitLeft(e)); L:Show()
        R:ClearAllPoints(); R:SetPoint("TOPRIGHT", -12, yy); R:SetJustifyH("RIGHT"); R:SetText(HitRight(e)); R:Show()
        yy = yy - 17
    end
    a:SetHeight(math.max(60, -yy + 6))
    table.insert(alerts, 1, a)
    while #alerts > 4 do RemoveAlert(alerts[#alerts]) end
    a:Show()
    LayoutAlerts()
    -- 주사위 알림은 주사위가 끝나면 · 그 밖은 20초 뒤
    if not rollID then C_Timer.After(20, function() if not a.free and a.link == link then RemoveAlert(a) end end) end
    if up and db.alertSound and SOUNDKIT then
        PlaySound(SOUNDKIT.UI_EPICLOOT_TOAST or SOUNDKIT.RAID_WARNING or 8959, "Master")
    end
    -- 채팅 한 줄(내 화면에만)
    local txt = {}
    for _, e in ipairs(hits) do
        txt[#txt + 1] = SHORT[e[1]] .. " " .. SLOT_DEF[e[2]][2] .. " " .. TierText(e[3], e[4]) .. " " .. HitRight(e)
    end
    ST.Say("st", "|cffff8000비스|r " .. link .. "  " .. table.concat(txt, "|cff6a6a6a  /  |r"))
end

local function CheckLink(link, rollID, how)
    local id = ItemIDOf(link)
    if not id or not inList[id] then return end
    local hits = M.Evaluate(id)
    if #hits == 0 then return end
    if db.alertOnlyUpgrade then
        local any = false
        for _, e in ipairs(hits) do if e[5] == "업그레이드" then any = true end end
        if not any then return end
    end
    ShowAlert(link, hits, rollID, how)
end

local function OnLootEvent(event, a1)
    if not db.alert then return end
    if event == "START_LOOT_ROLL" then
        local link = GetLootRollItemLink and GetLootRollItemLink(a1)
        CheckLink(link, a1, "주사위")
    elseif event == "CANCEL_LOOT_ROLL" then
        for _, a in ipairs(alerts) do if a.rollID == a1 then RemoveAlert(a) break end end
    elseif event == "LOOT_OPENED" then
        local seen = {}
        for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
            local link = GetLootSlotLink(slot)
            if link and not ST.Secret(link) and not seen[link] then seen[link] = true; CheckLink(link, nil, "전리품") end
        end
    end
end

-- /st 비스 시험 — 회드 머리 BiS 로 알림 한 번
function M.TestAlert()
    local _, link = Info(252561)
    link = link or "|cffa335ee|Hitem:252561::::::::60:::::|h[살아있는 왕관]|h|r"
    local hits = M.Evaluate(252561)
    if #hits == 0 then hits = { { curSpec or SPECS[1] or "resto", "HEAD", 1, "", "업그레이드", 3 } } end
    ShowAlert(link, hits, nil, "시험")
end

-------------------------------------------------------------------------------
-- 던전 저널 — 던전 목록·우두머리 목록에 「회드 2 · 조드 1」(그 우두머리가 주는 비스 목록 아이템 수)
--   업그레이드가 있으면 초록 · 마우스를 올리면 아이템 목록
--   맞추기 = 우두머리 이름(가이드의 네임드 이름 ↔ 저널 이름 · 띄어쓰기·괄호 무시)
-------------------------------------------------------------------------------
local bossMap
local function Norm(s)
    if type(s) ~= "string" or ST.Secret(s) then return "" end
    s = s:gsub("%b()", ""):gsub("·", ""):gsub("[%s%p]", "")
    return s:lower()
end
local function BuildBossMap()
    bossMap = {}
    for _, spec in ipairs(Active()) do
        for _, s in ipairs(SLOTS) do
            for _, e in ipairs(ST.BisData[spec][s[1]] or {}) do
                local src = e[5]
                if type(src) == "table" and src[1] == "d" and type(src[4]) == "string" then
                    for one in src[4]:gsub("%b()", ""):gmatch("[^·]+") do
                        local k = Norm(one)
                        if k ~= "" then
                            bossMap[k] = bossMap[k] or {}
                            table.insert(bossMap[k], { spec = spec, slot = s[1], e = e })
                        end
                    end
                end
            end
        end
    end
end
local function BossHits(name)
    if not bossMap then BuildBossMap() end
    local n = Norm(name)
    if n == "" then return nil end
    if bossMap[n] then return bossMap[n] end
    for k, v in pairs(bossMap) do
        if #k >= 6 and #n >= 6 and (n:find(k, 1, true) or k:find(n, 1, true)) then return v end
    end
end

local function EJBossName(b)
    if b.encounterID and EJ_GetEncounterInfo then
        local ok, name = pcall(EJ_GetEncounterInfo, b.encounterID)
        if ok and type(name) == "string" then return name end
    end
    if b.GetText then local t = b:GetText(); if t then return t end end
    if b.text and b.text.GetText then return b.text:GetText() end
end

local function EJOnEnter(self)
    local hits = self._stBis
    if not hits then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("비스 목록 아이템", 1, 0.5, 0)
    for _, h in ipairs(hits) do
        local id = h.e[3]
        local name, _, quality, icon = Info(id)
        local color = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
        local left = FileIcon(icon or 134400, 14) .. " " .. ((color and color.hex) or "|cffffffff") .. (name or h.e[4]) .. "|r"
        local hit
        for _, x in ipairs(M.Evaluate(id)) do if x[1] == h.spec and x[2] == h.slot then hit = x break end end
        local right = SHORT[h.spec] .. " " .. SLOT_DEF[h.slot][2] .. " " .. TierText(h.e[1], h.e[2])
            .. (hit and ("  " .. HitRight(hit)) or "")
        GameTooltip:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
    end
    GameTooltip:Show()
end

local function EJDecorate(b)
    if not (b and db and db.ejTag) then if b and b._stTag then b._stTag:Hide() end return end
    local hits = BossHits(EJBossName(b))
    b._stBis = hits
    if not b._stTag then
        b._stTag = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b._stTag:SetPoint("RIGHT", b, "RIGHT", -10, 0)
        b._stTag:SetJustifyH("RIGHT")
        b:HookScript("OnEnter", EJOnEnter)
        b:HookScript("OnLeave", function(self) if self._stBis then GameTooltip:Hide() end end)
    end
    if not hits then b._stTag:Hide() return end
    local cnt, up = Zero(0), Zero(false)
    for _, h in ipairs(hits) do
        cnt[h.spec] = cnt[h.spec] + 1
        for _, x in ipairs(M.Evaluate(h.e[3])) do
            if x[1] == h.spec and x[2] == h.slot and x[5] == "업그레이드" then up[h.spec] = true end
        end
    end
    local parts = {}
    for _, spec in ipairs(SPECS) do
        if cnt[spec] > 0 then
            parts[#parts + 1] = (up[spec] and Hex(GREEN) or "|cffd0d0d0") .. SHORT[spec] .. " " .. cnt[spec] .. "|r"
        end
    end
    b._stTag:SetText(table.concat(parts, "|cff6a6a6a · |r"))
    b._stTag:Show()
end

local function EJDecorateAll()
    local info = EncounterJournal and EncounterJournal.encounter and EncounterJournal.encounter.info
    local box = info and info.BossesScrollBox
    if box and box.ForEachFrame then
        box:ForEachFrame(function(b) pcall(EJDecorate, b) end)
    else
        for i = 1, 30 do
            local b = _G["EncounterJournalBossButton" .. i]
            if not b then break end
            if b:IsShown() then pcall(EJDecorate, b) end
        end
    end
end
-- 던전 목록 — 던전 그림 오른쪽 아래에 「회드 7 · 조드 4」(그 던전에서 나오는 비스 목록 아이템 수)
--   업그레이드가 있으면 초록 · 마우스 = 특성마다 「n개 · 업그레이드 n · BiS n」
--   맞추기 = 던전 이름(가이드 장소 ↔ 저널 이름) · 저널 이름에 구역(하층·상층·정문·후문·동쪽…)이 있으면 그 구역 것만
local WINGS = { "정문", "후문", "하층", "상층", "동쪽", "서쪽", "북쪽" }
local function InstanceItems(ejName)
    local n = Norm(ejName)
    if n == "" then return nil end
    local wing
    for _, w in ipairs(WINGS) do if n:find(w, 1, true) then wing = w end end
    local out, seen = {}, {}
    for _, spec in ipairs(Active()) do
        for _, s in ipairs(SLOTS) do
            for _, e in ipairs(ST.BisData[spec][s[1]] or {}) do
                local src = e[5]
                if type(src) == "table" and src[1] == "d" and type(src[2]) == "string" then
                    local place = Norm(src[2])
                    if #place >= 6 and n:find(place, 1, true) and (not wing or not src[3] or src[3] == wing) then
                        local key = spec .. ":" .. s[1] .. ":" .. e[3]
                        if not seen[key] then
                            seen[key] = true
                            out[#out + 1] = { spec = spec, slot = s[1], e = e }
                        end
                    end
                end
            end
        end
    end
    return #out > 0 and out or nil
end

local function Summ(hits)
    local sum = {}
    for _, spec in ipairs(SPECS) do sum[spec] = { n = 0, up = 0, bis = 0 } end
    for _, h in ipairs(hits) do
        local t = sum[h.spec]
        t.n = t.n + 1
        if h.e[1] == 1 then t.bis = t.bis + 1 end
        for _, x in ipairs(M.Evaluate(h.e[3])) do
            if x[1] == h.spec and x[2] == h.slot and x[5] == "업그레이드" then t.up = t.up + 1 break end
        end
    end
    return sum
end

local function InstOnEnter(self)
    local hits = self._stBisInst
    if not hits then return end
    local sum = Summ(hits)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("비스 목록 아이템", 1, 0.5, 0)
    for _, spec in ipairs(SPECS) do
        local t = sum[spec]
        if t.n > 0 then
            GameTooltip:AddDoubleLine(FileIcon(SPEC_ICON[spec], 13) .. " " .. SHORT[spec] .. "  " .. t.n .. "개",
                (t.up > 0 and (Hex(GREEN) .. "업그레이드 " .. t.up .. "|r") or "|cff8a8a8a업그레이드 없음|r")
                .. "|cff8a8a8a  ·  |r" .. Hex(TIER_RGB[1]) .. "BiS " .. t.bis .. "|r", 1, 1, 1, 1, 1, 1)
        end
    end
    GameTooltip:AddLine("우두머리별로는 던전을 열면 목록 오른쪽에", 0.55, 0.55, 0.55)
    GameTooltip:Show()
end

local function InstDecorate(b)
    if not (b and db and db.ejTag) then if b and b._stTag then b._stTag:Hide(); b._stTagBg:Hide() end return end
    local id, name = b.instanceID, nil
    if id and EJ_GetInstanceInfo then
        local ok, nm = pcall(EJ_GetInstanceInfo, id)
        if ok and type(nm) == "string" then name = nm end
    end
    if not name and b.name and b.name.GetText then name = b.name:GetText() end
    local hits = InstanceItems(name)
    b._stBisInst = hits
    if not b._stTag then
        b._stTagBg = b:CreateTexture(nil, "OVERLAY", nil, 6)
        b._stTagBg:SetColorTexture(0, 0, 0, 0.7)
        b._stTag = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b._stTag:SetDrawLayer("OVERLAY", 7)
        b._stTag:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -10, 10)
        b._stTagBg:SetPoint("TOPLEFT", b._stTag, "TOPLEFT", -5, 3)
        b._stTagBg:SetPoint("BOTTOMRIGHT", b._stTag, "BOTTOMRIGHT", 5, -3)
        b:HookScript("OnEnter", InstOnEnter)
        b:HookScript("OnLeave", function(self) if self._stBisInst then GameTooltip:Hide() end end)
    end
    if not hits then b._stTag:Hide(); b._stTagBg:Hide() return end
    local sum = Summ(hits)
    local parts = {}
    for _, spec in ipairs(SPECS) do
        local t = sum[spec]
        if t.n > 0 then
            parts[#parts + 1] = (t.up > 0 and Hex(GREEN) or "|cffd0d0d0") .. SHORT[spec] .. " " .. t.n .. "|r"
        end
    end
    b._stTag:SetText(table.concat(parts, "|cff6a6a6a · |r"))
    b._stTag:Show(); b._stTagBg:Show()
end

local function InstDecorateAll()
    local sel = EncounterJournal and EncounterJournal.instanceSelect
    local box = sel and sel.ScrollBox
    if box and box.ForEachFrame then
        box:ForEachFrame(function(b) pcall(InstDecorate, b) end)
    elseif sel and sel.scroll and sel.scroll.child then
        for i = 1, 60 do
            local b = sel.scroll.child["instance" .. i]
            if not b then break end
            if b:IsShown() then pcall(InstDecorate, b) end
        end
    end
end

local function EJSoon() C_Timer.After(0, function() pcall(EJDecorateAll); pcall(InstDecorateAll) end) end

local ejHooked
local function HookEJ()
    if ejHooked or not EncounterJournal then return end
    ejHooked = true
    if EncounterJournal_DisplayInstance then hooksecurefunc("EncounterJournal_DisplayInstance", EJSoon) end
    if EncounterJournal_DisplayEncounter then hooksecurefunc("EncounterJournal_DisplayEncounter", EJSoon) end
    local info = EncounterJournal.encounter and EncounterJournal.encounter.info
    local box = info and info.BossesScrollBox
    if box and box.RegisterCallback and ScrollBoxListMixin and ScrollBoxListMixin.Event then
        pcall(box.RegisterCallback, box, ScrollBoxListMixin.Event.OnDataRangeChanged, EJSoon, M)
    end
    if EncounterJournal_ListInstances then hooksecurefunc("EncounterJournal_ListInstances", EJSoon) end
    local sel = EncounterJournal.instanceSelect
    if sel and sel.ScrollBox and sel.ScrollBox.RegisterCallback and ScrollBoxListMixin and ScrollBoxListMixin.Event then
        pcall(sel.ScrollBox.RegisterCallback, sel.ScrollBox, ScrollBoxListMixin.Event.OnDataRangeChanged, EJSoon, M)
    end
    EncounterJournal:HookScript("OnShow", EJSoon)
    EJSoon()
end

-------------------------------------------------------------------------------
-- 던전 도감(ForeverDungeonJournal 애드온) — 던전 카드 · 우두머리 줄에 「회드 5 · 조드 3」
--   맞추기 = 아이템 번호(도감 데이터의 우두머리 전리품 · 퀘스트 보상 ↔ 비스 목록) · 이름 맞추기 없음
--   업그레이드가 있으면 초록 · 마우스 = 도감 툴팁 아래에 비스 줄
-------------------------------------------------------------------------------
local itemIndex -- itemID → { { spec, slot, e }, ... }
local function ItemIndex()
    if itemIndex then return itemIndex end
    itemIndex = {}
    for _, spec in ipairs(Active()) do
        for _, s in ipairs(SLOTS) do
            for _, e in ipairs(ST.BisData[spec][s[1]] or {}) do
                itemIndex[e[3]] = itemIndex[e[3]] or {}
                table.insert(itemIndex[e[3]], { spec = spec, slot = s[1], e = e })
            end
        end
    end
    return itemIndex
end

local function LootHits(lootLists, out, seen, via)
    local idx = ItemIndex()
    for _, list in ipairs(lootLists) do
        if type(list) == "table" then
            for _, it in ipairs(list) do
                local id = type(it) == "table" and tonumber(it[1])
                if id and idx[id] then
                    for _, h in ipairs(idx[id]) do
                        local key = h.spec .. ":" .. h.slot .. ":" .. id
                        if not seen[key] then
                            seen[key] = true
                            out[#out + 1] = { spec = h.spec, slot = h.slot, e = h.e, via = via }
                        end
                    end
                end
            end
        end
    end
end

local function FDJBossHits(boss)
    if type(boss) ~= "table" then return nil end
    local out, seen = {}, {}
    LootHits({ boss.loot }, out, seen, "drop")
    return #out > 0 and out or nil
end

local function FDJDungeonHits(d)
    if type(d) ~= "table" then return nil end
    local out, seen, lists, qlists = {}, {}, {}, {}
    for _, b in ipairs(d.bosses or {}) do if type(b) == "table" then lists[#lists + 1] = b.loot end end
    LootHits(lists, out, seen, "drop")
    for _, q in ipairs(d.quests or {}) do if type(q) == "table" then qlists[#qlists + 1] = q.rewardItems end end
    LootHits(qlists, out, seen, "quest")
    return #out > 0 and out or nil
end

local gearVer = 0
local function TagText(hits)
    local cnt, up = Zero(0), Zero(false)
    for _, h in ipairs(hits) do
        cnt[h.spec] = cnt[h.spec] + 1
        for _, x in ipairs(M.Evaluate(h.e[3])) do
            if x[1] == h.spec and x[2] == h.slot and x[5] == "업그레이드" then up[h.spec] = true break end
        end
    end
    local parts = {}
    for _, spec in ipairs(SPECS) do
        if cnt[spec] > 0 then
            parts[#parts + 1] = (up[spec] and Hex(GREEN) or "|cffd0d0d0") .. SHORT[spec] .. " " .. cnt[spec] .. "|r"
        end
    end
    return table.concat(parts, "|cff6a6a6a · |r")
end

local function AddHitLines(tt, hits, summary)
    tt:AddLine(" ")
    tt:AddLine("비스 목록 아이템", 1, 0.5, 0)
    if summary then
        for _, spec in ipairs(SPECS) do
            local n, up, bis, quest = 0, 0, 0, 0
            for _, h in ipairs(hits) do
                if h.spec == spec then
                    n = n + 1
                    if h.e[1] == 1 then bis = bis + 1 end
                    if h.via == "quest" then quest = quest + 1 end
                    for _, x in ipairs(M.Evaluate(h.e[3])) do
                        if x[1] == spec and x[2] == h.slot and x[5] == "업그레이드" then up = up + 1 break end
                    end
                end
            end
            if n > 0 then
                tt:AddDoubleLine(FileIcon(SPEC_ICON[spec], 13) .. " " .. SHORT[spec] .. "  " .. n .. "개"
                    .. (quest > 0 and ("|cff8a8a8a (퀘스트 보상 " .. quest .. ")|r") or ""),
                    (up > 0 and (Hex(GREEN) .. "업그레이드 " .. up .. "|r") or "|cff8a8a8a업그레이드 없음|r")
                    .. "|cff8a8a8a  ·  |r" .. Hex(TIER_RGB[1]) .. "BiS " .. bis .. "|r", 1, 1, 1, 1, 1, 1)
            end
        end
        return
    end
    for _, h in ipairs(hits) do
        local id = h.e[3]
        local name, _, quality, icon = Info(id)
        local color = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
        local left = FileIcon(icon or 134400, 14) .. " " .. ((color and color.hex) or "|cffffffff") .. (name or h.e[4]) .. "|r"
        local hit
        for _, x in ipairs(M.Evaluate(id)) do if x[1] == h.spec and x[2] == h.slot then hit = x break end end
        tt:AddDoubleLine(left, SHORT[h.spec] .. " " .. SLOT_DEF[h.slot][2] .. " " .. TierText(h.e[1], h.e[2])
            .. (hit and ("  " .. HitRight(hit)) or ""), 1, 1, 1, 1, 1, 1)
    end
end

local function FDJHover(self)
    local hits = self._stHits
    if not (hits and db and db.ejTag) then return end
    local tt = GameTooltip
    if not tt:IsOwned(self) then tt:SetOwner(self, "ANCHOR_RIGHT") end
    AddHitLines(tt, hits, self._stSummary)
    tt:Show()
end

local function FDJTag(b, hits, summary, anchorFn, textOverride)
    if not b._stTag then
        b._stTagBg = b:CreateTexture(nil, "OVERLAY", nil, 6)
        b._stTagBg:SetColorTexture(0, 0, 0, 0.65)
        b._stTag = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b._stTag:SetDrawLayer("OVERLAY", 7)
        b._stTagBg:SetPoint("TOPLEFT", b._stTag, "TOPLEFT", -5, 3)
        b._stTagBg:SetPoint("BOTTOMRIGHT", b._stTag, "BOTTOMRIGHT", 5, -3)
        b:HookScript("OnEnter", FDJHover)
        b:HookScript("OnLeave", function(self) if self._stHits and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end
    b._stTag:ClearAllPoints(); anchorFn(b._stTag)
    b._stHits, b._stSummary = hits, summary
    if hits and db.ejTag then
        b._stTag:SetText(textOverride or TagText(hits)); b._stTag:Show(); b._stTagBg:Show()
    else
        b._stTag:Hide(); b._stTagBg:Hide()
    end
end

local function LootTagText(id)
    local parts = {}
    for _, x in ipairs(M.Evaluate(id)) do
        local specCol = (x[5] == "업그레이드") and Hex(GREEN) or "|cffd0d0d0"
        parts[#parts + 1] = specCol .. SHORT[x[1]] .. "|r " .. TierText(x[3])
    end
    return #parts > 0 and table.concat(parts, "|cff6a6a6a · |r") or nil
end

local function FDJScan()
    local f = _G.ForeverDungeonJournalFrame
    local ns = _G.ForeverDungeonJournal_NS
    if not (f and f:IsShown() and ns and type(ns.DB) == "table") then return end
    -- 던전 카드
    local cards = f.homeCardsContent
    if cards and cards:IsVisible() then
        for _, c in ipairs({ cards:GetChildren() }) do
            local name = c.dungeonName
            if name and c:IsShown() then
                local key = name .. ":" .. gearVer
                if c._stKey ~= key then
                    c._stKey = key
                    FDJTag(c, FDJDungeonHits(ns.DB[name]), true, function(t) t:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -12, 12) end)
                end
            end
        end
    end
    -- 오른쪽 아이템 칸(자세히 · 간단히)
    local loot = f.lootContent
    if loot and loot:IsVisible() then
        local compact = ns.lootCompact and 1 or 0
        for _, r in ipairs({ loot:GetChildren() }) do
            local id = r:IsShown() and type(r.item) == "table" and tonumber(r.item[1]) or nil
            local key = tostring(id) .. ":" .. compact .. ":" .. gearVer
            if r._stKey ~= key then
                r._stKey = key
                local text = id and ItemIndex()[id] and LootTagText(id) or nil
                if text or r._stTag then
                    FDJTag(r, text and {} or nil, false, function(t)
                        if compact == 1 then t:SetPoint("RIGHT", r, "RIGHT", -8, 0)
                        else t:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -8, 7) end
                    end, text)
                    r._stHits = nil -- 툴팁은 아이템 툴팁의 비스 줄로 충분
                end
            end
        end
    end
    -- 우두머리 줄
    local bosses = f.bossContent
    local dname = type(ForeverDungeonJournalDB) == "table" and ForeverDungeonJournalDB.lastDungeon
    local d = dname and ns.DB[dname]
    if bosses and bosses:IsVisible() and d then
        for _, b in ipairs({ bosses:GetChildren() }) do
            local i = b.index
            if i and b:IsShown() then
                local key = dname .. ":" .. i .. ":" .. gearVer
                if b._stKey ~= key then
                    b._stKey = key
                    FDJTag(b, FDJBossHits(d.bosses and d.bosses[i]), false, function(t) t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -10, 7) end)
                end
            end
        end
    end
end

local function StartFDJ()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function() gearVer = gearVer + 1 end)
    C_Timer.NewTicker(0.3, function() pcall(FDJScan) end)
end

-- 특성 켜고 끄기(창 탭의 체크) — 던전 저널·도감 표시를 다시 만든다
function M.SetSpecOn(spec, on)
    db.specOn = db.specOn or {}
    local k = CharKey()
    db.specOn[k] = db.specOn[k] or {}
    db.specOn[k][spec] = on and true or false
    bossMap, itemIndex = nil, nil
    gearVer = gearVer + 1
    pcall(EJSoon)
    pcall(Refresh)
end

ST.OnReady("비스 트래커", function()
    BisTrackerDB = BisTrackerDB or {}
    db = BisTrackerDB
    local DEF = { tooltip = true, alert = true, alertSound = true, alertOnlyUpgrade = false, hideLow = false, ejTag = true }
    for k, v in pairs(DEF) do if db[k] == nil then db[k] = v end end
    if not ST.BisData then return end
    -- 이 캐릭터 직업의 특성만(특성 창 순서)
    wipe(SPECS)
    for _, k in ipairs(ST.BisOrder or {}) do
        if ST.BisData[k] and ST.BisData[k].class == MyClass() then SPECS[#SPECS + 1] = k end
    end
    -- 이미 BisOrder 가 특성 창 순서(야성 = 표범 먼저) · sort 는 같은 탭 순서를 지키지 않으니 쓰지 않는다
    if #SPECS == 0 then return end
    curSpec = GuessSpec()
    -- 다른 진영 전용 줄(6번째 칸 "A"/"H") = 이 캐릭터 목록에서 뺀다(호드에게 얼라 평판 템이 「다음 목표」로 뜨지 않게)
    local fac = UnitFactionGroup and UnitFactionGroup("player")
    local mine = (fac == "Alliance" and "A") or (fac == "Horde" and "H") or nil
    if mine then
        for _, spec in ipairs(SPECS) do
            for key, list in pairs(ST.BisData[spec]) do
                if type(list) == "table" and SLOT_DEF[key] then
                    for i = #list, 1, -1 do
                        local side = list[i][6]
                        if side and side ~= mine then table.remove(list, i) end
                    end
                end
            end
        end
    end
    for _, spec in ipairs(SPECS) do
        for key, list in pairs(ST.BisData[spec]) do
            if type(list) == "table" and SLOT_DEF[key] then
                for _, e in ipairs(list) do inList[e[3]] = true end
            end
        end
    end
    -- 창에서 처음 보일 특성 = 이 캐릭터 직업의 것(다른 직업 특성을 보다가 접속하면 내 직업으로)
    if not db.spec or not ST.BisData[db.spec] or not OwnSpec(db.spec) then db.spec = curSpec or SPECS[1] end
    -- 특성 정보가 늦게 오거나 특성을 바꾸면 = 지금 특성 다시 · 손으로 안 건드린 체크는 따라감
    local function Recheck()
        local ok, g = pcall(GuessSpec)
        if not ok or not g or g == curSpec then return end
        local was = curSpec
        curSpec = g
        if not was or db.spec == was then db.spec = g end
        bossMap, itemIndex = nil, nil
        gearVer = gearVer + 1
        pcall(EJSoon)
        pcall(Refresh)
    end
    C_Timer.After(3, Recheck)
    local tev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        pcall(tev.RegisterEvent, tev, e)
    end
    tev:SetScript("OnEvent", function() C_Timer.After(0.5, Recheck) end)
    if TooltipDataProcessor and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
            pcall(OnTooltip, tt, data)
        end)
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "LOOT_OPENED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event, a1) pcall(OnLootEvent, event, a1) end)
    -- 던전 도감(ForeverDungeonJournal) — 열려 있을 때만 0.3초마다 훑는다(바뀐 칸만 다시 그림)
    StartFDJ()
    -- 던전 저널(필요할 때 불러오는 블리자드 애드온)
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Blizzard_EncounterJournal")
    if loaded then pcall(HookEJ)
    else
        local ej = CreateFrame("Frame")
        ej:RegisterEvent("ADDON_LOADED")
        ej:SetScript("OnEvent", function(self, _, name)
            if name == "Blizzard_EncounterJournal" then self:UnregisterAllEvents(); pcall(HookEJ) end
        end)
    end
end)

-- 길드 팩에서도 열 수 있게(SouledgeTools = /st 비스 도 됨)
SLASH_SOULEDGEBIS1 = "/비스"
SLASH_SOULEDGEBIS2 = "/bis"
SlashCmdList.SOULEDGEBIS = function(msg)
    msg = ST.Trim and ST.Trim(msg or "") or (msg or "")
    if msg:match("^시험") then M.TestAlert() else M.Toggle() end
end

-- 장비 기록(12-28) — 심크(wowsims)로 무기 조합을 돌리려고 지금 장비 · 마부 · 특성 · 가방 속 무기를 남긴다
--   남는 때 = 접속 종료 · /reload 직전(저장 파일은 그때만 쓰인다) · 읽기만 하고 화면은 없다
local function GearSnapshot()
    local db = _G.BisTrackerDB
    if type(db) ~= "table" then return end
    db.gear = db.gear or {}
    local key = ST.CharKey()
    local g = { t = time(), slots = {}, bags = {}, talents = {} }
    local _, cls = UnitClass("player")
    g.class, g.race, g.level = cls, select(2, UnitRace("player")), UnitLevel("player")
    for slot = 1, 19 do
        local link = GetInventoryItemLink("player", slot)
        if type(link) == "string" and not ST.Secret(link) then g.slots[slot] = link:match("item:[%-%d:]+") end
    end
    local WEAPON = { INVTYPE_WEAPON = 1, INVTYPE_WEAPONMAINHAND = 1, INVTYPE_2HWEAPON = 1, INVTYPE_HOLDABLE = 1,
        INVTYPE_WEAPONOFFHAND = 1, INVTYPE_SHIELD = 1, INVTYPE_RELIC = 1 }
    pcall(function() if C_Container and C_Container.GetContainerNumSlots then
        for bag = 0, 4 do
            for s = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
                local link = C_Container.GetContainerItemLink(bag, s)
                if type(link) == "string" and not ST.Secret(link) then
                    local loc = select(9, (GetItemInfo or C_Item.GetItemInfo)(link))
                    if loc and WEAPON[loc] then g.bags[#g.bags + 1] = link:match("item:[%-%d:]+") end
                end
            end
        end
    end end)
    db.gear[key] = g
    -- 특성 = 포에버는 C_Traits(옛 GetTalentInfo 없음) · 정의 번호 → 찍은 점수(wowsims 특성표의 definitionId 와 같은 번호)
    local okT, errT = pcall(function()
        local cfg = C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID()
        if not cfg and C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup then
            cfg = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup() or 1)
        end
        local info = cfg and C_Traits.GetConfigInfo(cfg)
        for _, tree in ipairs(info and info.treeIDs or {}) do
            for _, nodeID in ipairs(C_Traits.GetTreeNodes(tree)) do
                local node = C_Traits.GetNodeInfo(cfg, nodeID)
                local rank = node and (node.currentRank or node.ranksPurchased) or 0
                if rank > 0 and node.activeEntry then
                    local e = C_Traits.GetEntryInfo(cfg, node.activeEntry.entryID)
                    if e and e.definitionID then g.talents[e.definitionID] = rank end
                end
            end
        end
    end)
    if not okT then g.talentErr = tostring(errT) end
end
-- 접속 종료 때는 장비를 못 읽는 듯해(12-28 두 번 빈 기록) → 접속 5초 뒤 · 장비를 바꿀 때 기록하고 채팅에 한 줄
local gearTimer
local function GearRun(say)
    local ok, err = pcall(GearSnapshot)
    local db = _G.BisTrackerDB
    if not ok then
        if type(db) == "table" then db.gearErr = tostring(err) end
        ST.Say("st", "|cffff5555장비 기록 오류|r " .. tostring(err))
        return
    end
    local g = db and db.gear and db.gear[ST.CharKey()]
    if say and g then
        local n, pts = 0, 0 for _ in pairs(g.slots) do n = n + 1 end for _, v in pairs(g.talents) do pts = pts + v end
        ST.Say("st", ("장비 기록 = 장비 %d칸 · 가방 무기 %d · 특성 %d점 (다음 /reload 때 저장)"):format(n, #g.bags, pts))
    end
end
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    f:SetScript("OnEvent", function(_, ev)
        if gearTimer then gearTimer:Cancel() end
        gearTimer = C_Timer.NewTimer(ev == "PLAYER_ENTERING_WORLD" and 5 or 2, function() gearTimer = nil; GearRun(ev == "PLAYER_ENTERING_WORLD") end)
    end)
end
