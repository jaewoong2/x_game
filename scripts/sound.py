#!/usr/bin/env python3
"""다섯 방송의 1분 안팎 음악, 시범음, 효과음과 멜로디 표를 만든다. numpy, soundfile 0.13 이상과 ffmpeg가 필요하다.

  python3 scripts/sound.py [출력 폴더]    기본값은 godot/sound

박자표와 빠르기(bpm)는 godot/game/shows.json을 읽는다. 앞에 !가 붙은 묶음은 두 박씩 주고받는다. 멜로디는 박자표와 같은 자리에 놓인다. 시범 멜로디는 음악에 담고,
응답 멜로디는 비워 둔 채 음높이만 tune.json에 적는다. 게임은 맞힌 순간에 그 음을 채운다.
같은 입력은 매번 같은 소리를 만든다.
"""
import json, re, subprocess, sys, wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np

import house_band
import arrangement
import ballpark

ROOT = Path(__file__).resolve().parent.parent
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT/'godot/sound'
R = 44100
STEP = R//4           # 반 박 250ms. 메뉴 음악은 이 120 BPM을 쓰고, 방송은 make에서 자기 빠르기로 바꾼다.
BAR = 8*STEP          # 네 박 2초
LONG = 30*BAR
TARGET = -17.0        # 휴대폰 게임 권장 범위(-18~-16 LUFS)의 가운데
rng = np.random.default_rng(21)

# ---------- 소리 재료 ----------
def T(sec): return np.arange(int(sec*R))/R
def hz(m): return 440*2**((m-69)/12)
def fade(x, a=0.001, r=0.012):
    n = len(x); e = np.ones(n)
    k = max(1, int(a*R)); e[:k] = np.linspace(0, 1, k)
    k = min(n, max(1, int(r*R))); e[-k:] *= np.linspace(1, 0, k)
    return x*e
def tone(freq, n):    # 시간에 따라 변하는 주파수의 사인파
    return np.sin(2*np.pi*np.cumsum(np.broadcast_to(freq, n))/R)
def band(x, lo, hi):  # 경계가 완만한 대역 통과
    f = np.fft.rfftfreq(2*len(x), 1/R); f[0] = 1e-6
    g = 1/np.sqrt(1+(lo/f)**6)/np.sqrt(1+(f/hi)**6)
    return np.fft.irfft(np.fft.rfft(x, 2*len(x))*g)[:len(x)]
def noise(sec, lo, hi): return band(rng.standard_normal(int(sec*R)), lo, hi)
def modes(sec, parts): # 두드린 물체의 울림: (주파수, 세기, 감쇠)
    t = T(sec); return sum(a*np.sin(2*np.pi*f*t)*np.exp(-d*t) for f, a, d in parts)

def marimba(m, sec=.6):
    f = hz(m); t = T(sec)
    return fade(np.sin(2*np.pi*f*t)*np.exp(-7*t)+.32*np.sin(2*np.pi*3.93*f*t)*np.exp(-26*t)+.10*np.sin(2*np.pi*9.2*f*t)*np.exp(-60*t))
def bell(m, sec=.9):
    f = hz(m); t = T(sec)
    return fade(.7*np.sin(2*np.pi*f*t)*np.exp(-5*t)+.3*np.sin(2*np.pi*2.76*f*t)*np.exp(-10*t)+.16*np.sin(2*np.pi*5.4*f*t)*np.exp(-18*t))
def epiano(m, sec=.7):
    f = hz(m); t = T(sec)
    return fade(np.sin(2*np.pi*f*t+1.5*np.exp(-7*t)*np.sin(2*np.pi*f*t)+.35*np.exp(-22*t)*np.sin(2*np.pi*14*f*t))*np.exp(-3.6*t), .002, .05)
def pluck(m, sec=.8, bright=.5, bend=0.):
    # 줄을 뜯는 소리. 높은 배음일수록 빨리 사라진다.
    f = hz(m); t = T(sec); ph = 2*np.pi*np.cumsum(f*(1+bend*np.exp(-26*t)))/R
    x = sum(np.sin(k*ph)*(bright**(k-1))*(1 if k % 5 else .3)*np.exp(-(3.2+1.5*k)*t) for k in range(1, 11) if k*f < 15000)
    return fade(x*.75, .001, .05)
def horn(m, sec=.22, soft=.6):
    f = hz(m); t = T(sec); v = 1+.004*np.sin(2*np.pi*5.5*t)*np.minimum(1, t/.2)
    ph = 2*np.pi*np.cumsum(f*v)/R; op = np.minimum(1, t/.03)
    x = sum(np.sin(k*ph)*soft**(k-1)*op**(k*.35) for k in range(1, 12) if k*f < 14000)
    return fade(x*.5*np.exp(-1.2*t), .008, .05)
def flute(m, sec=.9):
    f = hz(m); t = T(sec); v = 1+.007*np.sin(2*np.pi*5*t)*np.clip((t-.15)/.3, 0, 1)
    ph = 2*np.pi*np.cumsum(f*v)/R
    return fade(np.sin(ph)+.25*np.sin(2*ph)+.08*np.sin(3*ph)+.05*noise(sec, f, 3*f), .05, .12)*.6
def bass(m, sec=.3, drive=1.6):
    # 휴대폰 스피커에서도 음이 들리도록 200~900Hz 배음을 함께 낸다.
    f = hz(m); t = T(sec)
    x = np.sin(2*np.pi*f*t)+.55*np.sin(4*np.pi*f*t)+.32*np.sin(6*np.pi*f*t)+.18*np.sin(8*np.pi*f*t)+.1*np.sin(12*np.pi*f*t)
    return fade(np.tanh(drive*x*np.exp(-3.5*t))*.6, .004, .04)
def pad(ms, sec):
    t = T(sec); x = 0
    for m in ms:
        for d in (-.06, .05): x = x+sum(np.sin(2*np.pi*hz(m+d)*k*t+k)*.4**k for k in (1, 2, 3))
    return fade(x/len(ms), .18, .25)

def kick(): 
    t = T(.2); return fade(tone(52+120*np.exp(-38*t), len(t))*np.exp(-15*t)+.25*tone(210*np.exp(-9*t)+90, len(t))*np.exp(-40*t), .001)
def snare(): return fade(noise(.16, 900, 7000)*np.exp(-26*T(.16))*.5+modes(.16, [(190, .5, 30), (330, .25, 40)]))
def rim(): return fade(modes(.07, [(820, .6, 70), (1710, .5, 90), (2600, .2, 120)]))
def hat(sec=.05): return fade(noise(sec, 6500, 14000)*np.exp(-3.2/sec*T(sec))*.5)
def shaker(): t = T(.08); return noise(.08, 4500, 11000)*np.sin(np.pi*t/.08)**2*.4
def brush(): t = T(.18); return fade(noise(.18, 1800, 7000)*np.exp(-14*t)*np.minimum(1, t/.012)*.4)
def janggu(low):
    if low: t = T(.3); return fade(tone(96+70*np.exp(-40*t), len(t))*np.exp(-11*t)+.4*modes(.3, [(205, 1, 18), (318, .5, 25)]))
    return fade(modes(.12, [(610, .5, 38), (1240, .4, 55), (1980, .25, 75)])+.3*noise(.12, 1500, 6000)*np.exp(-60*T(.12)))
