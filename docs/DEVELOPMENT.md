# 개발 환경과 운영 절차

## 변경 후 한 번에 검사하기

Python 3.12, Node.js 24와 npm을 준비합니다. 처음 한 번은 `apps/mobile`에서 `npm ci`를 실행합니다. 이후 저장소 루트에서 아래 명령을 실행합니다.

```sh
python dev.py verify
```

이 명령은 테스트용 SQLite를 사용합니다. 셸이나 `.env`에 지정된 개발 DB와 PostgreSQL 테스트 주소는 이 명령에서 사용하지 않습니다. 실패한 단계에서 멈춥니다.

| 확인 범위 | 개별 실행 또는 수정 |
|---|---|
| FastAPI 계약 | 차이가 있으면 공개 필드를 먼저 검토하고 `python dev.py openapi`로 계약 갱신 |
| Codex·Claude Code 스킬 | `python scripts/check_skills.py` |
| 원고·회차·판본·DM | `python dev.py test` |
| 편집·AI 제안·저장 | `python dev.py test-studio` |
| 단일 HTML 일치 | 파일에 수동 변경한 내용이 없는지 확인 후 `python dev.py build-studio` |
| 브라우저 플레이어 | `node --test apps/api/tests/web-player.cjs` |
| 모바일 통신·타입 | `apps/mobile`에서 `npm test`와 `npm run typecheck` |

실제 서버에 회차를 저장하는 `npm run test:api`, PostgreSQL 검사, 플랫폼별 번들 및 화면 조작 검사는 별도로 진행합니다.

## API를 수정할 때

프로젝트 루트에서 실행합니다. `python dev.py setup`은 가상 환경과 DB를 준비합니다. 일반 실행도 같은 초기화를 수행합니다. 처음부터 빈 DB로 시작하면 `content/cases/case01.json`이 한 번 등록됩니다. 원고 수정은 명시적으로 `import` 해야 합니다.

```sh
python dev.py serve --reload
python dev.py test
python dev.py test-studio
python dev.py openapi
```

첫 명령은 계속 실행됩니다. 나머지는 다른 터미널에서 실행합니다. `test-studio`만 Node.js가 필요합니다. `python dev.py --help`에서 전체 명령을 확인하세요. CORS 기본값은 Expo 웹의 `http://localhost:8081`과 `http://127.0.0.1:8081`입니다. FastAPI의 `/docs`는 개발용이며 문서 UI의 외부 정적 자원이 차단되면 `/openapi.json`이나 저장소의 계약 파일을 읽을 수 있습니다.

### PostgreSQL 16으로 전환

1. 루트 `.env.example`을 `.env`로 복사합니다. `POSTGRES_PASSWORD`와 `DATABASE_URL` 줄의 주석을 해제하고 두 곳의 예시 비밀번호를 같은 새 로컬 값으로 교체합니다. URL에서 특수기호를 사용하는 경우 URL 부분의 비밀번호를 인코딩합니다.
2. Docker Compose를 사용한다면 프로젝트 루트에서 다음 명령을 실행합니다. 이미 PostgreSQL이 있다면 별도의 개발 DB에 대한 URL만 설정해도 됩니다.

```sh
docker compose --env-file .env -f infra/compose.yaml up -d --wait
python dev.py setup
python dev.py cases
python dev.py
```

3. `/api/v1/health`의 `database`가 `postgresql`인지 확인합니다. 중지는 `docker compose --env-file .env -f infra/compose.yaml stop`입니다. 데이터 볼륨은 유지됩니다.
4. SQLite와 PostgreSQL은 서로 독립된 DB입니다. 엔진 전환이 기존 회차나 판본 이관을 수행하지 않습니다. 이전 DB는 그대로 남습니다. SQLite로 되돌리려면 `DATABASE_URL` 설정을 제거하고 서버를 다시 실행합니다.

