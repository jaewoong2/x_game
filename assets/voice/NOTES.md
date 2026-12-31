# 채널 쿵짝 대사 더빙

게임 적용본은 간다·시청률 대박·황금시간대에 Minji를 쓰고, 방송사고만 받아쓰기가 맞은 Yoona의 3번 테이크를 쓴다. 아래 비교용 원본과 `pick/`은 그대로 유지했다. 실제 청음은 아직 필요하다.

2026-12-31. 네 마디를 Inworld의 한국어 성우 세 명으로 새로 합성했다. 추천은 Minji이고 `pick/`에 넣었다. 소리를 직접 들은 사람은 아직 없다. 마지막 선택은 `compare.wav`를 듣고 한다.

## 성우와 모델
- 모델: `inworld-tts-2-flash`, 세 성우 모두 Inworld 기본 제공 목소리(복제 음성 아님)
- Inworld 목록의 한국어 성우는 Minji, Yoona, Hyunwoo, Seojun 네 명이었다. Seojun은 낮고 권위 있는 안내 방송 목소리라 뺐다.
- 성우마다 마디별로 3번씩, 모두 36번 뽑았다(말하기 속도 1.0, 1.3, 1.5). 보낸 글은 대사뿐이다.

| 성우 | Inworld 설명 | compare.wav 시작 |
| --- | --- | --- |
| Minji | 젊은 여성, 활기차고 통통 튐 | 0.0초 |
| Yoona | 중년 여성, 부드럽고 차분함 | 4.3초 |
| Hyunwoo | 중년 남성, 공손하고 차분함 | 8.4초 |

`compare.wav`는 12.0초다. 성우마다 간다! → 시청률 대박! → 황금시간대! → 방송사고! 순서이고 사이는 모두 0.5초다.

## 파일
44.1kHz, 모노, 16bit. 평균 크기는 A 가중 RMS다. 첫소리는 모두 10ms 안에 나온다.

| 파일 | 대사 | 길이 / 최대 | 최고점 | 평균 크기 | 테이크 | 다듬은 것 | 받아쓰기 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Minji/vo_go.wav | 간다! | 0.316초 / 0.32초 | -5.0 dBFS | -17.0 dB | 3번, 속도 1.5 | tail -45ms, tempo x1.098 | 간다 (맞음) |
| Minji/vo_fever.wav | 시청률 대박! | 0.696초 / 0.70초 | -3.2 dBFS | -17.0 dB | 3번, 속도 1.5 | pause -50ms, tail -45ms, tempo x1.094 | 시청률 대박 (맞음) |
| Minji/vo_super.wav | 황금시간대! | 0.671초 / 0.70초 | -3.2 dBFS | -17.0 dB | 2번, 속도 1.3 | 앞뒤 자르기만 | 황금시간대 (맞음) |
| Minji/vo_oops.wav | 방송사고! | 0.590초 / 0.60초 | -3.2 dBFS | -17.0 dB | 2번, 속도 1.3 | head -18ms, tail -38ms | 반송사고 (ㅇ이 ㄴ으로 들림) |
| Yoona/vo_go.wav | 간다! | 0.316초 / 0.32초 | -3.2 dBFS | -17.0 dB | 3번, 속도 1.5 | tail -21ms | 간다 (맞음) |
| Yoona/vo_fever.wav | 시청률 대박! | 0.639초 / 0.70초 | -3.2 dBFS | -17.0 dB | 3번, 속도 1.5 | 앞뒤 자르기만 | 시청률 대박 (맞음) |
| Yoona/vo_super.wav | 황금시간대! | 0.629초 / 0.70초 | -3.2 dBFS | -17.1 dB | 3번, 속도 1.5 | 앞뒤 자르기만 | 황금시간대 (맞음) |
| Yoona/vo_oops.wav | 방송사고! | 0.512초 / 0.60초 | -3.2 dBFS | -17.1 dB | 3번, 속도 1.5 | 앞뒤 자르기만 | 방송사고 (맞음) |
| Hyunwoo/vo_go.wav | 간다! | 0.297초 / 0.32초 | -3.2 dBFS | -17.4 dB | 3번, 속도 1.5 | 앞뒤 자르기만 | 간다 (맞음) |
| Hyunwoo/vo_fever.wav | 시청률 대박! | 0.599초 / 0.70초 | -3.2 dBFS | -17.1 dB | 3번, 속도 1.5 | 앞뒤 자르기만 | 시청률 대박 (맞음) |
| Hyunwoo/vo_super.wav | 황금시간대! | 0.696초 / 0.70초 | -3.2 dBFS | -17.0 dB | 1번, 속도 1.0 | tail -45ms, tempo x1.036 | 황금시간대 (맞음) |
| Hyunwoo/vo_oops.wav | 방송사고! | 0.492초 / 0.60초 | -3.2 dBFS | -17.2 dB | 3번, 속도 1.5 | 앞뒤 자르기만 | 방송사고 (맞음) |

