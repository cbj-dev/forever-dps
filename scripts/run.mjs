// 2단계 — 뽑은 요청마다 wowsimcli 로 계산한다(같은 반복 수 · 고정 씨앗 = 판이 안 바뀌면 숫자도 그대로).
// 사용: node scripts/run.mjs <요청 폴더> <wowsimcli 경로> <출력 json>
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync } from 'node:child_process';

const [reqDir, cli, outFile] = process.argv.slice(2);
const ITER = Number(process.env.ITER || 20000);
const { index, failed } = JSON.parse(fs.readFileSync(path.join(reqDir, '_index.json'), 'utf8'));
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'fdps-'));
const cliVersion = execFileSync(cli, ['version'], { encoding: 'utf8' }).trim();

const rows = [];
const simFailed = [];
for (const r of index) {
  const req = JSON.parse(fs.readFileSync(path.join(reqDir, r.file), 'utf8'));
  req.simOptions = { ...req.simOptions, iterations: ITER, randomSeed: '101', debugFirstIteration: false };
  const inF = path.join(tmp, 'in.json'), outF = path.join(tmp, 'out.json');
  fs.writeFileSync(inF, JSON.stringify(req));
  fs.rmSync(outF, { force: true });
  try {
    execFileSync(cli, ['sim', '--infile', inF, '--outfile', outF], { stdio: 'pipe', timeout: 900000 });
    const res = JSON.parse(fs.readFileSync(outF, 'utf8'));
    if (res.error) throw new Error(JSON.stringify(res.error).slice(0, 300));
    const p = req.raid.parties[0].players[0];
    const dps = res.raidMetrics.dps;
    const n = dps.aggregatorData?.n || ITER;
    rows.push({
      spec: r.spec, group: r.group || '', preset: r.preset,
      cls: String(p.class).replace(/^Class/, ''), race: String(p.race).replace(/^Race/, ''),
      talents: p.talentsString || '',
      dps: Math.round(dps.avg * 10) / 10,
      sd: Math.round(dps.stdev * 10) / 10,
      err: Math.round((1.96 * dps.stdev / Math.sqrt(n)) * 10) / 10, // 평균의 95% 오차
      duration: req.encounter.duration, targets: (req.encounter.targets || []).length,
    });
    console.log(r.file, dps.avg.toFixed(1));
  } catch (e) {
    console.log('SIM FAIL', r.file, e.message.split('\n')[0]);
    simFailed.push({ spec: r.spec, preset: r.preset, error: e.message.split('\n')[0] });
  }
}
fs.mkdirSync(path.dirname(outFile), { recursive: true });
fs.writeFileSync(outFile, JSON.stringify({ cliVersion, iterations: ITER, rows, failed: [...failed, ...simFailed] }, null, 1));
if (!rows.length) process.exit(1);
