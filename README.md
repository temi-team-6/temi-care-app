# Temi Care 모바일 앱

Flutter 앱 하나에서 서버가 확인한 역할에 따라 보호자·요양사 홈으로 연결합니다.

## 현재 구현

- 아이디·비밀번호 로그인과 빈 입력·잘못된 비밀번호 안내
- `POST /api/auth/login`으로 토큰을 받은 뒤 `GET /api/me`로 계정·역할 확인
- 보호자·요양사 홈 분기와 서버에서 받은 이름 표시
- 기기의 보안 저장소에 토큰 보관, 앱 재시작 시 서버에 재검증
- 로그아웃 시 저장된 토큰 삭제
- 연결 실패·응답 지연·만료된 로그인·지원하지 않는 역할 처리

리포트·질문 응답·현장 메모·알림은 준비 중으로 표시합니다. 아직 데이터 조회·저장 기능은 연결하지 않았습니다. FCM과 영상통화는 이번 범위에서 제외하며 WebSocket은 다음 단계입니다.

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

가상 휴대폰을 실행한 뒤 실제 서버 검사를 진행합니다. 테스트 비밀번호는 실행 시 전달하며 소스에는 넣지 않습니다.

```powershell
flutter test integration_test/login_flow_test.dart -d emulator-5554 --dart-define=TEST_PASSWORD=<테스트_비밀번호>
```

실제 서버 검사 순서: 잘못된 비밀번호 → 보호자 로그인 → 보안 저장소에서 세션 복원 → 로그아웃 → 요양사 로그인 → 로그아웃. 검사 후 테스트 계정의 로그인 상태를 제거합니다.

## 파일 찾기

- `lib/core/auth_client.dart`: 서버 통신과 응답 처리
- `lib/core/auth_controller.dart`: 로그인 상태와 보안 저장소
- `lib/screens/login_screen.dart`: 로그인 화면
- `lib/screens/home_screen.dart`: 역할별 홈 화면
- `test/auth_test.dart`: 오류·권한·화면 자동 검사
- `integration_test/login_flow_test.dart`: 실제 Android와 서버 연결 검사

## 플랫폼

Android 인터넷 권한과 토큰 백업 제외 설정을 적용했습니다. iOS 소스와 Keychain 설정도 포함하지만 iOS 빌드·기기 실행은 Mac에서 확인해야 합니다. 앱의 화면 분기는 서버의 접근 권한 검사를 대신하지 않습니다.

배포용 서명과 스토어 등록은 아직 구성하지 않았습니다.

API 문서: https://temi.hylink.kr/docs
