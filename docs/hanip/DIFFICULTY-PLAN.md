# 채널 쿵짝 · 난이도 체계 상세 구현 계획서

작성일: 2027-01-01  
기반 기획서: [DIFFICULTY-DESIGN.md](DIFFICULTY-DESIGN.md)  
준수 규칙: [hanip-rhythm](../../.agents/skills/hanip-rhythm/SKILL.md) · [hanip-look](../../.agents/skills/hanip-look/SKILL.md) · [WORKFLOW.md](../WORKFLOW.md)

---

## 0. 전체 로드맵 개요 (음원 무변경 vs 음원 재생성 분리)

리스크를 최소화하기 위해 **코드·엔진만으로 즉시 효과를 내는 Phase 1~3(음원 0% 수정)**을 먼저 완료·검증하고, **채보·음원 재생성이 필요한 Phase 4~5**를 독립 단계로 분리한다.

```mermaid
flowchart TD
    P0["Phase 0 · 기준선 확인<br/>전체 테스트 · 백업 호환 계약 고정"] --> P1["Phase 1 · 난이도 엔진 & UI<br/>difficulty.gd · Lv.1~5 · 태그 표시<br/>(음원 무변경)"]
    P1 --> P2["Phase 2 · 프로 PD 난이도 모드<br/>round.gd 프로파일 · records/backup 호환<br/>(음원 무변경)"]
    P2 --> P3["Phase 3 · 무한 앙코르 다층 에스컬레이션<br/>Wave 1~8+ 스킵/가이드OFF/엄격판정/회복<br/>(음원 무변경)"]
    P3 --> G1{"중간 검증 게이트<br/>check.sh + shot.gd 시각 점검"}
    G1 --> P4["Phase 4 · 채보 4막 리밸런싱 & 음원 재생성<br/>해금 계단 정렬 · 5~12구간 정체 해소<br/>sound.py / remix_sound.py / studio_sound.py"]
    P4 --> G2{"오디오 청음 게이트<br/>check_broadcast_audio.py + 사용자 직접 청음"}
    G2 --> P5["Phase 5 · 연속 본방 & 체리 특집 통합<br/>solo_patterns 피날레 보정 · 통합 난이도 편입"]
```

---

## Phase 0. 기준선 고정 & 사전 계약 점검

구현에 들어가기 전, 현재 작업 트리의 상태와 기존 테스트 통과 기준선을 확인한다.

- **실행 명령**:
  ```sh
  sh .agents/skills/hanip-rhythm/scripts/check.sh
  ```
- **사전 확인 항목**:
  1. `godot/game/round.gd`의 현행 상수(`EXACT=55`, `WINDOW=120`, `NEAR=180`)와 `solo_patterns`/`cherry` 분기 동작 확인.
  2. `godot/game/backup.gd`의 `hanip: 1`, `ROWS = 11` (구버전 8줄 호환) 계약 확인.
  3. `godot/tests/encore_studio_test.gd`와 `godot/tests/remix_test.gd`에서 하드코딩된 기대값(`total == 44`, `total == 45`, `encore_bars == 5*16+1`, `직장인 50%로 제작실 해금`) 목록화.

---

## Phase 1. 난이도 산출 엔진(`difficulty.gd`) & UI 표기 *(음원 무변경)*

