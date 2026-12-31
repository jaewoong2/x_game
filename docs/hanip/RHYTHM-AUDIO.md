# 채널 쿵짝 소리 비교

[51초 MP3](godot/rhythm-ab.mp3) · [스테레오 WAV](godot/rhythm-ab.wav)

각 구간은 기존 버전 → 새 버전 순이다. Godot 4.8에서 같은 구간을 정시 입력으로 녹음했다. 기존 버전은 자동 보기로, 새 버전은 앞 구간부터 콤보를 쌓은 뒤 입력을 모의해 관객 반응까지 담았다. 두 녹음 모두 반주와 판정 효과음만 재생했다. 메뉴, 진행자 목소리, 컷인은 제외했다. 비교용으로 구간의 길이를 맞추고 끝을 짧게 줄인 뒤 전체에 같은 음량 배율을 적용했다.

| 방송 | 기존 시작(초) | 수정 시작(초) | 달라진 소리 |
|---|---:|---:|---|
| 푸딩 | 0.00 | 4.38 | 접시가 먼저 울리고 푸딩이 튕긴다. |
| 직장인 | 9.10 | 13.57 | 종이와 책상이 부딪힌 뒤 짧게 올라간다. |
| 찹쌀떡 | 18.38 | 22.50 | 나무가 울리고 꾹 누른 동안 반 박마다 떡이 늘어난다. |
| 펭귄 | 26.95 | 30.94 | 손뼉을 앞세우고 교대 호루라기를 줄였다. |
| 김밥 | 35.28 | 37.33 | 네 번 연달아 썰 때 교대 종과 북이 겹치지 않는다. |
| 리믹스 | 39.73 | 41.79 | 푸딩에서 펭귄으로 넘어갈 때 리모컨이 교대 신호를 대신한다. |
| 김밥 마지막 타 | 44.19 | 47.28 | 정적 뒤에 성공하면 큰북과 종이 폭죽이 겹친다. |

## 참고한 구현

- [osu!의 HitSampleInfo](https://github.com/ppy/osu/blob/fbbb469a0f91864804a1bd2b1f39a03b020a8add/osu.Game/Audio/HitSampleInfo.cs#L18-L38)는 기본 타격과 박수, 마무리 등을 구분한다. 여기서는 사물 소리, 멜로디, 칼박의 배음, 관객과 피니시를 따로 재생한다.
- [PolyrhythmMania의 SoundInterface](https://github.com/chrislo27/PolyrhythmMania/blob/eea17922ad74af858a4fab2016c901ab47fcd98d/core/src/main/kotlin/polyrhythmmania/engine/SoundInterface.kt#L132-L170)는 같은 효과가 겹치는 것을 제어한다. 이 게임에서는 판정기가 같은 실수에 붙인 `same` 표시로 두 번째 소리를 거른다. 프레임이 달라도 적용된다.
- [LegionGames의 Conductor](https://github.com/LegionGames/Conductor-Example/blob/00278f1164626e7c1d6298d8b64c401491e8622f/Scripts/Conductor.gd#L23-L40)는 출력 지연을 감안한 위치에서 박을 구한다. 본방은 기존 단조 시계를 유지했다. 엇박과 구절 끝은 채보에서 읽고 시범과 응답에 같은 강약을 적용한다.

외부 게임의 음원이나 악보를 가져오지 않았다. [새 효과음 재료](../../assets/foley/NOTES.md)와 기존 프로젝트의 합성기 및 곡을 사용했다.

## 조절하는 곳

- `scripts/sound.py`의 `arrange`에서 시범과 응답 직전 12ms부터 반주를 낮추고 접점 후 105ms까지 복원한다. `demo`와 `godot/game/sound.gd`의 `accent_db`는 엇박을 2.5dB 줄인다. 특집도 이 편곡 함수를 사용한다.
- 정규 방송과 특집의 수동 플레이에서 15콤보부터 정확히 맞힌 응답 끝에 박수를 얹는다. 25콤보부터 5dB 커진다. 연습, 자동 보기, 마지막 폭죽에는 겹치지 않는다.
- [음원 갱신 절차](../WORKFLOW.md)에 따라 임시 폴더에서 먼저 만든다. `python3 scripts/check_broadcast_audio.py`는 실제 배포용 파일의 첫 접점, 시범 위치, 정적을 검사한다. `sh .agents/skills/hanip-rhythm/scripts/check.sh`로 판정과 재생을 함께 확인한다. 파일 시각에는 터치, 스피커, Bluetooth 지연이 포함되지 않는다.
