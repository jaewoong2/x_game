# DEADFEED · SNS 추리 게임 개발 키트

**FastAPI + React Native / Expo + Studio v2**

작가는 Studio에서 사건을 편집하고 개발자는 웹과 앱에서 같은 판본을 시험합니다. 샘플 〈사라진 DJ〉는 36개 장면과 결말 2개로 구성된 공개 데모입니다.

> **스포일러 주의**  공개 예제 원고, 테스트와 편집기에는 데모의 정답이 들어 있습니다. 실제 미공개 원고와 HTML 작업본은 저장소 밖이나 Git에서 제외한 `content/private/`에서 관리하세요. 웹에 공개할 정적 파일은 `apps/api/web/`에만 둡니다.

## 1. 첫 화면 열기

1. 저장소를 복제한 뒤 `dev.py`가 있는 프로젝트 루트를 엽니다. **Python 3.12**를 권장합니다. 처음 실행할 때 패키지를 내려받으므로 인터넷이 필요합니다.
2. 이 폴더에서 터미널을 열고 다음 한 줄을 실행합니다. Windows에서는 `py -3.12 dev.py`, macOS에서는 `python3 dev.py`도 가능합니다.

```sh
python dev.py
```

3. 서버에 `Application startup complete`가 표시되면 [브라우저 미리보기](http://127.0.0.1:8000/)에서 **사라진 DJ → 조사 시작 → 첫 게시물 열기**를 누릅니다. [상태 확인](http://127.0.0.1:8000/api/v1/health)에서 DB 종류를 확인합니다. 서버를 끄려면 터미널에서 Ctrl+C를 누릅니다.

터미널이 낯설다면 `Start-Windows.cmd` 또는 `Start-Mac.command`에서 **1번**을 고릅니다. 같은 메뉴를 `python dev.py menu`로도 엽니다. macOS가 내려받은 실행 파일을 열지 않으면 터미널에서 직접 Python 명령을 사용합니다. 서버를 켜 둔 채 편집하려면 메뉴를 한 번 더 열면 됩니다.

이 명령은 저장소 안에 `.venv`를 만들고 의존성을 설치한 후 마이그레이션을 적용합니다. 처음에는 `.local/deadfeed.db`에 예제 사건이 등록됩니다. Node, Docker, API 키가 없어도 위 과정이 됩니다. 기본 웹 미리보기와 Expo 앱은 동일한 API를 사용하는 별도 클라이언트입니다.

**이어하기 확인** · 첫 게시물을 연 뒤 **사건 목록 → 이어하기**를 누르면 방금 읽던 장면이 열립니다. 웹은 브라우저에 사건별로 최근 한 회차를 저장합니다. 응답이 끊겼다면 같은 화면에서 **다시 시도**를 누르거나 방금 누른 버튼을 다시 누르세요. 두 방법 모두 같은 요청 키를 사용합니다.

**단서 연결** · 새 회차에서 첫 게시물 → 오늘 밤 피드 → 방송국 글 → 도윤에게 공개 댓글 → 옥상 사진과 대조 순으로 진행하세요. 미션 아래의 **단서 연결**을 열고 근거 두 개를 눌러 확인합니다. 틀려도 진행 기록은 그대로입니다. 먼저 이야기를 읽고 결말에서 남은 도전에 돌아와도 됩니다. 업데이트 전에 시작한 회차는 이전 규칙으로 이어집니다.

**짧은 사건 만들기** · Studio의 **AI 초안 → 원고 종류 → 짧은 추리 만들기 → 예제로 체험**에서 〈자정의 종소리〉를 검토해 보세요. [작가용 절차](docs/WORKFLOW.md#예제-e--짧은-추리-만들기)에 원고 검사와 승인 방법이 있습니다.

**미디어 제작** · Studio에서 [이미지, 더빙, 효과음, 음악과 영상을 관리](apps/studio/README.md#미디어-제작)할 수 있습니다. AI 제안을 검토하고 파일을 연결한 뒤 승인 기록을 작업본에 저장합니다. 실제 파일은 별도로 보관합니다.

## 2. 모바일 앱 개발

서버를 켜 두고 두 번째 터미널에서 시작합니다. Node.js 24 LTS 24.3 이상과 npm을 권장합니다.

```sh
cd apps/mobile
npm ci
npm run web
```

브라우저에서 [Expo 앱](http://localhost:8081)을 확인합니다. iOS 시뮬레이터는 Mac에 Xcode를 설치한 뒤 `npm run ios`, Android 가상 기기는 Android Studio에서 가상 기기를 만든 뒤 `npm run android`로 실행합니다. `npm start`는 대상 선택 메뉴를 엽니다.

- **실제 휴대폰**에서 개발 PC의 `127.0.0.1`은 사용할 수 없습니다. 신뢰하는 같은 네트워크에서만 서버를 `python dev.py serve --lan`으로 실행합니다. `apps/mobile/.env.example`을 `.env.local`로 복사하고 `EXPO_PUBLIC_API_URL=http://개발PC의IP:8000`을 설정한 뒤 Expo를 다시 시작합니다. SDK와 호환되는 실행 앱 또는 개발 빌드가 필요합니다.
- 모바일의 이어하기는 최근 한 회차를 기억합니다. 경량 웹과 Expo의 이어하기는 자동으로 공유되지 않습니다. [기기별 실행 및 문제 해결](apps/mobile/README.md)을 참고하세요.

## 3. 원고를 바꿔서 바로 확인하기

| 작업 | 메뉴 또는 명령 | 결과 |
|---|---|---|
| 작가 편집 | 2번 또는 `python dev.py studio` | [Studio v2](apps/studio/DEADFEED-Studio-v2.html)가 브라우저에서 열립니다. |
| 원고 저장 | Studio의 **작업본 저장** | 다시 편집할 수 있는 HTML 사본이 생깁니다. 다음 작업은 이 사본을 엽니다. |
| 서버용 원고 받기 | 상단 폴더 → **현재 사건 내보내기 → 원고 파일** | 현재 사건 한 편을 파일로 저장합니다. 파일 내용을 직접 편집할 필요가 없습니다. |
| 사전 검사 | 3번 또는 `python dev.py check` | DB를 변경하지 않고 필수값, 참조, 결말까지의 경로와 미션 근거의 독립성을 검사합니다. |
| 로컬 적용 | 4번 또는 `python dev.py import` | 선택한 파일을 검사하고 로컬 목록에 적용합니다. |
| 결과 비교 | 새로고침 → **새 회차** | 새 판본으로 시작합니다. 이어하기는 시작할 때 판본을 유지합니다. |

파일 선택 창은 Python의 Tk가 필요합니다. 창이 없으면 명령 뒤에 경로를 직접 지정합니다. HTML 사본과 체험판 ZIP은 `import`의 대상이 아닙니다. 예제 원고 파일을 수정해도 기존 DB는 자동으로 갱신되지 않습니다.

**두 번째 사건 연습**은 아래 명령으로 가능합니다. 원본과 독립된 3장면짜리 템플릿입니다. 목록을 숨겨도 진행 중인 회차는 유지됩니다.

```sh
python dev.py import content/templates/case_lab.json
python dev.py cases
python dev.py hide case_lab
python dev.py activate case_lab 1
```

## 4. 변경 사항 검증하기

Python 3.12와 Node.js 24를 준비하고 저장소 루트에서 실행합니다. 모바일 의존성을 이미 설치했다면 첫 줄은 건너뛰세요.

```sh
npm --prefix apps/mobile ci
python dev.py verify
```

통합 검사는 임시 SQLite를 사용하며 실행 중인 서버가 필요 없습니다. 서버·원고, Studio, 웹, 모바일 통신·타입과 프로젝트 스킬을 검사하고, 공개 API 계약과 Studio HTML이 소스와 일치하는지 확인합니다. PostgreSQL과 실제 서버를 사용하는 [연동 검사](docs/DEVELOPMENT.md)는 별도로 실행합니다.

## 5. 개발할 때 볼 곳

| 목적 | 위치 |
|---|---|
| DB, 판본, 선택 처리 및 모듈 분리 | [아키텍처](docs/ARCHITECTURE.md) · [FastAPI](apps/api/app/main.py) · [실제 마이그레이션](apps/api/migrations/versions/v001_local.py) |
| 선택지와 미션 변경, 시나리오 교체, AI 검수 | [작업 예시](docs/WORKFLOW.md) · [Studio 안내](apps/studio/README.md) |
| PostgreSQL 전환, 디버깅과 검증 | [개발 환경](docs/DEVELOPMENT.md) · [검증 기록](docs/VERIFICATION.md) |
| 공개 데이터 연동 | [OpenAPI](contracts/openapi.json) · [모바일 통신 코드](apps/mobile/src/transport.ts) · [실행 중 API 문서](http://127.0.0.1:8000/docs) |
| 코딩 AI와 협업 | [공통 작업 지침](AGENTS.md) · [Claude Code 안내](CLAUDE.md) · [스킬 5개와 호출 예시](docs/SKILLS.md) · [원고 변경 예제](apps/studio/examples/AI-proposal.json) |
| 기획과 UI 참고 자료 28건 | [출처와 적용안](docs/reference/REFERENCES.md) · [검색 보드](docs/reference/reference-board.html) 파일을 내려받아 브라우저에서 열기 |
| 시스템 설계와 분기 변경 영향 | [설계 개요](docs/reference/DEADFEED-System-Design.pdf) · [상세 설계](docs/reference/DEADFEED-System-Blueprint.pdf) · [선택지 64개 영향표](docs/reference/DEADFEED-Choice-Impact.csv) |
| 이전 편집기와 확장 DB 실습 | [기존 계약과 실습 안내](apps/studio/legacy/README.md) · 설계 실습 SQL은 실행 중인 서버 DB와 분리 |

## 구현 범위

- 편집기에서 인물, 게시글·답글, DM, 단서, 미션, 장면, 선택지를 관리합니다. 전체 흐름도, 모듈 전환, 참조 검사, AI 제안 비교 및 승인도 포함됩니다.
- 서버와 앱은 **선택지 기반 체험판**입니다. 첫 예제는 원고 기준 36장면, 선택지 64개 중 실제 진행 60개, 결말 2개입니다. 결말 뒤 재검토용 이동 4개는 편집기에 남습니다. 공개 피드, 조건부 DM, 미션 문구·힌트, 누적 단서와 근거 연결 기록을 확인할 수 있습니다. 서버에서 실제로 획득한 단서 조합을 판정합니다.
- 자유 문장 질문 분류, 자유 서술 결론 채점, 신뢰도·오답 관리, 실제 AI 호출, 음성·S3, 회원 계정, 기기 동기화, 상용 배포는 후속 개발 범위입니다. 모든 SNS 동작은 게임 내부에 머뭅니다.
