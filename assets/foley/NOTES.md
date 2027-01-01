# 테레비트 타격음 재료

2027-01-01에 OpenAI Sound로 만든 12초 분량의 효과음에서 여섯 부분을 잘랐다. 원본은 48 kHz 스테레오다. 두 채널의 평균을 내고 44.1 kHz 16비트 모노로 변환했다. 아래 파일은 `scripts/sound.py`가 읽는 편집용 소스다. 게임은 합성한 결과만 불러온다.

| 파일 | 원본 시작 지점 | 길이 | 용도 |
|---|---:|---:|---|
| china.wav | 596 ms | 120 ms | 푸딩 접시에 닿는 숟가락 |
| paper.wav | 2432 ms | 68 ms | 직장인 서류의 바스락거림 |
| stamp.wav | 2618 ms | 128 ms | 책상에 내려찍는 소리 |
| mallet.wav | 4813 ms | 170 ms | 떡메의 나무 울림 |
| clap.wav | 7202 ms | 100 ms | 펭귄 손뼉과 관객 박수 |
| crack.wav | 10803 ms | 89 ms | 김밥의 바삭한 끝소리 |

## 김밥과 떡메치기

OpenAI Sound로 따로 만든 3.5초 원본 두 개는 `kitchen/`에 있다. 두 번째 타격을 모노로 합쳐 피크를 0.95로 맞추고 44.1 kHz, 16비트로 변환했다.

| 파일 | 원본과 시작 지점 | 길이 | 용도 |
|---|---:|---:|---|
| gimbap_slice.wav | slice 1979 ms | 132 ms | 김을 가르는 소리와 도마에 닿는 칼 |
| mochi_pound.wav | pound 2363.75 ms | 200 ms | 찹쌀떡을 찧을 때 나무 절구가 울리는 소리 |

`scripts/sound.py`에서 타격과 떼기 소리를 만들고 `scripts/new_songs.py`에서 응답 악기와 2인용 시범을 맞춘다. 리믹스 시범은 `scripts/remix_sound.py`에서 다시 만든다.

## 야구 생중계 재료

같은 날 Codex의 Sound로 만든 원본은 `ballpark/`에 있다. 아래 구간을 모노 44.1 kHz로 잘랐고 `scripts/ballpark.py`가 읽는다. 타격음 세 개는 첫 접점 0.3 ms 앞에서 시작한다.

| 파일 | 원본과 시작 지점 | 길이 | 용도 |
|---|---:|---:|---|
| park_bat.wav | bat 5154 ms | 160 ms | 타격음의 중심 |
| park_snap.wav | bat 1955 ms | 120 ms | 타격음의 밝은 첫 소리 |
| park_knock.wav | bat 3552 ms | 140 ms | 타격음의 낮은 나무 울림 |
| park_glove.wav | glove 426 ms | 160 ms | 놓친 공이 글러브에 꽂히는 소리 |
| park_crowd.wav | crowd 180 ms | 5600 ms | 관중 바탕, 환호, 결과 음악 |
| park_groan.wav | groan 120 ms | 2100 ms | 실패 결과의 탄식 |
| park_organ_c4.wav | organ 16 ms | 1000 ms | 오르간 낮은 음역 |
| park_organ_c5.wav | organ 3003 ms | 1450 ms | 오르간 높은 음역 |

`paper.wav`와 `stamp.wav`는 직장인 편에서 쓰던 재료다.

## 편집실과 카메라실 재료

`studio/`에 있는 Freesound의 미리 듣기 ogg다. 모두 CC0라 상업용으로 쓸 수 있고 출처를 적지 않아도 된다. 파일 이름이 Freesound 번호다. `scripts/studio_sound.py`가 잘라 쓴다.

| 파일 | 내용 | 만든 이 | 용도 |
|---|---|---|---|
| [397608](https://freesound.org/people/swordofkings128/sounds/397608/) | 가위로 종이 자르기 | swordofkings128 | 가위질의 '싹' |
| [436768](https://freesound.org/people/Kiyoshiakira/sounds/436768/) | 빠른 가위질 아홉 번 | Kiyoshiakira | 날이 닫히는 '둑' |
| [437633](https://freesound.org/people/SamuelGremaud/sounds/437633/) | 종이를 길게 써는 소리 | SamuelGremaud | 통편집하는 동안 |
| [338219](https://freesound.org/people/cabled_mess/sounds/338219/), [338220](https://freesound.org/people/cabled_mess/sounds/338220/) | 필름 카메라의 1/4초 셔터 | cabled_mess | '찰칵'. 두 막 사이를 52ms로 좁혔다 |
| [170139](https://freesound.org/people/jgrzinich/sounds/170139/) | 필름을 감고 셔터 누르기 | jgrzinich | 가만히 기다리는 동안 |

책상을 두드리는 `stamp.wav`의 낮은 쪽을 작게 받친다.
