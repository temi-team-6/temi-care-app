# Temi Care 모바일 앱

Flutter 앱 하나에서 서버가 확인한 역할에 따라 보호자·요양사 홈으로 연결합니다.

**[현재 기능과 향후 작업을 포함한 전체 플로우도](docs/앱_전체_플로우_및_향후계획.md)** — 보호자·요양사 사용 흐름, 등록 확장, 자동 갱신, 1차 마무리 단계와 담당을 도식으로 정리했습니다.

1차 전달 자료: [설치·사용 안내](docs/1차_전달_안내.md) · [검증 결과](docs/통합_검증_결과.md) · [분리 통합 검사 재현](docs/통합_검증_재현.md) · [서버팀 확인 사항](docs/서버팀_확인사항.md)

## 현재 구현

- 아이디·비밀번호 로그인과 빈 입력·잘못된 비밀번호 안내
- 보호자·요양사 회원가입 화면 미리보기: 역할 선택·요양사 기관 초대코드·기본 정보·입력 확인 (실제 가입·검증·승인 없음)
- `POST /api/auth/login`으로 토큰을 받은 뒤 `GET /api/me`로 계정·역할 확인
- 보호자·요양사 홈 분기와 서버에서 받은 이름 표시
- 기기의 보안 저장소에 토큰 보관, 앱 재시작 시 서버에 재검증
- 로그아웃 시 저장된 토큰 삭제
- 연결 실패·응답 지연·만료된 로그인·지원하지 않는 역할 처리
- 보호자 홈: 연결된 어르신이 한 명이면 상세 정보로 바로 진입, 여러 명이면 상단 선택으로 전환
- 요양사 홈: 담당 인원·대기 요청 수, 요청 우선순위 정렬, 이름 검색·요청 필터, 어르신 상세 진입
- 실제 서버의 어르신 목록·상세, 최근 검사 이력, 관찰 기록, 대기 확인 요청 조회
- 빈 목록과 조회 실패를 구분하고, 시연용 가상 기록을 표시
- 당겨서 새로고침, 데이터 API의 로그인 만료 시 로그인 화면으로 복귀
- 보호자 질문 응답·요양사 확인 결과 저장: 서버 선택지 또는 직접 입력, 처리 완료 기록 재조회
- 요양사 현장 메모 작성·서버 저장·관찰 기록 재조회
- 저장 중 화면 전환·로그아웃·중복 제출 방지, 오류 시 입력 유지
- 응답 손실로 저장 여부가 불확실하면 자동 재전송 대신 서버 기록 확인

조회·질문 응답·현장 메모 저장·WebSocket 자동 갱신·주간 리포트・보호자 챗봇 화면을 구현했습니다. 어르신 등록은 입력 화면만 있으며 실제 저장은 서버 API 지원 대기입니다. FCM과 영상통화는 현재 범위에서 제외합니다. 요청이 없다는 표시를 건강 상태가 정상이라는 뜻으로 사용하지 않습니다.

## 검사 시작 알림 (0.1.9, 12/19)
- 카드를 찍어 검사가 시작되면 **요양사 화면**에 "○○님이 검사를 시작했어요" 띠가 **3초** 떴다 사라져요. 소리·진동 없음, [보기]로 그 어르신 화면.
- 보호자 화면에는 띄우지 않아요(끝난 결과 알림만 받아요).
- 서버가 `session.started` 이벤트를 요양사 연결에만 보내고, 앱은 REST로 다시 불러와 새로 생긴 진행 중 검사를 찾아 알려요.
- 같은 새로고침에 새 요청·검사 끝남이 함께 있으면 그쪽을 먼저 보여 줘요.

## 웹 버전 · iPad 사파리에서 열기 (0.1.8, 12/18)

Mac 없이 iPad에서 쓰도록 웹으로도 빌드합니다. 서버가 `/app/`에서 내보내므로 iPad 사파리에서 **`https://temi.hylink.kr/app/`**을 열면 되고, 공유 버튼 → **홈 화면에 추가**를 하면 앱처럼 아이콘으로 열립니다. 태블릿 가로 2단 화면도 그대로입니다.

