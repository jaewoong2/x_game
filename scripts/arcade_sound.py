#!/usr/bin/env python3
"""오락실 다섯 게임의 음악, 채보, 효과음을 만든다. numpy, soundfile 0.13 이상과 ffmpeg가 필요하다.

  uv run --with numpy --with soundfile python scripts/arcade_sound.py [출력 폴더]    기본값은 godot/sound

음악과 채보를 한 자리에서 만들므로 서로 어긋날 수 없다. 채보는 출력 폴더의 arcade/charts.json에 적는다.
  arcade/wax.ogg      왁뿌볼 뿌시기. 100 BPM, 볼 열두 개
  arcade/keys.ogg     키캡 콘서트. 138 BPM, 쉬움·보통(4키), 어려움(6키)이 한 곡을 함께 쓴다.
  arcade/burger.ogg   박자 버거. 120 BPM, 주문 열두 개와 마지막 탑
  arcade/toy.ogg      말랑이 만지기. 84 BPM 열여섯 마디를 끝없이 되풀이한다.
  arcade/remix.ogg   오락실 리믹스. 120 BPM, 여섯 게임이 열여덟 구간을 이어받는다.
시각은 모두 음원 처음부터의 ms, 음높이는 MIDI 번호다. 같은 입력은 매번 같은 소리를 만든다.
"""
import json, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sound as S      # 출력 폴더 인자도 sound.py가 읽는다.
import house_band as band

R = S.R
OUT = S.OUT/'arcade'
T, fade, tone, noise, modes, add = S.T, S.fade, S.tone, S.noise, S.modes, S.add


def begin(bpm, bars, seed):
    S.tempo(bpm)
    S.LONG = int(round(bars*S.BAR))
    S.rng = np.random.default_rng(seed)
    return S.Mix()


def ms(step):          # 반 박 단위 위치를 음원의 ms로
    return round(step*S.STEP/R*1000)


def master(name, mix, loop=False, quiet=0):
    x = mix.done()
    if loop:           # 끝에 남은 울림을 앞으로 접는다.
        n = int(round(16*S.BAR)); x[:len(x)-n] += x[n:]; x = x[:n]
    g = 1.
    for _ in range(3): g *= 10**((S.TARGET-quiet-(4 if loop else 0)-S.loudness(S.limit(x*g)))/20)
    x = S.limit(x*g)
    import soundfile as sf
    path, pending = OUT/f'{name}.ogg', OUT/f'.{name}.pending'
    with sf.SoundFile(pending, 'w', R, 2, format='OGG', subtype='VORBIS', compression_level=.5) as file:
        for i in range(0, len(x), R): file.write(x[i:i+R].astype(np.float32))    # 한 번에 쓰면 인코더가 죽는 환경이 있다.
    info = sf.info(pending)
    assert (info.samplerate, info.channels, info.frames) == (R, 2, len(x)), path
    pending.replace(path)       # 검증이 끝난 파일만 바꾼다.
    return round(len(x)/R*1000)


def count_in(m, at=0):
    for k in range(4):
        m.put((at+2*k)*S.STEP, S.block(980 if k < 3 else 1310), .30, 0, .16)


def groove(m, style, bar, name, level, reply=False, form=None, *, remaining=None):
    band.groove(m, style, bar*S.BAR, S.STEP, form or bar, S.root(name, 34), S.voice(name, 55), level=level, reply=reply, steady=True)

    if remaining:
        finale(m, bar, name, style, remaining)


def finale(m, bar, name, style, remaining):
    # 마디 수가 제각각인 오락실은 결말 직전 다섯 마디를 거꾸로 센다.
    mode = {5:'pickup', 4:'build', 3:'launch', 2:'peak', 1:'break'}.get(remaining)
    if mode:
        notes = S.voice(name, 55)
        S.arrangement.play(m, bar*S.BAR, S.STEP, style, (notes, notes), mode, .84)


# ---------- 왁뿌볼 ----------
# 볼 하나에 두 마디(반 박 16칸). 괄호는 꾹이다. 첫 박에서 시작해 다음 볼까지 두 박을 비운다. 마지막 숫자가 와장창 깨는 한 방이다.
BALLS = ['0 4 8 12', '0 4 8 12', '0 4 6 8 12', '0 2 4 8 12', '0 (4-8) 12', '0 4 6 8 10 12',
         '0 2 4 (6-10) 12', '0 4 6 8 10 12', '0 3 6 8 10 12', '(0-4) 6 8 10 12', '0 2 4 6 7 8 10 12', '0 2 3 4 6 8 10 11 12']
WAX_CHORDS = 'Am7 D7 GM7 CM7 F#dim B7 Em7 E7 Am7 D7 GM7 Em7 CM7 D7 Bm7 Em7 CM7 B7 Em7 Em7 Am7 D7 GM7 B7'.split()


def tokens(text):
    for token in text.split():
        if token[0] == '(':
            a, b = token[1:-1].split('-'); yield int(a), int(b)
        else:
            yield int(token), None


