-- 낚시 도우미
--   낚시를 던지면 효과음만 켜고(배경음악·주변 소리·대사 끔) 볼륨을 정한 만큼 → 첨벙 소리만 들린다.
--   낚시를 멈추고 정한 시간 동안 다시 안 던지면 원래 소리 설정으로 되돌린다(튕겨도 다음 접속 때 되돌림).
--   12-09 = 「낚시 다 하면 소리가 원복되지 않는 거 같은데」 → 멈춤 신호의 주문 번호가 가려져 와도 멈춤으로 보고(낚시 중이었으면)
--           5초마다 지킴이(마지막 낚시 뒤 정한 시간이 지나면 되돌림) · 되돌릴 때 채팅 한 줄
--   낚시 중에는 큰 아이콘 + 남은 시간 바(마우스를 받지 않아 찌 클릭을 가리지 않음).
--   한 키 낚시 = 낚싯대를 끼면 정한 키(기본 SPACE)로 던지기·낚기 · 빼면 원래 키(아래 「한 키 낚시」)
--   ⛔ 자동으로 낚지 않는다 · 「물었다」 신호는 게임이 애드온에 주지 않는다.
local _, ST = ...

local M = {}
ST.Fishing = M

local FISHING_IDS = { [7620] = true, [7731] = true, [7732] = true, [18248] = true }
local FISHING_NAME = "낚시"
local ICON_FALLBACK = 136245

local function DB() return FishingHelperDB end

local function GetCV(name)
    if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
    if GetCVar then return GetCVar(name) end
end
local function SetCV(name, value)
    local ok, r
    if C_CVar and C_CVar.SetCVar then ok, r = pcall(C_CVar.SetCVar, name, value)
    elseif SetCVar then ok, r = pcall(SetCVar, name, value) end
    return ok and r ~= false
end

local function Boost()
    local db = DB()
    if not db.on then return end
    local vol = tostring(math.max(0, math.min(100, db.volume or 100)) / 100)
    local want = {
        Sound_EnableAllSound            = "1",
        Sound_EnableSFX                 = "1",
        Sound_EnableMusic               = "0",
        Sound_EnableAmbience            = "0",
        Sound_EnableDialog              = "0",
        Sound_MasterVolume              = vol,
        Sound_SFXVolume                 = "1",
        Sound_EnableSoundWhenGameIsInBG = "1",
    }
    if not db.saved then
        local saved = {}
        for name in pairs(want) do saved[name] = GetCV(name) end
        db.saved = saved
        ST.Say("fish", ("낚시 중 — 효과음만 켭니다(음악·주변 소리·대사 끔) · 낚시를 멈추고 %d초 지나면 원래대로"):format(db.hold or 20))
    end
    for name, value in pairs(want) do SetCV(name, value) end
end

local function Restore(say)
    local db = DB()
    if not db or not db.saved then return end
    for name, value in pairs(db.saved) do
        if value ~= nil then SetCV(name, value) end
    end
    db.saved = nil
    if say then ST.Say("fish", "낚시 끝 — 소리 설정을 원래대로 되돌렸습니다") end
end
M.Restore = Restore

local function IsFishing(spellID)
    if ST.Secret(spellID) or not spellID then return false end
    if FISHING_IDS[spellID] then return true end
    local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID))
        or (GetSpellInfo and (GetSpellInfo(spellID)))
    return name == FISHING_NAME
end

-------------------------------------------------------------------------------
-- 화면 표시
-------------------------------------------------------------------------------
local frame = CreateFrame("Frame", "SouledgeToolsFishingFrame", UIParent, "BackdropTemplate")
frame:SetSize(300, 80)
frame:SetFrameStrata("HIGH")
frame:Hide()

-- 아이콘은 자식 틀 위에(12-09 빈칸) — 엘스미어 「Panel」 꾸미기가 그 틀에 바로 붙은 그림을 전부 투명하게 지운다(FadeRegions)
local iconHolder = CreateFrame("Frame", nil, frame)
iconHolder:SetSize(64, 64)
iconHolder:SetPoint("LEFT", 8, 0)
local icon = iconHolder:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -4)
title:SetText("낚시 중")

