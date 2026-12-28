# 장면 연결 검사 도구 사용법

[check_pack.py](../check_pack.py)는 작가가 수정한 **체험판 이동 경로**를 읽기 전용으로 검사한다. 사건, 버튼을 실제로 등록하거나 삭제하지 않는다. Python 3.9 이상에서 표준 라이브러리만 사용한다.

## 먼저 실행할 명령

압축을 푼 뒤 `check_pack.py`가 있는 폴더에서 실행한다. [예제](../packs/case01-demo/manifest.json)는 시계 DM과 선택 조사 두 모듈을 모두 켠 상태다.

```sh
python3 check_pack.py packs/case01-demo
python3 check_pack.py packs/case01-demo --all
python3 check_pack.py packs/case01-demo --off m_queue --off alt_clock_dm
python3 check_pack.py packs/case01-demo --on m_queue --off alt_clock_dm
```

| 인자 | 동작 |
|---|---|
| 인자 없이 폴더만 지정 | `modules.csv`의 기본 설정을 검사한다. |
| `--off ID` / `--on ID` | 해당 모듈을 이번 검사에서만 끄거나 켠다. 여러 번 지정할 수 있다. 같은 모듈에 두 인자를 동시에 쓰거나 필수 모듈을 끌 수 없다. |
| `--all` | 선택 모듈이 총 8개 이내일 때 조합을 모두 검사한다. 명시적으로 켜거나 끈 모듈은 고정한다. 의존성이 맞지 않는 조합은 제외한 수를 출력하며 유효한 조합이 없으면 입력 오류다. |
| `--without-choice ID` | 특정 버튼만 계산에서 제외한다. 여러 번 지정할 수 있다. 기존 ID만 허용한다. 소유 모듈을 끈 조합에서는 이미 빠진 버튼이므로 추가 변화가 없다. |

## 버튼을 삭제하기 전 확인

다음 네 명령은 각각 독립 실행한다. 두 번째부터는 진행 결함을 일부러 만들었으므로 종료 코드 1이 정상적인 검사 결과다.

```sh
python3 check_pack.py packs/case01-demo --without-choice s10_ask_doy
python3 check_pack.py packs/case01-demo --without-choice s10_ask_doy --without-choice s11_send_film
python3 check_pack.py packs/case01-demo --without-choice s15_retry_frame
python3 check_pack.py packs/case01-demo --without-choice s02_tonight
```

| 제외할 버튼 | 관찰한 결과 | 작업자가 볼 곳 |
|---|---|---|
| `s10_ask_doy` | 통과. 도윤 DM은 11쪽에서 계속 열린다. | 한 곳만 숨기려는 의도인지 확인한다. |
| 위 버튼과 `s11_send_film` | 보류. `sc_clock_dm` 장면은 남았지만 진입할 수 없다. | 경로 전체를 빼려면 `--off alt_clock_dm`으로 전용 장면과 세 링크를 함께 제외한다. |
| `s15_retry_frame` | 보류. 첫 결말 두 개에 모두 갈 수 있지만 15쪽 진입 후에는 나갈 수 없다. | `sc_frame_review`의 복귀 동작을 되살린다. |
| `s02_tonight` | 보류. 선택 조사를 생략하면 어느 결말에도 못 간다. | `sc_profile`에서 `sc_feed`로 직행하는 버튼을 되살린다. |

## 검사 기준과 종료 코드

| 코드 | 의미 | 다음 조치 |
|---|---|---|
| 0 | 요청한 모든 유효 조합이 연결 검사를 통과했다. | 본편 조건과 회차 시험을 별도로 진행한다. |
| 1 | 하나 이상의 조합에서 미도달 장면, 진행 불가, 필수 결말 누락 또는 선택 모듈을 생략할 수 없는 문제가 있다. | 표시된 장면과 해당 버튼의 소유 모듈을 확인한다. |
| 2 | 파일, 형식, 식별자, 모듈 의존성 또는 명령 인자가 올바르지 않다. | 첫 오류를 고치고 다시 검사한다. |

검사기는 시작점에서 도달할 수 있는 장면과 결말에서 거꾸로 추적할 수 있는 장면을 비교한다. 종료 장면의 재시도는 버튼 수에 포함하고 첫 결말 탐색에서는 멈춘다. 활성 모듈 하나씩 생략할 때 그 모듈에 의존하는 묶음도 함께 뺀다. 이때와 필수 모듈만 남겼을 때 모두 요구된 결말에 도달할 수 있어야 한다. 모든 조합에서 고립된 장면까지 찾으려면 `--all`을 사용한다.

## 입력 약속

- 지정한 폴더의 `manifest.json`, `modules.csv`, `scenes.csv`, `choices.csv`만 읽는다. 파일명 변경, 외부 경로, 심볼릭 링크를 허용하지 않는다. 매체·외부 파일이나 스크립트를 실행하지 않는다.
- `casepack-1`과 `scope=navigation_only` 전용이다. [예제의 헤더와 열 순서](navigation.md)를 유지한다. UTF-8과 UTF-8 BOM을 읽는다. 파일당 16 MiB까지이며 각 CSV의 첫 줄은 헤더다. 참과 거짓은 CSV에서 소문자 `true`와 `false`로 표기한다.
- ID는 영문 소문자로 시작해 영문 소문자, 숫자, 밑줄, 하이픈으로 64자 이내로 적는다. 장면·버튼·문구·모듈 ID는 종류별로 중복할 수 없다. `sort_key`는 같은 출발 장면에서 중복 없는 0 이상의 32비트 부호 있는 정수다. 쪽 번호는 대조용이다. 기존 쪽은 양의 정수로 두고 새 항목의 쪽 번호는 비워도 된다.
- `requires`가 여러 개라면 `core|alt_clock_dm`처럼 세로줄로 구분한다. 목록은 직접 의존하는 모듈만 적는다. 버튼은 소유 모듈 또는 직접 의존한 모듈의 장면만 연결할 수 있다. 필수 모듈은 선택 모듈에 의존할 수 없다. 꺼진 모듈의 행도 입력 형식과 참조 무결성을 확인한다.
- `action_kind`는 `ask`, `check_comparison`, `confirm_conclusion`, `enter_side`, `exit_side`, `navigate`, `open_comparison`, `open_record`, `preview_replay`, `revise`, `send_request`, `submit_summary` 중 하나다. `preview_replay`는 결말에서 나가는 버튼에만 쓰고 결말에서 나가는 모든 버튼에 요구한다.

## 실제 확인한 범위

기본 팩에 인자를 다르게 준 15회, 잘못된 입력을 의도적으로 넣은 복사본 29회, 기본값과 의존성을 조정한 복사본 3회까지 **총 47회** 실행해 예상한 결과와 종료 코드를 확인했다. 실행 전후 각 팩의 파일 내용이 유지됨을 대조했다. `--all`의 조합별 실측값은 [장면 연결 검사 결과](navigation.md)에 수록했다.

이 도구는 참조와 이동만 분석한다. 플레이어가 실제로 해당 동작을 선택할 조건, 비공개 자료 권한, 누적 오답 수, 본편 패배 결말, 기존 저장 호환성과 매체는 별도 시험 항목이다. 같은 장면 안의 상태에 따라 오직 한 플레이어만 막히는 경우까지 찾아내지는 못한다.
