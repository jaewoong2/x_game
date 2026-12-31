#!/usr/bin/env python3
"""다섯 방송의 60초 음악, 시범음, 효과음과 멜로디 표를 만든다. numpy와 ffmpeg가 필요하다.

  python3 scripts/sound.py [출력 폴더]    기본값은 godot/sound

박자표는 godot/game/shows.json을 읽는다. 멜로디는 박자표와 같은 자리에 놓인다. 시범 멜로디는 음악에 담고,
응답 멜로디는 비워 둔 채 음높이만 tune.json에 적는다. 게임은 맞힌 순간에 그 음을 채운다.
같은 입력은 매번 같은 소리를 만든다.
"""
import json, re, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT/'godot/sound'
R = 44100
STEP = R//4           # 반 박 250ms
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
def fx_pudding():   # 숟가락이 닿는 '팅'과 탱글한 '뽀잉'
    n = int(.3*R); t = T(.3)
    f = 300+230*(1-np.exp(-34*t))+75*np.exp(-9*t)*np.sin(2*np.pi*15*t)
    ph = 2*np.pi*np.cumsum(f)/R
    jelly = (np.sin(ph)+.38*np.sin(2*ph)+.14*np.sin(3*ph))*np.exp(-13*t)
    return fade(.8*jelly+modes(.3, [(2140, .28, 60), (3390, .2, 75), (5230, .1, 90)]))
def fx_office():    # 책상을 '탁' 치고 눈이 '번쩍'
    t = T(.2)
    up = tone(620+900*np.minimum(1, t/.07)**.7, len(t))
    return fade(modes(.2, [(410, .6, 48), (930, .45, 65), (1560, .25, 85)])+.35*noise(.2, 1200, 6000)*np.exp(-120*t)+.42*up*np.exp(-20*t))
def fx_mochi():     # 묵직한 '쿵'에 떡이 '찰싹' 붙는 소리
    t = T(.26)
    body = np.tanh(2.2*tone(92+150*np.exp(-42*t), len(t))*np.exp(-15*t))
    slap = noise(.26, 600, 3200)*np.exp(-65*t)*.55+noise(.26, 350, 1100)*np.exp(-24*t)*.3
    return fade(.75*body+slap+modes(.26, [(372, .35, 45), (812, .22, 70)]))
def fx_penguin():   # 날개를 마주치는 '짝'
    t = T(.2)
    return fade(noise(.2, 850, 3600)*(np.exp(-75*t)+.22*np.exp(-20*t))*.95+modes(.2, [(270, .35, 45), (540, .2, 60)]))
def fx_kimbap():    # 도마에 닿는 '탁'과 김이 바삭 잘리는 소리
    t = T(.18); crunch = noise(.18, 2400, 8000)
    grains = np.zeros(len(t))
    for at, a in ((0, 1), (.011, .6), (.021, .7), (.034, .4), (.047, .3)):
        k = int(at*R); grains[k:] += a*np.exp(-240*t[:len(t)-k])
    return fade(modes(.18, [(505, .75, 48), (1120, .5, 68), (1890, .25, 95)])+.5*crunch*grains)
def fx_pop():       # 떡이 떨어지는 '뽁'
    t = T(.13); return fade(tone(360+1150*np.minimum(1, t/.05)**1.6, len(t))*np.exp(-24*t)+.25*noise(.13, 900, 4000)*np.exp(-160*t))
def fx_stretch():   # 떡이 늘어나는 '쭈우욱'. 길게 누를수록 높아진다.
    sec = 1.8; t = T(sec); f = 170*2**(t*1.05)*(1+.02*np.sin(2*np.pi*(9+5*t)*t))
    ph = 2*np.pi*np.cumsum(f)/R
    x = np.sin(ph)+.6*np.sin(2*ph)+.4*np.sin(3*ph)+.2*np.sin(5*ph)
    return fade(np.tanh(x)*(.72+.28*np.sin(2*np.pi*(15+9*t)*t)), .05, .06)
def fx_shine():     # 정확히 맞혔을 때만 얹히는 짧은 반짝임
    return fade(modes(.28, [(3136, .5, 17), (4699, .3, 24), (6272, .16, 34)]), .003)
