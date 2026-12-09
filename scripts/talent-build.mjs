// 특성 2단계 — talent-scrape 결과 → 사이트 자료(docs/data/talents.json)
//   전문화 = BiS 가이드 번호와 같게(druid/feral-tank 등) · 빌드마다 = 갈래(공격대·던전·PvP·필드) + 이름(탭·소제목) + 나무 3개
//   나무 모양 = trees[직업:나무] 칸 = [줄, 칸, 최대, 주문 번호, 아이콘] · 빌드 = 나무마다 찍은 점수 글자(p · 칸 순서대로) · 특성 한글 이름 = 와우헤드 포에버 한국어 툴팁(talent-names.json 에 모아 둠 · 없는 것만 새로 받음)
// 사용: node scripts/talent-build.mjs <talent-raw.json> <docs/data>
import fs from 'node:fs';
import path from 'node:path';

const [rawPath = 'work/talent-raw.json', outDir = 'docs/data'] = process.argv.slice(2);
const raw = JSON.parse(fs.readFileSync(rawPath, 'utf8'));
const KO = JSON.parse(fs.readFileSync(new URL('../talent-ko.json', import.meta.url), 'utf8'));
const bis = JSON.parse(fs.readFileSync(path.join(outDir, 'bis.json'), 'utf8'));
const ids = new Set(bis.guides.map((g) => g.id));
const namesPath = path.join(outDir, 'talent-names.json');
const names = fs.existsSync(namesPath) ? JSON.parse(fs.readFileSync(namesPath, 'utf8')) : {};

// 갈래 = h2 제목에서 · 순서 = 공격대·던전 → 공격대 → 던전 → PvE → 필드·레벨업 → PvP
function catOf(h2) {
  const s = h2.toUpperCase();
  if (/PVP/.test(s)) return 'PvP';
  if (/LEVELING|OPEN ?WORLD|OPENWORLD|MANA REGEN/.test(s)) return '필드·레벨업';
  if (/HYBRID TANK/.test(s)) return '탱커 겸용';
  if (/RAID/.test(s) && /DUNGEON/.test(s)) return '공격대·던전';
  if (/RAID/.test(s)) return '공격대';
  if (/DUNGEON/.test(s)) return '던전';
  return 'PvE';
}
const GENERIC = /^(which build should you pick\?|fire or shadow\?)$/i;
const missing = new Set();
const CAT_ORDER = ['공격대·던전', '공격대', '던전', 'PvE', '탱커 겸용', '필드·레벨업', 'PvP'];
const notesPath = new URL('../talent-notes.json', import.meta.url);
const NOTES = fs.existsSync(notesPath) ? JSON.parse(fs.readFileSync(notesPath, 'utf8')) : {};
const staleNotes = [], noNotes = [];
function variantOf(b) {
  const en = b.tab || (b.h3 && !GENERIC.test(b.h3) ? b.h3 : '') || b.h4 || '';
  if (!en) return { ko: '', en: '' };
  const ko = KO.variant[en];
  if (!ko) missing.add(en);
  return { ko: ko || en, en: ko && ko !== en ? en : '' };
}

const specs = {};
const spells = new Set();
// 나무 모양(칸 자리·최대·주문·아이콘) = 직업·나무마다 한 번만 · 빌드는 찍은 점수 글자만(한 칸 = 한 글자)
const layout = {};
const layoutSig = (t) => t.talents.map((x) => [x.row, x.col, x.max, x.spell, x.icon].join(',')).join(';');
for (const g of raw.guides) {
  const id = ids.has(`${g.cls}/${g.spec}-${g.role}`) ? `${g.cls}/${g.spec}-${g.role}` : `${g.cls}/${g.spec}`;
  if (!ids.has(id)) { console.log('BiS 에 없는 전문화', id); continue; }
  const built = g.builds.map((b, i) => {
    const trees = b.trees.map((t) => {
      const ko = (KO.tree[g.cls] || {})[t.name];
      if (!ko) missing.add(`나무 ${g.cls}:${t.name}`);
      const pts = t.talents.reduce((s, x) => s + x.pts, 0);
      for (const x of t.talents) if (x.spell) spells.add(x.spell);
      const key = `${g.cls}:${t.name}`;
      const lsig = layoutSig(t);
      if (!layout[key]) layout[key] = { n: ko || t.name, icon: t.icon, sig: lsig, t: t.talents.map((x) => [x.row, x.col, x.max, x.spell, x.icon]) };
      else if (layout[key].sig !== lsig) throw new Error(`나무 모양이 빌드마다 다름: ${key} (${g.url})`);
      return { k: key, pts, p: t.talents.map((x) => x.pts).join('') };
    });
    const v = variantOf(b);
    return { cat: catOf(b.h2), name: v.ko, en: v.en, calc: b.calc, trees,
      _i: i, _h2: b.h2, _text: b.inPane ? ((b.paneText || '').length >= 40 ? b.paneText : '') : [b.before, b.after].filter(Boolean).join('\n'), _shared: b.shared || '', _rec: /recommended/i.test(b.tab || '') };
  });
  // 같은 제목(h2) 아래 첫 빌드의 글 = 탭 빌드들의 공통 설명(탭 안에 글이 없는 빌드용)
  for (const b of built) b._intro = b._shared || (built.find((x) => x._h2 === b._h2) || {})._text || '';
  // 범용성 순서(12-09 「제일 범용성 높은 걸 우선으로」) = 공격대·던전 → 공격대 → 던전 → PvE → 탱커 겸용 → 필드·레벨업 → PvP
  //   같은 갈래 안 = 가이드가 「Recommended」 단 탭 먼저 · 나머지는 가이드 순서(작성자가 기본을 먼저 둔다)
  const builds = built.slice().sort((a, b) => CAT_ORDER.indexOf(a.cat) - CAT_ORDER.indexOf(b.cat) || b._rec - a._rec || a._i - b._i);
  // 같은 갈래에 빌드가 여럿 = 이름 없는 것이 하나면 「기본」 · 둘 이상이면 1 · 2
  const byCat = {};
  for (const b of builds) (byCat[b.cat] ||= []).push(b);
  for (const list of Object.values(byCat)) {
    if (list.length < 2) continue;
    const blank = list.filter((b) => !b.name);
    if (blank.length === 1) blank[0].name = '기본';
    else blank.forEach((b, i) => { b.name = String(i + 1); });
  }
  // 점수가 똑같은 빌드 = 앞 빌드 번호(화면 「= ○○ 과 같음」) · 설명 = talent-notes.json(사람이 쓴 한글 2~3줄)
  const sigs = [];
  for (const b of builds) {
    const sig = b.trees.map((t) => t.p).join('|');
    const same = sigs.indexOf(sig);
    sigs.push(sig);
    if (same >= 0) b.same = same;
    const key = `${id}|${b.cat}|${b.en || b.name}`;
    const note = NOTES[key];
    if (note) { b.note = note.ko; if (note.sig !== sig) { b.noteOld = 1; staleNotes.push(key); } }
    else noNotes.push(key);
    b._key = key; b._sig = sig;
  }
  specs[id] = { url: g.url, title: g.title, updated: g.updated, builds };
}

