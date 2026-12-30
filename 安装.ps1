# 安装：双击 安装.bat 就行，只用做一次。
# 做四件事：1) 没装 Sokuji 就去官方地址下 0.62.0 的安装包，核对校验码，装上
#           2) 把三个模型下到 Sokuji 的模型文件夹（默认走国内能访问的镜像站）
#           3) 打开 Sokuji，把第一次的向导走完，把语言、本机模式、断句参数都设成调好的
#           4) 提醒装虚拟麦克风
# 开头会问用哪种：本机（不花钱，要下模型，吃显卡），还是接 API（电脑差也能用，不下模型，按用量付费给服务商）。
# 接 API 时，密钥由你自己贴进 Sokuji 的窗口，脚本不碰、不看、不存。
# 可选参数：-Use 本机|千问|豆包|自选（不问，直接用这一种）
#           -Official（模型从 huggingface.co 下，不走镜像）  -SkipModels（不下模型）
#           -DataDir <文件夹>、-Port <数字>、-NoPause（调试用：让 Sokuji 用另一份配置，不动平时那份；不停下来等人）
param([string]$Use = '', [switch]$Official, [switch]$SkipModels, [string]$DataDir = '', [int]$Port = 9455, [switch]$NoPause)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$port = $Port
. (Join-Path $here '音频.ps1')
. (Join-Path $here '公用.ps1')
$sokujiDir = Join-Path $env:LOCALAPPDATA 'Sokuji'
$ver = '0.62.0'
$setupName = "Sokuji-$ver.Setup.exe"
$setupUrl = "https://github.com/kizuna-ai-lab/sokuji/releases/download/v$ver/$setupName"
$setupSha = '5598A86802F7C5A76767B2A3EAC11E645D3B0438FAC892EF6CBC6C0AA8CE8305'
$data = if ($DataDir) { $DataDir } else { Join-Path $env:APPDATA 'Sokuji' }
# 三个模型：仓库、版本号、文件、大小、校验码。放的位置和 Sokuji 自己下载时一样，它打开就认
$models = @(
    @{ name = '识别 Cohere Transcribe 2'; repo = 'handy-computer/cohere-transcribe-2.0-gguf'; rev = 'c5ee570b152bafdede71a08da15a10526d889209'; file = 'cohere-transcribe-2.0-Q8_0.gguf'; size = 2352361856; sha = '5541EDF296D1C2EAC72AA299D653AD750DC1161C8986E1A3DF560C3F1507D9CA' },
    @{ name = '翻译 Hunyuan-MT2 1.8B'; repo = 'tencent/Hy-MT2-1.8B-GGUF'; rev = '6c541cd9ceb0f6ae60efb2c29fb597a498203db1'; file = 'Hy-MT2-1.8B-Q8_0.gguf'; size = 1908528192; sha = '5C3FE0B1408A5CEB0143184EF247B11B579C525F4B02B060E6C851BB76FEF1A4' },
    @{ name = '语音 Supertonic 3'; repo = 'audio-cpp/audio.cpp-gguf'; rev = 'b0cc520b36ebcf0434a97184224a670677379895'; file = 'Supertonic-3-GGUF/supertonic-3-f16.gguf'; size = 312785732; sha = '7A44C47D1F387E4FB163E2EED9615B58470C77E26AC8B2B1A6BE49DFB8670899' }
)
function Get-File([string]$url, [string]$out) {   # 用 Windows 自带的 curl 下，断了能接着下
    $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
    if (-not (Test-Path $curl)) { throw '这台电脑没有自带的 curl.exe（Windows 10 1803 以后才有）。' }
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'   # curl 的进度条走的是错误输出，别把它当成出错
    & $curl -L --fail --retry 5 --retry-delay 3 -C - -o $out $url
    $code = $LASTEXITCODE; $ErrorActionPreference = $old
    return ($code -eq 0)
}
# 等你在 Sokuji 的窗口里自己操作，直到页面上出现 $t。Sokuji 被关掉或者等了太久，返回 $false
function Wait-User([string]$t, [int]$minutes = 180) {
    $end = (Get-Date).AddMinutes($minutes)
    while ((Get-Date) -lt $end) {
        if ($proc.HasExited) { return $false }
        try { Send-Helper; if (Has $t) { return $true } } catch { return $false }
        Start-Sleep 1
    }
    return $false
}
# 接 API 时能直接替你选好的两家。name 是它在 Sokuji 里的名字
$services = @{
    '千问' = @{ name = 'Qwen LiveTranslate'; need = '一个千问的 API 密钥（千问云 platform.qianwenai.com，或国际站 QwenCloud）' }
    '豆包' = @{ name = '豆包同声传译 2.0'; need = '火山引擎的应用 ID 和访问令牌' }
}

