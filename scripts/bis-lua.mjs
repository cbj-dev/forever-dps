// 비스 트래커 데이터 만들기 — 웹 bis.json(와우헤드 포에버 가이드 28개 · 호드) → 애드온 BisData.lua
// 사용: node scripts/bis-lua.mjs [bis.json] [BisData.lua]
//   기본 = docs/data/bis.json → addon/SouledgeKit/BisData.lua (+ 와우 SouledgeTools 폴더가 있으면 거기도)
// 줄 꼴 = { 순위(1 BiS · 2 · 3 · 4 기타), 꼬리표, 아이템 번호, 이름, 얻는 곳 }
//   얻는 곳 = d 던전(장소, 구역, 네임드) · q 퀘스트(이름) · c 제작(전문기술) · v 상인(이름, 주화 수, 장소)
//             r 평판(세력, 등급) · p 전장·명예(글) · w 필드 드랍 · z 그 밖(글) · n 가이드에 없음
// 무기 칸 = 가이드의 갈래(cat)로 나눈다 — 양손 무기 TWOHAND · 무기 WEAPON · 한손(사냥꾼 쌍수) ONEHAND · 그 밖 한손 MAINHAND
//   보조장비·방패 OFFHAND · 원거리 RANGED · 우상 IDOL · 성서 LIBRAM · 성물 TOTEM
import fs from 'node:fs';
import path from 'node:path';

const src = process.argv[2] || 'docs/data/bis.json';
const outs = process.argv[3] ? [process.argv[3]] : ['addon/SouledgeKit/BisData.lua'];
const ST_DIR = 'C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/SouledgeTools';
if (!process.argv[3] && fs.existsSync(ST_DIR)) outs.push(path.join(ST_DIR, 'BisData.lua'));

const d = JSON.parse(fs.readFileSync(src, 'utf8'));

// 가이드 id → 애드온 열쇠 · 짧은 이름 · 직업 · 특성 탭 번호(게임 특성 창 순서)
//   resto · balance · bm = 옛 열쇠 그대로(캐릭터별 켜고 끄기 저장값을 이어 쓴다)
const SPEC = {
  'warrior/arms': ['warrior_arms', '무전', 'WARRIOR', 1],
  'warrior/fury': ['warrior_fury', '분전', 'WARRIOR', 2],
  'warrior/protection': ['warrior_prot', '방전', 'WARRIOR', 3],
  'rogue/assassination': ['rogue_assa', '암살', 'ROGUE', 1],
  'rogue/combat': ['rogue_combat', '전투', 'ROGUE', 2],
  'rogue/subtlety': ['rogue_sub', '잠행', 'ROGUE', 3],
  'hunter/beast-mastery': ['bm', '야냥', 'HUNTER', 1],
  'hunter/marksmanship': ['hunter_mm', '격냥', 'HUNTER', 2],
  'hunter/survival': ['hunter_sv', '생냥', 'HUNTER', 3],
  'mage/arcane': ['mage_arcane', '비법', 'MAGE', 1],
  'mage/fire': ['mage_fire', '화법', 'MAGE', 2],
  'mage/frost': ['mage_frost', '냉법', 'MAGE', 3],
  'warlock/affliction': ['warlock_aff', '고흑', 'WARLOCK', 1],
  'warlock/demonology': ['warlock_demo', '악흑', 'WARLOCK', 2],
  'warlock/destruction': ['warlock_destro', '파흑', 'WARLOCK', 3],
  'priest/discipline': ['priest_disc', '수사', 'PRIEST', 1],
  'priest/holy': ['priest_holy', '신사', 'PRIEST', 2],
  'priest/shadow': ['priest_shadow', '암사', 'PRIEST', 3],
  'druid/balance': ['balance', '조드', 'DRUID', 1],
  'druid/feral-dps': ['druid_cat', '야딜', 'DRUID', 2],
  'druid/feral-tank': ['druid_bear', '야탱', 'DRUID', 2],
  'druid/restoration': ['resto', '회드', 'DRUID', 3],
  'paladin/holy': ['paladin_holy', '신기', 'PALADIN', 1],
  'paladin/protection': ['paladin_prot', '보기', 'PALADIN', 2],
  'paladin/retribution': ['paladin_ret', '징기', 'PALADIN', 3],
  'shaman/elemental': ['shaman_ele', '정술', 'SHAMAN', 1],
  'shaman/enhancement': ['shaman_enh', '고술', 'SHAMAN', 2],
  'shaman/restoration': ['shaman_resto', '복술', 'SHAMAN', 3],
};
const TITLE_FIX = { 'druid/feral-dps': '야성(표범)', 'druid/feral-tank': '야성(곰)' };
const ICON_FIX = { 'druid/feral-tank': 'ability_racial_bearform' };
const SLOT_ORDER = ['HEAD', 'NECK', 'SHOULDER', 'BACK', 'CHEST', 'WRIST', 'HANDS', 'WAIST', 'LEGS', 'FEET', 'RING', 'TRINKET',
  'MAINHAND', 'OFFHAND', 'TWOHAND', 'WEAPON', 'ONEHAND', 'RANGED', 'IDOL', 'LIBRAM', 'TOTEM'];