```text
iPad 사파리 ──https──▶ temi.hylink.kr/app/   (앱 화면: 서버가 내보내는 정적 파일)
          └──────────▶ temi.hylink.kr/api, /ws/app  (같은 서버의 API·실시간 알림)
```

- 바뀐 코드는 실시간 알림 연결 하나입니다. 폰은 `dart:io`, 웹은 브라우저 WebSocket(`live_socket_web.dart`)을 씁니다.
- 웹에서는 `API_BASE_URL`을 주지 않으면 앱을 연 서버의 `/api`를 씁니다. 그래서 로컬 서버(`http://localhost:8000/app/`)에서도 그대로 됩니다.
- 빌드: `tools/build_web.sh` → 서버 저장소 `server/app/static/app`에 들어가고, 서버 PR로 올립니다.
- 화면을 그리는 엔진(canvaskit)은 구글 CDN에서 받으므로 인터넷이 되어야 합니다.
- 확인: Chromium에서 로그인 → 요양사 2단 화면 → 실시간 연결(`hello` 수신)까지. iPad 실기기 사파리는 아직 확인 전입니다.

## 태블릿 가로 · 요양사 목록·상세 2단 (0.1.7, 12/1)

시연을 태블릿 가로로 찍기 위해, 화면 폭이 넓을 때(900 이상) 요양사 홈을 2단으로 보여 줍니다. 왼쪽에 담당 현황·검색·어르신 목록이 늘 남고, 오른쪽에 고른 어르신의 검사 요약·확인 요청·검사 기록이 나옵니다. 고른 분은 목록에서 초록 테두리로 표시하고, 처음에는 우선순위 1번 어르신을 보여 줘 오른쪽이 비지 않습니다. 주간 리포트·어르신 추가도 오른쪽 칸에서 열립니다.

```text
┌ 목록 (항상 보임) ─────┬ 고른 어르신 ─────────────────┐
│ 담당 현황 · 검색       │ 이름 · 주간 리포트            │
│ ▣ B님 (선택)          │ 최근 검사 요약                │
│ □ A님                 │ 확인할 내용 · 검사 기록 …     │
└──────────────────────┴──────────────────────────────┘
```

폰과 태블릿 세로, 보호자 화면은 그대로입니다(`test/tablet_layout_test.dart`가 1280×800 2단, 360×740·800×1280 한 줄, 보호자 유지를 확인).

<img src="docs/screenshots/0.1.7/tablet-two-pane.png" alt="태블릿 가로 - 요양사 목록과 상세 2단" width="640">

에뮬레이터를 태블릿처럼 보려면 폰 에뮬레이터에서 `adb shell wm size 1600x2560`, `adb shell wm density 320`, 가로는 `adb shell settings put system user_rotation 1`(되돌리기: `wm size reset`, `wm density reset`, `user_rotation 0`). iPad는 빌드에 Mac이 필요해 아직 확인하지 않았습니다.

## 검사 상세 · 어르신이 실제로 한 말 (0.1.6, 11/24)