def fx_miss():      # 놓친 박: 힘 빠지는 '뚜웅'. 다음 박을 가리지 않게 0.2초 안에 끝난다.
    t = T(.2); ph = 2*np.pi*np.cumsum(330*2**(-t*4.2))/R
    return fade((np.sin(ph)+.35*np.sin(2*ph)+.2*np.sin(3*ph))*np.exp(-11*t), .004, .04)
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
HITS = [fx_pudding, fx_office, fx_mochi, fx_penguin, fx_kimbap]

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
 dict(name='푸딩 보사노바', base=72, tune=lambda m: add(.85*marimba(m), .35*bell(m+12, .5)), scale=(0, 2, 4, 5, 7, 9, 11),
  chords='C6 Am7 Dm7 G7 Em7 A7 Dm7 G7 FM7 Fm6 Em7 Am7 D7 G7 Dm7 G7 C6 Am7 Dm7 G7 Em7 A7 Dm7 G7 FM7 G7 Em7 G7', end='C6'),
 dict(name='졸린 사무실 재즈', base=70, tune=lambda m: epiano(m, .5), scale=(0, 2, 4, 5, 7, 9, 10),
  chords='FM7 Dm7 Gm7 C7 Am7 D7 Gm7 C7 BbM7 Bbm6 Am7 Dm7 G7 C7 Gm7 C7 FM7 Dm7 Gm7 C7 Am7 D7 Gm7 C7 BbM7 C7 Am7 C7', end='F6', key=5),
 dict(name='달밤 떡메 장단', base=74, tune=lambda m: pluck(m, .7, .62, .035), scale=(0, 2, 4, 7, 9),
  chords='G D Em D G C G D C G Em Bm C D Em D G D Em D G C G D C D Em D', end='G', key=7),
 dict(name='펭귄 국민체조', base=74, tune=lambda m: horn(m, .24, .62), scale=(0, 2, 4, 5, 7, 9, 11),
  chords='Bb F Gm Dm Eb Bb C7 F Eb F Dm Gm Eb C7 F F7 Bb F Gm Dm Eb Bb C7 F Eb F Gm F7', end='Bb', key=10),
 dict(name='김밥 공장 디스코', base=76, tune=lambda m: add(.8*pluck(m, .35, .8), .3*horn(m, .16, .7)), scale=(0, 2, 3, 5, 7, 8, 10),
  chords='Am7 Am7 Dm7 G7 CM7 FM7 Dm7 E7 FM7 G7 Em7 Am7 Dm7 G7 E7 E7 Am7 Am7 Dm7 G7 CM7 FM7 Dm7 E7 FM7 G7 Am7 E7', end='Am', key=9),
]
LEVEL = [0, 0, 1, 1, 2, 2, 2, 0, 2, 2, 3, 3, 3, 3]
CURVE = [(0, 1, 2, 1, 3, 2), (2, 1, 0, 1, 2, 3), (0, 2, 1, 3, 2, 4), (1, 2, 3, 2, 1, 2)]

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

def parse(group):
    out, kind = [], 'tap'
    for c in group:
        if c == '(': kind = 'down'
        elif c == ')': kind = 'tap'
        else:
            out.append((int(c), kind)); kind = 'up' if kind == 'down' else kind
    return out

def melody(song, name, count, curve, last, base):
    """화음 구성음을 따라 움직이고, 응답의 끝음은 으뜸음이나 3음에 내려앉는다."""
    r, q = chord(name); tones = [m for m in range(base-9, base+13) if (m-r) % 12 in q[:3]+((9,) if len(q) > 3 else ())]
    mid = min(range(len(tones)), key=lambda i: abs(tones[i]-base+3))
    out = [tones[np.clip(mid+curve[j]-1, 0, len(tones)-1)] for j in range(count)]
    if last:
        rest = [m for m in tones if (m-r) % 12 in q[:2]]; out[-1] = min(rest, key=lambda m: abs(m-out[-1]))
    return out