### 1-1. 신규 모듈: `godot/game/difficulty.gd`
- **역할**: 모든 채보 JSON(`shows.json`, `remix.json`, `studio_*.json`, `solo_patterns`, `CHERRY`)을 읽어 7축 복합 점수(`0~100`), 등급(`1~5`), 한글 라벨(`입문/보통/도전/긴장/특집`), 핵심 리듬 태그(최대 2개)를 결정론적으로 계산한다.
- **핵심 API 명세**:
  ```gdscript
  class_name Difficulty
  extends RefCounted

  enum Tier { NORMAL, PRO }

  const NAMES := ["", "입문", "보통", "도전", "긴장", "특집"]

  # 채보 딕셔너리에서 {score: float, level: int, name: String, tags: PackedStringArray, metrics: Dictionary} 반환
  static func analyze(show: Dictionary, opts := {}) -> Dictionary
  # opts: {"solo": bool, "cherry": bool}
  # metrics: {bpm, total, avg_nps, peak_nps, offbeat_ratio, holds, max_burst, bursts, switches}

  # 난이도 모드별 판정 프로파일 반환
  static func profile(tier: Tier, encore_wave := 1) -> Dictionary
  # 반환: {"exact": int, "window": int, "near": int, "allow_guide": bool}
  ```
- **JSON 선택 필드**: 각 방송 JSON에 선택적으로 `"difficulty_offset": 0`(±5 이내 수동 미세 보정)만 허용하고, 기본 산출은 코드로 자동 계산해 채보 수정 시 난이도 괴리가 생기지 않게 한다.

### 1-2. UI 통합 (`hanip-look` 준수)
- **신규 경량 위젯**: `godot/game/ui/level_badge.gd` (Control)
  - 5칸 신호 바(`▮▮▮▯▯`, `INK`/`GOLD` 사용, 산호색 미사용) + `Lv.X · 태그` 한 줄 렌더.
  - 기준 너비 `420` 안에서 360×640 좁은 비율에서도 제목·별 3개와 절대 겹치지 않는 고정 높이(`22px`).
- **수정 파일**:
  - `godot/game/ui/menu_view.gd`: 홈 TV 글판의 별 3개 우측(또는 잠금 안내 우측)에 `LevelBadge` 배치. `cherry_view.gd` 상단에도 `Lv.4 · 제스처` 표시.
  - `godot/game/ui/settings_view.gd`: 제작실 방 목록(`desks_ui`) 보조 문구에 `Lv.X · 태그` 접두 표시.

### 1-3. 검증 & 완료 기준 (DoD)
- **신규 테스트**: `godot/tests/difficulty_test.gd`
  - 전 10곡 + `solo_patterns` + `CHERRY`에 대해 `analyze()`가 유한한 점수, `1..5` 레벨, 1~2개 태그를 반환하는지 검사.
  - `check.sh`에 `difficulty` 검사 추가(또는 `broadcast_test.gd` 연동).
- **시각 캡처 확인**:
  ```sh
  out="$(mktemp -d)"
  ./scripts/run-godot.command --audio-driver Dummy --script "$PWD/.agents/skills/hanip-look/scripts/shot.gd" -- "$out" 390x744,360x640,412x915 home:0 home:2 home:5
  ```
  - 360×640에서 제목·별 3개·난이도 배지 겹침/잘림 0건 확인.

---

## Phase 2. `생방송(기본)` / `프로 PD(엄격)` 난이도 모드 & 하위호환 저장 *(음원 무변경)*

### 2-1. 판정 프로파일 연결
- **수정 파일**:
  - `godot/game/session.gd`: `var tier := Difficulty.Tier.NORMAL` (호환 헬퍼 `func is_pro() -> bool`) 추가.
  - `godot/game/round.gd`:
    - `_init(show, automatic := false, rehearsal := -1, cherry_mode := false, solo := false, profile := {})` 확장 (기본값 `{}`이면 현행 `EXACT=55, WINDOW=120, NEAR=180` 100% 유지).
    - 인스턴스 필드 `exact_ms`, `window_ms`, `near_ms` 도입. `advance()`, `tap()`, `quiet()`, `timing_report()`, `RoundResult.at()`가 상수 대신 인스턴스 필드를 읽도록 통일.
    - `apply_profile(profile: Dictionary)` 메서드 추가 (Phase 3 무한 앙코르 Wave 6+에서 `rewind()`와 함께 판정창 갱신용).
    - **동적 상한 안전장치**: 인접 응답 노트 간격이 `220ms` 미만일 때만 `eff_window = mini(window_ms, int(gap * 0.48))` 적용 (110~128 BPM 기본 모드 테스트 경계 무손상).
  - `godot/game/clock_controller.gd`: `launch()` 시 `Difficulty.profile(game.session.tier, ...)`를 `Round.new(...)`에 전달.
  - `godot/game/ui/play_hud.gd`: `pro` 모드일 때 `dots = game.play.practice >= 0` (본방 `guide` 강제 OFF) + 좌상단 안전대에 작은 `PRO` 배지 표시.

