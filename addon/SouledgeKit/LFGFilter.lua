-- 파티 찾기 모아보기 — /st 파찾
--   파티찾기 채널 글 중 고른 던전·내 단어가 든 것만 따로 창에 모은다.
--   역할 강조(12-08) = 탱·딜·힐 말에 역할 색(체크로 끄고 켬 · 기본 켬) · 같은 사람 같은 글 2분 안 반복 = 한 번만
--   이름 왼클릭 = 귓말(/w) · 오른클릭 = 기본 메뉴 · 아이템 링크 = 툴팁
--   모집 글(12-08) = 적어 둔 글 + 선입템 → 「복사」(Ctrl+C → 채팅에 붙여넣기) · /모집 · 반복 올리기는 12-09 은퇴(게임이 채널 자동 전송을 막는다)
local _, ST = ...
local M = {}
ST.LFG = M

-- 던전 묶음 = { 키, 칩 이름, 찾을 말(띄어쓰기 없이 · 소문자), 약한 말(혈장·혈투가 같이 있을 때만) }
local GROUPS = {
    { "strat", "스트라솔름", { "스트라", "스트랏", "정문", "후문", "공무", "남작", "strat" } },
    { "scholo", "스칼로맨스", { "스칼로", "스칼", "스콜", "scholo" } },
    { "ubrs", "첨탑 상층", { "상층", "첨탑상", "검첨상", "검상", "ubrs", "렌드" } },
    { "lbrs", "첨탑 하층", { "하층", "첨탑하", "검첨하", "검하", "lbrs" } },
    { "brd", "검은바위 나락", { "나락", "brd", "검나", "제왕", "황제" } },
    { "dme", "혈장 동쪽", { "혈장동", "혈동", "혈투동", "dme", "dm동", "알진", "히드로" }, { "동쪽", "동" } },
    { "dmw", "혈장 서쪽", { "혈장서", "혈서", "혈투서", "dmw", "dm서", "이몰타르", "토르텔" }, { "서쪽", "서" } },
    { "dmn", "혈장 북쪽", { "혈장북", "혈북", "혈투북", "dmn", "dm북", "공물", "고르독" }, { "북쪽", "북" } },
    { "st", "아탈학카르", { "아탈", "학카르", "신전" } },
    { "bfk", "검은아귀 요새", { "검은아귀", "검아" } },
    { "shaper", "구체자의 정원", { "구체자" } },
    { "mc", "화산 심장부", { "화심", "화산심장부", "mc" } },
    { "ony", "오닉시아", { "오닉", "ony" } },
}
local DM_BASE = { "혈장", "혈투", "dm" }
-- 던전 말이 속에 든 다른 이름(먼저 지우고 찾는다) — 발라스트라즈 ⊃ 스트라
local NOT_DUNGEON = { "발라스트라즈", "발나스트라즈" }
local LFG_CH = { "파티찾기", "파티 찾기", "lookingforgroup" }
-- 「더 찾을 말」 색(12-27 · 던전 말 = 강조색 · 역할 = 역할색 과 구분 = 금색)
local EXTRA_COL = "|cffffcc33"
-- 역할 강조(12-08 · 걸러내지 않고 색만) — 키 = db 체크 이름
local ROLES = {
    { key = "roleTank", label = "탱", words = { "탱커", "탱", "tank", "방전" }, col = "|cff59a0ff" },
    { key = "roleDps",  label = "딜", words = { "딜러", "딜", "dps" },          col = "|cffff6b52" },
    { key = "roleHeal", label = "힐", words = { "힐러", "힐", "healer", "heal" }, col = "|cff73ff59" },
}

local db, frame, smf, chips, body, miniBtn, icon
local recent = {}

