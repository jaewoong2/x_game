"""Render the four original cinema scores and their matching gesture charts.
uv run --no-project --with numpy --with soundfile python scripts/cinema_sound.py OUTPUT
"""
import json
import sys
from pathlib import Path

# P tap, H hold, L U R drag. Positions are eighth notes.
SCORES = {
    'lines': (108, ['PPPPH','PPLPU','PPPRH','PPPLP','PRPPH','PPPPH','PPUPU','PPLPH']),
    'roll': (104, ['UUPUP','UPUUP','UHPUP','ULPUP','URPUP','UPLUP','UHPRP','ULPRU']),
    'slate': (120, ['PPPHP','PPPPP','PPLPP','PPRPP','PPUHP','LPPRP','RPPLP','PPLHP']),
    'prize': (112, ['HUPUP','HUPUP','LUPUP','RUPUP','HLPRP','HRPLP','ULPRP','HLPRU']),
}


# Eighth notes and pairs of (gesture index, take, speech onset, end of cut).
# Preserve the natural phrasing within each half of a line.
LINES = [
    ([0,1,6,7,9],  [(0,'voice',.32,1.88), (2,'voice',2.07,4.16)]),
    ([0,1,6,8,10], [(0,'voice',5.30,6.32), (2,'voice',6.62,8.38)]),
    ([0,2,3,7,9],  [(0,'voice',9.27,10.90), (3,'voice',11.13,12.90)]),
    ([0,1,6,9,11], [(0,'voice',14.12,14.86), (2,'voice',15.55,17.43)]),
    ([0,2,6,7,9],  [(0,'retake',4.69,5.98), (2,'voice',20.02,21.99)]),
    ([0,1,6,7,9],  [(0,'voice',23.21,24.36), (2,'voice',24.61,26.40)]),
    ([0,1,6,8,10], [(0,'voice',27.55,28.68), (2,'voice',29.15,30.83)]),
    ([0,2,4,8,10], [(0,'voice',31.80,33.42), (3,'retake',11.30,12.98)]),
]


def delivery_rate(row, part):
    # Broaden the lead-in to the punchline without cutting between syllables.
    if row==6:
        return .84
    return .89 if row==4 and part==2 else 1.0


def charts():
    for key, (bpm, bars) in SCORES.items():
        half = 30000 / bpm
        notes = []
        gaps = []
        previous = None
        for group, bar in enumerate(bars):
            actions = bar
            slots = [0, 2, 4, 8, 12]
            if key == 'lines':
                slots = LINES[group][0]
            elif key == 'slate' and group >= 4:
                slots = [0, 1, 4, 8, 12] if actions[0]=="P" else [0, 4, 5, 8, 12]
            elif actions[0] != 'P' and key != 'slate':
                slots[1:3] = [4, 6 if actions[1] == 'P' else 8]
                slots[3] = 10 if slots[2] == 8 else 8
            assert len(actions) == 5
            for i in range(1,5):
                if slots[i]-slots[i-1]==1:
                    assert actions[i-1:i+1]=='PP'
            for slot, kind in zip(slots, actions):
                at = 8 + group * 16 + slot
                if previous is not None:
                    gaps.append((at - previous)*half)
                previous = at + (2 if kind == 'H' else 1 if kind != 'P' else 0)
                notes.append(dict(at=round(at*half), kind=kind, end=round(previous*half)))
        print(key, 'gap ms', round(min(gaps)), round(max(gaps)), 'rests', sum(x >= 999 for x in gaps))
        assert min(gaps) >= 249 and 999 <= max(gaps) <= 1500
        chart = dict(bpm=bpm, notes=notes, end=round(144*half))
        if key=='lines':
            chart['phrases'] = []
            for row, (_, clips) in enumerate(LINES):
                for part, _, onset, stop in clips:
                    at = notes[row*5+part]['at']
                    duration = (stop-onset)/delivery_rate(row,part)
                    chart['phrases'].append([at-80,at+round(duration*1000)])
        yield key, chart


RATE = 44100
SOURCE = Path(__file__).resolve().parents[1]/'assets/band/cinema'


def read(key):
    x, sr = sf.read(SOURCE/(key+'.flac'))
    assert sr == RATE
    return x


def frames(t):
    return round(t*RATE)


def rms(x):
    return np.mean(x*x)**.5


def add(dest, t, x):
    start = frames(t)
    count = min(len(dest)-start, len(x))
    if dest.ndim > x.ndim:
        x = x[:, None]
    dest[start:start+count] += x[:count]


def fade(x, attack, release):
    for y, seconds in [(x, attack), (x[::-1], release)]:
        n = min(len(y),frames(seconds))
        y[:n].T[:] *= np.linspace(0,1,n)
    return x


def save(out, key, x):
    x = .9*np.tanh(x/.9)
    sf.write(out/(key+'.ogg'), x, RATE, subtype='VORBIS')
    print(key, 'frames', len(x), 'peak %.3f rms %.3f'%(np.max(abs(x)),rms(x)))