### 2-2. 기록 & 백업 하위호환 저장
- **수정 파일**:
  - `godot/game/records.gd`:
    - `pro_unlocked() -> bool`: 정규 0~4, 리믹스, 제작실 중 아무 편이나 `best(id) >= ENDING (90)`이면 참.
    - `record(channel, play, pro := false)`:
      - `pro == false`: 기존 로직 100% 동일.
      - `pro == true`: 기본 기록도 갱신(더 높으면)하면서 추가로 `pro_rating`, `pro_exact`, `pro_crown` 저장.
  - `godot/game/backup.gd`:
    - 기존 `{"hanip": 1, "records": [...]}` 구조를 **100% 유지** (구버전 8줄·11줄 파일 모두 그대로 복원).
    - `pro` 기록이 하나라도 있을 때만 선택적 최상위 키 `"pro": [...]` 추가 (`PRO_FIELDS := ["pro_rating", "pro_exact", "pro_crown"]`).
    - `merge()`는 `"pro"` 키가 없으면 무시하고, 있으면 동일하게 전체 검증 후 최대값 병합.

### 2-3. UI 연결 (초보 원탭 가이드 포함)
- **수정 파일**:
  - `godot/game/ui/settings_view.gd`: `options_ui()`에 `[생방송 / 프로 PD]` 선택 UI 추가 (`pro_unlocked()` 미만이면 잠금 안내).
  - `godot/game/ui/result_view.gd`:
    - 기본 모드에서 `rating < Records.NEXT (50)` && `not game.guide` && `not game.offbeat`일 때 결과 한 줄에 `"박자 점 켜고 다시 하기 >"` 원탭 링크 제공 (누르면 `guide = true` 저장 후 즉시 재도전).
    - `PRO` 모드 완주 시 결과 제목 옆 `PRO` 배지 및 `PRO 왕관` 문구 표시.

### 2-4. 검증 & 완료 기준 (DoD)
- **테스트 추가**:
  - `difficulty_test.gd`: `PRO` 프로파일에서 `38ms` 정확 / `39ms` 빠름·늦음 / `85ms` 성공 / `86ms` 미스 경계 검증. `PRO` 모드에서 `guide=true` 설정이 있어도 본방 박자 점이 숨겨지는지 검증.
  - `records_test.gd`: 구버전 `hanip: 1` 백업(`"pro"` 없음) 복원 성공 + `"pro"` 포함 백업 내보내기·복원·위변조 차단 검증.
- **시각 캡처 확인**: `options`, `play:0:6500` (PRO 배지), `result:0` (50% 미만 원탭 제안 / PRO 완주) 3개 해상도 확인.

---

## Phase 3. 무한 앙코르 다층 에스컬레이션 *(음원 무변경)*

### 3-1. `encore_controller.gd` Wave 테이블화
- **수정 파일**: `godot/game/encore_controller.gd`
- **Wave 스펙 함수 추가**:
  ```gdscript
  # wave(1부터) -> {speed, start_bar, allow_guide, exact, window, near, banner, heal_rule}
  static func wave_spec(wave: int) -> Dictionary:
      var speed := minf(1.22, 1.0 + (wave - 1) * 0.06)
      var start_bar := 0 if wave == 1 else (2 if wave == 2 else 4)
      var allow_guide := wave < 3
      var strict_step := maxi(0, wave - 5) # Wave 6=1, 7=2, 8+=3
      var exact := maxi(44, 55 - strict_step * 4)
      var window := maxi(96, 120 - strict_step * 8)
      var near := mini(180, window + 60)
      return {
          "speed": speed,
          "start_bar": start_bar,
          "allow_guide": allow_guide,
          "exact": exact,
          "window": window,
          "near": near,
          "heal_rule": "always" if wave <= 5 else "nomiss",
      }
  ```
