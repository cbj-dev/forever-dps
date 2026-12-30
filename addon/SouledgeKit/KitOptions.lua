-- Souledge 길드 팩 설정 창: ESC > 설정 > 애드온 > Souledge 길드 팩 (또는 /sk)
--   기능 파일(Core · MeterReset · Fishing · CoinTracker · LFGFilter …) = Souledge Tools 와 같은 파일 · 이 창만 길드 팩 전용
local _, ST = ...

local panel = CreateFrame("Frame")
panel.name = "Souledge 길드 팩"
local category
pcall(function()
    category = Settings.RegisterCanvasLayoutCategory(panel, "Souledge 길드 팩")
    Settings.RegisterAddOnCategory(category)
end)

local function Open()
    if category and Settings and Settings.OpenToCategory then
        if pcall(Settings.OpenToCategory, category:GetID()) then return end
    end
    ST.Say("st", "설정 창을 열지 못했습니다 — ESC > 설정 > 애드온 > Souledge 길드 팩")
end
SLASH_SOULEDGEKIT1 = "/sk"
SlashCmdList.SOULEDGEKIT = Open
-- 파찾 창(길드 팩엔 미니맵 단추가 없어 명령으로 연다 · 12-30)
SLASH_SOULEDGEKITLFG1 = "/파찾"
SLASH_SOULEDGEKITLFG2 = "/sklfg"
SlashCmdList.SOULEDGEKITLFG = function() if ST.LFG then ST.LFG.Toggle() end end

