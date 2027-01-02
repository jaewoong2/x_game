# 테레비트 작업 안내

## 실행과 검사

[Godot 4.8 표준판](https://godotengine.org/download/archive/4.8-stable/)으로 `godot/project.godot`를 연다. 저장소 루트에서 아래 명령으로 시작해도 된다. 실행 스크립트는 `GODOT_BIN`, 이 Mac에 준비한 로컬 엔진, 응용 프로그램 폴더, PATH 순서로 찾는다.

```sh
./scripts/run-godot.command
./scripts/run-godot.command --editor
./scripts/run-godot.command --headless --script res://tests/test.gd
./scripts/run-godot.command --headless --script res://tests/stage_test.gd
./scripts/run-godot.command --headless --script res://tests/art_test.gd
./scripts/run-godot.command --headless --script res://tests/sound_test.gd
./scripts/run-godot.command --headless --script res://tests/tempo_test.gd
./scripts/run-godot.command --headless --script res://tests/sponsor_test.gd
./scripts/run-godot.command --headless --script res://tests/coin_test.gd
./scripts/run-godot.command --headless --script "$PWD/scripts/check_game_contracts.gd"
node --test tests/rhythm.test.cjs
```

게임에서는 화면을 누르거나 스페이스바를 쓴다. Esc를 누르면 잠시 멈춘다. 테스트는 최고 기록과 동작 설정에 각각 임시 파일을 쓰고 검사를 마치면 두 파일만 지운다. 웹 검사는 비교용이다.

## 방송을 고칠 때

새 게임·리메이크·보상 연동은 [`$hanip-game`](../.agents/skills/hanip-game/SKILL.md)을 쓴다. 예를 들어 `$hanip-game 야구 편의 스티커와 업적 해금부터 앨범에서 다시 보기까지 점검해 줘`처럼 범위를 지정할 수 있다.

[새 게임 제작 기준](hanip/GAME-CHECKLIST.md)의 기획표에서 조작·곡·보상을 먼저 정한다. 새 버전·레벨·게임은 [리듬 설계 기준](hanip/RHYTHM-DESIGN.md)에서 작업별 비교 항목을 고른다. 음원을 만들기 전에 [시안 검사](hanip/RHYTHM-DESIGN.md#시안과-완성본-확인)로 연타 길이와 구간 사이의 공백을 확인한다.

[방송 목록](../godot/game/shows.json)의 한 패턴에서 숫자 하나는 반 박 단위의 위치다. 반 박의 길이는 방송의 `bpm`이 정한다. 예를 들어 `026`은 시범이 시작되고 0박, 1박, 3박 뒤에 동작을 보여 주고, 네 박 뒤에 따라 한다. 앞에 `!`를 붙인 `!02`는 시범 두 박과 응답 두 박으로 줄어들며 숫자는 0~3만 쓴다. 떡메치기에서는 괄호 안의 두 숫자가 누르기와 떼기를 나타낸다. `0(46)`은 시작할 때 탭하고 둘째 박 뒤부터 한 박 동안 누른다. 한 구간에는 한 쌍까지만 넣는다.

- `bpm`이나 `patterns`를 바꾸면 음원도 함께 바꾼다. 하나만 바꾸면 시범음과 판정이 어긋난다. 음원을 넣은 뒤에는 `./scripts/run-godot.command --headless --import`로 다시 불러와야 새 소리가 난다. `test.gd`가 음원과 박자표의 길이를 비교한다.
- `python3 scripts/sound.py`를 실행하면 박자표를 읽어 다섯 방송의 음악, 효과음과 멜로디 표를 `godot/sound/`에 모두 다시 만든다. Python의 numpy, soundfile 0.13 이상(Vorbis 지원), FFmpeg가 필요하다. 다른 폴더를 인자로 주면 게임 파일을 건드리지 않고 미리 들어 볼 수 있다. Godot에서 다시 불러온 뒤 `sound_test.gd`까지 검사한다. 예전 스크립트 `mochi-sound.cjs`는 3번 방송의 새 음악을 옛 음악으로 덮어쓰므로 실행하지 않는다.
- `uv run --no-project --with numpy --with soundfile python scripts/new_songs.py 출력폴더`는 찹쌀떡·김밥의 1인용, 2인용, 하드 곡을 만든다. `sound.py`와 `edition_sound.py`도 끝날 때 이것을 불러 두 편의 예전 편곡을 덮어쓴다. 푸딩과 펭귄은 각각 112 BPM, 124 BPM 원곡을 유지한다. 푸딩은 `new_songs.py`가 ‘탱·글’ 목소리 두 파일(`song0.wav`, `song0b.wav`)을, `sound.py`가 숟가락 접점(`pudding_spoon.wav`)을 만든다. `hit0.wav`는 시범 대조와 체리 특집·리믹스에 쓰므로 유지한다. `--listen`을 붙이면 모두 맞힌 소리를 MP3로도 저장한다.
- `python3 scripts/remix_sound.py 출력폴더`는 특집 리믹스의 시범과 반주, 응답 음높이 표, 전환음과 음성 파일을 만든다. 정규 방송과 리믹스가 마지막 300ms를 비우는 함수를 공유한다. 임시 폴더에서 결과를 먼저 확인하고 필요한 파일만 반영한다.
- `python3 scripts/studio_sound.py`는 제작실 여섯 방의 음악과 효과음, 본방 컷인 소리를 만든다. 제작실 박자표를 바꾸면 이 스크립트로 2인용과 일반 1인용의 반주와 음높이 표를, `scripts/edition_sound.py`로 하드 전용 반주와 음높이 표를 다시 만든다. 이것도 `godot/sound/`를 덮어쓰므로 먼저 다른 폴더를 인자로 주고 비교한다.
- `uv run --no-project --with numpy --with soundfile python scripts/arcade_sound.py`는 오락실의 음악, 채보, 효과음을 `godot/sound/arcade/`에 다시 만든다. 같은 출력 폴더로 `scripts/arcade_courses.py`를 실행해 코스 후보를 갱신한다. 미로는 `scripts/backrooms_sound.py`로 만든다. 원화를 바꾸면 `uv run --no-project --with numpy --with pillow python scripts/arcade_boxes.py`로 칸 좌표를 다시 잰다.
- 배포용 본방은 세 생성기의 `show0.ogg`부터 `show11.ogg`까지와 각 방송의 1인용 `show{번호}_solo.ogg`다. 김밥은 `show4_solo_94.ogg`다. 1인용은 각 생성기가 해당 채보에서 `tune{번호}_solo.json`과 함께 만든다. 공통 save_track은 같은 출력 폴더에 임시 파일을 만들고 Vorbis 형식, 44.1kHz, 스테레오와 프레임 수를 확인한 뒤 곡별로 교체한다. 기존 MP3는 test.gd와 remix_test.gd가 읽으므로 유지하되 내보내기에서 제외한다. 메뉴는 WAV 루프를 유지한다. 임시 폴더의 tune*.json과 WAV도 현재 작업본과 비교하고 의도한 파일만 반영한다.
- `uv run --no-project --with numpy --with soundfile python scripts/claw_sound.py 출력폴더`로 인형뽑기 전용 곡과 효과음 여섯 개를 만든다. `arcade/claw*`만 게임 음원 폴더에 반영한다. 시범과 입력음은 이번 판의 채보로 예약한다. 사진 #37은 `./scripts/run-godot.command --audio-driver Dummy --script "$PWD/scripts/claw-photo.gd"`로 다시 찍는다.
- [차례 소리](hanip/BEAT-GUIDE.md#차례-소리)는 `python3 scripts/turn_calls.py /tmp/telebeat-calls`로 WAV 10개를 따로 만든다. 확인한 파일만 `godot/sound/calls/`로 옮기고 다시 임포트한다. `./scripts/run-godot.command --headless --script res://tests/turn_calls_test.gd`로 예약 시각을 검사한다. [비교 녹음](../scripts/preview_turn_calls.gd)은 스크립트 첫머리의 60fps 녹화 명령을 사용한다. 출력 WAV 경로 뒤에 `solo`를 붙이면 재진입·연타·누르기·떼기를 비교한다. 헤드리스 더미 출력은 한 번에 처리하는 표본이 많아 짧은 구령이 빠질 수 있다.
- 재임포트는 `./scripts/run-godot.command --headless --import`로 한다. `python3 scripts/check_broadcast_audio.py`와 `python3 scripts/check_edition_audio.py`로 접점과 준비음, 시범 파형과 정적을, `./scripts/run-godot.command --headless --script "$PWD/scripts/check_audio_sync.gd"`로 방송 음원의 실제 디코더 시크와 시계 보정을 확인한다. 이후 전체 헤드리스 검사를 돌린다.
- 메뉴 음악은 반주 `menu.wav`와 방송별 멜로디 `menu0.wav`~`menu4.wav`로 나뉜다. 여섯 파일 모두 120 BPM, 32초이고 함께 재생한다. 멜로디는 `shows.json`의 앞 네 구간 박자에 맞추므로 그 박자를 바꾸면 음악도 다시 만들어야 홈 무대의 동작과 맞는다.
- [떡메치기 실행](../scripts/preview-mochi.command)은 다섯 편을 모두 연 시험 창에서 떡메치기를 먼저 보여 준다. 시험 점수는 `user://try-all.cfg`에 따로 남긴다.

앱 실행에는 저장소에 있는 그림과 음원만 필요하다. [변환 스크립트](../scripts/godot-assets.cjs)는 웹 시안에서 초기 자료를 옮길 때 썼다. 다시 실행하면 웹 원본을 기준으로 앱의 방송 목록, 동작 그림, 음원을 덮어쓴다. 앱에서 직접 고친 원본이 있는지 먼저 확인한다. 변환에는 Node.js, Playwright, Chrome, FFmpeg가 필요하다. 박자표를 바꿀 때는 시범 음원도 같은 박자표로 다시 만들어야 한다.

### 무대 그림을 바꿀 때

[그림 제작 기록](hanip/ART-PROMPTS.md)에서 원화별로 무엇이 움직이는지 먼저 확인한다. 배경은 `assets/sets/`와 `godot/art/sets/`에 같은 파일을 둔다. 배경을 바꾸면 [기준선](../godot/art/sets/lines.json)도 원본 픽셀에 맞춘다.

자세별 원화는 `assets/poses/`의 office, rice, mochi, penguin, gimbap, props, baseball, baseball_props 여덟 PNG를 `godot/art/poses/`에 복사한다. 나머지는 시안이다. 각 그림은 1536×1024, 3열 2행이다. 작은 그림의 계단 현상을 줄이기 위해 시트의 `mipmaps/generate=true`를 유지한다. 아래 명령은 그림 영역과 기준점 두 JSON을 갱신한다. 김밥과 떡, 소품을 바꾸면 [수동 기준점](../scripts/pose-marks.gd)의 `FIXED`와 집게·벨트 등의 [그림 좌표](../godot/game/cast.gd)도 확인한다.

```sh
./scripts/run-godot.command --headless --import
./scripts/run-godot.command --headless --script "$PWD/scripts/pose-regions.gd"
./scripts/run-godot.command --headless --script "$PWD/scripts/pose-marks.gd"
./scripts/run-godot.command --headless --script res://tests/art_test.gd
./scripts/run-godot.command --headless --script res://tests/sound_test.gd
./scripts/run-godot.command --headless --script res://tests/tempo_test.gd
```

떡메치기에서 떡이 튀는 [연속 장면](hanip/godot/mochi-bounce.png)은 `mochi.png`의 4번 칸을 쓴다. 원화를 교체하면 `cast.gd`의 `toss`에서 떡 영역 `Rect2(805,738,106,82)`와 나머지 세 직사각형을 함께 확인한다.

### 보관해 둔 초벌 부품

아래 명령은 초기 시안을 재현할 때만 쓴다. 현재 무대는 자세별 원화를 직접 읽는다. [밑그림 스크립트](../scripts/part-sheets.gd)는 지정한 출력 폴더와 `assets/hand/layout.json`을 갱신한다. 아래 명령은 저장해 둔 밑그림도 교체한다. 새로 채색한 투명 PNG를 `assets/hand/`와 `godot/art/hand/`에 복사하고 밉맵을 켠 뒤 영역표를 다시 만든다.

```sh
mkdir -p assets/hand/guides
./scripts/run-godot.command --headless --script "$PWD/scripts/part-sheets.gd" -- "$PWD/assets/hand/guides"
# 채색한 시트 교체 후 실행
./scripts/run-godot.command --headless --import
./scripts/run-godot.command --headless --script "$PWD/scripts/part-regions.gd"
```

직장인·찹쌀떡·펭귄·김밥의 벡터 부품은 `node scripts/stage-parts.cjs`로 생성한다. 이 명령은 [부품 폴더](../godot/art/parts/)의 SVG와 좌표표를 다시 쓴다. 직접 수정한 부품이 있는지 먼저 확인한다. [두 모바일 내보내기 설정](../godot/export_presets.cfg)은 `art/show*.png`, `art/hand/*`, `art/parts/*`, `art/outro/*`를 제외한다. 원본 파일은 남겨 둔다.

주방과 기념 그림의 원본은 `assets/`에 있다. [주아 글꼴](https://github.com/google/fonts/tree/main/ofl/jua)은 [SIL Open Font License](../godot/art/OFL.txt)에 따라 글꼴과 사용 조건을 함께 포함했다. 웹 참고 화면은 앱에 싣지 않는다.

## 글을 고치거나 언어를 더할 때

1. [ko.po](../godot/locale/ko.po)에 키와 한국어를 적고 코드에서는 키를 쓴다.
2. `./scripts/sync_locale.sh`를 실행한다. `messages.pot`과 모든 언어 파일에 새 키가 들어가고, 번역이 빈 문구 수가 나온다. `brew install gettext`가 필요하다.
3. 각 `.po`의 빈칸을 채운다. `{n}` 같은 자리와 `|` 조각 수는 원문과 같게 둔다.
4. `uv run --with fonttools python3 scripts/subset_fonts.py`로 새 글자를 글꼴에 넣고 `./scripts/run-godot.command --headless --import`를 실행한다.
5. `./scripts/run-godot.command --headless --script res://tests/i18n_test.gd`로 빠진 번역, 자리표시자, 글꼴, 언어 전환을 확인한다.

새 언어는 `godot/locale/코드.po`와 `locales.json`의 한 줄로 더한다. 2번이 `project.godot`의 번역 목록과 앱 이름까지 맞춘다. 지금 글꼴에 없는 문자를 쓰는 언어라면 글꼴도 더해야 한다.

`scripts/godot-assets.cjs`는 `shows.json`을 한국어 원문으로 되돌리므로 실행하지 않는다.

## 휴대폰 빌드

빌드 전에 엔진과 같은 버전의 내보내기 템플릿을 설치한다. [내보내기 설정](../godot/export_presets.cfg)의 앱 ID는 두 스토어 모두 `com.channelkungjjak.game`이다. 스토어에 올린 뒤에는 바꾸지 않는다. 서명 자료와 빌드 파일은 저장소에 올리지 않는다.

### Android

[공식 Android 안내](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)에 따라 편집기에 JDK와 Android SDK 경로를 지정한다. 첫 빌드에서는 JDK 17과 Build Tools 36.1.0을 사용했다.

```sh
mkdir -p godot/build
touch godot/build/.gdignore
./scripts/run-godot.command --headless --export-debug Android "$PWD/godot/build/hanip-mochi.apk"
```

떡메치기 추가 전 ARM64 디버그 빌드는 `godot/build/hanip-ink.apk`다. 위 명령은 새 파일 `hanip-mochi.apk`로 내보낸다. 출력 경로를 생략하면 기존 `godot/build/hanip.apk`에 덮어쓰므로 주의한다. 배포용 키와 Google Play 제출용 AAB는 아직 준비하지 않았다.

### iOS

macOS에서 Apple 팀 ID를 `IOS_TEAM_ID` 환경 변수로 설정하고 저장소 루트에서 [iOS 내보내기](../scripts/export-ios.sh)를 실행한다. 마지막에 출력된 Xcode 프로젝트를 열어 서명 팀과 번들 ID를 확인한다. 팀 ID는 임시 사본에만 쓴다.

```sh
./scripts/export-ios.sh debug  # 배포용은 release
```

처음 실행하면 Python 가상 환경에 SCons를 설치하고 Godot 4.8용 godot-cpp를 받아 `godot/build/photos`에 캐시한다. Godot 편집기에서 원본 프로젝트를 바로 내보내면 PhotoKit 모듈이 빠진다. 스크립트는 모듈을 빌드하고 빈 권한 설명을 정리한 뒤 사진 추가 설명과 모듈 등록을 검사한다. 기기에서 업적 사진과 속보 이미지를 각각 저장해 사진 앱에서 확인한다. 사진 추가를 거부하면 설정 안내가 표시돼야 한다. 같은 모듈에 [시청권 알림](hanip/MONETIZATION.md#다-차면-알림)도 들어 있다. 4장 상태에서 알림을 켜고 앱을 벗어나 10분 뒤 한 번 울리는지, 그 전에 돌아오면 울리지 않는지 확인한다.

기기용 코드가 빌드되는지만 확인할 때는 Xcode 프로젝트 폴더에서 아래 명령을 쓴다. 프로젝트 이름을 Hanip으로 내보낸 경우다. 이렇게 만든 앱은 서명하지 않아 iPhone에 설치할 수 없다.

```sh
xcodebuild -project Hanip.xcodeproj -scheme Hanip -configuration Debug \
  -sdk iphoneos -destination 'generic/platform=iOS' ARCHS=arm64 \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= build
```

### 언어별 앱 이름

- iOS는 [export-ios.sh](../scripts/export-ios.sh)가 여섯 언어의 `InfoPlist.strings`를 만들어 Xcode 프로젝트에 등록한다. 앱 이름과 사진 저장 권한 문구는 각 `.po`의 `APP_NAME`, `APP_PHOTO_USAGE`다.
- Android 기본 템플릿은 `project.godot`의 `config/name_localized`를 쓴다. 직접 빌드(Gradle)로 바꾸면 `python3 scripts/locale_files.py android godot/android/build/res`로 `strings.xml`을 넣는다. [미리 만든 본보기](../scripts/android/res/)가 있다.

## 실기기 확인 기록

아래 표는 다음 기기 테스트에서 쓸 빈 양식이다. 같은 기기에서 내장 스피커와 블루투스 이어폰을 나눠 적는다. 자동 보기로 화면을 확인한 뒤 푸딩 편을 같은 조건에서 여러 번 직접 플레이한다. 결과 화면의 [박자 리포트](hanip/godot/timing.png)를 열고 화면을 캡처한다. 자동 보기와 출시 빌드에는 버튼이 없다.

| 날짜와 빌드 | 기기와 OS | 소리 출력 | 방송과 구간 | 입력이 빠르거나 늦은 정도 | 중단과 복귀 | 화면과 저장 | 재현 방법과 증거 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 미측정 |  |  |  |  |  |  |  |

1. 푸딩 편의 첫 응답이 시작되는 4.2초와 실제 첫 입력 시점인 4.7초를 구별할 수 있는지 본다. 두 접시가 나온 뒤 손가락을 옮기지 않고도 따라 할 수 있는지 확인한다.
2. 찹쌀떡을 누른 채 손을 바꾸거나 알림으로 앱을 가린다. 다시 열어 같은 묶음의 시범부터 재생되는지, 이전 콤보가 남는지 확인한다.
3. 화면 위아래의 버튼과 진행 막대가 가려지지 않는지 본다. 직접 한 편을 끝낸 뒤 앱을 완전히 종료하고 다시 열어 최고 기록과 앨범을 확인한다.
4. 오차 칸에 성공 수와 중앙값의 방향·크기, 놓침과 추가 탭 수를 함께 적는다. 5편 이어서에서는 [방송 탭](hanip/godot/timing-series.png)별로 확인한다. 찹쌀떡은 누르기와 떼기도 구분한다. 성공 표본이 적거나 없으면 체감과 실패 구간도 적는다. 사람의 반응 시간까지 포함하고 판정 범위 밖의 값은 빠지므로 리포트 수치를 보정값으로 바로 적용하지 않는다.
5. 설정의 **화면 효과**를 자동·줄임·모두 순으로 바꾼다. 기기 설정을 바꾸고 앱에 복귀해 자동 상태를 확인한다. 기기 신호를 읽을 수 없으면 수동으로 켠다. 켬 상태에서 10콤보의 색종이와 관객 점프가 사라지고 숟가락, 떡의 늘어남과 소리는 유지되는지 본다. 앱 재실행 후에도 선택이 유지되는지 확인한다.

### 종료 경고를 다시 확인할 때

```sh
./scripts/run-godot.command --headless --verbose --script res://tests/test.gd
```

검사 개수와 종료 직전 로그를 따로 읽는다. 연속 플레이 검사는 게임을 해제한 뒤 다섯 음원의 재생 객체가 모두 사라질 때까지 최대 2초 기다린다. 남은 객체가 있으면 해당 검사가 실패한다. 검사 통과 뒤에도 `Leaked instance`나 `Resource still in use`가 있으면 해당 줄과 직전 실행 조건을 [개발 일지](hanip/DEVELOPMENT.md)에 남긴다.
