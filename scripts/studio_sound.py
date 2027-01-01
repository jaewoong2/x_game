#!/usr/bin/env python3
"""예능 제작실 여섯 편의 음원과 효과음, 본방 컷인 효과음을 만든다. numpy, soundfile 0.13 이상과 ffmpeg가 필요하다.

  python3 scripts/studio_sound.py [출력 폴더]    기본값은 godot/sound

제작실 (박자표는 godot/game의 studio_show, caption_show, cutin_show, studio_remix, edit_show, camera_show.json)
  show6~11.ogg(교대), show6~11_solo.ogg와 tune6~11_solo.json(연속), hit6~8.wav, tune_studio/caption/cutin/studio_remix/edit/camera.json
효과음
  blip, bleep, relay       음향실의 짧은 삐, 긴 삐—, 떼는 '딱'. 삐는 멜로디 음높이로 옮겨 낸다.
  key_d0~5, key_u0~5       키가 눌리는 '도'와 올라오는 '각'. u는 앞에 0.09초를 비워 두고, 손을 뗀 때에 맞춰 중간부터 낸다.
  key_big, enter           긴 키의 묵직한 '도'와 '각'
  snip0~3, reel, splice    가위질, 길게 써는 소리, 통편집을 마치는 큰 가위질
  shutter0~3, servo, boom  셔터 '찰칵', 필름 감는 소리, 마지막 큰 셔터
  typing, soul             글자가 이어서 쳐지는 소리, 영혼이 떠오르는 소리
  key_note, skull_note     자막실과 컷인실에서 맞힌 멜로디 음
  fail_*                   제작실에서 놓쳤을 때. 다음 박을 가리지 않게 모두 0.2초 안에 끝난다.
  cutin_thud, cutin_crow   본방 컷인. 빈 구간(약 0.47초) 안에 끝난다.
  doom                     앙코르 강제 종영
같은 입력은 매번 같은 소리를 만든다. 실제 방송이나 영상에서 가져온 소리는 없다. 키보드(assets/keys), 가위와 카메라(assets/foley/studio)는 CC0 녹음으로 만든다.
"""
import json, subprocess, sys, wave
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import sound as S   # 출력 폴더 인자도 sound.py가 읽는다.

R = S.R
T, fade, tone, noise, modes = S.T, S.fade, S.tone, S.noise, S.modes


def put(out, at, x, gain=1.0):
    k = int(at * R)
    x = x[:len(out) - k]
    out[k:k + len(x)] += x * gain
    return out


def level(x, peak):
    return x / np.abs(x).max() * peak


# ---------- 치는 소리 ----------
def fx_button():
    """말랑한 버튼 '톡'. 삐 소리가 주인공이라 낮고 작게 받친다."""
    t = T(0.12)
    out = tone(130 + 70 * np.exp(-60 * t), len(t)) * np.exp(-32 * t) + 0.35 * modes(0.12, [(460, .5, 60), (900, .2, 90)])
    return level(fade(out, 0.002, 0.03), 0.42)


# 키보드. 진짜 키는 눌릴 때 '도', 올라올 때 '각' 하고 두 번 소리가 난다. 기계식 키보드 녹음(assets/keys, CC0)에서 두 소리를 따로 자르고,
# 속이 빈 것을 두드린 녹음을 얹어 키보드 통이 울리는 둥근 소리를 만든다. 합성한 음은 섞지 않는다. 게임에서는 '각'을 손을 떼는 순간에 낸다.
KEY_TONES = (1.0, 1.05, 0.96, 1.03, 0.93, 1.07)      # 키마다 조금 다른 높이
KEY_GAP = 0.09                                       # 시범과 자동 보기에서 '도'와 '각' 사이
KNOCKS = (0.440, 3.778, 10.526, 0.440, 6.790, 9.180)  # 703351에서 두드린 때(초)
TACTILE = dict(down=(766626, 766628, 766631, 766632, 766627, 766630), up=(766632, 766633, 766634, 766639, 766640, 766630))
CLICKY = dict(down=(766617, 766618, 766619, 766621, 766617, 766619), up=(766617, 766618, 766621, 766621, 766618, 766617))
KEY_FEEL = {   # takes 녹음, slow 재생 속도, top 이 위는 깎는다, body 통 울림의 양, knock 울림의 재생 속도
    "thock": dict(takes=TACTILE, slow=0.90, top=7000, body=0.85, knock=1.15),
    "raw": dict(takes=TACTILE, slow=1.0, top=13000, body=0.0, knock=1.0),
    "click": dict(takes=CLICKY, slow=1.0, top=12000, body=0.35, knock=1.4),
}


