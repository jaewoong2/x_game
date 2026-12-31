#!/usr/bin/env python3
"""예능 제작실 1호 '음향실 삐— 처리!' (124 BPM, 마지막 4구간 2박 핑퐁 앙코르) 음원과 효과음을 만든다.

생성 파일:
  - godot/sound/show6.mp3
  - godot/sound/hit6.wav     (예능 펀치 '탁! 띠용~')
  - godot/sound/bleep.wav    (정통 TV 심의 1000Hz '삐———!')
  - godot/sound/tune_studio.json
"""
import json, sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import sound as S

OUT = ROOT / "godot/sound"
SHOW = json.loads((ROOT / "godot/game/studio_show.json").read_text())
R = S.R
BPM = int(SHOW["bpm"])
STEP_F = R * 60.0 / BPM / 2.0
BAR4_F = 8.0 * STEP_F   # 4박(시범 또는 응답)
BAR2_F = 4.0 * STEP_F   # 2박(앙코르 핑퐁 시범 또는 응답)


def fx_studio_hit():
    """예능 자막 '쾅!' + 탄력 있는 '띠용~' 펀치 효과음."""
    t = S.T(0.22)
    punch = np.tanh(2.0 * S.tone(140 + 210 * np.exp(-35 * t), len(t)) * np.exp(-16 * t))
    boing = S.tone(420 + 260 * (1 - np.exp(-26 * t)), len(t)) * np.exp(-14 * t) * 0.45
    snap = S.noise(0.06, 1600, 7200) * np.exp(-75 * S.T(0.06)) * 0.4
    out = 0.65 * punch + boing
    out[:len(snap)] += snap
    return S.fade(S.limit(out), 0.001, 0.02)


def fx_bleep(sec=1.8):
    """정통 TV 심의 검열음 1000Hz '삐————!' (부드러운 배음 살짝)."""
    t = S.T(sec)
    wave = 0.78 * np.sin(2 * np.pi * 1000.0 * t) + 0.06 * np.sin(2 * np.pi * 3000.0 * t)
    return S.fade(wave * 0.34, 0.008, 0.015)


