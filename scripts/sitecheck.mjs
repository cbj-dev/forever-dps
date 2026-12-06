// 사이트에서 직접 돌린 DPS 와 우리 CLI 값 대조용 — node sitecheck.mjs <spec 경로> <칩 번호>
import { chromium } from 'playwright';
const [spec, idx] = [process.argv[2], Number(process.argv[3] || 0)];
const b = await chromium.launch();
const p = await b.newPage({ viewport: { width: 1600, height: 900 } });
await p.goto(`https://www.wowsims.com/forever/${spec}/`, { waitUntil: 'networkidle', timeout: 120000 });
await p.waitForSelector('[data-testid="export-link"]');
await p.waitForTimeout(1500);
const skip = p.getByText('Skip tour', { exact: true }); if (await skip.count()) await skip.first().click();
await p.waitForTimeout(500);
const box = p.locator('[data-testid=content-block-header]', { hasText: 'Preset Configurations' }).locator('xpath=..');
if (await box.count()) await box.locator('[data-testid="saved-data-set-chip"]').nth(idx).click();
await p.waitForTimeout(1000);
await p.getByText('Simulate', { exact: true }).first().click();
await p.waitForFunction(() => /Last run/i.test(document.body.innerText), null, { timeout: 300000 });
await p.waitForTimeout(1000);
const t = await p.evaluate(() => { const m = document.body.innerText.match(/Last run[\s\S]{0,120}/); return m && m[0]; });
console.log(spec, idx, JSON.stringify(t));
await b.close();
