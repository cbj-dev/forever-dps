// 3단계 — 계산 결과를 화면용 자료로 만든다.
//  · 전문화 = 특성 문자열에서 점수가 가장 많은 나무(프리셋 이름을 해석하지 않는다)
//  · 이번에 못 뽑은 특성은 지난 값을 그대로 두고 「옛 값」 표시(통째로 사라지지 않게)
//  · 숫자가 바뀌었을 때만 latest.json 을 바꾸고, 바뀌기 전 판을 history/ 에 남긴다(화면의 ▲▼ = 그 판 대비)
// 사용: node scripts/build.mjs <run 결과 json> <docs/data 폴더>
import fs from 'node:fs';
import path from 'node:path';

const [rawFile, dataDir] = process.argv.slice(2);
const raw = JSON.parse(fs.readFileSync(rawFile, 'utf8'));
const SPECS = JSON.parse(fs.readFileSync(new URL('../specs.json', import.meta.url), 'utf8'));
const TREES = {
  Warrior: ['무기', '분노', '방어'], Rogue: ['암살', '전투', '잠행'], Hunter: ['야수', '사격', '생존'],
  Mage: ['비전', '화염', '냉기'], Warlock: ['고통', '악마', '파괴'], Priest: ['수양', '신성', '암흑'],
  Druid: ['조화', '야성', '회복'], Paladin: ['신성', '보호', '징벌'], Shaman: ['정기', '고양', '복원'],
};
const CLASS_KO = { Warrior: '전사', Rogue: '도적', Hunter: '사냥꾼', Mage: '마법사', Warlock: '흑마법사', Priest: '사제', Druid: '드루이드', Paladin: '성기사', Shaman: '주술사' };
const TREE_KEYS = {
  Warrior: ['arms', 'fury', 'prot'], Rogue: ['assassination', 'combat', 'subtlety'], Hunter: ['bm', 'mm', 'sv'],
  Mage: ['arcane', 'fire', 'frost'], Warlock: ['affliction', 'demonology', 'destruction'], Priest: ['discipline', 'holy', 'shadow'],
  Druid: ['balance', 'feral', 'resto'], Paladin: ['holy', 'prot', 'ret'], Shaman: ['elemental', 'enhancement', 'resto'],
};

function treeOf(cls, talents) {
  const parts = (talents || '').split('-');
  const pts = [0, 1, 2].map((i) => [...(parts[i] || '')].reduce((a, c) => a + (+c || 0), 0));
  const best = pts.indexOf(Math.max(...pts));
  return { idx: best, points: pts };
}

const latestFile = path.join(dataDir, 'latest.json');
const prev = !process.env.FRESH && fs.existsSync(latestFile) ? JSON.parse(fs.readFileSync(latestFile, 'utf8')) : null;
const prevById = new Map((prev?.rows || []).map((r) => [r.id, r]));

const now = new Date();
const rows = raw.rows.map((r) => {
  const t = treeOf(r.cls, r.talents);
  const spec = SPECS.find((s) => s.path === r.spec) || {};
  const id = `${r.spec}::${r.group}::${r.preset}::${r.targets}`;
  const base = raw.rows.find((x) => x.spec === r.spec && x.group === r.group && x.preset === r.preset && x.targets === 1);
  return {
    id, page: r.spec, cls: r.cls, clsKo: CLASS_KO[r.cls] || r.cls, pageNote: spec.note || '',
    tree: TREE_KEYS[r.cls]?.[t.idx] || '', treeKo: TREES[r.cls]?.[t.idx] || '', points: t.points.join('/'),
    group: r.group, preset: r.preset,
    // 무리 이름이 프리셋 이름 앞에 이미 있으면(Fire · Fire, Arcane · Arcane Fire) 무리 이름은 뺀다
    presetLabel: (r.preset === 'Default' ? [r.group, '기본'] : r.preset.toLowerCase().startsWith((r.group || '').toLowerCase()) ? [r.preset] : [r.group, r.preset]).filter(Boolean).join(' · '), race: r.race, talents: r.talents,
    dps: r.dps, sd: r.sd, err: r.err, duration: r.duration, targets: r.targets,
    // 단일 대비 배율 — 1.03 아래 = 사이트 기본 딜 순서가 광역기를 안 쓴다 · 1 아래 = 대상이 늘었는데 딜이 준다(이상값)
    ratio: r.targets > 1 && base ? Math.round((r.dps / base.dps) * 100) / 100 : null,
  };
});

// 이번에 빠진 특성 페이지 = 지난 값 유지
const gotPages = new Set(rows.map((r) => r.page));
for (const p of prev?.rows || []) {
  if (!gotPages.has(p.page)) rows.push({ ...p, stale: true, prevDps: undefined });
}

const sig = (rs) => JSON.stringify(rs.map((r) => [r.id, r.dps, !!r.stale]).sort());
const changed = !prev || sig(rows) !== sig(prev.rows.map((r) => ({ ...r }))) || prev.cliVersion !== raw.cliVersion;

if (!changed) {
  console.log('no change');
  process.exit(0);
}

// 바뀌기 전 판 보관 + ▲▼ 기준
if (prev) {
  fs.mkdirSync(path.join(dataDir, 'history'), { recursive: true });
  const stamp = prev.changedAt.replace(/[:]/g, '').replace(/\..*$/, '');
  fs.writeFileSync(path.join(dataDir, 'history', `${stamp}.json`), JSON.stringify(prev));
  for (const r of rows) {
    const o = prevById.get(r.id);
    if (o && !r.stale) r.prevDps = o.dps;
  }
}
const histDir = path.join(dataDir, 'history');
const history = fs.existsSync(histDir) ? fs.readdirSync(histDir).filter((f) => /^\d.*\.json$/.test(f)).sort().reverse() : [];

rows.sort((a, b) => b.dps - a.dps);
const out = {
  changedAt: now.toISOString(),
  prevChangedAt: prev?.changedAt || null,
  cliVersion: raw.cliVersion,
  iterations: raw.iterations,
  iterationsAoe: raw.iterationsAoe || raw.iterations,
  targetSets: raw.targetSets || [1],
  failed: raw.failed,
  history,
  rows,
};
fs.mkdirSync(dataDir, { recursive: true });
fs.writeFileSync(latestFile, JSON.stringify(out, null, 1));
console.log(`changed · rows ${rows.length} · failed ${raw.failed.length}`);
