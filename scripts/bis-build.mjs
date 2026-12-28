// BiS 2단계 — 와우헤드 가이드 표를 화면용 자료로 만든다.
//  · 이름 = 와우헤드 한국어(포에버 → 클래식 → 가이드 영문 순) · 받은 이름은 docs/data/bis-names.json 에 쌓아 두고 새 것만 받는다
//  · 등급 = 가이드 글자(BiS · Great · Good · Option …)를 네 단계로 · 나머지 글자(Technical · vs Undead …)는 꼬리표
//  · 던전 = 와우헤드 지역 정보의 「유형: 던전·공격대」 또는 「위치:」(인스턴스) · 링크 없는 「(Scholomance)」 꼴 글자도 알아본다
//  · 가이드 내용이 그대로면 bis.json 을 바꾸지 않는다(커밋 없음)
// 사용: node scripts/bis-build.mjs <bis-raw.json> <docs/data 폴더>
import fs from 'node:fs';
import path from 'node:path';

const [rawFile, dataDir] = process.argv.slice(2);
const raw = JSON.parse(fs.readFileSync(rawFile, 'utf8'));
const namesFile = path.join(dataDir, 'bis-names.json');
const names = fs.existsSync(namesFile) ? JSON.parse(fs.readFileSync(namesFile, 'utf8')) : {};
const WINGS = JSON.parse(fs.readFileSync(new URL('../bis-wings.json', import.meta.url), 'utf8'));

// ---------- 한글 이름 받기 ----------
const strip = (h) => (h || '').replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim();
async function tip(env, type, id) {
  for (let a = 0; a < 3; a++) {
    try {
      const r = await fetch(`https://nether.wowhead.com/${env}/tooltip/${type}/${id}?locale=1`, { headers: { 'User-Agent': 'forever-dps (github.com/cbj-dev/forever-dps)' } });
      if (r.status === 404) return null;
      if (!r.ok) throw new Error('http ' + r.status);
      return await r.json();
    } catch (e) { await new Promise((s) => setTimeout(s, 1000 * (a + 1))); }
  }
  return null;
}
const untranslated = (n) => !n || /^\[.*\]$/.test(n) || !/[가-힣]/.test(n);
async function lookup(type, id, en) {
  let j = await tip('forever', type, id);
  let name = j?.name;
  // 포에버에 한글이 없으면 클래식 → 불타는 성전(옛 퀘스트 한글 이름이 여기에 남아 있다)
  for (const env of ['classic', 'tbc']) {
    if (!untranslated(name)) break;
    const c = await tip(env, type, id);
    if (c && !untranslated(c.name)) { name = c.name; j = { ...c, quality: j?.quality ?? c.quality, icon: j?.icon || c.icon }; }
  }
  const v = { ko: untranslated(name) ? '' : name, en, tried: 2 };
  if (type === 'item') { v.q = j?.quality ?? null; v.icon = j?.icon || ''; }
  if (type === 'zone') {
    const t = strip(j?.tooltip);
    v.kind = /유형:\s*공격대/.test(t) ? 'raid' : /유형:\s*던전/.test(t) || (/위치:/.test(t) && !/유형:\s*(도시|전장)/.test(t)) ? 'dungeon' : 'world';
  }
  return v;
}

// 가이드 글에 덜 그려진 「npc=9816]」 꼴 = 링크로 되살린다
for (const g of raw.guides) for (const t of g.tables) for (const row of t.rows) for (const c of row.slice(1)) if (Array.isArray(c))
  for (const p of c) p.text = p.text.replace(/\[?(npc|zone|item|quest)=(\d+)\]?/g, (m, type, id) => { p.ents.push({ type, id: +id, name: '' }); return `{${p.ents.length - 1}}`; });
const want = new Map();
for (const g of raw.guides) for (const t of g.tables) for (const row of t.rows) for (const c of row.slice(1)) if (Array.isArray(c))
  for (const p of c) for (const e of p.ents) { const k = `${e.type}:${e.id}`; if (!want.has(k)) want.set(k, e); }
