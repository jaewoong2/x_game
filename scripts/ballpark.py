"""야구 생중계에만 쓰는 소리. 녹음 재료는 assets/foley/park_*.wav이고 자른 위치는 assets/foley/NOTES.md에 있다.

공용 난수를 쓰지 않으므로 여기를 고쳐도 다른 방송의 음원은 달라지지 않는다.
"""
from functools import lru_cache
from pathlib import Path
import wave

import numpy as np

R = 44100
FOLEY = Path(__file__).resolve().parents[1] / 'assets/foley'


@lru_cache(None)
def clip(name):
    with wave.open(str(FOLEY / f'park_{name}.wav')) as src:
        assert (src.getframerate(), src.getsampwidth(), src.getnchannels()) == (R, 2, 1), name
        x = np.frombuffer(src.readframes(src.getnframes()), '<i2') / 32768.
    return x / abs(x).max()


def band(x, lo, hi):
    n = 2*len(x)
    f = np.fft.rfftfreq(n, 1/R); f[0] = 1e-6
    return np.fft.irfft(np.fft.rfft(x, n)/np.sqrt(1+(lo/f)**6)/np.sqrt(1+(f/hi)**6), n)[:len(x)]


def ramp(x, a, r):
    x = x.copy()
    i, j = max(1, round(a*R)), max(1, round(r*R))
    x[:i] *= np.linspace(0, 1, i)
    x[-j:] *= np.linspace(1, 0, j)
    return x


def mix(sec, *parts):
    """(시작 초, 소리, 크기)를 한 줄에 놓는다."""
    out = np.zeros(round(sec*R))
    for at, x, gain in parts:
        i = round(at*R)
        y = x[:len(out)-i]
        out[i:i+len(y)] += gain*y
    return out


# ---------- 타격음 ----------
# 방망이가 공을 튕겨 낼 때 울리는 높이(Hz), 울림이 1/e로 줄어드는 시간(초), 크기.
RING = ((230, .040, .55), (560, .040, .8), (1080, .034, 1.), (1740, .026, .8), (2650, .016, .45))


def ring(x):
    """녹음한 타격의 첫 30ms로 방망이 몸통을 울린다. 합성음만 쓰지 않아 나무 질감이 남는다."""
    n = round(.2*R); t = np.arange(n)/R
    hit = x[:round(.03*R)]
    out = np.zeros(n)
    for f, decay, gain in RING:
        y = np.convolve(hit, np.exp(-t/decay)*np.sin(2*np.pi*f*t))[:n]
        out += gain*y/abs(y).max()
    return out/abs(out).max()


def crack():
    """첫 접점은 마른 '딱', 바로 이어 몸통이 '탕' 하고 울린 뒤 관중석에서 돌아온다. 다음 반 박 전에 끝난다."""
    bat = band(clip('bat'), 110, 15000)
    hit = mix(.2, (0, bat, 1.), (0, band(clip('snap'), 1300, 15000), .55), (0, band(clip('knock'), 90, 650), .5))
    # 녹음 그대로는 첫 순간만 뾰족해 휴대폰에서 작게 들린다. 봉우리를 눌러 나무 울림을 키운다.
    hit = np.tanh(2.6*hit/abs(hit).max()+.95*ring(bat))*1.15
    far = band(hit, 300, 2300)
    return ramp(mix(.26, (0, hit, 1.), (.09, far, .17), (.14, far, .10)), .0003, .05)


def glove():
    """놓친 공이 글러브에 꽂히는 '퍽'."""
    return ramp(np.tanh(3.2*band(clip('glove'), 90, 5200))[:round(.15*R)], .0005, .05)


def swing():
    """헛스윙 '휙'. 가운데에서 가장 밝고 세다."""
    n = round(.1*R); u = np.arange(n)/n
    air = np.random.default_rng(77).standard_normal(n)
    low, high = band(air, 350, 1100), band(air, 1300, 3600)
    return ramp((low*(1-.6*np.sin(np.pi*u))+high*np.sin(np.pi*u)**2)*np.sin(np.pi*u**.7)**2, .004, .02)


# ---------- 관중 ----------
def roar(sec, attack=.03, start=1.1, release=.35):
    """가득 찬 구장의 '와아'. start는 환호가 이미 커진 지점이다."""
    i = round(start*R)
    x = band(clip('crowd')[i:i+round(sec*R)], 220, 9000)
    return ramp(x/abs(x).max(), attack, min(release, sec*.6))


def groan(sec):
    x = band(clip('groan')[:round(sec*R)], 160, 6000)
    return ramp(x/abs(x).max(), .04, .3)


def claps(hand, seed, people=7, spread=.026):
    """여러 사람이 조금씩 어긋나게 치는 박수. 첫 손뼉은 박에 정확히 놓는다."""
    rng = np.random.default_rng(seed)
    out = np.zeros((round(spread*R)+round(len(hand)/.84)+2, 2))
    for j in range(people):
        speed = 1 if j == 0 else rng.uniform(.84, 1.2)
        x = np.interp(np.arange(0, len(hand), speed), np.arange(len(hand)), hand)
        i = 0 if j == 0 else round(rng.uniform(.002, spread)*R)
        pan = 0 if j == 0 else rng.uniform(-.85, .85)
        out[i:i+len(x)] += x[:, None]*np.sqrt([1-pan, 1+pan])*rng.uniform(.6, 1)
    return out/abs(out).max()


def crowd_hit(hand):
    """피버에서 응답 끝박을 받는 함성과 박수. 0.165초 안에 끝난다."""
    out = claps(hand, 5, 8, .03)[:round(.16*R)]
    yell = roar(len(out)/R, .012, 1.3, .08)
    return out*.34 + yell[:, None]*.16


@lru_cache(4)
def bed(length):
    """곡 내내 깔리는 먼 관중. 같은 1.6초가 반복돼 들리지 않도록 길이가 다른 두 겹을 겹친다."""
    src = clip('crowd')
    out = np.zeros((length, 2))
    for side, (a, b) in enumerate(((.95, 2.9), (1.3, 3.5))):
        x = band(src[round(a*R):round(b*R)], 260, 3400)
        # 환호가 서서히 줄어드는 만큼 크기를 펴서 일정하게 만든다.
        k = R//5
        size = np.sqrt(np.convolve(x**2, np.ones(k)/k, 'same'))+1e-4
        x = x/size
        lap = round(.5*R); hop = len(x)-lap
        x[:lap] *= np.sqrt(np.linspace(0, 1, lap)); x[-lap:] *= np.sqrt(np.linspace(1, 0, lap))
        for at in range(-round(.7*side*hop), length, hop):
            i, j = max(0, at), min(length, at+len(x))
            if j > i:
                out[i:j, side] += x[i-at:j-at]
                out[i:j, 1-side] += .35*x[i-at:j-at]
    return out


# ---------- 오르간 ----------
@lru_cache(256)
def organ(pitch, sec=.42, soft=False):
    """녹음한 C4와 C5 가운데 가까운 음을 옮긴다. 누르는 동안 유지하고 손을 떼면 바로 멎는다."""
    name, center = ('organ_c4', 60) if pitch < 66 else ('organ_c5', 72)
    x = clip(name)
    ratio = 2**((pitch-center)/12)
    n = min(round(sec*R), int(len(x)/ratio)-1)
    y = np.interp(np.arange(n)*ratio, np.arange(len(x)), x)
    if soft:
        y = band(y, 120, 2600)
    return ramp(y*np.exp(-1.1*np.arange(n)/R), .002, min(.05, sec*.3))