@lru_cache(None)
def key_file(n):
    x = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(ROOT / f"assets/keys/{n}.mp3"), "-f", "f32le", "-ac", "1", "-ar", str(R), "-"],
                       capture_output=True, check=True).stdout
    return S.band(np.frombuffer(x, np.float32).astype(float), 110, 16000)


def onset(y):
    """가장 큰 소리의 바로 앞. 손가락이 스치는 작은 소리에 속지 않는다."""
    peak = int(np.abs(y).argmax())
    near = max(0, peak - int(0.004 * R))
    return max(0, near + int(np.argmax(np.abs(y[near:peak + 1]) > 0.25 * np.abs(y[peak]))) - 10)


@lru_cache(None)
def key_take(n, up):
    """녹음 하나에서 눌리는 소리나 올라오는 소리를 꼬리까지 자른다."""
    x = key_file(n)
    down = onset(x[:int(0.080 * R)])
    late = down + int(0.050 * R)
    top = late + onset(x[late:])
    return x[top:top + int(0.07 * R)] if up else x[down:min(top - int(0.004 * R), down + int(0.07 * R))]


def slower(x, rate):
    return np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)


def fx_key(k=0, up=False, feel="thock", big=False):
    """키 하나의 '도' 또는 '각'. big은 스페이스바처럼 큰 키."""
    f = KEY_FEEL[feel]
    low = KEY_TONES[k] * (0.80 if big else 1.0)
    grain = slower(key_take(f["takes"]["up" if up else "down"][k], up), f["slow"] * low)
    n = int(0.13 * R)
    out = np.zeros(n)
    put(out, 0, level(fade(S.band(np.concatenate([grain, np.zeros(400)]), 140, f["top"]), 0.0004, 0.02), 1), 0.60)
    if f["body"]:
        at = int((KNOCKS[k] - 0.004) * R)
        knock = key_file(703351)[at:at + int(0.09 * R)]
        knock = slower(knock[onset(knock):], f["knock"] * low * (1.55 if up else 1.0))
        put(out, 0, level(fade(knock[:int(0.07 * R)], 0.0004, 0.02), 1), f["body"] * (0.35 if up else 0.62))
    return level(fade(np.tanh(1.5 * level(out, 1)), 0.0004, 0.03), (0.50 if up else 0.70) * (1.1 if big else 1.0))


def fx_dogak(k=0, feel="thock", gap=KEY_GAP):
    """'도'와 '각'을 이은 한 번."""
    out = np.zeros(int((gap + 0.12) * R))
    put(out, 0, fx_key(k, False, feel))
    return put(out, gap, fx_key(k, True, feel))


def fx_skull():
    """해골이 떨어지는 '콩!'. 속이 빈 나무를 두드린 소리에 낮은 '쿵'을 조금 받친다."""
    t = T(0.22)
    out = modes(0.22, [(392, .7, 24), (735, .3, 40), (1180, .12, 70)]) + 0.45 * tone(85 + 60 * np.exp(-50 * t), len(t)) * np.exp(-18 * t)
    return level(fade(out, 0.001, 0.04), 0.5)


# 편집실과 카메라실은 실제 녹음(assets/foley/studio, CC0)을 짧게 붙여 만든다. 계산한 울림이나 음은 넣지 않는다.
@lru_cache(None)
def room_file(n):
    x = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(ROOT / f"assets/foley/studio/{n}.ogg"), "-f", "f32le", "-ac", "1", "-ar", str(R), "-"],
                       capture_output=True, check=True).stdout
    return S.band(np.frombuffer(x, np.float32).astype(float), 90, 16000)


def take(n, at, sec, lead=0.0006):
    """at 가까이에서 가장 큰 접점을 찾아 바로 앞부터 sec만큼 자른다."""
    x = room_file(n)
    i = int((at - 0.012) * R)
    i += int(np.abs(x[i:i + int(0.024 * R)]).argmax()) - int(lead * R)
    return x[i:i + int(sec * R)]


