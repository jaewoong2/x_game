# 채널 쿵짝 코드·아키텍처·성능 심층 검토 및 피드백

작성일: 2026년 12월 31일  
검토 범위: `godot/game/*.gd` 전수(36개 파일, 6,135줄), `godot/game/*.gdshader`, `godot/project.godot`, `godot/export_presets.cfg`, `godot/art/**/*.png` 및 `.import` 메타데이터(43장 전수), `godot/sound/` 및 `.import`(71개), `godot/tests/*.gd`(10개 스위트) 정적 분석 및 헤드리스 실행 결과  
검토 목적: **"Codex / Claude로 전체 아키텍처와 코드를 최적화하면 100배 좋아진다"**는 주장에 대해, 추측이 아닌 **실측 수치와 코드 근거**로 진짜 개선 폭이 큰 영역·숨은 위험·오버엔지니어링 함정을 가려내고 실행 로드맵을 제시한다.

---

## 1. 핵심 결론 (TL;DR)

> **"‘100배 좋아진다’는 표현은 마케팅성 과장이다. 하지만 코드를 끝까지 파보면, 첫인상보다 훨씬 큰 ‘모바일 VRAM 202.6 MB 기동 폭탄’, ‘초당 1,300회 힙 할당’, ‘플레이 중 200ms 히치 유발 CPU 이미지 변환’, ‘개루프 시계 + MP3 시크 오차’, ‘`main.gd` 1,771줄 God Object’가 실제로 존재한다. 전면 재작성은 테스트와 0.1ms 싱크를 망가뜨리는 최악의 선택이지만, 정밀 타격형 리팩토링(Phase 1~2)만 해도 모바일 안정성·메모리·유지보수성이 3~6배 실질적으로 좋아진다."**

### 실측 기반 개선 기대치 요약

| 항목 | 현재 실측 상태 | 리팩토링 후 목표 | 실질 개선 폭 | 비고 |
| :--- | :--- | :--- | :---: | :--- |
| **앱 기동 시점 VRAM** | **202.6 MB** (28장, 전부 비압축 RGBA8 `compress/mode=0`) | **~30~40 MB** (ETC2/ASTC `mode=2` + 아이콘 시트 축소 + 지연 로드) | **5~6배 절감** | 구형 iOS Jetsam / 4GB Android OOM 직결 |
| **플레이 중 프레임당 객체 할당** | **초당 750~1,300+ `StyleBox.new()`** + `notes.filter` 람다/배열 매 프레임 생성 | **0회 / 프레임** (캐시·재사용 + 커서 탐색) | **할당 99% 제거** | 저사양 폰 프레임 지터·GC 스파이크 제거 |
| **컷인실 첫 흑백 컷 히치** | **50~200ms 동기 스파이크** (`get_image() → decompress → LA8 → mipmap`) + VRAM 18MB 추가 영구 점유 | **0ms** (셰이더 처리, 추가 VRAM 0MB) | **히치 완전 제거** | 리듬게임 플레이 중 끊김 1순위 위험 |
| **오디오 싱크 & 입력 지연** | 개루프 `get_ticks_usec()` + MP3(26ms 프레임) 시크 + 입력 배칭 기본값 | Soft-PLL 드리프트 보정 + OGG 샘플 단위 시크 + `agile_event_flushing` | **실기기 안정성 대폭 상승** | 데스크톱에서는 안 보이지만 모바일에서 체감 |
| **중심 파일 크기 (`main.gd`)** | **1,771줄** (전체의 29%, 100+ 함수, 9개 책임) | **350~450줄** (얇은 Facade + 도메인/뷰 분리) | **4~5배 슬림화** | 테스트 호환 유지하면서 수정 안전성 확보 |
| **신규 방송 추가 시 수정 파일** | **10개+ 파일**에 흩어진 매직 넘버(`5, 6, 7~10`) 수동 수정 | **1개 카탈로그**(`ShowCatalog`) 선언 추가 | **수정 범위 1/10** | `album.gd` 누락 같은 버그 구조적 차단 |

---

## 2. 절대 망가뜨리면 안 되는 현재 코드의 강점 (Preserve List)

외부 AI에게 작업을 맡길 때 **절대 훼손해서는 안 되는 설계 자산**이다.

