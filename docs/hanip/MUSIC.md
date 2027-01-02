# 테레비트 배경음악

새 곡을 기획할 때는 [작곡 스킬과 〈달빛 떡방앗간〉 비교 사례](BGM.md)를 본다.

찹쌀떡·김밥의 본방 곡은 [새 음악](MUSIC-V2.md)으로 바뀌었다. 아래 설명은 푸딩·펭귄 원곡과 찹쌀떡·김밥의 이전 편곡, 메뉴, 리믹스, 제작실, 야구에 해당한다.

[97초 비교 MP3](godot/music-ab.mp3) · [스테레오 WAV](godot/music-ab.wav) · [이전 효과음 비교](RHYTHM-AUDIO.md)

각 줄에서 같은 구간을 이전 버전, 새 버전 순으로 들을 수 있다. 타이틀은 반주와 숟가락 루프를 합쳤다. 나머지는 Godot 4.8의 마스터 버스에서 반주와 응답을 함께 녹음했다. 같은 채보에 정시 입력을 넣고 진행자 대사와 화면 컷인은 뺐다. 시작 여백과 구간 길이를 맞추고 끝을 짧게 페이드한 다음 모든 구간에 같은 음량 배율을 적용했다.

| 구간 | 이전 시작(초) | 새 버전 시작(초) | 들어볼 부분 |
|---|---:|---:|---|
| 타이틀 | 0.00 | 4.16 | 피아노와 플루트가 숟가락 사이를 채운다. |
| 푸딩 | 8.54 | 15.02 | 네 박의 도입부 뒤에 보사노바 기타와 셰이커가 이어진다. |
| 직장인 | 21.71 | 26.24 | 걷는 베이스 위로 하이햇이 스윙하고 스네어가 살짝 늦게 온다. |
| 찹쌀떡 | 30.98 | 35.14 | 장구와 짧게 끊은 저음 사이에서 떡이 늘어난다. |
| 펭귄 | 39.52 | 43.55 | 엇박 기타에 관악기와 손뼉이 답한다. |
| 김밥 | 47.80 | 51.71 | 매 박의 킥 위에서 베이스가 옥타브를 오간다. |
| 특집 리믹스 | 55.84 | 59.75 | 화음이 이어지는 동안 방송과 악기가 교대한다. |
| 음향실 | 63.88 | 67.91 | 짧게 끊는 펑크 기타 사이로 삐 소리가 들어온다. |
| 자막실 | 72.16 | 76.39 | 행진 리듬 위에서 키를 누르고 떼는 소리가 이어진다. |
| 컷인실 | 80.84 | 85.14 | 하프타임 스네어와 짧은 저음이 공간을 남긴다. |
| 제작실 리믹스 | 89.65 | 93.62 | 키보드에서 해골로 넘어가면 시범 악기와 반주도 함께 바뀐다. |

## 작곡과 구현

- [Berklee의 게임 음악 작곡 해설](https://online.berklee.edu/takenote/scoring-for-games-top-techniques-for-composing-music-for-interactive-media/)에서 다룬 반복과 편곡의 변화를 참고했다. 정규 방송마다 여덟 마디 주제를 새로 쓰고 입력 수에 맞춰 음을 골랐다. 도입부를 뺀 15~16마디에는 악기를 덜어내고 17마디에 첫 주제를 다시 들려준다.
- [Northforge의 Godot 구현](https://github.com/Northforge-Interactive/adaptive-music-godot/blob/329aa7aa54985a15f3959788c62cc4cd3a3a2514/adaptive_music_player.gd#L154-L171)처럼 여러 악기가 같은 박을 유지하도록 했다. 메뉴의 반주와 다섯 멜로디는 120 BPM, 32초로 길이를 맞췄다. 본방은 마디마다 바뀌는 반주를 미리 믹스해 곡당 Ogg 한 개로 저장한다.
- [리듬 세상 개발진 인터뷰](https://iwataasks.nintendo.com/interviews/ds/rhythm-heaven/0/2/)에서 강조한 즉각적인 입력 피드백을 살렸다. 반주 악기만 박에서 조금 움직인다. 시범은 채보 시각에 두고 응답 멜로디는 플레이어가 맞힐 때 연주한다. BPM, 판정 범위와 채보는 그대로다.

선율과 리듬은 [밴드 편곡 코드](../../scripts/house_band.py)에 있다. 외부 게임의 곡과 음원은 사용하지 않았다. [악기 샘플 13개](../../assets/band/NOTES.md)와 프로젝트의 합성 악기, 기존 효과음을 썼다.

## 다시 만들기

[음원 갱신 절차](../WORKFLOW.md)에 따라 numpy, soundfile 0.13 이상과 FFmpeg를 준비한다. 저장소 루트에서 임시 폴더로 렌더한다.

```sh
out="$(mktemp -d)"
python3 scripts/sound.py "$out"
python3 scripts/remix_sound.py "$out"
python3 scripts/studio_sound.py "$out"
```

세 생성기는 음악과 별개인 효과음도 만든다. 이번 편곡에서 함께 반영한 파일은 `show0~9.ogg`, `tune*.json`, `hit0~4.wav`, `tune0~4.wav`, `pop.wav`, `stretch.wav`, `menu*.wav`, `title.wav`다. 이전 MP3는 내보내기에서 제외된다.

```sh
./scripts/run-godot.command --headless --import
python3 scripts/check_broadcast_audio.py
./scripts/run-godot.command --headless --script "$PWD/scripts/check_audio_sync.gd"
sh .agents/skills/hanip-rhythm/scripts/check.sh
```

이번 Ogg 10곡은 디코딩 후 −17.1~−17.0 LUFS다. 정규 방송과 특집의 시범 266개를 원래 타격 파형과 대조했다. 10곡에서 세 위치씩 바로 찾아간 재생 결과도 처음부터 재생한 결과와 비교했다. 실제 기기의 터치 및 출력 지연은 이 검사에 포함되지 않는다.
