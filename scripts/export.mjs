// 1단계 — wowsims 사이트의 기본 설정을 그대로 뽑는다.
// 특성 페이지마다 「Preset Configurations」 칩을 하나씩 눌러 Export → CLI 의 요청 JSON 을 저장한다.
// (사이트가 고르는 장비·특성·딜 순서·버프·보스를 우리가 다시 짓지 않는다 = 사이트가 바뀌면 같이 바뀐다)
// 사용: node scripts/export.mjs <출력 폴더> [spec 경로 ...]
import { chromium } from 'playwright';
import fs from 'node:fs';
import path from 'node:path';

const BASE = 'https://www.wowsims.com/forever/';
const outDir = process.argv[2] || 'work/requests';
const only = process.argv.slice(3);
const SPECS = JSON.parse(fs.readFileSync(new URL('../specs.json', import.meta.url), 'utf8'));
fs.mkdirSync(outDir, { recursive: true });

const slug = (t) => (t || '').toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, '');

async function exportSpec(browser, s) {
  const ctx = await browser.newContext({ viewport: { width: 1600, height: 900 } });
  const page = await ctx.newPage();
  const out = [];
  try {
    await page.goto(BASE + s.path + '/', { waitUntil: 'networkidle', timeout: 120000 });
    await page.waitForSelector('[data-testid="export-link"]', { timeout: 60000 });
    await page.waitForTimeout(1500);
    // 첫 방문 안내(투어) 닫기
    const skip = page.getByText('Skip tour', { exact: true });
    if (await skip.count()) { await skip.first().click(); await page.waitForTimeout(500); }

    // 「Preset Configurations」 칸 = 머리 + 칩들 · 무리 이름(FURY 등)은 칩 위 글자
    const box = page.locator('[data-testid=content-block-header]', { hasText: 'Preset Configurations' }).first().locator('xpath=..');
    let chips = [{ i: -1, name: 'Default', group: '' }];
    if (await box.count()) {
      chips = await box.evaluate((el) => [...el.querySelectorAll('[data-testid="saved-data-set-chip"]')].map((c, i) => {
        // 칩에서 위로 올라가며 앞 형제를 훑는다 — 칩·칩 묶음·칸 머리는 건너뛰고, 처음 만나는 글자 = 무리 이름(없으면 빈칸)
        const isChipish = (e) => e.matches('[data-testid="saved-data-set-chip"]') || e.querySelector('[data-testid="saved-data-set-chip"]');
        const isHeader = (e) => e.matches('[data-testid="content-block-header"]') || e.querySelector('[data-testid="content-block-header"]');
        let g = c, label = '';
        while (g && g !== el && !label) {
          for (let p = g.previousElementSibling; p && !label; p = p.previousElementSibling) {
            if (isHeader(p)) { g = null; break; }
            if (!isChipish(p) && p.textContent.trim()) label = p.textContent.trim();
          }
          g = g && g.parentElement;
        }
        return { i, name: c.textContent.trim(), group: label };
      }));
    }
    for (const ch of chips) {
      if (ch.i >= 0) await box.locator('[data-testid="saved-data-set-chip"]').nth(ch.i).click();
      await page.waitForTimeout(1500);
      await page.locator('[data-testid="export-link"]').click();
      await page.getByText('CLI', { exact: true }).first().click();
      const ta = page.locator('textarea').first();
      await ta.waitFor({ timeout: 20000 });
      const json = await ta.inputValue();
      JSON.parse(json); // 깨진 내보내기면 여기서 실패
      await page.keyboard.press('Escape');
      await page.waitForTimeout(500);
      const id = [slug(s.path), slug(ch.group) || 'preset', slug(ch.name)].join('__');
      fs.writeFileSync(path.join(outDir, id + '.json'), json);
      out.push({ spec: s.path, group: ch.group, preset: ch.name, file: id + '.json' });
      console.log('ok', id);
    }
  } finally {
    await ctx.close();
  }
  return out;
}

const browser = await chromium.launch();
const index = [];
const failed = [];
for (const s of SPECS) {
  if (only.length && !only.includes(s.path)) continue;
  let got = null, err = '';
  for (let attempt = 1; attempt <= 2 && !got; attempt++) {
    try { got = await exportSpec(browser, s); }
    catch (e) { err = e.message.split('\n')[0]; console.log(`FAIL(${attempt})`, s.path, err); }
  }
  if (got && got.length) index.push(...got); else failed.push({ spec: s.path, error: err || 'no presets' });
}
await browser.close();
fs.writeFileSync(path.join(outDir, '_index.json'), JSON.stringify({ index, failed }, null, 1));
console.log(`presets ${index.length} · failed specs ${failed.length}`);
if (!index.length) process.exit(1);
