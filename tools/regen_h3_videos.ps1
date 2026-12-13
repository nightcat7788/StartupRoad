<#
regen_h3_videos.ps1 — 用 MiniMax-H3 重出 5 段大事件视频并重建 Godot 图集

用法（分阶段，可单独执行；PowerShell 5.1 语法）：
  -Stage prepare  上传 5 张首帧并生成提交参数（不产生任何费用）
  -Stage submit   提交 5 条 H3 任务（**产生费用**，必须加 -IConfirmPaid）
  -Stage poll     查询任务状态并下载成片到 videos\h3\
  -Stage sheets   抽帧 + 拼图集，覆盖 godot_v2\assets\videos\*.jpg（自动备份）
  -Stage import   Godot 重新导入并打上 VRAM 压缩（运行时显存约 21MB）
  -Stage all      prepare → submit → poll → sheets → import

计费契约（2026-12-13 实测，connector__matrix__submit_video_generation 实时定义）：
  覆盖该模型的 M Plan 档位先扣周额度，周额度不够时改扣账户余额；
  **旧 Token Plan / 签到积分无法支付 MiniMax-H3 与 H3-Max**（只有 Hailuo-2.3 可以）。
  因此提交前请确认账户里有可扣余额或 M Plan 周额度足够。

图集规格必须与代码常量严格一致（否则切片会错位）：
  gala  : 2 张 2560x2016，每张 5 列 x 7 行 = 35 格，合计 70 帧 @12fps，帧 512x288
  ipo   : 1 张 3584x2880，7 列 x 10 行 = 70 格 @12fps，帧 512x288
  era1-4: 1 张 2304x2160，6 列 x 10 行 = 60 格 @10fps，帧 384x216（代码只读前 59 格）
#>
param(
    [ValidateSet('prepare', 'submit', 'poll', 'sheets', 'import', 'all')]
    [string]$Stage = 'prepare',
    [string]$Model = 'MiniMax-H3',
    [ValidateSet('768P', '2K')]
    [string]$Resolution = '768P',
    [int]$Duration = 5,
    [switch]$IConfirmPaid
)

$ErrorActionPreference = 'Stop'
$Repo = Split-Path -Parent $PSScriptRoot
$ArgsDir = Join-Path $Repo 'artifacts\h3_tasks\args'
$VideoDir = Join-Path $Repo 'videos\h3'
$SheetDir = Join-Path $Repo 'godot_v2\assets\videos'
$Ffmpeg = 'C:\YQwork\zgcv2\.tools\ffmpeg\ffmpeg-9.1-full_build\bin\ffmpeg.exe'
$Godot = 'C:\YQwork\zgcv2\.tools\godot\Godot_v4.3-stable_win64_console.exe'

# 与 celebration_overlay.gd / intro_scroll_overlay.gd 的常量一一对应
$Shots = @(
    @{
        key = 'gala'; prompt = 'artifacts\h3_tasks\prompt2_launch_gala.txt'
        frame = 'godot_v2\assets\art\office\office_hq_bg.png'
        w = 512; h = 288; fps = 12; cols = 5; rows = 7; total = 70; perSheet = 35
        sheets = @('gala_sheet_a.jpg', 'gala_sheet_b.jpg')
    },
    @{
        key = 'ipo'; prompt = 'artifacts\h3_tasks\p_ipo_bell.txt'
        frame = 'godot_v2\assets\art\title_key_art_v2.png'
        w = 512; h = 288; fps = 12; cols = 7; rows = 10; total = 70; perSheet = 70
        sheets = @('ipo_bell_sheet.jpg')
    },
    @{
        key = 'era1'; prompt = 'artifacts\h3_tasks\p_era1_1980s.txt'
        frame = 'artifacts\h3_tasks\refs\era1.png'
        w = 384; h = 216; fps = 10; cols = 6; rows = 10; total = 60; perSheet = 60
        sheets = @('era1_sheet.jpg')
    },
    @{
        key = 'era2'; prompt = 'artifacts\h3_tasks\p_era2_1990s.txt'
        frame = 'artifacts\h3_tasks\refs\era2.png'
        w = 384; h = 216; fps = 10; cols = 6; rows = 10; total = 60; perSheet = 60
        sheets = @('era2_sheet.jpg')
    },
    @{
        key = 'era3'; prompt = 'artifacts\h3_tasks\p_era3_2000s.txt'
        frame = 'artifacts\h3_tasks\refs\era3.png'
        w = 384; h = 216; fps = 10; cols = 6; rows = 10; total = 60; perSheet = 60
        sheets = @('era3_sheet.jpg')
    },
    @{
        key = 'era4'; prompt = 'artifacts\h3_tasks\p_era4_2020s.txt'
        frame = 'artifacts\h3_tasks\refs\era4.png'
        w = 384; h = 216; fps = 10; cols = 6; rows = 10; total = 60; perSheet = 60
        sheets = @('era4_sheet.jpg')
    }
)

