# 一键同传.ps1 和 安装.ps1 共用的几样：打字、连 Sokuji 的界面
# 用之前要先定好 $port（Sokuji 的调试口，只开在本机）和 $here（脚本所在的文件夹）
function Say($t, $c = 'White') { Write-Host $t -ForegroundColor $c }

# 把开着的 Sokuji 关掉。先像点 × 那样正常关：它的设置是隔一阵才写进硬盘的，强行关会把刚改的丢掉，
# 下次打开又回到第一次的向导。20 秒还没走才强关
function Close-Sokuji {
    $dir = Join-Path $env:LOCALAPPDATA 'Sokuji'
    $ps = @(Get-Process | Where-Object { $_.Path -like "$dir\*" })
    if (-not $ps.Count) { return }
    foreach ($p in $ps) { if ($p.MainWindowHandle -ne [IntPtr]::Zero) { [void]$p.CloseMainWindow() } }
    for ($i = 0; $i -lt 40 -and (Get-Process | Where-Object { $_.Path -like "$dir\*" }); $i++) { Start-Sleep -Milliseconds 500 }
    Get-Process | Where-Object { $_.Path -like "$dir\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep 1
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

# 把 界面.js 里的小函数送进 Sokuji 的页面（页面刷新后要重送）
function Send-Helper { [void](Js (Get-Content (Join-Path $here '界面.js') -Raw -Encoding UTF8)) }
# 真的点一下屏幕上的某个位置（有些按钮只认这种点法）
function Click-At([int]$x, [int]$y) {
    foreach ($type in 'mouseMoved', 'mousePressed', 'mouseReleased') {
        $script:seq++
        $p = @{ type = $type; x = $x; y = $y }; if ($type -ne 'mouseMoved') { $p.button = 'left'; $p.clickCount = 1 }
        $msg = @{ id = $script:seq; method = 'Input.dispatchMouseEvent'; params = $p } | ConvertTo-Json -Depth 6 -Compress
        $bytes = [Text.Encoding]::UTF8.GetBytes($msg)
        $script:ws.SendAsync([System.ArraySegment[byte]]::new($bytes), [System.Net.WebSockets.WebSocketMessageType]::Text, $true, [Threading.CancellationToken]::None).Wait()
        $buf = New-Object byte[] 65536
        do { do { $r = $script:ws.ReceiveAsync([System.ArraySegment[byte]]::new($buf), [Threading.CancellationToken]::None).Result } until ($r.EndOfMessage); $o = [Text.Encoding]::UTF8.GetString($buf, 0, $r.Count) | ConvertFrom-Json } until ($o.id -eq $script:seq)
    }
}