@lru_cache(None)
def desk_thud():
    """직장인 편에서 쓰던 책상 두드림 녹음의 낮은 쪽. 작은 스피커에서도 손맛이 나게 받친다."""
    with wave.open(str(ROOT / "assets/foley/stamp.wav")) as src:
        x = np.frombuffer(src.readframes(src.getnframes()), "<i2") / 32768.0
    return level(fade(S.band(x, 90, 900), 0.0005, 0.03), 1)


SNIPS = [0.44, 1.09, 0.66, 1.54]   # 436768에서 날이 닫히는 순간


def fx_snip(big=False, k=0):
    """가위의 '싹둑'. 종이가 썰리는 '싹'이 접점에 바로 나고 0.02초 뒤에 날이 '둑' 닫힌다. big은 두 번 자르고 뭉치를 떨군다."""
    rate = 0.86 if big else [1.0, 1.05, 0.96, 1.02][k]
    rasp = slower(room_file(397608)[int((0.062 + 0.004 * k) * R):int(0.108 * R)], rate)
    shut = slower(take(436768, SNIPS[k], 0.085), rate)
    out = np.zeros(int((0.36 if big else 0.16) * R))
    for at, loud in ([(0.0, 0.7), (0.105, 1.0)] if big else [(0.0, 1.0)]):
        put(out, at, level(fade(rasp, 0.0006, 0.012), 1), 0.50 * loud)
        put(out, at + 0.020, level(fade(shut, 0.0003, 0.03), 1), 0.95 * loud)
        put(out, at + 0.020, desk_thud(), (0.5 if big else 0.34) * loud)
    if big:
        put(out, 0.20, level(fade(slower(room_file(397608)[int(0.03 * R):int(0.11 * R)], 0.7), 0.01, 0.04), 1), 0.22)
    return level(fade(np.tanh(1.6 * level(out, 1)), 0.0003, 0.03), 0.66 if big else 0.58)


SHUTTERS = [(338220, 338220), (338219, 338220), (338220, 338219), (338219, 338219)]
CURTAINS = {338219: (0.036, 0.400), 338220: (0.037, 0.402)}   # 첫 막과 둘째 막이 움직이는 순간


def fx_slam(big=False, k=0):
    """필름 카메라의 '찰칵!'. 느린 셔터 녹음에서 두 막의 소리를 잘라 가까이 붙인다. big은 더 묵직하고 꼬리가 길다."""
    one, two = SHUTTERS[k]
    rate = 0.86 if big else 1.0
    first = slower(take(one, CURTAINS[one][0], 0.050), rate)
    second = slower(take(two, CURTAINS[two][1], 0.150 if big else 0.090), rate)
    out = np.zeros(int((0.30 if big else 0.17) * R))
    gap = 0.068 if big else 0.052
    put(out, 0, level(fade(first, 0.0003, 0.015), 1), 0.95)
    put(out, 0, desk_thud(), 0.30)
    put(out, gap, level(fade(second, 0.0006, 0.04), 1), 0.85)
    put(out, gap, desk_thud(), 0.55 if big else 0.25)
    return level(fade(np.tanh(1.6 * level(out, 1)), 0.0003, 0.04), 0.66 if big else 0.58)


# ---------- 누르는 동안 ----------
def beep(midi, sec):
    """부드러운 '삐'. 순음에 낮은 배음만 조금 섞고 천천히 시작한다. midi를 멜로디에 맞춰 음악과 부딪히지 않게 한다."""
    t = T(sec)
    ph = 2 * np.pi * S.hz(midi) * t + 0.12 * np.sin(2 * np.pi * 5 * t) * np.minimum(1, t / 0.4)
    return np.sin(ph) + 0.16 * np.sin(2 * ph) + 0.05 * np.sin(3 * ph)


def fx_blip(midi=74, sec=0.16):
    """짧은 '삐!'."""
    return fade(beep(midi, sec) * np.exp(-7 * T(sec)) * 0.22, 0.008, 0.05)


def fx_bleep(midi=74, sec=2.6):
    """긴 '삐—'. 첫소리 뒤에 조금 물러나 오래 들어도 덜 피곤하다."""
    t = T(sec)
    return fade(beep(midi, sec) * (0.09 + 0.10 * np.exp(-9 * t)), 0.010, 0.03)


def fx_relay():
    return fade(modes(0.05, [(1900, .5, 130), (3100, .3, 170), (720, .4, 100)]), 0.0008, 0.01)