def block(f): return fade(modes(.09, [(f, .7, 55), (2.41*f, .3, 80)]))
def whistle(sec=.16):
    t = T(sec); return fade(tone(2350+90*np.sin(2*np.pi*32*t), len(t))*(.75+.25*np.sin(2*np.pi*32*t))+.12*noise(sec, 1800, 5000), .006, .03)

def add(*xs):         # 길이가 다른 소리를 겹친다.
    y = np.zeros(max(map(len, xs)))
    for x in xs: y[:len(x)] += x
    return y

# ---------- 효과음 ----------
def foley(name, lo, hi):
    """첫 접점부터 잘라 둔 모노 PCM. 방송용·응답용에 같은 파형을 쓴다."""
    with wave.open(str(ROOT/'assets/foley'/f'{name}.wav')) as src:
        assert (src.getframerate(), src.getsampwidth(), src.getnchannels()) == (R, 2, 1)
        x = np.frombuffer(src.readframes(src.getnframes()), '<i2').astype(float)
    x = fade(band(x, lo, hi), .0004, .023)
    return x / np.max(abs(x))

def fx_pudding_spoon():
    return .62*foley('china', 900, 6500)

def fx_pudding():   # 시범·체리·리믹스에서 쓰는 기존 타격음
    t = T(.23)
    f = 240+270*(1-np.exp(-47*t))+110*np.exp(-14*t)*np.sin(2*np.pi*14*t)
    ph = 2*np.pi*np.cumsum(f)/R
    jelly = (np.sin(ph)+.32*np.sin(2*ph)+.14*np.sin(3*ph))*np.exp(-17*t)
    return add(fx_pudding_spoon(), .64*fade(jelly, .004))
def fx_baseball():  # 나무 방망이에 공이 맞는 '딱!'. 녹음 재료와 만드는 법은 ballpark.py에 있다.
    rng.standard_normal(int(.025*R))   # 예전처럼 난수를 쓰고 넘겨 리믹스에서 뒤따르는 방송의 소리를 그대로 둔다.
    return ballpark.crack()
def fx_mochi():     # 떡메의 넓은 접점과 나무 절구의 낮고 짧은 울림
    t = T(.26)
    wood = modes(.26, [(126, .37, 20), (247, .31, 32), (433, .18, 48)])
    slap = noise(.26, 750, 3600)*np.exp(-85*t)*.55 + noise(.26, 320, 1250)*np.exp(-35*t)*.48
    return add(1.18*foley('mochi_pound', 80, 5600), .32*foley('mallet', 350, 3600),
               fade(wood+slap, .0005))
def fx_penguin():   # 날개를 마주치는 '짝'
    t = T(.2)
    wing = noise(.2, 850, 3600)*(np.exp(-75*t)+.22*np.exp(-20*t))
    return add(foley('clap', 350, 9600), fade(.58*wing+modes(.2, [(270, .35, 45), (540, .2, 60)])))
def fx_kimbap():    # 먼저 김이 갈라지고 16ms 뒤 칼이 도마에 닿는다.
    t = T(.18); crunch = noise(.18, 1550, 7900)
    grains = np.zeros(len(t))
    for at, a in ((0, 1), (.005, .65), (.012, .7), (.028, .45), (.045, .3)):
        k = int(at*R); grains[k:] += a*np.exp(-155*t[:len(t)-k])
    cut = foley('gimbap_slice', 160, 9200)
    return add(1.08*np.tanh(3.1*cut), .52*foley('crack', 1250, 8200),
               fade(.68*crunch*grains, .0004))
def fx_pop():       # 떡이 짧게 뜯기는 '쩍'. 떼는 박에서만 살짝 올라간다.
    t = T(.13)
    lift = tone(230+290*(1-np.exp(-65*t)), len(t))*np.exp(-42*t)
    tack = noise(.13, 450, 4200)*(.9*np.exp(-88*t)+.34*np.exp(-130*abs(t-.018)))
    wood = foley('mallet', 580, 4400)[:len(t)]*np.exp(-24*t)
    return fade(.68*lift+tack+.58*wood, .0004)
def fx_prize_pop():  # 인형뽑기 경품음의 높은 '뽁'
    t = T(.13); return fade(tone(360+1150*np.minimum(1, t/.05)**1.6, len(t))*np.exp(-24*t)+.25*noise(.13, 900, 4000)*np.exp(-160*t))
def fx_stretch(bpm=120):   # 반 박마다 탄력이 살아나는 '쭈우욱'
    sec = 1.8; t = T(sec)
    f = 158*2**(t*.87)*(1+.027*np.sin(2*np.pi*6*t))
    ph = 2*np.pi*np.cumsum(f)/R
    x = np.sin(ph)+.6*np.sin(2*ph)+.4*np.sin(3*ph)+.2*np.sin(5*ph)
    pull = fade(np.tanh(x)*(.73+.27*np.cos(2*np.pi*4*t)), .07, .06)
    return np.interp(np.arange(0, len(pull), bpm/120), np.arange(len(pull)), pull)
def fx_shine():     # 응답 음의 배음. 접점이 들린 뒤 부풀고 다음 연타 전에 사라진다.
    return fade(modes(.124, [(hz(96), .72, 22), (hz(103), .44, 30), (hz(108), .24, 48)]), .012)

def fx_finish():    # 마지막 성공에만 터지는 종이 폭죽과 낮은 큰북
    t = T(.44)
    air = noise(.44, 2900, 11200)*np.exp(-8*t)
    drum = tone(68+208*np.exp(-32*t), len(t))*np.exp(-12*t)
    return fade(.23*air+.32*drum+.13*modes(.44, [(195, 1, 11), (392, .6, 19)]), .008, .08)

def fx_audience():
    """피버 때 관객이 응답 끝박을 받는다. 중앙의 손 소리보다 조금 늦게 좌우로 펼친다."""
    hand = foley('clap', 650, 8500)
    crowd = np.zeros((round(.165*R), 2))
    for ms, speed, pan in [(10, .9, -.72), (16, 1.14, .62), (23, .8, .8),
                           (31, 1.04, -.5), (36, .94, .35)]:
        x = np.interp(np.arange(0, len(hand), speed), np.arange(len(hand)), hand)
        at = round(ms*R/1000)
        crowd[at:at+len(x)] += x[:, None]*np.sqrt([1-pan, 1+pan])
    return crowd * (.38/np.max(abs(crowd)))
