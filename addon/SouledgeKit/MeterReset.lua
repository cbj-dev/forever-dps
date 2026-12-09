-- 미터기 초기화 묻기 — 던전·공격대·전장에 새로 들어가면 「데미지 미터기를 초기화할까요?」 확인창
--   초기화 = EllesmereUI 미터기 머리의 초기화 단추와 같은 함수(C_DamageMeter.ResetAllCombatSessions)
--   같은 던전에 다시 들어올 때(죽어서 뛰어 들어오기 등)·/reload 때는 묻지 않는다.
local _, ST = ...
local M = {}
ST.MeterReset = M

local KINDS = { party = "던전", raid = "공격대", pvp = "전장", arena = "투기장", scenario = "시나리오" }
local db
local lastInstance -- 이번 접속에서 마지막으로 물어본 인스턴스 번호

local function CanReset()
    return C_DamageMeter and C_DamageMeter.ResetAllCombatSessions
end

local function DoReset()
    if not CanReset() then ST.Say("st", "미터기 초기화 기능을 찾지 못했습니다"); return end
    local ok = pcall(C_DamageMeter.ResetAllCombatSessions)
    ST.Say("st", ok and "데미지 미터기를 초기화했습니다" or "미터기 초기화에 실패했습니다")
end

StaticPopupDialogs["SOULEDGE_DM_RESET"] = {
    text = "%s에 들어왔습니다.\n데미지 미터기를 초기화할까요?",
    button1 = "초기화",
    button2 = "그대로 두기",
    OnAccept = function() DoReset() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local leftAsGhost -- 인스턴스 밖으로 나온 때가 유령이었나(죽어서 풀려난 것)

local function OnEnterWorld(isLogin, isReload)
    if not db then return end
    local inInstance, kind = IsInInstance()
    if not inInstance or not KINDS[kind] then
        leftAsGhost = UnitIsGhost and UnitIsGhost("player") or false
        return
    end
    local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    -- 죽어서 뛰어 들어오는 같은 던전 = 묻지 않음 (새로 도는 같은 던전은 묻는다)
    local sameRun = instanceID and instanceID == lastInstance and leftAsGhost
    lastInstance, leftAsGhost = instanceID, false
    if isReload or sameRun or not db.on or not CanReset() then return end
    if db.noAsk then DoReset(); return end
    StaticPopup_Show("SOULEDGE_DM_RESET", "「" .. (name or KINDS[kind]) .. "」(" .. KINDS[kind] .. ")")
end

ST.OnReady("미터기 초기화 묻기", function()
    MeterResetDB = MeterResetDB or {}
    db = MeterResetDB
    if db.on == nil then db.on = true end
    if db.noAsk == nil then db.noAsk = false end
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(_, _, isLogin, isReload)
        -- 화면이 다 뜬 뒤에 묻는다
        C_Timer.After(2, function() pcall(OnEnterWorld, isLogin, isReload) end)
    end)
end)