-- 글자 — 칩 「찾을 말 더하기」 창(OpenAdder)도 쓰므로 맨 위에(아래에 두면 그 창이 nil 을 불러 오류였다 · 12-08)
local function NewFS(parent, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    ST.SkinIt("Font", fs)
    return fs
end

local function Accent()
    if EllesmereUI and EllesmereUI.GetAccentColor then
        local ok, r, g, b = pcall(EllesmereUI.GetAccentColor)
        if ok and r then return r, g, b end
    end
    return 0.05, 0.82, 0.61
end

local function Words(s)
    local out = {}
    for raw in tostring(s or ""):gmatch("[^,]+") do
        local w = raw:gsub("%s+", ""):lower()
        if w ~= "" then out[#out + 1] = w end
    end
    return out
end

-- 던전 하나의 찾는 말 = 기본 말 + 내가 칩에 더한 말(칩 오른쪽 클릭)
local function GroupWords(g)
    local mine = db.add and db.add[g[1]]
    if not mine or mine == "" then return g[3] end
    local out = {}
    for _, w in ipairs(g[3]) do out[#out + 1] = w end
    for _, w in ipairs(Words(mine)) do out[#out + 1] = w end
    return out
end

local function HasAny(t, list)
    for _, w in ipairs(list) do if t:find(w, 1, true) then return w end end
end

-- 글 하나 → 맞은 묶음 이름(없으면 nil)
local function Match(text)
    local plain = text:gsub("|H.-|h.-|h", " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local t = plain:lower():gsub("%s+", "")
    for _, w in ipairs(NOT_DUNGEON) do t = t:gsub(w, "") end
    local dm = HasAny(t, DM_BASE)
    local dmWing = false
    for _, g in ipairs(GROUPS) do
        local hit = HasAny(t, GroupWords(g)) or (g[4] and dm and HasAny(t, g[4]))
        if hit and g[4] then dmWing = true end
        if hit and db.sel[g[1]] then return g[2] end
    end
    -- 「혈장」만 있고 동·서·북을 안 적은 글 = 혈장 칩 중 하나라도 켜져 있으면
    if dm and not dmWing and (db.sel.dme or db.sel.dmw or db.sel.dmn) then return "혈장" end
    local w = HasAny(t, Words(db.extra))
    if w then return w end
end

-- 글 속 찾는 말에 색(띄어 써도 · 영문 대소문자 무시 · 아이템·이름 링크 안은 그대로)
local function UPat(word)
    local parts = {}
    for ch in word:gmatch("[\1-\127\194-\244][\128-\191]*") do
        if ch:match("^%a$") then parts[#parts + 1] = "[" .. ch:lower() .. ch:upper() .. "]"
        else parts[#parts + 1] = (ch:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
    end
    return table.concat(parts, "%s*")
end

local function HitWords(text)
    local plain = text:gsub("|H.-|h.-|h", " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local t = plain:lower():gsub("%s+", "")
    local dm = HasAny(t, DM_BASE)
    local list = {}
    local function add(w) if w ~= "" and t:find(w, 1, true) then list[#list + 1] = w end end
    for _, g in ipairs(GROUPS) do
        if db.sel[g[1]] then
            for _, w in ipairs(GroupWords(g)) do add(w) end
            if g[4] and dm then for _, w in ipairs(g[4]) do if #w > 3 then add(w) end end end
        end
    end
    if dm then for _, w in ipairs(DM_BASE) do add(w) end end
    local ext = {}
    for _, w in ipairs(Words(db.extra)) do add(w); ext[w] = true end
    table.sort(list, function(a, c) return #a > #c end)
    local out = {}
    for _, w in ipairs(list) do   -- 긴 말 먼저 · 이미 칠한 말 안의 짧은 말은 건너뜀
        local inside = false
        for _, o in ipairs(out) do if (type(o) == "table" and o[1] or o):find(w, 1, true) then inside = true break end end
        if not inside then out[#out + 1] = ext[w] and { w, EXTRA_COL } or w end
    end
    -- 역할 말 = { 말, 역할 색 } (켜 둔 역할만)
    for _, r in ipairs(ROLES) do
        if db[r.key] then
            for _, w in ipairs(r.words) do
                if t:find(w, 1, true) then out[#out + 1] = { w, r.col } end
            end
        end
    end
    return out
end

local function Highlight(text, words, col)
    if #words == 0 then return text end
    -- 한 조각 안에서 모든 말의 자리를 찾아 겹치는 자리는 합친 뒤 한 번에 칠한다
    local function paint(seg)
        local spans = {}
        for _, it in ipairs(words) do -- 말 = 글자(던전 색) 또는 { 말, 색 }(역할)
            local w, c = it, col
            if type(it) == "table" then w, c = it[1], it[2] end
            local pat, init = UPat(w), 1
            while true do
                local a, b = seg:find(pat, init)
                if not a then break end
                spans[#spans + 1] = { a, b, c }
                init = b + 1
            end
        end
        if #spans == 0 then return seg end
        table.sort(spans, function(x, y)
            if x[1] ~= y[1] then return x[1] < y[1] end
            return x[2] > y[2]
        end)
        local merged = { spans[1] }
        for i = 2, #spans do
            local last = merged[#merged]
            if spans[i][1] <= last[2] + 1 then
                if spans[i][2] > last[2] then last[2] = spans[i][2] end
            else merged[#merged + 1] = spans[i] end
        end
        local out, pos = {}, 1
        for _, m in ipairs(merged) do
            out[#out + 1] = seg:sub(pos, m[1] - 1)
            out[#out + 1] = (m[3] or col) .. seg:sub(m[1], m[2]) .. "|r"
            pos = m[2] + 1
        end
        out[#out + 1] = seg:sub(pos)
        return table.concat(out)
    end
    local out, pos = {}, 1
    while true do
        local s, e = text:find("|H.-|h.-|h", pos)
        out[#out + 1] = paint(s and text:sub(pos, s - 1) or text:sub(pos))
        if not s then break end
        out[#out + 1] = text:sub(s, e)
        pos = e + 1
    end
    return table.concat(out)
end

local function IsWatched(chName, baseName)
    local n = (tostring(baseName or "") .. " " .. tostring(chName or "")):lower()
    if HasAny(n, LFG_CH) then return true end
end

-------------------------------------------------------------------------------
-- 창
-------------------------------------------------------------------------------
local function AddLine(line, save)
    if smf then smf:AddMessage(line) end
    if save and M.OnLine then pcall(M.OnLine, line) end -- 전리품 창 「파찾」 탭(12-12)
    if save then
        db.hist = db.hist or {}
        db.hist[#db.hist + 1] = line
        while #db.hist > 80 do table.remove(db.hist, 1) end
    end
end

function M.Hist() return db and db.hist or {} end

local function PaintChips()
    if not chips then return end
    local r, g, b = Accent()
    for _, c in ipairs(chips) do
        local on = db.sel[c.key]
        if on then c.bg:SetColorTexture(r, g, b, 0.28); c.text:SetTextColor(1, 1, 1)
        else c.bg:SetColorTexture(1, 1, 1, 0.05); c.text:SetTextColor(0.55, 0.55, 0.55) end
        if c.mark then c.mark:SetText((db.add and db.add[c.key] and db.add[c.key] ~= "") and "+" or "") end
    end
end

-- 칩 오른쪽 클릭 → 그 던전에 찾을 말 더하기(쉼표로 · 비우면 지움)
local adder
function M.OpenAdder(chip, g)
    if not adder then
        adder = CreateFrame("Frame", nil, frame, "BackdropTemplate")
        adder:SetSize(330, 58)
        adder:SetFrameStrata("DIALOG")
        adder:EnableMouse(true)
        if ST.skin then ST.SkinIt("Panel", adder)
        else
            adder:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8x8", edgeFile = "Interface/Buttons/WHITE8x8", edgeSize = 1 })
            adder:SetBackdropColor(0.08, 0.08, 0.09, 0.98); adder:SetBackdropBorderColor(0, 0, 0, 1)
        end
        adder.label = NewFS(adder, "GameFontNormalSmall")
        adder.label:SetPoint("TOPLEFT", 10, -8)
        local e = CreateFrame("EditBox", nil, adder, "InputBoxTemplate")
        e:SetSize(300, 20)
        e:SetPoint("TOPLEFT", 14, -26)
        e:SetAutoFocus(false)
        ST.SkinIt("EditBox", e)
        adder.edit = e
        local function save()
            db.add = db.add or {}
            local v = (e:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
            db.add[adder.key] = v ~= "" and v or nil
            adder:Hide(); PaintChips()
        end
        e:SetScript("OnEnterPressed", save)
        e:SetScript("OnEscapePressed", function() adder:Hide() end)
        local hint = NewFS(adder, "GameFontDisableSmall")
        hint:SetPoint("TOPRIGHT", -10, -9)
        hint:SetText("Enter = 저장 · Esc = 취소")
    end
    adder.key = g[1]
    adder.label:SetText(g[2] .. "에 더할 말 (쉼표로)")
    adder.edit:SetText(db.add and db.add[g[1]] or "")
    adder:ClearAllPoints()
    adder:SetPoint("TOPLEFT", chip, "BOTTOMLEFT", 0, -2)
    adder:Show()
    adder.edit:SetFocus()
end

local function Check(parent, x, y, label, key)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(22, 22)
    c:SetPoint("TOPLEFT", x, y)
    ST.SkinIt("Checkbox", c)
    local t = NewFS(parent)
    -- 높이를 체크 칸과 같게 묶는다 — 세 글자가 같은 줄에 앉게(「딜」만 위로 보인다는 말 12-30 · 원인은 추정)
    t:SetPoint("TOPLEFT", c, "TOPRIGHT", 2, 0)
    t:SetHeight(22)
    t:SetJustifyV("MIDDLE")
    t:SetWordWrap(false)
    t:SetText(label)
    c:SetChecked(db[key] and true or false)
    c:SetScript("OnClick", function(self) db[key] = self:GetChecked() and true or false end)
    return c
end

-------------------------------------------------------------------------------
-- 모집 글 — 적어 둔 글을 고른 간격마다 파티찾기 채널에 올린다
--   게임이 채널 글은 사람이 직접 보내게 막는다(애드온이 보내거나 입력창에 써 넣으면 = 조용히 막힘 · 12-09 실측)
--   → 「올리기」 = 「/채널번호 글」 을 실은 애드온 보안 단추(한 번에 올라감 · 진짜 매크로 안 만듦 · MakeSecure) · 예비 = 누름 안에서 바로 보내기(PostDirect)
--   → 올라간 글이 채널에 보이면 반복 시작 · 고른 간격마다 단추가 반짝이고 소리 · 파티가 다 차거나 던전에 들어가면 저절로 멈춤
-------------------------------------------------------------------------------
local EVERY = { 30, 60, 120, 180, 300, 600 }
local P = { running = false, nextAt = 0, due = false, sent = 0 }
-- 도배 막이 — 한 번 올리면 LOCK_SEC 동안 「올리기」 단추가 글을 안 보낸다(단추 동작 없음 · 글 비움)
--   잠그는 때 = 단추를 뗀 순간(보안 동작이 끝난 뒤) + 채널에 내 글이 보인 순간(AfterPost)
--   ⚠ 전투 중엔 보안 단추를 못 바꾼다 → 전투 중 연타는 못 막는다
local LOCK_SEC = 30
local lockUntil = 0
local postEdit, postToggle, postEveryBtn, postNow

local function Say(msg) print("|cff0cd29f파찾|r " .. msg) end
local function Fmt(sec) sec = math.max(0, math.floor(sec + 0.5)); return ("%d:%02d"):format(math.floor(sec / 60), sec % 60) end
local function EveryText(s) return s < 60 and (s .. "초") or (math.floor(s / 60) .. "분") end

-- 선입 목록(12-13) = 선입템 10칸(2열 × 5행 · 「누가」 칸은 걷어냄) — db.res.list = { {item=}, … } (1~10)
local RES_N = 10
-- 「망토, 엘프 단검」 → 목록
local function ParseRes(text)
    local list = {}
    for w in tostring(text or ""):gmatch("[^,/]+") do
        w = ST.Trim(w)
        if w ~= "" and #list < RES_N then list[#list + 1] = { item = w } end
    end
    return list
end
-- 옛 목록(누가 · 무엇 두 칸) → 한 칸으로 합침(적은 글은 버리지 않는다 · 「전사 망토」)
local function MigrateRes(list)
    for i, r in pairs(list or {}) do
        if type(r) == "table" and r.who ~= nil then
            local who, item = ST.Trim(r.who or ""), ST.Trim(r.item or "")
            list[i] = { item = (who ~= "" and item ~= "") and (who .. " " .. item) or (item ~= "" and item or who) }
        end
    end
end
-- 적힌 칸만(빈 칸은 건너뜀)
local function ResRows()
    local out = {}
    for i = 1, RES_N do
        local r = db.res.list[i]
        local item = r and ST.Trim(r.item or "") or ""
        if item ~= "" then out[#out + 1] = { item = item } end
    end
    return out
end
-- 「망토 · 엘프 단검」
local function ResText()
    local t = {}
    for _, r in ipairs(ResRows()) do t[#t + 1] = r.item end
    return #t > 0 and table.concat(t, " · ") or nil
end

-- 보낼 채널 = 들어가 있는 채널 중 파티찾기만(공개·거래엔 안 올림 · 12-08)
--   찾는 길 셋(12-09 · 목록에서 못 찾아 시작이 안 되던 일) = ① 채널 목록 ② 이름으로 번호 묻기 ③ 그 채널 글이 들어올 때 본 번호
local function TargetChannels()
    local out, seen = {}, {}
    local function add(id) if type(id) == "number" and id > 0 and not seen[id] then seen[id] = true; out[#out + 1] = id end end
    -- ⓪ 번호 1~20 을 하나씩(12-09 · 7번 「파티찾기」를 목록 길로 못 찾던 일)
    if GetChannelName then
        for i = 1, 20 do
            local ok, id, n = pcall(GetChannelName, i)
            if ok and not ST.Secret(id) and not ST.Secret(n) and type(n) == "string" and HasAny(n:lower(), LFG_CH) then add(i) end
        end
    end
    if #out > 0 then return out end
    local list = { GetChannelList() }
    local step = (type(list[3]) == "boolean") and 3 or 2 -- 번호, 이름, (꺼짐) …
    for i = 1, #list, step do
        local id, n = list[i], list[i + 1]
        if not ST.Secret(id) and not ST.Secret(n) and HasAny(tostring(n or ""):lower(), LFG_CH) then add(id) end
    end
    if #out == 0 and GetChannelName then
        for _, n in ipairs(LFG_CH) do
            local id = GetChannelName(n)
            if not ST.Secret(id) then add(id) end
        end
    end
    if #out == 0 then add(P.lfgId) end
    return out
end

-- 「올리기」 = 파찾 창 안 모집 글 줄(12-09)
--   게임이 채널 글은 사람이 직접 보내게 막는다 → 누르면 채팅 입력 기록에 「/채널번호 글」이 들어가고 Enter · Alt+↑ · Enter = 올라감
--   올라간 것은 채널에 내 글이 보일 때 센다(그때부터 반복 · 다음 차례에 반짝임 + 소리)
local function PaintPost()
    if postEveryBtn then postEveryBtn:SetText(EveryText(db.post.every)) end
    local lockLeft = lockUntil - GetTime()
    if postNow and lockLeft > 0 then
        postNow:SetText(("방금 올림 %d초"):format(math.ceil(lockLeft)))
        if postNow.ag then postNow.ag:Stop(); postNow.glow:Hide() end
    elseif postNow then
        if not P.running then postNow:SetText("올리기")
        elseif P.due then postNow:SetText("지금 올리기")
        else postNow:SetText("올리기 " .. Fmt(P.nextAt - GetTime())) end
        if postNow.ag then
            if P.running and P.due then
                postNow.glow:Show(); if not postNow.ag:IsPlaying() then postNow.ag:Play() end
            else
                postNow.ag:Stop(); postNow.glow:Hide()
            end
        end
    end
    if postToggle then postToggle:SetEnabled(P.running) end
end

-- 실제로 나갈 글 = 적은 글 + 선입템(12-09)
--   글에 「선입」이 이미 있으면(「솔룸 후문 선입팟 …」) 템만 괄호로 → 「… 모십니다 (망토, 엘프 단검)」
--   없으면 「… (선입: 망토, 엘프 단검)」 · 글에 이미 적은 템은 또 붙이지 않는다
local function FinalPost()
    local msg = ST.Trim(db.post.msg)
    if msg == "" or not db.res.inPost then return msg end
    local items = {}
    for _, r in ipairs(ResRows()) do
        if not msg:find(r.item, 1, true) then items[#items + 1] = r.item end
    end
    if #items == 0 then return msg end
    local list = table.concat(items, ", ")
    if msg:find("선입", 1, true) then return msg .. " (" .. list .. ")" end
    return msg .. " (선입: " .. list .. ")"
end
M.FinalPost = FinalPost

-- 올릴 글 · 채널 (못 올리면 까닭을 말하고 nil)
local function BuildPost(quiet)
    local say = quiet and function() end or Say
    local msg = FinalPost()
    if msg == "" then say("모집 글이 비어 있습니다 — 파찾 창 「모집 글」 칸에 먼저 적으세요"); return end
    if #msg > 250 then say("모집 글이 너무 깁니다(채팅 한 줄 = 255바이트 · 한글 약 80자 · 선입템 포함)"); return end
    local chs = TargetChannels()
    if #chs == 0 then say("파티찾기 채널에 들어가 있지 않습니다 — /join 파티찾기 뒤 다시"); return end
    return msg, chs
end

local Tick
local function Stop(why)
    if not P.running then return end
    P.running, P.due = false, false
    if P.ticker then P.ticker:Cancel(); P.ticker = nil end
    PaintPost()
    if why then Say(("모집 멈춤 — %s (올린 글 %d번)"):format(why, P.sent)) end
end

-- 반복 시작 = 첫 글을 올린 순간(「올리기」 한 번 = 올리고 반복까지)
local function StartRepeat()
    if P.running then return end
    P.sent = 0
    local inInst, kind = IsInInstance()
    P.startInInst = inInst and (kind == "party" or kind == "raid")
    P.running, P.due = true, false
    if P.ticker then P.ticker:Cancel() end
    P.ticker = C_Timer.NewTicker(1, Tick)
    Say(("모집 반복 — %s마다 「지금 올리기」가 반짝이고 소리 · 누르면 올라감 · 그만 = 「멈춤」"):format(EveryText(db.post.every)))
end

-- 올린 뒤 — 4초 안에 채널에 내 글이 안 보이면 알린다(OnChannel 이 P.echo 를 켠다)
-- 12-09 반복 은퇴(「반복 문구를 하지 말고 복사할 수 있는 글을 만드는 방향으로」) — 올리기 = 한 번 · 다음은 사람이 다시 누르거나 「복사」
local function AfterPost(msg)
    P.sent = P.sent + 1
    P.lastMsg, P.echo = msg, false
    if M.LockPost then M.LockPost() end -- 도배 막이(이미 잠겼으면 그대로)
    C_Timer.After(4, function()
        if P.lastMsg == msg and not P.echo then
            Say("방금 모집 글이 파티찾기 채널에 안 보입니다 — 채널에서 말하기가 막혔거나(침묵·신규 계정 제한) 서버가 같은 글 반복을 걸렀을 수 있습니다")
        end
    end)
    PaintPost()
end

-- 바로 보내기(예비 길) — 보안 단추를 못 쓸 때(전투 중 · /모집)
--   리서치 12-09 = 채널 글은 「사람의 누름·키 입력 안」이면 애드온도 보낼 수 있다(warcraft.wiki.gg SendChatMessage = CHANNEL 은 하드웨어 이벤트 필요)
--   포에버 애드온 ForeverDungeonRoutes 도 같은 길(클릭 안에서 C_ChatInfo.SendChatMessage) · 타이머·이벤트 안에서는 막힌다
--   던전 「대화 잠금」(우두머리 전투 등 · InChatMessagingLockdown) 중엔 애드온 글이 막힌다 → 알림만
--   채널에 내 글이 보이면 OnChannel 이 AfterPost
local function PostDirect()
    if GetTime() < lockUntil then Say(("방금 올렸습니다 — %d초 뒤 다시(도배 막이)"):format(math.ceil(lockUntil - GetTime()))); return false end
    local msg, chs = BuildPost()
    if not msg then return false end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        Say("지금은 게임이 애드온 채팅을 막는 때입니다(던전 우두머리 전투 등) — 끝난 뒤 다시"); return false
    end
    P.pendingPost = msg
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    local ok = pcall(send, msg, "CHANNEL", nil, chs[1])
    if not ok then Say("보내지 못했습니다 — 직접 /" .. chs[1] .. " 뒤에 글을 쳐서 보내세요"); return false end
    if M.LockPost then M.LockPost() end
    return true
end

-- 한 번 누르면 바로 올리기(12-09 「걍 올리기 누르면 바로 글이 올라가는 게 아니네」)
--   애드온 코드는 채널에 글을 못 보낸다 · 사람이 누른 「보안 단추」는 된다(매크로 단추와 같은 길)
--   → 애드온의 보안 단추에 「/채널번호 모집 글」 을 직접 실어 둔다(macrotext · 진짜 와우 매크로는 만들지 않는다 · 12-09 「굳이 매크로를 만들어서」)
--     실어 두는 때 = 전투 밖 · 글이 바뀔 때만(0.25초마다 확인)
--   → 창의 「올리기」 위에 그 보안 단추를 덮는다(보이는 것 = 원래 단추 · 누르는 것 = 보안 단추)
--     보안 단추는 창의 자식이 아니다(자식이면 창이 「보호」돼 전투 중 열고 닫기·옮기기가 막힌다) → 0.25초마다 자리만 맞춤
--     누르기 직전 손대기(PreClick)는 쓰지 않는다 — 애드온 코드가 끼면 누름 전체가 「애드온 것」이 돼 막힌다(12-09 첫 시도 실패 원인으로 봄)
local postSecure, postBody
local function SyncPost()
    if InCombatLockdown() then return end
    local msg, chs = BuildPost(true)
    if msg then P.pendingPost = msg end -- 채널에 내 글이 보이면 = 올림(OnChannel → AfterPost)
    local locked = GetTime() < lockUntil
    local body = (not locked and msg) and ("/" .. chs[1] .. " " .. msg) or ""
    if not postSecure then postBody = body; return end
    if postSecure.locked ~= locked then
        postSecure:SetAttribute("type", (not locked) and "macro" or nil) -- 잠김 = 단추가 아무것도 안 함
        postSecure.locked = locked
    end
    if body ~= postBody then
        postSecure:SetAttribute("macrotext", body)
        postBody = body
    end
end

local function LockPost()
    if GetTime() < lockUntil then return end
    lockUntil = GetTime() + LOCK_SEC
    pcall(SyncPost) -- 바로 빈 단추로(전투 밖)
    PaintPost()
    C_Timer.After(LOCK_SEC + 0.1, function() pcall(SyncPost); PaintPost() end)
end
M.LockPost = LockPost

local function MakeSecure()
    postSecure = CreateFrame("Button", "SouledgeLFGPost", UIParent, "SecureActionButtonTemplate")
    -- 누를 때 · 뗄 때 둘 다(게임 설정 「키를 누를 때 실행」이면 보안 단추는 누를 때 일한다)
    postSecure:RegisterForClicks("AnyUp", "AnyDown")
    postSecure:SetAttribute("type", "macro")
    postSecure:SetAttribute("macrotext", postBody or "")
    local hl = postSecure:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.08)
    postSecure:SetScript("OnEnter", function(self)
        local fn = postNow and postNow:GetScript("OnEnter")
        if fn then fn(self) end
    end)
    postSecure:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- 뗀 순간 = 보안 동작(글 보내기)이 이미 끝났다 → 잠금(이 훅은 보안 동작 뒤에 돈다)
    postSecure:HookScript("OnClick", function(_, _, down)
        if down then return end
        GameTooltip:Hide()
        if not postSecure.locked and postBody and postBody ~= "" then LockPost() end
    end)
    postSecure:Hide()
end

local placed = {}
local function PlaceSecure()
    if InCombatLockdown() then return end
    if not postSecure then
        if not (frame and postNow) then return end
        MakeSecure()
    end
    local l = frame and frame:IsShown() and postNow and postNow:IsVisible() and postNow:GetLeft()
    if not l then if postSecure:IsShown() then postSecure:Hide() end; return end
    local sc = postNow:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y, w, h = l * sc, postNow:GetBottom() * sc, postNow:GetWidth() * sc, postNow:GetHeight() * sc
    local lv = postNow:GetFrameLevel() + 5
    if placed.x ~= x or placed.y ~= y or placed.w ~= w or placed.h ~= h or placed.lv ~= lv or not postSecure:IsShown() then
        postSecure:ClearAllPoints()
        postSecure:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
        postSecure:SetSize(w, h)
        postSecure:SetFrameStrata(frame:GetFrameStrata())
        postSecure:SetFrameLevel(lv)
        postSecure:Show()
        placed = { x = x, y = y, w = w, h = h, lv = lv }
    end
end

Tick = function()
    if not P.running then return end
    if db.post.fullStop and IsInGroup() and not IsInRaid() and GetNumGroupMembers() >= 5 then Stop("파티가 다 찼습니다"); return end
    local inInst, kind = IsInInstance()
    if inInst and (kind == "party" or kind == "raid") and not P.startInInst then Stop("던전에 들어왔습니다"); return end
    if not P.due and GetTime() >= P.nextAt then
        P.due = true
        if db.post.sound ~= false then PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master") end
        if not (frame and frame:IsShown()) and not P.told then
            P.told = true
            Say("모집 글 올릴 때 — 파찾 창 「지금 올리기」")
        end
    end
    PaintPost()
end

function M.PostToggle()
    if P.running then Stop("직접 멈춤") else Say("파찾 창 「올리기」를 누르면 올라가고 반복이 시작됩니다") end
end

-- 파찾 창의 「모집 글」 줄 = 글 · 간격 · 올리기 · 멈춤
-- 설정 줄 = 머리 x16 · 칸·단추·체크 상자 왼쪽 끝 = x88 (스킨 체크 상자는 안쪽 4px 들여 그려진다 → 상자 자리는 84)
local COL_X = 88
local function BuildPostRow(parent, y)
    local l = NewFS(parent, "GameFontNormalSmall")
    l:SetPoint("TOPLEFT", 16, y - 4)
    l:SetText("모집 글")

    local by = y - 26 -- 단추 줄 = 모집 글 칸 바로 아래

    -- 올리기 · 30초 잠금 · 반복 = 은퇴(12-09 「모집 글 옆에도 복사 버튼을 넣어서 문구 복사 편하게만」) — postNow 없음 → 보안 덮개(PlaceSecure)도 안 생김
    -- 복사(12-09) = 실제로 나갈 글(모집 글 + 선입템)이 골라진 칸 → Ctrl+C → 아무 채팅에 Ctrl+V
    local postCopy = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    postCopy:SetSize(64, 22)
    postCopy:SetPoint("TOPLEFT", COL_X, by + 1)
    postCopy:SetText("복사")
    ST.SkinIt("Button", postCopy)
    postCopy:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        local f = FinalPost()
        if f == "" then Say("모집 글이 비어 있습니다 — 「모집 글」 칸에 먼저 적으세요"); return end
        M.CopyText(self, "모집 글 복사 — Ctrl+C 로 복사해서 채팅에 붙여넣기", f)
    end)
    postCopy:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("모집 글 복사")
        GameTooltip:AddLine("글이 골라진 채로 뜹니다 → Ctrl+C → 채팅창에 Ctrl+V (파찾 · 길드 · 귓말 어디든)", 0.7, 0.7, 0.7, true)
        local f = FinalPost()
        if f ~= "" then GameTooltip:AddLine(f, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    postCopy:SetScript("OnLeave", function() GameTooltip:Hide() end)

    postEdit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    postEdit:SetHeight(20)
    postEdit:SetPoint("TOPLEFT", COL_X, y)
    postEdit:SetPoint("RIGHT", parent, "RIGHT", -16, 0)
    postEdit:SetAutoFocus(false)
    postEdit:SetMaxBytes(256)
    postEdit:SetText(db.post.msg or "")
    ST.SkinIt("EditBox", postEdit)
    postEdit:SetScript("OnTextChanged", function(self) db.post.msg = self:GetText() or "" end)
    postEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    postEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    postEdit:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("올릴 글 — 칸을 누른 채 Shift+클릭 = 아이템 링크 넣기")
        GameTooltip:AddLine("예: 솔룸 후문 선입팟 가실 딜 모십니다", 0.7, 0.7, 0.7, true)
        local f = FinalPost()
        if f ~= "" then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("실제로 나갈 글 (선입 목록 붙임):", 1, 0.82, 0)
            GameTooltip:AddLine(f, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    postEdit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    PaintPost()
end

-------------------------------------------------------------------------------
-- 선입 목록(12-08) — 선입팟을 짤 때 누가 · 무엇을 5줄로 적어 두고
--   「복사」 = 글을 골라 둔 칸 → Ctrl+C → 채팅에 붙여넣기(게임 밖 클립보드는 애드온이 못 만진다)
--      「[선입] 전사 망토 · 회드 엘프 단검」 한 줄(12-09 · 두 칸 → 한 칸)
--   파찾 창 오른쪽 위 카드에 바로 적는다(12-09) · 「모집 글 끝에 붙이기」 · /선입 = 파티에 바로 공지
-------------------------------------------------------------------------------
local resPanel, resCopy
local resEdits = {} -- 카드 칸(아이템 링크를 넣을 곳 찾기)

local function AnnounceLines()
    local head = "[선입] "
    local cur, lines = head, {}
    for _, r in ipairs(ResRows()) do
        local w = r.item
        local add = (cur == head and "" or " · ") .. w
        if #cur + #add > 250 and cur ~= head then lines[#lines + 1] = cur; cur = head .. w else cur = cur .. add end
    end
    lines[#lines + 1] = cur
    return lines
end

function M.Announce()
    if #ResRows() == 0 then Say("선입 목록이 비어 있습니다 — 파찾 창 오른쪽 위 「선입」에 먼저 적으세요"); return end
    if not IsInGroup() then Say("파티에 들어간 뒤 공지할 수 있습니다 — 선입: " .. ResText()); return end
    local chat = IsInRaid() and "RAID" or "PARTY"
    for _, l in ipairs(AnnounceLines()) do SendChatMessage(l, chat) end
end

-- 창 하나 = 제목 + 오른쪽 위 단추들(파찾 창 아래에 겹쳐 뜬다)
local function Popup(name, w, h, titleText)
    local p = CreateFrame("Frame", name, frame, "BackdropTemplate")
    p:SetFrameStrata("DIALOG")
    p:SetSize(w, h)
    p:EnableMouse(true)
    if ST.skin then ST.SkinIt("Panel", p)
    else
        p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        p:SetBackdropColor(0.05, 0.05, 0.06, 0.97); p:SetBackdropBorderColor(0, 0, 0, 1)
    end
    local t = NewFS(p, "GameFontNormal")
    t:SetPoint("TOPLEFT", 14, -12)
    t:SetText(titleText)
    p.title = t
    local x = CreateFrame("Button", nil, p, "UIPanelCloseButton")
    x:SetPoint("TOPRIGHT", -2, -2)
    ST.SkinIt("CloseButton", x)
    p:Hide()
    return p
end

-- 복사 창 = 고른 글 한 칸(12-09 · 파티용 · 모집용 두 칸을 하나로) · 칸을 누르면 전부 골라짐 → Ctrl+C
local function BuildCopy(anchor)
    local p = Popup("SouledgeLFGResCopy", 420, 78, "선입 복사 — Ctrl+C 로 복사해서 채팅에 붙여넣기")
    p:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
    p.boxes = {}
    for i = 1, 1 do
        local y = -40
        local e = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
        e:SetHeight(20)
        e:SetPoint("TOPLEFT", 20, y)
        e:SetPoint("RIGHT", p, "RIGHT", -14, 0)
        e:SetAutoFocus(false)
        ST.SkinIt("EditBox", e)
        -- 고칠 수 없게(글자를 치면 원래 글로 되돌림) · 누르면 전부 고름
        e:SetScript("OnTextChanged", function(self, user) if user then self:SetText(self.want or ""); self:HighlightText() end end)
        e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        e:SetScript("OnMouseUp", function(self) self:HighlightText() end)
        e:SetScript("OnEscapePressed", function() p:Hide() end)
        e:SetScript("OnEnterPressed", function() p:Hide() end)
        -- Ctrl+C 를 누르면 복사된 뒤 창을 닫는다
        e:SetScript("OnKeyUp", function(_, key) if key == "C" and IsControlKeyDown() then C_Timer.After(0.05, function() p:Hide() end) end end)
        p.boxes[i] = e
    end
    p:SetScript("OnHide", function() for _, e in ipairs(p.boxes) do e:ClearFocus() end end)
    return p
end

-- 복사 창 하나를 선입 · 모집 글이 같이 쓴다(12-09) — 누른 단추 아래에 · 제목만 바꿈
function M.CopyText(anchor, title, text, right)
    if not resCopy then resCopy = BuildCopy(anchor) end
    resCopy:ClearAllPoints()
    if right then resCopy:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
    else resCopy:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4) end
    if resCopy.title then resCopy.title:SetText(title) end
    for _, e in ipairs(resCopy.boxes) do e.want = text; e:SetText(text); e:SetCursorPosition(0) end
    resCopy:Show()
    resCopy.boxes[1]:SetFocus()
    resCopy.boxes[1]:HighlightText()
end

function M.CopyRes(anchor)
    if #ResRows() == 0 then Say("선입 목록이 비어 있습니다 — 파찾 창 오른쪽 위 「선입」에 먼저 적으세요"); return end
    M.CopyText(anchor, "선입 복사 — Ctrl+C 로 복사해서 채팅에 붙여넣기", table.concat(AnnounceLines(), " "), true)
end

-- 선입 카드(12-09 · 펼치는 창 → 파찾 창 오른쪽 위에 늘 보이게) = 선입템 10칸(2열 × 5행 · 12-13) + 복사 · 붙이기 · 비우기
local RES_W, RES_H = 280, 160
local function MiniBtn(parent, w, text)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 18)
    b:SetText(text)
    ST.SkinIt("Button", b)
    return b
end

local function BuildResCard(parent)
    local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    p:SetSize(RES_W, RES_H)
    p:SetPoint("TOPRIGHT", -16, -44)
    p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    p:SetBackdropColor(1, 1, 1, 0.03); p:SetBackdropBorderColor(1, 1, 1, 0.08)

    local t = NewFS(p, "GameFontNormalSmall")
    t:SetPoint("TOPLEFT", 10, -9)
    t:SetText("선입")

    local copy = MiniBtn(p, 48, "복사")
    copy:SetPoint("TOPRIGHT", -6, -5)
    copy:SetScript("OnClick", function() GameTooltip:Hide(); M.CopyRes(p) end)
    copy:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("선입 복사")
        GameTooltip:AddLine("선입 글이 골라진 채로 뜹니다 → Ctrl+C → 채팅에 Ctrl+V", 0.7, 0.7, 0.7, true)
        GameTooltip:AddLine("/선입 = 파티에 바로 공지", 0.55, 0.55, 0.55, true)
        GameTooltip:Show()
    end)
    copy:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- 왼쪽 열 = 1~5 · 오른쪽 열 = 6~10(Tab = 번호 차례)
    local order = {}
    local half = math.ceil(RES_N / 2)
    local colW = (RES_W - 20) / 2
    for i = 1, RES_N do
        local col, rowI = (i <= half) and 0 or 1, (i - 1) % half
        local x0, y = 10 + col * colW, -28 - rowI * 21
        local n = NewFS(p, "GameFontDisableSmall"); n:SetPoint("TOPRIGHT", p, "TOPLEFT", x0 + 13, y - 4); n:SetText(i)
        do
            local e = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
            e:SetHeight(20)
            e:SetPoint("TOPLEFT", x0 + 20, y)
            e:SetWidth(colW - 26)
            e:SetAutoFocus(false)
            e:SetMaxBytes(200)
            ST.SkinIt("EditBox", e)
            e.row, e.key = i, "item"
            e:SetScript("OnTextChanged", function(self)
                db.res.list[self.row] = db.res.list[self.row] or { item = "" }
                db.res.list[self.row].item = self:GetText() or ""
            end)
            e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
            e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
            e:SetScript("OnTabPressed", function(self)
                local back = IsShiftKeyDown()
                local nx = order[self.idx + (back and -1 or 1)] or order[back and #order or 1]
                nx:SetFocus()
            end)
            order[#order + 1] = e; e.idx = #order
            resEdits[#resEdits + 1] = e
        end
    end
    p.fill = function()
        for _, e in ipairs(resEdits) do
            local r = db.res.list[e.row]
            e:SetText(r and r[e.key] or "")
            e:SetCursorPosition(0)
        end
    end

    -- 아래 줄 = 모집 글에 붙이기 + 비우기
    local c = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    c:SetSize(18, 18)
    c:SetPoint("BOTTOMLEFT", 8, 7)
    ST.SkinIt("Checkbox", c)
    local fs = NewFS(p)
    fs:SetPoint("LEFT", c, "RIGHT", 3, 0)
    fs:SetText("모집 글 끝에 붙이기")
    c:SetChecked(db.res.inPost and true or false)
    c:SetScript("OnClick", function(self) db.res.inPost = self:GetChecked() and true or false end)
    c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("모집 글 끝에 선입템 붙이기")
        GameTooltip:AddLine("예: 솔룸 후문 선입팟 딜 모십니다 (망토, 엘프 단검)", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local clear = MiniBtn(p, 48, "비우기")
    clear:SetPoint("BOTTOMRIGHT", -6, 7)
    clear:SetScript("OnClick", function() db.res.list = {}; p.fill() end)
    p.fill()
    return p
end

SLASH_SOULEDGERES1 = "/선입"
SLASH_SOULEDGERES2 = "/stres"
SlashCmdList.SOULEDGERES = function(msg)
    if not db then return end
    msg = ST.Trim(msg)
    if msg ~= "" then -- /선입 망토, 엘프 단검 = 목록 바꾸기(쉼표로 나눔 · 10개까지)
        db.res.list = ParseRes(msg)
        if resPanel then resPanel.fill() end
        Say("선입 목록: " .. (ResText() or ""))
        return
    end
    M.Announce()
end

-- 모집 칸을 누른 채 아이템 Shift+클릭 = 링크를 그 칸에(채팅 입력창이 닫혀 있을 때 원래 함수는 아무 일도 안 한다)
local function HookLinks()
    local function put(link)
        if not link then return end
        if postEdit and postEdit:HasFocus() then postEdit:Insert(link)
        else for _, e in ipairs(resEdits) do if e:HasFocus() then e:Insert(link); return end end end
    end
    if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", put)
    elseif ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", put) end
end

SLASH_SOULEDGEPOST1 = "/모집"
SLASH_SOULEDGEPOST2 = "/stpost"
SlashCmdList.SOULEDGEPOST = function(msg)
    if not db then return end
    msg = ST.Trim(msg)
    if msg:match("^멈") or msg:lower() == "stop" then Stop("직접 멈춤"); return end
    if msg:match("^채널") then -- 진단 = 게임이 알려 주는 채널 목록 그대로
        local found = TargetChannels()
        Say("찾은 파티찾기 채널 = " .. (#found > 0 and table.concat(found, ", ") .. "번" or "없음"))
        local seen = {}
        for i = 1, 20 do
            local ok, id, n = pcall(GetChannelName, i)
            if ok and not ST.Secret(n) and n and n ~= "" then seen[#seen + 1] = i .. "=" .. tostring(n) end
        end
        Say("번호로 물어본 채널: " .. (#seen > 0 and table.concat(seen, " · ") or "없음"))
        local list, parts = { GetChannelList() }, {}
        for i = 1, select("#", GetChannelList()) do parts[#parts + 1] = ST.Secret(list[i]) and "(비밀)" or tostring(list[i]) end
        Say("채널 목록 값: " .. (#parts > 0 and table.concat(parts, ", ") or "없음"))
        Say("글에서 본 번호: " .. tostring(P.lfgId))
        return
    end
    -- /모집 = 모집 글 복사 창(12-09 올리기 은퇴)
    local f = FinalPost()
    if f == "" then Say("모집 글이 비어 있습니다 — 파찾 창 「모집 글」 칸에 먼저 적으세요"); return end
    if not (frame and frame:IsShown()) then M.Toggle() end
    M.CopyText(postEdit or frame, "모집 글 복사 — Ctrl+C 로 복사해서 채팅에 붙여넣기", f)
end

local W, H = 910, 480

local function Build()
    frame = CreateFrame("Frame", "SouledgeLFGFrame", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true); frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        db.pos = { p, rp, x, y }
    end)
    if db.pos then frame:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
    else frame:SetPoint("CENTER", 0, 80) end
    -- 크기 조절(오른쪽 아래 모서리를 끌기 · 너비는 칩 7개 + 선입 카드가 들어가는 910 이상)
    if db.size then frame:SetSize(math.max(W, db.size[1]), math.max(380, db.size[2])) end
    frame:SetResizable(true)
    if frame.SetResizeBounds then frame:SetResizeBounds(W, 380, 1800, 1200)
    elseif frame.SetMinResize then frame:SetMinResize(W, 380) end
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        db.size = { math.floor(frame:GetWidth() + 0.5), math.floor(frame:GetHeight() + 0.5) }
        local p, _, rp, x, y = frame:GetPoint()
        db.pos = { p, rp, x, y }
    end)
    if ST.skin then ST.SkinIt("Panel", frame)
    else
        frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        frame:SetBackdropColor(0.05, 0.05, 0.06, 0.94); frame:SetBackdropBorderColor(0, 0, 0, 1)
    end
    -- ESC 닫기 목록(UISpecialFrames)에 넣지 않는다 — 넣으면 월드맵을 열 때 같이 닫힌다(12-06) · 닫기 = X · 최소화
    frame:SetScript("OnShow", function()
        db.open, db.mini = true, false
        if icon then icon:Hide() end
        M.unread = 0; if M.OnUnread then pcall(M.OnUnread) end
    end)
    frame:SetScript("OnHide", function() db.open = false end)

    body = CreateFrame("Frame", nil, frame)
    body:SetAllPoints(frame)

    local title = NewFS(frame, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText("파티 찾기 모아보기")
    local sub = NewFS(body, "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("선택한 던전")

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    ST.SkinIt("CloseButton", close)

    -- 최소화 — 창을 접고 작은 아이콘(새 글 수 배지)만 남긴다
    miniBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    miniBtn:SetSize(56, 20)
    miniBtn:SetPoint("RIGHT", close, "LEFT", -4, 0)
    miniBtn:SetText("최소화")
    ST.SkinIt("Button", miniBtn)
    miniBtn:SetScript("OnClick", function() M.Minimize() end)
    miniBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("최소화 — 아이콘만 남기기")
        GameTooltip:AddLine("새 글이 오면 아이콘에 숫자가 붙습니다 · 아이콘을 누르면 다시 열림 · 다음 접속에도 그대로", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    miniBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    miniBtn:SetShown(not db.noIcon) -- 최소화 아이콘 끔(설정) = 단추도 숨김 · 닫기 = X 하나

    -- 던전 칩(눌러서 켜고 끄기) — 한 줄 6개 × 2줄
    chips = {}
    local cw, chh, gap = 80, 22, 4
    for i, g in ipairs(GROUPS) do
        local c = CreateFrame("Button", nil, body)
        c:SetSize(cw, chh)
        local col, row = (i - 1) % 7, math.floor((i - 1) / 7)
        c:SetPoint("TOPLEFT", 16 + col * (cw + gap), -44 - row * (chh + gap))
        c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints()
        c.text = NewFS(c); c.text:SetPoint("CENTER"); c.text:SetText(g[2])
        local hl = c:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        c.key = g[1]
        c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        c:SetScript("OnClick", function(self, button)
            GameTooltip:Hide()
            if button == "RightButton" then M.OpenAdder(self, g); return end
            db.sel[self.key] = not db.sel[self.key] or nil; PaintChips()
        end)
        c:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(g[2])
            GameTooltip:AddLine("찾는 말: " .. table.concat(g[3], ", "), 0.7, 0.7, 0.7, true)
            if g[4] then GameTooltip:AddLine("「혈장」과 같이 있을 때: " .. table.concat(g[4], ", "), 0.7, 0.7, 0.7, true) end
            local mine = db.add and db.add[g[1]]
            if mine and mine ~= "" then
                local r, gg, b = Accent()
                GameTooltip:AddLine("내가 더한 말: " .. mine, r, gg, b, true)
            end
            GameTooltip:AddLine("누르기 = 켜고 끄기 · 오른쪽 클릭 = 찾을 말 더하기", 0.5, 0.5, 0.5, true)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() GameTooltip:Hide() end)
        c.mark = NewFS(c, "GameFontDisableSmall")
        c.mark:SetPoint("TOPRIGHT", -2, -1)
        chips[#chips + 1] = c
    end
    PaintChips()

    -- 왼쪽 = 설정 줄들 · 오른쪽 위 = 선입 카드(12-09 · 줄 머리 x16 · 칸 x84 로 맞춤)
    local left = CreateFrame("Frame", nil, body)
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMRIGHT", body, "TOPRIGHT", -(RES_W + 16), -208)
    local function RowLabel(y, text, tip)
        local l = NewFS(left, "GameFontNormalSmall")
        l:SetPoint("TOPLEFT", 16, y - 4)
        l:SetText(text)
        return l
    end

    RowLabel(-104, "더 찾을 말")
    local ex = CreateFrame("EditBox", nil, left, "InputBoxTemplate")
    ex:SetHeight(20)
    ex:SetPoint("TOPLEFT", COL_X, -104)
    ex:SetPoint("RIGHT", left, "RIGHT", -16, 0)
    ex:SetAutoFocus(false)
    ex:SetText(db.extra or "")
    ST.SkinIt("EditBox", ex)
    local function saveEx(self) db.extra = self:GetText() or "" end
    ex:SetScript("OnEnterPressed", function(self) saveEx(self); self:ClearFocus() end)
    ex:SetScript("OnEditFocusLost", saveEx)
    ex:SetScript("OnEscapePressed", function(self) self:SetText(db.extra or ""); self:ClearFocus() end)
    ex:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("던전 상관없이 찾을 말 (쉼표로)")
        GameTooltip:AddLine("한 던전에만 붙일 말 = 위 던전 칩을 오른쪽 클릭", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    ex:SetScript("OnLeave", function() GameTooltip:Hide() end)

    BuildPostRow(left, -130)

    RowLabel(-184, "역할 강조")
    for i, r in ipairs(ROLES) do
        Check(left, COL_X - 4 + (i - 1) * 60, -183, r.col .. r.label .. "|r", r.key)
    end
    resPanel = BuildResCard(body)

    local sep = body:CreateTexture(nil, "ARTWORK")
    sep:SetPoint("TOPLEFT", 12, -214); sep:SetPoint("TOPRIGHT", -12, -214); sep:SetHeight(1)
    sep:SetColorTexture(1, 1, 1, 0.08)
    local logT = NewFS(body, "GameFontDisableSmall")
    logT:SetPoint("TOPLEFT", 16, -224)
    logT:SetText("모인 글 · 이름 누르기 = 귓말")
    local clear = MiniBtn(body, 56, "비우기")
    clear:SetPoint("TOPRIGHT", -16, -220)
    clear:SetScript("OnClick", function() db.hist = {}; if smf then smf:Clear() end end)

    smf = CreateFrame("ScrollingMessageFrame", nil, frame)
    smf:SetPoint("TOPLEFT", 16, -244)
    smf:SetPoint("BOTTOMRIGHT", -22, 18)
    smf:SetFontObject(ChatFontNormal)
    smf:SetJustifyH("LEFT")
    smf:SetFading(false)
    smf:SetMaxLines(200)
    smf:SetHyperlinksEnabled(true)
    smf:EnableMouseWheel(true)
    smf:SetScript("OnMouseWheel", function(self, d)
        if d > 0 then self:ScrollUp() else self:ScrollDown() end
    end)
    smf:SetScript("OnHyperlinkClick", function(self, link, text, button)
        local name = link:match("^player:([^:]+)")
        if name and button == "LeftButton" and not IsModifiedClick() then
            local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
            if open then open("/w " .. name .. " ") end
            return
        end
        pcall(SetItemRef, link, text, button, self)
    end)
    smf:SetScript("OnHyperlinkEnter", function(self, link)
        if link:match("^item:") then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            pcall(GameTooltip.SetHyperlink, GameTooltip, link)
            GameTooltip:Show()
        end
    end)
    smf:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    for _, l in ipairs(db.hist or {}) do smf:AddMessage(l) end
    frame:Hide() -- 새 창은 보이는 채로 생긴다 → 닫아 두고 부른 쪽이 연다
end

-- 최소화 아이콘 — 끌어서 옮김 · 왼쪽 클릭 = 창 열기 · 오른쪽 클릭 = 닫기(아이콘도 치움)
local function PaintIcon()
    if not icon then return end
    local n = M.unread or 0
    icon.badge:SetText(n > 0 and (n > 99 and "99+" or tostring(n)) or "")
    icon.badgeBg:SetShown(n > 0)
end

local function BuildIcon()
    icon = CreateFrame("Button", "SouledgeLFGMiniIcon", UIParent)
    icon:SetSize(36, 36)
    icon:SetFrameStrata("MEDIUM")
    icon:SetClampedToScreen(true)
    icon:SetMovable(true)
    icon:RegisterForDrag("LeftButton")
    icon:RegisterForClicks("AnyUp")
    local border = icon:CreateTexture(nil, "BACKGROUND"); border:SetAllPoints(); border:SetColorTexture(0, 0, 0, 1)
    local tex = icon:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 1, -1); tex:SetPoint("BOTTOMRIGHT", -1, 1)
    tex:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking")
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local hl = icon:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.15)
    icon.badgeBg = icon:CreateTexture(nil, "OVERLAY", nil, 6)
    icon.badgeBg:SetColorTexture(0.85, 0.15, 0.15, 0.95)
    icon.badge = icon:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    icon.badge:SetDrawLayer("OVERLAY", 7)
    icon.badge:SetPoint("TOPRIGHT", 4, 4)
    icon.badgeBg:SetPoint("TOPLEFT", icon.badge, "TOPLEFT", -3, 1)
    icon.badgeBg:SetPoint("BOTTOMRIGHT", icon.badge, "BOTTOMRIGHT", 3, -1)
    icon:SetScript("OnDragStart", icon.StartMoving)
    icon:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        db.iconPos = { p, rp, x, y }
    end)
    icon:SetScript("OnClick", function(self, button)
        GameTooltip:Hide()
        if button == "RightButton" then
            db.mini = false; self:Hide()
        else
            if not frame then Build() end
            frame:Show()
        end
    end)
    icon:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("파티 찾기 모아보기")
        local n = M.unread or 0
        if n > 0 then GameTooltip:AddLine(("새 글 %d개"):format(n), 1, 0.82, 0) end
        GameTooltip:AddLine("누르기 = 창 열기 · 오른쪽 클릭 = 닫기 · 끌기 = 옮기기", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    icon:Hide()
end

local function ShowIcon()
    if not icon then BuildIcon() end
    icon:ClearAllPoints()
    if db.iconPos then
        icon:SetPoint(db.iconPos[1], UIParent, db.iconPos[2], db.iconPos[3], db.iconPos[4])
    elseif frame and frame:GetRight() then
        -- 처음엔 창 오른쪽 위 자리에
        icon:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", frame:GetRight(), frame:GetTop())
    else
        icon:SetPoint("CENTER", 0, 200)
    end
    PaintIcon()
    icon:Show()
end

function M.Minimize()
    if db.noIcon then if frame then frame:Hide() end; return end
    db.mini = true
    if frame then frame:Hide() end
    db.mini = true -- OnHide 가 지우지 않지만 순서를 분명히
    ShowIcon()
end

-- 최소화 아이콘 켜고 끄기(설정 창) — 끄면 떠 있는 아이콘·최소화 단추를 치운다
--   새 글 수는 미니맵 단추 · 데이터바 「Souledge 파찾」에 그대로 뜬다
function M.SetIcon(on)
    if not db then return end
    db.noIcon = not on or nil
    if db.noIcon then
        db.mini = false
        if icon then icon:Hide() end
    end
    if miniBtn then miniBtn:SetShown(not db.noIcon) end
end

M.unread = 0 -- 창을 닫아 둔 사이 들어온 새 글 수(바로가기 아이콘 숫자)
function M.Toggle()
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() else frame:Show() end
end

-------------------------------------------------------------------------------
-- 채널 글 받기
-------------------------------------------------------------------------------
-- 글쓴이 직업 색(12-09) — 채널 글의 GUID → 직업 · 모르면 금색
local function ClassHex(guid)
    if type(guid) ~= "string" or ST.Secret(guid) or guid == "" or not GetPlayerInfoByGUID then return "ffd200" end
    local ok, _, cls = pcall(GetPlayerInfoByGUID, guid)
    if not ok or type(cls) ~= "string" or ST.Secret(cls) then return "ffd200" end
    local c = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(cls)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls])
    if not (c and c.r) then return "ffd200" end
    return ("%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end

local function OnChannel(text, author, chName, baseName, chIndex, guid)
    if not ST.Secret(chIndex) and type(chIndex) == "number" and chIndex > 0
        and not ST.Secret(chName) and not ST.Secret(baseName)
        and HasAny((tostring(baseName or "") .. " " .. tostring(chName or "")):lower(), LFG_CH) then
        P.lfgId = chIndex -- 파티찾기 채널 번호(모집 글 보낼 곳 · 목록에서 못 찾을 때)
    end
    if ST.Secret(text) or ST.Secret(author) then return end
    if type(text) ~= "string" or type(author) ~= "string" then return end
    if P.lastMsg and text == P.lastMsg then P.echo = true end -- 내 모집 글이 채널에 올라왔다
    if P.pendingPost and IsWatched(chName, baseName) and Ambiguate(author, "none") == UnitName("player") then
        P.pendingPost = nil -- 「올리기」로 넣은 글을 보냈다(조금 고쳐 보내도 셈)
        AfterPost(text); P.echo = true
    end
    if not db.on then return end
    if not IsWatched(chName, baseName) then return end
    local label = Match(text)
    if not label then return end
    local key = author .. "\1" .. text
    local now = GetTime()
    if recent[key] and now - recent[key] < 120 then return end
    recent[key] = now
    local short = Ambiguate and Ambiguate(author, "none") or author
    local r, g, b = Accent()
    local tag = ("|cff%02x%02x%02x[%s]|r"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), label)
    local col = ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
    local okH, shown = pcall(Highlight, text, HitWords(text), col)
    AddLine(("|cff7a7a7a%s|r %s |Hplayer:%s|h|cff%s%s|r|h: %s"):format(date("%H:%M"), tag, author, ClassHex(guid), short, okH and shown or text), true)
    if not (frame and frame:IsShown()) then
        M.unread = (M.unread or 0) + 1
        pcall(PaintIcon)
        if M.OnUnread then pcall(M.OnUnread) end
    end
end

ST.OnReady("파티 찾기", function()
    LFGFilterDB = LFGFilterDB or {}
    db = LFGFilterDB
    db.post = db.post or {}
    db.post.btnPos = nil -- 따로 떠 있던 「모집 글 올리기」 단추 자리(12-09 · 창 안으로 옮김)
    for k, v in pairs({ msg = "", every = 120, ch = "lfg", fullStop = true }) do if db.post[k] == nil then db.post[k] = v end end
    db.res = db.res or {}
    if db.res.inPost == nil then db.res.inPost = true end
    db.res.remind, db.res.btnPos = nil, nil -- 「던전 들어가면 공지 단추」 걷어냄(12-08 · 복사 단추로)
    if not db.res.list then db.res.list = ParseRes(db.res.msg) end -- 옛 한 줄 메모(12-08 첫 판) → 목록
    MigrateRes(db.res.list) -- 옛 「누가 · 무엇」 두 칸 → 한 칸(12-13)
    db.res.msg = nil
    pcall(HookLinks)
    local DEF = { on = true, roleTank = true, roleDps = true, roleHeal = true, extra = "" }
    db.sound, db.wide, db.healOnly = nil, nil, nil -- 새 글 소리 · 공개·거래 채널 · 힐러 글만 = 없앰(12-08 · 반복 광고라 쓸모없음)
    db.exclude = nil -- 뺄 말 기능 없앰(12-06)
    for k, v in pairs(DEF) do if db[k] == nil then db[k] = v end end
    if db.sel and db.sel.dm ~= nil then   -- 혈투 한 칩 → 동·서·북 세 칩 · 마라우돈 뺌(12-06)
        if db.sel.dm then db.sel.dme, db.sel.dmw, db.sel.dmn = true, true, true end
        db.sel.dm, db.sel.mara = nil, nil
    end
    if not db.sel then
        db.sel = {}
        for _, g in ipairs(GROUPS) do
            if g[1] ~= "mc" and g[1] ~= "ony" then db.sel[g[1]] = true end
        end
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("CHAT_MSG_CHANNEL")
    ev:SetScript("OnEvent", function(_, _, text, author, _, chName, _, _, _, chIndex, baseName, _, _, guid)
        pcall(OnChannel, text, author, chName, baseName, chIndex, guid)
    end)
    -- 「올리기」 = 보안 단추 글·자리 맞추기(0.25초) — 둘 다 전투 밖에서만
    local n = 0
    C_Timer.NewTicker(0.25, function()
        n = n + 1
        pcall(SyncPost)
        pcall(PlaceSecure)
    end)
    -- 지난번에 창을 켜 둔 채 끝냈으면 다시 띄운다(주로 「작게」로 늘 켜 두는 경우)
    db.miniSize = nil -- 「작게」 판(12-06) 값
    if db.open then C_Timer.After(1, function() if not frame then Build() end; frame:Show() end)
    elseif db.mini and not db.noIcon then C_Timer.After(1, ShowIcon) end
    -- 오래된 반복 기억 정리
    C_Timer.NewTicker(300, function()
        local now = GetTime()
        for k, t in pairs(recent) do if now - t > 300 then recent[k] = nil end end
    end)
end)
