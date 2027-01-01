# 야구 생중계 3차: 남은 직장인을 타자로 (Claude → Codex)

사용자가 게임에 남은 안경 쓴 직장인을 모두 야구 타자로 바꾸기로 했다. BRIEF.md의 규칙을 그대로 지킨다. 결과는 `assets/poses/studies/baseball/`에 새 파일로만 저장한다. `godot/`, `scripts/`, 문서는 고치지 않는다. 커밋과 빌드도 하지 않는다.

아래 여섯 장은 **원래 그림을 참고 이미지로 넣고 그대로 다시 그리되, 안경 쓴 직장인만 합격한 `batter.png`의 타자로 바꾼다.** 빨간 헬멧, 빨간 소매의 크림색 유니폼, 짙은 갈색 머리, 안경 없음. 다른 인물, 배경, 구도, 색, 빛은 원본과 같아야 한다. 정사각 1024×1024, 불투명, 여백과 테두리 없이 꽉 찬 장면. 글자와 로고는 넣지 않는다.

| 저장할 파일 | 원본 (칸은 왼쪽 위부터 1번, 칸 512×512) | 타자의 모습 |
| --- | --- | --- |
| `group_ending.png` | `godot/art/endings.png` 6번 칸 | 트로피 옆에서 주먹을 번쩍 든다 |
| `photo3.png` | `godot/art/achievements1.png` 3번 칸 | 복도에서 김밥 쟁반을 들고 함께 뛴다 |
| `photo7.png` | `godot/art/achievements2.png` 1번 칸 | 땀 흘리며 방망이를 쥔다 |
| `photo10.png` | `godot/art/achievements2.png` 4번 칸 | 오른쪽에서 환호한다 |
| `photo21.png` | `godot/art/achievements4.png` 3번 칸 | 헬멧 위에 왕관을 쓰고 주먹을 든다 |
| `photo_ex.png` | `godot/art/achievements_ex.png` 전체 | 어깨동무하고 걷는다. 방망이를 어깨에 멘다 |

작은 칸에서 90px로 보여도 알아볼 수 있어야 한다. 칸 가장자리 3px은 잘리니 중요한 부분을 두지 않는다. 저장 전에 손가락, 방망이, 얼굴과 등장인물 수를 원본과 나란히 놓고 확인한다.

`PROMPTS.md` 끝에 프롬프트를 덧붙이고, 모두 끝나면 `DONE3.md`를 만든다.