def fx_typing(sec=2.2):
    """키를 꾹 누를 때 글자가 이어지는 '도도도도'. 박자로 들리지 않게 작고 촘촘하다."""
    x = np.zeros(int(sec * R))
    for k in range(int(sec / 0.075) - 3):
        put(x, 0.05 + 0.075 * k, fx_dogak((k * 5) % 6, gap=0.036), 0.24 + 0.05 * (k % 2))
    return fade(x, 0.005, 0.03)


def fx_soul(sec=2.2):
    """영혼이 빠져나가는 '휘이이'."""
    t = T(sec)
    f = 392 * 2 ** (0.5 * t) * (1 + 0.018 * np.sin(2 * np.pi * 6 * t))
    return fade(0.15 * tone(f, len(t)) + 0.03 * tone(2 * f, len(t)) + 0.03 * level(noise(sec, 500, 2500), 1), 0.04, 0.06)


def steady(x, sec, peak):
    """녹음을 겹쳐 이어 sec만큼 늘이고, 튀는 소리를 눌러 박자로 들리지 않게 한다."""
    n, k = int(sec * R), int(0.04 * R)
    while len(x) < n:
        seam = x[-k:] * np.linspace(1, 0, k) + x[:k] * np.linspace(0, 1, k)
        x = np.concatenate([x[:-k], seam, x[k:]])
    x = x[:n]
    h = np.hanning(int(0.03 * R))
    loud = np.sqrt(np.convolve(x ** 2, h / h.sum(), "same"))
    x = np.tanh(0.5 * x / (loud + 0.15 * loud.mean()))
    return fade(level(x, peak), 0.006, 0.04)


def fx_reel(sec=2.2):
    """가위가 긴 종이를 써는 '사사사삭'."""
    return steady(S.band(room_file(437633)[int(8.45 * R):int(10.55 * R)], 500, 9000), sec, 0.12)


def fx_servo(sec=2.2):
    """필름을 감는 '드르르륵'."""
    return steady(S.band(room_file(170139)[int(9.98 * R):int(10.54 * R)], 250, 9000), sec, 0.12)


# ---------- 실패 ----------
def caw(sec, f0, start=0.0):
    """까마귀 한 번. 거친 성대 소리에 모음 울림을 얹는다."""
    t = T(sec)
    f = f0 * (1 + 0.12 * np.sin(np.pi * t / sec)) * 2 ** (-0.5 * t / sec)
    ph = 2 * np.pi * np.cumsum(f) / R
    x = sum(np.sin(h * ph) * (np.exp(-((h * f - 1150) / 380) ** 2) + 0.55 * np.exp(-((h * f - 2300) / 600) ** 2)) for h in range(1, 12))
    x = x * (1 + 0.5 * np.sin(2 * np.pi * 68 * t)) + 0.18 * noise(sec, 900, 3500)
    return fade(x * np.minimum(1, t / 0.02) * (1 - t / sec) ** 0.7, 0.004, 0.04)


def fx_flat():
    """맥 빠진 나팔 삑사리."""
    t = T(0.2)
    ph = 2 * np.pi * np.cumsum(262 * 2 ** (-1.6 * t) * (1 + 0.03 * np.sin(2 * np.pi * 31 * t))) / R
    return level(fade(sum(np.sin(h * ph) * 0.5 ** h for h in range(1, 6)) * np.exp(-6 * t), 0.008, 0.05), 0.24)


def fx_thud():
    t = T(0.26)
    x = np.tanh(2.6 * tone(62 + 120 * np.exp(-36 * t), len(t)) * np.exp(-12 * t)) + 0.5 * modes(0.26, [(210, .6, 26), (330, .4, 32), (560, .25, 45)])
    return level(fade(x, 0.001, 0.05), 0.55)


def fx_doom(lose):
    """'두둥—' 뒤에 짧은 한숨 가락."""
    x = np.zeros(int(0.75 * R) + len(lose))
    t = T(1.1)
    for at, f, g in ((0, 98, 0.7), (0.17, 65, 1.0)):
        boom = np.tanh(2 * tone(f + 80 * np.exp(-34 * t), len(t)) * np.exp(-4.5 * t)) + modes(1.1, [(2.02 * f, .5, 6), (3.1 * f, .3, 9), (5.2 * f, .15, 14)])
        put(x, at, fade(boom, 0.001, 0.2), g)
    for m in (38, 45, 50, 53):
        put(x, 0.17, S.horn(m, 0.8, 0.55), 0.18)
    x = level(x, 0.6)
    return S.limit(put(x, 0.75, lose))


