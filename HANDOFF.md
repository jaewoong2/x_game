# 테레비트 | 다음 세션에서 먼저 읽기

**오락실 다섯 번째 칸**에 [백룸 미로 탈출](docs/hanip/ARCADE.md#백룸-미로-탈출)을 넣었다. [기록을 분리한 실행 파일](scripts/preview-backrooms.command)과 [38초 영상](docs/hanip/godot/backrooms.mp4)이 있다. 실제 휴대폰에서 회전 감도와 성능, 반주와 입력음의 균형을 확인해야 한다.

**[난이도와 번외편](docs/hanip/EDITIONS.md)** 에서 13편의 일반과 하드, 각 5단계 빠르기를 고른다. 푸딩 시청률 50% 후 홈의 난이도 배지를 누르면 일반·하드·프로 PD와 빠르기, 아래 번외편을 누르면 체리 특집·출근 체조·통역실·보스전이 나온다. [실험용 실행 파일](scripts/preview-editions.command)은 실제 기록과 분리한다. 새 음원 16곡은 사람의 청음과 휴대폰 확인이 남았다. [오늘의 방송](docs/hanip/TODAY.md)은 첫 주 기획안만 있다.

**직접 하는 모든 방송에 [목숨 다섯 개](docs/ARCHITECTURE.md#목숨)** 를 넣었다. [화면](docs/hanip/godot/lives.png)을 본다. 사용자 평가와 실제 사람의 완주 비율 확인이 남았다.

[제작실과 오락실 리믹스](docs/hanip/godot/remix.png)는 각 다이얼의 마지막 별에서 연다. 제작실의 기존 16구간 곡은 제목 표시와 미리보기, 조작 안내를 바꿨다. 오락실의 마지막 별은 왁뿌볼·키캡·버거를 잇는 66초 신곡이다. [기획과 구조](docs/hanip/ARCADE.md), [화면](docs/hanip/godot/arcade.png)을 본다. 사용자 평가, 청음, 휴대폰 멀티터치 확인이 남았고 오락실 기록은 백업에 들어가지 않는다.

**정규 5편의 1인 본방과 연습**에 [연속 플레이](docs/hanip/BEAT-GUIDE.md)를 적용했다. [네 편 영상](docs/hanip/godot/solo-shows.mp4)의 18초 부근에서 펭귄이 한 박을 놓치면 깃발이 내려간다. [푸딩 영상](docs/hanip/godot/pudding-solo.mp4)도 있다. ‘박자 동작 계속 보기’로 같은 채보에서 가림을 비교한다. 기존 ‘요리사 계속 보기’ 설정을 이어받는다. 제작실 네 방도 [혼자 하면 첫 박부터 직접 친다](docs/hanip/godot/studio-solo.mp4). 2인·체리·정규 리믹스·통역실은 교대 방식이다. 초심자와 휴대폰으로 첫 네 타, 가림 전후, 떼기 시점을 확인한다.

**번외편 → 체리 특집**에 [동작별 연습과 16구간 플레이](docs/hanip/godot/cherry.mp4)를 넣었다. [입력과 판정](docs/ARCHITECTURE.md#체리-특집)을 확인한다. 화면 왕복으로 흔들기를 대신할 수 있다. Mac에서 모의 가속도 검사를 했고 iOS·Android 실기기에서 감도와 지연을 확인해야 한다.

콤보에 따라 [무대 조명이 바뀐다](docs/hanip/godot/stage-light-compare.png). [영상](docs/hanip/godot/stage-light.mp4)과 [조절값](docs/hanip/FEEL_TUNING.md)을 본다. [콤보 끊김, 제작실 피버, 특별 엔딩 영상](docs/hanip/godot/stage-break-ending.mp4)도 있다. macOS의 "동작 줄이기"가 켜져 있으면 게임 설정 "자동"에서 움직이는 효과가 꺼진다. 사용자 평가와 휴대폰 프레임 확인이 남았다.

[광고와 결제 화면](docs/hanip/godot/ads-flow.png)을 넣었다. 언제 어떻게 나오는지는 [기획](docs/hanip/MONETIZATION.md)에 있다. 실제 광고 SDK와 스토어 결제는 연결하지 않아 디버그 빌드에서만 시험 광고가 보인다.

[새 홈](docs/hanip/godot/broadcast-bands.png)에서 정규 방송과 예능 제작실을 바꾼다. [2막과 리믹스 27초](docs/hanip/godot/broadcast-twists.mp4)와 [속보 3종](docs/hanip/godot/broadcast-news.png)을 확인할 수 있다.

[칼박·피버·피니시 20초 영상](docs/hanip/godot/impact-finale.mp4)과 [조절 기준](docs/hanip/FEEL_TUNING.md)을 먼저 본다. 정규 5편과 리믹스는 모두 16구간이다. 제작실 네 방과 컷인, 강제 종영 화면도 연결돼 있다. 사람의 청음과 실기기 지연 점검은 남았다.

이전 이름은 “한입박자”와 “채널 쿵짝”이다. 기존 저장 기록과 호환되도록 파일의 `hanip` 표기와 앱 ID `com.channelkungjjak.game`을 유지한다.

2026년 12월 31일에 정리했다. **출시용 게임은 `godot/`에서 개발한다.** iPhone과 Android에서 시범을 보고 한 손으로 따라 하는 세로형 리듬게임이다. 다섯 편 모두 플레이할 수 있다. 다음에는 실제 휴대폰에서 소리와 터치가 맞는지 확인한다.

**지금 상태**는 [새 타이틀과 첫 방송 34.5초](docs/hanip/godot/first-beat.mp4), [TV 방송 선택 21초](docs/hanip/godot/title-tv.mp4)와 [실제 게임 비교표](docs/hanip/MENU.md)에서 본다. [기존 데모 1분 8초](docs/hanip/godot/demo.mp4)는 메뉴 변경 전의 다섯 편과 박자 맞추기를 보여 준다. 검사 내용은 [개발 일지](docs/hanip/DEVELOPMENT.md) 끝에 있다.

- 다섯 방송의 음악과 효과음을 [sound.py](scripts/sound.py)에서 수식으로 합성했다. **사람이 듣고 평가한 적이 없다.** 기계음처럼 들리는지 확인해야 한다.
- 판정은 `round.gd`에서만 정하고 `sound.gd`는 그 결과를 듣기만 한다. 헛친 만큼 시청률이 낮아진다.
- 설정과 [박자 맞추기](docs/ARCHITECTURE.md#박자-맞추기)를 넣었다. 실기기와 블루투스에서는 재지 않았다.
- 앱을 켜면 타이틀이 나오고, 누르면 레트로 TV 모양의 방송 선택으로 간다. 다이얼을 돌리거나 손잡이를 톡 누르면 채널이 바뀌고, 둘레의 눈금을 누르면 그 채널로 바로 간다. 여섯 번째 칸은 특집 리믹스다. 메뉴 음악은 같은 32초 반주에 멜로디만 바뀐다. 배색은 사용자가 고른 "밤 방송국"이다. 동작 줄이기가 켜져 있으면 미리보기와 전환 효과는 멈춘다.
- **본방의 위쪽 박자 점은 기본으로 숨긴다.** 뒤쪽 출연자의 예고 동작과 소리로 치고, 설정의 "본방 박자 점"으로 켤 수 있다. 연습에서는 늘 보인다.
- **대사 네 마디는 Inworld의 한국어 성우 Minji로 더빙했다.** 원본과 다른 후보, 약관 근거는 [더빙 기록](assets/voice/NOTES.md)에 있다. 성우를 바꾸려면 `assets/voice/pick/`의 파일을 바꾸고 `scripts/remix_sound.py`를 실행한다. "방송사고!"의 "방"이 또렷한지는 귀로 확인해야 한다. 출시 전에 계정을 닫은 뒤에도 쓸 수 있는지 Inworld에 묻고, 크레딧에 AI 음성이라고 적는다. 예전 macOS 음성은 사용권 때문에 쓰지 않는다.
- **예능 후반작업을 넣었다.** 본방 멘붕 컷인, 앙코르 강제 종영, 50% 미만 대참사 그림, 제작실 네 방이다. 구조는 [앱 구조](docs/ARCHITECTURE.md#예능-후반작업)에 있다. 새 소리는 사람이 듣지 않았고, 새 방 세 곳은 기존 제작실 엔딩 그림을 함께 쓴다.
- 최신 APK `hanip-ink.apk`에는 떡메치기 이후의 변경이 들어 있지 않다. 사용자가 말할 때까지 빌드하지 않는다.

**3번 방송**은 [찹쌀떡 떡메치기](docs/hanip/godot/mochi.mp4)다. [시험 창](scripts/preview-mochi.gd)은 본방 기록과 별도인 `user://try-all.cfg`를 사용한다. [작업 안내](docs/WORKFLOW.md)에 실행과 음원 갱신 명령이 있다.

**떡메치기 적용 전 화면**은 [다섯 편 비교](docs/hanip/godot/ink-lineup.png), [20초 연습 영상](docs/hanip/godot/ink.mp4), [초기 무대와 최종 무대 비교](docs/hanip/godot/ink-compare.png)에서 확인한다. [원화와 생성 프롬프트](docs/hanip/ART-PROMPTS.md)에 각 칸의 용도를 기록했다. [김밥 썰기](docs/hanip/godot/slice.png)에서 칼과 단면의 위치를 비교할 수 있다. `hanip-poses.apk`에는 김밥의 표면 무늬가 많았던 이전 그림이 들어 있다. `hanip-studio.apk`는 자세별 그림을 교체하기 전 중간본이다.

**앞선 변경**은 [구간 연습과 첫 박 안내 영상](docs/hanip/godot/practice.mp4), [네 편의 무대 동작 비교](docs/hanip/godot/cast.mp4), [연습 구간 추천](docs/hanip/godot/retry.png)이다. 떡메치기 적용 전 테스트 빌드는 `godot/build/hanip-ink.apk`와 서명 전 `godot/build/ios-ink/Hanip.app`이다. 이전 `hanip-test.apk`에는 구간 연습이 없다. [개발 일지](docs/hanip/DEVELOPMENT.md) 마지막 항목에서 이번에 검증한 범위를 확인한다.

> **같은 Mac의 기존 작업 폴더를 열어야 한다.** 인계 시점에 Git이 추적하는 파일은 초기 기획서 PDF와 DOCX 두 개뿐이다. Godot 게임, 웹 체험판, 그림, 소리, 테스트와 이 문서는 아직 커밋하지 않았다. 새로 복제하거나 별도 작업 트리를 만들면 이 파일들이 따라오지 않는다.

## 새 세션에 붙여 넣을 문장

> 이 폴더의 HANDOFF.md와 README.md를 먼저 읽고 테레비트 개발을 이어가자. Godot 4.8과 GDScript가 출시 기준이고 웹 체험판은 비교용이야. 기존 미커밋 파일을 보존하고 먼저 현재 상태를 확인해 줘. 지난번에 확인한 것과 이번에 직접 확인한 것을 구분해 줘. 기획 결정이 필요하면 추천안과 이유를 먼저 말하고 한 번에 하나씩 물어봐 줘. 변경할 때마다 관련 문서와 개발 일지도 한국어로 갱신해 줘.

## 1. 지금 바로 확인하기

아래 경로에서 ` Dev.` 앞의 공백도 폴더 이름에 들어간다.

```sh
cd '/Users/jaeung2/Desktop/ Dev./Study/x_game'
git status -sb
git ls-files
./scripts/run-godot.command --headless --script res://tests/test.gd
./scripts/run-godot.command --headless --script res://tests/stage_test.gd
./scripts/run-godot.command --headless --script res://tests/art_test.gd
./scripts/run-godot.command --headless --script res://tests/sound_test.gd
./scripts/run-godot.command --headless --script res://tests/tempo_test.gd
./scripts/run-godot.command --headless --script res://tests/remix_test.gd
./scripts/run-godot.command --headless --script res://tests/broadcast_test.gd
node --test tests/rhythm.test.cjs
./scripts/run-godot.command
```

마지막 명령은 게임을 연다. 편집기를 열 때는 `./scripts/run-godot.command --editor`를 쓴다. 마우스나 스페이스바로 누르고 떼며 Esc로 멈추거나 이어 간다. 게임 실행에 웹 서버는 필요 없다.

- [Godot 플레이 영상 10초](docs/hanip/godot/pudding.mp4)에서 푸딩 편의 마지막 박자, 시청률 100%, 특별 엔딩과 결과를 볼 수 있다. Mac에서 입력을 자동으로 넣어 렌더링하고 게임 소리를 따로 맞췄다.
- [방송 선택](docs/hanip/godot/menu-compare.png)에서 [플레이](docs/hanip/godot/tap.png), [결과](docs/hanip/godot/retry.png), [기념 앨범](docs/hanip/godot/album.png)으로 이어진다.
- [비교용 웹 체험판](docs/hanip/hanip-play.html)은 그림과 소리를 포함한다. [다섯 편 미리보기](docs/hanip/lineup.gif)는 웹 버전이다.

## 2. 어디까지 결정했나

| 결정 | 다음 작업에서 유지할 점 |
| --- | --- |
| 게임 방향 | 작은 방송국의 신입 PD가 짧은 방송을 진행한다. 긴 세계관 설명 없이 첫 화면에서 바로 동작을 보고 따라 한다. |
| 조작 | 세로 화면에서 한 손으로 누른다. 사물의 움직임이 입력 시점을 알려 준다. 두 푸딩이 나와도 좌우를 따로 누를 필요가 없다. |
| 그림과 움직임 | 푸딩, 찹쌀떡, 김밥에는 얼굴을 넣지 않는다. 앞에서는 숟가락이 박자를 알려 주고 뒤에서는 요리사가 움직인다. 출렁임은 성공 반응이다. 주방 편의 손그림 질감을 다른 방송에도 이어 간다. |
| 성장과 수집 | 시청률로 다음 방송을 열고 방송별 스티커와 특별 엔딩을 모은다. 다섯 장을 모두 모으면 단체 사진이 열린다. |
| 기술 | 웹에서 조작과 연출을 먼저 확인한 뒤 Godot 4.8 표준판과 GDScript를 선택했다. App Store와 Google Play 출시를 목표로 한다. |
| 협업 | 결정이 필요한 질문은 추천 이유와 함께 하나씩 다룬다. 움직임을 바꿨을 때는 실제 게임에서 확인할 영상이나 캡처를 남긴다. |

[초기 PDF](docs/hanip/hanip-motion-plan.pdf)와 [편집용 DOCX](docs/hanip/hanip-motion-plan.docx)는 움직임과 콘티를 참고하는 자료다. 당시 제안한 Unity 이식, 32초 연습판, 20개 판정, 96 BPM 모드는 현재 구현과 다르다. 현재 기준은 [방송별 기획과 그림](docs/hanip/DESIGN.md), [앱 구조](docs/ARCHITECTURE.md)와 실제 Godot 코드에서 확인한다.

## 3. 현재 한 판의 흐름

첫 방송은 푸딩이다. 잠긴 방송도 자동 보기로 볼 수 있다. 직접 플레이한 기록만 저장하며, 다섯 편이 열리면 선택한 채널부터 한 바퀴 이어서 할 수 있다.

- 열린 방송에서 연습을 누르면 3·2·1 준비음 뒤에 한 구간(약 4초)만 따라 한다. 단편 결과에서는 감점이 가장 큰 구간을 추천한다. 기록과 보상은 본방에서만 바뀐다. 쉬는 박, 누르기, 떼기와 연습 추천 방식은 [앱 구조](docs/ARCHITECTURE.md)를 참고한다.
- 한 편은 약 1분이고 빠르기가 다르다. 푸딩 114 BPM(63초), 직장인 110(65초), 찹쌀떡 120(60초), 펭귄 124(58초), 김밥 128(56초)이다. 네 박 준비 후 시범 네 박과 응답 네 박을 14번 반복하고 마지막 네 박에 결말을 보여 준다. 푸딩은 마지막 두 번을 두 박짜리 네 번으로 나눠 16구간이다. 메뉴 음악과 미리보기는 120 BPM이다.
- 입력 오차가 55ms 이내면 5점, 55ms를 넘고 120ms 이내면 3점이다. 응답 중 불필요한 탭은 2점을 뺀다. 100점으로 환산해 이 점수는 기록에만 남는다. **별은 시청률 50%, 70%, 90%에 켜진다.** 딱 맞춘 비율은 결과에서 따로 보여 준다.
- 시청률은 `성공 ÷ (전체 동작 수 + 헛친 수)`다. 콤보는 시청률에 넣지 않는다. 살짝 빗나간 탭 하나는 놓침과 헛침이 함께 생겨도 한 번의 실수로 센다. 웹 체험판은 예전 식(성공 75%, 콤보 25%)을 그대로 쓴다. **50%에 다음 방송, 70%에 스티커, 90%에 특별 엔딩**이 열린다. 추가 탭 없이 전부 성공 판정으로 이어 가면 딱 맞춘 비율이 낮아도 시청률 100%가 된다.
- 앱은 `user://broadcast-v1.cfg`에 방송별 최고 점수, 최대 콤보, 최고 시청률, 딱 맞춘 최고 횟수와 왕관을 따로 저장한다. 웹의 예전 40% 만점 기록을 2.5배로 읽는 처리는 브라우저에만 있다. 앱으로 기록을 가져오거나 기기 간에 동기화하는 기능은 없다.
- 설정에서 동작 줄이기를 자동·켬·끔으로 바꾼다. 일반 결말은 마지막 응답이 끝나면 나온다. 직접 플레이로 시청률 90% 이상을 얻으면 특별 엔딩이 나온다. 에디터와 디버그 빌드에서 직접 마친 방송의 결과 오른쪽 위에 **박자 리포트**가 있다. 리포트는 저장하지 않는다.

## 4. 무엇을 어디서 고칠까

| 작업 | 먼저 열 파일 | 함께 확인할 점 |
| --- | --- | --- |
| 프로젝트와 화면 | [project.godot](godot/project.godot), [main.tscn](godot/main.tscn), [main.gd](godot/game/main.gd) | main은 안전 영역과 입력, [ui](godot/game/ui)는 화면, clock_controller는 시간, result_view의 `finish`는 결과를 담당한다. |
| 소리 | [sound.gd](godot/game/sound.gd), [sound.py](scripts/sound.py) | 본방 10곡은 Ogg Vorbis, 메뉴는 WAV다. [세 생성기와 싱크 검사](docs/WORKFLOW.md)를 참고한다. `mochi-sound.cjs`와 `godot-assets.cjs`는 옛 소리로 덮어쓰므로 실행하지 않는다. |
| 박자 맞추기 | [tuner.gd](godot/game/tuner.gd), [tempo.gd](godot/game/tempo.gd) | 보정은 [clock_controller.gd](godot/game/clock_controller.gd)가 맡는다. 실기기와 블루투스 확인이 남았다. |
| 박자와 판정 | [shows.json](godot/game/shows.json), [round.gd](godot/game/round.gd) | 박자표와 시범 음원을 함께 맞춘다. 누르기와 떼기는 각각 한 동작이다. |
| 그림과 동작 | [stage.gd](godot/game/stage.gd), [cast.gd](godot/game/cast.gd), [beats.gd](godot/game/ui/beats.gd), [앱 그림](godot/art/) | `pose`가 예고와 반동을 나눈다. 주방, 다른 방송, 관객을 각각 그린다. |
| 점수와 앨범 | [records.gd](godot/game/records.gd), [main.gd](godot/game/main.gd) | 보상 조건을 바꾸면 화면 안내, 결과, 앨범, 테스트까지 확인한다. |
| 빌드와 자동 검사 | [내보내기 설정](godot/export_presets.cfg), [검사 코드](godot/tests/test.gd), [작업 안내](docs/WORKFLOW.md) | 로컬 엔진과 내보내기 도구는 별개다. 이번 빌드에 쓴 JDK와 템플릿은 임시 경로에 있었다. |
| 웹 비교판 | [index.html](index.html), [웹 소스](src/), [묶음 생성 스크립트](scripts/pack.cjs) | 웹을 수정하면 `node scripts/pack.cjs`로 단일 HTML을 다시 만든다. |

**자료 변환 시 주의한다.** [godot-assets.cjs](scripts/godot-assets.cjs)를 실행하면 웹의 `src/rhythm.js`와 `src/scenes.js` 등을 읽어서 앱의 방송 목록, 그림과 음원을 덮어쓴다. 평소 게임을 실행할 때는 필요 없다. 앱에서만 편집한 파일이 있는지 먼저 비교한다. 3번 방송은 웹에서 스트레칭, 앱에서 떡메치기다.

## 5. 확인한 범위와 남은 문제

| 항목 | 2026년 12월 31일 기준 |
| --- | --- |
| Mac | 게임 437개, 박자 77개, 소리 65개, 무대 75개, 그림 52개, 리믹스 67개, 편성·그래프·2인 26개, 앙코르·제작실 26개, 웹 22개가 통과했다(22시 25분 코드). 새 음원의 시범음과 판정 시각은 0.1ms 안에서 맞는다. 빠르기를 바꾸기 전 60초 재생에서 게임 시계와 음악의 차이는 0.2ms 넘게 벌어지지 않았다. 푸딩 연습은 실제 시간으로도 자동 입력 두 번을 확인했다. |
| 테스트 종료 | 이전 검사 20회 중 3회에 마지막 MP3 재생 객체가 남았다. 테스트에서 게임을 먼저 해제하고 다섯 재생 객체의 해제를 확인하도록 바꿨다. 이번 5회에서도 경고가 재현되지 않았다. |
| Android | 떡메치기 적용 전 ARM64 디버그 빌드는 `godot/build/hanip-ink.apk`다. v2와 v3 서명을 확인했다. 실기기 설치와 Google Play용 AAB는 남아 있다. |
| iOS | 떡메치기 적용 전 `godot/build/ios-ink/Hanip.app`은 Xcode 26.6으로 빌드한 서명 없는 기기용 ARM64 앱이다. 설치에는 서명이 필요하다. 내보낸 뒤 [정리 스크립트](scripts/clean-ios-usage.sh)로 빈 권한 설명 세 개를 제거했다. 이전 시뮬레이터 ARM64 링크 실패는 재검사하지 않았다. |
| 배포 | 앱 ID는 `com.channelkungjjak.game`이다. 현재 푸딩 아이콘은 임시다. Apple 팀, 서명, 배포 자료를 확정하지 않았다. |

## 6. 다음 작업 제안

1. **실기기에서 박자를 확인한다.** Android 디버그 APK부터 확인하고, Apple 팀과 기기를 사용할 수 있을 때 iPhone에서도 확인한다. [실기기 기록표](docs/WORKFLOW.md#실기기-확인-기록)에 기종, 소리 출력 방식, 빠름과 늦음, 복귀 결과를 남긴다. 측정 전에는 보정값을 정하지 않는다.
2. **첫 플레이를 관찰한다.** 푸딩 4.2초의 ‘한 박 쉬고’와 4.7초의 첫 동작, 직장인의 두 박 쉼, 떡을 떼는 시점을 처음 보는 사람이 구별하는지 확인한다. 연습 후 원래 결과로 돌아가고, 앱 복귀 때 준비음과 시범이 자연스럽게 이어지는지도 확인한다.
3. 화면이나 판정을 바꾼 뒤 [개발 일지](docs/hanip/DEVELOPMENT.md)에 변경 이유, 검사 결과, 확인하지 못한 부분을 덧붙인다. 실행법은 [작업 안내](docs/WORKFLOW.md), 게임 규칙은 [앱 구조](docs/ARCHITECTURE.md), 최근 상태와 다음 할 일은 이 문서에 반영한다.

## 7. 브랜치와 보존 상태

이전 DEADFEED 작업은 로컬 `legacy` 브랜치의 `736a782`에 보관돼 있다. `main`에서 `6d184b0`으로 옛 작업을 정리했고 `b26aa30`에서 기획서를 병합했다. 마지막으로 확인한 로컬 `origin/main`은 `b66935a`이고 로컬 `main`이 두 커밋 앞선다. 원격 서버의 최신 상태는 이번에 조회하지 않았다.

브랜치를 바꾸거나 작업 폴더를 정리하기 전에 `git status -sb`와 `git ls-files`를 확인한다. 추적되지 않은 게임 파일은 `git diff`에 나타나지 않는다. `godot/build/`의 로컬 엔진과 빌드 결과, `godot/.godot/`의 캐시는 무시 목록에 들어 있다. 인계 문서를 정리하면서 커밋이나 푸시는 하지 않았다.
