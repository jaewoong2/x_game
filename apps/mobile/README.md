# DEADFEED 모바일

Expo SDK 58, React Native 0.88.2, React 19.3, TypeScript로 만든 조사 화면입니다. FastAPI가 보내는 현재 장면, 선택지, 게시물과 답글, DM, 미션과 단계별 힌트, 누적 단서, 결말을 표시합니다. 회차의 판본과 다음 장면은 서버가 정합니다. 간단한 분기 검토용으로 자유 질문 입력, 미션별 별도 채점 UI, 음성 재생, 계정 가입은 포함하지 않았습니다.

## PC에서 첫 실행

Node.js 24 LTS 24.3 이상과 npm을 권장합니다. 첫 설치에는 네트워크가 필요합니다. 아래 명령은 압축을 푼 프로젝트 루트에서 시작합니다. 운영체제에 따라 `python`을 `py -3.12` 또는 `python3`으로 바꿔도 됩니다.

터미널 1에서 서버를 켜 둡니다.

```sh
python dev.py
```

터미널 2에서 앱을 엽니다.

```sh
cd apps/mobile
npm ci
npm run web
```

웹으로 연결할 때는 브라우저에서 `http://localhost:8081`을 사용합니다. 서버의 기본 웹 허용 출처는 `localhost`와 `127.0.0.1`의 8081 포트입니다. 포트를 바꾸면 프로젝트 루트의 `.env`에서 `WEB_ORIGINS`도 맞추고 FastAPI를 재시작하세요. FastAPI 자체의 `http://127.0.0.1:8000` 화면은 별도의 경량 웹 플레이어입니다. 두 화면의 이어하기는 각각 저장합니다.

| 대상 | 설치 후 명령 | 앱이 기본으로 찾는 API |
| --- | --- | --- |
| 웹 | `npm run web` | `http://127.0.0.1:8000` |
| Mac의 Xcode iOS 시뮬레이터 | `npm run ios` | `http://127.0.0.1:8000` |
| Android Studio 가상 기기 | `npm run android` | `http://10.0.2.2:8000` |
| 같은 Wi-Fi의 휴대폰 | `npm start` 후 SDK 58 호환 Expo Go에서 QR 열기 | 아래의 개발 PC 주소를 지정 |

## 실제 휴대폰에서 확인

1. 신뢰하는 개인 네트워크에서만 기존 서버를 종료하고 루트에서 `python dev.py serve --lan`을 실행합니다. 개발용 HTTP 포트를 공용 인터넷에 열지 마세요.
2. `apps/mobile/.env.example`을 같은 폴더의 `.env.local`로 복사합니다. 예시 줄의 `#`를 빼고 개발 PC의 실제 LAN IP를 넣습니다. 예시는 `EXPO_PUBLIC_API_URL=http://192.168.0.12:8000`입니다. 뒤에 `/api/v1`은 붙이지 않습니다. 앱에 번들되는 값이므로 비밀키나 회차 토큰을 넣지 마세요.
3. 휴대폰 브라우저로 같은 주소 뒤에 `/api/v1/health`를 붙여 열어 봅니다. 접속이 안 되면 PC 방화벽, 공유기 기기 간 격리, 앱의 로컬 네트워크 권한을 확인하세요.
4. `apps/mobile`에서 `npm start`를 실행하고 QR을 엽니다. 주소를 변경했으면 Metro를 재시작하고 앱 전체를 새로고침합니다. 설치된 Expo Go와 SDK 버전이 맞지 않으면 PC의 웹 검토를 먼저 사용하세요. 자체 네이티브 빌드는 별도 도구와 네트워크 권한 설정을 검토해야 합니다.
5. 이후 시뮬레이터나 웹으로 돌아가면 `.env.local`에서 주소 설정을 주석 처리합니다. 이 값이 모든 플랫폼의 기본 주소보다 우선합니다.

## 개발과 검증

| 파일 | 바꿀 때 |
| --- | --- |
| `App.tsx` | 사건 보관함, 새 회차 확인, 공통 내비게이션, 노트 모달 |
| `src/Player.tsx` · `src/ui.tsx` | 피드, DM, 힌트, 단서 표시와 공통 디자인 |
| `src/useGame.ts` | 한 번에 한 요청만 보내기, 타임아웃 재시도, 충돌 시 최신 회차 다시 읽기 |
| `src/session.ts` | 최근 회차 한 개의 주소·식별자·토큰을 네이티브 SecureStore 또는 웹 탭의 sessionStorage에 저장 |
| `src/transport.ts` · `src/api.ts` | 공개 DTO와 호출 방식, 기기별 주소. FastAPI의 `app/schemas.py`와 함께 수정 |

`npm run typecheck`로 타입을 검사합니다. `npm test`는 서버를 켜지 않고 응답 유실, 선택 재전송, 순번 충돌과 최신 장면 조회 실패를 검사합니다. `npm run bundle`로 iOS·Android·웹용 번들을 생성합니다. 이 명령으로 설치용 IPA와 APK는 생성되지 않습니다.

`npm run test:api`는 로컬 FastAPI를 켠 상태에서 모바일과 동일한 전송 모듈로 실제 요청을 보냅니다. **활성 사건 중 첫 사건에 회차 하나와 첫 선택 기록을 추가합니다.** 첫 장면에 선택지가 있는 테스트 DB에서 실행하세요. 시작과 선택 재전송, 이어하기, 이전 순번 거부, 상태 재조회, 다른 주소의 토큰 사용 차단을 확인합니다. 기본 접속 주소는 `http://127.0.0.1:8000`이며 테스트에서만 `DEADFEED_LOCAL_API`로 로컬 주소와 포트를 재정의할 수 있습니다.

화면에서 조사 시작 → 첫 선택 → 피드 확인 → 사건 목록 → 이어하기 → 같은 장면 확인 순으로 직접 점검합니다. 서버에서 판본을 교체한 뒤에는 새 회차만 변경되고 이어하기는 기존 판본으로 돌아오는지 확인합니다. 앱에서 새 회차를 시작하면 이전 회차 연결 정보가 교체됩니다. 기기 간 동기화는 지원하지 않습니다.

회차를 열 때 서버가 접근을 거절하거나 회차를 찾지 못하면 보관함으로 돌아갑니다. 이어하기 정보는 남아 있으므로 개발 서버와 DB를 원래대로 연결하고 다시 시도할 수 있습니다. 선택 응답을 받지 못한 경우 같은 버튼을 다시 누르면 같은 요청 번호를 사용하고 최신 장면을 확인합니다.

## 공식 자료

- [iOS 시뮬레이터 설치](https://docs.expo.dev/workflow/ios-simulator/) · [Android Studio 에뮬레이터](https://docs.expo.dev/workflow/android-studio-emulator/) · [Android 에뮬레이터 호스트 주소](https://developer.android.com/studio/run/emulator-networking-address)
- [Expo 환경 변수](https://docs.expo.dev/guides/environment-variables/) · [SecureStore](https://docs.expo.dev/versions/latest/sdk/securestore/) · [요청 UUID 생성](https://docs.expo.dev/versions/latest/sdk/crypto/)