def backing(m, ch, song, bar, name, lvl, reply):
    """반주. 신호가 울리는 중고음은 비우고, 묶음 끝의 마지막 반 박에만 넘겨주는 소리를 넣는다."""
    o = bar*BAR; s = lambda k: o+k*STEP
    v = voice(name, 55); lo = root(name, 36 if ch != 2 else 38); fifth = lo+(chord(name)[1][2] if len(chord(name)[1]) > 2 else 7)
    for k in range(4): m.put(s(2*k), hat(.045), .10 if k else .13, .25)
    if ch == 0:
        for k, n, g in ((0, lo+12, .5), (3, fifth+12, .34), (4, fifth+12, .44), (7, lo+12, .3)): m.put(s(k), bass(n, .32, 1.1), g*.6, 0, .03)
        for k in ((0, 3, 6) if reply else (1, 4)):
            for j, n in enumerate(v): m.put(s(k)+j*180, pluck(n, .45, .45), .085, -.35)
        for k in range(16): m.put(s(k/2), shaker(), .11 if k % 4 == 2 else .06, .45)
        m.put(s(0), kick(), .3, 0, .02); m.put(s(4), kick(), .25, 0, .02)
        if lvl >= 1:
            for k in (0, 3, 6) if bar % 2 else (2, 5): m.put(s(k), rim(), .085, -.5)
    elif ch == 1:
        walk = [lo, lo+(chord(name)[1][1]), fifth, fifth+2 if chord(name)[1][1] == 4 else fifth+3]
        for k in range(4): m.put(s(2*k), bass(walk[k]+12, .36, 1.), .32, 0, .03)
        for k in range(4): m.put(s(2*k), block(1500 if k % 2 == 0 else 1150), .05, .6, .3)  # 벽시계
        for k in (2, 6): m.put(s(k), brush(), .26, -.2)
        for k in ((1, 6) if reply else (3,)):
            for n in v: m.put(s(k), epiano(n, .5), .07, -.3)
        if lvl >= 1: m.put(s(0), kick(), .24, 0, .02); m.put(s(4), kick(), .2, 0, .02)
        if lvl >= 2:
            for k in (3.33, 7.33) if not reply else (3.33,): m.put(s(k), hat(.04), .09, .3)
    elif ch == 2:
        for k, low, g in ((0, 1, .5), (3, 0, .14), (4, 1, .36), (6, 0, .16)) if bar % 2 else ((0, 1, .5), (2.5, 0, .1), (3, 0, .13), (5, 1, .3), (6, 0, .15)):
            m.put(s(k), janggu(low), g*.8, -.25 if low else .3, .15)
        arp = [lo+12, fifth+12, lo+24, fifth+12]
        for j, k in enumerate((0, 2, 4, 6)): m.put(s(k), pluck(arp[j], .6, .55), .17, -.3, .2)
        if lvl >= 2 and bar % 4 == 1: m.put(s(0), flute(v[-1]+12, 1.9), .055, .4, .6)
        if lvl >= 3: m.put(s(4), modes(.9, [(523, .4, 5), (787, .3, 7), (1310, .2, 9)]), .07, .5, .4)  # 꽹과리 대신 부드러운 징
    elif ch == 3:
        for k, n in ((0, lo), (4, fifth-12 if fifth-12 >= 34 else fifth)): m.put(s(k), horn(n+12, .3, .5), .34, -.15, .1); m.put(s(k), kick(), .3, 0, .03)
        for k in (2, 6):
            for n in v[:3]: m.put(s(k), horn(n, .14, .45), .075, .3)
            m.put(s(k), snare(), .2, .1)
        if lvl >= 1:
            for k in (3, 3.5) if not reply else (5, 5.5): m.put(s(k), snare(), .075, .1)
        if lvl >= 2: m.put(s(0), noise(.5, 5000, 13000)*np.exp(-7*T(.5)), .035, .4) if bar % 4 == 1 else None
    else:
        for k in range(4): m.put(s(2*k), kick(), .36, 0, .02); m.put(s(2*k+1), hat(.07), .15, .3)
        line = (0, 1.5, 3, 4, 5.5, 7) if bar % 2 else (0, 1, 2.5, 4, 5, 6.5)
        for j, k in enumerate(line): m.put(s(k), bass(lo+(12 if j % 3 == 1 else 0)+12, .15, 1.8), .27, 0, .02)
        for k in (2, 6): m.put(s(k), snare(), .17, -.1)
        for k in ((1.5, 3, 5.5) if reply else (3.5,)):
            for n in v: m.put(s(k), pluck(n, .16, .75), .06, -.4)
        if lvl >= 2 and not reply: m.put(s(6.5), noise(.22, 3000, 9000)*np.exp(-9*T(.22)), .035, .6)  # 증기
    if lvl >= 2: m.put(o, pad([n for n in voice(name, 52)], 2.05), .045 if ch != 2 else .035, 0, .3)
    # 마지막 반 박: 시범 뒤에는 '이제 네 차례' 신호, 응답 뒤에는 다음 시범으로 넘어가는 북소리
    if not reply:
        if ch == 3: m.put(s(7), whistle(.17), .13, 0, .15)
        else:
            up = [n for n in voice(name, 79)]
            for j, k in enumerate((7, 7.5)): m.put(s(k), bell(up[j*(len(up)-1)//1], .35), .115, 0, .25)
    else:
        for j, k in enumerate((7, 7.33, 7.67)): m.put(s(k), (janggu(0) if ch == 2 else snare() if ch in (3, 4) else rim()), .07+.03*j, -.2+.2*j)

def build(ch, patterns, hit, pop, pull):
    song = SONGS[ch]; m = Mix(); names = song['chords'].split(); table = []
    key = song.get('key', 0); home = song['end']
    # 여는 두 초: 네 박 신호 위로 화음이 올라가고 마지막 반 박에 시범을 부른다.
    for k in range(4): m.put(2*k*STEP, block(980 if k < 3 else 1310), .22, 0, .2); m.put(2*k*STEP, kick(), .26, 0, .02)
    for j, n in enumerate((voice(home, 60)+voice(home, 72))[:6]): m.put((2+j)*STEP, song['tune'](n), .12, -.3+.12*j, .25)
    for g, group in enumerate(patterns):
        acts = parse(group); a, b = names[2*g], names[2*g+1]
        ask = melody(song, a, len(acts), CURVE[g % 4], False, song['base'])
        answer = melody(song, b, len(acts), CURVE[(g+1) % 4], True, song['base'])
        table += [n-song['base'] for n in answer]
        backing(m, ch, song, 1+2*g, a, LEVEL[g], False); backing(m, ch, song, 2+2*g, b, LEVEL[g], True)
        for j, (slot, kind) in enumerate(acts):
            at = (1+2*g)*BAR+slot*STEP
            m.put(at, pop if kind == 'up' else hit, POP if kind == 'up' else HIT[ch], 0, .05)
            m.put(at, song['tune'](ask[j]), TUNE[ch], 0, .16)
            if kind == 'down':
                n = (acts[j+1][0]-slot)*STEP; m.put(at+.07*R, fade(pull[:int(n-.07*R)], .05, .03), PULL, 0, .05)
    # 닫는 두 초: 세 번 두드리고 으뜸화음으로 끝낸다.
    o = 29*BAR
    for k in (0, 1, 2): m.put(o+k*STEP, kick(), .34, 0, .05); [m.put(o+k*STEP, song['tune'](n), .10, 0, .2) for n in voice(names[-1] if k == 1 else home, 60+2*k)[:3]]
    m.put(o+4*STEP, kick(), .4, 0, .1); m.put(o+4*STEP, bass(root(home, 36)+12, .8, 1.), .32)
    for j, n in enumerate(voice(home, 60)+voice(home, 72)): m.put(o+4*STEP+j*420, song['tune'](n), .13, -.4+.12*j, .35)
    m.put(o+4*STEP, noise(.9, 5000, 14000)*np.exp(-4.5*T(.9)), .05, .2, .2)
    return m.done(), table

HIT = [.50, .52, .62, .60, .56]; TUNE = [.26, .30, .27, .25, .25]; POP = .5; PULL = .10; SHINE = .10; MISS = .34; OOPS = .34

# ---------- 메뉴 음악 ----------
MENU = 'F6 Em7 Dm7 G7 Em7 A7 Dm7 G7 F6 Fm6 Em7 A7 Dm7 G7 C6 C7'.split()
def loop(m):          # 끝에 남은 잔향을 앞으로 접어 마지막 박이 첫 박으로 이어지게 한다.
    n = len(MENU)*BAR; x = m.done(); x[:2*R] += x[n:n+2*R]; return x[:n]
def menu_backing():
    """본방의 네 박 신호와 헷갈리지 않게 두드리는 소리를 줄인 32초 반주."""
    m = Mix()
    for i, name in enumerate(MENU):
        s = lambda k: i*BAR+k*STEP
        for k, g in ((0, .20), (4, .14)):
            m.put(s(k), kick(), g, 0, .02); m.put(s(k), bass(root(name, 36)+(7 if k else 0), .48), .18 if k else .24)
        for k in (2, 6): m.put(s(k), brush(), .14 if k == 2 else .11, -.23)
        for k in (1, 3, 5, 7) if i % 4 != 3 else (1, 5): m.put(s(k)-.033*R, shaker(), .045 if k == 5 else .03, .32)
        for k in (0, 5) if i % 2 == 0 else (0, 3, 6):
            for j, n in enumerate(voice(name, 53)): m.put(s(k)+.008*R*j, epiano(n, .6 if k == 0 else .36), .043 if k == 0 else .029, -.32+j*.1, .2)
    return loop(m)
def menu_lead(ch, patterns):
    """방송별 멜로디. 홈 무대가 보여 주는 앞 네 구간의 시범과 응답 자리에만 음을 놓아 그림과 소리가 겹친다."""
    m = Mix(); song = SONGS[ch]
    for i, name in enumerate(MENU):
        acts = parse(patterns[i//2 % 4])
        notes = melody(song, name, len(acts), CURVE[(i//2+i % 2) % 4], i % 2 == 1, song['base'])
        for (slot, _), n in zip(acts, notes): m.put(i*BAR+slot*STEP, song['tune'](n), LEAD[ch]*(1 if slot % 4 == 0 else .82), 0, .25)
    return loop(m)
LEAD = [.150, .165, .150, .140, .140]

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
def jingle(notes, inst, tail=.8, extra=()):
    n = int((max(a for a, _ in notes)+tail)*R); x = np.zeros(n)
    for at, ms in notes:
        for q in ms:
            y = inst(q); k = int(at*R); y = y[:n-k]; x[k:k+len(y)] += y/np.sqrt(len(ms))
    for at, y in extra: k = int(at*R); y = y[:n-k]; x[k:k+len(y)] += y
    return fade(x, .001, .2)

def make(job):
    global rng
    ch, patterns = job; rng = np.random.default_rng(21+ch)  # 방송마다 따로 만들어도 결과가 같다.
    hit, pop, pull = HITS[ch](), fx_pop(), fx_stretch()
    x, table = build(ch, patterns, hit, pop, pull); g = 1.
    for _ in range(3): g *= 10**((TARGET-loudness(limit(x*g)))/20)
    save(f'show{ch}.mp3', limit(x*g), '-b:a', '128k')
    # 손으로 치는 소리는 시범에 쓴 것과 같은 파형, 같은 크기로 저장한다.
    if ch == 2: save('pop.wav', limit(pop*POP*g)); save('stretch.wav', limit(pull*PULL*g))
    save(f'hit{ch}.wav', limit(hit*HIT[ch]*g)); save(f'tune{ch}.wav', limit(SONGS[ch]['tune'](SONGS[ch]['base'])*TUNE[ch]*g))
    print(ch, SONGS[ch]['name'], 'gain %.2f'%g, len(table), '음', flush=True)
    return table, g

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    shows = json.loads((ROOT/'godot/game/shows.json').read_text())
    with ProcessPoolExecutor(5) as pool: tunes, gains = zip(*pool.map(make, [(i, s['patterns'].split()) for i, s in enumerate(shows)]))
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

if __name__ == '__main__': main()
