-- 언더마인 주화 트래커 + 주간 퀘스트 — /주화 · 미니맵 단추
--   빛바랜 언더마인화 = 포에버 52레벨 이상 던전 보스가 하루 한 번(보스마다) · 마지막 보스 3개 · 다른 보스 1개 · 중간 보스 없음
--   (와우헤드 포에버 가이드 「Tarnished Undermine Real Currency」 2026-11-26 판)
--   하루 = 오전 10시에 바뀜(이 PC 시계 기준) · 캐릭터마다 따로
--   던전·구역·보스 목록 = Forever Dungeon Routes(FDR) 자료를 읽는다(그 애드온 파일은 손대지 않음 · 12-08)
--     52레벨 이상 파티 던전 · 구역(첨탑 상/하층 · 혈장 동/서/북) = FDR 던전 하나씩 · 스트랏 = FDR 경로 둘(정문/후문)
--     보스를 잡으면 그 보스가 든 줄(구역)에 기록 — 보스 번호(encounter)로 찾으니 구역을 따로 고를 필요가 없다
--   주간 퀘스트(무법항 픽스 「수요 품목」 · 세 던전 아이템) = FDR 이 모은 것을 이 창 맨 위에 · FDR 의 주간 창은 끈다
--   줍기 알림(12-09 「넴드를 잡고 나서 주화 먹으라는 경고」) = 오늘 아직 주화를 안 준 보스를 잡으면 화면 가운데 경고 + 소리
--     20초 안에 주화가 안 늘면 한 번 더(못 주운 것) · 끄기 = /주화 알림
--   기록 = 보스 처치(ENCOUNTER_END) + 주화가 늘어난 때(화폐·가방 개수 차이) — 애드온 밖에서 돈 것은 줄을 눌러 직접 체크
local _, ST = ...
local M = {}
ST.Coin = M

local CURRENCY, ITEM = 3469, 226404
local RESET_HOUR, MIN_LEVEL = 10, 52
local PART_NAME = { ["default:living"] = "정문", ["default:undead"] = "후문" }
-- FDR 이 없을 때만 쓰는 줄(구역 구분 없음)
local FALLBACK = { { 230, "검은바위 나락" }, { 229, "검은바위 첨탑" }, { 429, "혈투의 전장" }, { 289, "스칼로맨스" }, { 329, "스트라솔름" } }

-- 주화 안 주는 보스(12-13 「주화를 안주는 보스에게도 울려서」) = 줍기 알림 안 울림
--   기록 실측(12-11~12) = 잡고 주화가 한 번도 안 늘어난 희귀·중간 보스
--   뾰족바위 · 하스싱어 포레스턴 · 진홍십자군 대장장이 · 검은호위대 검제작자(스트랏) · 경비병 몰다르 · 천둥발 크리그 · 경비병 펜구스(혈장 북) · 법의 심판장(나락)
local NO_COIN = { [2800] = true, [473] = true, [2796] = true, [2795] = true, [362] = true, [363] = true, [364] = true, [230] = true }
-- 그 밖 = 스스로 배운다(db.enc[보스 번호] = { c = 주화 받은 횟수, n = 2분 안에 안 늘어난 횟수})
--   한 번이라도 받았으면 늘 울림 · 받은 적 없이 두 번 안 늘었으면 안 울림(한 번은 줍기를 잊었을 수 있다)
local LEARN_SEC = 120
-- 보스마다 주화 몇 개(12-13) — 던전 도감(ForeverDungeonJournal)의 「언더마인화 추적」 목록을 먼저 읽는다(그 애드온 파일은 손대지 않음)
--   도감이 없으면 아래 사본(같은 목록 · 12-13 옮김) · 마지막 보스라고 3개가 아니다(간들링 · 발나자르 · 알진 = 1 · 기록 실측도 같음)
local WORTH_EN = { ["Overlord Wyrmthalak"] = 3, ["Emperor Dagran Thaurissan"] = 2, ["Baron Rivendare"] = 2, ["General Drakkisath"] = 3 }
local NONE_EN = {}
for _, n in ipairs({ "Quartermaster Zigris", "Solakar Flamewreath", "Goraluk Anvilcrack", "Gyth",
    "Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "Cho'Rush the Observer",
    "Cinder", "Bolt", "Snowtalon", "Vitrix", "Black Guard Swordsmith", "Crimson Hammersmith",
    "Gasher", "Hukku", "Loro", "Mijan", "Zolo", "Zul'Lor",
    "High Interrogator Gerstahn", "Lord Roccor", "Houndmaster Grebmar", "Gorosh the Dervish", "Grizzle", "Eviscerator",
    "Ok'thor the Breaker", "Anub'shiah", "Hedrum the Creeper", "Pyromancer Loregrain", "Warder Stilgiss",
    "Ribbly Screwspigot", "Plugger Spazzring", "Princess Moira Bronzebeard" }) do NONE_EN[n] = true end

local db, me, frame, rows = nil, nil, nil, {}
local ROWS, BY_KEY = {}, {} -- 줄 = { key, label, inst, fdr, bosses = { { name, ids } } }
local lastKill -- { rec, t } — 주화가 늘면 이 보스 기록에
local haveCur, haveItem
local quietUntil = 0 -- 접속·화면 전환 직후 = 개수가 늦게 채워져 늘어난 것처럼 보인다 → 그동안은 다시 재기만

local function Say(msg) print("|cffffd200주화|r " .. msg) end
local function FDR() local d = _G.ForeverDungeonRoutes; return d and d.db and d.Dungeons and d end
local function Plain(v) if not (issecretvalue and issecretvalue(v)) then return v end end
local function DayKey() return date("%Y-%m-%d", time() - RESET_HOUR * 3600) end
local function UntilReset()
    local now = time()
    local t = date("*t", now)
    t.hour, t.min, t.sec = RESET_HOUR, 0, 0
    local nextT = time(t)
    if nextT <= now then nextT = nextT + 86400 end
    local s = nextT - now
    return ("%d:%02d"):format(math.floor(s / 3600), math.floor(s % 3600 / 60))
end