local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)

local bar = CreateFrame("StatusBar", nil, frame)
bar:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 10, 2)
bar:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
bar:SetHeight(14)
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetStatusBarColor(0.2, 0.7, 1)
local barBg = bar:CreateTexture(nil, "BACKGROUND")
barBg:SetAllPoints()
barBg:SetColorTexture(1, 1, 1, 0.12)
local barText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
barText:SetPoint("CENTER")

ST.SkinIt("Panel", frame)
ST.SkinIt("Font", title)
ST.SkinIt("Font", hint)
ST.SkinIt("Font", barText)
ST.SkinIt("ApplyBarFill", bar)

-- 키 이름을 사람 말로(SPACE → 스페이스 · BUTTON3 → 마우스 가운데)
local KEY_WORDS = {
    SPACE = "스페이스", BUTTON1 = "마우스 왼쪽", BUTTON2 = "마우스 오른쪽", BUTTON3 = "마우스 가운데",
    BUTTON4 = "마우스 4", BUTTON5 = "마우스 5", MOUSEWHEELUP = "휠 위", MOUSEWHEELDOWN = "휠 아래",
    ENTER = "엔터", TAB = "탭", BACKSPACE = "백스페이스",
}
function M.KeyLabel(key)
    if not key then return nil end
    local mods, base = key:match("^(.-)([^%-]+)$")
    mods = (mods or ""):gsub("CTRL%-", "Ctrl+"):gsub("ALT%-", "Alt+"):gsub("SHIFT%-", "Shift+")
    return mods .. (KEY_WORDS[base] or base)
end

-- 한 키가 켜져 있으면 그 키 하나만 · 아니면 게임의 상호작용 키
local function KeyHint()
    if M.OneKeyArmed and M.OneKeyArmed() then
        return "첨벙 소리가 나면 [" .. M.KeyLabel(DB().oneKey:upper()) .. "]"
    end
    local key = GetBindingKey and GetBindingKey("INTERACTTARGET")
    if key then return "첨벙 소리가 나면 [" .. M.KeyLabel(key) .. "]" end
    return "첨벙 소리가 나면 찌를 우클릭"
end

-- 왼쪽 아이콘 = 낚시 주문 그림(주문 번호가 가려져 와도 이름으로) → 낚싯대 그림 → 기본 그림
local function FishIcon()
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(FISHING_NAME)
    if tex and not ST.Secret(tex) then return tex end
    tex = GetInventoryItemTexture and GetInventoryItemTexture("player", 16)
    if tex and not ST.Secret(tex) then return tex end
    return ICON_FALLBACK
end

frame:SetScript("OnUpdate", function()
    local name, _, _, startMS, endMS = UnitChannelInfo("player")
    if not name or ST.Secret(startMS) or not startMS or not endMS then return end
    local now = GetTime() * 1000
    local total = endMS - startMS
    if total <= 0 then return end
    bar:SetMinMaxValues(0, total)
    bar:SetValue(endMS - now)
    barText:SetText(("%.0f초"):format(math.max(0, (endMS - now) / 1000)))
end)

local function PlaceFrame()
    frame:ClearAllPoints()
    local p = DB().pos
    if p then frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p[1], p[2])
    else frame:SetPoint("CENTER", UIParent, "CENTER", 0, 180) end
end

local moving = false
function M.ToggleMove()
    moving = not moving
    frame:SetMovable(moving)
    frame:EnableMouse(moving)
    if moving then
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local x, y = self:GetCenter()
            DB().pos = { x, y }
        end)
        title:SetText("끌어서 옮기세요")
        hint:SetText("다 옮기면 [위치 옮기기]를 한 번 더")
        frame:Show()
    else
        frame:SetScript("OnDragStart", nil)
        frame:SetScript("OnDragStop", nil)
        title:SetText("낚시 중")
        if not UnitChannelInfo("player") then frame:Hide() end
    end
    return moving
end