def fx_miss():      # 놓친 박: 힘 빠지는 '뚜웅'. 다음 박을 가리지 않게 0.2초 안에 끝난다.
    t = T(.105); ph = 2*np.pi*np.cumsum(365*2**(-t*9))/R
    return fade((np.sin(ph)+.35*np.sin(2*ph)+.2*np.sin(3*ph))*np.exp(-16*t), .002, .03)
def fx_oops():      # 쉬는 박에 누름: 둔탁한 '툭'
    t = T(.1); return fade(modes(.1, [(233, .7, 45), (247, .6, 45)])+.2*noise(.1, 200, 900)*np.exp(-60*t))
def fx_button(): return fade(modes(.07, [(880, .6, 60), (1320, .35, 70)]), .002)
def fx_dial():      # 다이얼이 한 칸 걸리는 '딸깍'. 작은 톡 뒤에 묵직한 톡이 온다.
    n = int(.09*R); x = np.zeros(n)
    for at, g, parts in ((0, .45, ((1450, .5, 160), (2300, .3, 210), (3900, .12, 260))), (.021, 1., ((290, .55, 70), (640, .5, 95), (1180, .35, 130), (2050, .15, 180)))):
        y = modes(.06, parts)+.35*noise(.06, 1200, 7000)*np.exp(-190*T(.06)); k = int(at*R); y = y[:n-k]; x[k:k+len(y)] += g*y
    return fade(x, .0008)
def fx_static():    # 채널 사이의 '지직'
    t = T(.24); crackle = 1+.6*np.sign(band(rng.standard_normal(len(t)), 20, 70))
    return fade(noise(.24, 700, 6500)*crackle*np.exp(-9*t), .006, .08)
def clap(gain=1.): 
    lo = rng.uniform(700, 1300); return noise(.06, lo, lo*3)*np.exp(-rng.uniform(70, 110)*T(.06))*gain
def fx_cheer(sec=1.5):  # 여러 사람의 박수와 짧은 환호
    n = int(sec*R); x = np.zeros(n)
    for _ in range(int(150*sec)):
        at = int(rng.beta(1.3, 2.4)*(n-3000)); c = clap(rng.uniform(.25, .9)); x[at:at+len(c)] += c
    t = T(sec)
    for k in range(9):  # '와아' 하는 목소리: 성대 배음에 모음 울림을 얹는다.
        f0 = rng.uniform(210, 430)*(1+.16*np.sin(np.pi*np.clip(t/.7, 0, 1)))*(1+.012*np.sin(2*np.pi*rng.uniform(4, 7)*t+k))
        ph = 2*np.pi*np.cumsum(f0)/R+k
        v = sum(np.sin(h*ph)*(np.exp(-((h*f0-850)/330)**2)+.6*np.exp(-((h*f0-1350)/380)**2)+.15*np.exp(-((h*f0-2800)/600)**2)) for h in range(1, 13))
        x += .16*v*np.clip(t/rng.uniform(.05, .14), 0, 1)*np.exp(-2.6*t)
    return fade(band(x, 250, 9000), .01, .35)
HITS = [fx_pudding, fx_baseball, fx_mochi, fx_penguin, fx_kimbap]

# ---------- 화성과 곡 ----------
QUAL = {'': (0, 4, 7), 'm': (0, 3, 7), '7': (0, 4, 7, 10), 'm7': (0, 3, 7, 10), 'M7': (0, 4, 7, 11), '6': (0, 4, 7, 9), 'm6': (0, 3, 7, 9), 'sus': (0, 5, 7), 'dim': (0, 3, 6, 9), '5': (0, 7)}
PC = dict(zip('C C# D Eb E F F# G Ab A Bb B'.split(), range(12)))
def chord(s):
    root, q = re.match(r'([A-G][#b]?)(.*)', s).groups(); return PC[root], QUAL[q]
def voice(s, low): # low 위로 화음을 촘촘하게 쌓는다.
    r, q = chord(s); return sorted(low+((r+i-low) % 12) for i in q)
def root(s, low): return low+((chord(s)[0]-low) % 12)

# 두 마디가 한 묶음(시범, 응답)이다. 1~4 주제, 5~7 전개, 8 숨 고르기, 9~12 다시 주제, 13~14 마무리.
SONGS = [
 dict(name='푸딩 보사노바', base=72, tune=lambda m: add(.85*marimba(m), .35*bell(m+12, .5)),
  chords='C6 Am7 Dm7 G7 Em7 A7 Dm7 G7 FM7 Fm6 Em7 Am7 D7 G7 Dm7 G7 C6 Am7 Dm7 G7 Em7 A7 Dm7 G7 FM7 G7 Em7 G7', end='C6'),
 dict(name='야구장 홈런 생중계', base=70, tune=lambda m: add(.78*ballpark.organ(m), .20*ballpark.organ(m+12, .3), .22*horn(m, .20, .62)),
  chords='F C7 Dm7 Am7 Bb F Gm7 C7 Bb C7 Am7 Dm7 G7 C7 Gm7 C7 F C7 Dm7 Am7 Bb F Gm7 C7 Bb C7 F C7', end='F'),
 dict(name='달밤 떡메 장단', base=74, tune=lambda m: pluck(m, .7, .62, .035),
  chords='G D Em D G C G D C G Em Bm C D Em D G D Em D G C G D C D Em D', end='G'),
 dict(name='펭귄 국민체조', base=74, tune=lambda m: horn(m, .24, .62),
  chords='Bb F Gm Dm Eb Bb C7 F Eb F Dm Gm Eb C7 F F7 Bb F Gm Dm Eb Bb C7 F Eb F Gm F7', end='Bb'),
 dict(name='김밥 공장 디스코', base=76, tune=lambda m: add(.8*pluck(m, .35, .8), .3*horn(m, .16, .7)),
  chords='Am7 Am7 Dm7 G7 CM7 FM7 Dm7 E7 FM7 G7 Em7 Am7 Dm7 G7 E7 E7 Am7 Am7 Dm7 G7 CM7 FM7 Dm7 E7 FM7 G7 Am7 E7', end='Am'),
]
LEVEL = [0, 0, 1, 1, 2, 2, 2, 0, 2, 2, 3, 3, 3, 3]