local function CurCount()
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, CURRENCY)
        if ok and type(info) == "table" and info.quantity then return info.quantity end
    end
    return 0
end
local function ItemCount() return (GetItemCount and GetItemCount(ITEM, true)) or 0 end
local function Have() return CurCount() + ItemCount() end

-- 기록(12-10 「주화 루팅한 거 … 로그 좀 기록하게 해서 나중에 기록분석」) — CoinTrackerDB.log · 최근 500줄 · 모든 캐릭터 한 줄로
--   보스 처치(성공·실패 · 번호 · 이름 · 던전 · 찾은 줄) · 주화 늘어남/줄어듦(화폐 · 가방 · 어느 보스에 붙였나) · 알림 · 접속
--   /주화 기록 = 최근 15줄 · /주화 기록 비우기 · 파일 = WTF\Account\<계정>\SavedVariables\SouledgeTools.lua (/reload·종료 때)
local LOG_MAX = 500
local function Log(fmt, ...)
    if not db then return end
    db.log = db.log or {}
    local ok, line = pcall(string.format, fmt, ...)
    if not ok then line = tostring(fmt) end
    local who = select(3, ST.CharName())
    local inInst, kind = IsInInstance()
    local where = inInst and ((GetInstanceInfo()) or kind) or (GetRealZoneText and GetRealZoneText() or "밖")
    table.insert(db.log, ("%s %s Lv%d [%s] %s"):format(date("%m-%d %H:%M:%S"), who, UnitLevel("player") or 0, tostring(where), line))
    while #db.log > LOG_MAX do table.remove(db.log, 1) end
end
M.Log = Log

-- 오늘 기록(이 캐릭터) = { [줄 열쇠] = { done = 직접 체크, bosses = { [이름] = { t, coin } } } }
local function Today()
    me.days = me.days or {}
    local k = DayKey()
    if not me.days[k] then
        me.days[k] = {}
        local cut = date("%Y-%m-%d", time() - RESET_HOUR * 3600 - 7 * 86400)
        for d in pairs(me.days) do if d < cut then me.days[d] = nil end end
    end
    return me.days[k]
end
local function Slot(key)
    local t = Today()
    t[key] = t[key] or { bosses = {} }
    return t[key]
end

-------------------------------------------------------------------------------
-- 줄 만들기(FDR 던전 자료 → 52레벨 이상 파티 던전 · 경로가 둘이면 두 줄)
-------------------------------------------------------------------------------
local function AddRow(r) ROWS[#ROWS + 1] = r; BY_KEY[r.key] = r end

local function BuildRows()
    wipe(ROWS); wipe(BY_KEY)
    local DR = FDR()
    if DR then
        for _, d in ipairs(DR.Dungeons) do
            if not d.raid and d.levels and d.levels[1] >= MIN_LEVEL then
                local name = DR.LocText(d, "name")
                local routes = DR:GetBuiltInRoutes(d.key)
                for i, route in ipairs(routes) do
                    local bosses = {}
                    for _, stop in ipairs(route.stops or {}) do
                        if stop.kind == "boss" then bosses[#bosses + 1] = { name = DR.LocText(stop, "name"), en = stop.name, ids = stop.encounters or {} } end
                    end
                    local part = #routes > 1 and (PART_NAME[route.id] or DR.LocText(route, "name")) or nil
                    AddRow({ key = #routes > 1 and (d.key .. ":" .. i) or d.key, fdr = d.key, part = i, routeId = #routes > 1 and route.id or nil, inst = d.instanceID,
                        label = part and (name .. " " .. part) or name, bosses = bosses })
                end
            end
        end
    end
    if #ROWS == 0 then
        for _, f in ipairs(FALLBACK) do AddRow({ key = tostring(f[1]), inst = f[1], label = f[2], bosses = {} }) end
    end
end

-- 잡은 보스 → 줄 · 보스 이름(같은 인스턴스의 줄 가운데 그 보스 번호·이름이 든 곳)
local function RowOfKill(inst, id, name)
    for _, r in ipairs(ROWS) do
        if r.inst == inst then
            for _, b in ipairs(r.bosses) do
                for _, e in ipairs(b.ids) do if e == id then return r, b.name, b end end
                if name and (b.name == name or b.en == name) then return r, b.name, b end
            end
        end
    end
    -- 목록에 없는 보스 = FDR 이 아는 지금 구역 · 그것도 없으면 이 인스턴스의 첫 줄
    local DR = FDR()
    local cur = DR and DR.currentKey
    for _, r in ipairs(ROWS) do
        if r.inst == inst and (not cur or r.fdr == cur) then return r, name end
    end
    return nil, name
end

local function Here()
    local inInst, kind = IsInInstance()
    if not inInst or kind ~= "party" then return nil end
    local name, _, _, _, _, _, _, id = GetInstanceInfo()
    if id then db.names[id] = name or db.names[id] end
    return id
end

-------------------------------------------------------------------------------
-- 주간 퀘스트(FDR 이 모은 것 — 무법항 퀘스트 창을 한 캐릭터가 한 번 열면 이번 주 퀘스트를 안다)
-------------------------------------------------------------------------------
local function call(fn, ...) if fn then local ok, v = pcall(fn, ...); if ok then return Plain(v) end end end
local function ThisWeek()
    local s = C_DateAndTime and call(C_DateAndTime.GetWeeklyResetStartTime)
    return type(s) == "number" and s > 0 and s or nil
end
-- → 퀘스트 번호(모르면 nil), 받았나, 이번 주 끝냈나, 퀘스트 표
local function Weekly()
    local DR = FDR()
    local QUESTS = DR and DR.Weekly and DR.Weekly.QUESTS
    if not QUESTS or not C_QuestLog then return nil end
    local week, known = ThisWeek(), DR.db.weekly or {}
    local id = week and known.week == week and known.quest or nil
    for qid in pairs(QUESTS) do
        if call(C_QuestLog.IsOnQuest, qid) == true then return qid, true, false, QUESTS end
    end
    local mine = DR.cdb and DR.cdb.weeklyDone
    if mine and week and mine.week == week then return mine.quest, false, true, QUESTS end
    for qid in pairs(QUESTS) do
        if call(C_QuestLog.IsQuestFlaggedCompleted, qid) == true then return id, false, true, QUESTS end
    end
    return id, false, false, QUESTS
end
local function WeeklyGot(qid, accepted, quest)
    local all = accepted and call(C_QuestLog.IsComplete, qid) == true
    local got, n = {}, 0
    for i, e in ipairs(quest) do
        got[i] = all or ((C_Item and call(C_Item.GetItemCount, e.item)) or 0) > 0
        if got[i] then n = n + 1 end
    end
    return got, n
end
-- 줄 열쇠 → 이번 주 아이템(있으면 { got, item, boss })
local function WeeklyFor(r)
    local qid, accepted, done, QUESTS = Weekly()
    local quest = qid and QUESTS[qid]
    if not quest or done then return nil end
    local got = WeeklyGot(qid, accepted, quest)
    local DR = FDR()
    for i, e in ipairs(quest) do
        if e.key == r.fdr then
            -- 스트랏 = 보스가 든 쪽 줄에만
            local inRow = #r.bosses == 0
            for _, b in ipairs(r.bosses) do if b.en == e.boss then inRow = true end end
            if inRow then
                local enc = DR:FindEncounterByName(e.key, e.boss)
                return { got = got[i], item = e.item, boss = enc and DR.LocText(enc, "name") or e.boss, accepted = accepted }
            end
        end
    end
end

-------------------------------------------------------------------------------
-- 기록
-------------------------------------------------------------------------------
local Paint

local function Shout(msg)
    if RaidNotice_AddMessage and RaidWarningFrame then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, msg, (ChatTypeInfo and ChatTypeInfo.RAID_WARNING) or { r = 1, g = 0.82, b = 0 })
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING, "Master") end
    Say(msg)