// 특성 한글 이름 — 없는 것만 받는다(하루 1번 갱신에서 거의 0건)
const need = [...spells].filter((s) => !names[s]);
for (let i = 0; i < need.length; i += 8) {
  await Promise.all(need.slice(i, i + 8).map(async (s) => {
    try {
      const j = await (await fetch(`https://nether.wowhead.com/forever/tooltip/spell/${s}?locale=1`)).json();
      if (j && j.name) names[s] = j.name;
    } catch (e) { /* 다음 갱신 때 다시 */ }
  }));
}
const nm = {};
for (const s of spells) if (names[s]) nm[s] = names[s];

fs.writeFileSync(namesPath, JSON.stringify(names, null, 0));
// 설명 쓸 재료(--notes-input) = 빌드마다 찍은 특성(한글) · 같은 제목 첫 빌드와 다른 점 · 가이드 글
if (process.argv.includes('--notes-input')) {
  const pick = (b) => b.trees.map((t) => { const L = layout[t.k]; return `${L.n} ${t.pts}: ` + L.t.map((x, i) => (+t.p[i] ? `${names[x[3]] || x[3]} ${t.p[i]}/${x[2]}` : '')).filter(Boolean).join(', '); });
  const rows = [];
  for (const [id, sp] of Object.entries(specs)) {
    const g = bis.guides.find((x) => x.id === id);
    for (const b of sp.builds) {
      const first = sp.builds.find((x) => x._h2 === b._h2);
      const diff = first && first !== b ? b.trees.map((t, ti) => { const L = layout[t.k]; return L.t.map((x, i) => { const d = +t.p[i] - +first.trees[ti].p[i]; return d ? `${names[x[3]] || x[3]} ${d > 0 ? '+' : ''}${d}` : ''; }).filter(Boolean).join(', '); }).filter(Boolean).join(' / ') : '';
      rows.push({ key: b._key, sig: b._sig, spec: `${g.clsKo} ${g.specKo}(${g.roleKo})`, cat: b.cat, name: b.name, en: b.en,
        points: b.trees.map((t) => t.pts).join('/'), talents: pick(b), diffFromSectionFirst: diff, guideText: b._text, sectionIntro: b._intro === b._text ? '' : b._intro });
    }
  }
  fs.writeFileSync('work/talent-notes-input.json', JSON.stringify(rows, null, 1));
  console.log('설명 재료 = work/talent-notes-input.json', rows.length);
}
for (const sp of Object.values(specs)) for (const b of sp.builds) for (const k of Object.keys(b)) if (k[0] === '_') delete b[k];
for (const l of Object.values(layout)) delete l.sig;
const out = { scrapedAt: raw.scrapedAt, failed: raw.failed || [], names: nm, trees: layout, specs };
const file = path.join(outDir, 'talents.json');
const prev = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : null;
// 바뀐 게 없으면 시각만 바뀐 파일을 올리지 않는다(매일 커밋 소음)
if (prev && JSON.stringify({ ...prev, scrapedAt: 0 }) === JSON.stringify({ ...out, scrapedAt: 0 })) console.log('talents.json 그대로');
else { fs.writeFileSync(file, JSON.stringify(out)); console.log('talents.json 씀'); }
console.log(`전문화 ${Object.keys(specs).length} · 빌드 ${Object.values(specs).reduce((s, x) => s + x.builds.length, 0)} · 특성 ${spells.size} · 한글 이름 ${Object.keys(nm).length} · 새로 받음 ${need.length}`);
if (missing.size) console.log('옮길 이름(talent-ko.json):', [...missing].join(' | '));
if (noNotes.length) console.log(`설명 없음 ${noNotes.length}(talent-notes.json):`, noNotes.slice(0, 12).join(' | '));
if (staleNotes.length) console.log(`가이드가 바뀐 뒤 옛 설명 ${staleNotes.length}:`, staleNotes.join(' | '));