// 지역 링크가 없는 던전 글자도 이름표가 필요하다 — 가이드에 한 번이라도 링크로 나온 지역이면 이름으로 찾는다
// 한글이 없던 것은 받는 곳을 늘린 판(tried 2)으로 한 번 더
const todo = [...want].filter(([k]) => !names[k] || (!names[k].ko && (names[k].tried || 0) < 2));
console.log(`names: have ${Object.keys(names).length} · new ${todo.length}`);
for (let i = 0; i < todo.length; i += 8) {
  await Promise.all(todo.slice(i, i + 8).map(async ([k, e]) => { names[k] = await lookup(e.type, e.id, e.name); }));
  if (i % 200 === 0) console.log('  names', i, '/', todo.length);
}
// ---------- 진영(사이트 = 호드 친구들만 본다 · 12-09) ----------
// 아이템 툴팁의 「요구 평판」 세력 · PvP 세트 이름으로 얼라(A)·호드(H) 전용을 가린다 · 못 가리면 ''(둘 다)
const A_REP = /(테라모어 원정군|은빛날개 파수대|아라소르 연맹|스톰파이크 경비대|스톰윈드|아이언포지|다르나서스|놈리건|엑소다르|와일드해머)/;
const H_REP = /(검은창 공격대|검은창 트롤|전쟁노래 정찰대|포세이큰 파멸단|서리늑대 부족|오그리마|썬더 블러프|언더시티|은달)/;
function facOfTip(j) {
  const t = strip(j?.tooltip);
  const rep = [...t.matchAll(/([가-힣A-Za-z' ]+?) - (?:중립|약간 우호적|우호적|매우 우호적|확고한 동맹|우호|존경)/g)].map((m) => m[1].trim()).join(' ');
  // 두 진영 평판이 다 적힌 것(알터랙 상인 템 = 스톰파이크 또는 서리늑대) = 둘 다
  const a = A_REP.test(rep), h = H_REP.test(rep);
  if (a && !h) return 'A';
  if (h && !a) return 'H';
  if (/(야전사령관|대원수)의 [가-힣 ]+\(\d+\/\d+\)/.test(t)) return 'A';
  if (/(장군|대족장)의 [가-힣 ]+\(\d+\/\d+\)/.test(t)) return 'H';
  return '';
}
const facTodo = [...want].filter(([k]) => k.startsWith('item:') && names[k] && names[k].fac === undefined);
console.log(`faction: new ${facTodo.length}`);
for (let i = 0; i < facTodo.length; i += 8) {
  await Promise.all(facTodo.slice(i, i + 8).map(async ([k, e]) => { const j = await tip('forever', 'item', e.id); if (j) names[k].fac = facOfTip(j); }));
}
// 영문 이름은 가이드 쪽이 최신 → 늘 덮어쓴다
for (const [k, e] of want) if (names[k] && e.name) names[k].en = e.name;
fs.mkdirSync(dataDir, { recursive: true });
fs.writeFileSync(namesFile, JSON.stringify(Object.fromEntries(Object.entries(names).sort()), null, 0).replace(/},"/g, '},\n"'));

// ---------- 등급 ----------
const NOTE_KO = [
  [/technical and realistic/i, '이론·현실 모두'], [/technical/i, '이론상'], [/realistic/i, '현실적'],
  [/pure single target/i, '순수 단일'], [/when aoe involved|aoe tanking|aoe|option for aoe/i, '광역'],
  [/(vs|against|agaisnt) undead/i, '언데드 상대'], [/(vs|against|agaisnt) humanoids/i, '인간형 상대'], [/against dragonkin/i, '용족 상대'],
  [/against naga & satyrs/i, '나가·사티로스 상대'], [/against furbolgs/i, '퍼볼그 상대'],
  [/marsh and swamp/i, '늪지대'], [/grassland and forest/i, '초원·숲'],
  [/defensive/i, '방어'], [/offensive/i, '공격'], [/\bhit\b/i, '적중'], [/2-set/i, '2세트'], [/\bset\b/i, '세트'], [/mp5/i, '5초당 마나'], [/\bhp\b/i, '생명력'],
  [/on-use/i, '사용 효과'], [/proc/i, '발동'], [/passive/i, '지속'], [/situational/i, '상황'], [/alliance/i, '얼라'], [/horde/i, '호드'],
  [/\btype\b/i, '종류'], [/shadow/i, '암흑'], [/fire/i, '화염'], [/again/i, ''],
];
function tierOf(label) {
  const s = label.replace(/\s+/g, ' ').trim();
  const l = s.toLowerCase();
  let tier = 4;
  if (/near bis|alternative bis/.test(l)) tier = 2;
  else if (/\bbis\b/.test(l)) tier = 1;
  else if (/great/.test(l)) tier = 2;
  else if (/good|decent|okay/.test(l)) tier = 3;
  const notes = [];
  if (/near bis/.test(l)) notes.push('BiS 근접');
  if (/alternative bis/.test(l)) notes.push('대안 BiS');
  if (/situational/.test(l) && tier === 1) notes.push('상황');
  for (const [re, ko] of NOTE_KO) if (re.test(l) && ko && !notes.includes(ko)) notes.push(ko);
  // 「이론·현실 모두」면 이론상·현실적은 뺀다
  const n = notes.includes('이론·현실 모두') ? notes.filter((x) => x !== '이론상' && x !== '현실적') : notes;
  return { tier, note: n.filter((x) => x !== '상황' || tier === 1 || !/^option|optional/.test(l)).join(' · '), label: s };
}

// ---------- 부위 ----------
function slotOf(head) {
  const h = head.toLowerCase();
  const table = [
    [/head/, 'HEAD', ''], [/shoulder/, 'SHOULDER', ''], [/back|cloak/, 'BACK', ''], [/chest/, 'CHEST', ''], [/wrist/, 'WRIST', ''],
    [/hand armor|gloves/, 'HANDS', ''], [/waist|belt/, 'WAIST', ''], [/leg armor|legs/, 'LEGS', ''], [/feet|boots/, 'FEET', ''],
    [/neck/, 'NECK', ''], [/ring/, 'RING', ''], [/trinket/, 'TRINKET', ''],
    [/two-handed/, 'MAIN', '양손 무기'], [/non-dagger/, 'MAIN', '주장비(단검 아님)'], [/dagger/, 'MAIN', '주장비(단검)'],
    [/main-hand/, 'MAIN', '주장비'], [/one-handed/, 'MAIN', '한손 무기'],
    [/off[- ]?hands?/, 'OFF', '보조장비'], [/shield/, 'OFF', '방패'],
    [/wand/, 'RANGED', '마법봉'], [/idol/, 'RANGED', '우상'], [/libram/, 'RANGED', '성서'], [/totem/, 'RANGED', '토템'], [/relic/, 'RANGED', '성물'],
    [/ranged/, 'RANGED', '원거리 무기'], [/weapons?/, 'MAIN', '무기'],
  ];
  for (const [re, slot, cat] of table) if (re.test(h)) return { slot, cat };
  return null;
}
const SET_SLOT = { head: 'HEAD', neck: 'NECK', shoulders: 'SHOULDER', shoulder: 'SHOULDER', back: 'BACK', chest: 'CHEST', wrists: 'WRIST', wrist: 'WRIST', hands: 'HANDS', waist: 'WAIST', legs: 'LEGS', feet: 'FEET', 'ring 1': 'RING', 'ring 2': 'RING', ring: 'RING', 'trinket 1': 'TRINKET', 'trinket 2': 'TRINKET', trinket: 'TRINKET', 'main hand': 'MAIN', 'main-hand': 'MAIN', 'off hand': 'OFF', 'off-hand': 'OFF', ranged: 'RANGED', 'two-hand': 'MAIN', 'two hand': 'MAIN', weapon: 'MAIN', 'main hand weapon': 'MAIN', 'off hand weapon': 'OFF', relic: 'RANGED', idol: 'RANGED', libram: 'RANGED', totem: 'RANGED', wand: 'RANGED' };

// ---------- 얻는 곳 ----------
// 보스 → 던전 = 가이드에서 배운 짝(지역 링크가 같이 있던 줄) + wowsims 보스 자료
const npcZone = new Map();
const npcField = new Map(); // 필드 지역과 함께 나온 NPC(상인 등) = 던전 보스로 보지 않는다
const isDungeon = (z) => ['dungeon', 'raid'].includes(names[`zone:${z}`]?.kind);
for (const g of raw.guides) for (const t of g.tables) for (const row of t.rows) for (const c of row.slice(1)) if (Array.isArray(c))
  for (const p of c) {
    // 지역 링크가 하나뿐인 줄에서만 배운다(「퀘스트 (혈투의 전장) / 픽스 시직스 (가시덤불)」 꼴은 짝이 섞인다)
    const zs = p.ents.filter((e) => e.type === 'zone');
    if (zs.length !== 1) continue;
    for (const e of p.ents) if (e.type === 'npc') {
      if (!isDungeon(zs[0].id)) { if (!npcField.has(e.id)) npcField.set(e.id, zs[0].id); }
      else if (!npcZone.has(e.id)) npcZone.set(e.id, zs[0].id);
    }
  }
try {
  const db = await (await fetch('https://raw.githubusercontent.com/wowsims/forever/master/assets/database/db.json')).json();
  for (const n of db.npcs || []) if (n.zoneId && !npcZone.has(n.id)) npcZone.set(n.id, n.zoneId);
  console.log('wowsims npcs', (db.npcs || []).length);
} catch (e) { console.log('wowsims db skip', e.message); }
const zoneByEn = new Map();
for (const [k, v] of Object.entries(names)) if (k.startsWith('zone:') && v.en) zoneByEn.set(v.en.toLowerCase(), +k.slice(5));
const TEXT_ZONE = [ // 링크 없이 글자로만 쓴 던전 → [지역 영문, 구역]
  [/upper blackrock spire|\bubrs\b/i, 'Blackrock Spire', '상층'], [/lower blackrock spire|\blbrs\b/i, 'Blackrock Spire', '하층'],
  [/blackrock depths|\bbrd\b/i, 'Blackrock Depths', ''], [/stratholme live/i, 'Stratholme', '정문'], [/stratholme undead|stratholme ud/i, 'Stratholme', '후문'],
  [/dire maul west/i, 'Dire Maul', '서쪽'], [/dire maul east/i, 'Dire Maul', '동쪽'], [/dire maul north/i, 'Dire Maul', '북쪽'],
  [/scholomance/i, 'Scholomance', ''], [/stratholme/i, 'Stratholme', ''], [/dire maul/i, 'Dire Maul', ''], [/blackrock spire/i, 'Blackrock Spire', ''],
  [/barrow deeps/i, 'The Barrow Deeps', ''], [/hyjal summit/i, 'Hyjal Summit', ''], // 포에버 공격대(12-22 레이드 포함)
  [/maraudon/i, 'Maraudon', ''], [/zul'farrak/i, "Zul'Farrak", ''], [/atal'hakkar|sunken temple/i, "The Temple of Atal'Hakkar", ''],
];
const WING_WORD = [
  // 보스 링크 없이 이름·퀘스트로만 쓴 줄 — 날개 = 던전 도감(ForeverDungeonJournal Bosses.lua)과 같은 갈래 · 입구가 다르면 다른 던전(12-09)
  [/pusillin|azj'?tordin|zevrim|lethtendris|hydrospawn|alzzin/i, '동쪽'],
  [/tribute|gordok|kromcrush|mizzle|slip'?kik|mol'?dar|fengus|kreeg|cho'?rush/i, '북쪽'],
  [/shen'?dralar|tortheldrin|immol'?thar|kalendris|warpwood|ravenoak|hel'?nurath|tsu'?zee/i, '서쪽'],
  [/balnazzar|hearthsinger|forresten|malown|\bskul\b|unforgiven|timmy|willey|galford|hammersmith|malor|ezra grimm|sothos|jarien/i, '정문'],
  [/scarlet|crimson|진홍십자군/i, '정문'],
  [/aurius|아우리우스|rivendare|ramstein|barthilas|anastari|nerub'?enkan|maleki|swordsmith|stonespine|\bbaron\b/i, '후문'],
  [/\blive\b/i, '정문'], [/\bundead\b|\bud\b/i, '후문'], [/\bupper\b/i, '상층'], [/\blower\b/i, '하층'], [/\bwest\b/i, '서쪽'], [/\beast\b/i, '동쪽'], [/\bnorth\b/i, '북쪽']];
const TEXT_KO = [
  // 가이드 글에 섞인 영문 — 세력(띄어쓰기 없이 붙은 「ExaltedFrostwolf」 「VendorExalted」 꼴 먼저 떼기) · 지역 · 직업 · 자주 나오는 말
  [/(Exalted|Revered|Honored|Friendly)(?=[A-Z])/g, '$1 / '], [/([a-z])(Exalted|Revered|Honored|Friendly)\b/g, '$1 $2'],
  [/Token: Corrupted Pauldrons of the Harbinger/g, ' 티어 징표: 타락한 선구자의 어깨갑옷'], [/Token: Corrupted Chestguard of the Harbinger/g, ' 티어 징표: 타락한 선구자의 가슴보호대'], [/Token: Corrupted Boots of the Harbinger/g, ' 티어 징표: 타락한 선구자의 장화'], [/Helm token/g, ' 투구 징표'], [/Head of Onyxia/g, '오닉시아의 머리'],
  [/Upper (?=Blackrock Spire: |Blackrock Spire; |\{|\u0001)/g, '상층 '], [/Lower (?=\{|\u0001)/g, '하층 '], [/To be found/g, '미확인'], [/\bRaid Drop\b/g, '공격대 드랍'], [/Any Mini-Boss/g, '준우두머리 아무나'], [/Trash Mobs/g, '일반몹'], [/\bLegendary\b/g, '전설'], [/The Watchers/g, '감시자들'],
  [/(The )?Barrows? Deeps?/g, '지하심굴'], [/Onyxia's Lair/g, '오닉시아의 둥지'], [/(Time-)?Lost Battalion/g, '잃어버린 시간의 대대'], [/Council of Thorns/g, '가시 의회'], [/Nythus the Dreambound/g, '꿈결속자 니투스'],
  [/\bRavus\b/g, '라부스'], [/\bDarlissa\b/g, '달리사'], [/Del'lynar's Effects/g, '델리나르의 소지품'], [/Cache of the Warden/g, '감시관의 보관함'], [/Darkspear Islands/g, '검은창 군도'], [/\(Token\)/g, '(티어 징표)'], [/\bUnk?nown\b(?! Boss)|\bUnkown\b/g, '미상'], [/\bUnconfirmed\b/g, '미확인'], [/Hyjal Summit/g, '하이잘 정상'],
  [/Stormpike Guard/g, '스톰파이크 경비대'], [/Frostwolf Clan/g, '서리늑대 부족'], [/The League of Arathor|League of Arathor/g, '아라소르 연맹'], [/The Defilers/g, '포세이큰 파멸단'],
  [/Silverwing Sentinels/g, '은빛날개 파수대'], [/Warsong Outriders/g, '전쟁노래 정찰대'], [/Argent Dawn/g, '은빛 여명회'], [/Cenarion Circle/g, '세나리온 의회'], [/Timbermaw Hold/g, '나무구렁 요새'],
  [/Western Plaguelands/g, '서부 역병지대'], [/Eastern Plaguelands/g, '동부 역병지대'], [/Mount Hyjal/g, '하이잘 산'], [/\bHyjal\b/g, '하이잘'], [/\bAzshara\b/g, '아즈샤라'],
  [/Un'Goro Crater/g, '운고로 분화구'], [/Sunken Temple/g, '아탈학카르 신전'], [/Blackmaw Hold/g, '검은아귀 요새'], [/(The )?Shaper's Terrace/g, '조형자의 단상'], [/\bSilithus\b/g, '실리더스'], [/\bWinterspring\b/g, '여명의 설원'],
  [/\bMaraudon\b/g, '마라우돈'], [/\bUldaman\b/g, '울다만'], [/\bGnomeregan\b/g, '놈리건'], [/\bFeralas\b/g, '페랄라스'], [/Thousand Needles/g, '버섯구름 봉우리'], [/Border of /g, '경계: '],
  [/Upper Black Rock Spire/g, '검은바위 첨탑 상층'], [/\bStrat\b/g, '스트라솔름'],
  [/\bWarrior\b/g, '전사'], [/\bPaladin\b/g, '성기사'], [/\bMage\b/g, '마법사'], [/\bHunter\b/g, '사냥꾼'], [/\bDruid\b/g, '드루이드'], [/\bPriest\b/g, '사제'], [/\bRogue\b/g, '도적'], [/\bShaman\b/g, '주술사'], [/\bWarlock\b/g, '흑마법사'],
  [/Multiple bosses insides?|Several bosses|Various Bosses|Multiple Bosses/gi, '여러 보스'], [/Multiple Enemies,?/g, '여러 적'], [/Final Boss of/g, '마지막 보스:'],
  [/Undermine Trader/g, '언더마인 상인'], [/Gordok Tribute|Tribute (Chest|Cache)/g, '공물 상자'], [/Tribute run/g, '공물 런'], [/\bTribute\b/g, '공물'], [/Darkmoon Faire Tickets/g, '다크문 축제 상품권'], [/Darkmoon Faire/g, '다크문 축제'],
  [/Secret Safe/g, '비밀 금고'], [/Dark Coffer/g, '어둠의 금고'], [/Enchanters Only/g, '마법부여사 전용'], [/Honor Points/g, '명예 점수'], [/\bArena\b/g, '투기장'], [/\bBalcony\b/g, '발코니'],
  [/Legashi demons/g, '레가시 악마'], [/\bDungeon\b/g, '던전'], [/\bRandom\b/g, '무작위'], [/\bRare\b/g, '희귀'], [/Part of the /g, ''], [/End of /g, '마지막: '], [/(Quest|Questline)\s*chain/gi, '$1'], [/questline/g, 'Questline'],
  [/Not Currently Available/gi, '지금은 얻을 수 없음'], [/(T[\d.]+ )?(Set )?Summon Item Required/g, '$1소환 아이템 필요'], [/(T[\d.]+ )(Set )?Summon/g, '$1소환'],
  [/\b(Only|only)\b/g, '전용'], [/\bBOP\b|Bind on Pickup/g, '획득 시 귀속'], [/\bBoe\b/g, '착용 시 귀속'], [/\btrash\b/g, '일반몹'], [/\band\b/g, '·'],
  [/\bVendors?\b(?!:)/g, ' 상인'], [/\bfor (\d)/g, '$1'],
  [/World Drop\s*\(Bind on Equip\)|Random World Drop|BoE world drop|World Drop - BoE|World BoE|World BOE|World Drop|World drop/g, '필드 드랍'],
  [/Zone Drop/g, '지역 드랍'], [/Trash BoE/g, '일반몹 드랍'], [/\bTrash\b/g, '일반몹'], [/\bDrop\b/g, '드랍'],
  [/Bind on Equip|\bBoE\b|\bBOE\b/g, '착용 시 귀속'], [/Black Market/g, '암시장'],
  [/Sold by/g, '판매:'], [/Crafted by/g, '제작:'], [/\bCrafted\b/g, '제작'], [/Vendor:/g, ' 상인:'], [/PvP vendor/gi, 'PvP 상인'], [/\bRank\b/g, '계급'],
  [/Requires Exalted/g, '확고한 동맹 필요'], [/Requires Revered/g, '매우 우호적 필요'], [/Requires Honored/g, '우호적 필요'], [/Requires Friendly/g, '약간 우호적 필요'],
  [/Exalted with/g, '확고한 동맹:'], [/Revered with/g, '매우 우호적:'], [/Honored with/g, '우호적:'], [/Friendly with/g, '약간 우호적:'],
  [/\bExalted\b/g, '확고한 동맹'], [/\bRevered\b/g, '매우 우호적'], [/\bHonored\b/g, '우호적'], [/\bFriendly\b/g, '약간 우호적'],
  [/Tier ([\d.]+) (Questline|Quest Chain|Quest)/g, 'T$1 연계 퀘스트'], [/T([\d.]+) (Questline|Quest Chain|Quest)/g, 'T$1 연계 퀘스트'], [/Tier ([\d.]+)/g, 'T$1'],
  [/Questline|Quest Chain/g, '연계 퀘스트'], [/Class Quest/g, '직업 퀘스트'], [/\bQuest\b/g, '퀘스트'],
  [/Warsong Gulch/g, '전쟁노래 협곡'], [/Arathi Basin/g, '아라시 분지'], [/Alterac Valley/g, '알터랙 계곡'], [/Reputation/g, '평판'],
  [/Upper Blackrock Spire|\bUBRS\b/g, '검은바위 첨탑 상층'], [/Lower Blackrock Spire|\bLBRS\b/g, '검은바위 첨탑 하층'], [/Blackrock Depths|\bBRD\b/g, '검은바위 나락'],
  [/Multiple (\S+) Bosses/g, '$1 여러 보스'], [/All Lower (.+?) Bosses/g, '$1 하층 모든 보스'],
  [/Scholomance/g, '스칼로맨스'], [/Stratholme/g, '스트라솔름'], [/Dire Maul/g, '혈투의 전장'], [/Blackrock Spire/g, '검은바위 첨탑'],
  [/\bLive\b/g, '정문'], [/\bUndead\b/g, '후문'], [/\bWest\b/g, '서쪽'], [/\bEast\b/g, '동쪽'], [/\bNorth\b/g, '북쪽'],
  [/Leatherworking/g, '가죽세공'], [/Tailoring/g, '재봉술'], [/Blacksmithing/g, '대장기술'], [/Engineering/g, '기계공학'], [/Alchemy/g, '연금술'], [/Enchanting/g, '마법부여'],
  [/\(Alliance\)/g, '(얼라)'], [/\(Horde\)/g, '(호드)'], [/\bAlliance\b/g, '얼라'], [/\bHorde\b/g, '호드'], [/\bor\b/g, '또는'], [/\bPvP\b/g, 'PvP'], [/^Unknown$/g, '미상'], [/\bin\b/g, '·'],
];
// 뒷정리 = 「상인계급」 「착용 시 귀속 from」 · 빈 괄호 · 겹친 띄어쓰기
const ko = (s) => TEXT_KO.reduce((a, [re, t]) => a.replace(re, t), s).replace(/상인계급\s*/g, '상인 · 계급 ').replace(/\s+from\b/g, '').replace(/\(\s*(Upper|Lower)?\s*\)/g, '').replace(/\s{2,}/g, ' ');
// 세력 = 와우헤드에 한글 이름이 없다 → 오리지널 세력만 한글 클라 이름으로
const FACTION_KO = { 529: '은빛 여명회', 576: '나무구렁 요새', 609: '세나리온 의회', 729: '서리늑대 부족', 730: '스톰파이크 경비대', 509: '아라소르 연맹', 510: '포세이큰 파멸단', 889: '전쟁노래 정찰대', 890: '은빛날개 파수대' };
// 같은 영문 이름의 다른 번호(포에버가 옛 퀘스트를 새 번호로 복사)에 한글이 있으면 그 이름 · 그래도 없으면 손으로 옮긴 표(bis-ko-extra.json)
const EXTRA = JSON.parse(fs.readFileSync(new URL('../bis-ko-extra.json', import.meta.url), 'utf8'));
const koByEn = new Map();
for (const [k, v] of Object.entries(names)) if (v.ko && v.en) koByEn.set(`${k.split(':')[0]}:${v.en.toLowerCase()}`, v.ko);
// 게임 클라이언트 한글 이름(scripts/client-names.py) = 맨 먼저 · 와우헤드 한국어판은 새 레이드 템이 영어이고 옛 번역도 섞여 있다(「도시로 통하는 열쇠」 → 「왕국의 열쇠」)
const CLIENT = JSON.parse(fs.readFileSync(new URL('../bis-client-names.json', import.meta.url), 'utf8'));
const nm = (e) => {
  if (CLIENT[`${e.type}:${e.id}`]) return CLIENT[`${e.type}:${e.id}`];
  if (e.type === 'faction' && FACTION_KO[e.id]) return FACTION_KO[e.id];
  const v = names[`${e.type}:${e.id}`];
  const en = (v && v.en) || e.name || '';
  return (v && v.ko) || koByEn.get(`${e.type}:${en.toLowerCase()}`) || EXTRA[`${e.type}:${e.id}`] || EXTRA[`${e.type}:${en}`] || en;
};

// 한 조각(진영 하나) → 화면 글 + 분류
function source(part) {
  let text = part.text;
  const ents = part.ents;
  const out = text.replace(/\{(\d+)\}/g, (m, i) => `\u0001${i}\u0002`);
  const html = ko(out).replace(/\u0001(\d+)\u0002/g, (m, i) => {
    const e = ents[+i];
    if (!e) return '';
    if (e.type === 'item') return `<a data-i="${e.id}">${esc(nm(e))}</a>`;
    if (['npc', 'zone', 'quest', 'faction', 'object'].includes(e.type)) return `<a data-w="${e.type}=${e.id}">${esc(nm(e))}</a>`;
    if (e.type === 'skill') return esc(ko(e.name));
    return esc(nm(e));
  }).replace(/\s+/g, ' ').replace(/\s+([),:])/g, '$1').trim();
  // 분류
  const plain = text.replace(/\{(\d+)\}/g, (m, i) => ents[+i]?.name || '');
  let zone = null, wing = '';
  const zEnt = ents.find((e) => e.type === 'zone' && ['dungeon', 'raid'].includes(names[`zone:${e.id}`]?.kind));
  if (zEnt) zone = zEnt.id;
  // 보스 짝으로 던전을 채우는 건 지역 링크가 아예 없는 줄만(「픽스 시직스 (가시덤불 골짜기)」 = 필드 상인)
  if (!zone && !ents.some((e) => e.type === 'zone')) for (const e of ents) { const z = e.type === 'npc' && !npcField.has(e.id) && npcZone.get(e.id); if (z && isDungeon(z)) { zone = z; break; } }
  for (const [re, en, w] of TEXT_ZONE) if (re.test(plain)) { if (!zone) zone = zoneByEn.get(en.toLowerCase()) || null; if (w && !wing) wing = w; if (zone) break; }
  if (zone && !wing) for (const [re, w] of WING_WORD) if (re.test(plain)) { wing = w; break; }
  const boss = ents.find((e) => e.type === 'npc');
  const bossKo = boss ? nm(boss) : '';
  if (zone && !wing && bossKo) wing = WINGS[bossKo] || '';
  let kind = 'other';
  if (zone) kind = 'dungeon';
  else if (ents.some((e) => e.type === 'skill') || /leatherworking|tailoring|blacksmithing|engineering|alchemy|enchanting|crafted|^(pattern|plans|schematic|recipe|formula):/im.test(plain)) kind = 'craft';
  else if (ents.some((e) => e.type === 'faction') || /exalted|revered|honored|reputation|pvp|honor/i.test(plain)) kind = 'rep';
  else if (ents.some((e) => e.type === 'quest') || /quest|^T[\d.]+$|tier [\d.]+/i.test(plain.trim())) kind = 'quest';
  else if (ents.some((e) => e.type === 'currency') || /vendor|sold by|black market|undermine/i.test(plain)) kind = 'vendor';
  else if (/world|zone drop|boe/i.test(plain)) kind = 'world';
  // 필드 NPC(상인)만 있는 줄 = 상인 · 지역 링크가 없으면 그 NPC 의 지역을 붙인다(「픽스 시직스 (가시덤불 골짜기)」)
  const field = ents.find((e) => e.type === 'npc' && npcField.has(e.id));
  if (field && kind === 'other') kind = 'vendor';
  let htmlOut = html;
  if (field && !zone && !ents.some((e) => e.type === 'zone')) { const zn = names['zone:' + npcField.get(field.id)]; if (zn) htmlOut += ' (' + esc(zn.ko || zn.en) + ')'; }
  // 얼라·호드 판 퀘스트가 같은 이름이면 「X & X」 → X 하나
  const r = { side: part.side || '', html: htmlOut.replace(/(<a [^>]*>([^<]*)<\/a>)\s*(&amp;|&|\/|또는|·)\s*<a [^>]*>\2<\/a>/g, '$1'), kind };
  if (zone) { r.zone = zone; if (wing) r.wing = wing; if (boss) r.boss = boss.id; else if (/trash/i.test(plain)) r.boss = 0; }
  return r;
}
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

// 얻는 곳 글에서 얼라 쪽을 지운다(「A (얼라) 또는 B (호드)」 → B · 얼라 세력 링크 · 얼라 상인)
const hiddenA = new Set();
const aPartner = new Map(); // 얼라 아이템 → 같은 칸의 호드 짝(요약표에 얼라 것만 적힌 곳을 메운다)
const A_FACTION_IDS = '509|890|730|2799|72|47|69|54|930|471';
const A_LIST = JSON.parse(fs.readFileSync(new URL('../bis-alliance.json', import.meta.url), 'utf8'));
const A_NPC_IDS = new Set(A_LIST.npc), A_QUEST_IDS = new Set(A_LIST.quest), A_ITEM_IDS = new Set(A_LIST.item);
const A_TEXT = /\(얼라\)|얼라 전용|아라소르 연맹|스톰파이크|은빛날개|테라모어/;
const isA = (seg) => A_TEXT.test(seg) || new RegExp(`faction=(?:${A_FACTION_IDS})"`).test(seg)
  || [...seg.matchAll(/data-w="(npc|quest)=(\d+)"/g)].some((m) => (m[1] === 'npc' ? A_NPC_IDS : A_QUEST_IDS).has(+m[2]));
function hordeOnlyText(s) {
  let h = s.html;
  // 1) 「/」 로 나뉜 조각 = 얼라 표시가 든 조각을 통째로 뺀다(다 빠지면 그대로 둔 뒤 아래에서 낱개로)
  const segs = h.split(/\s+\/\s+/);
  if (segs.length > 1) { const keep = segs.filter((x) => !isA(x)); if (keep.length) h = keep.join(' / '); }
  // 2) 낱개 = 「A (얼라) 또는 B (호드)」 · 얼라 세력 · 얼라 상인 · 얼라 퀘스트
  const link = '(?:<a [^>]*>[^<]*<\\/a>|[^<>()·,]+?)';
  h = h.replace(new RegExp(`${link}\\s*\\(얼라\\)\\s*(?:\\([^)]*\\)\\s*)?(?:또는|/|,)?\\s*`, 'g'), '');
  h = h.replace(/\s*\(호드\)/g, '');
  h = h.replace(new RegExp(`<a data-w="faction=(?:${A_FACTION_IDS})">[^<]*<\\/a>\\s*(?:또는|/|or)?\\s*`, 'g'), '');
  let illi = false;
  h = h.replace(/<a data-w="(npc|quest)=(\d+)">[^<]*<\/a>\s*(?:또는|\/|·|,|-)?\s*/g, (m, t, id) => {
    const hit = (t === 'npc' ? A_NPC_IDS : A_QUEST_IDS).has(+id);
    if (hit && t === 'npc' && +id === 14753) illi = true;
    const pair = t === 'quest' && A_LIST.questPair[id];
    if (hit && pair && !h.includes(`quest=${pair}"`)) return `<a data-w="quest=${pair}">${esc(names['quest:' + pair]?.ko || names['quest:' + pair]?.en || '')}</a> `;
    return hit ? '' : m;
  });
  h = h.replace(/(<a data-w="npc=14754">[^<]*<\/a>)\s*\(잿빛 골짜기\)/, '$1 (불모의 땅)');
  if (illi) h = h.replace(/\s*\((?:<a data-w="zone=331">[^<]*<\/a>|잿빛 골짜기)\)/, '');
  h = h.replace(/^\s*(?:또는|\/|,|·|-)\s*/, '').replace(/\s*(?:또는|\/|,|-)\s*$/, '').trim();
  return { ...s, side: '', html: h };
}

// 한 줄 → { tier, note, items:[{id, alt}], src:[…] }
function row(r) {
  // 순위 이름에 진영이 붙은 줄 = 「BiS (Alliance)」·「Good (Alliance Only)」 → 호드 사이트에서 뺌 · 「(Horde)」 = 꼬리만 뗌
  if (/\(alliance( only)?\)/i.test(r[0])) return { ...tierOf(r[0]), items: [], src: [] };
  const t = tierOf(r[0].replace(/\s*\(horde( only)?\)/i, ''));
  // 한 칸에 아이템이 여럿일 때(가이드 글 그대로 읽는다)
  //   「A (with B)」 = B 는 같이 끼는 세트 메모 → 이 부위 아이템이 아니다(빼기)
  //   「A and B」 = 둘 다 이 순위(반지·장신구 두 칸) → 둘 다 본 아이템
  //   그 밖의 둘(「A (Alliance) or B (Horde)」 · 진영 아이콘 짝 · 「A / B」) = 하나 고르는 대안 → 뒤의 것 alt
  //   진영 = 칸의 진영 아이콘 · 「{n} (Alliance)」 글 · 툴팁(요구 평판 · PvP 세트) · 짝 하나만 알면 다른 하나는 반대 진영
  //   사이트 = 호드만 본다 → 얼라 전용(A)은 빼고, 남은 것으로 대안(alt)을 다시 매긴다
  const aOnly = (r[2] || []).some((p) => /alliance only/i.test(p.text));
  const all = [];
  for (const p of r[1] || []) {
    const withIdx = new Set([...p.text.matchAll(/\(with\s*\{(\d+)\}/gi)].map((m) => +m[1]));
    const groupOf = {};
    p.text.split(/,?\s+and\s+/i).forEach((g, gi) => { for (const m of g.matchAll(/\{(\d+)\}/g)) groupOf[+m[1]] = gi; });
    const textSide = {};
    for (const m of p.text.matchAll(/\{(\d+)\}\s*\((Alliance|Horde)\)/gi)) textSide[+m[1]] = /^a/i.test(m[2]) ? 'A' : 'H';
    p.ents.forEach((e, i) => {
      if (e.type !== 'item' || withIdx.has(i)) return;
      const side = aOnly || A_ITEM_IDS.has(e.id) ? 'A' : p.side || textSide[i] || names[`item:${e.id}`]?.fac || '';
      all.push({ id: e.id, side, g: groupOf[i] ?? 0 });
    });
  }
  // 짝 추론: 같은 묶음에 둘뿐이고 하나만 진영을 알면 다른 하나 = 반대
  const byG = {};
  for (const it of all) (byG[it.g] ||= []).push(it);
  for (const grp of Object.values(byG)) if (grp.length === 2) {
    const [x, y] = grp;
    if (x.side && !y.side) y.side = x.side === 'A' ? 'H' : 'A';
    else if (y.side && !x.side) x.side = y.side === 'A' ? 'H' : 'A';
  }
  for (const it of all) if (it.side === 'A') { const p = all.find((x) => x.g === it.g && x.side !== 'A'); if (p && !aPartner.has(it.id)) aPartner.set(it.id, p.id); }
  const items = [];
  const seen = new Set();
  for (const it of all) {
    if (it.side === 'A') { hiddenA.add(it.id); continue; }
    const o = { id: it.id };
    if (seen.has(it.g)) o.alt = 1; else seen.add(it.g);
    items.push(o);
  }
  // 얼라 아이콘 조각은 빼되, 조각이 얼라 아이콘뿐이면 남긴다(와우헤드가 공용 퀘스트에 얼라 아이콘만 붙인 곳 = 도적 「명가의 연구 서판」)
  const parts = r[2] || [];
  const nonA = parts.filter((p) => p.side !== 'A');
  const src = (nonA.length ? nonA : parts).map(source).map(hordeOnlyText);
  // 얻는 곳이 얼라 쪽뿐이었으면(글이 다 지워짐) = 호드는 못 얻는 아이템 → 줄째 뺀다
  if ((r[2] || []).length && !src.some((x) => x.html)) { for (const it of items) hiddenA.add(it.id); return { ...t, items: [], src: [] }; }
  // 얼라 쪽을 지운 뒤 남은 부스러기 — 「확고한 동맹:」 처럼 이름표만 남은 조각은 다음 조각 앞에 붙인다
  const RANKW = '(?:약간 우호적|매우 우호적|우호적|확고한 동맹|존경)';
  const tidy = (h) => h
    .replace(/^\s*:[^<]*/, '')
    .replace(new RegExp(`(${RANKW}:)\\s*(?:${RANKW}:\\s*)+`, 'g'), '$1 ')
    .replace(new RegExp(`(<\\/a>)\\s*${RANKW}:\\s*$`), '$1')
    .replace(/\s*(?:또는|\/)\s*(?=\(|$)/g, ' ')
    .trim();
  const out = [];
  let label = '';
  for (const x of src) {
    const h = tidy(x.html);
    if (!h) continue;
    if (new RegExp(`^${RANKW}:$`).test(h)) { label = h; continue; }
    out.push({ ...x, html: label && !h.startsWith(label) ? `${label} ${h}` : h });
    label = '';
  }
  return { ...t, items, src: out };
}

// ---------- 가이드 → 화면 자료 ----------
const CLS = { warrior: ['Warrior', '전사'], rogue: ['Rogue', '도적'], hunter: ['Hunter', '사냥꾼'], mage: ['Mage', '마법사'], warlock: ['Warlock', '흑마법사'], priest: ['Priest', '사제'], druid: ['Druid', '드루이드'], paladin: ['Paladin', '성기사'], shaman: ['Shaman', '주술사'] };
const SPEC_KO = { arms: '무기', fury: '분노', protection: '방어', assassination: '암살', combat: '전투', subtlety: '잠행', 'beast-mastery': '야수', marksmanship: '사격', survival: '생존', arcane: '비전', fire: '화염', frost: '냉기', affliction: '고통', demonology: '악마', destruction: '파괴', discipline: '수양', holy: '신성', shadow: '암흑', balance: '조화', feral: '야성', restoration: '회복', retribution: '징벌', elemental: '정기', enhancement: '고양' };
const SPEC_ICON = { 'warrior/arms': 'ability_warrior_savageblow', 'warrior/fury': 'ability_warrior_innerrage', 'warrior/protection': 'ability_warrior_defensivestance', 'rogue/assassination': 'ability_rogue_eviscerate', 'rogue/combat': 'ability_backstab', 'rogue/subtlety': 'ability_stealth', 'hunter/beast-mastery': 'ability_hunter_beasttaming', 'hunter/marksmanship': 'ability_marksmanship', 'hunter/survival': 'ability_hunter_swiftstrike', 'mage/arcane': 'spell_holy_magicalsentry', 'mage/fire': 'spell_fire_firebolt02', 'mage/frost': 'spell_frost_frostbolt02', 'warlock/affliction': 'spell_shadow_deathcoil', 'warlock/demonology': 'spell_shadow_metamorphosis', 'warlock/destruction': 'spell_shadow_rainoffire', 'priest/discipline': 'spell_holy_wordfortitude', 'priest/holy': 'spell_holy_guardianspirit', 'priest/shadow': 'spell_shadow_shadowwordpain', 'druid/balance': 'spell_nature_starfall', 'druid/feral': 'ability_druid_catform', 'druid/restoration': 'spell_nature_healingtouch', 'paladin/holy': 'spell_holy_holybolt', 'paladin/protection': 'spell_holy_devotionaura', 'paladin/retribution': 'spell_holy_auraoflight', 'shaman/elemental': 'spell_nature_lightning', 'shaman/enhancement': 'spell_nature_lightningshield', 'shaman/restoration': 'spell_nature_magicimmunity' };
const ROLE_KO = { tank: '탱커', dps: '딜러', healer: '힐러' };
const BUILD_KO = { 'Full Melee': '근접 전용', 'Melee Weaving': '근접 위빙', 'General DPS': '일반', 'Target or Zone specific DPS': '대상·지역 특화' };
const roleOf = (g) => g.role || (/tank/i.test(g.title) ? 'tank' : /healer/i.test(g.title) ? 'healer' : 'dps');

const guides = raw.guides.map((g) => {
  // 구성 = 부위 표가 든 탭만(도적의 「Gear · Enchants」 같은 요약표 탭은 구성이 아니다)
  const tabs = [...new Set(g.tables.filter((t) => t.kind === 'slot').map((t) => t.tab).filter(Boolean))];
  const builds = (tabs.length ? tabs : ['']).map((tab) => {
    const slots = {};
    for (const t of g.tables) {
      if (t.kind !== 'slot' || (t.tab && t.tab !== tab)) continue;
      const s = slotOf(t.h4 || t.h3text) || slotOf(t.h3text);
      if (!s) { console.log('  ? slot', g.url, t.h3text, t.h4); continue; }
      (slots[s.slot] ||= []).push({ cat: s.cat, rows: t.rows.map(row).filter((r) => r.items.length) });
    }
    const sets = g.tables.filter((t) => t.kind === 'set');
    const set = sets.find((t) => tab && t.tab === tab) || (tabs.length < 2 ? sets[0] : sets.find((t) => !tabs.includes(t.tab)));
    const doll = {};
    if (set) for (const r of set.rows) { const k = SET_SLOT[r[0].toLowerCase()]; const it = (r[1] || []).flatMap((p) => p.ents.filter((e) => e.type === 'item' && p.side !== 'A' && !hiddenA.has(e.id) && !A_ITEM_IDS.has(e.id) && names[`item:${e.id}`]?.fac !== 'A').map((e) => e.id)); if (!it.length) { const first = (r[1] || []).flatMap((p) => p.ents.filter((e) => e.type === 'item').map((e) => e.id))[0]; if (aPartner.has(first)) it.push(aPartner.get(first)); } if (k && it.length && !(doll[k] || []).includes(it[0])) (doll[k] ||= []).push(it[0]); }
    // 요약표가 없으면 = 부위마다 맨 앞 BiS(반지·장신구 = 둘)
    for (const [k, cats] of Object.entries(slots)) {
      if (doll[k]) continue;
      const need = k === 'RING' || k === 'TRINKET' ? 2 : 1;
      const pick = [];
      const rows = cats[0].rows.concat(...cats.slice(1).map((c) => c.rows));
      for (const tier of [1, 2, 3, 4]) for (const r of rows) if (r.tier === tier) for (const it of r.items) if (!it.alt && pick.length < need && !pick.includes(it.id)) pick.push(it.id);
      if (k === 'MAIN') { doll[k] = [cats[0].rows.find((r) => r.tier === Math.min(...cats[0].rows.map((x) => x.tier)))?.items[0].id].filter(Boolean); if (cats[0].cat === '양손 무기') doll.TWOHAND = true; }
      else doll[k] = pick;
    }
    if (doll.TWOHAND && slots.OFF && !set) delete doll.TWOHAND; // 보조장비 목록이 있으면 한손+보조로 본다
    return { name: tab, nameKo: BUILD_KO[tab] || tab, slots, doll };
  });
  const enchant = g.tables.find((t) => t.kind === 'enchant');
  const key = `${g.cls}/${g.spec}`;
  return {
    id: g.role ? `${key}-${g.role}` : key, cls: CLS[g.cls][0], clsKo: CLS[g.cls][1], spec: g.spec, specKo: SPEC_KO[g.spec] || g.spec,
    role: roleOf(g), roleKo: ROLE_KO[roleOf(g)], icon: SPEC_ICON[key] || '', url: g.url, title: g.title, builds,
    enchants: enchant ? enchant.rows.map((r) => ({ slot: ko(r[0]), items: (r[1] || []).flatMap((p) => p.ents.map((e) => ({ t: e.type, id: e.id, n: nm(e) }))), src: (r[2] || []).map(source).map((s) => s.html) })) : [],
  };
});

// ---------- 레이드템 빼기(12-11 「레이드템은 빼줘 안갈거임」 → 12-22 「비스템 업데이트 레이드템 포함해서 한번 싹」 = 기본 꺼짐) ----------
//   다시 빼려면 BIS_DROP_RAID=1 (매일 갱신은 기본 = 레이드 포함)
const DROP_RAID = process.env.BIS_DROP_RAID === '1';
// 레이드 = 와우헤드 지역 툴팁 「유형: 공격대」 + 한국어 툴팁에 유형이 안 붙는 옛 공격대(RAID_ZONE)
//   세트 짝 줄(「Grovekeeper Cover + 타락한 감시관의 투구」 = 레이드 세트)과 이름 첫 낱말이 같은 줄(얻는 곳 「미상」인 같은 세트 조각)도 뺀다
//   뺀 부위는 남은 줄 중 가장 좋은 등급을 BiS 로 올린다(레이드 빼고 본 순위) · 요약 장비칸도 다시 고른다
const RAID_ZONE = new Set([2159, 2717, 2677, 1977, 3429, 3428, 3456, 19]);
const isRaidZone = (z) => RAID_ZONE.has(+z) || names[`zone:${z}`]?.kind === 'raid';
// 옛 공격대(한국어 툴팁에 「유형」 없음)도 화면 · 애드온에서 「공격대」로 보이게(12-22 레이드 포함)
for (const z of RAID_ZONE) if (names[`zone:${z}`]) names[`zone:${z}`].kind = 'raid';
const stem = (id) => (names[`item:${id}`]?.en || '').split(/\s+/)[0];
const raidRow = (r) => r.src.some((x) => x.zone && isRaidZone(x.zone));
// 얻는 곳 「미상」 + 한글 이름 없는 새 템 = 새 공격대(티어 1) 템으로 본다(12-11 「미상 템도 빼줘 티어 1이야」 · 와우헤드가 출처를 아직 못 채움) · 한글 이름 있는 옛 템(역병사냥개 다리보호구 등)은 남긴다
const unknownNew = (r) => r.src.length && r.src.every((x) => /^(미상|Unknown)$/i.test(x.html.trim())) && r.items.every((it) => { const v = names[`item:${it.id}`]; return !v || !v.ko || v.ko === v.en; });
const raidStems = new Set();
for (const g of guides) for (const b of g.builds) for (const cats of Object.values(b.slots)) for (const c of cats) for (const r of c.rows) if (raidRow(r) && r.items.length > 1) { const st = stem(r.items[0].id); if (st) raidStems.add(st); }
const raidIds = new Set();
if (DROP_RAID) for (const g of guides) for (const b of g.builds) for (const cats of Object.values(b.slots)) for (const c of cats) for (const r of c.rows) if (raidRow(r) || unknownNew(r) || raidStems.has(stem(r.items[0].id))) for (const it of r.items) raidIds.add(it.id);
const LABEL = ['BiS', 'Great', 'Good', 'Optional'];
let raidDropped = 0;
for (const g of guides) for (const b of g.builds) {
  for (const [k, cats] of Object.entries(b.slots)) {
    let cut = 0;
    for (const c of cats) { const n = c.rows.length; c.rows = c.rows.filter((r) => !r.items.some((it) => raidIds.has(it.id))); cut += n - c.rows.length; }
    b.slots[k] = cats.filter((c) => c.rows.length);
    if (!b.slots[k].length) { delete b.slots[k]; delete b.doll[k]; raidDropped += cut; continue; }
    raidDropped += cut;
    if (!cut) continue;
    const all = b.slots[k].flatMap((c) => c.rows);
    const shift = Math.min(...all.map((r) => r.tier)) - 1;
    if (shift > 0) for (const r of all) if (r.tier < 4) { r.tier -= shift; r.label = r.label.replace(/^(BiS|Great|Good|Optional|Option|Decent|Okay)\b/i, LABEL[r.tier - 1]); }
    // 요약 장비칸 = 남은 줄에서 다시(반지·장신구 = 둘 · 주무기 = 첫 갈래 맨 위)
    const need = k === 'RING' || k === 'TRINKET' ? 2 : 1;
    const keep = (b.doll[k] || []).filter((id) => !raidIds.has(id));
    if (keep.length < need) {
      if (k === 'MAIN') { const rows0 = b.slots[k][0].rows; keep.splice(0, keep.length, rows0.find((r) => r.tier === Math.min(...rows0.map((x) => x.tier))).items[0].id); }
      else for (const tier of [1, 2, 3, 4]) for (const r of all) if (r.tier === tier) for (const it of r.items) if (!it.alt && keep.length < need && !keep.includes(it.id)) keep.push(it.id);
    }
    b.doll[k] = keep;
  }
  for (const [k, v] of Object.entries(b.doll)) if (Array.isArray(v)) { const f = v.filter((id) => !raidIds.has(id)); if (f.length !== v.length) b.doll[k] = f.length ? f : (b.doll[k] = v.filter((id) => !raidIds.has(id))); }
}
console.log(`raid: 뺀 줄 ${raidDropped} · 레이드 아이템 ${raidIds.size} · 세트 첫 낱말 ${[...raidStems].join(',') || '-'}`);

// 이번에 못 읽은 가이드 = 지난 판 그대로 둔다(통째로 사라지지 않게)
const outFile = path.join(dataDir, 'bis.json');
const prev = fs.existsSync(outFile) ? JSON.parse(fs.readFileSync(outFile, 'utf8')) : null;
for (const pg of prev?.guides || []) if (!guides.some((g) => g.id === pg.id) && raw.failed.length) guides.push({ ...pg, stale: true });

// 화면이 쓰는 이름표 = 쓰인 것만
const used = {};
const zonesUsed = {};
const json = JSON.stringify(guides).replace(/"doll":\{[^}]*\}/g, (m) => m.replace(/(\d{3,})/g, '"id":$1'));
for (const m of json.matchAll(/"id":(\d+)/g)) { const v = names[`item:${m[1]}`]; if (v) used[m[1]] = { n: nm({ type: "item", id: +m[1] }), en: v.en, q: v.q, icon: v.icon }; }
for (const m of json.matchAll(/"zone":(\d+)/g)) { const v = names[`zone:${m[1]}`]; if (v) zonesUsed[m[1]] = { n: (v.ko && v.ko !== v.en && v.ko) || EXTRA[`zone:${m[1]}`] || v.ko || v.en, kind: v.kind }; }
const bosses = {};
for (const m of json.matchAll(/"boss":(\d+)/g)) { const v = names[`npc:${m[1]}`]; if (v) bosses[m[1]] = nm({ type: "npc", id: +m[1] }); }

const body = { guides, items: used, zones: zonesUsed, bosses, failed: raw.failed };
if (prev && JSON.stringify({ guides: prev.guides, items: prev.items, zones: prev.zones, bosses: prev.bosses, failed: prev.failed }) === JSON.stringify(body)) {
  console.log('bis: no change');
  process.exit(0);
}
fs.writeFileSync(outFile, JSON.stringify({ changedAt: new Date().toISOString(), scrapedAt: raw.scrapedAt, ...body }));
console.log(`bis: changed · guides ${guides.length} · items ${Object.keys(used).length} · failed ${raw.failed.length}`);
