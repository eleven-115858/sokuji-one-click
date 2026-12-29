# 只做一件事：把默认麦克风改回一键同传开始之前的那个
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here '音频.ps1')
$state = Join-Path $here '原来的默认麦克风.json'
if (-not (Test-Path $state)) { Write-Host '没有要改回的记录，现在的默认麦克风是：' ([AudioSw.Audio]::GetDefault(1,0))[0]; Start-Sleep 4; exit }
$s = Get-Content $state -Raw -Encoding UTF8 | ConvertFrom-Json
$now = [AudioSw.Audio]::List(1) | ForEach-Object { $_[1] }
foreach ($pair in @(@($s.normal, 0), @($s.normal, 1), @($s.call, 2))) { if ($pair[0] -and ($now -contains $pair[0].id)) { [void][AudioSw.Audio]::SetDefault($pair[0].id, $pair[1]) } }
Remove-Item $state -Force
Write-Host '默认麦克风已改回：' $s.normal.name -ForegroundColor Green; Start-Sleep 4
