-- Souledge 길드 팩 설정 창: ESC > 설정 > 애드온 > Souledge 길드 팩 (또는 /sk)
--   기능 파일(Core · MeterReset · Fishing · CoinTracker) = Souledge Tools 와 같은 파일 · 이 창만 길드 팩 전용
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
    local c = CreateFrame("Frame", nil, panel)
    c:SetPoint("TOPLEFT", 12, -12)
    c:SetSize(W, 760)

    local title = Font(c, "GameFontHighlightHuge", "Souledge 길드 팩")
    title:SetPoint("TOPLEFT", 4, -2)
    local sub = Font(c, "GameFontDisableSmall", "미터기 초기화 · 언더마인 주화 · 낚시 도우미  —  /sk 로도 열립니다")
    sub:SetPoint("TOPLEFT", 4, -28)
    local y = -60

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
    Btn(c, 4, y, 200, "상호작용 키로 찌 잡기 설정", function() ST.Fishing.SetupInteractKey() end)
    local moveBtn
    moveBtn = Btn(c, 214, y, 160, "표시 위치 옮기기", function()
        local on = ST.Fishing.ToggleMove()
        moveBtn:SetText(on and "위치 고정하기" or "표시 위치 옮기기")
    end)
    y = y - 34
    Check(c, 4, y, "한 키 낚시 (낚싯대를 끼면 이 키 = 던지기 · 낚기)",
        function() return FishingHelperDB.oneKeyOn end,
        function(v) FishingHelperDB.oneKeyOn = v; ST.Fishing.OneKeyRefresh() end)
    Input(c, 400, y, 30, 90, "키", function() return FishingHelperDB.oneKey or "" end,
        function(v) v = ST.Trim(v):upper(); if v ~= "" and v ~= FishingHelperDB.oneKey then FishingHelperDB.oneKey = v; ST.Fishing.OneKeyRefresh() end end)
    y = y - 34
    Check(c, 4, y, "낚싯대를 끼면 낚시 창 열기",
        function() return FishingHelperDB.autoPanel end,
        function(v) FishingHelperDB.autoPanel = v end)
    Btn(c, 400, y, 120, "낚시 창 열기", function() if ST.FishPanel then ST.FishPanel.Toggle(true) end end)
    y = y - 30
    local keyNote = Font(c, "GameFontDisableSmall", "찌에 마우스를 올릴 필요 없음 · 찌 쪽을 보고 있으면 됨 · 한 키 낚시 = 낚싯대를 빼거나 전투가 시작되면 원래 키")
    keyNote:SetPoint("TOPLEFT", 4, y)
end

panel:SetScript("OnShow", function()
    if not (MeterResetDB and CoinTrackerDB and FishingHelperDB) then return end
    Build()
    for _, fn in ipairs(refreshers) do pcall(fn) end
end)