function Write-Step([string]$msg) { Write-Host "[regen] $msg" }

function Invoke-Mcode {
    param([string[]]$CmdArgs)
    $out = & mcode-tools @CmdArgs 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw "mcode-tools $($CmdArgs -join ' ') failed:`n$out" }
    return $out
}

function Get-Json([string]$raw) {
    try { return $raw | ConvertFrom-Json } catch { return $null }
}

function Stage-Prepare {
    if (-not (Test-Path $ArgsDir)) { New-Item -ItemType Directory -Path $ArgsDir | Out-Null }
    $manifest = @()
    foreach ($s in $Shots) {
        $framePath = Join-Path $Repo $s.frame
        $promptPath = Join-Path $Repo $s.prompt
        if (-not (Test-Path $framePath)) { throw "缺少首帧: $framePath" }
        if (-not (Test-Path $promptPath)) { throw "缺少提示词: $promptPath" }
        Write-Step "上传首帧: $($s.key)"
        $up = Get-Json (Invoke-Mcode @('upload_temp_url', $framePath))
        if (-not $up -or -not $up.temp_url) { throw "上传失败: $($s.key)" }
        $prompt = (Get-Content $promptPath -Raw -Encoding UTF8).Trim()
        $payload = [ordered]@{
            model         = $Model
            prompt        = $prompt
            duration      = $Duration
            resolution    = $Resolution
            ratio         = 'adaptive'
            reference_type = 'first_frame'
            input_image   = [ordered]@{ url = $up.temp_url; mime_type = 'image/png' }
        }
        $argFile = Join-Path $ArgsDir ($s.key + '.json')
        $payload | ConvertTo-Json -Depth 6 | Set-Content -Path $argFile -Encoding UTF8
        $manifest += [ordered]@{ key = $s.key; args_file = $argFile; temp_url_expires_in = $up.expires_in_seconds }
        Write-Step "  参数已写入 $argFile"
    }
    $manifestFile = Join-Path $ArgsDir 'shots.json'
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -Path $manifestFile -Encoding UTF8
    Write-Step "临时 URL 有效期约 28 分钟，请在此窗口内完成 submit。"
}

function Stage-Submit {
    if (-not $IConfirmPaid) {
        throw "提交会产生实际扣费。确认账户可扣余额或 M Plan 周额度足够后，重跑时加 -IConfirmPaid。"
    }
    $mapFile = Join-Path $ArgsDir 'task_map.json'
    $map = @{}
    if (Test-Path $mapFile) { $map = Get-Content $mapFile -Raw -Encoding UTF8 | ConvertFrom-Json }
    foreach ($s in $Shots) {
        $argFile = Join-Path $ArgsDir ($s.key + '.json')
        if (-not (Test-Path $argFile)) { throw "缺少参数文件，请先跑 -Stage prepare：$argFile" }
        Write-Step "提交: $($s.key)"
        $res = Get-Json (Invoke-Mcode @('connector', 'call', 'connector__matrix__submit_video_generation', '--args-file', $argFile))
        if (-not $res) { throw "提交返回无法解析：$($s.key)" }
        $taskId = $res.task_id
        if (-not $taskId) { $taskId = $res.data.task_id }
        if (-not $taskId) { throw "未拿到 task_id：$($s.key) -> $($res | ConvertTo-Json -Depth 5 -Compress)" }
        $map | Add-Member -NotePropertyName $s.key -NotePropertyValue ([ordered]@{ task_id = $taskId; model = $Model }) -Force
        Write-Step "  task_id = $taskId"
    }
    $map | ConvertTo-Json -Depth 5 | Set-Content -Path $mapFile -Encoding UTF8
    Write-Step "任务映射已写入 $mapFile"
}

function Stage-Poll {
    $mapFile = Join-Path $ArgsDir 'task_map.json'
    if (-not (Test-Path $mapFile)) { throw "缺少 $mapFile，请先跑 -Stage submit" }
    if (-not (Test-Path $VideoDir)) { New-Item -ItemType Directory -Path $VideoDir | Out-Null }
    $map = Get-Content $mapFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($s in $Shots) {
        $entry = $map.($s.key)
        if (-not $entry) { Write-Step "跳过 $($s.key)：没有 task_id"; continue }
        $q = [ordered]@{ task_id = $entry.task_id; model = $entry.model }
        $qFile = Join-Path $ArgsDir ('query_' + $s.key + '.json')
        $q | ConvertTo-Json | Set-Content -Path $qFile -Encoding UTF8
        $res = Get-Json (Invoke-Mcode @('connector', 'call', 'connector__matrix__query_video_generation', '--args-file', $qFile))
        $status = $res.status
        if (-not $status) { $status = $res.data.status }
        Write-Step "$($s.key): $status"
        if ($status -ne 'succeeded') { continue }
        $nodeId = $res.node_id
        if (-not $nodeId) { $nodeId = $res.data.node_id }
        if (-not $nodeId) { Write-Step "  缺少 node_id，跳过下载"; continue }
        $asset = Get-Json (Invoke-Mcode @('get_asset_url', $nodeId))
        $url = $asset.url
        if (-not $url) { $url = $asset.temp_url }
        if (-not $url) { Write-Host ($asset | ConvertTo-Json -Depth 5); throw "拿不到下载链接：$($s.key)" }
        $out = Join-Path $VideoDir ($s.key + '.mp4')
        Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing
        Write-Step "  已下载 $out"
    }
}