end

-- 줍기 알림 · 20초 뒤 아직 안 늘었으면 한 번 더
local function PickAlert(rec, boss, n)
    Shout(("주화 줍기! 「%s」 시체 — 빛바랜 언더마인화%s"):format(boss, n and (" " .. n .. "개") or ""))
    C_Timer.After(20, function()
        if (rec.coin or 0) > 0 or not Here() then return end
        Shout(("주화를 아직 안 주웠어요 — 「%s」 시체를 열어 보세요"):format(boss))
    end)
end

-- 어느 시체에서 주웠나(12-10 「이미 먹었는데 인지 못함」) — 할리콘을 잡고 줍기 전에 기즈룰을 잡으면
--   할리콘 주화가 「마지막에 잡은 보스」(기즈룰)에 붙었다 → 전리품 창의 주화 칸 출처(시체 GUID)로 보스를 찾는다
local kills = {}   -- 최근 처치 { rec, boss, enc, guid, t }
local lootPick     -- { rec, boss, t } — 방금 연 전리품 창의 주화 주인
local function DeadGUID(names)
    for _, u in ipairs({ "target", "mouseover", "focus" }) do
        if UnitExists(u) and UnitIsDead(u) then
            local g, n = Plain(UnitGUID(u)), Plain(UnitName(u))
            if g and n then for _, want in ipairs(names) do if want and n == want then return g end end end
        end
    end
end
local function KillByName(n)
    if not n then return nil end
    for i = #kills, 1, -1 do local k = kills[i]; if k.boss == n or k.enc == n then return k end end
end
local function IsCoinSlot(i)
    local link = Plain(GetLootSlotLink and GetLootSlotLink(i))
    if type(link) == "string" and (link:find("currency:" .. CURRENCY, 1, true) or link:find("item:" .. ITEM, 1, true)) then return true end
    local _, name = GetLootSlotInfo(i)
    name = Plain(name)
    return type(name) == "string" and name:find("언더마인", 1, true) ~= nil
end
local function OnLootOpened()
    lootPick = nil
    for i = 1, (GetNumLootItems and GetNumLootItems() or 0) do
        if IsCoinSlot(i) then
            local src = { GetLootSourceInfo(i) }
            for j = 1, #src, 2 do
                local g = Plain(src[j])
                local hit
                if g then
                    for x = #kills, 1, -1 do if kills[x].guid == g then hit = kills[x]; break end end
                    if not hit then
                        for _, u in ipairs({ "mouseover", "target" }) do
                            if Plain(UnitGUID(u)) == g then hit = KillByName(Plain(UnitName(u))); if hit then hit.guid = g end; break end
                        end
                    end
                end
                Log("전리품 창 · 주화 칸 %d · 출처 %s → %s", i, tostring(g), hit and hit.boss or "못 찾음")
                if hit then lootPick = { rec = hit.rec, boss = hit.boss, t = GetTime() }; return end
            end
        end
    end
end

local function EncRec(id)
    db.enc = db.enc or {}
    db.enc[id] = db.enc[id] or {}
    return db.enc[id]
end
local function NoCoin(id)
    local e = db.enc and db.enc[id]
    if e and (e.c or 0) > 0 then return false end
    return NO_COIN[id] or (e and (e.n or 0) >= 2) or false
end
local function GotBefore(id) local e = db.enc and db.enc[id]; return e and (e.c or 0) > 0 end
-- 도감 목록 → { w = { [영문 보스] = 개수 }, known = { [영문 보스] = true } } (도감이 아는 52레벨 이상 던전 보스 전부)
local fdjWorth
local function FDJWorth()
    if fdjWorth ~= nil then return fdjWorth end
    local F = _G.ForeverDungeonJournal_NS
    if not (F and type(F.DB) == "table" and F.RealEntries and F.RealDungeon) then fdjWorth = false; return false end
    local w, known = {}, {}
    for name, d in pairs(F.DB) do
        local ok, real = pcall(F.RealDungeon, name)
        if ok and real and type(d) == "table" and type(d.bosses) == "table" then
            for _, b in ipairs(d.bosses) do if type(b) == "table" and type(b.name) == "string" then known[b.name] = true end end
            local ok2, list = pcall(F.RealEntries, name)
            if ok2 and type(list) == "table" then
                for _, e in ipairs(list) do for _, m in ipairs(e.members or {}) do w[m] = tonumber(e.worth) or 1 end end
            end
        end
    end
    fdjWorth = next(w) and { w = w, known = known } or false
    return fdjWorth