def wax():
    m = begin(100, 27, 301); notes = []
    count_in(m)
    groove(m, 'sneak', 0, 'Em7', 0, form=1)
    for g, text in enumerate(BALLS):
        base = 8+16*g; level = 0 if g < 2 else 1 if g < 5 else 2 if g < 10 else 3
        for half in (0, 1):
            groove(m, 'sneak' if g < 6 else 'funk', 1+2*g+half, WAX_CHORDS[2*g+half], level, bool(half), form=2+(2*g+half) % 6,
                   remaining=2*(len(BALLS)-g)-half)
        hits = list(tokens(text))
        for j, (at, end) in enumerate(hits):
            name = WAX_CHORDS[2*g+int(at >= 8)]
            scale = S.voice(name, 69)+S.voice(name, 81)
            last = j == len(hits)-1
            p = S.voice(name, 81)[0] if last else scale[(j*2+g) % 5]
            n = dict(t=ms(base+at), g=g, p=p)
            if end: n.update(k='hold', e=ms(base+end))
            if last: n['smash'] = True
            notes.append(n)
        # 볼이 굴러 들어오는 '도로록'
        for j in range(3): m.put((base+13.5+j*.5)*S.STEP, S.rim(), .06+.02*j, -.4+.4*j)
    end = 25*8
    for j, n in enumerate(S.voice('Em7', 64)+S.voice('Em7', 76)): m.put(end*S.STEP+j*500, S.marimba(n, .8), .16, -.4+.1*j, .35)
    m.put(end*S.STEP, S.kick(), .4)
    length = master('wax', m)
    return dict(bpm=100, start=ms(8), ending=ms(end), end=min(length, ms(end+8)), base=74, notes=notes,
                groups=[[ms(8+16*g), ms(8+16*(g+1))] for g in range(len(BALLS))])


# ---------- 키캡 콘서트 ----------
KEY_CHORDS = ('Am7 | FM7 G Em7 Am7 | Am7 FM7 G C Am7 FM7 G E7 | FM7 G Em7 Am7 Dm7 G C6 E7 | FM7 Em7 Dm7 E7 | '
              'FM7 G Em7 Am7 Dm7 G C6 E7 | FM7 G Em7 Am7 FM7 G Am7 Am7').replace('|', ' ').split()
# 한 마디 한 줄. '16분음표 자리:음높이:길이'
INTRO = ['0:69:4 4:72:4 8:76:4 12:74:4', '0:74:4 4:71:4 8:67:8', '0:76:4 4:79:4 8:83:4 12:79:4', '0:81:12']
VERSE = ['0:69:2 2:72:2 4:76:2 6:72:2 8:74:2 10:72:2 12:69:3', '0:69:2 2:72:2 4:77:2 6:76:2 8:72:6',
         '0:74:2 2:71:2 4:67:2 6:71:2 8:74:2 10:76:2 12:74:3', '0:72:3 3:76:3 6:79:2 8:76:7',
         '0:69:2 2:72:2 4:76:2 6:72:2 8:74:2 10:72:2 12:69:2 14:71:2', '0:69:2 2:72:2 4:77:2 6:81:2 8:79:2 10:77:2 12:76:2 14:77:2',
         '0:79:3 3:74:3 6:71:2 8:74:2 10:76:2 12:77:2 14:79:2', '0:80:4 4:76:4 8:71:4 12:68:2 14:71:2']
CHORUS = ['0:81:3 3:81:3 6:79:2 8:77:2 10:79:2 12:81:2 14:84:2', '0:83:3 3:79:3 6:74:2 8:79:7',
          '0:79:3 3:79:3 6:76:2 8:74:2 10:76:2 12:79:2 14:83:2', '0:81:3 3:76:3 6:72:2 8:76:7',
          '0:77:2 2:76:2 4:74:2 6:77:2 8:81:2 10:79:2 12:77:2 14:76:2', '0:74:2 2:76:2 4:77:2 6:79:2 8:83:3 11:81:3 14:79:2',
          '0:84:3 3:79:3 6:76:2 8:79:2 10:81:2 12:79:3', '0:80:7 8:83:7']
BRIDGE = ['0:81:11 12:79:3', '0:79:7 8:76:7', '0:77:7 8:74:6', '0:76:2 2:80:2 4:83:2 6:80:2 8:76:2 10:80:2 12:83:1 13:84:1 14:86:2']
FINALE = CHORUS[:4]+['0:81:2 2:77:2 4:81:2 6:84:2 8:81:2 10:77:2 12:81:2 14:84:2', '0:83:2 2:79:2 4:83:2 6:86:2 8:83:2 10:79:2 12:83:2 14:86:2',
                     '0:84:2 2:81:2 4:76:2 6:81:2 8:84:2 10:81:2 12:88:3', '0:81:12']
LINES = INTRO+VERSE+CHORUS+BRIDGE+CHORUS+FINALE
HOT = set(range(13, 21))|set(range(25, 41))     # 후렴이 있는 마디


def lanes(events, count, near):
    """음이 오르면 오른쪽, 내리면 왼쪽으로 간다. 같은 칸은 near(16분음표)보다 촘촘히 나오지 않고 꾹 누르는 칸은 비워 둔다."""
    out, free, spot, before, way = [], [-99]*count, count//2-1, None, 1
    for at, notes in events:
        used = []
        for j, (pitch, length, sound) in enumerate(notes):
            if j == 0:
                move = 0 if before is None else int(np.sign(pitch-before))*(2 if abs(pitch-before) > 4 else 1)
                if before is not None and move == 0: move = way
                goal = spot+move
                if not 0 <= goal < count: goal = spot-move
                before = pitch
            else:
                goal = count-1-used[0]          # 둘째 키는 다른 손으로 누른다.
            order = sorted(range(count), key=lambda c: (abs(c-goal), c))
            open_lanes = [c for c in order if c not in used and free[c]+near <= at]
            if not open_lanes: continue
            lane = open_lanes[0]
            if j == 0: way = 1 if lane >= spot else -1; spot = lane
            used.append(lane); hold = length >= 6
            free[lane] = at+(length if hold else 0)
            out.append((at, lane, pitch, length if hold else 0, sound))
    return out


