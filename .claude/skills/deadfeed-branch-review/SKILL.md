---
name: deadfeed-branch-review
description: "DEADFEED의 분기 선택지·미션·단서·모듈 변경이나 PR을 검토한다. Use for choice graph, playability, release pinning, privacy or whole-branch code review. 구현 요청과 구별하여 리뷰 요청에서 사용한다."
---

# 사건과 코드 변경 검토

[Superpowers의 요청 단위 리뷰](https://github.com/obra/superpowers/tree/522986dabe61efd8bee711a6ffe30df679cf6195/skills/requesting-code-review)를 프로젝트에 맞게 바꿨다. 별도 플러그인 없이 사용할 수 있다. 라이선스는 `docs/skill-licenses/superpowers-mit.txt`에 있다.

## 범위부터 고정한다

1. PR이면 실제 base와 head를 비교하고 로컬 리뷰라면 `git status --short`, `git diff`, `git diff --cached`를 함께 확인한다. 마지막 커밋만 보고 전체 변경으로 간주하지 않는다. 브랜치 전체 검토는 한 번으로 합친다.
2. 변경 전후의 요구사항, 판본, 선택지 대상과 검토 범위를 적는다. 리뷰만 요청받았다면 수정, 병합, 게시, 원고 적용을 하지 않는다. 비공개 원고와 토큰은 결과에 담지 않는다.
3. 독립 검토자를 사용할 수 있다면 필요한 변경과 요구사항만 전달한다. 없어도 아래 검사를 직접 진행한다.

## 변경별 검사

- **사건**  `python dev.py check "<원고 경로>"`로 실제 변경본을 확인한다. ID가 바뀌었거나 항목이 사라지면 해당 참조자, 숨긴 모듈과 기본 경로를 함께 확인한다. 합류와 재시도 순환에 탈출 경로가 있는지 살핀다. `preview_replay`는 게임 내 진행 수단에 포함하지 않는다.
- **미션과 DM**  필수 근거 칸은 각각 채우되 같은 관찰은 한 번만 센다. 필요한 첨부 없이 방문한 DM이 뒤늦은 자료 획득만으로 소급 공개되지 않는지 확인한다. 거절 뒤 대체 경로를 직접 따라간다. 현재 체험판의 장면 이동, 정적 원고 검사와 본편 정답 채점을 구분한다.
- **회차와 서버**  `python dev.py test`로 유효한 기존 판본의 이어하기, 새 판본 시작, 동일 요청 재전송, 오래된 순번, 인증과 공개 필드 제한을 확인한다. 실행 환경을 먼저 확인하고 운영 DB에 테스트하지 않는다.
- **편집기**  `python dev.py test-studio`로 편집, AI 검토, 저장과 다시 열기를 검사한다. 생성 HTML을 수동으로 수정하지 않는다. 예전 `legacy/check_pack.py`는 네 파일로 구성한 체험판 이동 패키지 전용이다.
- **클라이언트**  모바일 변경은 `apps/mobile`에서 `npm run typecheck`를 쓴다. `npm run test:api`는 회차와 선택을 저장하므로 폐기 가능한 로컬 서버가 준비된 경우에만 실행한다.

## 보고

심각도 순으로 파일과 줄, 근거 ID, 재현 입력, 기대와 실제, 가장 작은 수정, 회귀 검사를 적는다. 정답 노출, 진행 불가, 판본 손실, 중복 보상을 우선한다. 추정은 확정 결함과 구분하고 실행하지 못한 경로를 끝에 남긴다. 결함이 없다면 확인한 범위만 명시한다.
