# WoW Forever DPS 비교

[wowsims Forever](https://www.wowsims.com/forever/) 각 특성 페이지의 기본 프리셋(Preset Configurations)을 그대로 가져와
같은 엔진(wowsimcli)으로 돌려, 직업·전문화별 DPS 를 한 그래프로 비교합니다.

- 페이지: https://cbj-dev.github.io/forever-dps/
- 갱신: GitHub Actions 가 하루 1번(한국 06:17) — ① 사이트에서 프리셋을 Export → CLI 로 뽑고 ② 최신 wowsimcli 로 단일(20,000회)·3·5·10마리(10,000회) 계산 ③ 숫자가 바뀐 때만 `docs/data/latest.json` 갱신(이전 판 = `docs/data/history/`).
- 수동 갱신: Actions → update → Run workflow.

## 직접 돌리기

```
npm ci && npx playwright install chromium
node scripts/export.mjs work/requests
node scripts/run.mjs work/requests <wowsimcli 경로> work/raw.json
node scripts/build.mjs work/raw.json docs/data
```

자료 출처 = [wowsims/forever](https://github.com/wowsims/forever) (MIT). wowsims 팀과 무관한 개인 정리판입니다.