`tail`은 끝 모음을 일찍 줄인 길이, `pause`는 가운데 쉼을 줄인 길이, `head`는 첫머리를 자른 길이, `tempo`는 음높이를 그대로 두고 빠르게 한 배율이다. 받아쓰기는 이 Mac에서 Whisper large-v3-turbo로 했다.

## Minji를 추천하는 이유
- 설명과 측정값이 모두 "신나게 거드는 스태프"에 가장 가깝다. 목소리 높이의 가운데값이 246~313Hz로 Yoona(195~205Hz)보다 높고, 마디 안의 높낮이 변화도 대체로 크다.
- Yoona와 Hyunwoo는 네 마디가 모두 맞게 받아쓰였지만 원래 차분한 목소리다. Minji가 어색하면 다음 후보는 Yoona다.

## 들을 때 확인할 것
- `pick/vo_oops.wav`: "방송사고"가 "반송사고"로 받아쓰였다. 원본 테이크 셋은 "단송/단솜/단순사고"로 받아쓰여, 그중 나은 2번의 첫머리를 다듬었다. "방"이 또렷한지 꼭 들어 본다.
- `pick/vo_go.wav`: 원본이 길어 끝 모음을 45ms 줄이고 1.10배 빠르게 했다. 뚝 끊기거나 급하게 들리지 않는지 본다.
- `pick/vo_fever.wav`: 끝과 쉼을 줄이고 1.09배 빠르게 했다.

## 상업용 게임에 써도 되나
2026-12-31에 읽은 약관으로는 써도 된다. 법률 검토는 아니다.

- https://inworld.ai/terms (2025-06-11 시행): "Subject to your compliance with our Terms, we assign to you all of our right, title, and interest in Outputs."
- https://inworld.ai/service-specific-terms : "Except as expressly set forth herein, as between you and Inworld AI, you retain all rights in and to your Output."
- https://inworld.ai/voice-generator : "speech from the Inworld AI voice generator can be used commercially, because every plan includes a commercial license, starting with the free-to-start On-Demand plan"
- https://inworld.ai/pricing : 무료로 시작하는 On-Demand 요금제에도 "Commercial license"가 있다.

남는 위험:
- 같은 이용약관에 "Upon termination, your license ends, and you must delete all Services, Models and Outputs."가 있다. 계정을 닫은 뒤에도 이미 배포한 게임의 음성을 계속 써도 되는지는 약관만으로 분명하지 않다. 출시 전에 legal@inworld.ai 에 묻는 것이 안전하다.
- 이용 정책(https://inworld.ai/aup)에 "Always clearly and prominently disclose to users they are interacting with AI rather than a human."이 있다. 녹음된 대사에도 적용되는지는 적혀 있지 않다. 크레딧에 "AI 음성: Inworld"를 넣는 것을 권한다.
- 이 음성을 AI 학습 데이터로 쓰거나 Inworld와 경쟁하는 제품에 쓰는 것은 금지다.