def dialogue(chart, song, out):
    takes = {key:read(key) for key in ('voice','retake')}
    stem = np.zeros(len(song))
    gain = np.ones(len(song))
    for row, (_, clips) in enumerate(LINES):
        for part, key, onset, stop in clips:
            voice = takes[key]
            # Keep consonants ahead of each vowel. Match whispered and projected lines separately.
            at = chart['notes'][5*row+part]['at']/1000
            rate = delivery_rate(row,part)
            clip = voice[frames(onset-.08*rate):frames(stop)].copy()
            if rate!=1:
                clip = speed(clip,rate)
            if row==6 and part==2:
                # Bring the whispered ending forward under the final reel click.
                clip *= 1+np.clip((np.arange(len(clip))/RATE-.88)/.16,0,1)
            clip *= min(.89/max(abs(clip)), (.15 if row==3 else .18)/rms(clip))
            fade(clip,.02,.035)
            add(stem, at-.08, clip)
            add(stem, at+.028, .09*clip)
            a,b = frames(at-.17), frames(at+(stop-onset)/rate+.16)
            env = fade(np.ones(b-a),.15,.26)
            gain[a:b] = np.minimum(gain[a:b],1-env*(.64 if row==3 else .44))
    song *= gain[:,None]
    save(out,'dialogue',stem)


def cut(foley, start, stop):
    x = foley[frames(start):frames(stop)].copy()
    x /= max(abs(x))
    begin = np.flatnonzero(abs(x)>.035)[0]
    return fade(x[max(0,begin-35):],.0007,.018)


def speed(x, rate):
    return np.interp(np.arange(0,len(x),rate),np.arange(len(x)),x)


def stack(*parts):
    x = np.zeros(max(frames(t)+len(wave) for t,wave in parts))
    for t,wave in parts:
        add(x,t,wave)
    return x


def effects(out, foley):
    wood = cut(foley,.21,.39)
    close = cut(foley,.96,1.16)
    reel = cut(foley,3.02,3.27)
    teeth = cut(foley,3.42,3.81)
    latch = cut(foley,4.1,4.27)
    shutter = cut(foley,8.96,9.21)
    flash = cut(foley,9.65,9.95)
    click = cut(foley,10.80,10.97)
    ring = cut(foley,11.95,12.73)
    clap = stack((0,wood),(.007,.84*speed(close,.73)),(.023,.29*speed(wood,.53)))
    wind = stack((0,reel),(.005,1.1*speed(teeth,1.68)),(.124,.44*latch))
    punch = stack((0,speed(click,1.25)),(.005,.7*speed(wood,.49)))
    # Only the transient plays on contact. Each gesture has its own follow-through.
    for key, tap, touch, drag, hold in [
        ('lines', punch, click, stack((0,punch),(.01,.42*shutter)),stack((0,clap),(.06,.5*speed(punch,.76)))),
        ('roll', latch, reel, wind, stack((0,wind),(.17,.72*shutter))),
        ('slate', clap, latch, stack((0,clap),(.048,.57*close)),stack((0,clap),(.072,.5*speed(wood,.71)))),
        ('prize', shutter, click, stack((0,ring),(.013,.64*flash)),stack((0,flash),(.08,.74*ring))),
        ('miss', stack((0,speed(latch,.65)),(.031,.73*speed(teeth,1.66))),None,None,None)
    ]:
        for suffix, wave in [('',tap),('_touch',touch),('_drag',drag),('_hold',hold)]:
            if wave is not None:
                sf.write(out/(key+suffix+'.wav'),wave*.84/max(abs(wave)),RATE)
    return [click,latch,wood,shutter]


def render(key, chart, out, cue, foley):
    beat = 60/chart['bpm']
    band = read(key)
    song = np.zeros((frames(beat*72),2))
    if key=='prize':
        # Reprise four measures so the brass cadence coincides with the last lift.
        a,b,n = frames(24*beat), frames(40*beat), frames(.048)
        band = np.concatenate((fade(band[:b].copy(),0,.048),band[a:]))
        band[b-n:b] += band[a-n:a]*np.linspace(0,1,n)[:,None]
    phase = dict(lines=-.022,roll=.030,slate=.010,prize=0)[key]
    add(song,max(0,phase),band[frames(max(0,-phase)):])
    song *= .1/rms(song)
    if key=='lines':
        dialogue(chart,song,out)
    if key=='prize':
        add(song,chart['notes'][-1]['at']/1000+.05,cut(foley,15.01,17.99)*.41)
    for note in chart['notes']:
        t = note['at']/1000
        rate = dict(P=1,H=.87,L=.92,U=1.2,R=1.09)[note['kind']]
        add(song,t-beat/2,(.17 if key=="lines" else .12)*speed(cue,.72*rate))
        add(song,t,(.29 if key=="lines" else .19)*speed(cue,1.54*rate))
        if note['kind']=='H':
            add(song,note['end']/1000,.15*speed(cue,1.86))
    save(out,key,fade(song,.005,1.65 if key=="roll" else .33))


if __name__ == '__main__':
    data = dict(charts())
    if sys.argv[1] != '--check':
        import numpy as np
        import soundfile as sf
        folder = Path(sys.argv[1])
        folder.mkdir(parents=True, exist_ok=True)
        foley = read('foley')
        cues = effects(folder,foley)
        for cue, (name, chart) in zip(cues,data.items()):
            render(name,chart,folder,cue,foley)
        lobby = read('lobby')
        add(lobby,0,.12*cut(foley,3.01,4.94))
        save(folder,'lobby',fade(lobby,.006,.05))
        (folder/'charts.json').write_text(json.dumps(data, indent=2)+'\n')