local INTERACT = {
    SoftTargetInteract      = "3",
    SoftTargetInteractArc   = "2",
    SoftTargetInteractRange = "30",
}
function M.SetupInteractKey()
    local okAll = true
    for name, value in pairs(INTERACT) do
        if not SetCV(name, value) then okAll = false; ST.Say("fish", "설정 실패: " .. name) end
    end
    local key = GetBindingKey and GetBindingKey("INTERACTTARGET")
    if okAll then ST.Say("fish", "상호작용 키가 찌를 잡도록 설정했습니다.") end
    if key then
        ST.Say("fish", "지금 상호작용 키 = [" .. key .. "] — 첨벙 소리가 나면 이 키")
    else
        ST.Say("fish", "상호작용 키가 아직 없습니다 → ESC > 단축키 설정에서 「상호작용 키」(대상과 상호작용)에 키를 지정하세요")
    end
end

-------------------------------------------------------------------------------
-- 이벤트
-------------------------------------------------------------------------------
local fishing = false
local restoreToken = 0
local lastFish = 0 -- 마지막으로 낚시가 멈춘(또는 시작한) 때
local ev = CreateFrame("Frame")

-- 시작 신호의 주문 번호가 가려져 오면 채널 이름으로 한 번 더 본다
local function ChannelIsFishing(spellID)
    if IsFishing(spellID) then return true end
    local name = UnitChannelInfo and UnitChannelInfo("player")
    return not ST.Secret(name) and name == FISHING_NAME
end

ST.OnReady("낚시 도우미", function()
    FishingHelperDB = FishingHelperDB or {}
    local db = FishingHelperDB
    if db.on == nil then db.on = true end
    db.hold = db.hold or 20
    db.volume = db.volume or 100
    if db.oneKeyOn == nil then db.oneKeyOn = true end
    if db.oneKey == nil then db.oneKey = "SPACE" end
    if db.saved then Restore() end
    PlaceFrame()
    -- 지킴이 = 낚시를 안 하는데 소리가 낚시 모드로 남아 있으면 되돌린다(멈춤 신호를 놓쳐도)
    C_Timer.NewTicker(5, function()
        if db.saved and not fishing and GetTime() - lastFish >= (db.hold or 20) then Restore(true) end
    end)
    ev:RegisterEvent("PLAYER_LOGOUT")
    ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
    ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
end)

ev:SetScript("OnEvent", function(_, event, _, _, a3)
    local db = DB()
    if not db then return end
    if event == "PLAYER_LOGOUT" then Restore() return end
    if event == "UNIT_SPELLCAST_CHANNEL_START" then
        if not ChannelIsFishing(a3) then return end
        fishing = true
        lastFish = GetTime()
        M.OneKeyState(true)
        restoreToken = restoreToken + 1
        Boost()
        icon:SetTexture(FishIcon())
        if not moving then
            title:SetText("낚시 중")
            hint:SetText(KeyHint())
        end
        if db.showFrame ~= false then frame:Show() end
    else
        -- 멈춤 = 낚시 중이었으면 주문 번호를 따지지 않는다(가려져 올 수 있음)
        if not fishing then return end
        fishing = false
        lastFish = GetTime()
        M.OneKeyState(false)
        if not moving then frame:Hide() end
        restoreToken = restoreToken + 1
        local my = restoreToken
        C_Timer.After(db.hold, function()
            if my == restoreToken and not fishing then Restore(true) end
        end)
    end
end)

