# README 0.1.5 화면 캡처 도우미
# 사용: 에뮬레이터와 앱(로컬 서버 연결)을 켠 뒤
#   powershell -ExecutionPolicy Bypass -File tools\capture_screens.ps1
# 안내에 따라 화면을 맞추고 Enter를 누르면 docs\screenshots\0.1.5\ 에 PNG로 저장합니다.
# 건너뛰려면 s 를 입력합니다. 실제 개인정보가 없는 시연용 계정 화면만 찍으세요.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root 'docs\screenshots\0.1.5'
New-Item -ItemType Directory -Path $out -Force | Out-Null

$adb = (Get-Command adb -ErrorAction SilentlyContinue).Source
if (-not $adb) { $adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe' }
if (-not (Test-Path $adb)) { throw "adb를 찾지 못했습니다: $adb" }

# 켜진 에뮬레이터가 없으면 바로 멈춥니다.
$devices = & $adb devices | Select-String -Pattern '\tdevice$'
if (-not $devices) {
  Write-Host '켜진 에뮬레이터가 없습니다. Android Studio의 Device Manager에서 에뮬레이터를 켜고' -ForegroundColor Red
  Write-Host 'flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000/api 로 앱을 실행한 뒤 다시 시도하세요.' -ForegroundColor Red
  exit 1
}

$shots = @(
  @{ file = 'finished-banner';     how = '[staff1] 트윈에서 "정상 검사" 실행 → 앱에 "B님 오늘 검사가 끝났어요" 배너가 보일 때' },
  @{ file = 'arrival-banner';      how = '[staff1] 트윈에서 "통증(심함)" 실행 → 빨간 "즉시 확인이 필요한 요청" 배너가 보일 때' },
  @{ file = 'week-strip';          how = '[staff1] B님 상세 → "이번 주 검사" 7칸이 화면에 보이게 스크롤' },
  @{ file = 'month-calendar';      how = '[staff1] "이번 주 검사"를 눌러 한 달 달력 → 중단 있는 날짜 하나를 누른 상태' },
  @{ file = 'daily-summary';       how = '[staff1] 홈 상단 요약 아이콘 → "오늘의 관찰 요약" 화면' },
  @{ file = 'request-explanation'; how = '[guardian_b로 다시 로그인] 트윈에서 "기준 초과 → 보호자 질문" 실행 → "왜 이 질문을 드리나요?"가 보이게' },
  @{ file = 'chat-history';        how = '[guardian_b] "질문 챗봇"에서 질문 하나 보내고 나갔다가 다시 들어와 이전 대화가 보일 때' }
)

$i = 0
foreach ($s in $shots) {
  $i++
  Write-Host ""
  Write-Host "[$i/$($shots.Count)] $($s.file).png" -ForegroundColor Cyan
  Write-Host "  $($s.how)"
  $key = Read-Host '  준비되면 Enter (건너뛰기: s)'
  if ($key -eq 's') { continue }
  $path = Join-Path $out "$($s.file).png"
  # PowerShell의 > 는 PNG를 깨뜨리므로 기기에 저장한 뒤 받아 옵니다.
  Remove-Item $path -ErrorAction SilentlyContinue
  & $adb shell screencap -p /sdcard/temi_shot.png 2>$null | Out-Null
  & $adb pull /sdcard/temi_shot.png "$path" 2>$null | Out-Null
  & $adb shell rm /sdcard/temi_shot.png 2>$null | Out-Null
  if ((Test-Path $path) -and (Get-Item $path).Length -gt 10000) {
    Write-Host "  저장: $path" -ForegroundColor Green
  } else {
    Write-Host '  캡처 실패: 에뮬레이터 연결을 확인하고 이 화면만 다시 찍으세요.' -ForegroundColor Red
  }
}
Write-Host ""
Write-Host "끝났습니다. docs\screenshots\0.1.5 폴더를 확인하세요." -ForegroundColor Green
