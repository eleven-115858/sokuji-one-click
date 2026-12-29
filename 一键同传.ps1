# 一键同传：双击 一键同传.bat 就行。
# 做五件事：1) 找到你的真麦克风给 Sokuji 用  2) 把 Windows 默认麦克风切成虚拟麦克风 CABLE Output
#           3) 打开 Sokuji，选好麦克风，点“开始会话”  4) 把界面上的“登录”入口藏起来  5) 关掉 Sokuji 后把默认麦克风改回去
# 可选参数：-Mic "设备名里的几个字"   -Mode 我|对方|两者   -NoWait（不等 Sokuji 关闭，也不自动改回）   -KeepLogin（不藏登录入口）
param([string]$Mic = '', [string]$Mode = '', [switch]$NoWait, [switch]$KeepLogin)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here '音频.ps1')
$state = Join-Path $here '原来的默认麦克风.json'
$sokuji = Join-Path $env:LOCALAPPDATA 'Sokuji\sokuji.exe'
$port = 9455
function Say($t, $c = 'White') { Write-Host $t -ForegroundColor $c }

function Restore-Mic([switch]$OnlyMine) {
    if (-not (Test-Path $state)) { return }
    $s = Get-Content $state -Raw -Encoding UTF8 | ConvertFrom-Json
    # 收尾时只改回自己切的那一次：又开了一个新的一键同传的话，记录是它的，旧的这个不能动
    if ($OnlyMine -and $s.owner -ne $PID) { return }
    $now = [AudioSw.Audio]::List(1) | ForEach-Object { $_[1] }
    foreach ($pair in @(@($s.normal, 0), @($s.normal, 1), @($s.call, 2))) {
        if ($pair[0] -and ($now -contains $pair[0].id)) { [void][AudioSw.Audio]::SetDefault($pair[0].id, $pair[1]) }
    }
    Remove-Item $state -Force
    Say ('默认麦克风已改回：' + $s.normal.name) 'Green'
}

# ---- 点 Sokuji 的界面：走它自带的调试口，只开在本机 ----
$script:ws = $null; $script:seq = 0
function Open-Ui {
    $page = $null
    for ($i = 0; $i -lt 80 -and -not $page; $i++) {
        try { $page = @(Invoke-RestMethod "http://127.0.0.1:$port/json/list" -TimeoutSec 3) | Where-Object { $_.type -eq 'page' } | Select-Object -First 1 } catch {}
        if (-not $page) { Start-Sleep -Milliseconds 500 }
    }
    if (-not $page) { return $false }
    $script:ws = New-Object System.Net.WebSockets.ClientWebSocket
    $script:ws.ConnectAsync([Uri]$page.webSocketDebuggerUrl, [Threading.CancellationToken]::None).Wait()
    return $true
}
function Js([string]$expr) {
    $script:seq++
    $msg = @{ id = $script:seq; method = 'Runtime.evaluate'; params = @{ expression = $expr; awaitPromise = $true; returnByValue = $true } } | ConvertTo-Json -Depth 6 -Compress
    $bytes = [Text.Encoding]::UTF8.GetBytes($msg)
    $script:ws.SendAsync([System.ArraySegment[byte]]::new($bytes), [System.Net.WebSockets.WebSocketMessageType]::Text, $true, [Threading.CancellationToken]::None).Wait()
    $buf = New-Object byte[] 65536; $ms = New-Object IO.MemoryStream
    while ($true) {
        do { $r = $script:ws.ReceiveAsync([System.ArraySegment[byte]]::new($buf), [Threading.CancellationToken]::None).Result; $ms.Write($buf, 0, $r.Count) } until ($r.EndOfMessage)
        $o = [Text.Encoding]::UTF8.GetString($ms.ToArray()) | ConvertFrom-Json; $ms.SetLength(0)
        if ($o.id -eq $script:seq) { if ($o.result.exceptionDetails) { return $null }; return $o.result.result.value }
    }
}
function Q([string]$s) { return ($s | ConvertTo-Json -Compress) }   # 把一段文字变成 JS 里能直接写的字符串
function Has([string]$t) { return (Js "window.__yj ? __yj.has($(Q $t)) : false") -eq $true }
function Tap([string]$t, [switch]$Last) { return (Js "__yj.tap($(Q $t), $(if ($Last) { 'true' } else { 'false' }))") -eq $true }
function Wait-For([string]$t, [int]$tries = 20, [int]$ms = 500) { for ($i = 0; $i -lt $tries; $i++) { if (Has $t) { return $true }; Start-Sleep -Milliseconds $ms }; return $false }