- **Wave 전환 흐름 (`next_encore_wave`)**:
  1. 현재 웨이브에서 실제 통과한 구간 수 `game.play.patterns.size() - wave_start_bar`를 `encore_bars`에 누적.
  2. 목숨 회복 판정: `wave <= 5`이면 돌파 시 `encore_lives = mini(3, encore_lives + 1)`, `wave >= 6`이면 `wave_mistakes == 0`일 때만 +1.
  3. `encore_wave += 1`, `spec = wave_spec(encore_wave)`, `wave_mistakes = 0`.
  4. `wave_start_bar = spec.start_bar`, `start_pos = roundi(game.play.bar_starts[wave_start_bar])`.
  5. `game.play.apply_profile(spec)` + `game.play.rewind(start_pos)`.
  6. `game.sound.set_speed(encore_speed)` → `game.clock.run_clock(start_pos, game.shift)` → `game.sound.start(start_pos)`.
  7. Wave 3+에서 `game.hud.beats.visible = false` 반영 + `game.effects.trigger_wave(...)`에 규칙 변화 태그(`"워밍업 생략"`, `"박자 점 OFF"`, `"엄격 판정 %d단계"`) 전달.
- **오프셋 정확도 보장**: `close_run()`에서 중도 탈락 시 `maxi(0, group - wave_start_bar)`로 현재 웨이브에서 실제 통과한 구간만 더한다.
- **일시정지 복귀 정합성**: `clock_controller.gd`의 `pause()`에서 `resume_at(ms)`가 `bar_starts[wave_start_bar]` 이전으로 가지 않도록 하한 클램프.

### 3-2. 검증 & 완료 기준 (DoD)
- **테스트 업데이트**: `godot/tests/encore_studio_test.gd`
  - Wave 1(16구간, 1.00x) → Wave 2(14구간, `bar_starts[2]` 시작, 1.06x, 목숨 회복) → Wave 3(12구간, `bar_starts[4]` 시작, 1.12x, 박자 점 OFF) → Wave 5(1.22x 상한) → Wave 6(`exact=51, window=112`, 노미스 시에만 회복) → Wave 8(`exact=44, window=96` 하한) 전수 검증.
  - 일시정지 후 복귀 시 `start_pos >= bar_starts[wave_start_bar]` 및 배속·판정 프로파일 유지 확인.
- **시크 정확도 검증**:
  ```sh
  ./scripts/run-godot.command --headless --script "$PWD/scripts/check_audio_sync.gd"
  ```

---

## Phase 4. 채보 4막 리밸런싱, 해금 계단 정비 & 음원 재생성 *(음원 변경 포함)*

