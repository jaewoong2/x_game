#!/usr/bin/env python3
"""찹쌀떡, 김밥의 1인용, 2인용, 하드 곡과 푸딩의 두 음절을 만든다.

  uv run --no-project --with numpy --with soundfile python scripts/new_songs.py <출력 폴더> [--listen]

채보와 빠르기는 shows.json과 editions.json에서 읽는다. sound.py와 edition_sound.py가 끝날 때 이 파일을 불러
같은 이름의 예전 편곡을 덮어쓴다. --listen을 주면 모두 맞힌 소리를 MP3로도 저장한다.
후렴은 반 박 칸에 적은 멜로디 하나다. 플레이어가 치는 칸은 비워 두고 나머지는 반주가 연주하므로,
모두 맞히면 후렴이 완성되고 놓치면 그 음이 빠져 들린다.
"""
import json
import sys
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from pathlib import Path

import numpy as np

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else sys.exit(__doc__)).resolve()
import sound as S  # noqa: E402
import sung  # noqa: E402

KIT = S.ROOT / 'assets/band-v2'
PITCH = json.loads((KIT / 'samples.json').read_text())
PITCH = {**{name: dict(midi=m) for name, m in sung.TUNED.items()}, **PITCH}
R = S.R


def line(text):
    """여덟 마디, 마디마다 반 박 여덟 칸. 점은 쉼이다."""
    bars = [[None if c == '.' else int(c) for c in bar.split()] for bar in text.strip().split('|')]
    assert len(bars) == 8 and all(len(b) == 8 for b in bars), [len(b) for b in bars]
    return bars


# base는 게임의 tune WAV 기준음과 같아야 한다(scripts/sound.py의 SONGS).
# 푸딩(0)의 레게와 펭귄(3)의 서프 록 시안은 보관만 한다. 본편과 하드는 기존 편곡을 유지한다.
ACTIVE_SONGS = (2, 4)
SONGS = {
    0: dict(name='탱글탱글 레게', base=72, low=33, home='C', lift=0,
            a='C Am F G C Am Dm G', b='Am F C G Am F Dm G',
            hook=line('''72 . 76 . 74 . 79 . | 76 . 76 . 72 . 69 . | 69 . 72 . 74 . 77 . | 74 . 74 . 71 . 67 . |
                         72 . 76 . 74 . 79 . | 76 . 76 . 79 . 81 . | 77 . 77 76 74 . 72 . | 74 . 71 . 74 . 67 .'''),
            verse=line('''69 . 72 . 76 . 76 . | 77 . 76 . 74 . 72 . | 72 . 76 . 79 . 79 . | 79 . 77 . 76 . 74 . |
                          69 . 72 . 76 . 81 . | 81 . 79 . 77 . 76 . | 74 . 77 . 76 . 74 . | 74 . 74 76 77 . 79 .''')),
    2: dict(name='달밤 장단 힙합', base=74, low=31, home='Dm', lift=0,
            a='Dm Dm Gm Dm Bb C Dm Dm', b='Gm Gm Dm Dm Bb C Dm A',
            hook=line('''74 . 72 . 74 . 69 . | 67 . 69 . 74 . . . | 79 . 77 . 74 . 77 . | 74 . 72 69 67 . 69 . |
                         74 . 72 . 74 . 77 . | 79 . 77 . 72 . 74 . | 81 . 79 77 74 . 72 . | 74 . 69 . 74 . . .'''),
            verse=line('''67 . 70 . 74 . 72 . | 74 . 77 . 79 . 77 . | 74 . 69 . 72 . 74 . | 77 . 74 . 72 . 69 . |
                          70 . 74 . 77 . 74 . | 72 . 76 . 79 . 76 . | 81 . 79 . 77 . 74 . | 76 . 74 72 69 . . .''')),
    3: dict(name='빙판 서프 록', base=74, low=33, home='E', lift=0,
            a='E E F E Am G F E', b='C G Am E F C Dm E',
            hook=line('''76 . 77 . 80 . 77 . | 76 . 74 . 76 . . . | 77 . 81 . 84 . 81 . | 80 . 77 . 76 . 74 76 |
                         81 . 84 . 83 . 81 . | 79 . 83 . 81 . 79 . | 77 . 81 . 79 . 77 . | 76 . 80 . 83 . 76 .'''),
            verse=line('''79 . 79 . 76 . 79 . | 83 . 81 . 79 . 74 . | 81 . 81 . 79 . 76 . | 80 . 80 . 76 . 71 . |
                          77 . 77 . 81 . 84 . | 79 . 76 . 72 . 76 . | 77 . 81 . 79 . 77 . | 76 . 80 . 83 . 83 .''')),
    4: dict(name='김밥 휴게소 뽕짝', base=76, low=33, home='Am', lift=2,
            a='Am Am Dm Am F G E7 Am', b='Dm Am Dm Am F G E7 E7',
            hook=line('''69 . 72 . 76 . 76 . | 74 . 72 . 74 . 76 . | 77 . 77 . 76 . 74 . | 76 . 74 72 76 . . . |
                         72 . 74 . 77 . 76 . | 74 . 71 . 74 . 79 . | 76 . 80 . 83 . 80 . | 81 . 76 72 69 . . .'''),
            verse=line('''81 . 81 . 79 . 77 . | 76 . 79 . 76 . 72 . | 74 . 77 . 81 . 77 . | 76 . . 74 72 . 69 . |
                          77 . 76 . 77 . 81 . | 79 . 77 . 79 . 83 . | 80 . 83 . 80 . 76 . | 76 . 77 . 80 . 83 .''')),
}


