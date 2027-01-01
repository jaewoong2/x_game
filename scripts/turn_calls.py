"""테레비트 차례 신호. python3 scripts/turn_calls.py 출력폴더"""
import sys
import wave
from pathlib import Path

import numpy as np

from sung import R, VOWEL, noise, shape, voice


def syllable(name):
    # 푸딩과 같은 성대 모델. 짧은 구령도 첫 자음부터 박에 붙인다.
    t = np.arange(round(.158 * R)) / R
    paths = {
        'one': [(0, '우'), (.12, '우'), (.31, '어'), (.59, '어'), (.76, 'ㄴ'), (1, 'ㄴ')],
        'two': [(0, '으'), (.17, '으'), (.25, '우'), (1, '우')],
        'ho': [(0, '오'), (1, '오')],
        'ee': [(0, '에'), (.13, '이'), (1, '이')],
    }
    pitches = {'one': [226, 284, 258, 217], 'two': [297, 386, 363, 294],
               'ho': [318, 395, 352, 313], 'ee': [389, 508, 455, 348]}
    f = np.interp(t, [0, .037, .10, .158], pitches[name])
    x = voice(f, paths[name], .023)
    if name in ('two', 'ho'):
        burst = name == 'two'
        x *= np.interp(t, [0, .016, .034], [0, .06 if burst else .38, 1])
        hiss = noise(np.random.default_rng(72), len(t), 3200 if burst else 720, 8100 if burst else 3000)
        x += hiss * (.94 if burst else .47) * np.exp(-t * (85 if burst else 51))
    return shape(x, .001 if name == 'two' else .004, .042)


def whistle():
    t = np.arange(round(.148 * R)) / R
    freq = np.interp(t, [0, .026, .061, .115, .148], [944, 1240, 1520, 1460, 1110])
    phase = 2 * np.pi * np.cumsum(freq) / R
    air = noise(np.random.default_rng(8), len(t), 900, 5200)
    return shape(np.sin(phase) + .055*np.sin(2*phase) + .18*air, .012, .047)


def bell(hz):
    t = np.arange(round(.123 * R)) / R
    return shape(sum(a*np.sin(2*np.pi*hz*h*t)*np.exp(-d*t)
                     for h, a, d in [(1, 1, 17), (2.04, .33, 29), (3.72, .18, 65)]), .001, .037)


def glide(press):
    # 잡기와 떼기는 서로 반대 방향으로 미끄러지는 짧은 소리.
    t = np.arange(round(.145 * R)) / R
    f = np.geomspace(840, 355, len(t)) if press else np.geomspace(540, 1380, len(t))
    phase = 2 * np.pi * np.cumsum(f) / R
    return shape(np.sin(phase) + .24*np.sin(2*phase) + .09*np.sin(3*phase), .006, .046)


def rim():
    t = np.arange(round(.046 * R)) / R
    x = np.sin(2*np.pi*765*t) + .48*np.sin(2*np.pi*1850*t)
    x += .42*noise(np.random.default_rng(5), len(t), 3200, 7800)
    return shape(x * np.exp(-53*t), .0007, .013)


def write(folder, name, x, rms):
    x *= min(.48 / np.max(np.abs(x)), rms / np.sqrt(np.mean(x*x)))
    print('%-9s %3d ms  peak %.3f  rms %.3f' %
          (name, round(len(x)*1000/R), np.max(np.abs(x)), np.sqrt(np.mean(x*x))))
    with wave.open(str(folder / (name + '.wav')), 'wb') as out:
        out.setparams((1, 2, R, 0, 'NONE', ''))
        out.writeframes(np.round(x * 32767).astype('<i2').tobytes())


if __name__ == '__main__':
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    VOWEL.update({'오': ((490, 90, 1.), (940, 115, .56), (2800, 220, .13)),
                  'ㄴ': ((292, 78, 1.), (1670, 165, .15), (2620, 260, .09))})
    for word in ['one', 'two', 'ho', 'ee']:
        write(folder, word, syllable(word), .111)
    write(folder, 'whistle', whistle(), .063)
    write(folder, 'ding', bell(880), .071)
    write(folder, 'ring', bell(1174.66), .071)
    write(folder, 'press', glide(True), .065)
    write(folder, 'lift', glide(False), .062)
    write(folder, 'rim', rim(), .081)
