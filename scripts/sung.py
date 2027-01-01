"""수식으로 만든 노래하는 목소리 시안. 성대의 배음에 한국어 모음의 울림을 얹는다.

진짜 목소리를 쓰기 전까지의 자리 채움이다. 외부 음성이나 시스템 음성은 쓰지 않는다.
"""
import numpy as np

R = 44100
# 모음의 울림(Hz, 폭, 세기). 작고 장난스러운 목소리로 들리도록 어른보다 조금 높게 둔다.
VOWEL = {
    '애': ((700, 110, 1.), (2150, 170, .55), (3200, 260, .28)),
    '으': ((430, 90, 1.), (1550, 170, .42), (2900, 260, .22)),
    '에': ((560, 100, 1.), (2350, 170, .55), (3200, 260, .28)),
    '이': ((340, 80, 1.), (2750, 190, .55), (3500, 280, .35)),
    '어': ((640, 110, 1.), (1150, 130, .62), (2900, 260, .2)),
    '우': ((380, 90, 1.), (900, 120, .5), (2700, 260, .14)),
    '아': ((880, 130, 1.), (1450, 150, .7), (3000, 260, .25)),
    'ㅇ': ((290, 90, 1.), (1100, 200, .10), (2500, 300, .05)),
    'ㄹ': ((380, 90, 1.), (1350, 170, .22), (2700, 300, .08)),
}


def noise(rng, n, lo, hi):
    f = np.fft.rfftfreq(n, 1 / R)
    x = np.fft.rfft(rng.standard_normal(n))
    x *= np.exp(-((f - (lo + hi) / 2) / ((hi - lo) / 2)) ** 4)
    y = np.fft.irfft(x, n)
    return y / (np.max(np.abs(y)) + 1e-9)


def voice(f0, path, breath=.012, seed=3):
    """f0은 표본마다의 높이(Hz), path는 (시각 비율, 모음) 목록이다."""
    n = len(f0)
    phase = 2 * np.pi * np.cumsum(f0) / R
    spots = [p for p, _ in path]
    at = np.linspace(0, 1, n)
    out = np.zeros(n)
    for h in range(1, int(7500 / np.min(f0)) + 1):
        freq = h * f0
        amp = np.zeros(n)
        for k in range(3):
            center, width, size = (np.interp(at, spots, [VOWEL[v][k][j] for _, v in path]) for j in range(3))
            amp += size / (1 + ((freq - center) / width) ** 2)
        out += amp * np.sin(h * phase) * h ** -.55 * (freq < 9000)
    out /= np.max(np.abs(out))
    return out + breath * noise(np.random.default_rng(seed), n, 2500, 8000)


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def shape(x, attack=.006, release=.06):
    a, r = int(attack * R), int(release * R)
    x[:a] *= np.linspace(0, 1, a)
    x[-r:] *= np.linspace(1, 0, r) ** 1.5
    return x


def taeng(midi=69, sec=.32):
    """ㅌ의 터지는 숨, 애, 받침 ㅇ."""
    n = int(sec * R)
    t = np.arange(n) / R
    f = hz(midi) * 2 ** ((-1.2 * np.exp(-t * 60) + .18 * np.sin(2 * np.pi * 6.2 * t) * (t > .14)) / 12)
    v = voice(f, [(0, '애'), (.45, '애'), (.68, 'ㅇ'), (1, 'ㅇ')])
    v *= np.interp(t, [0, .016, .03, .17, sec], [0, .15, 1, .72, .5])
    puff = noise(np.random.default_rng(5), n, 2600, 8200) * np.exp(-t * 130) * .55
    return shape(v + puff, .0008)


def geul(midi=69, sec=.32):
    """ㄱ의 짧은 터짐, 으, 받침 ㄹ."""
    n = int(sec * R)
    t = np.arange(n) / R
    f = hz(midi) * 2 ** ((-.8 * np.exp(-t * 70) + .18 * np.sin(2 * np.pi * 6.2 * t) * (t > .14)) / 12)
    v = voice(f, [(0, '으'), (.5, '으'), (.72, 'ㄹ'), (1, 'ㄹ')])
    v *= np.interp(t, [0, .008, .02, .18, sec], [0, .3, 1, .75, .5])
    click = noise(np.random.default_rng(6), n, 1100, 2600) * np.exp(-t * 260) * .4
    return shape(v + click, .0008)


def squeak(midi=69, sec=.36):
    """으엑. 높이가 튀어 올랐다가 꺾이는 삑사리."""
    n = int(sec * R)
    t = np.arange(n) / R / sec
    f = hz(midi) * 2 ** (np.interp(t, [0, .25, .33, .55, 1], [-1, .5, 9, 7.5, -5]) / 12)
    v = voice(f, [(0, '으'), (.28, '으'), (.42, '에'), (1, '에')], .05)
    return shape(v * np.interp(t, [0, .04, .3, .36, 1], [0, .8, .9, .6, .5]), .004)


def crowd(path, midi, sec, attack='', seed=1, people=9):
    """여럿이 외치는 짧은 구호. 사람마다 높이, 시작, 속도를 조금씩 다르게 한다."""
    rng = np.random.default_rng(seed)
    n = int(sec * R)
    out = np.zeros(n + 2000)
    for j in range(people):
        t = np.arange(n) / n
        pitch = midi + rng.choice([-12, 0, 0, 3]) + rng.uniform(-.6, .6)
        f = hz(pitch) * 2 ** (np.interp(t, [0, .3, 1], [-1, 1.5, -4]) / 12) * (1 + .012 * np.sin(2 * np.pi * (rng.uniform(4, 7) * t * sec + rng.uniform())))
        x = voice(f, path, .05, seed + j) * np.interp(t, [0, .06, .5, 1], [0, 1, .7, 0])
        if attack:
            lo, hi, decay = {'ㅎ': (1200, 5000, 35), 'ㅉ': (3000, 9000, 90)}[attack]
            x += noise(np.random.default_rng(seed * 50 + j), n, lo, hi) * np.exp(-np.arange(n) / R * decay) * .5
        i = int(rng.uniform(0, .018) * R) if j else 0
        out[i:i + n] += shape(x, .002)
    return out / np.max(np.abs(out))


VOICES = {
    'vo_taeng': taeng, 'vo_geul': geul, 'vo_oops': squeak,
    'vo_hey': lambda: crowd([(0, '에'), (.55, '에'), (.9, '이'), (1, '이')], 57, .42, 'ㅎ', 11),
    'vo_eossa': lambda: crowd([(0, '어'), (.38, 'ㄹ'), (.5, '우'), (1, '우')], 57, .52, '', 21),
    'vo_jjak': lambda: crowd([(0, '아'), (1, '아')], 60, .17, 'ㅉ', 31),
}
TUNED = {'vo_taeng': 69., 'vo_geul': 69., 'vo_oops': 69.}
