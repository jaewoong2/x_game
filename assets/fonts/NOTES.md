# 여러 나라 글꼴의 원본

게임에는 [scripts/subset_fonts.py](../../scripts/subset_fonts.py)가 필요한 글자만 남겨 만든 `godot/art/fonts/Telebeat*.ttf`를 싣는다. 스크립트는 이 폴더의 원본을 쓰고, 없으면 앞의 세 개를 내려받아 SHA-256을 확인한다. [사용 조건](../../godot/art/fonts/OFL-LICENSES.txt)은 모두 SIL Open Font License 1.1이다. 고친 글꼴에는 원래 이름을 쓰지 않는다.

| 원본 | 쓰는 곳 | 받은 곳 |
| --- | --- | --- |
| `Fredoka.ttf` | 영어, 스페인어 | [Google Fonts](https://github.com/google/fonts/tree/main/ofl/fredoka) |
| `ZenMaruGothic-Bold.ttf` | 일본어 | [Google Fonts](https://github.com/google/fonts/tree/main/ofl/zenmarugothic) |
| `jf-openhuninn-2.1.ttf` | 번체 중국어 | [justfont](https://github.com/justfont/open-huninn-font/releases/tag/v2.1) |
| `ResourceHanRoundedCN-Bold.ttf` | 간체 중국어 | [RHR-CN-0.990.7z](https://github.com/CyanoHao/Resource-Han-Rounded/releases/download/v0.990/RHR-CN-0.990.7z)를 풀어 직접 넣는다 |

한국어는 전부터 쓰던 `godot/art/Jua-Regular.ttf` 그대로다.
