"""아슬아슬! 인형뽑기. uv run --no-project --with numpy --with soundfile python scripts/claw_sound.py [출력 폴더]"""
import numpy as np
import arcade_sound as arcade
from arcade_sound import S, level

# 한 인형에 두 마디. 매판 바뀌는 유리 노크와 응답음은 claw_judge의 채보에서 예약한다.
CHORDS = "C6 Am7 FM7 G C6 Am7 FM7 G Am7 Em7 FM7 G FM7 C6".split()


def make():
    m = arcade.begin(120, 30, 1942)
    arcade.OUT.mkdir(exist_ok=True, parents=True)
    arcade.count_in(m)
    for g, chord in enumerate(CHORDS):
        root = S.root(chord, 36)
        harmony = S.voice(chord, 57)
        for reply in range(2):
            start = (1+2*g+reply)*S.BAR
            last = g == 13 and reply
            for step in range(8):
                at = start+step*S.STEP
                if last and step >= 3:
                    continue
                if step in (0, 4) or g >= 8 and step == 7:
                    m.put(at, S.kick(), .52)
                if step in (2, 6):
                    m.put(at, S.snare(), .26, -.12)
                if step%2 or g >= 4:
                    m.put(at, S.hat(), .15 if step%2 else .09, .28)
                if step in (0, 3, 4, 6):
                    pitch = root+{0:0, 3:7, 4:12, 6:7 if reply else 0}[step]
                    m.put(at, S.bass(pitch, .22 if step else .39), .33)
                if step in (1, 5, 7):
                    for i, n in enumerate(harmony):
                        m.put(at+i*54, S.epiano(n, .25), .088, -.35+.19*i, .13)
                if step in (5, 6, 7) or step in (1, 3) and 4 <= g < 13:
                    i = (step+g if reply else 7-step)%len(harmony)
                    m.put(at, S.marimba(harmony[i]+12, .35), .19 if step>4 else .10, .25, .13)
                    if g >= 8:
                        m.put(at, S.pluck(harmony[i]+12, .21), .09, -.3)
    for i, n in enumerate([60, 67, 72, 76, 81, 84]):
        m.put(29*S.BAR+i*S.STEP*.5, S.bell(n, 1.0), .18, -.3+i*.12)
    m.put(29*S.BAR, S.kick(), .5)
    assert arcade.master('claw', m, quiet=3) == 60000

    def fx(name, x, peak):
        S.save('arcade/claw_'+name+'.wav', level(S.fade(x), peak))

    fx('knock', S.modes(.15, [(585, 1, 35), (1340, .65, 37), (2300, .25, 27)])+
       S.noise(.15, 500, 4600)*np.exp(-114*S.T(.15)), .65)
    t = S.T(.46)
    fx('motor', S.fade(S.tone(155+120*t+.8*np.sin(117*t), len(t))*.4+
                        S.tone(465+360*t, len(t))*.16+S.noise(.46, 650, 1800)*.3, .04, .06), .24)
    fx('catch', S.add(S.fx_dial(), S.block(805)*.6, S.marimba(72, .29)*.8), .69)
    t = S.T(.19)
    fx('slip', S.tone(840-2900*t, len(t))*np.exp(-9*t), .33)
    fx('prize', S.add(S.bell(84, .45), np.pad(S.bell(91, .34), (int(.085*S.R), 0)), S.fx_prize_pop()), .52)
    fx('fall', S.add(S.modes(.22, [(101, 1, 22), (160, .6, 32)]), S.fx_oops()), .48)


if __name__ == '__main__':
    make()