end
-- 보스 하나가 주는 주화 — 배운 것(받은 적 있음) · 직접 본 「안 줌」 · 도감 · 사본 · 모르면 1
local function BossCoin(b)
    local ids = b and b.ids or {}
    for _, id in ipairs(ids) do if NoCoin(id) then return 0 end end
    local en = b and b.en
    local n
    if en then
        local F = FDJWorth()
        if F then n = F.w[en] or (F.known[en] and 0) or nil end
        if n == nil then n = WORTH_EN[en] or (NONE_EN[en] and 0) or nil end
    end
    if n == 0 then for _, id in ipairs(ids) do if GotBefore(id) then return 1 end end end
    return n or 1
end
-- 처치 2분 뒤 = 이 보스가 주화를 줬나 배운다(오늘 처음 잡은 보스만)
local function Learn(encID, rec, boss)
    C_Timer.After(LEARN_SEC, function()
        if (rec.coin or 0) > 0 then return end -- 받은 쪽은 Gain 이 센다
        local e = EncRec(encID)
        e.n = (e.n or 0) + 1
        Log("배움 · %s(번호 %s) · %d초 안에 주화 없음 → 없음 %d번 · 받음 %d번", tostring(boss), tostring(encID), LEARN_SEC, e.n, e.c or 0)
    end)
end

