// BiS 1단계 — 와우헤드 와우 포에버 BiS 가이드를 통째로 읽는다(사람이 쓴 가이드 = 순위·대안·얻는 곳).
// 직업별 가이드 목록에서 「bis-gear」 주소를 찾아(새 가이드가 생기면 저절로 들어온다) 표를 그대로 뽑는다.
// 사용: node scripts/bis-scrape.mjs <출력 json>
import { chromium } from 'playwright';
import fs from 'node:fs';
import path from 'node:path';

const out = process.argv[2] || 'work/bis-raw.json';
const CLASSES = ['warrior', 'rogue', 'hunter', 'mage', 'warlock', 'priest', 'druid', 'paladin', 'shaman'];
const UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36';

// 페이지 안에서 도는 함수 — 제목(h2·h3) 아래 표를 순서대로 읽는다
function readGuide() {
  const ent = (a) => {
    const m = a.href.match(/\/forever\/(\w+)=(\d+)/);
    return m && { type: m[1], id: +m[2], name: a.innerText.trim(), q: (a.className.match(/\bq(\d)\b/) || [])[1] };
  };
  // 칸 = 진영 표시(얼라·호드)로 나뉜 조각들 · 조각마다 글자와 링크
  const cell = (td) => {
    const parts = [];
    let cur = { side: '', text: '', ents: [] };
    const push = () => { if (cur.text.trim() || cur.ents.length) parts.push({ ...cur, text: cur.text.replace(/\s+/g, ' ').trim() }); };
    const walk = (n) => {
      for (const c of n.childNodes) {
        if (c.nodeType === 3) { cur.text += c.textContent; continue; }
        if (c.nodeType !== 1) continue;
        const bg = c.getAttribute('style') || '';
        const side = /side_alliance/.test(bg) ? 'A' : /side_horde/.test(bg) ? 'H' : '';
        if (side) { if (cur.side || cur.text.replace(/[\s/]/g, '') || cur.ents.length) { cur.text = cur.text.replace(/\/\s*$/, ''); push(); cur = { side: '', text: '', ents: [] }; } cur.side = side; walk(c); continue; }
        if (c.tagName === 'A' && c.dataset.entity) {
          const e = ent(c);
          if (e) { if (e.type === 'item') { const img = c.querySelector('img'); e.icon = img ? img.src.replace(/.*\/tiny\/|\.gif$/g, '') : ''; } cur.ents.push(e); cur.text += `{${cur.ents.length - 1}}`; continue; }
        }
        walk(c);
      }
    };
    walk(td);
    push();
    return parts;
  };
  const body = document.querySelector('#guide-body') || document.querySelector('.guide-body') || document.body;
  const els = [...body.querySelectorAll('h2,h3,h4,table')];
  let h2 = '', h3 = { id: '', text: '' }, h4 = '';
  // 탭(예: 생존 「Full Melee · Melee Weaving」) = 표가 든 탭 칸의 순번 → 같은 묶음의 탭 단추 글자
  const tabOf = (el) => {
    const pane = el.closest('.tabbed-contents > div');
    if (!pane) return '';
    const i = [...pane.parentElement.children].indexOf(pane);
    const w = pane.closest('.tabs-wrapper');
    const btn = w && w.querySelectorAll('.tabs button')[i];
    return btn ? btn.innerText.trim() : '';
  };
  const tables = [];
  for (const el of els) {
    if (el.tagName === 'H2') { h2 = el.innerText.trim(); h3 = { id: '', text: '' }; continue; }
    if (el.tagName === 'H3') { h3 = { id: el.id, text: el.innerText.trim() }; h4 = ''; continue; }
    if (el.tagName === 'H4') { h4 = el.innerText.trim(); continue; }
    if (el.parentElement.closest('table')) continue;
    const head = [...(el.rows[0]?.cells || [])].map((c) => c.innerText.trim());
    const kind = head[0] === 'Rank' && head[1] === 'Item' ? 'slot' : head[0] === 'Slot' && /Name|Item/.test(head[1]) ? 'set' : head[0] === 'Slot' && head[1] === 'Enchant' ? 'enchant' : '';
    if (!kind) continue;
    const rows = [...el.rows].slice(1).map((r) => [...r.cells].map((c, i) => (i === 0 ? c.innerText.trim() : cell(c))));
    // h4 는 같은 탭 칸 안(또는 탭 밖이면 그대로)에 있을 때만 이 표의 소제목
    const pane = el.closest('.tabbed-contents > div');
    const sub = h4 && (!pane || [...pane.querySelectorAll('h4')].some((x) => x.innerText.trim() === h4)) ? h4 : '';
    tables.push({ kind, h2, h3: h3.id, h3text: h3.text, h4: sub, tab: tabOf(el), rows });
  }
  const upd = (document.body.innerText.match(/Last Updated:?\s*([^\n]+)/i) || [])[1] || '';
  return { title: document.querySelector('h1')?.innerText.trim() || document.title, updated: upd.trim(), tables };
}

const browser = await chromium.launch();
const ctx = await browser.newContext({ userAgent: UA, viewport: { width: 1400, height: 900 } });
const guides = [];
const failed = [];
for (const cls of CLASSES) {
  const p = await ctx.newPage();
  let urls = [];
  try {
    await p.goto(`https://www.wowhead.com/forever/guides/classes/${cls}`, { waitUntil: 'domcontentloaded', timeout: 90000 });
    await p.waitForTimeout(2000);
    urls = await p.evaluate((cls) => [...new Set([...document.querySelectorAll('a[href]')].map((a) => a.href.split('#')[0])
      .filter((h) => new RegExp(`/forever/guide/classes/${cls}/[a-z-]+/bis-gear(-[a-z]+)?$`).test(h)))], cls);
  } catch (e) { failed.push({ cls, error: e.message.split('\n')[0] }); }
  await p.close();
  for (const url of urls) {
    let g = null, err = '';
    for (let a = 1; a <= 2 && !g; a++) {
      const gp = await ctx.newPage();
      try {
        await gp.goto(url, { waitUntil: 'domcontentloaded', timeout: 90000 });
        await gp.waitForSelector('h3, table', { timeout: 30000 }); // 12-13 야성(딜) 가이드 = 제목이 h2 뿐 → h3 만 기다리다 시간 초과
        await gp.waitForTimeout(1500);
        g = await gp.evaluate(readGuide);
        if (!g.tables.some((t) => t.kind === 'slot')) { err = 'no slot tables'; g = null; }
      } catch (e) { err = e.message.split('\n')[0]; }
      await gp.close();
    }
    const m = url.match(/classes\/([a-z]+)\/([a-z-]+)\/bis-gear(?:-([a-z]+))?$/);
    if (g) { guides.push({ url, cls: m[1], spec: m[2], role: m[3] || '', ...g }); console.log('ok', url.replace(/.*classes\//, ''), g.tables.length); }
    else { failed.push({ url, error: err }); console.log('FAIL', url, err); }
  }
}
await browser.close();
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, JSON.stringify({ scrapedAt: new Date().toISOString(), guides, failed }, null, 1));
console.log(`guides ${guides.length} · failed ${failed.length}`);
if (!guides.length) process.exit(1);
