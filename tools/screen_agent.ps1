# README 캡처용 화면 도우미 (Claude가 에뮬레이터를 조작해 캡처할 때 사용)
# 실행: powershell -ExecutionPolicy Bypass -File tools\screen_agent.ps1
# build\screen_agent\cmd.txt 에 적힌 명령만 실행하고, 끝나면 화면을 now.png로 저장합니다.
# 허용 명령(한 줄에 하나):
#   tap X Y | swipe X1 Y1 X2 Y2 MS | text ABC_123 | key 숫자 | wait 초 | shot 파일이름
# 그 밖의 줄은 무시합니다. 창을 닫거나 Ctrl+C로 끝냅니다.

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$work = Join-Path $root 'build\screen_agent'
$shots = Join-Path $root 'docs\screenshots\0.1.5'
New-Item -ItemType Directory -Path $work, $shots -Force | Out-Null
$cmdFile = Join-Path $work 'cmd.txt'
$doneFile = Join-Path $work 'done.txt'
$nowFile = Join-Path $work 'now.png'

$adb = (Get-Command adb -ErrorAction SilentlyContinue).Source
if (-not $adb) { $adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe' }
if (-not (Test-Path $adb)) { throw "adb를 찾지 못했습니다: $adb" }

function Capture($dest) {
  & $adb shell screencap -p /sdcard/temi_shot.png 2>$null | Out-Null
  & $adb pull /sdcard/temi_shot.png "$dest" 2>$null | Out-Null
  & $adb shell rm /sdcard/temi_shot.png 2>$null | Out-Null
}

Remove-Item $cmdFile -ErrorAction SilentlyContinue
Capture $nowFile
Set-Content -Path $doneFile -Value "ready $(Get-Date -Format o)" -Encoding UTF8
Write-Host '화면 도우미 실행 중입니다. Claude 작업이 끝나면 이 창을 닫으세요.' -ForegroundColor Green

while ($true) {
  if (Test-Path $cmdFile) {
    Start-Sleep -Milliseconds 300
    $lines = Get-Content $cmdFile -Encoding UTF8
    Remove-Item $cmdFile -ErrorAction SilentlyContinue
    $log = @()
    foreach ($line in $lines) {
      $p = $line.Trim() -split '\s+'
      switch -regex ($line.Trim()) {
        '^tap \d+ \d+$'                   { & $adb shell input tap $p[1] $p[2]; $log += $line }
        '^swipe \d+ \d+ \d+ \d+ \d+$'     { & $adb shell input swipe $p[1] $p[2] $p[3] $p[4] $p[5]; $log += $line }
        '^text [A-Za-z0-9_]+$'            { & $adb shell input text $p[1]; $log += $line }
        '^key \d+$'                       { & $adb shell input keyevent $p[1]; $log += $line }
        '^wait \d+(\.\d+)?$'              { Start-Sleep -Milliseconds ([double]$p[1] * 1000); $log += $line }
        '^shot [a-z0-9-]+$'               { Capture (Join-Path $shots "$($p[1]).png"); $log += $line }
        default                           { if ($line.Trim()) { $log += "ignored: $line" } }
      }
    }
    Start-Sleep -Milliseconds 400
    Capture $nowFile
    Set-Content -Path $doneFile -Value (@("done $(Get-Date -Format o)") + $log) -Encoding UTF8
    Write-Host "실행: $($log -join ' / ')"
  }
  Start-Sleep -Milliseconds 300
}