class Mix:
    def __init__(self): self.dry = np.zeros((LONG+R, 2)); self.wet = np.zeros((LONG+R, 2))
    def put(self, at, x, gain=1., pan=0., send=.12):
        at = int(round(at)); n = min(len(x), LONG+R-at)
        if n <= 0: return
        lr = np.array([np.cos((pan+1)*np.pi/4), np.sin((pan+1)*np.pi/4)])*np.sqrt(2)
        y = x[:n, None]*gain*lr; self.dry[at:at+n] += y; self.wet[at:at+n] += y*send
    def done(self):
        n = int(.7*R); t = T(.7); ir = np.stack([rng.standard_normal(n)*np.exp(-8*t) for _ in 'LR'], 1); ir[:int(.012*R)] = 0
        ir = np.stack([band(ir[:, c], 350, 6000) for c in (0, 1)], 1); ir /= np.sqrt((ir**2).sum(0))
        N = LONG+R+n; wet = np.stack([np.fft.irfft(np.fft.rfft(self.wet[:, c], N)*np.fft.rfft(ir[:, c], N), N) for c in (0, 1)], 1)
        x = (self.dry+.9*wet[:LONG+R])[:LONG]
        k = int(.35*R); x[-k:] *= np.linspace(1, 0, k)[:, None]
        return x

def finish_break(wave, last_group, bar_samples, fade_seconds=.032):
    """마지막 응답 한 타 전 300ms는 잔향까지 비운다. 박자와 곡 길이는 그대로 둔다."""
    assert last_group.startswith('!')
    slot, kind = parse(last_group[1:])[-1]
    assert kind == 'tap'
    hit = round((round(len(wave) / bar_samples) - 2 + (4 + slot) / 8) * bar_samples)
    # Vorbis 인코딩 때 앞 마디의 잔향이 번질 여유를 둔다.
    start = hit - round(.34 * R)
    fade_out = round(fade_seconds * R)
    wave[start-fade_out:start] *= np.linspace(1, 0, fade_out)[:, None]
    wave[start:hit] = 0
    wave[hit:hit+64] *= np.linspace(0, 1, 64)[:, None]
    return wave

def parse(group):
    out, kind = [], 'tap'
    for c in group:
        if c == '(': kind = 'down'
        elif c == ')': kind = 'tap'
        else:
            out.append((int(c), kind)); kind = 'up' if kind == 'down' else kind
    return out

def melody(ch, name, count, bar, adapt=False, base=None):
    """화성이 달라지는 구간과 리믹스에서는 주제의 윤곽을 새 화음에 맞춘다."""
    tones = {n % 12 for n in voice(name, 60)}
    return house_band.melody(ch, bar, count, tones, base or SONGS[ch]['base'], adapt)


def tempo(bpm):
    global STEP, BAR, LONG
    STEP = R//4 if bpm == 120 else R*30/bpm; BAR = 8*STEP; LONG = int(round(30*BAR))

# 네 박 로고. 음정과 악기를 바꿔도 각 채널의 등장 리듬은 유지한다.
LOGOS = [
    ('flute', [(0,76),(1.5,79),(2,81),(3.5,79),(5,74),(6,76)]),
    ('horn', [(0,65),(1,69),(2,72),(3,77),(4.5,72),(5.5,77)]),
    ('flute', [(0,79),(2,81),(3,86),(4.5,83),(5,81),(6,79)]),
    ('horn', [(0,70),(1,74),(2,77),(3,77),(5,74),(6,70)]),
    ('guitar', [(0,64),(1,64),(1.5,67),(3,69),(4.5,64),(6,60)]),
]


def logo(m, ch, at, gain=1.):
    inst, line = LOGOS[ch]
    for k, n in line:
        # 짧은 로고에서만 두 악기를 한 옥타브로 겹친다.
        m.put(at+k*STEP, house_band.note(inst,n,round(1.45*STEP)),
              gain*[.115,.26,.11,.24,.32][ch], -.25, .23)
        m.put(at+k*STEP, marimba(n-12 if n >= 74 else n+12,.28), .095*gain, .28, .18)