# ---------- 음악 ----------
HITS = {6: fx_button, 7: fx_dogak, 8: fx_skull, 10: fx_snip, 11: fx_slam}
HOLDS = {6: fx_bleep, 7: fx_typing, 8: fx_soul, 10: fx_reel, 11: fx_servo}
LIFTS = {6: "relay", 7: "enter", 8: 8, 10: "splice", 11: "boom"}   # 떼는 순간. 자막은 묵직한 엔터, 컷인은 마지막 해골 소리다.
HIT_GAIN = {6: 0.58, 7: 1.0, 8: 0.8, 10: 0.85, 11: 0.8}
HOLD_GAIN = {6: 0.75, 7: 0.75, 8: 0.7, 10: 0.8, 11: 0.75}
FUNK = "Dm7 G7 CM7 A7 Dm7 G7 Em7 A7 Dm7 G7 CM7 FM7 Bm7 E7 Am7 A7 Dm7 G7 CM7 A7 Dm7 G7 Em7 A7 F6 G7 Em7 A7 Dm7 G7 CM7 C6"
MARCH = "C6 F6 C6 G7 Am7 Dm7 G7 C6 F6 C6 D7 G7 Em7 A7 Dm7 G7 C6 F6 C6 G7 Am7 Dm7 G7 C6 F6 G7 Em7 Am7 Dm7 G7 C6 C6"
SNEAK = "Am7 Dm7 Am7 E7 Am7 F6 Dm7 E7 CM7 G7 Dm7 E7 F6 Dm7 E7 Am7 Am7 Dm7 Am7 E7 CM7 FM7 Dm7 E7 F6 G7 CM7 Am7 Dm7 E7 F6 Am7"
BOOGIE = "C6 A7 Dm7 G7 C6 A7 D7 G7 C6 C7 F6 Fm6 C6 A7 Dm7 G7 C6 A7 Dm7 G7 Em7 A7 Dm7 G7 F6 Fm6 Em7 A7 Dm7 G7 C6 C6"
TANGO = "Am7 E7 Am7 E7 Am7 Dm7 E7 Am7 Dm7 G7 CM7 FM7 Dm7 E7 Am7 E7 Am7 E7 Am7 A7 Dm7 G7 CM7 E7 FM7 E7 Am7 A7 Dm7 E7 Am7 Am7"
TRACKS = {
    6: dict(show="studio_show", tune="tune_studio", chords=FUNK, end="C6", feel="funk", lead=lambda m: S.horn(m, 0.20, 0.62), gain=0.22),
    7: dict(show="caption_show", tune="tune_caption", chords=MARCH, end="C6", feel="march", lead=lambda m: S.add(.8 * S.marimba(m, .4), .3 * S.horn(m, .16, .6)), gain=0.24),
    8: dict(show="cutin_show", tune="tune_cutin", chords=SNEAK, end="Am7", feel="sneak", lead=lambda m: S.pluck(m, .4, .62), gain=0.27),
    9: dict(show="studio_remix", tune="tune_studio_remix", chords=FUNK, end="C6", feel="funk", lead=lambda m: S.horn(m, 0.20, 0.62), gain=0.22),
    10: dict(show="edit_show", tune="tune_edit", chords=BOOGIE, end="C6", feel="boogie", lead=lambda m: S.add(.75 * S.pluck(m, .35, .8), .3 * S.marimba(m + 12, .25)), gain=0.25),
    11: dict(show="camera_show", tune="tune_camera", chords=TANGO, end="Am7", feel="tango", lead=lambda m: S.add(.8 * S.epiano(m, .45), .25 * S.horn(m, .18, .6)), gain=0.25),
}
# 방별로 다른 주제를 변주한다. 제작실 리믹스에서는 도구와 함께 밴드도 교대한다.
THEMES = {6:4, 7:3, 8:S.house_band.CUTIN_THEME, 10:S.house_band.EDIT_THEME, 11:S.house_band.CAMERA_THEME}
OPENINGS = {
    6: ("guitar", [(0,60),(1.5,64),(3,67),(4,69),(4.5,67),(6,64)]),
    7: ("horn", [(0,72),(1,72),(2,76),(3,79),(5,76),(6,72)]),
    8: ("piano", [(0,69),(3,72),(4,71),(5.5,67),(7,64)]),
    9: ("horn", [(0,64),(1.5,67),(2,69),(3,67),(4.5,72),(6,76)]),
    10: ("muted", [(0,60),(1,64),(2,67),(3,69),(4,72),(6,67)]),
    11: ("piano", [(0,69),(1,69),(2,69),(4,76),(6,72)]),
}
BASE = 74


