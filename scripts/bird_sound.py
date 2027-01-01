"""플라이 버드 전용 반주와 채보. 기존 오락실 음원은 건드리지 않는다.
uv run --no-project --with numpy --with soundfile python scripts/bird_sound.py [출력 폴더]

나는 높이 다섯 칸이 그대로 다섯 음이다. 위로 가면 음이 오르고 아래로 가면 내린다.
"""
import json
import numpy as np
import arcade_sound as arcade
from arcade_sound import S, band

BPM = 120
TONES = [67, 69, 72, 74, 76]     # 솔 라 도 레 미. 어느 화음에도 어울리는 다섯 음만 쓴다.
MIDDLE = 2
# 숫자는 묶음 처음부터 센 반 박, u는 위, d는 아래다. 첫 묶음은 네 마디 연습이고 나머지는 두 마디다.
PATH = ['0u 4d 8d 12u 16u 20u 24d 28d',
        '0u 4u 8d 12d',
        '0d 4d 8u 10u',
        '0u 2d 4u 6d 8d 10u 12u',
        '0d 2d 4d 8u 10u 12u',
        '0d 2u 4d 6u 8d 10d 12u',
        '0u 2u 6d 8d 10d 12u',
        '0u 1u 4d 5d 8d 9d 12u 13u',
        '0d 2u 4d 5d 8u 10u 12u 13u',
        '0d 2d 4d 6d 8u 10u 12u',
        '0d 2u 3u 4d 8d 9d 10u 12u',
        '0d 4d 8u 12u',
        '0u 2d 3d 4d 6u 8u 9u 10d 12d',
        '0u 1d 2u 4d 5u 6d 8d 9u 10d 12u',
        '0u 2u 3d 4d 6d 8d 10u 11u 12u',
        '0d 1d 2u 4u 5u 6d 8d 9d 10u 12u']
CHORDS = ('C G Am7 FM7 C G FM7 G Am7 FM7 C G FM7 G Em7 Am7 Dm7 G '
          'C G Am7 Em7 FM7 C Dm7 G Am7 Em7 FM7 G C G FM7 G').split()


def make():
    bars = 4 + 2*(len(PATH)-1)
    assert len(CHORDS) == bars
    mix = arcade.begin(BPM, bars+3, 707)
    arcade.count_in(mix)
    for bar, name in enumerate(CHORDS):
        calm = bar in (24, 25)        # 마지막 오르막 앞에서 한 번 숨을 고른다.
        level = 0 if bar < 4 or calm else 1 if bar < 10 else 2 if bar < 18 else 3
        arcade.groove(mix, 'lobby' if calm else 'disco', bar+1, name, level, bool(bar % 2), form=2+bar % 6)
        arcade.finale(mix, bar+1, name, 'flight', bars-bar)
        if bar in (16, 26):
            mix.put((bar+1)*S.BAR, band.sample('splash'), .2, .3)
    notes, groups = [], []
    base, height = 8, MIDDLE
    for g, text in enumerate(PATH):
        span = 32 if g == 0 else 16
        groups.append([arcade.ms(base), arcade.ms(base+span)])
        for token in text.split():
            at, up = int(token[:-1]), token[-1] == 'u'
            height += 1 if up else -1
            assert 0 <= height < len(TONES), (g, token)
            notes.append(dict(t=arcade.ms(base+at), l=0 if up else 1, g=g, p=TONES[height]))
            # 비행 경로의 멜로디는 게임에서 이번 판의 높이로 연주한다.
        base += span
    for j, n in enumerate(S.voice('C6', 60)+S.voice('C6', 72)):
        mix.put(base*S.STEP+j*420, S.epiano(n, 1.2), .16, -.4+.1*j, .3)
    mix.put(base*S.STEP, S.kick(), .5)
    mix.put(base*S.STEP, band.sample('splash'), .22, .2)
    arcade.OUT.mkdir(exist_ok=True, parents=True)
    length = arcade.master('bird', mix, quiet=2)
    chart = dict(bpm=BPM, start=arcade.ms(8), ending=arcade.ms(base), end=min(length, arcade.ms(base+8)),
                 base=76, lanes=2, notes=notes, groups=groups)
    (arcade.OUT/'bird.json').write_text(json.dumps(chart, separators=(',', ':'))+'\n')
    # 날개가 공기를 한 번 미는 짧은 '푸덕'. 위아래의 높이는 게임에서 바꾼다.
    S.rng = np.random.default_rng(708)
    t = S.T(.16)
    puff = S.noise(.16, 260, 1900)*np.sin(np.pi*np.minimum(1, t/.11))**2
    S.save('arcade/flap.wav', arcade.level(S.fade(puff+.35*S.tone(210+260*t/.16, len(t))*np.exp(-26*t), .004, .03), .42))
    print(f"{chart['end']/1000:.1f}초", len(notes), '음', len(groups), '묶음')


if __name__ == '__main__':
    make()