local function Kill(encID, encName)
    local inst = Here()
    if not inst then return end
    local r, boss, bossRow = RowOfKill(inst, encID, encName)
    local key = r and r.key or ("i" .. inst)
    boss = boss or encName or "(보스 이름 모름)"
    local slot = Slot(key)
    local had = slot.bosses[boss] and (slot.bosses[boss].coin or 0) > 0
    Log("보스 처치 · %s(번호 %s) → 줄 %s%s · 오늘 이미 받음 = %s", tostring(boss), tostring(encID), tostring(key), r and "" or "(목록에 없음)", had and "예" or "아니오")
    slot.bosses[boss] = slot.bosses[boss] or { t = time() }
    if encID then slot.bosses[boss].enc = encID end
    lastKill = { rec = slot.bosses[boss], t = GetTime() }
    if encID or encName then
        local g = DeadGUID({ boss, encName })
        kills[#kills + 1] = { rec = slot.bosses[boss], boss = boss, enc = encName, guid = g, t = GetTime() }
        while #kills > 15 do table.remove(kills, 1) end
    end
    -- 줍기 알림 = 목록에 있는 던전 보스 · 52레벨 이상 · 오늘 이 보스 주화를 아직 안 받음 · 마지막 보스 3개 · 다른 보스 1개
    if encID and not had and (UnitLevel("player") or 0) >= MIN_LEVEL then Learn(encID, slot.bosses[boss], boss) end
    -- 알림 = 경로의 보스 목록에 있는 보스만(희귀몹 · 목록 밖 = 안 울림) · 주화 0 인 보스 안 울림
    local expect = bossRow and BossCoin(bossRow) or 0
    if encID and r and not had and expect == 0 then
        Log("줍기 알림 건너뜀 · %s · %s", tostring(boss), bossRow and "주화 안 주는 보스" or "경로 보스 목록에 없음(희귀몹 등)")
    elseif encID and r and not had and db.alert ~= false and (UnitLevel("player") or 0) >= MIN_LEVEL then
        local n = expect
        Log("줍기 알림 · %s · 예상 %s개", tostring(boss), tostring(n))
        PickAlert(lastKill.rec, boss, n)
    end
    Paint()
end

local function Gain(n)
    if n <= 0 then return end
    if lootPick and GetTime() - lootPick.t < 10 then
        lootPick.rec.coin = (lootPick.rec.coin or 0) + n
        if lootPick.rec.enc then local e = EncRec(lootPick.rec.enc); e.c = (e.c or 0) + 1 end
        Log("주화 +%d → 시체로 찾음 「%s」 · 이 보스 누계 %d", n, tostring(lootPick.boss), lootPick.rec.coin)
        lootPick = nil
        Paint()
        return
    end
    if lastKill and GetTime() - lastKill.t < 300 then
        lastKill.rec.coin = (lastKill.rec.coin or 0) + n
        if lastKill.rec.enc then local e = EncRec(lastKill.rec.enc); e.c = (e.c or 0) + 1 end
        Log("주화 +%d → 처치 %d초 뒤 · 이 보스 누계 %d", n, math.floor(GetTime() - lastKill.t), lastKill.rec.coin)
    elseif Here() then
        Kill(nil, "(보스 이름 모름)")
        lastKill.rec.coin = (lastKill.rec.coin or 0) + n
        Log("주화 +%d → 최근 처치 없음(5분 넘음) · 「보스 이름 모름」에 붙임", n)
    else
        Log("주화 +%d → 던전 밖(기록 줄에 안 붙임)", n)
    end
    Paint()
end

local function Recount()
    local cur, item = CurCount(), ItemCount()
    if haveCur and GetTime() > quietUntil then
        local d = (cur - haveCur) + (item - haveItem)
        if d ~= 0 then
            Log("개수 바뀜 · 화폐 %d→%d · 가방 %d→%d (%+d)", haveCur, cur, haveItem, item, d)
        end
        if d > 0 then Gain(d) end
    end
    haveCur, haveItem = cur, item
end

-------------------------------------------------------------------------------
-- 창 = 엘스미어 퀘스트 목록 꼴(12-08) — 테두리 없는 바탕 · 위 한 줄 선 · 머리(접기 -/+) · 묶음 머리 · 제목 줄 · 들여 쓴 목표 줄
--   글꼴·크기·색·바탕은 엘스미어 퀘스트 목록 설정을 그대로 읽는다(EllesmereUIQuestTracker) · 없으면 비슷한 기본값
-------------------------------------------------------------------------------
local PAD, HEADER_H, OBJ_IND = 8, 24, 10
local frame, header, lines, used = nil, nil, {}, 0

local function EQT() return _G.EllesmereUIQuestTracker end
local function Cfg(k, def)
    local q = EQT()
    local ok, v = pcall(function() return q and q.Cfg and q.Cfg(k) end)
    if ok and v ~= nil then return v end
    return def
end
local function RGB(fn, dr, dg, db_)
    local q = EQT()
    if q and q[fn] then
        local ok, r, g, b = pcall(q[fn])
        if ok and r then return r, g, b end
    end
    return dr, dg, db_
end
local function Accent()
    local a = EllesmereUI and EllesmereUI.ELLESMERE_GREEN
    if a then return a.r, a.g, a.b end
    return 0.05, 0.82, 0.61
end
local function ZoneRGB()
    local q = EQT()
    if q and q.CustomZoneRGB then
        local ok, r, g, b = pcall(q.CustomZoneRGB)
        if ok and r then return r, g, b end
    end
    return Accent()
end
local OBJ = OBJECTIVE_TRACKER_COLOR and OBJECTIVE_TRACKER_COLOR.Normal or { r = 0.8, g = 0.8, b = 0.8 }
local DONE = OBJECTIVE_TRACKER_COLOR and OBJECTIVE_TRACKER_COLOR.Complete or { r = 0.6, g = 0.6, b = 0.6 }

local function StyleText(fs, size)
    local flag = ""
    if EllesmereUI and EllesmereUI.GetFontOutlineFlag then
        local ok, f = pcall(EllesmereUI.GetFontOutlineFlag, "questTracker"); if ok and f then flag = f end
    end
    if EllesmereUI and EllesmereUI.PrimeFontShadow and EllesmereUI.GetFontUseShadow then
        pcall(EllesmereUI.PrimeFontShadow, fs, EllesmereUI.GetFontUseShadow("questTracker") and true or false)
    end
    local q = EQT()
    local path = q and q.GetFont and select(2, pcall(q.GetFont))
    if type(path) ~= "string" or not pcall(fs.SetFont, fs, path, size, flag) then
        fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\2002.TTF", size, flag)
    end
end
-- 같은 꼴을 쓰는 다른 창(전문기술 쿨 · 12-17)이 빌려 쓴다
ST.TrackerLook = { Cfg = Cfg, RGB = RGB, Accent = Accent, ZoneRGB = ZoneRGB, StyleText = StyleText }

-- 줄 하나 = 단추(마우스·누르기) + 왼쪽 글 + 오른쪽 글 + (묶음 머리면) -/+ 표시
local function Line()
    used = used + 1
    local l = lines[used]
    if not l then
        l = CreateFrame("Button", nil, frame)
        l:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        l.text = l:CreateFontString(nil, "OVERLAY")
        l.text:SetJustifyH("LEFT"); l.text:SetWordWrap(false)
        l.right = l:CreateFontString(nil, "OVERLAY")
        l.right:SetJustifyH("RIGHT"); l.right:SetWordWrap(false)
        l.sign = l:CreateFontString(nil, "OVERLAY")
        l:SetScript("OnClick", function(self, button) if self.click then self.click(self, button) end end)
        l:SetScript("OnEnter", function(self) if self.tip then self.tip(self) end end)
        l:SetScript("OnLeave", function() GameTooltip:Hide() end)
        lines[used] = l
    end
    l.click, l.tip = nil, nil
    l:Show()
    return l
end

-- 놓기: kind = zone(묶음 머리) · title(던전·퀘스트 제목) · obj(목표 줄) → 다음 y
local function Place(l, kind, y, left, right, r, g, b, a)
    local size = kind == "zone" and Cfg("customZoneFontSize", 13) or kind == "title" and Cfg("titleFontSize", 12) or Cfg("objectiveFontSize", 10)
    local x = kind == "obj" and OBJ_IND or 0
    StyleText(l.text, size); StyleText(l.right, kind == "title" and Cfg("objectiveFontSize", 10) or size); StyleText(l.sign, size)
    local h = size + 4
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
    l:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -y)
    l:SetHeight(h)
    l.sign:ClearAllPoints(); l.sign:SetPoint("RIGHT", 0, 0)
    l.sign:SetShown(kind == "zone")
    l.right:ClearAllPoints(); l.right:SetPoint("RIGHT", kind == "zone" and -14 or 0, 0)
    l.text:ClearAllPoints(); l.text:SetPoint("LEFT", x, 0); l.text:SetPoint("RIGHT", l.right, "LEFT", -6, 0)
    l.text:SetText(left or ""); l.right:SetText(right or "")
    l.text:SetTextColor(r, g, b, a or 1)
    l.right:SetTextColor(r, g, b, (a or 1) * 0.75)
    l.sign:SetTextColor(r, g, b, a or 1)
    return y + h + (kind == "zone" and 3 or kind == "title" and 1 or 1)
end

