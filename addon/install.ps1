# Souledge 길드 팩 설치 — 와우 포에버(_forever_) 애드온 폴더를 찾아 SouledgeKit 을 넣는다
#   찾는 곳 = 블리자드 설치 기록(레지스트리) → 모든 드라이브의 흔한 자리 → 못 찾으면 폴더 고르기 창
#   권한이 없으면(Program Files) 관리자 권한으로 한 번 더 실행
param([string]$Game = '', [switch]$Elevated)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$src = Join-Path $here 'SouledgeKit'
function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }

Say ''
Say '  Souledge 길드 팩 설치' Cyan
Say ''
if (-not (Test-Path (Join-Path $src 'SouledgeKit.toc'))) {
    Say '  압축을 먼저 풀어 주세요 — SouledgeKit 폴더가 install.cmd 옆에 있어야 합니다.' Red
    exit 1
}

function Find-Forever {
    $cands = New-Object System.Collections.Generic.List[string]
    foreach ($k in 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft', 'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft') {
        try {
            $p = (Get-ItemProperty $k -ErrorAction Stop).InstallPath
            if ($p) { $p = $p.TrimEnd('\'); $cands.Add($p); $cands.Add((Split-Path $p -Parent)) }
        } catch {}
    }
    foreach ($d in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        if (-not $d.Root) { continue }
        foreach ($sub in 'Program Files (x86)\World of Warcraft', 'Program Files\World of Warcraft', 'World of Warcraft', 'Games\World of Warcraft', 'Game\World of Warcraft', 'Blizzard\World of Warcraft', 'Battle.net\World of Warcraft') {
            $cands.Add((Join-Path $d.Root $sub))
        }
    }
    $found = @()
    foreach ($c in $cands) {
        if (-not $c) { continue }
        $f = if ((Split-Path $c -Leaf) -eq '_forever_') { $c } else { Join-Path $c '_forever_' }
        if (Test-Path $f) { $found += (Resolve-Path $f).Path }
    }
    return @($found | Select-Object -Unique)
}

if (-not $Game) {
    $list = Find-Forever
    if ($list.Count -eq 1) {
        $Game = $list[0]
    } elseif ($list.Count -gt 1) {
        Say '  와우 포에버 폴더가 여러 개입니다:'
        for ($i = 0; $i -lt $list.Count; $i++) { Say ("   {0}) {1}" -f ($i + 1), $list[$i]) }
        $n = Read-Host '  넣을 번호'
        $Game = $list[[int]$n - 1]
    } else {
        Say '  와우 포에버 폴더를 찾지 못했습니다 — 창에서 World of Warcraft 폴더(또는 그 안의 _forever_)를 골라 주세요.' Yellow
        Add-Type -AssemblyName System.Windows.Forms
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'World of Warcraft 폴더 또는 _forever_ 폴더를 고르세요'
        if ($dlg.ShowDialog() -ne 'OK') { Say '  취소했습니다.' Red; exit 1 }
        $p = $dlg.SelectedPath
        if ((Split-Path $p -Leaf) -ne '_forever_' -and (Test-Path (Join-Path $p '_forever_'))) { $p = Join-Path $p '_forever_' }
        $Game = $p
    }
}

$addons = Join-Path $Game 'Interface\AddOns'
Say "  설치할 곳: $addons"
if (Test-Path (Join-Path $addons 'SouledgeTools')) {
    Say '  이 PC 에는 Souledge Tools(전체판)가 이미 있어 길드 팩을 넣지 않습니다(같은 기능이 두 번 돌게 됨).' Yellow
    exit 0
}
$dst = Join-Path $addons 'SouledgeKit'
try {
    New-Item -ItemType Directory -Force $addons | Out-Null
    if (Test-Path $dst) { Remove-Item $dst -Recurse -Force }   # 옛 판 = 길드 팩 폴더만 바꿈(설정은 WTF 폴더에 그대로)
    Copy-Item $src $dst -Recurse -Force
} catch {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) {
        Say '  이 폴더에 쓸 권한이 없어 관리자 권한으로 다시 실행합니다(예 를 눌러 주세요).' Yellow
        Start-Process powershell -Verb RunAs -Wait -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Game', "`"$Game`"", '-Elevated')
        exit 0
    }
    Say ("  설치 실패: " + $_.Exception.Message) Red
    if ($Elevated) { Read-Host "  Enter 를 누르면 닫힙니다" | Out-Null }
    exit 1
}
$ver = (Select-String -Path (Join-Path $dst 'SouledgeKit.toc') -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value
Say ''
Say "  설치 끝 — Souledge 길드 팩 $ver" Green
Say '  게임이 켜져 있으면 껐다 켜 주세요(새 애드온은 /reload 로는 안 잡힙니다).'
Say '  캐릭터 고르는 화면 왼쪽 아래 [애드온] 에서 「Souledge 길드 팩」이 켜져 있는지 확인 · 설정 = 게임 안에서 /sk'
Say ''
if ($Elevated) { Read-Host "  Enter 를 누르면 닫힙니다" | Out-Null }