def key_chart(level):
    count = 6 if level == 2 else 4
    events = []
    for i, line in enumerate(LINES):
        bar = i+1; grid = {}
        for part in line.split():
            at, pitch, length = map(int, part.split(':'))
            if level == 0 and at % 4: continue
            if level == 0 and length < 4: length = 2
            grid[at] = [(pitch, length, 'lead')]
        if level >= 1 and bar in HOT:
            for at in ((0,) if level == 1 else (0, 8)):
                if at in grid: grid[at].append((grid[at][0][0]-12, 1, 'kick'))
        if level == 2:
            if bar >= 5:
                for at in (4, 12):              # 비어 있는 스네어 자리를 채운다.
                    grid.setdefault(at, [(before_pitch(grid, at), 1, 'snare')])
            if bar >= 25 and bar % 2 and bar < 40:
                for at in (5, 7, 13):
                    grid.setdefault(at, [(before_pitch(grid, at)+3, 1, 'hat')])
        if bar in (8, 12, 16, 19, 24, 28, 31, 36):
            # 짧은 두 음으로 맺고 남은 선율은 밴드가 받는다. 다음 첫 박까지 1.30~1.42초.
            at, pitch, length = next(tuple(map(int, part.split(':'))) for part in line.split()
                                     if 3 <= int(part.split(':')[0]) <= 4)
            grid = {0: grid[0], at: [(pitch, length, 'lead')]}
        events += [(16*bar+at, notes) for at, notes in sorted(grid.items())]
    # 쉬움은 한 칸씩 천천히, 어려움은 같은 손가락의 8분음표까지 허락한다.
    made = lanes(events, count, 4 if level == 0 else 2)
    notes = []
    for at, lane, pitch, hold, sound in made:
        n = dict(t=ms(at/2), l=lane, g=at//64, p=pitch)
        if hold: n.update(k='hold', e=ms((at+hold)/2))
        if sound != 'lead': n['s'] = sound
        notes.append(n)
    return dict(lanes=count, notes=notes)


def before_pitch(grid, at):
    keys = [k for k in grid if k <= at]
    return grid[max(keys)][0][0] if keys else 72


def lead(pitch, sec):
    """맞힌 소리와 같은 음색. 음악에는 작게 깔고, 누른 순간 게임이 또렷하게 겹친다."""
    return add(.7*S.pluck(pitch, max(.32, sec), .66), .34*S.horn(pitch, max(.16, sec*.9), .55))


def keys():
    m = begin(138, 43, 302)
    count_in(m)
    for i, name in enumerate(KEY_CHORDS):
        bar = i
        calm = 21 <= bar < 25
        level = 0 if bar < 1 or calm else 1 if bar < 5 else 2 if bar < 13 else 3
        groove(m, 'disco' if not calm else 'lobby', bar, name, level, bool(bar % 2), form=2+bar % 6,
               remaining=len(KEY_CHORDS)-bar)
        o = bar*S.BAR
        if bar in HOT:
            for k in (0, 2, 4, 6): m.put(o+k*S.STEP, S.kick(), .16)
            m.put(o, S.pad(S.voice(name, 53), S.BAR/R+.1), .13, .1, .27)
        if calm: m.put(o, S.pad(S.voice(name, 57), S.BAR/R+.1), .2, 0, .3)
        if bar in (5, 13, 25, 33): m.put(o, band.sample('splash'), .22, .3)
        if bar in (12, 24, 32):
            for j in range(8): m.put(o+(4+j*.5)*S.STEP, band.sample('snare'), .07+.03*j, -.2+.05*j)
        if bar:
            for part in LINES[bar-1].split():
                at, pitch, length = map(int, part.split(':'))
                m.put(o+at/2*S.STEP, lead(pitch, length*S.STEP/2/R), .17, .08, .22)
    end = 41*8
    for j, n in enumerate(S.voice('Am', 57)+S.voice('Am', 69)): m.put(end*S.STEP+j*300, S.epiano(n, 1.2), .17, -.4+.13*j, .35)
    m.put(end*S.STEP, S.kick(), .5); m.put(end*S.STEP, band.sample('splash'), .24, .2)
    length = master('keys', m, quiet=4)         # 키를 누르는 소리가 음악 위로 또렷하게 나온다.
    return dict(bpm=138, start=ms(8), ending=ms(end), end=min(length, ms(end+8)), base=76, levels=[key_chart(i) for i in range(3)])


# ---------- 박자 버거 ----------
# P 패티, C 치즈, L 양상추, T 토마토, O 양파, E 달걀, A 베이컨, B 위쪽 빵. x 양말, y 오리, z 자명종은 보내야 한다.
ORDERS = ['4P 8L 12B', '2P 8C 12B', '2L 8P 12B', '2P 6C 8T 12B', '2P 6x 8L 12B', '2L 6T 8P 10E 12B',
          '2P 6C 8P 10C 14y 16L 20B', '2O 8P 10E 12A 14L 18z 20B', '2P 7C 10P 12z 14O 16L 20B', '2L 6T 8P 10C 12O 14x 16A 20B',
          '2P 6C 8A 10y 12E 14T 16L 20B', '2P 6C 8L 10T 12P 14C 16O 18E 20A 22P 24z 26L 28B']
LEAD = 2      # 재료가 나오기 전에 화면을 익히는 마디
BURGER_CHORDS = ('F F Bb C F Dm Gm C F F7 Bb Bbm6 F Dm Gm C Bb C Am7 D7 Gm C F F7 Bb C F Dm Gm C C').split()


def quack():
    t = T(.17); f = 520*(1+.25*np.exp(-30*t))-900*t
    ph = 2*np.pi*np.cumsum(f)/R
    return fade(S.band(np.sign(np.sin(ph))*.5+.5*np.sin(2*ph), 500, 3200)*np.exp(-9*t), .004, .04)


def burger():
    # 주문 하나는 두 마디나 세 마디다. 두 번째 주문부터 새 빵 한 박 뒤에 첫 재료가 온다.
    spans = [-(-(int(text.split()[-1][:-1])+4)//8)*8 for text in ORDERS]
    bars = sum(spans)//8
    m = begin(120, LEAD+bars+1, 303); notes, groups = [], []
    count_in(m, 8*(LEAD-1))
    for bar in range(LEAD): groove(m, 'ska', bar, 'F', 0, form=1)
    base = 8*LEAD
    for bar in range(bars):
        name = BURGER_CHORDS[bar % len(BURGER_CHORDS)]
        energy = 0 if bar < 4 else 1 if bar < 8 else 2 if bar < 22 else 3
        groove(m, 'ska', bar+LEAD, name, energy, bool(bar % 2), form=2+bar % 6, remaining=bars-bar)
    for g, text in enumerate(ORDERS):
        span = spans[g]
        groups.append([ms(base), ms(base+span)])
        for j, token in enumerate(text.split()):
            at, item = int(token[:-1]), token[-1]
            name = BURGER_CHORDS[((base+at)//8-LEAD) % len(BURGER_CHORDS)]
            scale = S.voice(name, 65)+S.voice(name, 77)
            n = dict(t=ms(base+at), g=g, i=item, p=scale[min(j, len(scale)-1)])
            if item in 'xyz':
                n['k'] = 'trap'
            notes.append(n)
        bell = S.bell(89, .5)
        m.put((base+span-2)*S.STEP, bell, .16, .2, .2)              # 다 됐다는 '딩'
        base += span
    end = base
    m.put(end*S.STEP, S.kick(), .45); m.put(end*S.STEP, band.sample('splash'), .22, .2)
    for j, n in enumerate(S.voice('F6', 60)+S.voice('F6', 72)): m.put(end*S.STEP+j*420, S.horn(n, .6, .5), .12, -.4+.1*j, .3)
    # 주문마다 달라지는 준비음와 함정 경고는 플레이 시계가 채보에서 읽어 재생한다.
    S.save('arcade/brush.wav', level(S.brush(), .35))
    length = master('burger', m)
    return dict(bpm=120, start=ms(8*LEAD), ending=ms(end), end=min(length, ms(end+8)), base=70, notes=notes, groups=groups)


# ---------- 말랑이 ----------
TOY_CHORDS = 'FM7 Em7 Dm7 CM7 FM7 Em7 Am7 Am7 Dm7 G7 CM7 Am7 Dm7 G7 CM7 C6'.split()
TOY_LINE = [(0, 76), (3, 72), None, (2, 74), (5, 69), None, (0, 67), (3, 72), None, (2, 76), (4, 79), None, (1, 74), (4, 71), None, (0, 72)]


def toy():
    m = begin(84, 18, 304)
    for bar, name in enumerate(TOY_CHORDS):
        o = bar*S.BAR
        for k in (0, 5): m.put(o+k*S.STEP, band.sample('kick'), .3)
        for k in (2, 6): m.put(o+k*S.STEP, S.brush(), .3, .1, .2)
        for k in range(8): m.put(o+(k+(.12 if k % 2 else 0))*S.STEP, S.shaker(), .06 if k % 2 else .035, .45)
        r = S.root(name, 34)
        for k, up in ((0, 0), (3, 7), (5, 12)): m.put(o+k*S.STEP, band.note('bass', r+up, round(2*S.STEP)), .3, 0, .03)
        for j, n in enumerate(S.voice(name, 55)): m.put(o+j*600, S.epiano(n, 1.9), .13, -.4+.2*j, .3)
        for j, n in enumerate(S.voice(name, 60)[1:]): m.put(o+3.1*S.STEP+j*300, S.epiano(n, .5), .07, .4, .3)
        # 자유 놀이의 반복곡은 중간에만 가볍게 밀도를 높여 처음으로 돌아갈 여백을 둔다.
        if 8 <= bar < 14:
            for k in ((1, 5) if bar < 11 else (1, 3, 5, 7)):
                m.put(o+k*S.STEP, band.note("muted", r+24, round(.42*S.STEP)), .14, -.45)
                m.put(o+(k+.5)*S.STEP, band.sample("hat"), .085, .36)
        tune = TOY_LINE[bar]
        if tune: m.put(o+tune[0]*S.STEP, S.bell(tune[1], 1.4), .09, .3, .5)
    length = master('toy', m, True)
    return dict(bpm=84, end=length)


# ---------- 효과음 ----------
GAP = .09     # 키를 누르고 올라올 때까지. arcade.gd의 GAP과 같다.


def level(x, peak): return x/np.abs(x).max()*peak


def crackle(sec, count, lo, hi, fall):
    """얇은 왁스가 부서지는 소리. 짧은 파편 소리를 불규칙하게 겹친다."""
    n = int(sec*R); x = np.zeros(n)
    for _ in range(count):
        at = int(S.rng.beta(1, 3.2)*(n-1500)); f = S.rng.uniform(lo, hi); d = S.rng.uniform(300, 900)
        t = T(.02); y = (np.sin(2*np.pi*f*t)+.7*S.rng.standard_normal(len(t)))*np.exp(-d*t)
        x[at:at+len(y)] += y*S.rng.uniform(.25, 1)*np.exp(-fall*at/R)
    return x


def toy_fx():
    """누르는 몸통 소리와 손끝을 따라 떨어지는 소리. 단독 생성해도 같은 파형을 쓴다."""
    OUT.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(84012)

    def puff(sec, lo, hi, attack=.003):
        air = S.band(rng.standard_normal(int(sec*R)), lo, hi)
        return level(fade(air*np.exp(-3*T(sec)/sec), attack, .02), 1)

    def bend(sec, start, end, wobble=0, rate=12, grit=.18):
        t = T(sec)
        f = end+(start-end)*np.exp(-5*t/sec)+wobble*np.sin(2*np.pi*rate*t)*np.exp(-2*t/sec)
        ph = 2*np.pi*np.cumsum(f)/R
        return fade((np.sin(ph)+grit*np.sin(2*ph))*np.exp(-3*t/sec), .002, .018)

    def after(delay, x):
        return np.pad(x, (round(delay*R), 0))

    def pair(name, press, lift):
        for action, x in [('press', press), ('lift', lift)]:
            # 잡음이 많은 소재도 짧은 뽁 소리와 비슷한 크기로 맞춘다.
            gain = min(.46/np.abs(x).max(), .092/np.sqrt(np.mean(x*x)))
            S.save(f'arcade/toy_{name}_{action}.wav', x*gain)

    # 과즙이 터지는 한 방과 씨앗이 연이어 튀는 두 방.
    pair('peach', add(bend(.18, 480, 205, 115), .5*puff(.08, 650, 2600)),
         bend(.12, 230, 510, 65))
    pair('berry', add(bend(.085, 620, 370), after(.044, .7*bend(.08, 840, 580)), .5*puff(.05, 2200, 5400)),
         add(puff(.05, 1500, 4500), bend(.082, 390, 820)))
    # 발바닥의 톡, 솜털 사이로 새는 삑, 물범의 통통.
    pair('paw', add(puff(.11, 280, 1150), .65*bend(.093, 350, 170)),
         add(.45*puff(.09, 550, 1900), bend(.105, 430, 630, 45)))
    pair('chick', add(.8*puff(.12, 900, 3800), bend(.125, 920, 710, 310, 8, .07)),
         bend(.092, 760, 1280, 130, 10, .06))
    pair('seal', add(bend(.14, 320, 152, 60), after(.084, .6*bend(.13, 285, 185))),
         bend(.165, 290, 470, 120, 9, .38))
    # 찹쌀떡은 길게 달라붙고 만두는 피가 접혔다가 짧게 튄다.
    pair('mochi', add(bend(.26, 260, 116, 60, 7, .4), .65*puff(.18, 260, 1450, .012)),
         add(.4*puff(.13, 450, 2000), bend(.143, 130, 330), after(.075, .7*bend(.09, 240, 560))))
    pair('dumpling', add(bend(.165, 215, 150, 80, 15), .7*puff(.12, 680, 1800),
                         after(.055, .47*puff(.08, 350, 900))),
         add(bend(.105, 195, 370, 80), .7*puff(.055, 500, 1550)))
    # 빨판 세 개가 차례로 떨어지는 문어와 목주머니가 울리는 개구리.
    pair('octopus', add(bend(.13, 140, 370), after(.052, .85*bend(.11, 210, 490)),
                        after(.119, .6*bend(.12, 125, 270))),
         add(bend(.09, 250, 570), after(.065, .65*bend(.1, 170, 430))))
    pair('frog', add(bend(.23, 310, 145, 62, 29, .68), .65*puff(.135, 380, 1650)),
         bend(.14, 210, 420, 95, 23, .56))
    # 빵 껍질의 마찰, 구름의 공기, 푸딩의 흔들리는 저음.
    pair('bread', add(puff(.18, 200, 980), .38*puff(.125, 1800, 4700), .36*bend(.105, 175, 98)),
         add(puff(.15, 420, 1800, .014), .5*puff(.074, 2200, 4500)))
    pair('cloud', add(puff(.29, 580, 3200, .028), .35*puff(.22, 2900, 6200, .045)),
         puff(.23, 1100, 4400, .032))
    pair('pudding', add(bend(.32, 305, 205, 135, 10), .35*puff(.09, 350, 1500)),
         bend(.28, 220, 300, 145, 12))

    # 토끼의 두 번 튀는 귀, 귤 알갱이, 고래의 물방울과 별 젤리 끝의 잔떨림.
    pair('bunny', add(.6*puff(.09, 540, 1950), bend(.09, 520, 320)),
         add(bend(.074, 410, 720), after(.072, .72*bend(.094, 530, 920))))
    pair('tangerine', add(bend(.125, 550, 250, 120, 18), .52*puff(.115, 1300, 4100),
                          after(.06, .6*bend(.083, 730, 430))),
         add(.5*puff(.07, 920, 3200), bend(.105, 370, 670, 105, 21)))
    pair('whale', add(bend(.30, 255, 98, 58, 8), after(.09, .45*bend(.15, 215, 450))),
         add(bend(.23, 150, 365, 84, 7), after(.135, .6*bend(.11, 390, 730))))
    pair('star', add(bend(.129, 780, 405, 105, 24), .42*bend(.088, 1450, 820)),
         add(bend(.21, 460, 925, 85, 16, .07), after(.051, .38*bend(.14, 940, 1870))))
    # 곰의 두툼한 솜, 마카롱 껍질과 크림, 펭귄의 짝짝, 김밥의 바스락거리는 김.
    pair('bear', add(puff(.265, 170, 830, .009), .51*bend(.21, 180, 103, 26, 6)),
         add(puff(.195, 370, 1220, .016), .44*bend(.16, 160, 250)))
    pair('macaron', add(puff(.048, 2100, 5700), after(.028, .64*puff(.045, 1250, 4100)),
                        .72*bend(.146, 445, 190)),
         add(bend(.113, 295, 580), after(.062, .46*puff(.07, 1100, 3600))))
    pair('penguin', add(bend(.135, 480, 180, 82, 14), .48*puff(.065, 750, 2250)),
         add(puff(.065, 920, 3500), after(.071, .77*puff(.063, 1100, 3900)), .58*bend(.14, 265, 545)))
    pair('gimbap', add(bend(.155, 220, 112, 42, 16), puff(.082, 1000, 3800),
                       after(.05, .7*puff(.112, 1500, 5400))),
         add(.58*puff(.113, 1050, 4650), bend(.118, 175, 325, 43, 18, .45)))


def fx():
    toy_fx()
    for name, wave in S.cue_sounds().items():
        S.save(f'arcade/{name}.wav', wave)
    S.rng = np.random.default_rng(305)
    crack = S.foley('crack', 1200, 11000)
    for i in range(4):
        speed = (1, 1.12, .9, 1.22)[i]
        y = np.interp(np.arange(0, len(crack), speed), np.arange(len(crack)), crack)
        x = add(.8*y, .55*crackle(.16, 26, 2200, 6500, 9), modes(.1, [(310*speed, .3, 60), (720*speed, .22, 85)]))
        S.save(f'arcade/crack{i}.wav', level(fade(x, .0006, .03), .5))
    boom = add(1.0*crack, .9*crackle(.5, 130, 1500, 6000, 4), .5*S.foley('mallet', 120, 4000),
               .5*tone(300*np.exp(-9*T(.2))+80, len(T(.2)))*np.exp(-14*T(.2)))
    S.save('arcade/smash.wav', level(fade(boom, .0006, .1), .72))
    S.save('arcade/crush.wav', level(fade(crackle(2.0, 260, 1800, 5200, 0)+.25*noise(2.0, 1500, 5000)*(.5+.5*np.sin(2*np.pi*9*T(2.0))), .02, .1), .3))
    # 말랑이: 젖은 '뽁'과 둥근 '몰캉'
    for i, (f, up) in enumerate(((210, 160), (260, 210), (175, 130), (310, 250))):
        t = T(.19); ph = 2*np.pi*np.cumsum(f+up*np.sin(np.pi*np.minimum(1, t/.13))**2)/R
        wet = noise(.19, 500, 2600)*np.exp(-38*t)*.35
        S.save(f'arcade/squish{i}.wav', level(fade((np.sin(ph)+.3*np.sin(2*ph))*np.exp(-15*t)+wet, .004, .03), .4))
    t = T(.26)
    S.save('arcade/splat.wav', level(fade(add(noise(.26, 250, 1800)*np.exp(-26*t), .8*tone(120+90*np.exp(-30*t), len(t))*np.exp(-17*t)), .001, .05), .6))
    # 버거: 재료가 얹히는 '착', 빵의 '폭', 손님의 '와앙'
    for i, (f, bright) in enumerate(((190, 2600), (240, 4200), (150, 1700))):
        t = T(.14)
        x = add(noise(.14, 350, bright)*np.exp(-42*t)*.7, tone(f+110*np.exp(-50*t), len(t))*np.exp(-24*t))
        S.save(f'arcade/drop{i}.wav', level(fade(x, .001, .03), .55))
    bite = np.zeros(int(.52*R))
    for at, g in ((0, 1), (.2, .7), (.34, .55)):
        y = add(.6*crackle(.11, 22, 900, 3000, 8), noise(.11, 300, 1800)*np.exp(-34*T(.11))*.5); k = int(at*R); bite[k:k+len(y)] += g*y
    S.save('arcade/bite.wav', level(fade(bite, .001, .05), .5))
    S.save('arcade/quack.wav', level(add(quack(), np.concatenate([np.zeros(int(.13*R)), .8*quack()])), .5))
    S.save('arcade/bell.wav', level(add(S.bell(89, .9), .6*S.bell(96, .7)), .4))
    # 게임에서 맞힌 음. 반주에 깔린 것과 같은 악기다.
    S.save('arcade/note_wax.wav', level(add(.8*S.marimba(74, .6), .35*S.bell(86, .6)), .3))
    S.save('arcade/note_keys.wav', level(fade(lead(76, .3), .001, .05), .36))
    # 키캡의 '도'와 '각'. 녹음한 키 소리를 눌러 담아 크게 하고, '도'에는 낮은 울림을, '각'에는 밝은 끝소리를 보탠다.
    # '각'은 앞의 GAP초를 비워 둔다. 자동 보기는 통째로, 손을 뗄 때는 GAP부터 낸다.
    import soundfile as sf
    for i in range(6):
        low = 176*2**((0, 3, 5, 7, 10, 12)[i]/12)
        down, up = (sf.read(S.OUT/f'key_{c}{i}.wav')[0] for c in 'du')
        up = up[int(.09*R):]
        do = add(np.tanh(4*down/np.abs(down).max()), .55*tone(low+70*np.exp(-90*T(.12)), len(T(.12)))*np.exp(-30*T(.12)), noise(.012, 1800, 6000)*np.exp(-420*T(.012))*.5)
        gak = add(np.tanh(3.4*up/np.abs(up).max()), .3*tone(2.1*low, len(T(.06)))*np.exp(-60*T(.06)), noise(.01, 3000, 8500)*np.exp(-480*T(.01))*.6)
        S.save(f'arcade/thock_d{i}.wav', level(fade(do, .0004, .03), .92))
        S.save(f'arcade/thock_u{i}.wav', np.concatenate([np.zeros(int(GAP*R)), level(fade(gak, .0004, .03), .7)]))
    S.save('arcade/note_burger.wav', level(fade(add(.7*S.horn(70, .2, .6), .5*S.pluck(70, .35, .7)), .001, .04), .3))
    S.save('arcade/note_toy.wav', level(add(.6*S.marimba(72, .7), .3*S.epiano(72, .8)), .28))


# ---------- 오락실 리믹스 ----------
# 두 마디마다 게임을 바꾼다. 첫 네 박은 카운트, 이후에는 인형뽑기에서는 첫 네 박을 듣고 나머지 게임은 전환 한 박 뒤에 누른다.
# 왁뿌볼은 마지막 음에 터지고, 키캡의 숫자는 왼쪽부터 1~4, 버거의 소문자는 함정이다.
RELAY = [
    ('wax',    'CM7 Am7', '8 10 12',                ''),
    ('keys',   'Dm7 G7',  '2 6 8 10 12',            '12342'),
    ('burger', 'Em7 Am7', '2 8 12',                 'PLB'),
    ('wax',    'Dm7 G7',  '2 6 8 12',               ''),
    ('bird', 'CM7 C7', '2 4 6 8 10 12', 'UUDDUD'),
    ('backrooms', 'FM7 Fm6', '2 4 6 8 10 12', 'FFRFFF'),
    ('claw',   'FM7 Fm6', '8 10 12',                'LLL'),
    ('wax',    'Em7 A7',  '(2-6) 10 12',            ''),
    ('keys',   'Dm7 G7',  '2 5 6 (8-11) 12',        '13241'),
    ('burger', 'Am7 D7',  '2 6 8 10 12',            'LyPEB'),
    ('bird', 'GM7 G7', '2 4 5 6 8 10 11 12', 'DDUUDUUD'),
    ('wax',    'CM7 E7',  '2 5 6 8 10 12',          ''),
    ('backrooms', 'Am7 A7', '2 4 6 8 10 12', 'FFLFFF'),
    ('claw',   'Am7 A7',  '8 10 12',                'LRL'),
    ('wax',    'Dm7 G7',  '(2-6) 10 11 12',         ''),
    ('burger', 'Em7 Am7', '2 6 8 10 12',            'APyLB'),
    ('keys',   'Dm7 G7',  '2 5 6 7 8 10 11 12',     '12343213'),
    ('wax',    'CM7 C6',  '2 5 6 8 9 10 12',        ''),
]


# 하드도 같은 반주를 쓴다. 기존 선율과 함정, 복도는 두고 반 박 사이에 연타를 더한다.
# 구간 번호 → (추가할 반 박 위치, 키캡/재료/비행 방향)
RELAY_EXTRA = {
    0: ('9 11', ''), 1: ('4 7 11', '313'), 2: ('4 7 10', 'ECT'),
    3: ('3 5 9 10', ''), 4: ('3 5', 'DU'), 6: ('9 11', ''),
    7: ('8 9 11', ''), 8: ('3 7', '23'), 9: ('4 9 11', 'CTO'), 10: ('3 7', 'UD'),
    11: ('3 7 11', ''), 13: ('9 11', ''), 14: ('7 8 9', ''), 15: ('4 5 11', 'ECT'),
    16: ('3 9', '24'), 17: ('3 7 11', ''),
}


def hard_relay(notes):
    hard = [n.copy() for n in notes]
    for g, (pattern, pads) in RELAY_EXTRA.items():
        game, harmony, _, _ = RELAY[g]
        for j, step in enumerate(map(int, pattern.split())):
            scale = S.voice(harmony.split()[step//8], 69)
            n = dict(t=ms(g*16+step), g=g, p=scale[(g+j)%len(scale)])
            if game == 'keys':
                n['l'] = int(pads[j])-1
            elif game == 'burger':
                n['i'] = pads[j]
            elif game == 'bird':
                n['l'] = 'UD'.index(pads[j])
            else:
                assert game in ('wax', 'claw')
            hard.append(n)
    hard.sort(key=lambda n: n['t'])
    height, last, hand = 2, -1, 0
    for n in hard:
        assert n['t'] > last
        last = n.get('e', n['t'])
        game, _, _, pads = RELAY[n['g']]
        if game == 'bird':
            height += 1 if n['l'] == 0 else -1
            assert 0 <= height <= 4
            n['p'] = [67,69,72,74,76][height]
        else:
            height = 2
        # 펭귄은 추가한 음까지 넣은 다음 왼쪽부터 다시 교대한다.
        if game == 'claw':
            n['l'] = hand
            hand = 1-hand if 'R' in pads else 0
        else:
            hand = 0
    return hard


def remix():
    m = begin(120, 2*len(RELAY)+1, 306)
    count_in(m)
    notes, groups = [], []
    styles = {'wax':'funk', 'keys':'disco', 'burger':'ska', 'bird':'lobby', 'backrooms':'sneak', 'claw':'lobby'}
    for g, (game, harmony, pattern, pads) in enumerate(RELAY):
        base = g*16
        groups.append([ms(base), ms(base+16)])
        chords = harmony.split()
        for half, name in enumerate(chords):
            groove(m, styles[game], 2*g+half, name, min(3, 1+g//5), bool(half), 2+(2*g+half)%6,
                   remaining=2*(len(RELAY)-g)-half)
        # 매 전환에 같은 세 음을 새 악기로 받아 준다.
        # 인형은 난이도별 시범 노크와 마지막 구출음이 실시간으로 난다.
        if g and game != 'claw':
            cue = {'wax':S.marimba, 'keys':S.epiano, 'burger':S.horn,
                   'bird':S.marimba, 'backrooms':S.pluck}[game]
            scale = S.voice(chords[0], 65)
            for j, degree in enumerate((0, 2, 1)):
                m.put((base+j*.5)*S.STEP, cue(scale[degree], .18), .13, -.25+.25*j, .18)
        hits = list(tokens(pattern))
        height = 2
        assert game == 'wax' or len(pads) == len(hits)
        for j, (at, end) in enumerate(hits):
            step = base+at
            scale = S.voice(chords[at//8], 69)
            pitch = scale[(j+g)%len(scale)]
            n = dict(t=ms(step), g=g, p=pitch)
            if end:
                n.update(k='hold', e=ms(base+end))
            if game == 'wax':
                if j == len(hits)-1:
                    n.update(smash=True, p=scale[0]+12)
            elif game == 'keys':
                n['l'] = int(pads[j])-1
                m.put(step*S.STEP, lead(pitch, (end-at)*.25 if end else .22), .12, .1, .22)
            elif game == 'bird':
                n['l'] = 'UD'.index(pads[j])
                height += 1 if pads[j]=='U' else -1
                assert 0 <= height <= 4
                n['p'] = [67,69,72,74,76][height]
            elif game == 'claw':
                n.update(l='LR'.index(pads[j]), smash=j == len(hits)-1)
            elif game == 'backrooms':
                n['l'] = 'FLR'.index(pads[j])
                n['p'] = 74 if j == len(hits)-1 else [62,65,69][n['l']]
            else:
                n['i'] = pads[j]
                if pads[j] in 'xyz':
                    n['k'] = 'trap'
                    m.put((step-2)*S.STEP, quack(), .24, .1, .1)
            notes.append(n)
        if game == 'claw':
            continue
        for tick in (14, 15):
            m.put((base+tick)*S.STEP, S.block(980 if tick == 14 else 1310), .19)
    end = len(RELAY)*16
    m.put(end*S.STEP, S.kick(), .45)
    m.put(end*S.STEP, band.sample('splash'), .22, .2)
    for j, p in enumerate(S.voice('C6', 60)+S.voice('C6', 72)):
        m.put(end*S.STEP+j*650, S.epiano(p, 1.2), .17, -.4+.1*j, .3)
    length = master('remix', m, quiet=2)
    return dict(bpm=120, start=0, ending=ms(end), end=length, lanes=4, notes=notes,
                groups=groups, games=[row[0] for row in RELAY], hard_notes=hard_relay(notes))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(5) as pool:
        jobs = {f.__name__: pool.submit(f) for f in (wax, keys, burger, toy, remix, fx)}
        charts = {name: job.result() for name, job in jobs.items() if name != 'fx'}
        jobs['fx'].result()
    (OUT/'charts.json').write_text(json.dumps(charts, separators=(',', ':'))+'\n')
    for name, c in charts.items():
        sets = [x['notes'] for x in c['levels']] if 'levels' in c else [c['notes']] if 'notes' in c else []
        print(name, f"{c['end']/1000:.1f}초", [len(s) for s in sets])


if __name__ == '__main__': main()
