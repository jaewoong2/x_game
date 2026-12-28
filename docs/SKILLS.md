# 프로젝트 스킬 사용법

저장소를 신뢰하는 로컬 환경에서 프로젝트 루트를 연다. 설치 파일은 이미 Git에 들어 있다. 사용자 전역 폴더, API 키, 외부 서비스, MCP 서버를 설정할 필요가 없다. 기존 세션에 목록이 갱신되지 않으면 세션을 다시 연다.

Codex에서는 `$스킬이름`, Claude Code에서는 `/스킬이름`을 입력한다. 경로는 각각 [Codex](../.agents/skills)와 [Claude Code](../.claude/skills)다. 심볼릭 링크가 비활성화된 Windows에서도 읽을 수 있도록 프로젝트 단위로 같은 파일을 두 곳에 복사했다.

## 어떤 작업에 쓸까

| 작업 | Codex | Claude Code | 요청 예시 |
|---|---|---|---|
| Expo 대화 화면 | `$vercel-react-native-skills` | `/vercel-react-native-skills` | apps/mobile/src/Player.tsx에서 답글이 많을 때 다시 렌더링되는 범위를 확인해 줘. 라이브러리를 추가하기 전에 근거를 보여 줘. |
| 웹 접근성 | `$web-design-guidelines` | `/web-design-guidelines` | apps/api/web/app.js와 style.css에서 키보드만으로 선택 후 초점을 찾을 수 있는지 검토해 줘. |
| 서버 | `$fastapi` | `/fastapi` | apps/api/app의 현재 회차 응답이 승인된 필드만 내보내는지 확인하고 누락된 회귀 시험을 제안해 줘. |
| 작가 AI 평가 | `$deadfeed-ai-evals` | `/deadfeed-ai-evals` | Studio 정상 제안과 차단 제안이 한 묶음일 때 원고가 그대로인지 검사해 줘. 장애와 오분류를 따로 보고해 줘. |
| 사건과 PR 검토 | `$deadfeed-branch-review` | `/deadfeed-branch-review` | main과 비교해 미션을 뺐을 때 고립된 장면, 겹치는 관찰, 기존 회차 손실 가능성을 심각도순으로 정리해 줘. |
| 시나리오와 화면 문구의 말투 | `$deadfeed-korean-tone` | `/deadfeed-korean-tone` | content/cases/case01.json에서 인물 말투가 섞이거나 AI가 쓴 것처럼 어색한 대사를 찾아, 원고는 두고 전후 문장으로 제안해 줘. |

`web-design-guidelines`는 웹과 Studio의 DOM·CSS 검토에 쓴다. 네이티브 화면에는 React Native 규칙을 쓴다. 외부 지침에서 설명하는 서비스 가입, 배포, 환경 설정, SDK 변경은 요청 범위에 있을 때만 진행한다. 현재 게임은 조건부 DM과 선택지 기반 체험판이다. 모델 분류와 본편 채점은 실제 구현 여부를 확인한다.

## 출처와 선택 근거

기준일은 2026년 12월 28일이다. 10월 이후 조건을 엄격하게 적용해 **11월과 12월에 스킬 본문 또는 관련 평가 자료가 실제로 바뀐 경우**를 골랐다. 날짜는 한국 시각이며 최초 공개일과 다를 수 있다.

