#!/usr/bin/env python3
"""특집 리믹스(128 BPM) 음원과 채널 전환 효과음, 한국어 방송 보이스 큐를 만든다.

기존 5편 음원(show0~4.ogg)과 tune.json은 건드리지 않고 새 파일만 생성한다:
  - godot/sound/show5.ogg, show5_solo.ogg, tune5_solo.json
  - godot/sound/tune_remix.json
  - godot/sound/zap.wav
  - godot/sound/vo_go.wav
  - godot/sound/vo_fever.wav
  - godot/sound/vo_super.wav
  - godot/sound/vo_oops.wav
"""
import json, sys, wave
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import sound as S

OUT = S.OUT
REMIX = json.loads((ROOT / "godot/game/remix.json").read_text())
R = S.R
BPM = int(REMIX["bpm"])


def fx_zap():
    """리모컨 '찰칵!' 클릭 + 짧은 TV 치직 노이즈."""
    click = S.fade(S.modes(0.045, [(1850, 0.85, 95), (3400, 0.55, 130)]), 0.001, 0.008)
    t = S.T(0.14)
    static = S.noise(0.14, 1400, 9500) * np.exp(-18 * t) * (0.65 + 0.35 * np.sin(2 * np.pi * 60 * t))
    out = np.zeros(int(0.16 * R))
    out[:len(click)] += click * 0.9
    start = int(0.015 * R)
    out[start:start + len(static)] += static * 0.45
    return S.fade(out, 0.001, 0.02)


# assets/voice/pick의 원본을 게임 안의 다른 소리에 맞춰 줄이는 크기(dB)
VOICES = {"vo_go": -4.7, "vo_fever": -4.4, "vo_super": -3.8, "vo_oops": -4.3}


def save_voice(name, gain_db):
    """Inworld로 더빙한 대사를 크기만 맞춰 넣는다. 성우를 바꾸려면 assets/voice/pick의 파일을 바꾼다."""
    with wave.open(str(ROOT / "assets/voice/pick" / f"{name}.wav")) as src:
        assert (src.getframerate(), src.getnchannels(), src.getsampwidth()) == (R, 1, 2), name
        x = np.frombuffer(src.readframes(src.getnframes()), "<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as out:
        out.setnchannels(1); out.setsampwidth(2); out.setframerate(R)
        out.writeframes(np.round(x * 10 ** (gain_db / 20)).astype("<i2").tobytes())


def build_remix(zap_wave, show=REMIX, output=None, continuous=False):
    patterns = show["patterns"].split()
    channels = show["channels"]
    answers = [show.get("answers", {}).get(str(i), ch) for i, ch in enumerate(channels)]
    S.tempo(show["bpm"])
    bars = 2 + sum(1 if g.startswith("!") else 2 for g in patterns)
    S.LONG = round(bars * S.BAR)
    if not continuous:
        hits = [fn() for fn in S.HITS]
        pop = S.fx_pop()
        pull = S.fx_stretch(show["bpm"])
    m = S.Mix()
    table = []
    # 인트로 4박: 신나는 방송 시작 카운트 + 상승 화음
    S.logo(m, channels[0], 0)
    S.house_band.groove(m, "funk", 0, S.STEP, 0, 36, S.voice("C6",55))
    for k in range(4):
        at = round(2 * k * S.STEP)
        m.put(at, S.block(1040 if k < 3 else 1420), 0.25, 0, 0.2)

    assert len(channels) == len(patterns)
    bar = 1
    for g, group in enumerate(patterns):
        ch = channels[g]
        names = S.SONGS[0]["chords"].split()   # 바뀌는 악기 아래로 한 조성의 반주를 잇는다.
        quick = group.startswith("!")
        acts = S.parse(group.lstrip("!"))
        a = names[(bar - 1) % len(names)]
        b = a if quick else names[bar % len(names)]
        ask = S.melody(ch, a, len(acts), 2*g, True)
        reply = S.SONGS[answers[g]]
        answer = S.melody(answers[g], b, len(acts), 2*g+1, True)
        if continuous:
            table += [int(n - S.SONGS[ch]["base"]) for n in ask]
        table += [int(n - reply["base"]) for n in answer]
        lvl = min(3, S.LEVEL[min((bar - 1) // 2, len(S.LEVEL)-1)] + (1 if g >= 6 else 0))
        S.arrange(m, ch, bar, a, b, lvl, quick, g == len(patterns)-1, acts, answers[g] != ch,
                  continuous=continuous, phase=S.arrangement.phase(patterns, g))
        # 채널이 바뀌는 마디의 시작 직전에 리모컨 전환음 삽입
        # 교대 반 박 전에 화면과 함께 바꾼다. 첫 응답과 피니시 정적은 비운다.
        if answers[g] != ch:
            handoff = (bar + (0.5 if quick else 1)) * S.BAR
            late = acts[-1][0] == (3 if quick else 7)
            gap = S.STEP * (0.5 if late else 1.0)
            cue = S.fade(zap_wave[:round(gap - .02*R)], .001, .015) if late else zap_wave
            m.put(round(handoff - gap), cue, 0.34, 0.0, 0.0)
        if g > 0 and ch != answers[g - 1]:
            zap_at = round(bar * S.BAR - 0.11 * R)
            m.put(max(0, zap_at), zap_wave, 0.42, 0.0, 0.05)
        if not continuous:
            S.demo(m, ch, bar, acts, ask, hits[ch], pop, pull)
        bar += 1 if quick else 2
    assert bar == bars - 1
    # 엔딩 4박: 전 채널 피날레 팡파레
    o = round(bar * S.BAR)
    last_song = S.SONGS[answers[-1]]
    for k in (0, 1, 2):
        at = round(o + k * S.STEP)
        m.put(at, S.kick(), 0.36, 0, 0.05)
        for n in S.voice("C6", 60 + 2 * k)[:3]:
            m.put(at, last_song["tune"](n), 0.11, 0, 0.2)
    fin = round(o + 4 * S.STEP)
    m.put(fin, S.kick(), 0.42, 0, 0.1)
    m.put(fin, S.bass(S.root("C6", 36) + 12, 0.8, 1.0), 0.34)
    for j, n in enumerate(S.voice("C6", 60) + S.voice("C6", 72)):
        m.put(fin + j * 400, last_song["tune"](n), 0.14, -0.4 + 0.12 * j, 0.35)
    m.put(fin, S.fx_cheer(1.4), 0.32, 0, 0.1)

    wave = S.finish_break(m.done(), patterns[-1], S.BAR)
    S.beat_cues(wave, patterns, continuous)
    gain = 10 ** ((S.TARGET - S.loudness(wave)) / 20.0)
    wave = S.limit(wave * gain)
    S.save_track(output or 5, wave)
    (OUT / (f"tune{output}.json" if output else "tune_remix.json")).write_text(json.dumps(table))
    return len(table), len(wave) / R


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    zap = S.limit(fx_zap())
    S.save("zap.wav", zap)
    for name, gain_db in VOICES.items():
        save_voice(name, gain_db)
    notes, secs = build_remix(zap)
    build_remix(zap, output="5_solo", continuous=True)
    print(f"리믹스 생성 완료: {notes}개 동작, {secs:.2f}초 ({BPM} BPM)")


if __name__ == "__main__":
    main()
