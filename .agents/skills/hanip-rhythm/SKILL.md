---
name: hanip-rhythm
description: 채널 쿵짝의 박자, 판정, 소리, 저장을 고치거나 검토할 때 지킬 규칙과 전체 검사 방법. round.gd, sound.gd, main.gd의 시계, tempo.gd, tuner.gd, shows.json, sound.py를 만지거나 "박자가 안 맞아", "판정이 이상해", "소리", "싱크", "진동", "타격감", "테스트 돌려" 같은 요청을 받으면 사용한다. Use before changing timing, judgement, audio sync, haptics or hit feedback in this Godot rhythm game.
---

# 채널 쿵짝 박자와 소리

자세한 구조는 `docs/ARCHITECTURE.md`, 명령은 `docs/WORKFLOW.md`에 있다. 고칠 부분의 절만 찾아 읽는다. 이 문서와 코드가 다르면 코드를 믿고 이 문서를 고친다.

## 깨면 안 되는 것

1. **플레이 시계는 하나다.** `main.gd`의 `run_clock`이 기준을 잡고 그림, 판정, 놓침, 결말이 모두 `elapsed()`를 읽는다. 두 번째 시계, `delta` 누적, `Timer`로 박자를 재지 않는다.
2. **보정값은 `run_clock` 한 곳에서만 더한다.** 판정 범위나 `shows.json`의 시각을 옮겨 지연을 맞추지 않는다.
3. **판정은 `round.gd`에서만 정한다.** `sound.gd`, `stage.gd`, `effects.gd`는 결과를 받기만 한다. 연출만 고쳤다면 같은 입력의 점수가 전과 같아야 한다.
4. **시범과 음원은 같은 박자표를 쓴다.** `shows.json`의 박자를 바꾸면 `python3 scripts/sound.py`로 음원도 다시 만든다. 이 명령은 `godot/sound/`를 덮어쓰므로 먼저 다른 폴더를 인자로 주고 비교한다.
5. **`mochi-sound.cjs`와 `godot-assets.cjs`는 실행하지 않는다.** 새 소리와 그림을 옛것으로 덮어쓴다.
6. **사용자 기록을 건드리지 않는다.** 시험할 때는 `user://broadcast-v1.cfg`와 `user://motion.cfg` 대신 임시 파일을 쓴다.

## 다른 스킬의 조언을 이 게임에 맞추기

일반 게임용 조언 중 아래는 그대로 따르면 박자가 깨진다.

| 흔한 조언 | 여기서는 |
| --- | --- |
| 타격 순간 `Engine.time_scale`을 낮춰 멈칫하게 한다 | 쓰지 않는다. 소리는 느려지지 않아 그림과 어긋난다. 멈칫하는 느낌은 그 그림의 자세를 잠깐 붙잡아 만든다. |
| 곡 시각은 반드시 `get_playback_position()`으로 구한다 | 메뉴 음악은 그렇게 한다. 본방은 믹싱과 출력 지연을 더한 단조 시계를 쓴다. 둘 다 Godot 공식 문서의 방법이므로 바꾸지 않는다. |
| 타격음 높이를 무작위로 흔든다 | 맞힌 소리가 멜로디의 음을 채운다. 음높이는 `tune.json`이 정한다. |
| 화면을 흔든다 | 박자를 읽는 숟가락과 손이 흔들리면 안 된다. 관객이나 배경 쪽에서만 작게 쓴다. |
| 진동을 넣는다 | 아직 없는 기능이다. 넣는다면 판정 결과를 받는 쪽에서 한 번만 울리고, 끄는 설정을 두고, 진동 없이도 알 수 있게 한다. |

움직임을 더하면 "동작 줄이기"에서 어떻게 보일지도 함께 정한다. 박자를 알리는 앞쪽 동작은 줄이기에서도 남긴다.

## 검사

저장소 루트에서 실행한다. 모든 Godot 검사와 웹 검사를 동시에 돌리고, 종료 코드가 0이어도 `SCRIPT ERROR`가 있으면 실패로 센다.

```sh
sh .agents/skills/hanip-rhythm/scripts/check.sh            # 전부
sh .agents/skills/hanip-rhythm/scripts/check.sh sound tempo # 고른 것만
```

`godot`은 PATH에 없다. 다른 스킬의 `godot ...` 명령은 `./scripts/run-godot.command ...`로 바꾸고 `--path`는 뺀다. 이 스크립트가 붙인다.

시간에 민감한 검사가 하나만 실패하면 그 검사만 따로 다시 돌린다. 혼자서도 실패하면 실제 문제다.

## 보고할 때

- 통과한 개수와 실패한 줄을 그대로 전한다.
- **AI는 소리를 듣지 못한다.** 음색이 좋은지, 기계음 같은지는 판단하지 않는다. 측정한 값만 말하고 사용자에게 들어 달라고 한다.
- 실제 휴대폰과 블루투스 이어폰에서 재지 않았다면 그렇다고 적는다. 맥에서 맞았다고 휴대폰에서도 맞는다고 하지 않는다.
- APK나 iOS 빌드, 커밋은 사용자가 말할 때만 한다.
