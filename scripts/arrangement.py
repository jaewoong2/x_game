"""방송·오락실 공통 편곡. 각 곡의 반 박 길이와 화음을 그대로 사용한다."""
import numpy as np

import house_band as band


def phase(groups, i):
    """!가 시작되는 위치와 남은 길이를 읽는다. 보스전은 여섯 구간을 달린다."""
    if groups[i].startswith('!'):
        if i == len(groups)-1:
            return 'break'
        if not groups[i-1].startswith('!'):
            return 'build'
        if i == len(groups)-2:
            return 'peak'
        return 'launch' if not groups[i-2].startswith('!') else 'run'
    if groups[i+1].startswith('!'):
        return 'pickup'
    return None


# 반 박 단위의 짧은 응답. 연타 중에는 좌우로 나눠 중앙의 손 소리를 비운다.
PARTS = {
    'bossa':    ('piano',  (1, 3, 7),    .15),
    'ballpark': ('horn',   (1, 3, 5),    .15),
    'moon':     ('guitar', (1.5, 5.5),   .18),
    'ska':      ('horn',   (1, 3, 5, 7), .13),
    'disco':    ('muted',  (1, 2.5, 5, 6.5), .22),
    'funk':     ('guitar', (1.5, 3, 5.5, 7), .18),
    'march':    ('horn',   (0, 3, 4, 7), .11),
    'sneak':    ('piano',  (1, 4.5, 7),  .14),
    'boogie':   ('muted',  (1, 3, 5.5, 7), .20),
    'tango':    ('piano',  (1.5, 3, 5.5, 7), .15),
    'flight':   ('flute',  (1, 3, 5, 7), .10),
}


def play(m, at, step, style, chords, mode, level=1.):
    """한 마디의 반주를 먼저 조절한다. 시범, 교대 신호, 입력 예고는 이후에 얹는다."""
    if mode is None:
        return

    def put(k, sound, gain, pan=0):
        m.put(at+k*step, sound, gain*level, pan, .045)

    def shape(points):
        lo, hi = round(at), round(at+8*step)
        env = np.interp(np.arange(hi-lo), [k*step for k, _ in points], [v for _, v in points])
        for buf in (m.dry, m.wet):
            buf[lo:hi] *= env[:, None]

    if mode == 'pickup':
        # 2박 교대 직전 한 박 동안 심벌을 뒤집어 첫 박으로 끌어올린다.
        n = round(2*step)
        rise = band.sample('splash')[:n][::-1] * np.minimum(1, np.arange(n)/(.35*step))
        rise[-700:] *= np.linspace(1, 0, 700)
        put(6, rise, .32, -.36)
        return

    if mode == 'build':
        shape([(0,1), (4,1), (6,.68), (7.8,.38), (8,1)])
        for j, k in enumerate((4, 5, 6, 6.5, 7, 7.5)):
            drum = 'tom' if style in ('moon', 'sneak') or j == 5 else 'snare'
            put(k, band.sample(drum), .09+.036*j, -.38+.14*j)
        return

    if mode == 'break':
        # 첫 박에 베이스를 남기고 손이 마지막 두 박을 완성한다.
        shape([(0,1), (.16,.24), (5.9,.24), (6,1), (8,1)])
        for k in (0, 4):
            put(k, band.note('bass', chords[k//4][0]-24, round(1.4*step)), .23)
        return

    peak = mode == 'peak'
    inst, rhythm, gain = PARTS[style]
    if mode == 'launch':
        put(0, band.sample('splash'), .19, -.28)
    for j, k in enumerate(rhythm):
        tones = chords[int(k//4)]
        note = tones[(j + int(peak)) % len(tones)]
        if inst == 'flute':
            note += 12
        put(k, band.note(inst, note, round(.7*step)), gain, .5 if j%2 else -.5)
        if peak and inst in ('horn', 'guitar', 'piano'):
            put(k, band.note(inst, tones[(j+2) % len(tones)], round(.53*step)), gain*.7, .3)

    # 장구풍의 저음 북, 행진의 작은북, 디스코의 잘게 쪼갠 하이햇.
    if style in ('moon', 'sneak'):
        for k in ((0, 3, 4, 5.5, 6.5) if peak else (0, 3, 5)):
            put(k, band.sample('tom'), .22 if k in (0, 4) else .14, -.3)
    elif style in ('ballpark', 'march'):
        for k in ((1, 1.5, 3, 5, 5.5, 7) if peak else (1, 5)):
            put(k, band.sample('ghost'), .16, .32)
    else:
        for k in range(1, 8, 2):
            put(k, band.sample('open' if k%4 == 3 else 'hat'), .135, -.34)
            if peak:
                for delta in (-.5, .5):
                    put(k+delta, band.sample('hat'), .115, .38)