@lru_cache(None)
def raw(name):
    import soundfile as sf
    if name in sung.VOICES and not (KIT / f'{name}.wav').exists():   # 녹음한 목소리가 없을 때만 합성한다.
        x = sung.VOICES[name]()
        return x / np.max(np.abs(x))
    path = S.house_band.SAMPLES / 'kick.wav' if name == 'kick_soft' else KIT / f'{name}.wav'
    x, rate = sf.read(path, dtype='float64')
    assert rate == R and x.ndim == 1, (name, rate, x.shape)
    x = x / np.max(np.abs(x))
    # 샘플마다 1~13ms씩 다른 첫소리를 맞춰 악기들이 같은 박에 떨어지게 한다.
    start = max(0, int(np.argmax(np.abs(x) > .14)) - round(.002 * R))
    x = x[start:].copy()
    x[:44] *= np.linspace(0, 1, 44)
    return x


@lru_cache(4096)
def note(name, midi, length=None, release=.025):
    """샘플을 원하는 높이로 옮긴다. length는 샘플 수다."""
    x = raw(name)
    ratio = 2 ** ((midi - PITCH[name]['midi']) / 12)
    n = int(len(x) / ratio)
    n = min(n, length) if length else n
    y = np.interp(np.arange(n) * ratio, np.arange(len(x)), x)
    k = min(n // 2, int(release * R))
    y[-k:] *= np.linspace(1, 0, k)
    return y


def pudding_voices():
    """푸딩의 보사노바 반주에 맞춰 마림바 없이 '탱'과 '글'만 남긴다."""
    base = S.SONGS[0]['base']
    return [.95 * S.fade(note(v, base, int(.34 * R)), .0005, .04) for v in ('vo_taeng', 'vo_geul')]


class Song:
    def __init__(self, ch, patterns, bpm, duo=False):
        self.ch, self.info, self.patterns, self.duo = ch, SONGS[ch], patterns, duo
        S.tempo(bpm)
        S.rng = np.random.default_rng(210 + ch)
        self.step = S.STEP
        self.back, self.drums, self.lead = S.Mix(), S.Mix(), S.Mix()
        self.taps = {}          # 절대 반 박 위치 → 종류
        self.demo = set()       # 2인용에서 시범이 치는 자리
        bar = 1
        for group in patterns:
            quick = group.startswith('!')
            for part in range(2):
                for slot, kind in S.parse(group.lstrip('!')):
                    at = bar * 8 + part * (4 if quick else 8) + slot
                    self.taps[at] = kind
                    if duo and part == 0:
                        self.demo.add(at)
            bar += 1 if quick else 2
        assert bar == 29, bar

    # ---- 자리와 화성 ----
    def section(self, bar):
        """intro, 얇은 첫 후렴, 두꺼운 후렴, 전개, 끌어올리기, 큰 후렴, 질주, 끝."""
        for last, name in ((0, 'intro'), (4, 'thin'), (8, 'full'), (12, 'verse'), (16, 'build'), (24, 'chorus'), (28, 'rush')):
            if bar <= last:
                return name
        return 'end'

    def lift(self, bar):
        return self.info['lift'] if bar >= 17 else 0

    def chord(self, bar):
        if bar in (0, 29):
            return self.info['home']
        i = (bar - 1) % 8 if bar < 25 else 4 + (bar - 25) % 4
        return (self.info['b'] if 9 <= bar <= 16 else self.info['a']).split()[i]

    def notes(self, bar, low=55):
        return [n + self.lift(bar) for n in S.voice(self.chord(bar), low)]

    def root(self, bar):
        return S.root(self.chord(bar), self.info['low']) + self.lift(bar)

    def theme(self, bar):
        i = (bar - 1) % 8 if bar < 25 else 4 + (bar - 25) % 4
        return (self.info['verse'] if 9 <= bar <= 16 else self.info['hook'])[i]

    def pitch(self, at):
        """그 칸의 후렴 음. 쉬는 칸을 치면 바로 앞에서 울린 음을 다시 낸다."""
        bar, slot = divmod(at, 8)
        row = self.theme(bar)
        found = [row[k] for k in range(slot, -1, -1) if row[k] is not None]
        return (found[0] if found else row[next(k for k in range(8) if row[k] is not None)]) + self.lift(bar)

    def put(self, mix, bar, k, x, gain, pan=0., send=.1, lag=0.):
        mix.put((bar * 8 + k) * self.step + lag * R, x, gain, pan, send)

    def dur(self, steps):
        return round(steps * self.step)

    def hit(self, bar, name, ks, gain, pan=0., send=.06, lag=0.):
        for k in ks:
            self.put(self.drums, bar, k, raw(name), gain, pan, send, lag)

    def theme_rest(self, bar, inst, gain, steps=1.6, pan=-.25, send=.25, shift=0):
        """플레이어가 치지 않는 칸의 후렴만 반주가 연주한다."""
        for k, pitch in enumerate(self.theme(bar)):
            if pitch is None or bar * 8 + k in self.taps:
                continue
            self.put(self.lead, bar, k, note(inst, pitch + shift + self.lift(bar), self.dur(steps)), gain, pan, send)

    def fill(self, bar, drums):
        for j, k in enumerate((6, 6.5, 7, 7.25, 7.5, 7.75)):
            self.put(self.drums, bar, k, raw(drums[j % len(drums)]), .18 + .05 * j, -.4 + .16 * j)

    # ---- 네 가지 반주 ----
    def play0(self, bar, sec):
        """레게 스테퍼. 킥은 네 박 모두, 기타는 박 사이를 끊고 베이스는 첫 박 뒤에서 노래한다."""
        quiet = bar == 16
        chord, root = self.notes(bar, 57), self.root(bar)
        if sec != 'intro' or bar:
            self.hit(bar, 'kick_soft', (0, 2, 4, 6), .40 if not quiet else .3)
        self.hit(bar, 'rimshot', (4,) if sec in ('thin', 'verse') else (2, 6), .34, -.12)
        for k in range(8):
            self.put(self.drums, bar, k + (.12 if k % 2 else 0), S.shaker(), .12 if k % 2 else .2, .5, .05)
        if sec not in ('thin', 'intro'):
            self.hit(bar, 'conga_hi', (1.5, 5.5, 7), .17, .55)
            self.hit(bar, 'conga_lo', (3, 6.5), .2, .4)
        for k in (1, 3, 5, 7):
            for j, n in enumerate(chord[-3:]):
                self.put(self.back, bar, k, note('skank', n, self.dur(.62)), .20 if sec != 'verse' else .14, .42 - .3 * (j % 2), .22, .004 * j)
        riff = ((0, 0), (1.5, 0), (3, 7), (4, 12), (5.5, 7), (6.5, 5)) if sec in ('full', 'chorus', 'rush') else ((0, 0), (3, 7), (4, 0), (6.5, 7))
        for (k, up), (end, _) in zip(riff, riff[1:] + ((8, 0),)):
            if not quiet or k == 0:
                self.put(self.back, bar, k, S.bass(root + up, max(.16, (end - k) * self.step / R * .8), 1.5), .23, 0, .02)
        if sec in ('full', 'chorus', 'rush', 'verse'):
            self.theme_rest(bar, 'melodica', .17)
        else:
            self.theme_rest(bar, 'melodica', .10)
        if sec == 'chorus' and bar % 2 == 0:
            for k, n in ((5, chord[-1] + 12), (5.5, chord[-2] + 12), (7, chord[-1] + 12)):
                self.put(self.lead, bar, k, note('melodica', n, self.dur(.7)), .09, .5, .4)
        if bar in (8, 24):
            self.fill(bar, ('conga_lo', 'conga_hi'))

    def play2(self, bar, sec):
        """하프타임 힙합에 장구. 넷째 칸의 손뼉이 느리게 걷고, 하이햇과 장구가 잘게 쪼갠다."""
        quiet = bar == 16
        root = self.root(bar)
        self.hit(bar, 'buk', (0, 2, 4, 6), .21, 0, .1)
        if not quiet:
            kicks = (0, 3, 6.5) if sec in ('full', 'chorus', 'rush') else (0, 5)
            for k in kicks:
                self.put(self.back, bar, k, np.tanh(3.2 * note('sub808', root + 12 + (12 if k == 6.5 else 0), self.dur(2.4))), .17, 0, 0)
            if sec != 'thin':
                self.hit(bar, 'trap_clap', (4,), .44, 0, .22)
        hats = np.arange(0, 8, 1 if sec in ('thin', 'verse') else .5)
        for k in hats:
            self.put(self.drums, bar, k, raw('trap_hat'), .22 if k % 2 == 0 else .14, .35, .03)
        if sec in ('chorus', 'rush') and bar % 2 == 0:
            for j in range(6):   # 셋잇단으로 굴리는 하이햇
                self.put(self.drums, bar, 7 + j / 6, raw('trap_hat'), .07 + .018 * j, -.35, .03)
        self.hit(bar, 'janggu_hi', (1, 2.5, 3, 5, 6.5, 7), .27 if sec != 'verse' else .18, .5)
        if sec in ('chorus', 'rush') or bar in (1, 9):
            self.hit(bar, 'kkwaenggwari', (0,) if sec != 'rush' else (0, 4), .16, -.5, .25)
        chord = self.notes(bar, 62)
        for j, k in enumerate((1, 3, 5.5) if sec != 'chorus' else (1, 1.5, 3, 5, 5.5, 7)):
            self.put(self.back, bar, k, note('gayageum', chord[j % len(chord)], self.dur(1.4)), .22, -.5, .25)
        self.theme_rest(bar, 'gayageum', .40, 2.2)
        if sec in ('verse', 'build', 'chorus'):    # 대금은 한 마디에 한 음만 길게 분다.
            tone = chord[-1] + 12 if bar % 2 else chord[-2] + 12
            self.put(self.lead, bar, 0, note('daegeum', tone, self.dur(6), .25), .17, .42, .45)
        if bar in (8, 24):
            self.fill(bar, ('janggu_hi', 'buk'))

    def play3(self, bar, sec):
        """서프 록. 킥이 네 박을 달리고 스네어가 둘·둘반·넷을 친다. 기타는 한 음을 잘게 떤다."""
        quiet = bar == 16
        root, chord = self.root(bar), self.notes(bar, 52)
        self.hit(bar, 'rock_kick', (0, 2, 4, 6), .46 if not quiet else .3)
        if not quiet and sec != 'intro':
            self.hit(bar, 'rock_snare', (2, 6), .42, -.05, .12)
            self.hit(bar, 'rock_snare', (3,), .24, -.05, .12)
            for k in range(8):
                self.put(self.drums, bar, k, raw('ride'), .09 if k % 2 == 0 else .055, .45, .08)
        if sec in ('verse',):
            self.hit(bar, 'floor_tom', (0, 1, 3, 4, 5, 7), .22, -.35)
        if bar in (1, 9, 17, 25):
            self.put(self.drums, bar, 0, S.house_band.sample('splash'), .24, .3)
        walk = (0, 0, 7, 7, 12, 12, 7, 7) if sec != 'verse' else (0, 0, 0, 0, 7, 7, 7, 7)
        for k, up in enumerate(walk):
            self.put(self.back, bar, k, S.bass(root + up, .8 * self.step / R, 1.3), .25 if k % 2 == 0 else .18, 0, .02)
        for k in (1, 3, 5, 7):
            for j, n in enumerate(chord[:3]):
                self.put(self.back, bar, k, note('surf', n, self.dur(.55)), .11, .5, .3, .003 * j)
        for k, pitch in enumerate(self.theme(bar)):
            if pitch is None or bar * 8 + k in self.taps:
                continue
            pitch += self.lift(bar)
            for j in range(4):   # 한 음을 네 번 떨어 물방울처럼 만든다.
                self.put(self.lead, bar, k + j * .5, note('surf_hi', pitch - 12, self.dur(.6)), .22 * (1 - .13 * j), -.35, .5)
        if sec in ('full', 'chorus', 'rush') and bar % 4 == 0 and not quiet:
            self.put(self.lead, bar, 7, raw('vo_hey'), .30, .1, .25)
        if bar in (8, 24):
            self.fill(bar, ('rock_snare', 'floor_tom'))

    def play4(self, bar, sec):
        """쿵짝 테크노. 쿵은 박에, 짝은 박 사이에 놓는다. 둘째 후렴에서 온음 올린다."""
        quiet = bar == 16
        root, chord = self.root(bar), self.notes(bar, 57)
        if not quiet:
            self.hit(bar, 'techno_kick', (0, 2, 4, 6), .56, 0, .02)
            self.hit(bar, 'techno_open', (1, 3, 5, 7), .12 if sec != 'thin' else .07, .3)
            if sec not in ('thin', 'intro'):
                self.hit(bar, 'techno_clap', (2, 6), .32, 0, .14)
                for k in np.arange(0, 8, .5):
                    self.put(self.drums, bar, k, raw('techno_hat'), .045, -.4, .03)
        else:
            self.hit(bar, 'techno_kick', (0, 2), .40)
            for j, k in enumerate(np.arange(2, 7, .5)):
                self.put(self.drums, bar, k, raw('techno_clap'), .08 + .025 * j, 0, .12)
        for k in range(8):
            up = (0, 12, 0, 12, 7, 12, 7, 12)[k]
            self.put(self.back, bar, k, note('pluck_bass', root + up, self.dur(.8)), .34 if k % 2 == 0 else .24, 0, .02)
        for k in (1, 3, 5, 7):
            for j, n in enumerate(chord[-3:]):
                self.put(self.back, bar, k, note('accordion', n, self.dur(.55)), .085, .45 - .3 * (j % 2), .15)
        self.theme_rest(bar, 'trot_lead', .19 if sec != 'thin' else .13, 1.5)
        if sec in ('chorus', 'rush'):
            self.theme_rest(bar, 'accordion', .11, 1.5, .4)
            if bar % 2 == 0:     # 구절 끝을 계단처럼 굴려 올린다.
                for j in range(4):
                    self.put(self.lead, bar, 7 + j * .25, note('trot_lead', chord[j % len(chord)] + 12 * (1 + j // len(chord)), self.dur(.24)), .09, .55, .2)
        if bar in (8, 24):
            self.put(self.lead, bar, 6, raw('vo_eossa'), .34, 0, .2)
        elif sec in ('chorus', 'rush') and not bar % 2:
            self.put(self.lead, bar, 3, raw('vo_jjak'), .17, -.45, .2)

    # ---- 합치기 ----
    def render(self):
        for k in range(4):
            self.put(self.lead, 0, 2 * k, S.block(980 if k < 3 else 1310), .30, 0, .12)
        play = getattr(self, f'play{self.ch}')
        for bar in range(29):
            play(bar, self.section(bar)) if bar else None
        # 첫 마디에는 후렴의 첫 네 음을 먼저 들려준다.
        inst = {0: 'melodica', 2: 'gayageum', 3: 'surf_hi', 4: 'trot_lead'}[self.ch]
        for k, pitch in enumerate(self.info['hook'][0]):
            if pitch is not None:
                self.put(self.lead, 0, k, note(inst, pitch - (12 if self.ch == 3 else 0), self.dur(1.6)), .22, -.2, .25)
        self.ending(inst)

        drums, back, lead = self.drums.done(), self.back.done(), self.lead.done()
        back *= self.pump(.42 if self.ch == 4 else .18)
        mix = np.tanh(1.25 * drums) / 1.25 + back + lead
        mix = self.air(mix)
        mix *= self.room() * self.swell()
        # 마지막 후렴 바로 앞 두 박을 비워 다음 첫 박이 크게 들리게 한다.
        a, b = (round((16 * 8 + k) * self.step) for k in (6.6, 8))
        mix[a:b] *= np.linspace(.8, .25, b - a)[:, None]
        cues = np.zeros_like(mix)
        S.beat_cues(cues, self.patterns, not self.duo)
        demo = self.demonstrate(len(mix))
        gain = 1.
        for _ in range(5):
            x = S.finish_break(mix * gain + demo, self.patterns[-1], S.BAR) + cues
            gain *= 10 ** ((S.TARGET - S.loudness(S.limit(x))) / 20)
        self.mix, self.gain = S.limit(S.finish_break(mix * gain + demo, self.patterns[-1], S.BAR) + cues), gain
        return self

    def demonstrate(self, n):
        """2인용의 시범. 게임에서 맞힐 때와 같은 타격음과 목소리를 같은 크기로 담는다."""
        x = np.zeros((n, 2))
        order = sorted(self.taps)
        for j, at in enumerate(order):
            if at not in self.demo:
                continue
            kind, i = self.taps[at], round(at * self.step)
            strength = 10 ** (-2.5 / 20) if at % 2 else 1.
            put(x, i, game_sound('pop' if kind == 'up' else f'hit{self.ch}') * strength)
            put(x, i, self.sing(sum(k in self.demo for k in order[:j]), self.pitch(at)) * strength)
            if kind == 'down':
                put(x, i, S.fade(game_sound('stretch')[:round((order[j + 1] - at) * self.step)].copy(), .01, .025))
        return x

    def sing(self, order, pitch):
        v = self.voices()[order % len(self.voices())]
        return np.interp(np.arange(0, len(v), 2 ** ((pitch - self.info['base']) / 12)), np.arange(len(v)), v) * LEVEL[self.ch]

    def ending(self, inst):
        bar = 29
        kick = {0: 'kick_soft', 2: 'buk', 3: 'rock_kick', 4: 'techno_kick'}[self.ch]
        for k in (0, 1, 2, 4):
            self.put(self.drums, bar, k, raw(kick), .5)
        chord = self.notes(bar, 60)
        top = [n for n in self.notes(bar, 67)]
        for j, k in enumerate((0, 1, 2)):
            self.put(self.lead, bar, k, note(inst, top[j % len(top)] - (12 if self.ch == 3 else 0), self.dur(.8)), .24, 0, .25)
        for j, n in enumerate(chord):
            self.put(self.lead, bar, 4, note(inst, n, None, .2), .20, -.3 + .3 * j, .4, .01 * j)
        self.put(self.back, bar, 4, S.bass(self.root(bar) + 12, .8, 1.), .32)
        shout = {3: 'vo_hey', 4: 'vo_eossa'}.get(self.ch)
        if shout:
            self.put(self.lead, bar, 4, raw(shout), .34, 0, .25)

    def pump(self, depth):
        """박마다 반주를 눌렀다 놓아 킥 자리를 만든다."""
        beat = (np.arange(S.LONG) / (2 * self.step)) % 1
        return (1 - depth * np.exp(-beat * 5.5))[:, None]

    def air(self, x):
        """휴대폰 스피커에서 먹먹하지 않게 2.5kHz 위를 들어 올린다."""
        n = 2 ** int(np.ceil(np.log2(len(x))))
        f = np.fft.rfftfreq(n, 1 / R)
        curve = 1 + 1.1 / (1 + (2500 / np.maximum(f, 1)) ** 2)
        curve *= 1 / np.sqrt(1 + (32 / np.maximum(f, 1)) ** 6)
        return np.stack([np.fft.irfft(np.fft.rfft(x[:, c], n) * curve, n)[:len(x)] for c in (0, 1)], 1)

    def swell(self):
        """첫 후렴은 작게 시작하고, 끌어올린 뒤 17마디의 큰 후렴에서 연다."""
        marks = [(0, .66), (4.9, .66), (5, .84), (8.9, .84), (9, .68), (12.9, .68), (16, .86), (16.99, .86), (17, 1.), (24.9, 1.), (25, 1.07), (30, 1.07)]
        return np.interp(np.arange(S.LONG) / S.BAR, *zip(*marks))[:, None]

    def room(self):
        """손이 닿는 순간만 반주를 살짝 낮춘다. sound.py의 arrange와 같은 모양이다."""
        env = np.ones(S.LONG)
        before, after = round(.012 * R), round(.105 * R)
        dip = np.interp(np.arange(-before, after), [-before, 0, round(.028 * R), after], [1, .58, .58, 1])
        for at in self.taps:
            i = round(at * self.step) - before
            env[i:i + len(dip)] = np.minimum(env[i:i + len(dip)], dip)
        # 쉬다가 들어가는 박은 반 박 전 '톡'이 들리도록 그 자리도 비운다. 마지막 타는 한 박 전이다.
        hush = np.interp(np.arange(-before, after), [-before, 0, round(.045 * R), after], [1, .42, .42, 1])
        for at in self.taps:
            lead = 2 if at == max(self.taps) else 1
            if at - lead not in self.taps:
                i = round((at - lead) * self.step) - before
                env[i:i + len(hush)] = np.minimum(env[i:i + len(hush)], hush)
        return env[:, None]

    def table(self):
        return [self.pitch(at) - self.info['base'] for at in sorted(self.taps) if at not in self.demo]

    @lru_cache(None)
    def voices(self):
        """플레이어가 맞힐 때 나는 음. 모두 게임의 기준음으로 맞춰 저장한다. 크기는 기존 응답음과 맞춘다."""
        base = self.info['base']
        cut = lambda name, sec, shift=0: S.fade(note(name, base + shift, int(sec * R)), .0005, .04)
        if self.ch == 0:
            return pudding_voices()
        if self.ch == 2:
            # 떡메가 먼저 들리도록 높은 옥타브를 빼고 가야금 여운만 남긴다.
            return [.9 * cut('gayageum', .38)]
        if self.ch == 3:
            twang = cut('surf_hi', .5)
            return [S.add(.9 * twang, .35 * cut('surf_hi', .3, 12))]
        # 빠른 칼질 사이에 전자오르간이 길게 울리지 않게 한다.
        return [S.add(.35 * cut('trot_lead', .13), .55 * cut('accordion', .16))]


LEVEL = {0: .22, 2: .32, 3: .55, 4: .14}


@lru_cache(None)
def game_sound(name):
    import soundfile as sf
    # sound.py가 임시 폴더에 새로 만든 타격음을 2인용 시범에도 쓴다.
    path = OUT / f'{name}.wav'
    return sf.read(path if path.exists() else S.ROOT / 'godot/sound' / path.name)[0]


def perfect(song):
    """정시 입력을 모두 맞힌 소리."""
    x = song.mix.copy()
    answers = [at for at in sorted(song.taps) if at not in song.demo]
    for order, at in enumerate(answers):
        strength = 10 ** (-2.5 / 20) if at % 2 else 1.
        i = round(at * song.step)
        put(x, i, song.sing(order, song.pitch(at)) * strength)
        put(x, i, game_sound('pop' if song.taps[at] == 'up' else f'hit{song.ch}') * strength)
    return S.limit(x)


def put(x, i, y):
    n = min(len(y), len(x) - i)
    x[i:i + n] += y[:n, None]


def save_voices(ch, voices):
    for i, voice in enumerate(voices):
        S.save(f'song{ch}{"b" if i else ""}.wav', S.limit(voice * LEVEL[ch]))


def make(job):
    ch, kind, patterns, bpm, listen = job
    S.OUT = OUT
    song = Song(ch, patterns, bpm, kind == 'duo').render()
    S.save_track({'solo': S.solo_name(ch), 'duo': ch, 'hard': f'_hard{ch}'}[kind], song.mix)
    if kind != 'duo':
        name = f'tune{ch}_solo' if kind == 'solo' else f'tune_hard{ch}'
        (OUT / f'{name}.json').write_text(json.dumps(song.table()) + '\n')
    if kind == 'solo':
        save_voices(ch, song.voices())
        if ch == 0:
            S.save('slip.wav', S.fade(raw('vo_oops')[:round(.28 * R)] * .30, .0005, .06))
    if listen:
        S.save(f'play{ch}_{kind}.mp3', perfect(song), '-c:a', 'libmp3lame', '-q:a', '3')
    return ch, kind, song.table(), f"x{song.gain:.2f} {ch} {kind:4s} {SONGS[ch]['name']} {bpm} BPM {len(song.mix)/R:.1f}초 {len(song.table())}타"


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    save_voices(0, pudding_voices())
    data = S.ROOT / 'godot/game'
    shows = json.loads((data / 'shows.json').read_text())
    hard = json.loads((data / 'editions.json').read_text())['hard']
    listen = '--listen' in sys.argv
    jobs = [(ch, kind, text.split(), shows[ch]['bpm'], listen) for ch in ACTIVE_SONGS
            for kind, text in (('solo', shows[ch]['solo_patterns']), ('duo', shows[ch]['patterns']), ('hard', hard[ch]['patterns']))]
    table = OUT / 'tune.json'     # sound.py가 방금 만든 표가 있으면 거기에 두 편만 바꿔 적는다.
    tunes = json.loads((table if table.exists() else S.ROOT / 'godot/sound/tune.json').read_text())
    with ProcessPoolExecutor(5) as pool:
        for ch, kind, notes, text in pool.map(make, jobs):
            print(text, flush=True)
            if kind == 'duo':
                tunes[ch] = notes
    table.write_text(json.dumps(tunes) + '\n')


if __name__ == '__main__':
    main()