if (-not $Use) {
    Say '先选一种用法：' 'Cyan'
    Say '  1  本机    不花钱。翻译在自己电脑上跑，要下 4.3 GB 模型，显卡好一点才快。'
    Say '  2  千问    接 API。电脑差也能用，不下模型。要一个千问的 API 密钥。'
    Say '  3  豆包    接 API。同上，用豆包同声传译 2.0，要火山引擎的应用 ID 和访问令牌。'
    Say '  4  别的家  接 API。OpenAI、Gemini、Soniox、Palabra，自己在 Sokuji 里选。'
    Say '接 API 是按用量付费给那一家，价格看它的官网；密钥等会儿你自己贴进 Sokuji 的窗口。'
    $pick = (Read-Host '输入数字再按回车（直接按回车 = 1）').Trim()
    $Use = switch ($pick) { '2' { '千问' } '3' { '豆包' } '4' { '自选' } default { '本机' } }
}
if (@('本机', '千问', '豆包', '自选') -notcontains $Use) { Say '-Use 后面只能写：本机、千问、豆包、自选。' 'Red'; exit 1 }
$api = $Use -ne '本机'
$svc = $services[$Use]      # 本机和自选时是空的
Say ('这次装成：' + $(if ($api) { "接 API（$Use）" } else { '本机' })) 'Green'; Say ''

Say '==== 第 1 步：Sokuji ====' 'Cyan'
if (Test-Path (Join-Path $sokujiDir 'sokuji.exe')) { Say 'Sokuji 已经装过了，跳过。' 'Green' }
else {
    $setup = Join-Path $here $setupName
    if (-not (Test-Path $setup)) {
        Say "正在从官方地址下载 $setupName（约 193 MB）……"
        if (-not (Get-File $setupUrl $setup)) { Say "没下下来。请自己从 $setupUrl 下载，放到这个文件夹里，再双击一次安装。" 'Red'; exit 1 }
    }
    if ((Get-FileHash $setup -Algorithm SHA256).Hash -ne $setupSha) { Say '安装包的校验码对不上，可能没下完或者被改过。把它删掉再双击一次安装。' 'Red'; exit 1 }
    Say '校验码对得上，正在安装……'
    Start-Process -FilePath $setup -ArgumentList '--silent' -Wait
    for ($i = 0; $i -lt 60 -and -not (Test-Path (Join-Path $sokujiDir 'sokuji.exe')); $i++) { Start-Sleep 2 }
    if (-not (Test-Path (Join-Path $sokujiDir 'sokuji.exe'))) { Say '装完没找到 Sokuji，请手动运行一次安装包。' 'Red'; exit 1 }
    Say 'Sokuji 装好了。' 'Green'
}
Close-Sokuji