-- 보이는 던전 = FDR 줄 + 목록 밖 던전에서 오늘 생긴 기록
local function List()
    local out = {}
    for _, r in ipairs(ROWS) do out[#out + 1] = r end
    for k in pairs(Today()) do
        if not BY_KEY[k] then
            local inst = tonumber(k:match("^i(%d+)$"))
            out[#out + 1] = { key = k, inst = inst, label = inst and db.names[inst] or k, bosses = {} }
        end
    end
    return out
end

local function Fold(k) return db.fold and db.fold[k] end
local function SetFold(k) db.fold = db.fold or {}; db.fold[k] = not db.fold[k] or nil; Paint() end

local function DungeonTip(self)
    local r = self.r
    local rec = Today()[r.key]
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(r.label)
    local listed = {}
    local function line(name, b)
        if b then
            GameTooltip:AddDoubleLine(name, (b.coin and ("주화 " .. b.coin) or "주화 없음") .. "  " .. date("%H:%M", b.t), 1, 1, 1, b.coin and 1 or 0.6, b.coin and 0.82 or 0.6, b.coin and 0 or 0.6)
        else
            GameTooltip:AddDoubleLine(name, "오늘 아직", 0.6, 0.6, 0.6, 0.45, 0.85, 0.45)
        end
    end
    for _, b in ipairs(r.bosses) do listed[b.name] = true; line(b.name, rec and rec.bosses[b.name]) end
    if rec then for n, b in pairs(rec.bosses) do if not listed[n] then line(n, b) end end end
    if #r.bosses == 0 and not (rec and next(rec.bosses)) then GameTooltip:AddLine("오늘 기록 없음", 0.6, 0.6, 0.6) end
    local wk = WeeklyFor(r)
    if wk then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("주간 퀘스트 아이템", wk.got and "가방에 있음" or (wk.accepted and "아직" or "퀘스트 안 받음"), 0.4, 0.8, 1, wk.got and 0.45 or 1, wk.got and 0.9 or 0.55, wk.got and 0.45 or 0.25)
        GameTooltip:AddLine((ST.ItemName(wk.item) or "") .. " — " .. wk.boss, 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("누르기 = 보스 펼치기/접기 · 오른쪽 클릭 = 오늘 돎 직접 체크/풀기", 0.55, 0.55, 0.55, true)
    GameTooltip:AddLine("보스 목록 = Forever Dungeon Routes 경로의 보스(중간 보스는 주화 없음)", 0.55, 0.55, 0.55, true)
    GameTooltip:Show()
end

local function WeeklyLines(y, zr, zg, zb)
    local qid, accepted, done, QUESTS = Weekly()
    if not QUESTS or UnitLevel("player") < 60 then return y end
    local quest = qid and QUESTS[qid]
    local tr, tg, tb = RGB("GetTitleRGB", 1, 0.82, 0)
    local cr, cg, cb = RGB("GetCompletedRGB", DONE.r, DONE.g, DONE.b)
    local l = Line()
    local shut = Fold("weekly")
    local count = done and "끝" or (quest and accepted and select(2, WeeklyGot(qid, accepted, quest)) .. "/" .. #quest) or ""
    y = Place(l, "zone", y, "주간 퀘스트", count, zr, zg, zb)
    l.sign:SetText(shut and "+" or "-")
    l.click = function() SetFold("weekly") end
    if shut then return y + 2 end
    if done then
        y = Place(Line(), "obj", y, "이번 주 끝냄", nil, cr, cg, cb)
    elseif not quest then
        y = Place(Line(), "obj", y, "무법항 픽스 퀘스트 창을 한 번 열면 앎", nil, OBJ.r, OBJ.g, OBJ.b, 0.7)
    else
        local title = call(C_QuestLog.GetTitleForQuestID, qid) or quest.title
        local DR = FDR()
        if DR.Weekly.ShortTitle then title = DR.Weekly.ShortTitle(title) end
        local got, n = WeeklyGot(qid, accepted, quest)
        local state = not accepted and "안 받음 · 무법항" or n == #quest and "다 모음 · 무법항 반납" or ""
        y = Place(Line(), "title", y, title, state, n == #quest and cr or tr, n == #quest and cg or tg, n == #quest and cb or tb)
        for i, e in ipairs(quest) do
            local enc = DR:FindEncounterByName(e.key, e.boss)
            local boss = enc and DR.LocText(enc, "name") or e.boss
            local t = DR:GetKeyName(e.key) .. " · " .. boss
            if got[i] then y = Place(Line(), "obj", y, "- " .. t, "챙김", cr, cg, cb, 0.6)
            else y = Place(Line(), "obj", y, "- " .. t, nil, OBJ.r, OBJ.g, OBJ.b) end
        end
    end
    return y + (Cfg("customQuestSpacing", 4))
end

-- 줄의 주화 = 받은 것 / 먹을 수 있는 것(12-13 「획득한 주화/먹을 수 있는 주화 n/n 만」)
--   잡고 받은 보스 = 받은 개수 그대로 · 아직 안 잡았거나 잡고 못 주운 보스 = 기대값
local function RowCoins(r, rec)
    local got, can, listed = 0, 0, {}
    for i, b in ipairs(r.bosses) do
        listed[b.name] = true
        local k = rec and rec.bosses[b.name]
        if k and (k.coin or 0) > 0 then got = got + k.coin; can = can + k.coin
        else can = can + BossCoin(b) end
    end
    if rec then
        for n, k in pairs(rec.bosses) do
            if not listed[n] and (k.coin or 0) > 0 then got = got + k.coin; can = can + k.coin end
        end
    end
    return got, can
end

local function DungeonLines(y, zr, zg, zb, hereID, curKey)
    local DR = FDR()
    local tr, tg, tb = RGB("GetTitleRGB", 1, 0.82, 0)
    local cr, cg, cb = RGB("GetCompletedRGB", DONE.r, DONE.g, DONE.b)
    local list = List()
    local runs, coins = 0, 0
    local info = {}
    for i, r in ipairs(list) do
        local rec = Today()[r.key]
        local kills, coin = 0, 0
        if rec then for _, b in pairs(rec.bosses) do kills = kills + 1; coin = coin + (b.coin or 0) end end
        local done = kills > 0 or (rec and rec.done) and true or false
        if done then runs = runs + 1 end
        coins = coins + coin
        local here = hereID and r.inst == hereID and (not r.fdr or not curKey or r.fdr == curKey)
        if here and r.routeId and DR then
            local ok, active = pcall(DR.GetActiveRoute, DR, r.fdr)
            here = not (ok and active and active.id) or active.id == r.routeId
        end
        local got, can = RowCoins(r, rec)
        info[i] = { rec = rec, kills = kills, coin = coin, done = done, here = here, got = got, can = can,
            full = (rec and rec.done) or (can > 0 and got >= can) }
    end
    local l = Line()
    local shut = Fold("today")
    y = Place(l, "zone", y, "오늘 던전", runs .. "/" .. #list, zr, zg, zb)
    l.sign:SetText(shut and "+" or "-")
    l.click = function() SetFold("today") end
    if not shut then
        for i, r in ipairs(list) do
            local s = info[i]
            local wk = WeeklyFor(r)
            local name = r.label .. (wk and (wk.got and " |cff73e673주간|r" or " |cff66ccff주간|r") or "")
            local right
            if s.rec and s.rec.done and s.kills == 0 then right = "직접 체크"
            elseif s.can > 0 then right = s.got .. "/" .. s.can
            else right = "" end
            local row = Line()
            if s.here then
                y = Place(row, "title", y, "> " .. name, right, Accent())
            elseif s.full then
                y = Place(row, "title", y, name, right, cr, cg, cb, 0.6)
            else
                y = Place(row, "title", y, name, right, tr, tg, tb)
            end
            row.r = r
            row.tip = DungeonTip
            row.click = function(self, button)
                if button == "RightButton" then
                    local rec = Slot(self.r.key)
                    rec.done = not rec.done or nil
                else
                    db.open = db.open or {}
                    db.open[self.r.key] = not db.open[self.r.key] or nil
                end
                Paint()
            end
            -- 보스 줄 = 지금 있는 던전 · 펼친 던전
            if s.here or (db.open and db.open[r.key]) then
                for bi, b in ipairs(r.bosses) do
                    local k = s.rec and s.rec.bosses[b.name]
                    local exp = BossCoin(b)
                    if k and (k.coin or 0) > 0 then
                        y = Place(Line(), "obj", y, "- " .. b.name, k.coin .. "/" .. math.max(k.coin, exp), cr, cg, cb, 0.6)
                    elseif exp == 0 then
                        y = Place(Line(), "obj", y, "- " .. b.name, "주화 없음", OBJ.r, OBJ.g, OBJ.b, 0.45)
                    elseif k then
                        y = Place(Line(), "obj", y, "- " .. b.name, "0/" .. exp .. " 안 주움", 1, 0.55, 0.25)
                    else
                        y = Place(Line(), "obj", y, "- " .. b.name, "0/" .. exp, OBJ.r, OBJ.g, OBJ.b)
                    end
                end
            end
            y = y + Cfg("customQuestSpacing", 4) - 2
        end
    end
    return y, runs, coins
end

Paint = function()
    if not frame or not frame:IsShown() or not me then return end
    used = 0
    local DR = FDR()
    local hereID = Here()
    local curKey = DR and DR.currentKey
    local zr, zg, zb = ZoneRGB()
    local hr, hg, hb = RGB("GetHeaderRGB", Accent())
    -- 바탕·선(엘스미어 퀘스트 목록 설정)
    frame.bg:SetColorTexture(Cfg("bgR", 0), Cfg("bgG", 0), Cfg("bgB", 0), Cfg("bgAlpha", 0.5))
    local lr, lg, lb = RGB("GetLineRGB", hr, hg, hb)
    local q = EQT()
    local la = q and q.GetLineAlpha and select(2, pcall(q.GetLineAlpha)) or 1
    frame.topLine:SetColorTexture(lr, lg, lb, type(la) == "number" and la or 1)
    frame.topLine:SetShown(Cfg("showTopLine", true) ~= false)
    StyleText(header.text, Cfg("headerFontSize", 13)); StyleText(header.sign, Cfg("headerFontSize", 13)); StyleText(header.count, Cfg("objectiveFontSize", 10))
    header.text:SetTextColor(hr, hg, hb); header.sign:SetTextColor(hr, hg, hb)
    header.count:SetTextColor(1, 1, 1, 0.5)
    header.sign:SetText(Fold("all") and "+" or "-")

    local y = HEADER_H + 1
    local runs, coins = 0, 0
    if not Fold("all") then
        y = WeeklyLines(y, zr, zg, zb)
        y, runs, coins = DungeonLines(y, zr, zg, zb, hereID, curKey)
        -- 끝 줄 = 주화 · 초기화
        local l = Line()
        y = Place(l, "obj", y + 2, ("받은 주화 %d · 가진 주화 %d"):format(coins, Have()), "초기화 " .. UntilReset(), OBJ.r, OBJ.g, OBJ.b, 0.55)
        l.tip = function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("빛바랜 언더마인화")
            GameTooltip:AddLine("52레벨 이상 던전 보스 · 보스마다 하루 한 번 · 마지막 보스 3개 · 중간 보스 없음", 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine("하루 = 오전 10시에 바뀜 · 쓰는 곳 = 무법항 픽스 시직스", 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end
        y = y + PAD - 2
    else
        -- 접힌 채 = 오늘 몇 곳 돌았나만
        for _, r in ipairs(List()) do
            local rec = Today()[r.key]
            if rec and (rec.done or next(rec.bosses)) then runs = runs + 1 end
        end
    end
    header.count:SetText(("오늘 %d곳"):format(runs))
    for i = used + 1, #lines do lines[i]:Hide() end
    frame:SetHeight(math.max(HEADER_H, y))
end

-- 위치 = 늘 왼쪽 위 모서리로 저장 · 접고 펼치면 머리는 그 자리, 아래로만 늘고 준다(12-08)
--   끌어 옮기면 게임이 가운데 등 아무 기준점이나 잡아서, 접을 때 창이 가운데로 오그라들었다
local function PinTop()
    local l, t = frame:GetLeft(), frame:GetTop()
    if not (l and t) then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
    db.pos = { "TOPLEFT", "BOTTOMLEFT", l, t }
end

local function Build()
    frame = CreateFrame("Frame", "SouledgeCoinFrame", UIParent)
    frame:SetWidth(Cfg("customWidth", 260))
    frame:SetHeight(HEADER_H)
    frame:SetFrameStrata("LOW")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    if db.pos then frame:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
    else frame:SetPoint("TOPRIGHT", UIParent, "RIGHT", -300, 260) end
    -- 옛 저장값(가운데 등 기준) = 한 번 왼쪽 위로 바꿔 둔다
    if not db.pos or db.pos[1] ~= "TOPLEFT" then C_Timer.After(0, function() pcall(PinTop) end) end
    frame.bg = frame:CreateTexture(nil, "BACKGROUND")
    frame.bg:SetAllPoints()
    frame.topLine = frame:CreateTexture(nil, "BORDER")
    frame.topLine:SetPoint("TOPLEFT"); frame.topLine:SetPoint("TOPRIGHT")
    frame.topLine:SetHeight(1)

    header = CreateFrame("Button", nil, frame)
    header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER_H)
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    header:RegisterForDrag("LeftButton")
    header.text = header:CreateFontString(nil, "OVERLAY")
    header.text:SetPoint("LEFT", PAD, 0)
    header.sign = header:CreateFontString(nil, "OVERLAY")
    header.sign:SetPoint("RIGHT", -PAD - 2, 1)
    header.count = header:CreateFontString(nil, "OVERLAY")
    header.count:SetPoint("RIGHT", header.sign, "LEFT", -6, -1)
    StyleText(header.text, 13); StyleText(header.sign, 13); StyleText(header.count, 10)
    header.text:SetText("언더마인 주화")
    header:SetScript("OnClick", function(_, button)
        if button == "RightButton" then M.Toggle(false); Say("숨김 — /주화 또는 미니맵 동전 단추로 다시") return end
        SetFold("all")
    end)
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        PinTop()
    end)
    header:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("언더마인 주화 · 주간 퀘스트")
        GameTooltip:AddLine("누르기 = 접기/펼치기 · 끌기 = 옮기기 · 오른쪽 클릭 = 숨기기", 0.7, 0.7, 0.7, true)
        GameTooltip:AddLine("던전 줄: 누르기 = 보스 펼치기 · 오른쪽 클릭 = 오늘 돎 직접 체크", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    header:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame:SetScript("OnShow", function() Paint() end)
    local acc = 0
    frame:SetScript("OnUpdate", function(_, e) acc = acc + e; if acc > 30 then acc = 0; Paint() end end)
end

function M.Toggle(show)
    if not db then return end
    if not frame then Build() end
    if show == nil then show = not frame:IsShown() end
    db.shown = show and true or false
    if show then frame:Show(); Paint() else frame:Hide() end
end


-- FDR 의 주간 퀘스트 창 끄기(한 번만 — 다시 켜고 싶으면 /fdr 설정에서)
local function QuietFDRWeekly()
    local DR = FDR()
    if not DR or db.fdrWeeklyOff or not DR.Weekly or not DR.Weekly.SetWanted then return end
    pcall(DR.Weekly.SetWanted, DR.Weekly, false)
    db.fdrWeeklyOff = true
    Say("Forever Dungeon Routes 의 주간 퀘스트 창을 껐습니다 — 이제 이 창 맨 위에 나옵니다")
end

SLASH_SOULEDGECOIN1 = "/주화"
SLASH_SOULEDGECOIN2 = "/stcoin"
SlashCmdList.SOULEDGECOIN = function(msg)
    if db and (msg or ""):match("알림") then
        db.alert = db.alert == false
        Say("보스 처치 뒤 주화 줍기 알림 = " .. (db.alert and "켜짐" or "꺼짐"))
        return
    end
    if db and (msg or ""):match("기록") then
        if (msg or ""):match("비우") then db.log = {}; Say("기록을 비웠습니다"); return end
        local L = db.log or {}
        Say(("기록 %d줄 (최근 15줄 · 전체는 /reload·접속 종료 뒤 파일에)"):format(#L))
        for i = math.max(1, #L - 14), #L do print("  " .. L[i]) end
        return
    end
    if db and (msg or ""):match("시험") then Shout("주화 줍기! 「시험 보스」 시체 — 빛바랜 언더마인화 3개"); return end
    M.Toggle()
end

ST.OnReady("언더마인 주화", function()
    CoinTrackerDB = CoinTrackerDB or {}
    db = CoinTrackerDB
    db.names = db.names or {}
    db.chars = db.chars or {}
    db.seen, db.wingOf, db.known, db.v2 = nil, nil, nil, nil -- 옛 판(구역 손으로 고르기) 값
    if db.shown == nil then db.shown = true end

    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("ENCOUNTER_END")
    f:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    f:RegisterEvent("BAG_UPDATE_DELAYED")
    f:RegisterEvent("QUEST_LOG_UPDATE")
    f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    f:RegisterEvent("LOOT_OPENED")
    local pending
    local function PaintSoon()
        if pending then return end
        pending = true
        C_Timer.After(0.5, function() pending = false; pcall(Paint) end)
    end
    f:SetScript("OnEvent", function(_, ev, a, b, c, d, e)
        if ev == "PLAYER_LOGIN" then
            local key, old = ST.CharKey() -- 12-17 이름 + 성(전엔 성만 다른 캐릭터가 한 줄을 같이 씀 → 그 줄은 버림)
            if old ~= key then db.chars[old] = nil end
            db.chars[key] = db.chars[key] or {}
            me = db.chars[key]
            if (me.v or 0) < 3 then me.days = {}; me.v = 3 end -- 줄 열쇠가 FDR 던전 열쇠로 바뀜(12-08) · 옛 시험 기록 비움
            pcall(BuildRows)
            haveCur, haveItem = CurCount(), ItemCount()
            C_Timer.After(2, function() pcall(QuietFDRWeekly) end)
            if db.shown then M.Toggle(true) end
            return
        end
        if not me then return end
        if ev == "LOOT_OPENED" then
            pcall(OnLootOpened)
            return
        end
        if ev == "ENCOUNTER_END" then
            pcall(Log, "전투 끝 · %s(번호 %s) · 난이도 %s · %d명 · %s", tostring(Plain(b)), tostring(Plain(a)), tostring(Plain(c)), tonumber(Plain(d)) or 0, Plain(e) == 1 and "성공" or "실패")
            if e == 1 then pcall(Kill, Plain(a), Plain(b)) end
        elseif ev == "CURRENCY_DISPLAY_UPDATE" then
            pcall(Recount)
        elseif ev == "BAG_UPDATE_DELAYED" then
            pcall(Recount); PaintSoon() -- 주간 아이템도 가방에서
        elseif ev == "PLAYER_ENTERING_WORLD" then
            haveCur, haveItem = CurCount(), ItemCount()
            quietUntil = GetTime() + 8
            pcall(Log, "화면 전환 · 화폐 %d · 가방 %d", haveCur, haveItem)
            C_Timer.After(3, PaintSoon) -- FDR 이 구역을 찾은 뒤
        else
            PaintSoon()
        end
    end)
end)