1. **노드 비의존 순수 판정 엔진 ([`round.gd`](../../godot/game/round.gd))**
   - `RefCounted` 순수 로직으로 `advance()` / `tap()` / `cancel()`이 결정론적 이벤트 배열을 반환하고 [`sound.gd`](../../godot/game/sound.gd#L230-L243)가 `hear(events)`로 소비한다.
   - 이 분리 덕분에 헤드리스 테스트 10개 스위트가 빠르게 실행된다.
2. **커스텀 `_draw()` 기반 결정론적 무대 렌더링 ([`stage.gd`](../../godot/game/stage.gd), [`cast.gd`](../../godot/game/cast.gd))**
   - 수백 개 노드를 만들고 지우는 대신 `t(ms)` 함수로 장면을 그려, 되감기(`rewind`)·구간 연습·미리보기(`preview`)가 어긋나지 않는다.
3. **상용 수준의 세이브/백업 방어 로직 ([`records.gd`](../../godot/game/records.gd#L58-L81), [`backup.gd`](../../godot/game/backup.gd))**
   - 임시 파일 쓰기 → 내용 재검증 → 원자적 `rename_absolute`, 손상 파일 타임스탬프 백업, JSON 전수 검증 후 최댓값 병합.
4. **이미 잘 잡혀 있는 Export 필터와 WAV 압축**
   - [`export_presets.cfg`](../../godot/export_presets.cfg#L7)가 구버전 미사용 아트(`hand/*`, `show*.png`, `tv/title.png`, `tv/knob.png` 등)를 이미 Export에서 제외하고 있으며, WAV 파일들도 Godot 4 QOA(`compress/mode=2`)로 임포트되어 있다.
   - 변수 단위 타입 선언율도 **93.5%(1,144/1,223)**로 높은 편이다(단, 아래 P1-5의 함수 반환 타입과 핵심 `Dictionary` 모델은 예외).

---

## 3. P0 — 지금 당장 잡아야 할 성능·메모리·지터·싱크 병목 7가지

### P0-1. 앱 기동 시점 비압축 VRAM 202.6 MB 폭탄 (모바일 OOM / 콜드 스타트 주범)
- **실측 근거**:
  - [`project.godot`](../../godot/project.godot#L26)에 `textures/vram_compression/import_etc2_astc=true`를 켜 놓았지만, **`godot/art/`의 PNG 43장 중 43장 전부(100%) `.import` 설정이 `compress/mode=0` (Lossless = GPU에 비압축 32비트 RGBA8 업로드)**로 되어 있다.
  - 게다가 `main.gd` → `stage.gd` → `cast.gd._init()` → `studio_cast.gd._init()` → `air_button`/`goals`/`rewards`/`cutin`/`caption_desk`/`cutin_desk`/`title_stage`/`title_logo`가 `const preload()`와 `_init()`으로 **타이틀 첫 프레임이 뜨기도 전에 28장 = 비압축 202.6 MB VRAM을 한꺼번에 GPU에 올린다.**
  - 특히 과대 해상도 낭비가 심각하다:
    - [`icons.png`](../../godot/art/tv/icons.png) (32×32 단색 아이콘 4개): **1536×1024 + mipmap = 8.0 MB VRAM**
    - [`icons2.png`](../../godot/art/tv/icons2.png) (32×32 공유 아이콘 **단 1개**): **1536×1024 + mipmap = 8.0 MB VRAM** → 아이콘 5개에 **16 MB VRAM** 낭비!
    - `poses/*.png` 11장 (`office`, `penguin`, `mochi`, `gimbap`, `rice`, `props`, `stamp`, `lever`, `buzzer`, `console`, `keycaps`): 각 **8.0 MB × 11 = 88 MB**를 첫 방송 진입도 전에 전부 기동 로드.
    - `tv.png` **10.5 MB**, `title_studio.png` **8.0 MB**, `logo.png` **8.0 MB**, `rewards.png` **8.0 MB**, `chef_cues.png` **8.0 MB**, `rabbit_cues.png` **8.0 MB**.
    - 여기에 플레이 중 `set1~4.png`(+24 MB)와 `cutin_desk.gd`의 런타임 흑백 사본(+18 MB)까지 쌓이면 2D 세로 리듬게임 하나가 **VRAM만 240 MB 이상** 먹는다.
- **해결책**:
  1. 모든 대형 텍스처를 `compress/mode=2` (**VRAM Compressed — ETC2/ASTC**)로 재임포트 → **VRAM 4~6배 즉시 절감(202MB → ~35~45MB)**. (단, 얇은 선화 아티팩트가 보이는 소수 UI만 선택적으로 High Quality 또는 Lossless 유지.)
  2. `icons.png` + `icons2.png`를 **256×256 아틀라스 1장(~0.25 MB)**으로 합친다. (16 MB → 0.25 MB, **64배 절감**.)
  3. `Cast._init()`과 `StudioCast._init()`에서 모든 방송/제작실 원화를 기동 시 전부 올리지 않고 **현재 방송 + 다음/리믹스 필요 시 로드(지연 로드 + 캐시 정책)**로 전환한다.

### P0-2. 컷인실 플레이 한복판의 동기 GPU→CPU 텍스처 다운로드 및 흑백 변환 (50~200ms 히치)
- **근거**: [`cutin_desk.gd`](../../godot/game/cutin_desk.gd#L60-L74) `still()`
  ```gdscript
  var image: Image = cast.poses[name].tex.get_image()
  if image and not image.is_empty():
      if image.is_compressed():
          image.decompress()
      image.clear_mipmaps()
      image.convert(Image.FORMAT_LA8)
      image.generate_mipmaps()
      tex = ImageTexture.create_from_image(image)
  cast.poses[key] = {"tex":tex, ...}
  ```
- **문제**: 컷인실 플레이 중 첫 흑백 컷이 나오는 프레임에서 **1536×1024 대형 텍스처를 GPU→CPU 동기 다운로드 → 압축 해제 → LA8 변환 → 밉맵 재생성 → GPU 재업로드**를 수행한다.
  - 모바일 OpenGL ES(GL Compatibility)에서 GPU 파이프라인 스톨을 유발해 **50~200ms 멈춤(히치)**을 일으킨다.
  - 생성된 흑백 사본 3장을 `cast.poses`에 영구 등록해 해제하지 않는다.
- **해결책**: 이미 프로젝트에 [`drain.gdshader`](../../godot/game/drain.gdshader)가 있다. 흑백 렌더링용 경량 `CanvasItem` 셰이더(`uniform float desaturate`)로 처리하면 **히치 0ms + 추가 VRAM 0MB**로 끝난다.

### P0-3. `_draw()` 내부의 매 프레임 `StyleBox` / `RandomNumberGenerator` 객체 폭주
- **근거**:
  - [`effects.gd`](../../godot/game/effects.gd#L361-L374) `pill_box()`가 매 호출마다 `StyleBoxFlat.new()` 생성 → 피버 상태에서 `draw_fever_gauge()`([L411-L505](../../godot/game/effects.gd#L411-L505))가 **프레임당 12~16회** + 파동 `rings` 호출 = **60fps 기준 초당 750~1,000개 힙 할당**.
  - [`studio_cast.gd`](../../godot/game/studio_cast.gd#L240-L247) `frame()`이 매 프레임 `StyleBoxTexture.new()` 2회, [`studio_cast.gd`](../../godot/game/studio_cast.gd#L288-L294) `box()`가 VU 미터(16칸) + 모니터 + 말풍선 + 배지로 **프레임당 20회+ `StyleBoxFlat.new()`** = **초당 1,300개+ 객체 할당**.
  - [`graph.gd`](../../godot/game/graph.gd#L49) `_draw()`에서도 매번 `StyleBoxFlat.new()`.
  - [`static.gd`](../../godot/game/static.gd#L16-L21) `_draw()`가 매 프레임 `RandomNumberGenerator.new()` + **`draw_rect()` 260회** 호출, [`confetti.gd`](../../godot/game/confetti.gd#L16)도 매 프레임 `RandomNumberGenerator.new()`.
- **해결책**:
  - `effects.gd` / `studio_cast.gd` / `graph.gd`에 재사용 `StyleBoxFlat` 1~2개와 `StyleBoxTexture` 2개를 인스턴스 필드로 캐시하고 값만 갱신한다(또는 VU 미터는 `draw_rect`로 대체).
  - `static.gd`는 260개 `draw_rect` 루프 대신 작은 노이즈 셰이더 1장으로 그리면 드로우 커맨드 260개 → 1개로 줄어든다.

### P0-4. 매 프레임 전체 `notes` 선형 스캔 + 람다/배열 반복 할당 + `group_of` 중복 탐색
- **근거**:
  - [`main.gd`](../../godot/game/main.gd#L946-L950) `update_play(ms)`가 매 프레임 [`round.gd`](../../godot/game/round.gd#L330-L379) `play.result(ms)`를 호출.
    - `result(ms)`는 매 프레임 `penalties.filter(func(at): return at <= t)`로 새 배열+클로저를 만들고 전체 `notes`(100~160개)를 처음부터 끝까지 재집계한다.
  - 같은 프레임 안에서 `notes`를 또 전체 스캔하는 곳:
    - [`cast.gd`](../../godot/game/cast.gd#L96) `cue_at()`, [`cast.gd`](../../godot/game/cast.gd#L127) `motion()`(+ `cuts` 배열 매 프레임 할당)
    - [`stage.gd`](../../godot/game/stage.gd#L160) `pose()` (쌍둥이 푸딩 구간은 좌·우 2회)
    - [`main.gd`](../../godot/game/main.gd#L1157) `judgment()`
    - [`studio_cast.gd`](../../godot/game/studio_cast.gd#L216-L234) `beat_notes()`(`notes.filter(...)`)와 `just_lost()`(`notes.any(...)`) — 한 프레임에 `grey()`·`monitor()`·`desk()`가 `beat_notes()`를 **최대 3회 중복 호출**!
  - [`round.gd`](../../godot/game/round.gd#L122) `group_of(ms)`도 `is_responding()`, `local_ms()`, `channel_of()`, `active_channel()`, `cast.draw()`, `studio_cast.draw()`, `update_cues()` 등에서 **프레임당 10회 이상 중복 선형 탐색**된다.
- **해결책**:
  - `Round`에 dirty 플래그 기반 `result()` 캐시(판정/되감기 시에만 갱신)와 프레임 시작 시 1회 계산하는 `FrameContext` (`ms`, `group`, `local_ms`, `is_responding`, `active_channel`, `bar_notes`) 도입.
  - `motion()`/`cue_at()`/`pose()`는 `play.next` 기준 전후 활성 윈도우만 순회($O(N) \to O(1)$).

### P0-5. 리듬게임 코어의 모바일 실기기 싱크·입력 맹점 3가지
데스크톱에서는 0.2ms로 통과하지만 **실제 Android/iOS 휴대폰에서 어긋날 수 있는 구조적 맹점**이다.

1. **개루프(Open-Loop) 단조 시계 — 오디오 언더런/드리프트 재동기화 부재**
   - [`main.gd`](../../godot/game/main.gd#L792-L799)의 `elapsed()`는 시작 시점 `start_us`만 잡은 뒤 끝날 때까지 `Time.get_ticks_usec()`만 읽는다.
   - 반면 [`sound.gd`](../../godot/game/sound.gd#L167) `menu_ms()`는 이미 Godot 공식 오디오 동기화 식(`get_playback_position() + get_time_since_last_mix() - get_output_latency()`)을 쓰고 있다.
   - 저사양 Android에서 오디오 버퍼 언더런이 한 번만 나도(20~40ms 밀림), 또는 무한 앙코르를 3~5분 이어서 칠 때 하드웨어 클럭과 `get_ticks_usec()`가 벌어지면 **일시정지 전까지 영구적으로 박자가 밀린다.**
   - **해결책**: 프레임당 부드러움은 단조 시계로 유지하되, 실제 오디오 재생 위치와의 편차가 지속적으로 ±12~15ms 이상 벌어지면 천천히 수렴시키는 **Soft-PLL 보정(또는 실기기 드리프트 텔레메트리)**을 추가한다.
2. **MP3 시크 경계 오차 (`show0~9.mp3`)**
   - 구간 연습, 일시정지 후 시범 복귀, 앙코르 웨이브 루프에서 `music.play(start_ms / 1000.0)`를 호출할 때 MP3는 1152샘플(**26.12ms**) 프레임 단위로 시크가 스냅될 수 있다.
   - **해결책**: 본방 음원을 **Ogg Vorbis (`.ogg`)**로 전환하면 샘플 단위 정확한 시크가 보장된다. (`menu*.wav` 6개 = 13.67MB도 루프 정밀도 테스트 통과 전제로 Ogg 전환 검토 시 앱 용량 수 MB 추가 절감.)
3. **모바일 터치 입력 배칭 양자화 & 상단 버튼 떼기 누수**
   - [`project.godot`](../../godot/project.godot)에 `input_devices/buffering/agile_event_flushing=true`가 꺼져 있어 60Hz 기기에서 터치 이벤트가 최대 16.6ms 단위로 묶여 들어올 수 있다.
   - [`main.gd`](../../godot/game/main.gd#L1190-L1194)에서 상단 `sound`/`pause` 버튼 영역을 `event.pressed`일 때만 차단하고, **손가락을 뗄 때(`not event.pressed`)는 `press(elapsed(), id, true)`로 그대로 흘려보낸다.** (멀티터치 상태 꼬임 예방 차원에서 버튼에서 시작한 터치 ID를 추적해 떼기까지 무시해야 깔끔하다.)
   - [`sound.gd`](../../godot/game/sound.gd#L54) `fx.stream.polyphony = 16` — 1타에 최대 4보이스(`hit`+`note`+`shine`+`hold`)를 쓰므로 128 BPM 연타/앙코르 가속 시 24~32로 여유를 두는 편이 안전하다.

### P0-6. `TitleStage`의 `Stage` 상속 중복 생성 + 풀스크린 셰이더 분기
- **근거**:
  - [`title_stage.gd`](../../godot/game/title_stage.gd#L1)가 `extends "res://game/stage.gd"`로 상속받아, 타이틀 화면에 들어갈 때마다([`main.gd`](../../godot/game/main.gd#L315) `TitleStage.new()`) **`Cast` + `StudioCast` + `CaptionDesk`/`CutinDesk`/`SecretDesk` + JSON 3개 파싱을 통째로 중복 생성**하고 홈으로 가면 버린다.
  - [`title_shadow.gdshader`](../../godot/game/title_shadow.gdshader#L4-L7)는 `TitleStage` 전체 노드에 붙어 배경·요리사·푸딩 모든 픽셀에서 `if (textureSize(TEXTURE, 0).x == 1536 && ...)` 분기를 돌린다. `props.png` 해상도가 바뀌거나 압축 설정이 바뀌면 그림자 색이 조용히 깨진다.
- **해결책**: `TitleStage`는 `Control`을 직접 상속하고 주방 그리기 헬퍼만 공유한다. 그림자 보정은 셰이더 분기 대신 `props.png` 영역 분리 또는 어두운 타원 `draw_circle` 1줄로 대체한다.

### P0-7. 오디오 버스 레이아웃 부재 (`AudioServer` 버스 0 하드코딩)
- **근거**: [`sound.gd`](../../godot/game/sound.gd#L66-L69) `_ready()`가 코드로 버스 `0`(Master)에 `AudioEffectHardLimiter`를 붙이고, [`main.gd`](../../godot/game/main.gd#L429) `mute()`도 버스 `0`을 음소거한다. `default_bus_layout.tres`가 없다.
- **문제**: BGM / SFX / Voice 버스가 분리되어 있지 않아 ① 유저가 추후 "배경음만 줄이고 타격음 키우기"를 할 수 없고, ② 보이스 대사(`간다!`, `방송사고!`)가 나올 때 BGM을 살짝 눌러주는 사이드체인/덕킹도 불가능하다.

---

## 4. P1 — 아키텍처 부채 & 실제 코드/테스트에서 확인된 결함 6가지

### P1-1. `main.gd` God Object (1,771줄, 100+ 함수, 9개 책임) + 강결합 실측
[`main.gd`](../../godot/game/main.gd) 하나에 ① 앱 생명주기·안전영역 스케일링, ② 14개 문자열 화면 상태 머신(`mode`), ③ UI 위젯 팩토리 + 12개 화면 빌더, ④ 입력 라우팅, ⑤ 오디오 시계·카운트다운, ⑥ 보이스 스케줄러, ⑦ 무한 앙코르 상태 기계, ⑧ 플레이 HUD·판정 자막, ⑨ 종료/해금/알림 문구 결정이 모두 섞여 있다.

더 중요한 사실은 **주변 스크립트와 테스트가 `main.gd` 내부 구현에 깊게 박혀 있다는 점**이다:
- **주변 모듈의 역침투**:
  - [`tuner.gd`](../../godot/game/tuner.gd#L60): `game.start_us += (next-value)*1000` (남의 시계 내부 변수를 직접 산술 조작)
  - [`edges.gd`](../../godot/game/edges.gd#L21-L45): 매 프레임 `get_parent()`로 `game.board`, `game.mode`, `game.stage`, `game.effects`, `game.hud`, `game.NIGHT` 직접 접근
  - [`album.gd`](../../godot/game/album.gd), [`extras.gd`](../../godot/game/extras.gd), [`news_card.gd`](../../godot/game/news_card.gd), [`cutoff.gd`](../../godot/game/cutoff.gd): 모두 비타입 `game` 통째를 받아 내부 필드와 UI 빌더 직접 호출
- **테스트 스위트 결합도 실측 (`godot/tests/` 전체 grep)**:
  - `game.hud` **124회**, `game.play` **106회**, `game.home` **52회**, `game.sound` **51회**, `game.update_play` **48회**, `game.records` **48회**, `game.press` **32회**, `game.begin` **29회**, `game.finish` **28회**, `game.effects` **25회**, `game.stage` **20회**, `game.mode` **17회**, `game.ui` **11회**, `game.start_us` **7회**.
  - **시사점**: `main.gd`를 한 번에 없애고 새 아키텍처로 갈아엎으면 **테스트 코드 500줄 이상이 즉시 깨진다.** 반드시 `main.gd`를 얇은 **Facade**로 유지한 채 내부 구현을 한 모듈씩 빼내는 Strangler Fig 전략을 써야 한다.

### P1-2. 10개+ 파일에 분산된 매직 넘버 ID (`0..4`, `5`, `6`, `7..10`)와 실제 누락 버그
[`session.gd`](../../godot/game/session.gd)가 생겼음에도 `>= 6`, `id - 6`, `7 + desk`, `channel == 4`, `selected >= 6` 같은 숫자 분기가 `main.gd`, `sound.gd`, `records.gd`, `backup.gd`, `album.gd`, `effects.gd`, `stage.gd`, `studio_cast.gd`, `edges.gd`, `news_card.gd`에 그대로 남아 있다.

**이 분산 구조 때문에 실제로 확인된 코드 결함들**:
1. **제작실 2~4번 방(저장 ID `8, 9, 10`) 90% 특별 엔딩 누락**:
   - [`album.gd`](../../godot/game/album.gd#L31-L39)와 [`main.gd`](../../godot/game/main.gd#L1546)에서 `records.best(7) >= Records.ENDING`만 검사한다. 자막실(`8`), 컷인실(`9`), 제작실 리믹스(`10`)에서 90%를 달성해도 앨범 목록과 결과의 "기념 앨범" 버튼 조건에 반영되지 않는다.
2. **2인 교대 결과 헤드라인이 `records.save_error`에 덮어쓰이는 버그**:
   - [`main.gd`](../../godot/game/main.gd#L1399)와 [`main.gd`](../../godot/game/main.gd#L1669)에서 `records.save_error`가 참이면 저장하지도 않는 2인 교대(`coop_mode`)의 결과 문구까지 `"저장 실패 · 설정에서 기록을 백업해 주세요"`로 덮어쓴다. (같은 줄 L1669의 `or play.watch`는 두 줄 위 L1667에서 이미 리턴된 죽은 조건이다.)
- **해결책**: 단일 **`ShowCatalog`** 레지스트리에서 모든 방송·제작실 방의 `id`, `kind`, `track_id`, `record_id`, `unlock_rule`, `ending_art_id`, `hud_layout`을 선언적으로 관리한다.

### P1-3. `refresh_ui()` 전면 파괴/재생성 + 중복 배경 노드 + 수동 픽셀 좌표
- [`main.gd`](../../godot/game/main.gd#L258-L263) `refresh_ui()`는 `mute()`, `toggle_guide()`, `toggle_coop()`, `toggle_series()`, `cycle_motion()` 같은 **단일 토글 클릭**에도 `ui` 아래 전체 노드를 `remove_child` + `queue_free()`로 날리고 버튼당 `StyleBoxFlat` 4개씩 수십 개 객체를 처음부터 재생성한다.
- `settings_ui()`, `options_ui()`, `desks_ui()`, `timing_ui()`, `album.gd`가 매번 `put(Studio.new(), ...)`를 새로 추가해 단색 `NIGHT` 사각형을 덧그린다 — 이미 `wall` 노드가 있고 `project.godot`의 `default_clear_color` 자체가 `NIGHT`다.
- 수백 줄의 절대 픽셀 좌표(`y = 100, 158, 208, ...`) 때문에 메뉴 항목 하나만 추가해도 아래 전체 좌표를 수동으로 밀어야 한다. 카드형 메뉴는 `VBoxContainer` + `MarginContainer`로 전환하고, 공통 `UIKit`이 버튼 상태별 `StyleBoxFlat` 4종을 재사용해야 한다.

### P1-4. 12개 파일에 복붙된 팔레트·폰트 상수
`FONT`, `INK`, `NIGHT`, `PAPER`, `GOLD`, `RED`가 `main.gd`, `effects.gd`, `studio_cast.gd`, `caption_desk.gd`, `cutin_desk.gd`, `secret_desk.gd`, `cutin.gd`, `dial.gd`, `graph.gd`, `news_card.gd`, `result_board.gd`, `beats.gd`에 중복 정의되어 있다. `palette.gd` (또는 Godot `Theme` 리소스) 1곳으로 통합한다.

### P1-5. 핵심 도메인 객체의 비타입 `Dictionary`/`Variant` 의존 & 반환 타입 누락
- 변수 타입 선언율은 **93.5%**로 양호하지만, **함수 반환 타입 선언율은 32.2%(127/394)**에 불과하고, 가장 중요한 도메인 모델(`play`, `shows`, `notes`, `stats`, `p`, `hud`, `game`)이 전부 비타입 `Variant` 또는 `Dictionary`다.
- `mode`도 문자열(`"home"`, `"play"`, ...)이라 `match mode:` 분기 오타나 누락을 컴파일 타임에 잡지 못한다.
- `Note` / `RoundResult` / `MotionState`를 정적 타입 `RefCounted` 클래스로, `mode`를 `enum Mode`로 바꾸면 ① 파서 단계 오류 검출, ② 핫 루프의 딕셔너리 해시 조회 제거 효과를 동시에 얻는다.

### P1-6. 테스트의 프로덕션 데이터(`shows.json`) 하드코딩 취약성
- 방금 전체 테스트를 실행해 본 결과, [`sound_test.gd`](../../godot/tests/sound_test.gd#L90-L96)에서 `찹쌀떡` 9구간 패턴이 `2(46)` → `0(46)`으로 조정되자 테스트에 하드코딩된 시각(`40620`, `41000`) 3건이 즉시 깨졌다.
- **구조적 원인**: 단위 테스트가 `shows.json`의 특정 곡/특정 마디 시각을 상수로 박아 놓았기 때문에, 채보 밸런스만 조정해도 무관한 사운드/판정 테스트가 깨진다.
- **해결책**: 단위 테스트(`sound_test`, 판정 테스트)는 고정 합성 픽스처(`{"bpm":120, "patterns":"2(46)"}`)로 검증하고, `shows.json` 실데이터 정합성(음원 길이·노트 수·`tune.json` 일치)만 별도 데이터 무결성 테스트로 분리한다.

---

## 5. "Codex / Claude에게 맡기면 100배 좋아진다" — 꼭 피해야 할 AI 리팩토링 함정

AI에게 **"아키텍처 100배 좋게 전면 최적화해 줘"**라고 지시할 때 가장 자주 터지는 4가지 실패 패턴이다.

| AI 오버엔지니어링 함정 | 이 프로젝트에서 생기는 실제 피해 | 지켜야 할 가드레일 |
| :--- | :--- | :--- |
| **1. Clean Architecture / ECS / EventBus 과추상화** | 6,100줄짜리 인디 리듬게임이 파일 90개·간접 레이어 5단으로 불어나 타이밍 추적이 불가능해진다. | 파일 수는 36개 → **45개 이내**의 납작한 모듈 구조 유지. 추상 인터페이스/DI 컨테이너/Autoload 남발 금지. |
| **2. `main.gd` 빅뱅 삭제·전면 재작성** | `game.hud`(124회), `game.play`(106회) 등 테스트 결합 500+ 지점이 한꺼번에 붕괴한다. | `main.gd`를 **얇은 Facade**로 유지하고, 한 번에 모듈 1개씩 추출할 때마다 테스트 10개 전부 통과 확인. |
| **3. 타이밍 로직에 `Timer` / `await` / 시그널 체인 도입** | 프레임 기반 타이머·비동기 코루틴이 0.1ms 오디오 동기화를 깨뜨린다. | `round.gd` 순수 함수 판정과 동기 시계 평가 구조는 **절대 비동기화 금지**. |
| **4. 실패한 테스트를 AI가 임의로 삭제/완화** | 리팩토링 실수로 깨진 테스트를 AI가 assertion을 느슨하게 고쳐 버그를 은폐한다. | **Phase 1~2 동안 `godot/tests/*.gd` 수정 금지**(명시적 승인 없이 테스트 변경 불가). |

---

## 6. 실행 가능한 단계별 최적화·리팩토링 로드맵

투자 대비 효과(ROI)가 높고 회귀 리스크가 낮은 순서다.

### Phase 0. 기준선 확보 (30분 — 착수 전 필수)
1. 현재 작업 트리 상태를 **Git 커밋(체크포인트)**으로 보존.
2. 전체 헤드리스 테스트 10개 실행 (`sound_test.gd` 9구간 패턴 변경분 동기화 포함) 및 기준선(Baseline) 통과 확인.

### Phase 1. 모바일 성능·VRAM·지터 제거 (1~2일 — 최고 ROI, 저리스크)
공개 API와 테스트를 거의 건드리지 않고 **체감 성능과 메모리만 4~6배 끌어올리는 단계**.
1. **VRAM 202.6MB → ~35~45MB 감축**:
   - `godot/art/**/*.png.import`를 `compress/mode=2`(VRAM Compressed ETC2/ASTC)로 전환(선화 품질 검수 병행).
   - `icons.png` + `icons2.png`(각 1536×1024 = 16MB)를 256×256 아틀라스 1장(~0.25MB)으로 축소 통합.
   - `Cast` / `StudioCast` 원화를 기동 시 일괄 `load()`하지 않고 방송/제작실 진입 시 지연 로드(리믹스 진입 시에만 5편 프리캐시).
2. **프레임당 힙 할당 & 200ms 히치 제거**:
   - `cutin_desk.gd` `still()`의 런타임 `get_image()/decompress()/convert()` 제거 → 흑백 셰이더로 교체.
   - `effects.gd` `pill_box()`, `studio_cast.gd` `frame()`/`box()`, `graph.gd` `_draw()`의 매 프레임 `StyleBox.new()` 제거(캐시 재사용).
   - `static.gd` 260회 `draw_rect` + `RNG.new()` → 경량 노이즈 셰이더 1장으로 교체.
   - `title_stage.gd`의 `Stage` 상속 제거(중복 `Cast`/`StudioCast`/JSON 파싱 제거) 및 `title_shadow.gdshader` 풀스크린 분기 제거.
3. **핫 루프 계산량 $O(N) \to O(1)$**:
   - `round.gd` `result(ms)` 캐싱(판정/되감기 시에만 무효화).
   - `studio_cast.gd` `beat_notes()` 프레임당 1회 계산 후 하위 전달.
   - `cast.gd` `motion()`/`cue_at()`·`stage.gd` `pose()`의 `play.next` 기준 활성 윈도우 탐색.

### Phase 2. 아키텍처 정비 & `main.gd` 분해 (2~4일 — 유지보수성 3~5배 향상)
`main.gd`를 1,771줄 → **350~450줄 Facade**로 줄이고, 버그가 생기기 쉬운 결합 구조를 정리하는 단계.
1. **디자인 토큰 & UI 킷 추출** (`palette.gd`, `ui_kit.gd`):
   - 12개 파일의 중복 색상·폰트 상수 통합, 버튼 4종 `StyleBoxFlat` 공유.
   - 토글 조작 시 `refresh_ui()` 전체 파괴 대신 해당 위젯만 갱신, 카드형 메뉴를 `VBoxContainer`/`MarginContainer`로 전환.
2. **단일 방송 레지스트리 도입** (`show_catalog.gd`):
   - 본편/리믹스/앙코르/제작실 4방의 ID·해금·엔딩·음원·HUD 메타데이터를 한곳으로 통합 → `album.gd`/`main.gd`의 제작실 2~4번 방 엔딩 체크 누락과 `coop_mode`×`save_error` 덮어쓰기 버그 함께 수정.
3. **도메인 컨트롤러 & 화면 View 분리**:
   - `clock_controller.gd` (`run_clock`, `elapsed`, `count_in` — `tuner.gd`의 `start_us` 직접 조작 제거)
   - `voice_director.gd` (`say`, `speak`, `talk`, `voice_ms`)
   - `encore_controller.gd` (`encore_*`, `next_encore_wave`, `check_encore_damage`)
   - `ui/menu_view.gd`, `ui/play_hud.gd`, `ui/result_view.gd`, `ui/settings_view.gd`, `ui/review_view.gd`, `ui/timing_view.gd`
   - `mode` 문자열 → `enum Mode` 전환.

### Phase 3. 실기기 리듬 품질 & 장기 유지보수 고도화 (1~2일 — 실기기 테스트 직전)
1. **오디오/입력 실기기 튜닝**:
   - `show0~9.mp3` → Ogg Vorbis 전환 검토(샘플 단위 정확한 시크) + `elapsed()` Soft-PLL 드리프트 감시 추가.
   - `default_bus_layout.tres` 도입(Master / BGM / SFX / Voice 버스 분리) + `fx.stream.polyphony` 24~32 상향.
   - `project.godot`에 `input_devices/buffering/agile_event_flushing=true` 적용 및 `main.gd` 상단 버튼 터치 떼기 누수 차단.
2. **데이터 타입화 & 테스트 픽스처 분리**:
   - `Round` 노트/결과를 정적 타입 `Note` / `RoundResult` 클래스로 전환.
   - `sound_test.gd` 등 단위 테스트를 `shows.json` 의존에서 분리해 합성 패턴 픽스처 사용.

---

## 7. Codex / Claude에 바로 붙여넣어 쓸 단계별 가드레일 프롬프트

### Phase 1 지시용 프롬프트
```text
docs/hanip/CODE-ARCHITECTURE-REVIEW.md를 먼저 읽고, Phase 1 항목만 순서대로 적용해 줘.

필수 규칙:
1. round.gd의 판정 규칙과 run_clock()/elapsed() 시계 동작은 유지하고, godot/tests/*.gd 테스트 파일은 수정하지 마.
2. ECS, EventBus, Autoload 추가 같은 아키텍처 대수술은 Phase 1에서 금지한다.
3. 우선순위: (1) icons/icons2 축소 및 PNG VRAM 압축 검토, (2) cutin_desk.gd CPU 이미지 변환을 셰이더로 교체, (3) effects.gd/studio_cast.gd/graph.gd 매 프레임 StyleBox.new() 제거, (4) round.gd result() 캐시 및 beat_notes() 1회 계산, (5) TitleStage의 Stage 상속 분리.
4. 각 항목 완료 후 변경 파일 목록, VRAM/할당 개선 근거, 헤드리스 테스트 10개 전체 결과를 보고해 줘.
```

### Phase 2 지시용 프롬프트
```text
docs/hanip/CODE-ARCHITECTURE-REVIEW.md의 Phase 2를 Strangler Fig 방식으로 진행해 줘.

필수 규칙:
1. main.gd를 삭제하지 말고 기존 테스트가 참조하는 속성(hud, play, stage, sound, effects, records, mode 등)을 유지하는 얇은 Facade로 남겨라.
2. 한 번에 모듈 1개(예: palette.gd → ui_kit.gd → show_catalog.gd → clock/voice/encore 컨트롤러 → 화면별 View)씩 분리하고, 매 단계마다 헤드리스 테스트 10개 전체 통과를 확인해.
3. godot/tests/*.gd는 수정하지 마. 테스트가 깨지면 Facade 호환성이 빠진 것이므로 구현 쪽을 고쳐라.
4. 최종 파일 수는 45개 이내의 단순하고 읽기 쉬운 구조를 유지해.
```
