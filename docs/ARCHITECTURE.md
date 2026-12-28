# 구현 아키텍처

## 결정

한 저장소에 작가용 Studio, 플레이어용 Expo, FastAPI를 둡니다. 설치 한 번으로 원고와 API를 확인할 수 있도록 FastAPI가 작은 브라우저 플레이어도 제공합니다. 플레이 요청은 한 DB 트랜잭션 안에서 끝납니다. 서비스마다 따로 배포하거나 이벤트 중계기를 운영할 필요가 없는 단계입니다.

```mermaid
flowchart TD
  studio["작가 Studio"] --> draft["원고 내보내기"]
  draft --> validation["원고 검사와 모듈 조립"]
  validation --> publish["로컬 판본 등록"]
  publish --> db[("SQLite 또는 PostgreSQL")]
  mobile["Expo 앱"] --> api["FastAPI 공개 API"]
  web["브라우저 미리보기"] --> api
  api --> play["회차와 선택 처리"]
  play <--> db
  play --> project["현재 장면과 획득 단서만 구성"]
  project --> dto["응답 형식 검사"]
  dto --> api
```

| 바꾸려는 것 | 담당 파일 | 유지할 경계 |
|---|---|---|
| 문구·인물·새 사건 | Studio, `content/cases` | 게임 코드에 특정 사건 ID나 결말 분기 추가 금지 |
| 편집기 입력과 의존 관계 | `apps/studio/studio/forms.js`, `model.js`, `map.js` | 원고 ID 유지. HTML 빌드는 `python dev.py build-studio` |
| AI가 제안할 수 있는 변경 | `ai.js`, `aipanel.js` | 허용된 데이터 변경과 검토만 처리 |
| 불러오기와 공개 가능 정보 | `apps/api/app/content.py` | 자료 참조·독립성·도달 검사, 공개 필드만 복사 |
| 판본·목록 | `publication.py` | 활성 모듈을 조립한 뒤 스냅샷 등록. 기존 판본 보존 |
| 진행과 재시도 | `play.py` | 회차 소유 확인, 현재 선택지 확인, 순번 갱신, 재전송 처리 |
| HTTP 계약 | `schemas.py`, `main.py` | 요청과 응답에 미정의 필드 거부. 원고 관리 API 없음 |
| DB와 변경 이력 | `db.py`, `migrations/versions` | SQLAlchemy Core와 Alembic. 앱에서 DB에 직접 접근하지 않음 |
| 모바일 화면·통신 | `apps/mobile/App.tsx`, `src/Player.tsx`, `src/useGame.ts`, `src/transport.ts` | 현재 받은 상태를 표시. 다음 장면은 서버가 고름 |
| 빠른 브라우저 검사 | `apps/api/web` | 플레이용 정적 파일 3개만 제공 |

## 저장 모델

```mermaid
erDiagram
  RELEASES ||--o| CATALOG : active
  RELEASES ||--o{ RUNS : pinned
  RUNS ||--o{ CHOICE_RECEIPTS : records
  RELEASES {
    string case_id PK
    int version PK
    string digest
    json payload
  }
  CATALOG {
    string case_id PK,FK
    int version FK
    boolean visible
  }
  RUNS {
    string run_id PK
    string case_id FK
    int version FK
    int seq
    json history
  }
  CHOICE_RECEIPTS {
    string run_id PK,FK
    string request_id PK
    string choice_id
    int result_seq
  }
```

다이어그램은 핵심 열을 표시합니다. 전체 제약은 [v001_local](../apps/api/migrations/versions/v001_local.py)에 있습니다. Alembic의 판본 관리 테이블은 별도입니다.

| 테이블 | 용도와 불변 조건 |
|---|---|
| `releases` | `(case_id, version)` 한 쌍이 활성 모듈의 비공개 원고 전체를 고정합니다. 같은 사건과 같은 조립 결과의 해시가 있으면 그 판본을 재사용합니다. 발행 처리에서 기존 행을 수정하거나 지우지 않습니다. |
| `catalog` | 사건별로 신규 시작이 가리키는 판본과 표시 여부를 보관합니다. 숨김은 포인터를 유지합니다. |
| `runs` | 고정 판본을 직접 참조합니다. 서버 내부 장면 이력 길이는 `seq + 1`입니다. 시작 요청 해시, 난수, 회차 토큰 해시도 보관합니다. |
| `choice_receipts` | `(run_id, request_id)`가 재시도 기준입니다. 같은 회차에 하나의 결과 순번을 중복 기록할 수 없습니다. |