function Stage-Sheets {
    if (-not (Test-Path $Ffmpeg)) { throw "找不到 ffmpeg：$Ffmpeg" }
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $backup = Join-Path $Repo ("artifacts\backup_before_h3_" + $stamp)
    New-Item -ItemType Directory -Path $backup | Out-Null
    foreach ($s in $Shots) {
        $mp4 = Join-Path $VideoDir ($s.key + '.mp4')
        if (-not (Test-Path $mp4)) { Write-Step "跳过 $($s.key)：没有成片 $mp4"; continue }
        $tmp = Join-Path $Repo ("artifacts\h3_tasks\frames_" + $s.key)
        if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
        New-Item -ItemType Directory -Path $tmp | Out-Null
        # 抽帧：目标 fps + 目标帧数，末帧不足时克隆补齐（视频本体仍按原速播放，尾部静止）
        $vf = "fps=$($s.fps),scale=$($s.w):$($s.h):flags=lanczos,tpad=stop_mode=clone:stop_duration=3"
        Write-Step "抽帧: $($s.key)"
        & $Ffmpeg -y -hide_banner -loglevel error -i $mp4 -vf $vf -frames:v $s.total (Join-Path $tmp 'f%03d.jpg')
        if ($LASTEXITCODE -ne 0) { throw "ffmpeg 抽帧失败：$($s.key)" }
        # 拼图集：每张 sheet 占 perSheet 格
        for ($i = 0; $i -lt $s.sheets.Count; $i++) {
            $start = 1 + $i * $s.perSheet
            $sheetName = $s.sheets[$i]
            $dest = Join-Path $SheetDir $sheetName
            if (Test-Path $dest) { Copy-Item $dest (Join-Path $backup $sheetName) -Force }
            Write-Step "  拼图集 $sheetName (从第 $start 帧起)"
            & $Ffmpeg -y -hide_banner -loglevel error -start_number $start -i (Join-Path $tmp 'f%03d.jpg') `
                -vf "tile=$($s.cols)x$($s.rows)" -frames:v 1 -q:v 3 $dest
            if ($LASTEXITCODE -ne 0) { throw "ffmpeg 拼图失败：$sheetName" }
        }
    }
    Write-Step "旧图集已备份到 $backup"
}

function Stage-Import {
    if (-not (Test-Path $Godot)) { throw "找不到 Godot：$Godot" }
    $proj = Join-Path $Repo 'godot_v2'
    Write-Step "Godot 重新导入（第 1 遍）"
    & $Godot --headless --path $proj --import 2>&1 | Out-String | Write-Host
    $meta = '{ "imported_formats": ["s3tc_bptc", "etc2_astc"], "vram_texture": true }'
    foreach ($s in $Shots) {
        foreach ($sheetName in $s.sheets) {
            $imp = Join-Path $SheetDir ($sheetName + '.import')
            if (-not (Test-Path $imp)) { Write-Step "  跳过（无 .import）：$sheetName"; continue }
            $txt = Get-Content $imp -Raw -Encoding UTF8
            if ($txt -match 'metadata=\{[^}]*\}') {
                $txt = [regex]::Replace($txt, 'metadata=\{[^}]*\}', { param($m) 'metadata=' + $meta })
            }
            else {
                $txt = [regex]::Replace($txt, '(?m)^(path\.s3tc=.*)$', { param($m) $m.Groups[1].Value + "`r`n" + $meta })
            }
            $txt = $txt -replace 'compress/mode=0', 'compress/mode=2'
            Set-Content -Path $imp -Value $txt -Encoding UTF8 -NoNewline
            Write-Step "  已开启 VRAM 压缩：$sheetName"
        }
    }
    Write-Step "Godot 重新导入（第 2 遍，生成 s3tc/ctex 与 etc2/ctex）"
    & $Godot --headless --path $proj --import 2>&1 | Out-String | Write-Host
    Write-Step "完成。图集已就绪，可直接运行渲染探针与打包脚本。"
}

switch ($Stage) {
    'prepare' { Stage-Prepare }
    'submit' { Stage-Submit }
    'poll' { Stage-Poll }
    'sheets' { Stage-Sheets }
    'import' { Stage-Import }
    'all' {
        Stage-Prepare
        Stage-Submit
        Write-Step "submit 已完成，H3 通常需要 15-30 分钟，稍后再跑 -Stage poll。"
    }
}