| 출처 | 변경 근거 | 포함 방식 |
|---|---|---|
| [Vercel React Native](https://github.com/vercel-labs/agent-skills/commit/18e8440f8e9eebe072fe1617bf19af957e942a97) | 12월 11일. 자동으로 읽히던 전체 가이드를 REFERENCE.md로 옮김. 개별 성능 규칙이 모두 새로 작성된 것은 아니다. | 공식 지침과 예제 규칙 원본 |
| [Vercel Web Interface Guidelines](https://github.com/vercel-labs/agent-skills/commit/f766b64a952cd9bd5595c8d00f56cdb5c0b61ae2) | 11월 10일. 검사 때마다 네트워크에서 받던 기준을 고정 문서로 변경 | 1.1.0 원본과 [기준 문서](https://github.com/vercel-labs/web-interface-guidelines/blob/434b7f91364665f2f733b310ec54809bf8f37937/command.md) |
| [FastAPI](https://github.com/fastapi/fastapi/commit/c17677c7fc1313d45349d60ac2bb9c6b269d0186) | 12월 27일 본문과 MCP 참고 자료 수정. 현재 프로젝트와 같은 [0.169.1](https://github.com/fastapi/fastapi/tree/daed8bb9bb6b89cfff877aa7014fe82d6352add1/fastapi/.agents/skills/fastapi) 사용 | 공식 스킬과 참고 문서 원본. 서버 구성은 그대로 유지 |
| [Anthropic Claude API 평가 자료](https://github.com/anthropics/skills/blob/719bc4d770751e89b8937629f83a2f87bcdef070/skills/claude-api/shared/evals/eval-audit.md) | [12월 23일](https://github.com/anthropics/skills/commit/719bc4d770751e89b8937629f83a2f87bcdef070). 실행 환경 오류와 실제 모델 실패를 분리 | 프로젝트용 `deadfeed-ai-evals`로 재구성. Claude API 전체 설치나 호출은 포함하지 않음 |
| [Superpowers · requesting-code-review](https://github.com/obra/superpowers/tree/522986dabe61efd8bee711a6ffe30df679cf6195/skills/requesting-code-review) | [12월 12일](https://github.com/obra/superpowers/commit/522986dabe61efd8bee711a6ffe30df679cf6195). 작업별 중복 리뷰를 줄이고 브랜치 전체를 검토 | 프로젝트용 `deadfeed-branch-review`로 재구성. 별도 하위 에이전트 없이도 사용 가능 |
| [im-not-ai · quick-rules](https://github.com/epoko77-ai/im-not-ai/blob/2b38e63cbb48ac23d2909bce6d8206e214f90b20/skills/humanize-korean/references/quick-rules.md) | 12월 15일 커밋을 사용. 한국어 번역투와 AI 상투어를 번호별로 정리 | 프로젝트용 `deadfeed-korean-tone`과 `scripts/check_tone.py`로 재구성. 칼럼용 규칙과 여러 에이전트를 쓰는 윤문 과정은 뺌 |
| [fluent-korean](https://github.com/snflkd/fluent-korean/blob/ce8683f0eba8cddb91de4dcd151425ff73e60498/plugins/fluent-korean/output-styles/fluent-korean.md) | 8월 23일 커밋. 11월 이전 자료지만 조사와 어미를 빼먹는 코딩 에이전트의 문장을 직접 다뤄 예외로 포함 | 전보체와 비유 표현 규칙만 `deadfeed-korean-tone`에 반영. 플러그인은 설치하지 않음 |

외부 소스의 사용 조건은 [Vercel](skill-licenses/vercel-mit.txt), [FastAPI](skill-licenses/fastapi-mit.txt), [Anthropic](skill-licenses/anthropic-apache-2.0.txt), [Superpowers](skill-licenses/superpowers-mit.txt), [im-not-ai](skill-licenses/im-not-ai-mit.txt), [fluent-korean](skill-licenses/fluent-korean-mit.txt)에 있다. 말투 스킬의 UI 문구 기준은 [토스 UX 라이팅 원칙](https://developers-apps-in-toss.toss.im/design/consumer-ux-guide)을 읽고 이 게임에 맞게 새로 썼다. Vercel의 에이전트 저장소는 [MIT를 명시](https://github.com/vercel-labs/agent-skills/blob/18e8440f8e9eebe072fe1617bf19af957e942a97/README.md#license)한다. Vercel 고지 파일에는 웹 기준 문서의 저작권 표기를 보존했다.

## 말투 검사 훅

Claude Code는 `.claude/settings.json`의 훅으로 `scripts/check_tone.py`를 실행한다. 모델이나 네트워크를 쓰지 않고 정규식으로 찾는다.

- **파일을 쓴 직후**  새로 쓴 문장에서 걸린 표현만 Claude에게 알린다. 셸로 쓴 글과 커밋 메시지도 확인한다.
- **작업을 마칠 때**  새 한국어 문장이 세 줄 이상이거나 걸린 표현이 남아 있으면 스킬로 한 번 더 읽게 한다. 같은 작업에서 두 번 요청하지 않는다.

훅은 쓰기나 종료를 막지 않는다. 검토 대상을 기억하려고 `.local/tone/`에 파일 경로와 줄 해시를 잠시 저장하고 작업이 끝나면 지운다. 원고 내용은 저장하지 않는다. 끄려면 `.claude/settings.local.json`에 `"disableAllHooks": true`를 넣는다. 이 설정은 다른 훅도 함께 끈다.

원고와 플레이 화면의 문구를 고쳤다면 인물 말투와 용어까지 보도록 따로 안내한다. 훅은 Claude Code가 쓴 글만 볼 수 있다. Studio에서 외부 AI로 만든 원고는 내보낸 파일로 스킬을 직접 실행한다. `python scripts/read_case.py <원고.json>`은 원고를 인물별 대본으로 정리한다. 정답이 포함되므로 결과를 공유하지 않는다.

Codex에는 훅을 연결하지 않았다. AGENTS.md의 글쓰기 기준과 `$deadfeed-korean-tone`을 쓰고, 직접 검사할 때는 `python scripts/check_tone.py`를 실행한다. 규칙을 바꾸면 `python scripts/test_check_tone.py`로 확인한다.

## 재현 및 유지 관리

`skills-lock.json`은 외부 원본 3종의 저장소, 파일 경로, Git 커밋과 설치 해시를 기록한다. 공식 저장소에서 읽은 고정 스냅샷과 프로젝트에 설치한 FastAPI 패키지를 Vercel Skills CLI 1.12.2로 프로젝트에 복사했다. 설치에 사용한 임시 경로는 잠금 파일에서 원본 저장소와 커밋으로 교체했다. `deadfeed-`로 시작하는 세 스킬은 이 저장소에서 작성해 Git으로 버전을 관리한다. CLI의 `untracked`는 외부 잠금 파일에 없다는 뜻이다.

루트에서 아래 첫 명령은 표준 Python만으로 양쪽의 동일성과 외부 원본 해시를 확인한다. 두 번째와 세 번째는 선택 사항이며 npx가 CLI를 내려받을 수 있다.

```sh
python scripts/check_skills.py
npx skills@1.12.2 list --json
npx skills@1.12.2 install --frozen-lockfile --dry-run --copy -a codex claude-code
```

프로젝트용 스킬을 바꿀 때 두 폴더에 같은 변경을 반영한다. 외부 스킬 갱신 시에는 변경 파일, 라이선스, 실행 명령과 URL을 검토하고 두 사본과 잠금 파일을 함께 갱신한다. 스킬 파일 검증만으로 게임 기능을 검증했다고 기록하지 않는다.

[Codex 스킬 경로](https://developers.openai.com/codex/skills/) · [Claude Code 스킬 경로](https://code.claude.com/docs/en/skills) · [Vercel Skills CLI](https://github.com/vercel-labs/skills) · [FastAPI의 버전별 스킬](https://fastapi.tiangolo.com/ai-development/)