현재 저작 원본은 Studio의 HTML 사본과 사건 원고 파일입니다. DB의 조립본에는 꺼 둔 모듈과 결말 재생용 이동이 없으므로 원본 백업을 보존합니다. 글마다 공동 편집 잠금이나 개별 매체 판본 관리가 필요해지면 작성용 정규화 테이블을 추가하고 동일한 조립기를 거쳐 판본으로 내보냅니다. 기존 회차는 원래 JSON 해석기를 유지한 채 전환합니다. 판본과 함께 회차마다 `ruleset_version`과 `save_version`을 고정합니다. [v002_proofs](../apps/api/migrations/versions/v002_proofs.py) 이전 회차는 두 값 모두 1이며 새 회차는 2입니다.

## 선택 한 번의 처리 순서

1. `POST /api/v1/runs`에 `case_id`와 임의 UUID v4 `request_id`를 보냅니다. 서버가 신규 회차를 생성하고 시작 화면과 토큰을 돌려줍니다. 시작 키를 다시 보내면 같은 토큰과 시작 화면을 복구하므로 시작 키도 비밀로 취급합니다.
2. `POST /api/v1/runs/{run_id}/choices`에 Bearer 토큰을 헤더로, 방금 화면에서 받은 `choice_id`, 새로운 `request_id`, `expected_seq`를 본문으로 보냅니다. 제작용 ID에는 답이 들어갈 수 있어 장면·선택지·자료의 공개 ID는 회차마다 다릅니다.
3. 쓰기 트랜잭션을 열고 DB 행과 토큰을 확인합니다. PostgreSQL은 해당 회차를 잠그며 SQLite는 `BEGIN IMMEDIATE`로 쓰기를 직렬화합니다.
4. 같은 키와 같은 입력은 그때의 이력 구간을 다시 그립니다. 같은 키로 다른 입력을 보내거나 순번이 다르면 409입니다. 응답 유실로 선택을 다시 보낼 때는 같은 키를 유지합니다. 재전송 성공 또는 409 뒤에는 GET으로 최신 장면을 받습니다. 첫 시도에 성공하면 추가 조회가 없습니다.
5. 현재 장면에서 제공된 선택지만 찾습니다. 원고 ID나 임의 목적지를 보내면 422입니다. 이력과 영수증을 함께 반영합니다. 결말 재시작은 새 회차입니다.
6. 방문 순서에 따라 게시물·대화와 단서를 구성합니다. 필요한 첨부가 없을 때 DM은 대체 답변을 냅니다. 나중에 근거를 얻어도 예전 DM은 다시 방문해야 합니다. 공개 계정 표시와 실제 작성자를 구분합니다. `answer`, `writer`, `secret`, 목적지, 원고 전체와 다른 회차의 이력은 응답에 포함하지 않습니다.

요청 형식이 잘못된 경우 422의 검증 오류에는 알려진 위치와 오류 종류, 안내 문구만 담습니다. 입력값과 미등록 필드명은 제외합니다. 회차 조회가 일시적으로 실패해도 기기에 저장한 이어하기 정보는 유지합니다. DB를 바꿨다면 원래 서버와 DB로 돌아간 뒤 다시 이어갈 수 있습니다.

## 근거 연결과 경로 검사

