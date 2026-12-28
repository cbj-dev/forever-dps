# 게임 클라이언트(한국어)가 받아 둔 아이템 이름 → bis-client-names.json
#  · 와우헤드 한국어판에 아직 없는 포에버 새 아이템 이름을 게임 이름 그대로 쓰려고 만든다
#  · 매일 도는 깃허브 작업에는 게임이 없다 → 이 PC 에서 가끔 돌리고 결과 파일을 커밋한다
#  · 담는 것 = 포에버 새 번호(20만 이상) 전부 + 비스 이름표(bis-names.json)에 있는 옛 번호
#  · npc · 세력 이름은 게임에서 확인한 것만 아래 표에 손으로 적는다
# 사용: py -3 -I -X utf8 scripts/client-names.py
import json, pathlib, re, struct

ROOT = pathlib.Path(__file__).resolve().parent.parent
CACHE = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/Cache/ADB/koKR/DBCache.bin")
ITEM_SPARSE, ITEM_SEARCH = 0x919BE54E, 0x198E28B5
OK = re.compile(r"^[가-힣0-9A-Za-z \-:'’·(),.!?%~&/]+$")
HANGUL = re.compile("[가-힣]")

NPC = {
    249787: "아나라 칠윈드", 249790: "정상의 수호자 반달라", 250070: "늙은 암울잠복자", 250074: "추적자 스틸윈드",
    250075: "심연의 가랄리스", 250076: "부패의 고대정령", 250077: "카스리스", 250078: "꿈결속자 니투스",
    250079: "발드루스 블랙쏜", 250081: "바엘로리안", 253861: "장로 민데렐", 256466: "야생왕",
    257638: "실베스트리스 더스크송", 259866: "슬픔의 샘", 259867: "한기포효", 259902: "공포직공 칼리스",
    259904: "장로 얽힌발톱", 259905: "라부스", 259906: "달리사", 259907: "아메스랙스", 259911: "델리나르 송우드",
    259912: "소냐 다크할로우", 259913: "움브리노스", 261811: "토렐",
    # 가이드 오타 번호(2559902 = 259902 · npc 5213 은 퀘스트 번호 · 278935 는 아이템 번호)
    2559902: "공포직공 칼리스", 5213: "퀘스트", 278935: "미상",
    # 가시 의회 네 명 = 한 전투(전리품도 하나) → 전투 이름으로
    250082: "가시 의회", 250083: "가시 의회", 250084: "가시 의회", 250085: "가시 의회",
}
FACTION = {2747: "나무껍질 땅굴", 2798: "검은창 공격대"}


def strings(data):
    out = []
    for part in data.split(b"\0"):
        for i in range(len(part)):  # 앞에 붙은 숫자 바이트를 떼고 읽는다
            try:
                t = part[i:].decode("utf8")
            except UnicodeDecodeError:
                continue
            t = re.sub(r"^[\x00-\x1f\x7f]+", "", t)
            if HANGUL.search(t) and OK.match(t):
                out.append(t)
            break
    return out


raw = CACHE.read_bytes()
sparse, search = {}, {}
pos = raw.find(b"XFTH", 4)
while pos >= 0 and raw[pos:pos + 4] == b"XFTH":
    table, rec, size = struct.unpack("<IiI", raw[pos + 16:pos + 28])
    data = raw[pos + 32:pos + 32 + size]
    pos += 32 + size
    into = sparse if table == ITEM_SPARSE else search if table == ITEM_SEARCH else None
    if into is not None and size and (s := strings(data)):
        into[rec] = s[-1]  # 설명이 앞, 이름이 맨 뒤

out_file = ROOT / "bis-client-names.json"
names = json.loads((ROOT / "docs/data/bis-names.json").read_text("utf8"))
old = json.loads(out_file.read_text("utf8")) if out_file.exists() else {}
want = {int(k[5:]) for k in names if k.startswith("item:")}
items = {i: search.get(i) or sparse[i] for i in sparse.keys() | search.keys() if i >= 200000 or i in want}
# 캐시는 패치 때 비워질 수 있다 → 예전에 받은 이름은 남긴다
res = {k: v for k, v in old.items() if k.startswith("item:")}
res.update({f"item:{i}": n for i, n in items.items()})
res.update({f"npc:{i}": n for i, n in NPC.items()})
res.update({f"faction:{i}": n for i, n in FACTION.items()})
key = lambda k: (k.split(":")[0], int(k.split(":")[1]))
out_file.write_text(json.dumps({k: res[k] for k in sorted(res, key=key)}, ensure_ascii=False, indent=0) + "\n", "utf8")
print("이름", len(res), "· 비스 아이템 중 게임 이름 있음", sum(f"item:{i}" in res for i in want), "/", len(want))