서버 환경 파일은 저장소 루트입니다. Expo용 값은 `apps/mobile/.env.local`에서 별도로 읽습니다. 앱에는 DB 주소나 비밀번호, 모델 키를 넣지 않습니다. 기본 주소와 LAN 모드는 개발용 HTTP입니다. 비공개 원고가 담긴 프로젝트 폴더를 정적 웹 루트로 설정하지 마세요.

### 스키마를 바꾸는 절차

1. 변경할 DB를 백업하고 테스트 DB에서 시작합니다. `apps/api/app/db.py`의 SQLAlchemy 정의를 먼저 수정합니다.
2. `apps/api`로 이동합니다. Mac·Linux의 가상 환경 명령 예시는 아래와 같습니다. Windows에서는 실행 파일을 `../../.venv/Scripts/alembic.exe`로 바꿉니다.

```sh
../../.venv/bin/alembic revision --autogenerate -m "add_run_field"
../../.venv/bin/alembic upgrade head
../../.venv/bin/alembic check
```

3. 생성된 변경문과 데이터 보전 절차를 **upgrade 전에** 검토합니다. 기존 마이그레이션은 수정하지 않습니다. 서버를 시작할 때에도 최신 마이그레이션이 적용되므로 공유 DB의 환경 값을 확인합니다.
4. 루트에서 `python dev.py test`를 실행합니다. 일반 테스트는 임시 SQLite를 사용합니다. **별도의 테스트 PostgreSQL**은 `DEADFEED_TEST_POSTGRES` 환경 변수에 접속 URL을 설정한 후 같은 명령을 사용합니다. 테스트용 임의 스키마를 만들고 제거할 권한이 필요합니다. 개발·운영 데이터와 테스트 DB는 분리합니다.

### 모바일 변경

`apps/mobile`에서 `npm ci` 후 아래 중 필요한 명령을 실행합니다. `npm run test:api`는 실행 중인 로컬 서버에 회차 한 개를 생성하고 첫 선택을 진행합니다. 연동 시험에는 테스트 DB를 쓰세요.

```sh
npm run typecheck
npm run test:api
npm run bundle
```

`bundle`은 앱의 JS와 자원을 내보냅니다. 기기 설치용 앱 서명과 패키징은 별도입니다. [모바일 개발 안내](../apps/mobile/README.md)를 참고하세요.

## 자주 생기는 문제

| 증상 | 확인 순서 |
|---|---|
| Python이 없거나 venv 생성 실패 | Python 3.12와 pip·venv를 사용할 수 있는지 확인합니다. OS에 맞는 `python3` 또는 `py -3.12`로 다시 실행합니다. |
| 첫 설치 중 연결 실패 | 패키지 저장소 접속을 확인한 뒤 같은 명령을 다시 실행합니다. 설치 완료 표시는 pip 성공 이후에만 남습니다. |
| 8000번 포트 사용 중 | `python dev.py serve --port 8001`로 실행하고 모바일 URL의 포트도 바꿉니다. |
| 폰에서 API에 연결할 수 없음 | PC 주소, 같은 네트워크, `--lan`, 개발 포트 허용 여부와 기기의 로컬 네트워크 권한을 확인합니다. 해당 앱의 HTTP 정책을 확인합니다. |
| 버튼이나 미션이 보이지 않음 | `cases`에서 판본과 숨김 여부, Studio에서 활성 모듈과 장면 연결, 이어하기와 새 회차의 차이를 확인합니다. |
| 선택 결과가 409 | GET으로 현재 회차를 다시 읽습니다. 새로운 행동에는 새 UUID를 사용하고 같은 요청 재시도에는 같은 UUID와 입력을 사용합니다. |
| 잘못된 원고를 적용함 | `python dev.py cases`로 판본을 찾고 `python dev.py activate case01 1`처럼 지정합니다. 다른 사건이라면 해당 ID와 판본으로 바꿉니다. |
