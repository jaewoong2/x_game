"""테레비트 하우스 밴드. 숫자 시각은 반 박 단위, 음높이는 MIDI 번호다."""
from functools import lru_cache
from pathlib import Path
import wave

import numpy as np

RATE = 44100
SAMPLES = Path(__file__).resolve().parents[1] / 'assets/band'
# 샘플에서 잰 원음. 베이스의 2배음이 기본음보다 강하다.
CENTER = dict(bass=30.9, muted=55, guitar=55, horn=67.1, piano=67, flute=84.3)


@lru_cache(None)
def sample(inst):
    with wave.open(str(SAMPLES / (inst+'.wav'))) as f:
        assert (f.getframerate(), f.getsampwidth(), f.getnchannels()) == (RATE, 2, 1)
        return np.frombuffer(f.readframes(f.getnframes()), '<i2') / 32768.


@lru_cache(384)
def note(inst, pitch, length):
    x = sample(inst)
    ratio = 2**((pitch-CENTER[inst])/12)
    out = np.interp(np.arange(min(length, int(len(x)/ratio)))*ratio, np.arange(len(x)), x)
    release = min(len(out)//3, 1600)
    out[-release:] *= np.linspace(1, 0, release)
    return out


# 각 방송의 여덟 마디 주제. 홀수 마디는 무대, 짝수 마디는 손으로 완성한다.
# 첫 음과 끝음을 중심으로 같은 선율을 1~5번의 입력에 맞게 줄인다.
HEADS = [
    [(76,79,76,74,79), (76,74,72,69,72), (77,76,74,72,69), (71,74,77,74,67),
     (76,79,76,74,79), (76,73,69,71,73), (74,77,76,74,72), (74,71,69,67,71)],
    [(72,74,77,74,72), (69,72,74,72,69), (70,74,77,79,77), (76,74,72,69,72),
     (77,77,74,72,77), (74,72,70,69,70), (70,72,74,77,74), (72,74,76,79,77)],
    [(67,69,74,76,74), (69,71,69,66,69), (71,74,76,74,71), (69,66,69,71,74),
     (67,69,74,76,74), (76,74,72,69,67), (71,74,79,76,74), (69,74,71,69,66)],
    [(70,74,77,77,74), (72,72,69,65,69), (70,74,77,79,77), (74,74,72,69,65),
     (67,70,75,75,70), (74,72,70,65,70), (72,76,79,76,72), (69,72,77,72,69)],
    [(76,76,79,81,72), (69,72,76,79,76), (77,77,81,79,74), (71,74,77,74,71),
     (76,76,79,81,72), (69,72,76,79,76), (74,77,76,72,69), (68,71,74,71,68)],
    # 컷인실은 야구 채널로 개편하기 전의 재즈 주제를 유지한다.
    [(69,69,72,76,72), (69,65,64,65,69), (70,70,74,77,74), (72,70,67,64,67),
     (72,72,76,79,76), (74,72,69,66,69), (70,69,67,65,62), (64,67,70,67,64)],
    # 편집실은 톡톡 튀는 주제, 카메라실은 한 음씩 다가가는 주제다.
    [(67,72,71,72,76), (74,71,67,69,71), (69,74,73,74,77), (76,72,71,69,67),
     (67,72,71,72,79), (77,74,71,72,74), (76,74,72,69,71), (74,71,69,67,72)],
    [(69,71,72,76,74), (72,74,76,81,76), (74,76,77,74,71), (71,72,74,80,76),
     (69,71,72,76,79), (77,76,74,72,69), (74,72,71,69,71), (76,74,72,71,69)],
]
CUTIN_THEME = 5
EDIT_THEME = 6
CAMERA_THEME = 7
PICKS = {1:(0,), 2:(0,4), 3:(0,2,4), 4:(0,1,2,4), 5:(0,1,2,3,4)}


def melody(ch, bar, count, tones, base, bridge=False):
    """후렴은 같은 주제로 돌아오고, 다리와 앙코르에서는 화성에 맞춰 변주한다."""
    line = HEADS[ch][bar % 8]
    if bridge:
        allowed = [n for n in range(base-9, base+10) if n % 12 in tones]
        line = [min(allowed, key=lambda n: abs(n-p)) for p in line]
    return [line[k] for k in PICKS[count]]


# 킥, 베이스, 화음의 리듬을 각각 적는다. 베이스 숫자는 근음으로부터의 반음 수.
# 음향실은 펑크, 자막실은 두 박 행진, 컷인실은 느슨한 하프타임이다. 편집실은 통통 튀는 부기, 카메라실은 밀고 당기는 탱고다.
GROOVES = {
    'bossa': ((0,3,4,7), ((0,0),(3,7),(4,7),(6.5,12),(7,7)), (0,1.5,3,5,6.5)),
    'swing': ((0,4,5.33), ((0,0),(2,4),(4,7),(6,12)), (1.33,3.33,6)),
    'ballpark': ((0,3,4,6), ((0,0),(2,7),(3,12),(4,7),(6,4),(7,7)), (0,2,4.5,6)),
    'moon': ((0,3,5), ((0,0),(3,12),(5,7),(6,12)), (0,3,5)),
    'ska': ((0,4,5.5), ((0,0),(1.5,7),(3,12),(4,7),(6,4),(7,7)), (1,3,5,7)),
    'disco': ((0,2,4,6), ((0,0),(1.5,12),(2.5,7),(3,12),(4,0),(5,7),(6.5,12),(7,7)), (1,2.5,3.5,5,6.5)),
    'funk': ((0,1.5,4,5.5), ((0,0),(1.5,12),(3,7),(4,0),(4.5,7),(6,12),(7.5,7)), (1,3,4.5,6.5)),
    'march': ((0,4), ((0,0),(2,12),(4,7),(6,12)), (1,3,5,7)),
    'sneak': ((0,3,5.5), ((0,0),(2,7),(3,12),(5.5,4),(7,7)), (0,3,5.5)),
    'boogie': ((0,4,6), ((0,0),(1,4),(2,7),(3,9),(4,12),(5,9),(6,7),(7,4)), (1,2.5,5,6.5)),
    'tango': ((0,3,4,6), ((0,0),(3,7),(4,12),(6,7)), (0,2,4,6,7)),
    'lobby': ((0,3,4), ((0,0),(2.5,7),(3.5,12),(4,0),(6,7),(7,12)), (0,1.5,3.5,5,6.5)),
}
STYLES = ('bossa','ballpark','moon','ska','disco')


def groove(m, style, at, step, bar, root, chord, span=8, level=1, reply=False, steady=False, straight=False):
    """각 마디 첫 박을 기준으로 배치한다. 시범과 응답의 저음은 이어지고, 화음은 교대한다.

    steady는 직접 치는 곡이다. 킥이 빈 정박을 채우고 엇박의 북은 줄여 정박이 늘 더 크게 들린다.
    straight는 내 음이 반 박에 오는 마디다. 셔플의 뒷박을 반 박으로 당겨 내 음과 겹치게 한다.
    """
    kicks, line, stabs = GROOVES[style]
    if straight:
        kicks, stabs = (tuple(int(k) if round(k % 1, 2) == .33 else k for k in part) for part in (kicks, stabs))
    late = 1.32 if style == 'swing' and not straight else 1
    quiet = bar in (15,16)
    big = level >= 2 and not quiet
    # 실제로 치는 시각과 분리해 스네어와 기타만 살짝 뒤에 놓는다.
    def drum(inst, k, gain, pan=0., lag=0.):
        if k < span:
            m.put(at+k*step+lag*RATE, sample(inst), gain, pan, .035 if inst=='kick' else .13)

    def play(inst, k, pitch, dur, gain, pan, lag=0., send=.12):
        if k < span:
            x = note(inst, pitch, round(dur*step))
            if inst == 'bass' and style in ('swing', 'sneak', 'moon'):
                # 짧게 튕겨 장구와 브러시의 여운이 드러나게 한다.
                decay = 6 if style == 'moon' else 3
                x = x * np.exp(-decay * np.arange(len(x)) / RATE)
            m.put(at+k*step+lag*RATE, x, gain, pan, send)

    if not quiet:
        for k in kicks:
            drum('kick', k, .48 if k % 2 == 0 else .13 if steady else .32)
        if steady:
            for k in {0, 2, 4, 6}-set(kicks):
                drum('kick', k, .36)
        if bar in (1,9,17,25) and not (reply and span < 8):
            drum('splash', 0, .11 if bar==1 else .17, .33)
        backbeat = {'sneak':(4,), 'moon':(3,6)}.get(style, (2,6))
        for k in backbeat:
            strength = {'swing':.25, 'ballpark':.36, 'march':.21, 'moon':.20, 'bossa':.22, 'lobby':.26, 'tango':.24}.get(style,.39)
            if steady and k % 2:
                strength *= .55
            drum('snare', k, strength, -.09, .009 if style=='swing' else .004)
        if big:
            drum('ghost', 3.5 if reply else 5.5, .095, -.24, .008)
            if bar in (8,14,24) and span==8:
                for k,inst in [(6.5,'ghost'),(7,'snare'),(7.5,'tom')]:
                    drum(inst,k,.20+.12*(k-6.5),.45*(k-7))
    else:
        drum('kick',0,.36 if steady else .27)
        if steady:
            for k in (2,4,6):
                drum('kick',k,.17)
        drum('ghost',2,.15,-.2)
        if bar==16:
            for j in range(4):
                drum('tom' if j==3 else 'snare',6+j*.5,.09+.08*j,.18*(j-2))

    for beat in range(span//2):
        drum('hat',2*beat,.085 if not quiet else .06,.32)
        if not quiet:
            opened = (big or style=='disco') and beat%2==1
            drum('open' if opened else 'hat',2*beat+late,
                 .103 if opened else .14,.43,.004)
            if big and style in ('funk','disco','lobby'):
                drum('hat',2*beat+1.5,.067,-.37)
    minor = (root+3)%12 in {n%12 for n in chord}
    for j,(k,interval) in enumerate(line):
        if quiet and k not in (0,4):
            continue
        gap = (line[j+1][0] if j+1 < len(line) else 8)-k
        pitch = root+(3 if minor and interval==4 else interval)
        dur = min(gap*.84, 1.77 if style in ('swing','moon','lobby') else 1.18)
        play('bass',k,pitch,dur,.365 if k%2==0 else .29,0,send=.025)
    if quiet:
        return

    # 일렉 피아노와 기타를 좌우로 펼쳐 중앙의 타격음 자리를 남긴다.
    if style != 'moon':
        for j,n in enumerate(chord):
            play('piano',0,n,2.7,.092,-.59+j*.08,.005*j,.21)
    inst = {'swing':'piano','ballpark':'horn','sneak':'piano','moon':'guitar','march':'horn','tango':'piano'}.get(style,'guitar')
    for i,k in enumerate(stabs):
        if not big and i%2 == int(reply) and style != 'ska':
            continue
        for j,n in enumerate(chord[-3:]):
            gain = .075 if inst=='horn' else .087 if inst=='piano' else .135
            play(inst,k,n,.74 if inst=='piano' else .48,gain,.56,.003+j*.004)
        if big and inst=='guitar':
            play('muted',k+.5,chord[0],.32,.087,-.57)
    # 반주에 빈칸을 남겨 응답 멜로디가 중심에 오도록 한다.
    if big and bar%4 in (0,3) and style in ('funk','disco','ska','lobby','ballpark'):
        for j,n in enumerate(chord[-3:]):
            play('horn', 3 if bar%4==3 else 4.5, n+12 if n<59 else n,.86,.08,-.45+j*.4)