def backing(m, ch, bar, name, lvl, reply, steady=False, straight=False):
    o = bar*BAR
    notes = voice(name, 55)
    house_band.groove(m, house_band.STYLES[ch], o, STEP, bar, root(name, 34), notes, level=lvl, reply=reply, steady=steady, straight=straight)
    if bar in (15,16):
        return
    # 각 채널의 빈 박을 채우는 악기. 시범과 응답의 접점은 arrange에서 비운다.
    if ch == 0:
        for k in range(16):
            m.put(o+(k*.5-.10)*STEP, shaker(), .102 if k%4==2 else .047, .54)
        for k in ((0,3,6) if reply else (2,5)):
            m.put(o+k*STEP, rim(), .11, -.48)
    elif ch == 1:
        # 둘째·넷째 박에 오르간 화음과 관중 박수를 함께 놓는다. 엇박은 비워 둔다.
        for n in notes[-3:]:
            m.put(o, ballpark.organ(n, 3.4*STEP/R, True), .040, -.5, .2)
            for k in (2, 6):
                m.put(o+k*STEP, ballpark.organ(n, .62*STEP/R), .062, -.42, .2)
        if lvl >= 1:
            hand = foley('clap', 650, 8500)
            for k in (2, 6):
                both = ballpark.claps(hand, 10*bar+k)*(.25 if lvl >= 2 else .17)
                at = round(o+k*STEP); m.dry[at:at+len(both)] += both; m.wet[at:at+len(both)] += both*.2
        if lvl >= 2:
            # 발을 두 번 구르고 손뼉을 치는 응원.
            for k in ((0, 1, 4, 5) if reply else (0, 4)):
                m.put(o+k*STEP, house_band.sample('tom'), .15 if k%4 == 0 else .09, .2, .1)
        if bar in (8, 24):
            # 여덟 마디가 끝날 때 오르간이 한 박 동안 계단을 오른다.
            for j, n in enumerate((notes+[notes[0]+12])[:4]):
                m.put(o+(6+.5*j)*STEP, ballpark.organ(n+12, .5*STEP/R), .085, .4-.2*j, .22)
    elif ch == 2:
        for k in ((0,3,4,6) if reply else (0,2.5,3,5,6)):
            low = k in (0,4,5)
            m.put(o+k*STEP, janggu(low), (.15 if steady and k%2 else .30) if low else .17, -.22 if low else .33)
        for j,k in enumerate((0,2,4,6)):
            m.put(o+k*STEP, pluck(notes[(j+1)%len(notes)], .46, .54, .018), .14, -.36, .26)
    elif ch == 3:
        for k in (1,3,5,7):
            m.put(o+k*STEP, shaker(), .16, -.45)
    else:
        for k in (1.5,3,5.5):
            m.put(o+k*STEP, pluck(notes[0]+12,.12,.75), .105, -.54)
    # B단에서는 긴 음을 얹고, 재현부에서는 채널의 로고가 다시 들린다.
    if 9 <= bar < 15 or 17 <= bar < 25:
        m.put(o,pad(voice(name,53),BAR/R+.1), .11, .1, .27)
    if bar == 17:
        logo(m,ch,o,.62)
    elif bar%4==2 and bar < 25:
        for j,k in enumerate((1,2.5,5)):
            n = notes[(j+bar//4)%len(notes)] + 12
            m.put(o+k*STEP,house_band.note('flute' if ch in (0,2) else 'horn',n,round(1.4*STEP)),
                  .054 if ch in (0,2) else .112,.48,.28)


def arrange(m, ch, bar, a, b, lvl, quick, last, acts, switch=False, continuous=False, phase=None):
    """정규·특집 공통. 교대 신호와 북 채움은 실제로 비는 반 박에만 둔다."""
    # 내 음이 반 박에 오는 구간은 셔플을 풀어 함께 떨어지게 한다.
    straight = any(slot % 2 for slot, _ in acts)
    backing(m, ch, bar, a, lvl, quick, continuous, straight)
    if not quick:
        backing(m, ch, bar+1, b, lvl, True, continuous, straight)
    if phase:
        name = a if quick else b
        chord_notes = voice(name, 55)
        arrangement.play(m, (bar if quick else bar+1)*BAR, STEP, house_band.STYLES[ch],
                         (chord_notes, chord_notes), phase, .78 if switch else 1.)
    span = 4 if quick else 8
    start = bar*BAR
    if not continuous and acts[-1][0] < span-1:
        cue = start+(span-1)*STEP
        if not switch:    # 채널이 바뀌면 리모컨 소리 하나만
            if ch == 3:
                m.put(cue, whistle(.125), .105, 0, .08)
            else:
                notes = voice(a, 79)
                m.put(cue, bell(notes[0], .145), .12, -.15, .09)
                m.put(cue+.5*STEP, bell(notes[-1], .098), .145, .15, .06)
        if not last and (bar % 4 == 3 or quick):
            # 매번 같은 세 번의 필인 대신, 두 구간마다 한 번 짧게 예고한다.
            for j in range(2):
                drum = janggu(False) if ch == 2 else snare() if ch in (3, 4) else rim()
                m.put(cue+(span+j*.5)*STEP, drum, .085+.04*j, -.2+.4*j)

    # 손이 닿기 직전부터 반주만 살짝 낮춘다. 신호와 응답을 뒤에 얹어 첫 접점을 보존한다.
    before, after = round(.012*R), round(.105*R)
    env = np.interp(np.arange(-before, after), [-before, 0, round(.028*R), after], [1, .71, .71, 1])
    for part in (0, span):
        for slot, _ in acts:
            at = round(start+(part+slot)*STEP)
            i = at-before
            for buf in (m.dry, m.wet):
                buf[i:i+len(env)] *= env[:, None]


def demo(m, ch, bar, acts, ask, hit, pop, pull):
    """엇박은 2.5dB 가볍게. sound.gd도 같은 강약으로 받는다."""
    for j, (slot, kind) in enumerate(acts):
        at = bar*BAR+slot*STEP
        strength = 10**(-2.5/20) if slot % 2 else 1.
        m.put(at, pop if kind == 'up' else hit, (POP if kind == 'up' else HIT[ch])*strength, 0, .05)
        m.put(at, SONGS[ch]['tune'](ask[j]), TUNE[ch]*strength, 0, .13)
        if kind == 'down':
            n = round((acts[j+1][0]-slot)*STEP)
            m.put(at, fade(pull[:n], .01, .025), PULL, 0, .05)

def build(ch, patterns, hit, pop, pull, continuous=False, *, dynamics=True):
    song = SONGS[ch]; m = Mix(); names = song['chords'].split(); table = []
    home = song['end']
    # 박자 신호 위에 각 방송의 로고를 연주한다.
    for k in range(4):
        m.put(2*k*STEP, block(980 if k<3 else 1310), .24, 0, .16)
    house_band.groove(m,house_band.STYLES[ch],0,STEP,0,root(home,34),voice(home,55))
    logo(m,ch,0)
    bar = 1               # 준비 네 박 다음 마디부터 센다.
    for g, group in enumerate(patterns):
        quick = group[0] == '!'; acts = parse(group.lstrip('!')); lvl = LEVEL[(bar-1)//2]
        a = names[bar-1]; b = a if quick else names[bar]
        adapt = quick or 9 <= bar <= 16
        ask = melody(ch,a,len(acts),2*g,adapt)
        answer = melody(ch,b,len(acts),2*g+1,adapt)
        if continuous:
            table += [n-song['base'] for n in ask]
        table += [n-song['base'] for n in answer]
        arrange(m, ch, bar, a, b, lvl, quick, g == len(patterns)-1, acts, continuous=continuous,
                phase=arrangement.phase(patterns, g) if dynamics else None)
        if not continuous:
            demo(m, ch, bar, acts, ask, hit, pop, pull)
        bar += 1 if quick else 2
    assert bar == 29, (song['name'], bar)
    # 닫는 네 박: 세 번 두드리고 으뜸화음으로 끝낸다.
    o = 29*BAR
    m.put(o, house_band.sample('snare'), .32)
    m.put(o+4*STEP, house_band.sample('splash'), .18, .25)
    for n in voice(home,60):
        m.put(o+4*STEP,house_band.note('horn',n,R),.105,-.22)
    for k in (0, 1, 2): m.put(o+k*STEP, kick(), .34, 0, .05); [m.put(o+k*STEP, song['tune'](n), .10, 0, .2) for n in voice(names[-1] if k == 1 else home, 60+2*k)[:3]]
    m.put(o+4*STEP, kick(), .4, 0, .1); m.put(o+4*STEP, bass(root(home, 36)+12, .8, 1.), .32)
    for j, n in enumerate(voice(home, 60)+voice(home, 72)): m.put(o+4*STEP+j*420, song['tune'](n), .13, -.4+.12*j, .35)
    m.put(o+4*STEP, noise(.9, 5000, 14000)*np.exp(-4.5*T(.9)), .05, .2, .2)
    if ch == 1:
        crowd(m, patterns)
    return finish_break(m.done(), patterns[-1], BAR), table

def crowd(m, patterns):
    """야구장 관중. 평소에는 반주보다 훨씬 작게 깔고, 연타 직전과 마지막 한 방에서 부푼다."""
    level = np.sqrt(np.mean(m.dry[round(BAR):round(28*BAR)]**2))
    points = [(0, 0), (1, 1)]
    bar = 1
    for g, group in enumerate(patterns):
        quick = group[0] == '!'
        bar += 1 if quick else 2
        if arrangement.phase(patterns, g) in ('pickup', 'build') or bar in (9, 17):
            points += [(bar-1, 1), (bar-.05, 2.6), (bar+.5, 1)]   # 한 마디 동안 커졌다가 박이 시작되면 물러난다.
    points += [(28.9, 1), (29.5, 4.5), (30, 4.5)]
    at, size = zip(*points)
    x = ballpark.bed(len(m.dry))
    m.dry += x*(level*.085*np.interp(np.arange(len(x))/BAR, at, size))[:, None]

HIT = [.52, .57, .63, .69, .58]; TUNE = [.29, .29, .30, .21, .24]; POP = .48; PULL = .14; SHINE = .19; MISS = .26; OOPS = .29

# ---------- 메뉴 음악 ----------
MENU = 'C6 Am7 Dm7 G7 Em7 A7 Dm7 G7 FM7 Fm6 Em7 Am7 Dm7 G7 C6 G7'.split()
# 타이틀에서 숟가락이 없는 박에 노래하는 방송국 주제. 같은 반주를 다이얼과 공유한다.
IDENT = [
    [(0,76),(1.5,79),(3,81),(4.5,79)], [(0,76),(1,72),(3,69),(5,72)],
    [(0,74),(1.5,77),(3,76),(4.5,74)], [(1,71),(3,74),(4,79)],
    [(0,76),(1.5,79),(3,81),(4.5,79)], [(0,76),(1,73),(3,69),(5,73)],
    [(0,74),(1.5,77),(3,81),(4.5,84)], [(0,83),(1,81),(3,79)],
    [(0,81),(3,79),(5,76)], [(0,80),(3,77),(5,74)],
    [(0,79),(3,76),(5,71)], [(0,72),(1,76),(3,79)],
    [(0,77),(1.5,81),(3,79),(4.5,77)], [(0,74),(1,71),(3,67),(5,71)],
    [(0,72),(1.5,76),(3,79),(4.5,76)], [(0,74),(3,71),(6,67),(7,71)],
]


def loop(m):          # 끝에 남은 잔향을 앞으로 접어 마지막 박이 첫 박으로 이어지게 한다.
    n = len(MENU)*BAR; x = m.done(); x[:2*R] += x[n:n+2*R]; return x[:n]
def menu_backing():
    m = Mix()
    for i, name in enumerate(MENU):
        o = i*BAR
        house_band.groove(m,'lobby',o,STEP,i+1,root(name,34),voice(name,55),level=2 if 4<=i<8 or i>=12 else 1)
        for k,n in IDENT[i]:
            m.put(o+k*STEP,house_band.note('piano',n,round(STEP*1.5)),.205,-.24,.24)
            if i<8 or i>=12:
                m.put(o+k*STEP,house_band.note('flute',n,round(STEP*1.35)),.076,.19,.25)
        if i in (7,15):
            m.put(o+7.5*STEP,house_band.sample('open'),.09,.44)
    return loop(m)


def menu_lead(ch, patterns):
    """방송별 멜로디. 홈 무대가 보여 주는 앞 네 구간의 시범과 응답 자리에만 음을 놓아 그림과 소리가 겹친다."""
    m = Mix(); song = SONGS[ch]
    for i, name in enumerate(MENU):
        acts = parse(patterns[i//2 % 4])
        notes = melody(ch, name, len(acts), i, True)
        for (slot, _), n in zip(acts, notes): m.put(i*BAR+slot*STEP, song['tune'](n), LEAD[ch]*(1 if slot % 4 == 0 else .82), 0, .25)
    return loop(m)
LEAD = [.116, .123, .115, .108, .111]

# ---------- 저장 ----------
def loudness(x):
    x = x if x.ndim == 2 else np.stack([x, x], 1)
    p = subprocess.run(['ffmpeg', '-hide_banner', '-f', 'f32le', '-ar', str(R), '-ac', '2', '-i', 'pipe:0', '-af', 'ebur128', '-f', 'null', '-'], input=x.astype(np.float32).tobytes(), capture_output=True)
    return float(re.findall(r'I:\s+(-?[\d.]+) LUFS', p.stderr.decode())[-1])
def seamless(x, rate=32000):  # 되풀이하는 소리를 이음매 없이 줄인다. 앱 용량 때문에 32kHz로 저장한다.
    n = len(x)*rate//R; return np.fft.irfft(np.fft.rfft(x, axis=0)[:n//2+1], n, axis=0)*rate/R
def limit(x, top=.84):  # 큰 봉우리만 부드럽게 누른다.
    a = np.abs(x); knee = top*.7; y = np.where(a > knee, knee+(top-knee)*np.tanh((a-knee)/(top-knee)), a); return np.sign(x)*y
def save(name, x, *opt, rate=R):
    x = np.asarray(x, np.float32); c = 1 if x.ndim == 1 else x.shape[1]
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'f32le', '-ar', str(rate), '-ac', str(c), '-i', 'pipe:0', *opt, str(OUT/name)], input=x.tobytes(), check=True)


def save_track(index, samples):
    """시범과 반주를 PCM 마스터에서 직접 인코딩하고 끝 샘플까지 검증한다."""
    import soundfile as sf

    path = OUT / f"show{index}.ogg"
    # 펭귄 편의 마지막 300ms 무음은 기본 품질에서 -63.9 dBFS까지 잔향이 번진다.
    compression = 0.2 if index == 3 else 0.5
    # 세 생성기 모두 검증이 끝난 파일만 교체한다. 인코딩 실패 시 이전 방송이 남는다.
    from tempfile import TemporaryDirectory
    with TemporaryDirectory(dir=OUT, prefix=".vorbis-") as folder:
        pending = Path(folder) / path.name
        # Vorbis의 첫 블록 작업 공간이 긴 방송 전체 크기로 할당되지 않도록 나눈다.
        with sf.SoundFile(pending, 'w', R, 2, format="OGG", subtype="VORBIS",
                          compression_level=compression) as stream:
            for i in range(0, len(samples), 8192):
                stream.write(np.asarray(samples[i:i+8192], dtype=np.float32))
        info = sf.info(pending)
        if (info.subtype, info.samplerate, info.channels, info.frames) != ("VORBIS", R, 2, len(samples)):
            raise ValueError(f"{path} 코덱, 샘플 수 또는 채널 확인 필요")
        pending.replace(path)


def jingle(notes, inst, tail=.8, extra=()):
    n = int((max(a for a, _ in notes)+tail)*R); x = np.zeros(n)
    for at, ms in notes:
        for q in ms:
            y = inst(q); k = int(at*R); y = y[:n-k]; x[k:k+len(y)] += y/np.sqrt(len(ms))
    for at, y in extra: k = int(at*R); y = y[:n-k]; x[k:k+len(y)] += y
    return fade(x, .001, .2)

def make(job, cherry=False):
    global rng
    ch, patterns, bpm = job; tempo(bpm); rng = np.random.default_rng(21+ch)  # 방송마다 따로 만들어도 결과가 같다.
    hit, pop, pull = HITS[ch](), fx_pop(), fx_stretch()
    x, table = build(ch, patterns, hit, pop, pull, continuous=cherry)
    beat_cues(x, patterns, cherry)
    g = 1.
    for _ in range(3): g *= 10**((TARGET-loudness(limit(x*g)))/20)
    if cherry:
        save_track('0_cherry', limit(x*g))
        (OUT/'tune0_cherry.json').write_text(json.dumps(table)+'\n')
        return
    save_track(ch, limit(x*g))
    # 푸딩 본방은 목소리에 숟가락 접점만 겹친다. hit0은 체리·리믹스와 시범 대조용으로 유지한다.
    if ch == 0:
        save('pudding_spoon.wav', limit(fx_pudding_spoon()*HIT[ch]*g))
    if ch == 2: save('pop.wav', limit(pop*POP*g)); save('stretch.wav', limit(pull*PULL*g))
    save(f'hit{ch}.wav', limit(hit*HIT[ch]*g)); save(f'tune{ch}.wav', limit(SONGS[ch]['tune'](SONGS[ch]['base'])*TUNE[ch]*g))
    print(ch, SONGS[ch]['name'], 'gain %.2f'%g, len(table), '음', flush=True)
    return table, g

def solo_name(ch):
    # 김밥은 84타 원본과 별도로 배포하던 피날레판 파일명을 유지한다.
    return '4_solo_94' if ch == 4 else f'{ch}_solo'


def pudding_finale(x, patterns):
    """반 박 단위로 13구간의 예고, 14~15구간의 연타, 16구간의 쉼을 편곡한다."""
    if patterns[-4:] != ['!2', '!02', '!02', '!2']:
        raise ValueError("푸딩 마지막 네 구간의 연타와 쉼에 맞춰 편곡을 확인하세요")
    start = len(x) - 5*BAR   # 네 구간과 결말 한 마디
    chords = SONGS[0]['chords'].split()

    def at(k):
        return round(start + k * STEP)

    def put(k, y, gain, pan=0):
        i = at(k)
        x[i:i+len(y)] += y[:, None] * gain * np.sqrt([1-pan, 1+pan])

    # 연타 직전 한 박과 마지막 두 타 아래를 비운다. 박자 신호는 편곡이 끝난 뒤 넣는다.
    levels = [(0, 1), (4, 1), (6, .6), (7.8, .3), (8, .93), (23.8, .93),
              (24, .16), (29, .16), (30, 1)]
    i, j = at(0), at(30)
    x[i:j] *= np.interp(np.arange(i, j), [at(k) for k, _ in levels],
                        [v for _, v in levels])[:, None]

    # 둘·넷의 숟가락과 겹치지 않게 가볍게 굴리고, 역재생 심벌을 첫 연타에서 끊는다.
    n = at(8) - at(4)
    put(4, fade(house_band.sample("splash")[:n][::-1], .12, .035), .35, -.35)
    for k, strength in [(4, .16), (5, .18), (6.5, .17), (7, .24), (7.5, .32)]:
        put(k, house_band.sample("tom" if k in (4, 7.5) else "snare"), strength, .18)

    # 연타가 시작되면 손은 정박에, 하이햇과 짧은 금관 응답은 그 사이에 둔다.
    put(8, house_band.sample("splash"), .24, .25)
    for bar, chord in enumerate(chords[-3:-1]):
        base = 8 + 8 * bar
        for k in range(1, 8, 2):
            put(base+k, house_band.sample("open" if k % 4 == 3 else "hat"), .17, -.36)
            if bar:
                for delta in (-.5, .5):
                    put(base+k+delta, house_band.sample("hat"), .12, .36)
        for k in ([3, 7] if not bar else [1, 3, 5]):
            for pitch, pan in zip(voice(chord, 55)[-3:], [-.6, .1, .6]):
                put(base+k, house_band.note("horn", pitch, round(.63*STEP)), .135, pan)

    # 마지막 '쉼 · 톡 · 쉼 · 톡'은 낮은 베이스만 남긴다.
    low = root(chords[-1], 34)
    for k in (24, 28):
        put(k, house_band.note("bass", low, round(1.65*STEP)), .27)
    finish_break(x, patterns[-1], BAR)


def cue_sounds():
    """준비는 낮은 나무 소리, 접점은 짧고 높은 소리. 꾹은 울림을 늘리고 떼기는 더 높인다."""
    tap = fade(modes(.065, [(1470, .72, 76), (3240, .36, 115), (2180, .25, 140)]))
    return {'ready': block(945)*.135, 'tap': tap*.19,
            'down': add(tap, block(910)*.7)*.19, 'up': block(1920)*.2}


def beat_cues(x, patterns, continuous=True):
    """반 박 단위 절대 위치에서 한 번만 반올림한다. 성공 효과음과 멜로디는 게임이 연주한다."""
    sounds = cue_sounds()
    offset = 8
    previous = -1
    for g, group in enumerate(patterns):
        span = 4 if group.startswith('!') else 8
        acts = parse(group.lstrip('!'))
        # 교대의 앞마디에는 시범음이 이미 있다.
        if not continuous:
            offset += span
        for part in range(0 if continuous else 1, 2):
            for slot, kind in acts:
                at = offset + slot
                # 마지막 타 앞 300ms 정적은 지킨다. 반 박 연타는 첫 타만 예고한다.
                last = g == len(patterns)-1 and part == 1 and slot == acts[-1][0]
                lead = 2 if last else 1
                if at - lead > previous and (continuous or slot >= lead):
                    i = round((at - lead)*STEP)
                    ready = sounds['ready']
                    x[i:i+len(ready)] += ready[:, None]
                i = round(at*STEP)
                cue = sounds[kind]
                x[i:i+len(cue)] += cue[:, None]
                previous = at
            offset += span


def solo_track(ch, show):
    global rng
    tempo(show['bpm'])
    rng = np.random.default_rng(21+ch)
    patterns = show['solo_patterns'].split()
    x, table = build(ch, patterns, None, None, None, continuous=True, dynamics=ch != 0)
    if ch == 0:
        pudding_finale(x, patterns)
    beat_cues(x, patterns)
    gain = 1.
    for _ in range(3):
        gain *= 10**((TARGET-loudness(limit(x*gain)))/20)
    save_track(solo_name(ch), limit(x*gain))
    (OUT/f'tune{ch}_solo.json').write_text(json.dumps(table)+'\n')
    print(show['short'], '연속 방송', len(table), '타', flush=True)

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    shows = json.loads((ROOT/'godot/game/shows.json').read_text())
    with ProcessPoolExecutor(5) as pool: tunes, gains = zip(*pool.map(make, [(i, s['patterns'].split(), s['bpm']) for i, s in enumerate(shows)]))
    g = float(np.mean(gains)); (OUT/'tune.json').write_text(json.dumps(tunes)+'\n')
    save('shine.wav', fx_shine()*SHINE*g); save('miss.wav', limit(fx_miss()*MISS*g)); save('oops.wav', limit(fx_oops()*OOPS*g))
    save('button.wav', fx_button()*.16*g); save('count.wav', limit(add(marimba(79, .25), .5*block(1000))*.3*g))
    # 박자 맞추기: 1초 뒤 '똑', 그 뒤로는 게임이 뒤쪽 1초만 되풀이한다.
    beat = np.zeros(2*R); y = add(marimba(79, .25), .8*block(1000)); beat[R:R+len(y)] = y; save('beat.wav', limit(beat*.5*g))
    big = fx_cheer(2.4); big = big/np.abs(big).max()
    both = lambda m: add(.8*marimba(m, .8), .4*bell(m+12, .8))
    save('win.wav', limit(jingle([(0, [67]), (.125, [72]), (.25, [76]), (.375, [79]), (.5, [76, 79, 84]), (.875, [77, 81, 86]), (1.125, [79, 84, 88])], both, 1.4, [(1.1, big*.55)])*.42))
    save('fine.wav', limit(jingle([(0, [67]), (.25, [72]), (.5, [76]), (.75, [74, 79]), (1.0, [72, 76])], both, .9)*.42))
    save('lose.wav', limit(jingle([(0, [67]), (.25, [66]), (.5, [65]), (.8, [60, 64])], lambda m: horn(m-5, .34, .5)*.9, .7)*.42))
    save_menu(shows); save_title(shows); save_perfect(); save_cheer()
    save('finish.wav', limit(fx_finish()))
    save('audience.wav', fx_audience())
    save_park(g)
    for ch, show in enumerate(shows):
        solo_track(ch, show)
    renew_songs()

def renew_songs():
    """찹쌀떡, 김밥의 본방 곡은 new_songs.py의 편곡이 최종본이다. 여기서 만든 같은 이름의 곡을 바꾼다."""
    subprocess.run([sys.executable, str(Path(__file__).with_name('new_songs.py')), str(OUT)], check=True)

def save_park(g):
    """야구 생중계에서 공용 효과음과 결과 음악을 대신한다. 크기와 길이는 공용 소리에 맞춘다."""
    P = ballpark
    save('park_miss.wav', limit(P.glove()*.34*g)); save('park_swing.wav', limit(P.swing()*.30*g))
    save('park_crowd.wav', P.crowd_hit(foley('clap', 650, 8500)))
    save('park_finish.wav', limit(fade(add(.62*P.roar(.44, .012, 1.3, .14), .34*fx_finish()), .002, .08)))
    save('park_cheer.wav', limit(P.roar(.7, .05, .75, .35)*.44))
    keys = lambda m: add(.62*P.organ(m, .5), .18*P.organ(m+12, .4), .34*horn(m, .3, .62))
    hand = P.claps(foley('clap', 650, 8500), 3).mean(1)
    clap3 = [(at, hand*.5) for at in (.25, .5, .875)]
    save('park_win.wav', limit(jingle([(0, [67]), (.125, [72]), (.25, [76]), (.375, [79]), (.5, [76, 79, 84]), (.875, [77, 81, 86]), (1.125, [79, 84, 88])], keys, 1.4, [(.5, P.roar(2., .5, .6, 1.)*.62)]+clap3)*.27))
    up = [(0, [67]), (.125, [72]), (.25, [76]), (.375, [79]), (.5, [77, 81, 84]), (.875, [79, 83, 86]), (1.25, [84]), (1.375, [88]), (1.5, [91]), (1.625, [84, 88, 91, 96])]
    save('park_perfect.wav', limit(jingle(up, keys, 1.9, [(0, P.crack()*.9), (.3, P.roar(3.2, .7, .5, 1.5)*.72)]+clap3)*.27))
    save('park_fine.wav', limit(jingle([(0, [67]), (.25, [72]), (.5, [76]), (.75, [74, 79]), (1.0, [72, 76])], keys, .9, [(.25, hand*.45), (.75, hand*.45)])*.42))
    save('park_lose.wav', limit(jingle([(0, [67]), (.25, [66]), (.5, [65]), (.8, [60, 64])], lambda m: P.organ(m, .36)*.8, .9, [(.3, P.groan(1.4)*.6)])*.42))

def save_cheer():
    """열 콤보마다 나는 환호. 네 박 사이의 빈틈에 들어가도록 0.7초로 끝낸다."""
    global rng
    rng = np.random.default_rng(10); c = fx_cheer(.7); save('cheer.wav', limit(fade(c/np.abs(c).max(), .005, .3)*.42))

def save_perfect():
    """시청률 100% 전용. win과 같은 악기로 한 옥타브 더 올라가 으뜸화음을 길게 울린다."""
    global rng
    rng = np.random.default_rng(100); big = fx_cheer(3.0); big = big/np.abs(big).max()
    both = lambda m: add(.8*marimba(m, .8), .4*bell(m+12, .8))
    up = [(0, [67]), (.125, [72]), (.25, [76]), (.375, [79]), (.5, [77, 81, 84]), (.875, [79, 83, 86]), (1.25, [84]), (1.375, [88]), (1.5, [91]), (1.625, [84, 88, 91, 96])]
    save('perfect.wav', limit(jingle(up, both, 1.9, [(1.6, big*.6)])*.42))

def save_title(shows):
    """타이틀의 숟가락 소리 2초. 메뉴 반주의 둘째와 넷째 박(500, 1500ms)에 본방과 같은 타격음과 음을 놓는다."""
    global rng
    make_hit = np.random.default_rng(21); rng = make_hit
    x = np.zeros(2*R); song = SONGS[0]
    for at, step in ((.5, 0), (1.5, 4)):
        for y in (HITS[0]()*HIT[0]*.28, song['tune'](song['base']+step)*TUNE[0]*.34):
            i = (int(at*R)+np.arange(len(y))) % len(x); x[i] += y   # 끝에 남은 울림은 앞으로 이어진다.
    save('title.wav', limit(x))

def save_menu(shows):
    # 앞서 만든 소리가 달라지지 않게 맨 끝에서 자기 난수로 만든다. 본방보다 6 LU 작다.
    global rng
    rng = np.random.default_rng(40); back = menu_backing(); leads = [menu_lead(i, s['patterns'].split()) for i, s in enumerate(shows)]
    g = 10**((TARGET-6-loudness(back+leads[0]))/20)
    save('menu.wav', limit(seamless(back*g)), rate=32000)
    save('dial.wav', fx_dial()*.24); save('static.wav', fx_static()*.055)
    for i, x in enumerate(leads): save(f'menu{i}.wav', limit(seamless(x*g).mean(1)), rate=32000)
    # 체리는 44개 제스처에 맞춘 원곡의 시범과 음높이 표를 유지한다.
    cherry = shows[0]['cherry']
    make((0, cherry['patterns'].split(), cherry['bpm']), cherry=True)

if __name__ == '__main__': main()
