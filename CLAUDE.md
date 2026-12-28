# DEADFEED · Claude Code

@AGENTS.md

공통 개발 기준과 검증 절차는 [AGENTS.md](AGENTS.md)에서 관리한다. 실행 환경은 [README.md](README.md), 프로젝트 스킬과 호출 예시는 [스킬 안내](docs/SKILLS.md)에서 확인한다.

## Claude Code에서 검토할 때

- 사건 분기와 PR은 `/deadfeed-branch-review`로 검토한다. 재현에 사용한 판본, 선택 순서와 기대한 동작을 함께 기록한다.
- Studio의 AI 변경안은 `/deadfeed-ai-evals`로 점검한다. 공개 예시를 사용하고 작가가 승인하기 전에는 원고에 적용하거나 외부로 전송하지 않는다.
- 프로젝트 스킬은 `.claude/skills/`에 있다. 스킬을 수정하면 `.agents/skills/`의 동일한 파일도 갱신하고 `python scripts/check_skills.py`로 확인한다.
- `.claude/settings.json`의 훅이 새로 쓴 한국어 문장을 검사하고, 작업을 마칠 때 `/deadfeed-korean-tone` 검토를 한 번 요청한다. 훅이 찾은 표현은 후보이므로 문맥에 맞으면 그대로 둔다.