Say ''; Say '==== 第 2 步：模型（一共 4.3 GB，只下这一次）====' 'Cyan'
if ($api) { Say '接 API 用不着模型，跳过。' 'Green' }
elseif ($SkipModels) { Say '按你的参数，这次不下模型。' 'Yellow' }
else {
    $base = if ($Official) { 'https://huggingface.co' } else { 'https://hf-mirror.com' }
    foreach ($m in $models) {
        $root = Join-Path $data ('hf-cache\hub\models--' + ($m.repo -replace '/', '--'))
        $dst = Join-Path $root ('snapshots\' + $m.rev + '\' + ($m.file -replace '/', '\'))
        if ((Test-Path $dst) -and ((Get-Item $dst).Length -eq $m.size)) { Say ($m.name + '：已经有了，跳过。') 'Green'; continue }
        New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
        New-Item -ItemType Directory -Force (Join-Path $root 'refs') | Out-Null
        Say ($m.name + '：正在下载（' + [math]::Round($m.size / 1GB, 1) + ' GB）……')
        $ok = Get-File ($base + '/' + $m.repo + '/resolve/' + $m.rev + '/' + $m.file) $dst
        if (-not $ok -and -not $Official) { Say '镜像站没下下来，换官方地址再试……' 'Yellow'; $ok = Get-File ('https://huggingface.co/' + $m.repo + '/resolve/' + $m.rev + '/' + $m.file) $dst }
        if (-not $ok) { Say ($m.name + ' 没下下来。检查网络，再双击一次安装，会接着上次的下。') 'Red'; exit 1 }
        Say '正在核对校验码……'
        if ((Get-FileHash $dst -Algorithm SHA256).Hash -ne $m.sha) { Remove-Item $dst -Force; Say ($m.name + ' 的校验码对不上，已删掉。再双击一次安装。') 'Red'; exit 1 }
        Set-Content -Path (Join-Path $root 'refs\main') -Value $m.rev -NoNewline -Encoding ascii
        Say ($m.name + '：好了。') 'Green'
    }
}

Say ''; Say '==== 第 3 步：把 Sokuji 设成调好的样子 ====' 'Cyan'
$app = Get-ChildItem $sokujiDir -Directory -Filter 'app-*' | Sort-Object Name -Descending | Select-Object -First 1
$arg = "--remote-debugging-port=$port --remote-debugging-address=127.0.0.1"
if ($DataDir) { $arg += " --user-data-dir=`"$DataDir`"" }
$si = New-Object System.Diagnostics.ProcessStartInfo
$si.FileName = Join-Path $app.FullName 'sokuji.exe'; $si.WorkingDirectory = $app.FullName; $si.UseShellExecute = $false
$si.RedirectStandardOutput = $true; $si.RedirectStandardError = $true; $si.Arguments = $arg
$proc = [System.Diagnostics.Process]::Start($si); $proc.BeginOutputReadLine(); $proc.BeginErrorReadLine()
if (-not (Open-Ui)) { Say '连不上 Sokuji 的界面。请手动打开它，照 README 里“手动设置”那一节设一遍。' 'Red'; exit 1 }
for ($i = 0; $i -lt 60; $i++) { Send-Helper; if ((Js '!!document.body && document.body.innerText.length > 20') -eq $true) { break }; Start-Sleep -Milliseconds 500 }
Start-Sleep 1; Send-Helper
# 第一次打开有个 6 步的向导
$keyAsked = $false
if ((Has 'Step 1 of 6') -or (Has '第 1 步') -or (Has 'Set up Sokuji') -or (Has '设置 Sokuji')) {
    Say '第一次打开，替你走一遍它的向导……'
    [void](Js '__yj.uiChinese()'); Start-Sleep 1
    [void](Tap '下一步'); [void](Wait-For '第 2 步' 20 300)
    [void](Js "__yj.choose($(Q '在线双向对话'))"); Start-Sleep -Milliseconds 600; [void](Tap '下一步'); [void](Wait-For '第 3 步' 20 300)
    if (-not $api) {
        [void](Js "__yj.choose($(Q '不用密钥'))"); Start-Sleep -Milliseconds 600; [void](Tap '下一步'); [void](Wait-For '第 4 步' 20 300)
        [void](Tap '下一步'); [void](Wait-For '第 5 步' 20 300)
    }
    else {
        [void](Js "__yj.choose($(Q '我有自己的 API 密钥'))"); Start-Sleep -Milliseconds 900
        $auto = if ($svc) { $svc.name } elseif ($NoPause) { 'Qwen LiveTranslate' } else { '' }
        if ($auto) { [void](Js "__yj.choose($(Q $auto))"); Start-Sleep -Milliseconds 600; [void](Tap '下一步'); [void](Wait-For '第 4 步' 20 300) }
        Say ''; Say '现在看 Sokuji 的窗口，这一步要你自己来：' 'Yellow'
        if ($svc) { Say ('  要填的是：' + $svc.need); Say '  贴进去，点“校验”，通过了再点“下一步”。' }
        else { Say '  先点你要用的那一家，点“下一步”；再把它的密钥贴进去，点“校验”，通过了再点“下一步”。' }
        Say '  还没有密钥：点密钥框下面的“如何获取这个密钥”，照着申请。'
        Say '  想以后再填：点“先跳过，稍后设置”。'
        Say '我在这等你，不着急。密钥只存在你这台电脑的 Sokuji 里，这个脚本不碰它。'
        if ($NoPause) { [void](Tap '先跳过，稍后设置') }
        if (-not (Wait-User '第 5 步')) { Say 'Sokuji 被关掉了，或者等得太久了。再双击一次安装就行。' 'Red'; exit 1 }
        $keyAsked = $true
        Say '好，接着替你设剩下的……'
    }
    [void](Js "__yj.selByOption($(Q '中文'), 0)"); Start-Sleep -Milliseconds 400; [void](Js "__yj.selByOption($(Q '英语'), 1)"); Start-Sleep -Milliseconds 400
    [void](Tap '下一步'); [void](Wait-For '第 6 步' 20 300)
    [void](Tap '完成'); Start-Sleep 2
}
Send-Helper
[void](Tap '跳过'); Start-Sleep -Milliseconds 800
foreach ($t in '知道了', '关闭') { [void](Tap $t); Start-Sleep -Milliseconds 300 }
if (Has '结束会话') { [void](Tap '结束会话'); [void](Wait-For '开始会话') }
if (-not (Has '返回会话')) { [void](Tap '设置'); [void](Wait-For '返回会话' 12 400) }
[void](Tap '会话与音频'); Start-Sleep 1
[void](Tap '两者'); Start-Sleep -Milliseconds 500            # 翻译模式：两边都翻
[void](Tap '会话组成'); Start-Sleep 1
if (-not $api) {
    foreach ($k in 0, 1, 2) { [void](Js "__yj.selByOption($(Q '本机（原生）'), $k)"); Start-Sleep -Milliseconds 900 }   # 转写、翻译、语音都用本机
    Say ('转写 / 翻译 / 语音：' + (Js "__yj.selState($(Q '本机（原生）'))"))
    if (-not (Has 'VAD 阈值')) { [void](Tap '本机（原生） 的选项'); Start-Sleep -Milliseconds 1200 }
    $vad = @(@('VAD 阈值', '0.5'), @('最小静音时长', '0.9'), @('最大语音时长', '10'))
    foreach ($v in $vad) { Say ('断句 ' + $v[0] + '：' + (Js "__yj.setRange($(Q $v[0]), $(Q $v[1]))")) }
}
else {
    if (-not $keyAsked) {     # 以前装过、这次是换成接 API：向导不会再出来，密钥要到“账号与密钥”里填
        [void](Tap '账号与密钥'); Start-Sleep 1
        if ($svc) { [void](Js "__yj.pressIn($(Q $svc.name), $(Q '添加密钥'))") }
        Say ''; Say '现在看 Sokuji 的窗口（设置 → 账号与密钥），这一步要你自己来：' 'Yellow'
        if ($svc) { Say ('  “' + $svc.name + '”那一行已经替你点开了。要填的是：' + $svc.need); Say '  贴进去，点“验证”。' }
        else { Say '  找到你要用的那一家，点“添加密钥”，贴进去，点“验证”。' }
        Say '  还没有密钥：点那一行的“设置指南”，照着申请。'
        Say '密钥只存在你这台电脑的 Sokuji 里，这个脚本不碰它。'
        if (-not $NoPause) { [void](Read-Host '弄好了（或者想以后再填），回到这个窗口按回车') }
        [void](Tap '会话与音频'); Start-Sleep 1; [void](Tap '会话组成'); Start-Sleep 1
    }
    if ($svc) {
        foreach ($k in 0, 1, 2) { [void](Js "__yj.selByOption($(Q $svc.name), $k)"); Start-Sleep -Milliseconds 900 }   # 转写和翻译、语音都交给这一家
        $now = [string](Js "__yj.selState($(Q $svc.name))")
        if ($now -like "*$($svc.name.Substring(0, 4))*") { Say ('转写 / 翻译 / 语音：' + $now) }
        else { Say ('“' + $svc.name + '”还选不上：它要先有密钥。到 设置 → 账号与密钥 里填好，再到 设置 → 会话与音频 → 会话组成 里把转写和语音都选成它。') 'Yellow' }
    }
    else { Say '用哪一家：到 设置 → 会话与音频 → 会话组成 里，把转写和语音都选成它。' 'Yellow' }
}
[void](Tap '音频'); Start-Sleep -Milliseconds 1200
Say ('噪声抑制 增强：' + (Js "__yj.pressIn($(Q '噪声抑制'), $(Q '增强'))"))
Say ('回声消除 全部声音：' + (Js "__yj.pressIn($(Q '回声消除'), $(Q '全部声音'))"))
if (-not $api) {
    [void](Tap '本地模型与存储'); Start-Sleep 3
    foreach ($n in 'Cohere Transcribe 2', 'Hunyuan-MT2 1.8B', 'Supertonic 3') { $st = Js "JSON.stringify(__yj.model($(Q $n)))"; Say ('模型 ' + $n + '：' + (($st | ConvertFrom-Json).state)) }
}
[void](Tap '返回会话'); Start-Sleep 1
if ($api -and (Has '开始前请在设置中输入你的API密钥')) { Say '设好了，就差密钥：到 Sokuji 的 设置 → 账号与密钥 里填上才能翻译。' 'Yellow' }
else { Say '设好了。' 'Green' }

Say ''; Say '==== 第 4 步：虚拟麦克风 ====' 'Cyan'
$cable = [AudioSw.Audio]::List(1) | Where-Object { $_[0] -like 'CABLE Output*' } | Select-Object -First 1
if ($cable) {
    Say '虚拟麦克风 CABLE Output 已经有了。' 'Green'
    Close-Sokuji      # 正常关一次，让它把刚才的设置存进硬盘
    Say ''; Say '全部弄完了，Sokuji 已经替你关上了。以后要用的时候，戴上耳机，双击 一键同传.bat。' 'Green'
}
else {
    Say '还没有虚拟麦克风。现在看 Sokuji 的窗口：' 'Yellow'
    Say '  找到“让对方听到翻译”，点“安装 VB-CABLE”；Windows 问要不要允许，点“是”；再在弹出的窗口里点 Install Driver。'
    [void](Tap '安装 VB-CABLE')
    Say ''; Say '装好虚拟麦克风以后，点右上角的 × 把 Sokuji 关掉。以后要用的时候，戴上耳机，双击 一键同传.bat。' 'Green'
}