-------------------------------------------------------------------------------
-- 한 키 낚시(12-09 「스페이스로 낚싯대 던지고 스페이스로 낚고 · 낚시 끝나면 원래 키로」)
--   낚싯대를 끼면 정한 키(기본 SPACE) = 낚시 던지기 · 찌가 떠 있는 동안 = 상호작용(찌 잡기)
--   낚싯대를 빼면 · 전투가 시작되면 = 원래 키(전투 끝 + 낚싯대 그대로면 다시 켬)
--   덮어쓰기 바인딩(SetOverrideBinding) = 게임 단축키 설정 자체는 그대로 · 찌 잡기 CVar = 켤 때 원래 값 저장 · 풀 때 되돌림
-------------------------------------------------------------------------------
local okOwner = CreateFrame("Frame")
local castBtn = CreateFrame("Button", "SouledgeFishCast", UIParent, "SecureActionButtonTemplate")
castBtn:RegisterForClicks("AnyUp", "AnyDown")
-- 키를 누를 때 · 뗄 때 중 한 번만(게임 「키를 누를 때 실행」 설정을 따름 · 이게 없으면 두 번 또는 0번)
castBtn:SetAttribute("useOnKeyDown", GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") or false)
castBtn:SetAttribute("type", "spell")
castBtn:SetAttribute("type1", "spell")
castBtn:SetAttribute("spell", FISHING_NAME)
local armed, pausedByCombat = false, false

local function HasPole()
    local id = GetInventoryItemID and GetInventoryItemID("player", 16)
    if not id or ST.Secret(id) then return false end
    local info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not info then return false end
    local _, _, _, _, _, classID, subID = info(id)
    return classID == 2 and subID == 20 -- 무기 · 낚싯대
end

local function OneKey()
    local k = DB().oneKey
    if type(k) ~= "string" then return nil end
    k = ST.Trim(k):upper()
    return k ~= "" and k or nil
end

local function SetBind(state)
    if InCombatLockdown() then return end
    ClearOverrideBindings(okOwner)
    local key = OneKey()
    if not key or not state then return end
    if state == "cast" then
        -- 휠은 「뗄 때」가 없다 → 휠 키면 누를 때 던지기(12-12)
        castBtn:SetAttribute("useOnKeyDown", key:find("MOUSEWHEEL", 1, true) and true
            or (GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") or false))
        SetOverrideBindingClick(okOwner, true, key, "SouledgeFishCast", "LeftButton")
    else SetOverrideBinding(okOwner, true, key, "INTERACTTARGET") end
end

local function RestoreSoft()
    local db = DB()
    if not db.softSaved then return end
    for name, value in pairs(db.softSaved) do if value ~= nil then SetCV(name, value) end end
    db.softSaved = nil
end

local function Arm(quiet)
    local db = DB()
    if armed or InCombatLockdown() or not db.oneKeyOn or not OneKey() or not HasPole() then return end
    armed = true
    if not db.softSaved then
        local saved = {}
        for name in pairs(INTERACT) do saved[name] = GetCV(name) end
        db.softSaved = saved
    end
    for name, value in pairs(INTERACT) do SetCV(name, value) end
    SetBind(fishing and "hook" or "cast")
    if not quiet then
        local k = M.KeyLabel(OneKey())
        ST.Say("fish", ("낚싯대 착용 — [%s] = 낚시 던지기 · 찌가 뜨면 [%s] = 낚기 · 낚싯대를 빼거나 전투가 시작되면 원래 키"):format(k, k))
    end
end

local function Disarm(quiet)
    if InCombatLockdown() then return end
    local was = armed
    armed = false
    SetBind(nil)
    RestoreSoft()
    if was and not quiet then ST.Say("fish", "한 키 낚시 끝 — 키를 원래대로 되돌렸습니다") end
end

function M.OneKeyArmed() return armed end

-- 키 정하기 단추(12-09 「타이핑이 아니라 누르는 키를 캡처」) — 누르면 「키를 누르세요」 → 다음에 누른 키(Ctrl·Alt·Shift 조합 · 마우스 가운데·4·5)
--   ESC · 오른쪽 클릭 = 취소 · 전투 중엔 안 됨 · 설정 창 두 곳(Options · KitOptions)이 같이 씀
local MOD_KEYS = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, LMETA = 1, RMETA = 1 }
local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
local function Mods()
    return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
end
function M.KeyCaptureButton(parent, w)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 24)
    b:RegisterForClicks("AnyUp")
    ST.SkinIt("Button", b)
    local listening = false
    local function Show()
        if listening then b:SetText("키를 누르세요 (ESC = 취소)") return end
        local db = DB()
        local k = db and type(db.oneKey) == "string" and db.oneKey ~= "" and M.KeyLabel(db.oneKey:upper())
        b:SetText(k and ("[" .. k .. "]  바꾸기") or "키 정하기")
    end
    local function Stop()
        listening = false
        b:SetScript("OnKeyDown", nil)
        b:EnableKeyboard(false)
        b:SetScript("OnMouseWheel", nil)
        b:EnableMouseWheel(false)
        Show()
    end
    local function Take(key)
        local db = DB()
        db.oneKey = key
        db.oneKeyOn = true
        Stop()
        M.OneKeyRefresh()
        ST.Say("fish", ("한 키 낚시 키 = [%s]"):format(M.KeyLabel(key)))
    end
    b:SetScript("OnClick", function(self, button)
        if listening then
            if MOUSE_KEYS[button] then Take(Mods() .. MOUSE_KEYS[button]) else Stop() end
            return
        end
        if InCombatLockdown() then ST.Say("fish", "전투 중에는 키를 바꿀 수 없습니다") return end
        listening = true
        self:EnableKeyboard(true)
        if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
        self:SetScript("OnKeyDown", function(_, key)
            if key == "ESCAPE" then Stop() return end
            if MOD_KEYS[key] then return end -- Ctrl·Alt·Shift 만 누른 때 = 다음 키를 기다림
            Take(Mods() .. key)
        end)
        -- 휠 위·아래(12-12) = 단추 위에서 굴리면 잡힘
        self:EnableMouseWheel(true)
        self:SetScript("OnMouseWheel", function(_, delta)
            Take(Mods() .. (delta < 0 and "MOUSEWHEELDOWN" or "MOUSEWHEELUP"))
        end)
        Show()
    end)
    -- 마우스 가운데·4·5 는 RegisterForClicks("AnyUp") 이 OnClick 으로 보내 준다
    b:SetScript("OnHide", function() if listening then Stop() end end)
    b.Refresh = Show
    Show()
    return b
end
-- 채널 시작·멈춤 때 키 뜻 바꾸기(던지기 ↔ 낚기)
function M.OneKeyState(hook)
    if armed then SetBind(hook and "hook" or "cast") end
end
-- 설정을 바꾼 뒤 · 장비를 바꾼 뒤
function M.OneKeyRefresh(quiet)
    if InCombatLockdown() then return end
    if armed then Disarm(true) end
    if HasPole() then Arm(quiet) else Disarm(true) end
end

local okEv = CreateFrame("Frame")
okEv:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
okEv:RegisterEvent("PLAYER_REGEN_DISABLED")
okEv:RegisterEvent("PLAYER_REGEN_ENABLED")
okEv:RegisterEvent("PLAYER_ENTERING_WORLD")
okEv:SetScript("OnEvent", function(_, event, slot)
    if not DB() then return end
    if event == "PLAYER_REGEN_DISABLED" then
        -- 전투 시작 = 이 처리기 안에서는 아직 바꿀 수 있다 → 바로 원래 키
        if armed then pcall(ClearOverrideBindings, okOwner); armed = false; pausedByCombat = true end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pausedByCombat then pausedByCombat = false; M.OneKeyRefresh(true) end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        if slot ~= 16 then return end
        if HasPole() then Arm() else Disarm() end
    else
        C_Timer.After(1, function()
            if HasPole() then Arm(true) elseif not armed then RestoreSoft() end
        end)
    end
end)

SLASH_SOULEDGEFISH1 = "/fish"
SlashCmdList.SOULEDGEFISH = function(text)
    local db = DB()
    if not db then return end
    text = ST.Trim(text):lower()
    if text == "on" then db.on = true
    elseif text == "off" then db.on = false; Restore()
    elseif text == "move" then M.ToggleMove() return
    elseif text == "key" then M.SetupInteractKey() return
    elseif text:match("^한키") then
        local k = ST.Trim(text:gsub("^한키", ""))
        if k == "" then db.oneKeyOn = not db.oneKeyOn else db.oneKey = k:upper(); db.oneKeyOn = true end
        M.OneKeyRefresh()
        ST.Say("fish", ("한 키 낚시 = %s · 키 [%s] · 낚싯대를 끼면 켜짐"):format(db.oneKeyOn and "켜짐" or "꺼짐", db.oneKey))
        return
    end
    ST.Say("fish", ("소리 켜기 = %s · 볼륨 %d%% · 되돌리기 %d초 · (설정 창 = /st)"):format(
        db.on and "켜짐" or "꺼짐", db.volume, db.hold))
end
