# 테레비트 연주곡 레퍼런스

[작곡 스킬](../../.agents/skills/hanip-bgm/SKILL.md) · [기존 밴드 편곡](MUSIC.md) · [찹쌀떡·김밥 생성 방식](MUSIC-V2.md)

## 〈달빛 떡방앗간〉

[60초 연주곡 듣기](godot/bgm/Moonlit-Mochi.mp3) · [48초 비교 듣기](godot/bgm/Mochi-ABC.mp3)

찹쌀떡 1인용의 120 BPM과 4/4박자를 유지하며 OpenAI Sound로 만든 오리지널 연주곡 시안이다. 게임에 들어 있는 곡은 〈달밤 장단 힙합〉이다. 아래 시간표는 새 곡을 만들 때 지정한 편곡 의도다.

| 시각 | 마디 수 | 음악과 동작 |
|---|---:|---|
| 0~2초 | 1 | 피아노로 첫 박을 잡고 떡메를 들어 올린다. |
| 2~18초 | 8 | 피아노가 짧게 묻고 가야금이 빈 곳에 답한다. 두 번째에는 끝을 바꾼다. |
| 18~34초 | 8 | 현악기가 긴 선율을 맡는다. 떡을 늘이는 동작과 겹칠 때 짧은 음을 덜어낸다. |
| 34~50초 | 8 | 처음의 주제를 되돌려 현악기와 베이스로 넓힌다. |
| 50~58초 | 4 | 두 박 단위로 짧아진 동작에 악기들이 응답한다. 마지막 입력은 57.5초다. |
| 58~60초 | 1 | 마지막 화음을 남기고 마친다. |

비교 파일은 첫 준비 마디 다음 8마디를 세 번 연결했다. 세 구간을 각각 −19 LUFS에 맞췄다.

| 비교 시작 | 구성 | 확인할 질문 |
|---|---|---|
| 0초 | 기존 1인용 Ogg와 내장 안내음 | 손을 놓았을 때 어떤 선율이 남는가? |
| 16초 | 같은 Ogg에 떡메와 가야금 응답 18회 | 내가 칠 때 악기가 어떤 빈자리를 채우는가? |
| 32초 | 새 곡에 같은 박의 준비·입력 신호와 떡메 18회 | 선율이 이어져도 다음 동작과 성공을 구별할 수 있는가? |

비교용으로 합성한 파일이다. 관중이나 진행자 등 실플레이의 전체 믹스는 포함하지 않았다. 새 곡에는 기존 가야금 응답을 중복해서 넣지 않았다. 실제 적용 전에는 새 화성에 맞는 성공음, 마지막 입력 전 정적, 모드별 시범과 실기기 지연을 확인한다.

### 같은 방법으로 다른 편을 설계하기

아래는 편곡 아이디어다. 어떤 악기가 질문하고 어느 소리가 답하는지를 편마다 바꾼다.

| 장면 | 첫 음악적 동작 | 정타와 후렴에서 달라질 점 |
|---|---|---|
| 푸딩 112 BPM | 보사노바 기타의 엇박에 피아노가 짧게 답한다. | ‘탱·글’과 숟가락이 들리도록 피아노를 쉬고, 후렴에서 플루트가 선율을 잇는다. |
| 야구 114 BPM | 오르간이 응원 리듬을 제시하고 관악기가 받는다. | 방망이 직전 관악기를 끊고 타격 뒤 관중과 함께 다시 들어온다. |
| 펭귄 124 BPM | 짧은 기타와 길게 미끄러지는 신스가 교대한다. | 접점은 짧게, 미끄러지는 구간은 길게 둔다. |
| 김밥 140 BPM | 옥타브 베이스 위에 짧은 건반 주제를 올린다. | 칼질 연타 중에는 고음 장식을 줄이고 후렴의 전조에 응답음도 맞춘다. |

## 참고한 제작 자료

- [리듬스타 OST SHK Edition](https://music.bugs.co.kr/album/221665)에는 게임판, 새 연주판, 보컬판이 있다. 테레비트도 음악만 듣는 판과 실제 동작이 들어간 판을 구분해서 검토한다.
- [리듬 세상 Wii 제작진 인터뷰](https://iwataasks.nintendo.com/interviews/wii/rhythmheavenfever/0/3/)와 [DS 제작진 인터뷰](https://iwataasks.nintendo.com/interviews/ds/rhythm-heaven/0/2/)를 바탕으로 끝나고 기억나는 구절과 누른 직후의 반응을 따로 확인한다.
- [Berklee Online 게임 음악 강의](https://online.berklee.edu/takenote/scoring-for-games-top-techniques-for-composing-music-for-interactive-media/)는 상호작용에 따라 어떻게 음악을 바꿀지 검토할 때 참고한다. 고정 길이 방송에서는 마디별 편곡을, 임의 코스에서는 이번 판에 예약되는 신호를 구분한다.

## 프로젝트에 설치한 외부 스킬

| 원본과 고정 버전 | 설치한 내용 | 적용 지점 |
|---|---|---|
| [Sora · codex-game-music-skill](https://github.com/sora16bit/codex-game-music-skill/tree/f4e58aff8ced7fca49b644288a08364fa5f3d5fc/skills/compose-game-music) | [compose-game-music](../../.agents/skills/compose-game-music/SKILL.md) | 장면, 동작, 반복과 효과음 점검 |
| [Terry Jia · music-composition-skills](https://github.com/jtydhr88/music-composition-skills/tree/e283141babb8806f2798d5fd2d9e833e75c1bd26/plugins/music-composition/skills) | [mc-melody](../../.agents/skills/mc-melody/SKILL.md), [mc-arrangement-arch](../../.agents/skills/mc-arrangement-arch/SKILL.md), [mc-texture-layering](../../.agents/skills/mc-texture-layering/SKILL.md) | 선율의 문답, 구간의 대비, 소리가 겹칠 때 악기의 역할 조정 |

각 폴더에 원본 MIT 라이선스를 포함했다. Sora의 MIDI 데모 생성기와 해당 안내는 제외했고 프로젝트 작업 범위를 따르도록 도입부와 수정 안내를 조정했다. Terry Jia의 세 모듈은 원문과 부속 참고 문서를 그대로 사용한다. 외부 스킬은 작곡과 검토에 쓰는 문서다. 시안의 음원은 별도로 생성하며 외부 게임 음원을 포함하지 않는다.