# 返回 0 开始了；1 没能开始；2 麦克风没选上
function Start-Translate([string]$micName, [string]$mode) {
    if (-not (Open-Ui)) { return 1 }
    $helper = Get-Content (Join-Path $here '界面.js') -Raw -Encoding UTF8
    for ($i = 0; $i -lt 60; $i++) {     # 页面刚打开时还没有内容，等它出来
        [void](Js $helper)
        if ((Has '开始会话') -or (Has '结束会话')) { break }
        Start-Sleep -Milliseconds 500
    }
    if (-not $KeepLogin) { [void](Js '__yj.hideLogin()') }
    foreach ($t in '知道了', '关闭') { [void](Tap $t); Start-Sleep -Milliseconds 300 }
    if ($micName) {
        if (Has '结束会话') { [void](Tap '结束会话'); [void](Wait-For '开始会话') }
        if (-not (Has '返回会话')) { [void](Tap '设置'); [void](Wait-For '返回会话' 10 400) }
        [void](Tap '会话与音频'); Start-Sleep -Milliseconds 900; [void](Tap '音频'); Start-Sleep -Milliseconds 1200
        $r = ''
        for ($k = 0; $k -lt 6; $k++) { $r = [string](Js "__yj.pick($(Q $micName))"); if ($r -notlike '没找到麦克风下拉框*') { break }; [void](Tap '音频'); Start-Sleep -Milliseconds 900 }
        Say ('Sokuji 里的麦克风：' + $r)
        Start-Sleep -Milliseconds 800; [void](Tap '返回会话'); Start-Sleep -Milliseconds 1200
        if ($r -notlike 'ok*') { return 2 }
    }
    elseif (Has '结束会话') { return 0 }
    [void](Tap $mode -Last); Start-Sleep -Milliseconds 600
    if (-not (Tap '开始会话')) { return 1 }
    if (Wait-For '结束会话' 120 500) { return 0 }
    return 1
}

if (-not (Test-Path $sokuji)) { Say '没找到 Sokuji，请先安装（见 README）。' 'Red'; exit 1 }
# 上次没正常收尾的话，先把默认麦克风改回去
Restore-Mic
$caps = [AudioSw.Audio]::List(1)
$cable = $caps | Where-Object { $_[0] -like 'CABLE Output*' } | Select-Object -First 1
if (-not $cable) { Say '没找到虚拟麦克风 CABLE Output。请先在 Sokuji 里点“安装 VB-CABLE”（见 README）。' 'Red'; exit 1 }
$virtual = 'CABLE|VoiceMeeter|ToDesk|Voice Changer|Virtual|虚拟|Sokuji|Stereo Mix|立体声混音'
if ($Mic) { $real = $caps | Where-Object { $_[0] -like "*$Mic*" } | Select-Object -First 1 }
else {
    $cand = @($caps | Where-Object { $_[0] -notmatch $virtual })
    $def = [AudioSw.Audio]::GetDefault(1, 0)
    $real = $cand | Where-Object { $def -and $_[1] -eq $def[1] } | Select-Object -First 1
    if (-not $real) { $real = $cand | Select-Object -First 1 }
}
if (-not $Mode) { $Mode = if ($real) { '两者' } else { '对方' } }
if ($real) { Say ('你的麦克风：' + $real[0]) } else { Say '没找到真麦克风：这次只翻译对方的声音。插上麦克风后重新双击。' 'Yellow' }
# 记下原来的默认麦克风，再切成虚拟麦克风
$n = [AudioSw.Audio]::GetDefault(1, 0); $c = [AudioSw.Audio]::GetDefault(1, 2)
@{ normal = @{ name = $n[0]; id = $n[1] }; call = @{ name = $c[0]; id = $c[1] }; time = (Get-Date).ToString('s'); owner = $PID } | ConvertTo-Json | Set-Content $state -Encoding UTF8
foreach ($role in 0, 1, 2) { [void][AudioSw.Audio]::SetDefault($cable[1], $role) }
Say ('默认麦克风已切成：' + $cable[0] + '（原来是 ' + $n[0] + '）')
try {
    Get-Process | Where-Object { $_.Path -like "$env:LOCALAPPDATA\Sokuji\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep 2
    $app = Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Sokuji') -Directory -Filter 'app-*' | Sort-Object Name -Descending | Select-Object -First 1
    $si = New-Object System.Diagnostics.ProcessStartInfo
    $si.FileName = Join-Path $app.FullName 'sokuji.exe'; $si.WorkingDirectory = $app.FullName; $si.UseShellExecute = $false
    $si.RedirectStandardOutput = $true; $si.RedirectStandardError = $true
    $si.Arguments = "--remote-debugging-port=$port --remote-debugging-address=127.0.0.1"
    $proc = [System.Diagnostics.Process]::Start($si)
    $proc.BeginOutputReadLine(); $proc.BeginErrorReadLine()
    Say '正在打开 Sokuji 并开始翻译……'
    $code = 1
    try { $code = Start-Translate $(if ($real) { $real[0] } else { '' }) $Mode } catch { Say ('点界面时出错：' + $_.Exception.Message) 'Yellow' }
    if ($code -eq 2) { Say '麦克风没选上，没有开始。请在 Sokuji 的 设置 → 会话与音频 → 音频 里手动选麦克风，再点“开始会话”。' 'Yellow' }
    elseif ($code -ne 0) { Say '没能自动开始，请在 Sokuji 里手动点“开始会话”。' 'Yellow' }
    else { Say ('已经开始（' + $Mode + '）。现在去微信、QQ 或飞书里打语音、打视频就行，不用再设麦克风。') 'Green'; Say '用完直接关掉 Sokuji，这个窗口会把默认麦克风改回去。' }
    if (-not $NoWait) { $proc.WaitForExit(); while (Get-Process | Where-Object { $_.Path -like "$env:LOCALAPPDATA\Sokuji\*" }) { Start-Sleep 2 } }
}
finally { if (-not $NoWait) { Restore-Mic -OnlyMine } }
