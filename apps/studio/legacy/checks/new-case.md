# 독립 사건 한 개를 더 넣고 내리는 실습

`templates/case-starter`의 3장면과 3버튼을 사용했다. 장면 연결 검사에서 선택 모듈을 켜면 3장면과 3버튼, 끄면 2장면과 1버튼으로 모두 지정 결말에 도달했다. `db/06_add_case.sql`은 같은 예제를 DB에 적재할 때 필요한 기록을 보여 준다. 자동 가져오기 기능은 포함하지 않았다.

| 순서 | 실습용 SQLite에서 조회한 시작 목록 | 이어하기 또는 변경 확인 |
|---|---|---|
| 처음 | case01 | run_old가 원판 12쪽에 있다. |
| case_new를 목록에 추가 | case01, case_new | run_new_case를 새 사건의 sc_start에서 만든다. |
| case_new 숨김 | case01 | run_old의 ‘한쪽이 빠르다’와 run_new_case의 ‘시작’은 모두 조회된다. |
| case_new 다시 열기 | case01, case_new | 같은 rel_new_preview를 다시 가리킨다. |
| ROLLBACK | case01 | 실습 전 한 사건으로 돌아간다. |

이 검사는 SQLite 사본에서 외래 키를 켜고 한 연결로 실행했다. 사건 간에 같은 sc_start가 있어도 판본과 장면 두 키를 함께 사용해 정확한 화면을 찾는다. 실제 운영자 권한, PostgreSQL과 동시 요청, 대사·미션 플레이는 별도 시험이 필요하다.