- `POST /api/v1/runs/{run_id}/proofs`는 선택 요청과 같은 인증, 순번, 요청 번호를 사용합니다. `mission_id`와 `note_ids`는 해당 회차의 공개 ID입니다. 시도할 수 있는 미션은 방문한 장면에서 보았고 현재 가진 근거로 모든 칸을 채울 수 있는 미션입니다. 이 선택 도전은 본편 선행 미션이나 결론을 판정하지 않습니다.
- `grading.py`에서 근거 칸과 원출처를 일대일로 대응시킵니다. 올바른 조합은 순서와 무관합니다. 잘못된 조합은 400, 잘못된 식별자·개수는 422입니다. 둘 다 저장하지 않습니다. 성공하면 같은 장면에서 순번을 올리고 `runs.proofs`에 미션별 성공 순번을 기록합니다. 재전송은 입력을 식별하는 값과 결과 순번을 영수증에서 확인합니다. 이력 재생 시 제출 순번은 방문에서 제외해 DM을 새로 열지 않습니다.
- `simulation.py`는 작가의 로컬 원고 검사에만 쓰입니다. 서버와 같은 획득 규칙으로 장면, 원자료, 방문 미션과 단서 조합을 너비 우선 탐색합니다. 상태 5천 개 또는 대기열 1만 개가 한도입니다.
- Studio의 `episode.js`는 짧은 글감을 기존 변경안으로 변환합니다. 판정과 결말은 원고 안의 근거 칸과 선택지에 담습니다. [ink의 분기 합류](https://github.com/inkle/ink/blob/master/Documentation/WritingWithInk.md)와 [CASEFILE의 증거 대조](https://github.com/TobilobaLucas/casefile)를 설계에 참고했습니다.

## Studio의 미디어 제작 목록

`media.js`는 활성 원고에서 제작 후보를 찾습니다. `mediapanel.js`가 작가에게 제안을 보여 주고 파일 승인을 받습니다. 원고와 연결할 때는 자료 종류와 원래 식별자를 조합합니다. 대사별로 원문을 대조하므로 첨부 요청을 수정해도 일반 답장 녹음은 그대로 유지됩니다.

- AI 제안은 `deadfeed-edit-1`의 사건 ID와 수정 번호를 확인합니다. 미디어 화면에서는 선택한 항목에만 `type: "media"`, `op: "update"`를 허용합니다. AI는 `fields`에 제작 여부 `enabled`, 제작 지시 `brief`, 대체 설명 `description`만 제안합니다. 제안 하나가 잘못되면 전체를 보류합니다.
- 제작 도구에 전달할 `deadfeed-media-1` 목록에는 선택한 자료의 원문과 제작 지시, 버전, 출력 파일 이름이 들어갑니다. AI 요청문의 공개 범위와 별개로 이 목록은 제작진 전용입니다. 활성 자료 중 제작 대기와 승인 상태만 내보냅니다.
- 작업본의 각 사건에 `media` 배열을 따로 둡니다. 승인한 파일은 이름과 SHA-256 체크섬으로 구분합니다. 작업본을 다시 열었을 때 파일의 존재나 재생 가능 여부까지 보장하지는 않습니다. 플레이어에 파일을 전달하려면 별도의 판본 관리와 회차별 열람 권한 검사가 필요합니다.

## 커질 때 나눌 순서

| 다음 기능 | 추가 위치 | 받아들일 수 있는 기준 |
|---|---|---|
| 본편 추리 | `app/grading.py`, 판본별 채점 규칙과 제출 이력 | 근거 연결에 더해 조작과 결론을 각각 판정 |
| 직접 질문 | `app/dialogue`, 채널별 규칙과 승인 대사 | 상대·채널은 UI에서 받고 분류기는 의도만 제안. 중단 시 의도 버튼을 써도 같은 판정. 공개 발화와 DM 기억 분리 |
| 일러스트와 더빙 | `app/media`, `media_id`와 원문 수정 번호 | DB에는 참조·자막·대체 설명을 두고 비공개 객체 저장소는 권한 확인 후 접근. 임시 URL 영속 저장 금지 |
| 공동 집필과 판본 이관 | `app/authoring`, 초안 수정 번호와 역할 권한 | 승인 전 플레이어에게 미노출, 충돌 검출, 이전 판본 플레이 회귀 검사 |

[기존 시스템 상세도](reference/DEADFEED-System-Blueprint.pdf), [확장용 46개 테이블 목록](reference/target-tables.csv), [본편 미션 형식](reference/mission.schema.json)은 설계 참고본입니다. 이 개발판의 실제 스키마와 인터페이스는 마이그레이션과 [공개 API 계약](../contracts/openapi.json)이 기준입니다.

## 모바일 기술 선택

멀티플랫폼 피드와 채팅, 노트, 선택지 화면에는 React Native와 Expo를 선택했습니다. 앱 내부 상태 처리와 API 통신을 TypeScript로 공유할 수 있습니다. Studio는 별도 브라우저 앱으로 유지합니다. Apple 기기 중심이고 iOS 고유 인터랙션과 시스템 통합이 더 중요해지면 SwiftUI 클라이언트가 적합합니다. FastAPI 계약을 유지해 별도 앱을 붙일 수 있습니다.

참고한 공식 문서는 [React Native의 프레임워크 선택](https://reactnative.dev/docs/environment-setup), [Expo의 iOS·Android 개발](https://docs.expo.dev/get-started/create-a-project/), [iOS 시뮬레이터 준비](https://docs.expo.dev/workflow/ios-simulator/), [Apple SwiftUI](https://developer.apple.com/documentation/swiftui)입니다.