def build(track, show=None, output=None, *, continuous=False):
    spec = TRACKS[track]
    show = show or json.loads((ROOT / f"godot/game/{spec['show']}.json").read_text())
    S.rng = np.random.default_rng(60 + track)   # 편마다 따로 만들어도 결과가 같다.
    groups = show["patterns"].split()
    step = R * 60.0 / show["bpm"] / 2.0
    bar4 = 8 * step
    spans = [(8 if g.startswith("!") else 16) * step for g in groups]
    S.tempo(show["bpm"])
    assert S.LONG == round(2 * bar4 + sum(spans))
    m = S.Mix()
    if not continuous:
        hits = {k: f() for k, f in HITS.items()} | {"relay": fx_relay(), "enter": fx_key(0, True, big=True), "press": fx_key(0, big=True), "splice": fx_snip(True), "boom": fx_slam(True), "keys": [fx_dogak(k) for k in range(6)]}
        holds = {k: f() for k, f in HOLDS.items()}
    chords = spec["chords"].split()
    table = []
    solo_table = []
    for k in range(4):   # 준비 네 박
        at = round(2 * k * step)
        m.put(at, S.block(1080 if k < 3 else 1480), 0.24, 0, 0.2)
    S.house_band.groove(m, spec['feel'], 0, step, 0, S.root(spec['end'],34), S.voice(spec['end'],55))
    inst, opening = OPENINGS[track]
    for k, pitch in opening:
        m.put(k*step, S.house_band.note(inst, pitch, round(1.4*step)), .23, -.25, .2)
        m.put(k*step, spec["lead"](pitch+12), .09, .3, .17)
    cursor = bar4
    for g, raw in enumerate(groups):
        quick = raw.startswith("!")
        half = 4 if quick else 8
        acts = S.parse(raw.lstrip("!"))
        scene = show["channels"][g] if "channels" in show else track
        room = TRACKS[scene]
        pair = chords[2 * g % len(chords)], chords[(2 * g + 1) % len(chords)]
        ask = S.melody(THEMES[scene],pair[0],len(acts),2*g,True,BASE)
        answer = S.melody(THEMES[scene],pair[1],len(acts),2*g+1,True,BASE)
        solo_table += [n-BASE for n in ask + answer]
        table += [n-BASE for n in answer]
        for part, name in enumerate(pair):
            at = cursor + part*half*step
            bar = round(cursor/bar4) if quick else round(at/bar4)
            S.house_band.groove(m,room["feel"],at,step,bar,S.root(name,34),
                                S.voice(name,55),half,S.LEVEL[min(g,13)],bool(part),steady=continuous)
            if not quick and bar%4==1:
                m.put(at,S.pad(S.voice(name,56),bar4/R),.095,-.25,.25)
        # 두 박씩 교대할 때에는 앞뒤 화음이 다르다.
        harmony = pair if quick else (pair[1], pair[1])
        S.arrangement.play(m, cursor if quick else cursor+bar4, step, room["feel"],
                           [S.voice(name, 55) for name in harmony], S.arrangement.phase(groups, g))
        if continuous:
            cursor += 2 * half * step
            continue  # 두 마디 모두 플레이어가 직접 타격음과 멜로디를 낸다.
        # 시범의 마지막 반 박: 이제 네 차례
        m.put(cursor + (half - 1) * step, S.whistle(0.12) if quick else S.bell(BASE + 12, 0.24), 0.12, 0, 0.18)
        for j, (slot, kind) in enumerate(acts):
            at = round(cursor + slot * step)
            m.put(at, hits[LIFTS[scene]] if kind == "up" else hits["press"] if scene == 7 and kind == "down" else hits["keys"][(len(table) - len(acts) + j) % 6] if scene == 7 else hits[scene], HIT_GAIN[scene], 0, 0.03 if scene == 7 else 0.05)
            if scene in (10, 11):
                pass   # 가위와 셔터만 들리게 멜로디를 얹지 않는다.
            elif scene != 6:
                m.put(at, room["lead"](ask[j]), room["gain"] * (0.6 if scene == 7 else 1.0), 0, 0.14)   # 키 소리를 덮지 않게 멜로디를 낮춘다.
            elif kind != "down":
                m.put(at, fx_blip(ask[j]), HOLD_GAIN[6], 0, 0.05)
            if kind == "down":
                dur = int(round((acts[j + 1][0] - slot) * step - 0.03 * R))
                held = fx_bleep(ask[j]) if scene == 6 else holds[scene]
                m.put(at + (0 if scene == 6 else int(0.02 * R)), fade(held[:dur], 0.01, 0.015), HOLD_GAIN[scene], 0, 0.02)
        cursor += 2 * half * step
    m.put(cursor+4*step,S.house_band.sample("splash"),.135,.33)
    for k in range(3):   # 닫는 네 박
        at = round(cursor + k * step)
        m.put(at, S.kick(), 0.36, 0, 0.05)
        for n in S.voice(spec["end"], 60 + 2 * k)[:3]:
            m.put(at, spec["lead"](n), 0.11, 0, 0.2)
    fin = round(cursor + 4 * step)
    m.put(fin, S.kick(), 0.42, 0, 0.1)
    m.put(fin, S.bass(S.root(spec["end"], 36) + 12, 0.8, 1.0), 0.34)
    m.put(fin, S.fx_cheer(1.4), 0.36, 0, 0.1)
    x = S.finish_break(m.done(), groups[-1], bar4)
    S.beat_cues(x, groups, continuous)
    x = S.limit(x * 10 ** ((S.TARGET - S.loudness(x)) / 20.0))
    S.save_track(output or track, x)
    if continuous:
        table = solo_table
    elif output is None:
        build(track, show, f"{track}_solo", continuous=True)
    tune = f"tune{output}" if output else spec["tune"]
    (S.OUT / f"{tune}.json").write_text(json.dumps(table))
    print(f"{track} {show['title']}: {len(table)}개 동작, {len(x) / R:.2f}초 ({show['bpm']} BPM)")


