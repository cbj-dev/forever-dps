// 특성 1단계 — 와우헤드 와우 포에버 「talent-builds」 가이드를 통째로 읽는다(사람이 쓴 가이드 = 전문화마다 빌드 여러 벌).
// 직업별 가이드 목록에서 「talent-builds」 주소를 찾아(새 가이드가 생기면 저절로 들어온다)
// 본문에 박힌 특성 계산기(.ctc-main)마다 = 바로 위 제목(h2·h3·h4) · 탭 이름 · 나무 3개 · 칸(줄·칸·찍은 점수·최대·아이콘·주문) · 필요 레벨 · 계산기 주소.
// 사용: node scripts/talent-scrape.mjs <출력 json>
import { chromium } from 'playwright';
import fs from 'node:fs';
import path from 'node:path';

const out = process.argv[2] || 'work/talent-raw.json';
const CLASSES = ['warrior', 'rogue', 'hunter', 'mage', 'warlock', 'priest', 'druid', 'paladin', 'shaman'];
const UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36';

// 페이지 안에서 도는 함수 — 본문 순서대로 제목(h2·h3)과 계산기를 따라간다
function readBuilds() {
  const tabOf = (el) => {
    const pane = el.closest('.tabbed-contents > div');
    if (!pane) return '';
    const i = [...pane.parentElement.children].indexOf(pane);
    const w = pane.closest('.tabs-wrapper');
    const btn = w && w.querySelectorAll('.tabs button')[i];
    return btn ? btn.innerText.trim() : '';
  };
  const nodes = [...document.querySelectorAll('h2, h3, h4, .ctc-main')].filter((e) => e.matches('.ctc-main') || !e.closest('.ctc-main'));
  const builds = [];
  let h2 = '', h3 = '', h4 = '';
  for (const e of nodes) {
    if (e.tagName === 'H2') { h2 = e.innerText.trim(); h3 = h4 = ''; continue; }
    if (e.tagName === 'H3') { h3 = e.innerText.trim(); h4 = ''; continue; }
    if (e.tagName === 'H4') { h4 = e.innerText.trim(); continue; }
    const open = e.querySelector('a[href*="/talent-calc/"]');
    const trees = [...e.querySelectorAll('.ctc-tree')].map((t) => ({
      specId: +t.dataset.specId,
      name: t.querySelector('.ctc-tree-header-name')?.innerText.trim() || '',
      icon: (t.querySelector('.ctc-tree-header-icon img')?.src.match(/\/([^/]+)\.jpg/) || [])[1] || '',
      talents: [...t.querySelectorAll('.ctc-tree-talent')].map((n) => {
        const a = n.querySelector('a[href*="spell="]');
        const m = a && a.href.match(/spell=(\d+)(?:\/([a-z0-9-]+))?/);
        const bg = n.querySelector('ins')?.getAttribute('style') || '';
        return {
          row: +n.dataset.row, col: +n.dataset.col,
          pts: +n.dataset.points || 0, max: +n.dataset.maxPoints || 0,
          spell: m ? +m[1] : 0, slug: m ? m[2] || '' : '',
          icon: (bg.match(/\/([^/]+)\.jpg/) || [])[1] || '',
        };
      }),
    }));
    builds.push({
      h2, h3, h4, tab: tabOf(e),
      level: +(e.querySelector('.ctc-main-status-required-level b')?.innerText || 0),
      calc: open ? open.href : '',
      trees,
    });
  }
  // 빌드 설명 = 본문 글을 제목·계산기 사이 토막으로 나눠, 계산기 바로 앞 토막(before)과 바로 뒤 토막(after)
  //   본문 = 첫 제목 막대(h2.heading-bar)가 든 상자 · 광고·탭 단추·계산기 안 글은 뺀다
  const body = document.querySelector('h2.heading-bar')?.parentElement;
  if (body) {
    const segs = [];
    let cur = { text: '', calc: -1 };
    const mains = [...body.querySelectorAll('.ctc-main')];
    let pane = null; // 탭 칸 = 그 안 글은 그 칸 계산기 것(탭 빌드 글이 한 칸씩 밀리던 것 · 12-09)
    const flush = (next) => { segs.push(cur); cur = { text: '', calc: next, pane }; };
    const skip = (el) => el.matches('script, style, iframe, button, .tabs, [id^="adl"], [class*="block-"], [id*="ad-"], .ctc-main *');
    const walk = (n) => {
      for (const c of n.childNodes) {
        if (c.nodeType === 3) { cur.text += c.textContent; continue; }
        if (c.nodeType !== 1 || skip(c)) continue;
        if (/^H[2-4]$/.test(c.tagName)) { flush(-1); cur.head = c.innerText.trim(); continue; }
        if (c.matches('.tabbed-contents > div')) { cur.nextPane = c; const prev = pane; pane = c; flush(-1); walk(c); pane = prev; flush(-1); continue; }
        if (c.matches('.ctc-main')) { cur.before = mains.indexOf(c); flush(mains.indexOf(c)); continue; }
        if (c.tagName === 'BR') { cur.text += '\n'; continue; }
        const block = /^(P|DIV|LI|UL|OL|TABLE|TR)$/.test(c.tagName);
        if (block) cur.text += '\n';
        walk(c);
        if (block) cur.text += '\n';
      }
    };
    walk(body);
    flush(-1);
    const tidy = (t) => (t || '').replace(/[ \t ]+/g, ' ').replace(/\s*\n\s*/g, '\n').replace(/\n{2,}/g, '\n').trim().slice(0, 2500);
    // 탭 칸에 계산기가 하나뿐이면 = 그 칸 글 전부가 그 빌드 설명
    mains.forEach((m, i) => {
      const p = m.closest('.tabbed-contents > div');
      if (!p || !builds[i]) return;
      builds[i].inPane = true;
      // 탭 위 글(첫 탭 들어가기 직전 토막) = 탭 빌드들의 공통 설명
      const sh = segs.find((x) => x.nextPane === p.parentElement.firstElementChild);
      if (sh) builds[i].shared = tidy(sh.text);
      if (p.querySelectorAll('.ctc-main').length === 1) builds[i].paneText = tidy(segs.filter((x) => x.pane === p).map((x) => x.text).join('\n'));
    });
    for (const s of segs) {
      if (s.before != null && builds[s.before]) builds[s.before].before = tidy(s.text);
      // 뒤 토막이 다음 계산기에서 끝나면 = 다음 탭 빌드의 앞 글 → 이 빌드 것으로 안 셈
      if (s.calc >= 0 && builds[s.calc] && s.before == null) builds[s.calc].after = tidy(s.text);
    }
  }
  const upd = (document.body.innerText.match(/Last Updated:?\s*([^\n]+)/i) || [])[1] || '';
  return { title: document.querySelector('h1')?.innerText.trim() || document.title, updated: upd.trim(), builds };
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
      .filter((h) => new RegExp(`/forever/guide/classes/${cls}/[a-z-]+/talent-builds[a-z-]*$`).test(h)))], cls);
  } catch (e) { failed.push({ cls, error: e.message.split('\n')[0] }); }
  await p.close();
  for (const url of urls) {
    let g = null, err = '';
    for (let a = 1; a <= 2 && !g; a++) {
      const gp = await ctx.newPage();
      try {
        await gp.goto(url, { waitUntil: 'domcontentloaded', timeout: 90000 });
        await gp.waitForSelector('.ctc-main .ctc-tree-talent', { timeout: 30000 });
        await gp.waitForTimeout(1500);
        // 계산기 머리(점수·계산기 주소)는 화면에 들어와야 그려진다 → 하나씩 보이게 굴린다(탭 속 것은 탭을 눌러)
        for (const h of await gp.$$('.ctc-main')) {
          await h.evaluate((e) => { const pane = e.closest('.tabbed-contents > div'); const w = pane && pane.closest('.tabs-wrapper'); const i = pane ? [...pane.parentElement.children].indexOf(pane) : -1; const btn = w && w.querySelectorAll('.tabs button')[i]; if (btn) btn.click(); e.scrollIntoView({ block: 'center' }); });
          await gp.waitForTimeout(350);
        }
        g = await gp.evaluate(readBuilds);
        if (!g.builds.length) { err = 'no builds'; g = null; }
      } catch (e) { err = e.message.split('\n')[0]; }
      await gp.close();
    }
    const m = url.match(/classes\/([a-z]+)\/([a-z-]+)\/talent-builds(?:-(?:pve-|pvp-)?([a-z]+))?$/);
    if (g) { guides.push({ url, cls: m[1], spec: m[2], role: m[3] || '', ...g }); console.log('ok', url.replace(/.*classes\//, ''), g.builds.length); }
    else { failed.push({ url, error: err }); console.log('FAIL', url, err); }
  }
}
await browser.close();
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, JSON.stringify({ scrapedAt: new Date().toISOString(), guides, failed }, null, 1));
console.log(`guides ${guides.length} · failed ${failed.length}`);
if (!guides.length) process.exit(1);
