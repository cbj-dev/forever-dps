// Souledge 길드 팩 묶기 — 이 PC 의 Souledge Tools 에서 나눌 기능 파일을 가져와 addon/SouledgeKit 에 두고
// docs/addon/SouledgeKit.zip(설치 도구 포함) + docs/addon/kit.json 을 만든다
//   기능 파일 = Core · MeterReset · Fishing · CoinTracker · BisTracker · EquipIcons · LFGFilter (Souledge Tools 와 같은 파일 그대로) · 설정 창 = KitOptions.lua(길드 팩 전용)
//   ST 폴더가 없는 PC(깃허브 작업 등) = addon/SouledgeKit 에 있는 것 그대로 묶는다
//   node scripts/addon-pack.mjs [--bump]   (--bump = 판 번호 끝자리 +1)
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync } from 'node:child_process';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/(\w:)/, '$1')), '..');
const KIT = path.join(ROOT, 'addon', 'SouledgeKit');
const ST = process.env.ST_DIR || 'C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/SouledgeTools';
const SHARED = ['Core.lua', 'MeterReset.lua', 'Fishing.lua', 'FishingPanel.lua', 'CoinTracker.lua', 'BisData.lua', 'BisTracker.lua', 'EquipIcons.lua', 'LFGFilter.lua'];

if (fs.existsSync(ST)) {
  for (const f of SHARED) fs.copyFileSync(path.join(ST, f), path.join(KIT, f));
  console.log('기능 파일 가져옴 ←', ST);
} else console.log('Souledge Tools 폴더 없음 → addon/SouledgeKit 그대로');

const tocPath = path.join(KIT, 'SouledgeKit.toc');
let toc = fs.readFileSync(tocPath, 'utf8');
let ver = toc.match(/^## Version:\s*(\S+)/m)[1];
if (process.argv.includes('--bump')) {
  const p = ver.split('.').map(Number); p[p.length - 1]++; ver = p.join('.');
  toc = toc.replace(/^## Version:.*$/m, `## Version: ${ver}`);
  fs.writeFileSync(tocPath, toc);
}

// 묶을 판 = 임시 폴더(SouledgeKit/ · install.cmd · install.ps1 · README.txt) · cmd·txt = CRLF
const stage = fs.mkdtempSync(path.join(os.tmpdir(), 'skit-'));
fs.cpSync(KIT, path.join(stage, 'SouledgeKit'), { recursive: true });
for (const f of ['install.cmd', 'install.ps1', 'README.txt']) {
  let b = fs.readFileSync(path.join(ROOT, 'addon', f), 'utf8');
  if (f !== 'install.ps1') b = b.replace(/\r?\n/g, '\r\n');
  fs.writeFileSync(path.join(stage, f), b);
}
const outDir = path.join(ROOT, 'docs', 'addon');
fs.mkdirSync(outDir, { recursive: true });
const zip = path.join(outDir, 'SouledgeKit.zip');
fs.rmSync(zip, { force: true });
const items = ['SouledgeKit', 'install.cmd', 'install.ps1', 'README.txt'];
// 윈도 = 내장 tar(bsdtar · zip 을 만든다 · 깃 배시의 GNU tar 말고) · 그 밖 = zip
if (process.platform === 'win32') execFileSync(path.join(process.env.SystemRoot || 'C:/Windows', 'System32', 'tar.exe'), ['-a', '-c', '-f', zip, ...items], { cwd: stage });
else execFileSync('zip', ['-r', '-q', zip, ...items], { cwd: stage });
fs.rmSync(stage, { recursive: true, force: true });

const kb = Math.round(fs.statSync(zip).size / 1024);
const now = new Date().toISOString();
fs.writeFileSync(path.join(outDir, 'kit.json'), JSON.stringify({ version: ver, packedAt: now, kb }, null, 1) + '\n');
console.log(`묶음 끝 — v${ver} · ${kb} KB → docs/addon/SouledgeKit.zip`);
