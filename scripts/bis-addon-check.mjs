// 애드온 BisData.lua ↔ 웹 bis.json(또는 새로 긁은 것을 bis-build 한 결과) 부위·순위·아이템 대조
// 사용: node scripts/bis-addon-check.mjs <BisData.lua> <bis.json>
import fs from 'node:fs';
const [luaPath, jsonPath] = process.argv.slice(2);
const lua = fs.readFileSync(luaPath, 'utf8');
const site = JSON.parse(fs.readFileSync(jsonPath, 'utf8'));
const MAP = { resto: 'druid/restoration', balance: 'druid/balance', bm: 'hunter/beast-mastery' };

// 애드온 파싱: spec = { ... SLOT = { { tier, "tag", id, "name", ...}, ... }, ... }
const addon = {};
let spec = null, slot = null;
for (const line of lua.split(/\r?\n/)) {
  let m;
  if ((m = line.match(/^  (\w+) = \{ title/))) { spec = m[1]; addon[spec] = {}; continue; }
  if (spec && (m = line.match(/^    (\w+) = \{\s*$/))) { slot = m[1]; addon[spec][slot] = []; continue; }
  if (/, "A" \},\s*$/.test(line)) continue; // 얼라 전용 = 사이트(호드만)에 없음
  if (spec && slot && (m = line.match(/^\s+\{ (\d), "([^"]*)", (\d+), "([^"]*)"/))) addon[spec][slot].push({ tier: +m[1], tag: m[2], id: +m[3], name: m[4] });
}

const GRP = { MAIN: 'WEAPON', OFF: 'WEAPON', MAINHAND: 'WEAPON', OFFHAND: 'WEAPON', TWOHAND: 'WEAPON', ONEHAND: 'WEAPON', RANGED: 'RANGED', IDOL: 'RANGED' };
const grp = (k) => GRP[k] || k;
const nameOf = (id) => (site.items && site.items[id] && (site.items[id].ko || site.items[id].name)) || '';
let diffs = 0;
for (const [k, gid] of Object.entries(MAP)) {
  const g = site.guides.find((x) => x.id === gid);
  if (!g) { console.log('웹에 없음', gid); continue; }
  const a0 = addon[k] || {}; const a = {}; for (const [s2, l] of Object.entries(a0)) (a[grp(s2)] ||= []).push(...l);
const ws0 = {}; for (const b of g.builds) for (const [s2, cs] of Object.entries(b.slots)) (ws0[grp(s2)] ||= []).push(...cs);
  const slots = new Set([...Object.keys(a), ...Object.keys(ws0)]);
  console.log(`\n=== ${k} (${gid}) builds=${g.builds.length}`);
  for (const s of slots) {
    const w = [];
    for (const c of ws0[s] || []) for (const r of c.rows) for (const it of r.items) w.push({ tier: r.tier, id: it.id, cat: c.cat, side: it.side || '' });
    const al = a[s] || [];
    const key = (x) => `${x.tier}:${x.id}`;
    const ws = new Set(w.map(key)), as = new Set(al.map(key));
    const onlyW = w.filter((x) => !as.has(key(x)));
    const onlyA = al.filter((x) => !ws.has(key(x)));
    if (onlyW.length || onlyA.length) {
      diffs++;
      console.log(` [${s}]`);
      for (const x of onlyW) console.log(`   웹만  ${x.tier}순위 ${x.id} ${nameOf(x.id)} ${x.cat ? '(' + x.cat + ')' : ''}${x.side}`);
      for (const x of onlyA) console.log(`   애드온만 ${x.tier}순위 ${x.id} ${x.name} ${x.tag}`);
    }
  }
}
console.log('\n다른 부위 수:', diffs);