local refreshers = {}
local function OnRefresh(fn) refreshers[#refreshers + 1] = fn end
local W = 600

local function Font(parent, template, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", template)
    if text then fs:SetText(text) end
    ST.SkinIt("Font", fs)
    return fs
end
local function Header(parent, y, text, desc)
    local t = Font(parent, "GameFontNormalLarge", text)
    t:SetPoint("TOPLEFT", 4, y)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.12)
    line:SetSize(W - 8, 1)
    line:SetPoint("TOPLEFT", 4, y - 24)
    local h = 34
    if desc then
        local d = Font(parent, "GameFontDisableSmall", desc)
        d:SetPoint("TOPLEFT", 4, y - 30)
        d:SetWidth(W - 8)
        d:SetJustifyH("LEFT")
        h = h + 18 + math.floor(#desc / 140) * 12
    end
    return y - h
end
local function Check(parent, x, y, label, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x, y)
    local t = Font(parent, "GameFontHighlight", label)
    t:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    ST.SkinIt("Checkbox", cb)
    OnRefresh(function() cb:SetChecked(get() and true or false) end)
end
local function Input(parent, x, y, labelW, w, label, get, set)
    local t = Font(parent, "GameFontHighlight", label)
    t:SetPoint("TOPLEFT", x, y - 4)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetAutoFocus(false)
    eb:SetSize(w, 22)
    eb:SetPoint("TOPLEFT", x + labelW, y)
    eb:SetScript("OnEnterPressed", function(self) set(self:GetText()); self:ClearFocus() end)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(get() or ""); self:ClearFocus() end)
    eb:SetScript("OnEditFocusLost", function(self) set(self:GetText()) end)
    ST.SkinIt("EditBox", eb)
    OnRefresh(function() if not eb:HasFocus() then eb:SetText(get() or "") end end)
end
local function Btn(parent, x, y, w, label, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 24)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    ST.SkinIt("Button", b)
    return b
end
local function Num(text, lo, hi)
    local n = tonumber(ST.Trim(text))
    if not n then return nil end
    return math.max(lo, math.min(hi, math.floor(n)))
end

local built = false
local function Build()
    if built then return end
    built = true
    -- 내용이 길어 굴리기 창(12-09 비스 트래커 추가)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -12)
    scroll:SetPoint("BOTTOMRIGHT", -32, 12)
    if scroll.ScrollBar then ST.SkinIt("ScrollBar", scroll.ScrollBar) end
    local c = CreateFrame("Frame", nil, scroll)
    c:SetSize(W, 1100)
    scroll:SetScrollChild(c)

    local title = Font(c, "GameFontHighlightHuge", "Souledge 길드 팩")
    title:SetPoint("TOPLEFT", 4, -2)
    local sub = Font(c, "GameFontDisableSmall", "비스 트래커 · 미터기 초기화 · 언더마인 주화 · 낚시 도우미 · 파찾 · 세트 색 점  —  /sk 로도 열립니다 · 기능마다 켜고 끌 수 있음")
    sub:SetPoint("TOPLEFT", 4, -28)
    local y = -60

    y = Header(c, y, "비스 트래커", "전 직업 와우헤드 포에버 BiS 가이드 · 부위별 순위 · 지금 낀 것 · 다음 목표 · 얻는 곳 · 열기 = /비스 · 처음엔 지금 특성만 켜짐(특성을 바꾸면 따라감 · 창의 탭 체크로 바꿈)")
    Check(c, 4, y, "툴팁에 비스 줄", function() return BisTrackerDB.tooltip end, function(v) BisTrackerDB.tooltip = v end)
    Check(c, 150, y, "드랍 알림(주사위·전리품)", function() return BisTrackerDB.alert end, function(v) BisTrackerDB.alert = v end)
    Check(c, 340, y, "업그레이드만", function() return BisTrackerDB.alertOnlyUpgrade end, function(v) BisTrackerDB.alertOnlyUpgrade = v end)
    Check(c, 470, y, "소리", function() return BisTrackerDB.alertSound end, function(v) BisTrackerDB.alertSound = v end)
    y = y - 34
    Check(c, 4, y, "던전 저널·도감에 비스 표시", function() return BisTrackerDB.ejTag end, function(v) BisTrackerDB.ejTag = v end)
    Btn(c, 280, y, 110, "창 열기", function() if ST.Bis then ST.Bis.Toggle() end end)
    Btn(c, 400, y, 120, "알림 시험", function() if ST.Bis then ST.Bis.TestAlert() end end)
    y = y - 50

    y = Header(c, y, "미터기 초기화", "던전·공격대·전장에 새로 들어가면 데미지 미터기(게임 기본 미터기 · 엘스미어 미터기)를 초기화 · 죽어서 뛰어 들어올 때·/reload 때는 안 함")
    Check(c, 4, y, "켜기", function() return MeterResetDB.on end, function(v) MeterResetDB.on = v end)
    Check(c, 110, y, "묻지 않고 바로 초기화", function() return MeterResetDB.noAsk end, function(v) MeterResetDB.noAsk = v end)
    y = y - 50

    y = Header(c, y, "언더마인 주화 · 주간 퀘스트", "52레벨 이상 던전 보스 = 하루 한 번 빛바랜 언더마인화(마지막 보스 3 · 나머지 1) · 오늘 돈 던전·보스를 창에 · 창 열고 닫기 = /주화")
    Check(c, 4, y, "창 보이기", function() return CoinTrackerDB.shown end, function(v) if ST.Coin then ST.Coin.Toggle(v) end end)
    Check(c, 150, y, "보스 잡으면 주화 줍기 알림", function() return CoinTrackerDB.alert ~= false end, function(v) CoinTrackerDB.alert = v end)
    Btn(c, 400, y, 120, "알림 시험", function() SlashCmdList.SOULEDGECOIN("시험") end)
    y = y - 50

    y = Header(c, y, "낚시 도우미", "낚시하는 동안만 효과음만 켜서(음악·주변 소리·대사 끔) 첨벙 소리가 잘 들리게 · 멈추고 정한 시간이 지나면 원래 소리로 · 자동으로 낚지는 않음")
    Check(c, 4, y, "낚시할 때 효과음만 켜기", function() return FishingHelperDB.on end,
        function(v) FishingHelperDB.on = v; if not v then ST.Fishing.Restore() end end)
    Check(c, 260, y, "낚시 중 표시(아이콘·남은 시간)", function() return FishingHelperDB.showFrame ~= false end,
        function(v) FishingHelperDB.showFrame = v end)
    y = y - 34
    Input(c, 4, y, 110, 60, "볼륨(%)", function() return tostring(FishingHelperDB.volume or 100) end,
        function(v) FishingHelperDB.volume = Num(v, 1, 100) or FishingHelperDB.volume end)
    Input(c, 260, y, 170, 60, "되돌리기까지 기다림(초)", function() return tostring(FishingHelperDB.hold or 20) end,
        function(v) FishingHelperDB.hold = Num(v, 3, 600) or FishingHelperDB.hold end)
    y = y - 34
    local moveBtn
    moveBtn = Btn(c, 4, y, 160, "표시 위치 옮기기", function()
        local on = ST.Fishing.ToggleMove()
        moveBtn:SetText(on and "위치 고정하기" or "표시 위치 옮기기")
    end)
    y = y - 34
    Check(c, 4, y, "한 키 낚시 (낚싯대를 끼면 이 키 = 던지기 · 낚기)",
        function() return FishingHelperDB.oneKeyOn end,
        function(v) FishingHelperDB.oneKeyOn = v; ST.Fishing.OneKeyRefresh() end)
    local keyBtn = ST.Fishing.KeyCaptureButton(c, 190)
    keyBtn:SetPoint("TOPLEFT", 400, y)
    OnRefresh(keyBtn.Refresh)
    y = y - 34
    Check(c, 4, y, "낚싯대를 끼면 낚시 창 열기",
        function() return FishingHelperDB.autoPanel end,
        function(v) FishingHelperDB.autoPanel = v end)
    Btn(c, 400, y, 120, "낚시 창 열기", function() if ST.FishPanel then ST.FishPanel.Toggle(true) end end)
    y = y - 30
    local keyNote = Font(c, "GameFontDisableSmall", "찌에 마우스를 올릴 필요 없음 · 찌 쪽을 보고 있으면 됨 · 한 키 낚시 = 낚싯대를 빼거나 전투가 시작되면 원래 키")
    keyNote:SetPoint("TOPLEFT", 4, y)
    y = y - 40

    y = Header(c, y, "파티 찾기 모아보기", "파티찾기 채널 글 중 고른 던전 글만 따로 창에 · 탱·딜·힐 말 색 강조 · 모집 글·선입 목록 복사 · 열기 = /파찾 · 채널에 저절로 글을 올리지는 않음")
    Check(c, 4, y, "켜기", function() return LFGFilterDB.on end, function(v) LFGFilterDB.on = v end)
    Check(c, 150, y, "최소화 아이콘 쓰기", function() return not LFGFilterDB.noIcon end, function(v) if ST.LFG then ST.LFG.SetIcon(v) end end)
    Btn(c, 400, y, 120, "창 열기", function() if ST.LFG then ST.LFG.Toggle() end end)
    y = y - 50

    -- 장비 세트 색 점(12-12)
    y = Header(c, y, "장비 세트 색 점", "장비 관리자 세트에 든 아이템 = 가방·캐릭터 창 아이콘 오른쪽 위에 세트마다 색 점 · 툴팁 끝에 「장비 세트: …」 · 세트 이름 조드 보라 · 회드 녹색 · 야드 앰버 · 그 밖 = 하늘·분홍·흰색 차례")
    Check(c, 4, y, "켜기", function() return EquipIconDB.dots ~= false end,
        function(v) EquipIconDB.dots = v; if ST.EquipIcons and ST.EquipIcons.DotsApply then ST.EquipIcons.DotsApply() end end)
end

panel:SetScript("OnShow", function()
    if not (MeterResetDB and CoinTrackerDB and FishingHelperDB and BisTrackerDB and EquipIconDB and LFGFilterDB) then return end
    Build()
    for _, fn in ipairs(refreshers) do pcall(fn) end
end)