이중과제 걷기에서 어르신이 실제로 한 말을 보여 줍니다. 녹음은 Pi가 서버에 올리고, 서버가 Google Gemini로 들리는 그대로 받아 적어 단어 수·숫자 오류를 셉니다(서버 PR #5). 앱은 서버가 저장한 결과를 `GET /api/residents/{id}/sessions/{session_id}`로 받아 표시만 하고, 계산하거나 녹음을 다루지 않습니다.

```text
Pi 녹음 업로드 ─▶ 서버: Gemini 받아 적기 → 채점 → 저장 ─▶ 앱: 검사 상세에 표시
```

<details>
<summary><b>검사 상세</b>: ‘최근 검사 기록’의 ‘자세히 &gt;’ 또는 한 달 달력의 그날 검사 목록에서 엽니다. 걷기 순서(그냥 → 동물 → 숫자)대로 속도·다시 걸은 이유를 보여 주고, 말하며 걷기에는 말한 동물 수 / 말한 숫자·틀린 셈과 ‘실제로 한 말’을 표시합니다. 받아 적은 말이 없음·말소리 없음·불러오기 실패를 구분합니다.</summary>
<br>
<img src="docs/screenshots/0.1.6/session-detail.png" alt="검사 상세 - 실제로 한 말" width="300">
</details>

캡처의 ‘실제로 한 말’은 마이크가 오기 전에 PoC 녹음을 서버 받아 적기로 넣은 시연 기록입니다(서버 `scripts/demo_speech.py`). 다시 걸은 가상 기록은 녹음이 없어 ‘받아 적은 말이 없습니다’로 나옵니다.

에뮬레이터에서 로컬 서버(`http://10.0.2.2:8000`)에 붙으려면 `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api`로 실행합니다. 주소 없이(Android Studio ▶) 실행하면 기본 외부 서버로 붙습니다. 개발용(debug) 빌드만 http 연결을 허용하고 출시용은 https만 씁니다.

## 선제 알림·검사 달력·일일 요약 (0.1.5, 11/6~11/9)

구성도의 "안전은 즉시, 관찰은 일일 요약"을 앱에 반영했습니다. 모든 알림은 WebSocket 이벤트를 새로고침 신호로만 쓰고, 화면에 보이는 내용은 REST로 다시 읽은 값입니다.

```text
긴급(urgent) 요청   → 빨간 배너로 즉시 알림 (10초)
일반(normal) 요청   → 청록 배너로 알림 (5초)
일일(digest) 요청   → 배너 없이 '오늘의 관찰 요약'에만 모음
검사 끝남·중단      → "B님 오늘 검사가 끝났어요 · 1.30 m/s" 배너
```

제목을 누르면 해당 화면 캡처가 펼쳐집니다. 캡처는 로컬 서버와 트윈 시나리오로 만든 시연용 가상 기록이며, 에뮬레이터가 UTC라 화면의 시각은 한국 시간보다 9시간 이릅니다.

<details>
<summary><b>새 요청 도착 배너</b>: 앱을 열어 둔 동안 에이전트가 만든 새 요청을 알리고, ‘보기’로 해당 어르신 화면으로 이동합니다. 앱을 처음 열 때 이미 있던 요청은 알리지 않습니다.</summary>
<br>
<img src="docs/screenshots/0.1.5/arrival-banner.png" alt="긴급 요청 도착 배너" width="300">
</details>

<details>
<summary><b>판단 해설</b>: 요청에 서버의 <code>explanation</code>이 있으면 카드에 ‘왜 이 질문을 드리나요?’로 표시합니다. 진단이 아니라는 안내를 함께 둡니다.</summary>
<br>
<img src="docs/screenshots/0.1.5/request-explanation.png" alt="보호자 질문의 판단 해설" width="300">
</details>

<details>
<summary><b>챗봇 이전 대화</b>: <code>GET /api/residents/{id}/chat</code>으로 지난 대화를 불러오고, AI 답변과 시연용 고정 응답을 구분해 표시합니다.</summary>
<br>
<img src="docs/screenshots/0.1.5/chat-history.png" alt="질문 챗봇 이전 대화" width="300">
</details>

<details>
<summary><b>검사 끝남·중단 배너</b>: 새로고침 때 검사 상태를 비교해 끝난 검사를 알립니다. 같은 새로고침에 새 요청이 있으면 요청 배너가 우선합니다.</summary>
<br>
<img src="docs/screenshots/0.1.5/finished-banner.png" alt="검사 끝남 배너" width="300">
</details>

<details>
<summary><b>이번 주 검사</b>: 어르신 상세에 월~일 7칸을 표시합니다. 초록은 모두 완료, 빨강은 중단 있음, 회색은 검사 없음입니다. 날짜가 지났는데 ‘진행 중’으로 남은 검사도 중단으로 봅니다.</summary>
<br>
<img src="docs/screenshots/0.1.5/week-strip.png" alt="이번 주 검사 7칸" width="300">
</details>

<details>
<summary><b>한 달 검사 달력</b>: ‘이번 주 검사’를 누르면 열립니다. 달을 넘기고, 날짜를 누르면 그날 검사 목록을 중단 기록부터 보여 줍니다.</summary>
<br>
<img src="docs/screenshots/0.1.5/month-calendar.png" alt="한 달 검사 달력" width="300">
</details>

<details>
<summary><b>오늘의 관찰 요약 (요양사)</b>: 상단 요약 아이콘 또는 어르신 목록 아래 카드에서 엽니다. 어르신별로 오늘 검사 횟수·중단·관찰 기록·긴급하지 않은 확인 요청을 모으고, 기록 없는 분은 한 줄로 정리합니다. 긴급 요청은 이미 배너로 알렸으므로 제외합니다.</summary>
<br>
<img src="docs/screenshots/0.1.5/daily-summary.png" alt="오늘의 관찰 요약" width="300">
</details>

- **새 실시간 이벤트**: `observation.created`, `session.ended`를 받으면 화면을 다시 조회합니다.

색과 요약은 기록을 모아 보여 줄 뿐이며 건강 상태를 판단하지 않습니다.

### 로컬 서버로 개발·시연

관우님 서버를 건드리지 않고 같은 서버를 이 PC의 Docker로 띄워 테스트합니다. `temi_apps\로컬서버_실행.bat`이 서버 코드를 받고 `.env`를 만든 뒤 `docker compose up`으로 DB와 API를 실행합니다(Docker Desktop 필요). `.env`에 `TWIN_ENABLED=true`를 두면 `http://localhost:8000/twin/`에서 가상 Temi·Pi로 검사 시나리오를 돌릴 수 있습니다.

```powershell
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

에뮬레이터 시간대가 UTC이면 시각이 9시간 이르게 보이고 달력 날짜 칸이 바뀔 수 있으니 시연 전에 서울로 맞춥니다.

## 회원가입 화면 미리보기 (0.1.4)

로그인 화면의 ‘처음이신가요? 회원가입’을 누릅니다. 보호자는 기본 정보를, 요양사는 기관 초대코드를 먼저 입력한 뒤 기본 정보를 작성합니다. 마지막은 입력 확인 화면이며 실제 가입·중복 확인·코드 검증·승인 요청은 하지 않습니다. 비밀번호 입력값은 확인 화면 이동 시 비우고, 가입 화면을 나가면 나머지 입력도 지워집니다. [상세 흐름과 서버 협의 사항](docs/회원가입_화면_및_서버_협의.md)을 참고하세요.

## 주간 리포트와 보호자 챗봇 (0.1.3)

어르신 상세 상단의 ‘주간 리포트’에서 한국 시간 월~일 기준 주간 집계를 확인합니다. 완료된 검사의 유효한 항목만 평균에 포함하며, 실제 기록과 시연용 가상 기록을 분리합니다. 보행 속도·조건별 이중과제 비용 평균, 항목별 횟수, 요일별 보행 속도 그래프를 제공합니다. 전주 비교는 같은 기록 종류에서 양쪽 주에 해당 항목의 유효값이 각각 2회 이상일 때만 수치 차이로 표시합니다. 비용 차이는 %p이며 개선·악화나 진단으로 해석하지 않습니다. 현재 주에 기록이 없으면 이전 주를 선택하세요.

보호자는 같은 위치의 ‘질문 챗봇’에서 선택한 어르신 ID로 `POST /api/chat` 요청을 보냅니다. 서버 응답의 `reply`, `mock`, `generated_at`을 표시하고 시연용 고정 응답을 명시합니다. 서버는 질문을 관찰 기록에 저장합니다. 0.1.5부터 챗봇을 열면 서버에 저장된 이전 대화를 불러옵니다. 중복 전송과 전송 중 이탈을 막고, 저장 여부가 불확실한 오류는 자동 재전송하지 않고 관찰 기록 확인을 안내합니다. 이번에는 실제 서버에 테스트 질문을 저장하지 않고 문서 계약에 맞춘 테스트 응답으로 POST 흐름을 확인했습니다.

화면 보기: [보호자 홈](docs/screenshots/guardian-home.png) · [요양사 홈](docs/screenshots/staff-home.png)

## 버전 관리

팀 비공개 저장소: https://github.com/temi-team-6/temi-care-app

검증된 기능 단위로 로컬 Git 이력을 남기고 팀 저장소에 push합니다. 소스·문서·테스트를 관리하며 빌드 파일, 비밀번호, 토큰, PC별 설정은 제외합니다.

## 실행

이 PC의 `C:\devtools\temi_mobile`은 이 폴더를 가리키는 영문 연결 경로입니다. 파일 사본이 아니라 같은 소스입니다. 한글 경로에 영향을 받는 개발 도구를 위해 Android Studio에서도 영문 경로로 여세요.

```powershell
cd C:\devtools\temi_mobile
$env:PUB_CACHE = 'C:\devtools\pub-cache'
$env:TEMP = 'C:\devtools\flutter-temp'
$env:TMP = $env:TEMP
flutter pub get
flutter emulators --launch Medium_Phone
flutter run -d emulator-5554
```

서버를 바꾸려면 `--dart-define=API_BASE_URL=https://example.com/api`를 전달합니다. HTTPS를 사용하며, 비밀번호와 토큰은 소스나 로그에 기록하지 않습니다.

## 화면 캡처 갱신

README의 0.1.5 캡처는 `tools/capture_screens.ps1`로 다시 찍습니다. 에뮬레이터와 로컬 서버를 켠 뒤 실행하고, 안내에 맞춰 화면을 띄우고 Enter를 누르면 `docs/screenshots/0.1.5/`에 저장됩니다. 시연용 계정과 가상 기록 화면만 찍습니다.

`tools/screen_agent.ps1`은 AI 도우미가 에뮬레이터를 대신 조작해 캡처할 때 쓰는 보조 스크립트입니다. `build/screen_agent/cmd.txt`에 적힌 탭·스와이프·영문 입력·캡처 명령만 adb로 실행하며, 창을 닫으면 멈춥니다.

```powershell
powershell -ExecutionPolicy Bypass -File tools\capture_screens.ps1
```

## 검사

Windows의 한글 경로로 인한 네이티브 빌드·검사기 오류를 피하려면 위의 영문 프로젝트 경로와 패키지·임시 경로 설정을 사용합니다. 사용자 환경 변수 `PUB_CACHE`도 영문 경로로 등록했습니다. 이미 열린 프로그램에는 해당 설정이 반영되지 않을 수 있습니다.

```powershell
$env:TEMP = 'C:\devtools\flutter-temp'
$env:TMP = $env:TEMP
$env:PUB_CACHE = 'C:\devtools\pub-cache'
New-Item -ItemType Directory -Path $env:TEMP -Force
flutter analyze
flutter test test
```

PR과 `main` push마다 GitHub Actions(`.github/workflows/app.yml`)가 Flutter 3.47.9로 같은 두 검사를 실행합니다.

가상 휴대폰을 실행한 뒤 실제 서버 검사를 진행합니다. 테스트 비밀번호는 실행 시 전달하며 소스에는 넣지 않습니다.

```powershell
flutter test integration_test/login_flow_test.dart -d emulator-5554 --dart-define=TEST_PASSWORD=<테스트_비밀번호>
```

실제 서버 검사 순서: 잘못된 비밀번호 → 첫 보호자의 상세·검사 기록 → 세션 복원 → 다른 보호자의 연결 범위 → 요양사 다인 목록·상세·검색 → 로그아웃. 서버 데이터는 조회만 하며 검사 후 기기의 테스트 로그인 상태를 제거합니다.

저장 기능 검사:

```powershell
# 서버를 바꾸지 않고 실제 Android 화면에서 응답·확인·메모 흐름을 검사
flutter test integration_test/write_flow_test.dart -d emulator-5554

# 실제 서버 테스트 계정에 테스트 메모 한 건을 남겨 저장·재조회도 검사
flutter test integration_test/write_flow_test.dart -d emulator-5554 --dart-define=ALLOW_LIVE_WRITES=true --dart-define=TEST_PASSWORD=<테스트_비밀번호>
```

실제 쓰기 검사는 `[앱 연동 테스트] 실제 관찰이 아닌 저장·재조회 확인용 메모`로 표시된 기록을 남깁니다. 실제 질문을 임의로 생성하거나 답변하지 않습니다. 대기 질문이 없는 경우 응답·확인 요청 POST는 서버 계약을 따르는 테스트 응답으로 검증합니다.

서버가 저장 중복 방지 키를 제공하지 않으므로, 앱은 저장 요청을 자동 재시도하지 않습니다. 이미 처리된 요청은 409 응답 후 상태를 재조회하며, 메모 응답을 받지 못한 경우 입력을 유지하고 관찰 기록 확인을 안내합니다.

## 자동 갱신 (0.1.2)

로그인한 실제 앱은 `/ws/app?token=<JWT>`에 연결합니다. `hello` 후 25초마다 `ping`을 보내고 `pong`을 확인합니다. `request.created`·`request.updated`는 화면 데이터를 REST로 다시 조회하는 신호로만 사용합니다. 이벤트에 포함된 사람·답변 데이터는 직접 표시하지 않으므로 화면의 조회 권한은 기존 서버 API가 결정합니다.

서버 f540c69부터 `observation.created`·`session.ended`도 받아 같은 방식으로 다시 조회합니다. 이벤트를 놓쳐도 앱이 보이는 동안 30초마다 REST 기록을 확인합니다. 연결이 끊기면 2초 간격으로 다시 연결하며, 재연결과 앱 복귀 시 누락 기록을 다시 조회합니다. 앱을 벗어나거나 로그아웃하면 연결·타이머를 정리합니다. FCM이나 백그라운드 푸시가 아닙니다.

답변 작성·선택, 열린 메모 작성 화면, 저장 중, 어르신 등록 입력 중에는 자동 갱신을 미룹니다. 조회 도중 입력을 시작한 경우에도 새 데이터를 적용하지 않고 나중에 다시 확인합니다. 사용자가 누르는 수동 새로고침은 기존 동작을 유지합니다.

실제 서버 연결 검사는 `flutter test test/live_server_connection_test.dart --dart-define=TEST_PASSWORD=<테스트_비밀번호>`로 실행합니다. 두 역할의 인증 연결과 hello/pong만 확인하고 기록을 만들거나 검사 시작을 요청하지 않습니다. 일반 테스트에서는 이 검사를 건너뜁니다.

서버 기능 요청: [어르신 등록·연결 이슈 #1](https://github.com/temi-team-6/temi-app-server/issues/1). 남은 앱 범위와 팀 검증 항목은 [앱 범위 및 인수 기준](docs/앱_범위_및_인수기준.md)을 참고하세요.

## 파일 찾기

요양사 홈의 ‘어르신 추가’에서 등록 입력 화면을 열 수 있습니다. 이름은 필수, 출생연도와 보호자 아이디는 선택입니다. 현재 서버에 등록·배정·보호자 연결 API가 없어 입력 내용 확인만 가능하며 저장되지 않습니다. 화면을 나가면 입력이 지워집니다. 서버 협의 사항은 [어르신 등록 API 협의안](docs/어르신_등록_API_협의.md)에 정리했습니다.

- `lib/core/auth_client.dart`: 서버 통신과 응답 처리
- `lib/core/auth_controller.dart`: 로그인 상태와 보안 저장소
- `lib/screens/login_screen.dart`: 로그인 화면
- `lib/screens/home_screen.dart`: 역할별 홈 화면
- `lib/screens/care_widgets.dart`: 어르신 상세·검사 이력·요청·관찰 기록
- `lib/core/care_repository.dart`: 어르신·검사·요청 데이터 조회와 동시 요청 제한
- `lib/core/dashboard_controller.dart`: 화면 데이터·선택·새로고침 상태
- `lib/core/live_updates.dart`: 실시간 연결·heartbeat·재연결·주기 조회·갱신 보류
- `lib/screens/write_widgets.dart`: 선택형·직접 입력 답변, 완료 기록, 현장 메모 작성
- `lib/screens/test_calendar.dart`: 이번 주 검사 줄과 한 달 검사 달력
- `lib/screens/daily_summary.dart`: 요양사 오늘의 관찰 요약
- `lib/screens/resident_registration.dart`: 요양사 전용 어르신 등록 입력·검토 화면 (서버 저장 연결 전)
- `test/auth_test.dart`: 오류·권한·화면 자동 검사
- `test/dashboard_test.dart`, `test/care_repository_test.dart`: 역할별 조회·필터·정렬·부분 실패·만료 검사
- `test/arrival_banner_test.dart`, `test/finished_banner_test.dart`: 새 요청·검사 끝남 배너
- `test/test_calendar_test.dart`, `test/daily_summary_test.dart`: 검사 달력·일일 요약
- `test/llm_features_test.dart`: 판단 해설·챗봇 이전 대화
- `test/write_repository_test.dart`, `test/write_widgets_test.dart`: 저장·재조회·권한·중복·응답 손실 검사
- `integration_test/login_flow_test.dart`: 실제 Android와 서버 연결 검사
- `integration_test/write_flow_test.dart`: Android 입력·저장 흐름과 선택적 실제 메모 저장 검사

## 플랫폼

Android 인터넷 권한과 토큰 백업 제외 설정을 적용했습니다. iOS 소스와 Keychain 설정도 포함하지만 iOS 빌드·기기 실행은 Mac에서 확인해야 합니다. 앱의 화면 분기는 서버의 접근 권한 검사를 대신하지 않습니다.

배포용 서명과 스토어 등록은 아직 구성하지 않았습니다.

## Android 내부 테스트 파일과 검은 화면 확인

`flutter build apk --release`로 만든 설치 파일은 `build/app/outputs/flutter-apk/app-release.apk`입니다. 현재 개발용 키로 서명하므로 팀 내부 테스트용이며, 스토어 배포 전 별도 서명 구성이 필요합니다. 받는 사람은 Android 휴대폰에 APK를 설치하면 되며 Android Studio나 가상 휴대폰은 필요하지 않습니다. 실제 휴대폰에서 로그인·조회·저장을 확인한 뒤 공유 범위를 넓힙니다.

Windows에서는 실제 소스 폴더 경로도 영문이어야 합니다. 한글 경로를 가리키는 영문 연결 폴더만으로는 release의 AOT 빌드가 실패할 수 있습니다. 이 경우 `.git`, `.dart_tool`, `build`, `.idea`를 제외한 소스를 별도의 영문 경로에 복사한 뒤 그 폴더에서 빌드합니다. 생성한 APK만 원래 프로젝트로 복사하고, 임시 복사본에서 소스를 수정하지 않습니다.

가상 휴대폰 화면이 검으면 앱 오류로 단정하기 전에 전원 상태를 확인합니다. 이번 재현에서는 앱 프로세스가 살아 있고 `dumpsys power`에 `mWakefulness=Asleep`, `mLastSleepReason=timeout`이 표시되었습니다. 기기를 깨운 뒤 로그인 화면이 정상 표시되었습니다. Java의 `WARNING: A restricted method...` 문구 자체는 빌드 실패를 뜻하지 않습니다.

개발용 에뮬레이터에서만 화면 꺼짐 시간을 늘릴 수 있습니다. 아래 설정은 APK에 포함되지 않으며 실제 사용자 휴대폰에는 적용하지 않습니다. `emulator-5554`는 현재 연결된 기기 번호로 바꿉니다.

```powershell
adb -s emulator-5554 emu power ac on
adb -s emulator-5554 shell svc power stayon true
adb -s emulator-5554 shell settings put system screen_off_timeout 2147483647
adb -s emulator-5554 shell input keyevent KEYCODE_WAKEUP
```

빌드와 IDE를 함께 실행할 때 자원 사용량을 제한하도록 Gradle 최대 메모리 3GB, 작업자 2개, 병렬 빌드 비활성화를 적용했습니다. 이는 자동 화면 꺼짐과 별개의 빌드 자원 설정입니다.

API 문서: https://temi.hylink.kr/docs
