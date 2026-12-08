// 티어 0(던전 1세트) 부위 = 직업 · 부위 · 귀속 — 와우헤드 포에버 한국어 툴팁에서
// 쓰는 곳 = scripts/t0-build.mjs(드랍 보스는 브라우저에서 따로 받아 합친다)
// 실행: node scripts/t0-tooltips.mjs > work/t0-tooltips.json
const SLOT = { 머리: 'HEAD', 어깨: 'SHOULDER', 가슴: 'CHEST', 손목: 'WRIST', 손: 'HANDS', 허리: 'WAIST', 다리: 'LEGS', 발: 'FEET' };
const out = [];
for (let id = 16660; id <= 16740; id++) {
  const r = await fetch(`https://nether.wowhead.com/forever/tooltip/item/${id}?locale=1`);
  if (!r.ok) continue;
  const j = await r.json();
  if (!j || !j.tooltip) continue;
  const t = j.tooltip.replace(/<br\s*\/?>/g, '\n').replace(/<\/?(td|th|tr|table)[^>]*>/g, '\n').replace(/<[^>]+>/g, '').replace(/&nbsp;/g, ' ');
  // 포에버 툴팁엔 「직업:」 줄이 없다 → 세트 링크(item-set=번호)로 가른다
  const set = j.tooltip.match(/item-set=(\d+)\/[^"]*" class="q">([^<]+)/) || [];
  if (!set[1]) continue;
  const lines = t.split('\n').map((s) => s.trim()).filter(Boolean);
  const slot = lines.map((s) => SLOT[s]).find(Boolean);
  if (!slot) continue;
  const bop = /획득 시 귀속/.test(t);
  out.push({ id, n: j.name, set: +set[1], setName: set[2], slot, bop, icon: j.icon || '' });
}
console.log(JSON.stringify(out, null, 1));