def build_studio(hit_wave, bleep_wave):
    raw_groups = SHOW["patterns"].split()
    # 각 구간 길이 계산 (일반 16스텝, '!' 앙코르 핑퐁 8스텝)
    spans = [2 * BAR2_F if g.startswith("!") else 2 * BAR4_F for g in raw_groups]
    intro_len = BAR4_F
    ending_len = BAR4_F
    total_len = int(round(intro_len + sum(spans) + ending_len))

    S.STEP = int(round(STEP_F))
    S.BAR = int(round(BAR4_F))
    S.LONG = total_len

    m = S.Mix()
    chords = "Dm7 G7 CM7 A7 Dm7 G7 Em7 A7 Dm7 G7 CM7 FM7 Bm7 E7 Am7 A7 Dm7 G7 CM7 A7 Dm7 G7 Em7 A7 F6 G7 Em7 A7 Dm7 G7 CM7 C6".split()
    pop = S.fx_pop()
    table = []
    base_note = 74

    # 인트로 4박 (신나는 예능 방송 오프닝)
    for k in range(4):
        at = round(2 * k * STEP_F)
        m.put(at, S.block(1080 if k < 3 else 1480), 0.24, 0, 0.2)
        m.put(at, S.kick(), 0.32, 0, 0.02)
    for j, n in enumerate((S.voice("C6", 60) + S.voice("C6", 72))[:6]):
        m.put(round((2 + j) * STEP_F), S.horn(n, 0.22, 0.65), 0.14, -0.3 + 0.12 * j, 0.2)

    cursor = intro_len
    for g_idx, raw in enumerate(raw_groups):
        pingpong = raw.startswith("!")
        pat = raw[1:] if pingpong else raw
        half_steps = 4 if pingpong else 8
        half_len = half_steps * STEP_F
        acts = S.parse(pat)
        c_a = chords[(2 * g_idx) % len(chords)]
        c_b = chords[(2 * g_idx + 1) % len(chords)]
        ask = S.melody(S.SONGS[4], c_a, len(acts), S.CURVE[g_idx % 4], False, base_note)
        ans = S.melody(S.SONGS[4], c_b, len(acts), S.CURVE[(g_idx + 1) % 4], True, base_note)
        table += [int(n - base_note) for n in ans]

        # 펑키 예능 반주 (4박 or 2박 핑퐁)
        for rep_idx, cname in enumerate((c_a, c_b)):
            o = cursor + rep_idx * half_len
            lo = S.root(cname, 38)
            v = S.voice(cname, 55)
            beats = 2 if pingpong else 4
            for b in range(beats):
                m.put(o + 2 * b * STEP_F, S.kick(), 0.34 if not pingpong else 0.40, 0, 0.02)
                m.put(o + (2 * b + 1) * STEP_F, S.hat(0.055), 0.14, 0.3)
                if b % 2 == 1:
                    m.put(o + 2 * b * STEP_F, S.snare(), 0.22 if not pingpong else 0.28, -0.1)
                m.put(o + 2 * b * STEP_F, S.bass(lo + (12 if b % 2 else 0), 0.22, 1.7), 0.27, 0, 0.02)
            # 펑키 브라스/기타 코드 스탭
            for k in ((1,) if pingpong else (1, 5)):
                for n in v[:3]:
                    m.put(o + k * STEP_F, S.pluck(n, 0.16, 0.72), 0.075, -0.35)
            # 차례 넘김 신호 (시범 끝 마지막 반 박)
            if rep_idx == 0:
                m.put(o + (half_steps - 1) * STEP_F, S.whistle(0.12) if pingpong else S.bell(base_note + 12, 0.24), 0.12, 0, 0.18)

        # 시범 동작음 & 삐— 검열음
        for j, (slot, kind) in enumerate(acts):
            at = round(cursor + slot * STEP_F)
            if kind == "up":
                m.put(at, pop, 0.50, 0, 0.05)
            else:
                m.put(at, hit_wave, 0.58, 0, 0.05)
            m.put(at, S.horn(ask[j], 0.20, 0.62), 0.22, 0, 0.14)
            if kind == "down":
                dur = int(round((acts[j + 1][0] - slot) * STEP_F - 0.03 * R))
                if dur > 800:
                    m.put(at + int(0.02 * R), S.fade(bleep_wave[:dur], 0.01, 0.015), 0.55, 0, 0.02)
        cursor += 2 * half_len

    # 엔딩 4박
    o = round(cursor)
    for k in (0, 1, 2):
        at = round(o + k * STEP_F)
        m.put(at, S.kick(), 0.36, 0, 0.05)
        for n in S.voice("C6", 60 + 2 * k)[:3]:
            m.put(at, S.horn(n, 0.2, 0.65), 0.11, 0, 0.2)
    fin = round(o + 4 * STEP_F)
    m.put(fin, S.kick(), 0.42, 0, 0.1)
    m.put(fin, S.bass(S.root("C6", 36) + 12, 0.8, 1.0), 0.34)
    m.put(fin, S.fx_cheer(1.4), 0.36, 0, 0.1)

    wave = m.done()
    gain = 10 ** ((S.TARGET - S.loudness(wave)) / 20.0)
    wave = S.limit(wave * gain)
    S.save("show6.mp3", wave, "-b:a", "128k")
    (OUT / "tune_studio.json").write_text(json.dumps(table))
    return len(table), len(wave) / R


def main():
    hit = fx_studio_hit()
    bleep = fx_bleep()
    S.save("hit6.wav", hit)
    S.save("bleep.wav", bleep)
    notes, secs = build_studio(hit, bleep)
    print(f"제작실 음원 생성 완료: {notes}개 동작, {secs:.2f}초 ({BPM} BPM)")


if __name__ == "__main__":
    main()
