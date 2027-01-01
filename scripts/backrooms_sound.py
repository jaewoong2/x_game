"""백룸 미로 탈출 전용 반주와 박자표. 기존 오락실 음원은 건드리지 않는다.
uv run --with numpy --with soundfile python scripts/backrooms_sound.py [출력 폴더]
"""
import json
import numpy as np
import arcade_sound as arcade
from arcade_sound import S

BPM = 100
BARS = 20


def make():
    mix = arcade.begin(BPM, BARS + 2, 606)
    arcade.count_in(mix)
    # 형광등의 낮은 웅웅거림. 좌우가 조금씩 어긋난다.
    t = S.T(S.LONG/S.R)
    for side in [-1, 1]:
        hum = S.tone(120 + side*.16, len(t)) + .24*S.tone(240, len(t))
        mix.put(0, S.fade(hum*(.65 + .35*np.sin(t*2.1)), .2, .4), .023, side, 0)
    breaths = []
    for bar in range(BARS):
        start = (bar+1)*S.BAR
        root = [38, 38, 34, 33, 38, 41, 36, 33][bar % 8]
        chord = [root+12, root+19, root+26]
        mix.put(start, S.pad(chord, 2.5), .085, -.23, .42)
        for beat in range(4):
            at = start + beat*2*S.STEP
            # 네 마디 끝에서 한 발 가볍게. 이동은 여전히 가능하고 다음 첫 박을 반 박 전에 예고한다.
            if beat == 3 and bar in (3, 7, 11, 15):
                breaths.append(arcade.ms(8*(bar+1)+6))
                mix.put(at, S.block(510), .065)
                mix.put(at+S.STEP, S.block(945), .135)
                continue
            mix.put(at, S.kick(), .54, 0, .05)
            mix.put(at, S.block(510 if beat else 765), .22, 0, .36)
            if beat % 2:
                mix.put(at, S.snare(), .24, .1, .38)
            else:
                mix.put(at, S.bass(root, .48), .28, 0, .06)
            if bar >= 3:
                mix.put(at+S.STEP, S.hat(.09), .18, .34, .26)
            if bar >= 10 and beat == 2:
                mix.put(at+S.STEP, S.bass(root+12, .21), .18)
        # 먼 방에서 울려 오는 짧은 응답과 마지막 네 마디 경고음.
        motif = [(1, 31), (4, 26), (7, 27)] if bar % 2 else [(0, 24), (3, 19)]
        for slot, offset in motif:
            mix.put(start+slot*S.STEP, S.bell(root+offset), .10, .4 if slot%2 else -.4, .8)
        if bar >= BARS-4:
            # 잔향만 촘촘하게 만든다. 네 걸음의 위치와 마지막 경고음은 유지한다.
            pulse = S.bass(root+12, .15)
            slots = (1, 5) if bar < BARS-2 else (1, 3, 5, 7)
            for k in slots:
                mix.put(start+k*S.STEP, pulse, .17, -.2, .24)
                if bar == BARS-1:
                    mix.put(start+(k+.5)*S.STEP, pulse, .10, .2, .24)
            mix.put(start, S.rim(), .34)
            mix.put(start+4*S.STEP, S.rim(), .34)
    mix.put((BARS+1)*S.BAR, S.bass(38, .8), .29)
    arcade.OUT.mkdir(exist_ok=True, parents=True)
    end = arcade.master("backrooms", mix)
    chart = dict(bpm=BPM, start=arcade.ms(8), ending=arcade.ms(8*(BARS+1)), end=end, breaths=breaths)
    (arcade.OUT/"backrooms.json").write_text(json.dumps(chart)+"\n")
    print(chart)


if __name__ == "__main__":
    make()