def save_rooms():
    """편집실과 카메라실의 효과음. 먼저 만들던 소리의 난수 순서를 바꾸지 않게 따로 둔다."""
    shared, S.rng = S.rng, np.random.default_rng(41)
    for name, make in ({"splice": lambda: fx_snip(True), "reel": fx_reel, "boom": lambda: fx_slam(True), "servo": fx_servo}
                       | {f"snip{k}": lambda k=k: fx_snip(k=k) for k in range(4)}
                       | {f"shutter{k}": lambda k=k: fx_slam(k=k) for k in range(4)}).items():
        S.save(f"{name}.wav", S.limit(make()))
    S.rng = shared


def main():
    S.OUT.mkdir(parents=True, exist_ok=True)
    S.rng = np.random.default_rng(21)
    for name, make in {"hit6": fx_button, "enter": lambda: fx_key(0, True, big=True), "key_big": lambda: fx_key(0, big=True), "hit8": fx_skull,
                       "key_note": lambda: 0.3 * S.marimba(BASE, 0.35), "skull_note": lambda: 0.3 * S.pluck(BASE, 0.35, 0.5),
                       "relay": fx_relay, "blip": fx_blip, "bleep": fx_bleep, "typing": fx_typing, "soul": fx_soul}.items():
        S.save(f"{name}.wav", S.limit(make()))
    save_rooms()
    for k in range(6):
        S.save(f"key_d{k}.wav", fx_key(k))
        S.save(f"key_u{k}.wav", np.concatenate([np.zeros(round(KEY_GAP * R)), fx_key(k, True)]))
    for name, make in {"fail_flat": fx_flat,
                       "fail_crow": lambda: level(caw(0.2, 520), 0.34), "cutin_thud": fx_thud,
                       "cutin_crow": lambda: level(caw(0.36, 470), 0.45)}.items():
        S.save(f"{name}.wav", make())
    lose = S.limit(S.jingle([(0, [67]), (.25, [66]), (.5, [65]), (.8, [60, 64])], lambda q: S.horn(q - 5, .34, .5) * .9, .7) * .42)
    S.save("doom.wav", fx_doom(lose))
    with ProcessPoolExecutor(4) as pool:   # 편마다 난수를 따로 써서 순서와 상관없이 결과가 같다.
        list(pool.map(build, TRACKS))


if __name__ == "__main__":
    main()