const ENT = { '&amp;': '&', '&quot;': '"', '&#39;': "'", '&lt;': '<', '&gt;': '>', '&nbsp;': ' ' };
const strip = (h) => String(h || '').replace(/<[^>]*>/g, '').replace(/&[#\w]+;/g, (m) => ENT[m] ?? m).replace(/\s+/g, ' ').trim();
const lua = (s) => (s == null || s === '' ? 'nil' : typeof s === 'number' ? String(s) : '"' + String(s).replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\n/g, ' ') + '"');

function slotKey(g, b, site, cat) {
  if (site === 'MAIN') {
    if (cat === '양손 무기') return 'TWOHAND';
    if (cat === '무기') return 'WEAPON';
    if (g.cls === 'hunter' && !(b.slots.OFF && b.slots.OFF.length)) return 'ONEHAND';
    return 'MAINHAND';
  }
  if (site === 'OFF') return 'OFFHAND';
  if (site === 'RANGED') return cat === '우상' ? 'IDOL' : cat === '성서' ? 'LIBRAM' : cat === '성물' ? 'TOTEM' : 'RANGED';
  return site;
}

let unknown = 0;
function source(s) {
  if (!s) return ['n'];
  const t = strip(s.html);
  switch (s.kind) {
    case 'craft': return ['c', t];
    case 'quest': return ['q', t];
    case 'dungeon': {
      const z = d.zones[s.zone];
      const boss = d.bosses[s.boss] || t;
      return z ? ['d', z.n, s.wing || null, boss] : ['z', t];
    }
    case 'rep': {
      if (/명예|훈장/.test(t)) return ['p', t];
      const m = t.match(/^([^:]+):\s*(.+)$/);
      return m ? ['r', m[2], m[1]] : ['z', t];
    }
    case 'vendor': {
      const m = t.match(/(\d+)\s*x?\s*빛바랜 언더마인화/);
      if (m) return ['v', '픽스 시직스', +m[1], '가시덤불 골짜기'];
      const n = t.match(/^(.+?)\s*\((.+)\)$/);
      return n ? ['v', n[1], null, n[2]] : ['v', t];
    }
    case 'world': return ['w'];
    default: unknown += s.kind === 'other' ? 0 : 1; return t ? ['z', t] : ['n'];
  }
}
const srcLua = (a) => '{ ' + a.map((v, i) => (i === 0 ? lua(v) : lua(v))).join(', ').replace(/(, nil)+$/, '') + ' }';

const order = [];
let body = '';
let count = 0;
// 순서 = SPEC 표 순서(직업 → 특성 창 순서 · 야성은 표범 먼저)
const guides = [...d.guides].sort((x, y) => Object.keys(SPEC).indexOf(x.id) - Object.keys(SPEC).indexOf(y.id));
for (const g of guides) {
  const sp = SPEC[g.id];
  if (!sp) { console.warn('모르는 가이드', g.id); continue; }
  const [key, , cls, tab] = sp;
  // 탭 이름 = 특성 이름 그대로(12-09 「풀네임 · 조화 회복 야성(표범) 야성(곰)」) · 탭엔 이 캐릭터 직업만 나와서 직업 이름은 안 붙임
  const title = TITLE_FIX[g.id] || g.specKo;
  order.push(key);
  const slots = {};
  const seen = new Map(); // slot:id → 줄
  g.builds.forEach((b, bi) => {
    for (const [site, cats] of Object.entries(b.slots)) {
      for (const c of cats) {
        const sk = slotKey(g, b, site, c.cat);
        const catTag = (c.cat.match(/\((.+)\)/) || [])[1] || '';
        for (const r of c.rows) {
          const tagParts = [];
          if (bi > 0 && b.nameKo) tagParts.push(b.nameKo);
          if (catTag) tagParts.push(catTag);
          if (r.note) tagParts.push(r.note);
          const tag = tagParts.join(' · ');
          for (const it of r.items) {
            const k = sk + ':' + it.id;
            const tier = Math.min(4, Math.max(1, r.tier || 4));
            if (seen.has(k)) { const e = seen.get(k); if (tier < e.tier) { e.tier = tier; e.tag = tag; } continue; }
            const info = d.items[it.id] || {};
            const e = { tier, tag, id: it.id, name: info.n || info.en || '', src: source((r.src || [])[0]) };
            seen.set(k, e);
            (slots[sk] ||= []).push(e);
            count++;
          }
        }
      }
    }
  });
  const icon = 'Interface\\Icons\\' + (ICON_FIX[g.id] || g.icon);
  body += `  ${key} = { title = ${lua(title)}, class = ${lua(cls)}, tab = ${tab}, icon = ${lua(icon)},\n`;
  body += `    name = ${lua(g.clsKo + ' ' + g.specKo + (g.id === 'druid/feral-tank' ? '(곰)' : g.id === 'druid/feral-dps' ? '(표범)' : ''))}, url = ${lua(g.url)},\n`;
  for (const sk of SLOT_ORDER) {
    const list = slots[sk];
    if (!list) continue;
    list.sort((a, b) => a.tier - b.tier);
    body += `    ${sk} = {\n`;
    for (const e of list) body += `      { ${e.tier}, ${lua(e.tag) === 'nil' ? '""' : lua(e.tag)}, ${e.id}, ${lua(e.name) === 'nil' ? '""' : lua(e.name)}, ${srcLua(e.src)} },\n`;
    body += `    },\n`;
  }
  body += `  },\n`;
}

const head = `-- 비스 목록 데이터 — 자동 생성(scripts/bis-lua.mjs) · 손으로 고치지 말 것
--   원본 = 와우헤드 와우 포에버 BiS 가이드 ${d.guides.length}개(비스 사이트 bis.json · 긁은 때 ${String(d.scrapedAt || '').slice(0, 10)} · 호드)
--   { 순위(1 BiS · 2 · 3 · 4 기타), 꼬리표, 아이템 번호, 이름, 얻는 곳 }
--   얻는 곳 = d 던전(장소, 구역, 네임드) · q 퀘스트(이름) · c 제작 · v 상인(이름, 주화, 장소) · r 평판(세력, 등급)
--             p 전장·명예 · w 필드 드랍 · z 그 밖 · n 가이드에 없음
local _, ST = ...
ST.BisOrder = { ${order.map(lua).join(', ')} }
ST.BisData = {
`;
const text = head + body + '}\n';
for (const o of outs) { fs.writeFileSync(o, text); console.log('씀', o); }
console.log(`특성 ${order.length} · 줄 ${count} · 모르는 출처 갈래 ${unknown} · ${Math.round(text.length / 1024)} KB`);