> ⚠️ **중요 절차 ([hanip-rhythm](../../.agents/skills/hanip-rhythm/SKILL.md) 규칙 #4)**:  
> 채보(`shows.json`, `remix.json`, `studio_*.json`)를 바꾸면 반드시 **임시 폴더에 음원을 먼저 생성**해 파형·길이·300ms 정적·멜로디 개수를 자동 검증하고, **사용자가 직접 청음한 뒤** `godot/sound/`에 반영한다.

### 4-1. 작업 순서
1. **해금 선행 조건 정렬 (`godot/game/show_catalog.gd`)**:
   - `prerequisite(FIRST_DESK)`를 `Track.OFFICE → Track.MOCHI`로 변경(홀드 학습 후 제작실 해금).
   - `menu_view.gd`, `settings_view.gd`, `result_view.gd`의 안내 문구(`"직장인 편 50%"` → `"찹쌀떡 편 50%"`) 일괄 갱신.
2. **채보 4막 리밸런싱 (30마디 = 120박 불변)**:
   - `godot/game/shows.json`: 푸딩(5~12구간 복붙 제거 + Lv.1 진입 완화), 직장인(Lv.2 보강), 찹쌀떡(Lv.3 교량 — 홀드+탭·엇박 추가), 펭귄(5~8 vs 9~12 분리), 김밥(9~12 `0126` 3연속 해소 + 15구간 `!0123` 피크 이동).
   - `godot/game/remix.json`: 엇박·홀드·교차 응답 보강해 `Lv.5` 최종 보스 위상 확보.
   - `godot/game/studio_show.json`, `caption_show.json`, `cutin_show.json`, `studio_remix.json`: 저장 ID(7~10)는 유지하되 BPM과 패턴 밀도를 오름차순(`음향 116 → 자막 120 → 컷인 122 → 대소동 126` 또는 기획 확정안)으로 정렬.
   - **검증 스크립트 실행**: `Difficulty.analyze()`로 모든 트랙의 점수가 단조 계단(`Lv.1 → Lv.2 → Lv.3 → Lv.4 → Lv.4+ → Lv.5`)을 형성하는지 수치 확인.
3. **임시 폴더 음원 생성 & 자동 검증**:
   ```sh
   tmp_snd="$(mktemp -d)"
   python3 scripts/sound.py "$tmp_snd"
   python3 scripts/remix_sound.py "$tmp_snd"
   python3 scripts/studio_sound.py "$tmp_snd"
   ```
   - `tmp_snd`와 기존 `godot/sound/`의 파일 수, 길이, `tune*.json` 노트 개수 비교.
   - 반영 후 재임포트 및 오디오 계약 검증:
     ```sh
     ./scripts/run-godot.command --headless --import
     python3 scripts/check_broadcast_audio.py
     ./scripts/run-godot.command --headless --script "$PWD/scripts/check_audio_sync.gd"
     ```
   - *(참고)* `remix_test.gd`의 `show5.mp3` 길이 검사 등 구버전 MP3 참조가 새 BPM과 충돌하는지 사전 확인하고 Vorbis(`.ogg`) 기준으로 정리.
4. **사람 청음 게이트**:
   - AI는 음색·그루브를 판단할 수 없으므로, 변경된 트랙들의 미리듣기 묶음 또는 개별 `.ogg`를 사용자에게 전달해 청음 승인을 받는다.
5. **테스트 & 문서 동기화**:
   - `godot/tests/sound_test.gd`, `remix_test.gd`, `encore_studio_test.gd`, `broadcast_test.gd` 기대 노트 수·해금 조건 갱신.
   - `docs/hanip/DESIGN.md`(방송별 판정 수·첫 입력·마지막 입력 표) 및 `docs/ARCHITECTURE.md` 동기화.

---

## Phase 5. 연속 플레이(`solo_patterns`) & `CHERRY` 특집 통합

현재 작업 트리에서 진행 중인 두 확장 모드를 통합 난이도 체계에 깔끔히 합류시킨다.

1. **푸딩 연속판(`solo_patterns`) 피날레 보정**:
   - `13~16구간`을 `!2 !2 !2 !2` → `!2 !02 !02 !2`로 2타 보강해 `Lv.1` 입문 난이도를 지키면서도 결말 가속 체감 확보 (`sound.py`의 `solo_pudding` 재생성).
2. **적응형 가림(DDA) 난이도 규칙 명문화**:
   - `BEAT-GUIDE.md`의 2마디 무실수 → 가림 / 1실수 → 즉시 복귀 상태 머신이 **`프로 PD` 모드에서는 가림이 해제되지 않도록** 하거나 기본 모드 전용으로 명확히 분기.
3. **체리 특집(`CHERRY`) 난이도 표기 및 기록 연동 여부 결정**:
   - `cherry_view.gd`에 `Lv.4 · 제스처` 배지 노출.
   - 5종 제스처 구간별 난이도 곡선(`LR → FF → SSF → LRSF → ... → TTTSF → ... → TTTRL → TTF`)이 `기 → 승 → 전 → 결`과 맞는지 `difficulty.gd`로 함께 검증.

---

## 변경 파일 영향 매트릭스

| 파일 | Ph 1 | Ph 2 | Ph 3 | Ph 4 | Ph 5 | 비고 |
| --- | :---: | :---: | :---: | :---: | :---: | --- |
| `godot/game/difficulty.gd` *(신규)* | ● | ● | ● | | ● | 난이도 산출·프로파일 단일 진실 원천 |
| `godot/game/ui/level_badge.gd` *(신규)* | ● | | | | ● | 5칸 신호 바 + Lv·태그 위젯 |
| `godot/game/round.gd` | | ● | ● | | | `exact_ms/window_ms/near_ms` 프로파일 + 동적 상한 |
| `godot/game/session.gd` | | ● | | | | `tier` (NORMAL / PRO) |
| `godot/game/clock_controller.gd` | | ● | ● | | | 프로파일 전달 + 앙코르 복귀 하한 |
| `godot/game/encore_controller.gd` | | | ● | | | `wave_spec()` 다층 에스컬레이션 |
| `godot/game/records.gd` · `backup.gd` | | ● | | | | `pro_*` 하위호환 저장·백업 |
| `godot/game/show_catalog.gd` | | | | ● | | 제작실 해금 선행(`MOCHI`) |
| `godot/game/ui/menu_view.gd` · `settings_view.gd` | ● | ● | | ● | | 배지 · 프로 PD 토글 · 문구 |
| `godot/game/ui/play_hud.gd` · `result_view.gd` · `effects.gd` | | ● | ● | | | PRO 배지 · 가이드 원탭 제안 · 앙코르 배너 |
| `godot/game/shows.json` · `remix.json` · `studio_*.json` | | | | ● | ● | 4막 채보 리밸런싱 |
| `godot/sound/show*.ogg` · `tune*.json` · `menu*.wav` | | | | ● | ● | 임시 폴더 비교 + 청음 후 반영 |
| `godot/tests/difficulty_test.gd` *(신규)* + 기존 테스트 | ● | ● | ● | ● | ● | 전 단계 `check.sh` 0 실패 유지 |

---

## 구현 전 사용자 확인 필요 사항 (결정 체크리스트)

아래 3가지만 확정되면 **Phase 1 → Phase 2 → Phase 3**를 바로 연속 구현할 수 있다.

1. **제작실 해금 시점 & 순서**:
   - **안 A (권장)**: `찹쌀떡 50%` 이후 해금 + 저장 ID 유지한 채 BPM만 오름차순 재조정 (`음향 116 → 자막 120 → 컷인 122 → 대소동 126`).
   - **안 B**: 현행 `직장인 50%` 해금 유지 + 음향실만 `Lv.2~3` 입문 홀드로 낮춤.
2. **프로 PD 모드 수치 & 해금 조건**:
   - 제안: `EXACT ±38ms / WINDOW ±85ms / 박자 점 강제 OFF`, 아무 편 별 3개(90%) 달성 시 해금.
   - 더 매운맛(`±33ms / ±75ms`)이나 `1.1x 배속` 병행을 원하시는지?
3. **착수 범위**:
   - **1차 스프린트**: Phase 1~3 (음원 무변경 — 난이도 배지 + 프로 PD 모드 + 무한 앙코르 다층 에스컬레이션) 먼저 구현·시각 검증 후,
   - **2차 스프린트**: Phase 4~5 (채보 리밸런싱 + 음원 재생성 + 청음) 진행할지 여부.
