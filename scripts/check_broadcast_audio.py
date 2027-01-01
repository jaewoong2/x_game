"""정규 방송과 리믹스의 타격음 첫 접점, Vorbis 시범음, 길이, 마지막 응답 앞의 정적을 확인한다.

python3 scripts/check_broadcast_audio.py
음원 생성 도구와 같은 numpy와 ffmpeg가 필요하다. 오디오 장치의 지연은 측정하지 않는다.
"""
import json
import subprocess
from pathlib import Path

import numpy as np

import remix_sound
import sound

GAME = Path(__file__).resolve().parents[1] / "godot"
RATE = sound.R


def decode(name, channels=1):
    data = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(GAME / "sound" / name),
        "-ac", str(channels), "-ar", str(RATE), "-f", "f32le", "-",
    ])
    return np.frombuffer(data, "<f4")


def check(index, show, hits, pop, channel_id=None):
    stereo = decode(f"show{index}.ogg", 2).reshape(-1, 2)
    signal = np.diff(stereo.mean(axis=1))
    step = RATE * 30 / show["bpm"]
    offset = 8
    errors = []
    patterns = show["patterns"].split()
    for bar, group in enumerate(patterns):
        channel = show["channels"][bar] if "channels" in show else (channel_id if channel_id is not None else index)
        for slot, kind in sound.parse(group.lstrip("!")):
            # 처음 약 52ms의 파형을 대조한다. 차분으로 저음 반주의 영향을 줄인다.
            ref = np.diff((pop if kind == "up" else hits[channel])[:2300])
            center = round((offset + slot) * step)
            pad = 330
            window = signal[center-pad:center+len(ref)+pad]
            lag = int(np.argmax(np.correlate(window, ref))) - pad
            errors.append(abs(lag) * 1000 / RATE)
        offset += 8 if group.startswith("!") else 16
    last = sound.parse(patterns[-1].lstrip("!"))[-1][0]
    hit = round((offset - 4 + last) * step)
    # Vorbis 프레임 경계에서 양쪽 10ms를 제외한다.
    silent = stereo[hit-round(0.29*RATE):hit-round(0.01*RATE)]
    peak = 20 * np.log10(max(1e-10, abs(silent).max()))
    print(f"{show['short']} 시범 {len(errors)}개, 최대 차이 {max(errors):.3f}ms, 정적 피크 {peak:.1f}dBFS")
    if offset != 232 or abs(len(stereo) - 240 * step) > RATE * 0.001:
        raise ValueError(f"show{index} 길이 오류")
    check_cues(show, stereo.mean(axis=1), step, continuous=False)
    if max(errors) > 1 or peak > -70:
        raise ValueError(f"show{index} 시범음 위치 또는 마지막 정적 확인 필요")


def check_solo(index, show, hit, pop):
    name = show["short"]
    song = sound.solo_name(index) if index != "0_cherry" else index
    stereo = decode(f"show{song}.ogg", 2).reshape(-1, 2)
    signal = np.diff(stereo.mean(axis=1))
    refs = [np.diff(wave[:2300]) for wave in (hit, pop)]
    step = RATE * 30 / show["bpm"]
    offset = 8
    taps = []
    for group in show.get("solo_patterns", show["patterns"]).split():
        span = 4 if group.startswith("!") else 8
        for _ in range(2):
            for slot, kind in sound.parse(group.lstrip("!")):
                taps.append((round((offset + slot) * step), refs[kind == "up"]))
            offset += span
    table = f"{index}_solo" if index != "0_cherry" else index
    tune = json.loads((GAME / f"sound/tune{table}.json").read_text())
    if len(taps) != len(tune) or offset != 232 or abs(len(stereo)-240*step) > RATE*.001:
        raise ValueError(f"{name} 연속 방송 타수, 음높이 표 또는 길이 오류")
    # 시범이 남아 있으면 접점에 녹음된 타격음이 기준 파형과 거의 같은 세기로 검출된다.
    scale = max(abs(np.dot(signal[t:t+len(ref)], ref)) / np.dot(ref, ref)
                for t, ref in taps)
    silence = abs(stereo[taps[-1][0]-round(.29*RATE):taps[-1][0]-round(.01*RATE)]).max()
    if scale > .5 or silence > 10**(-70/20):
        raise ValueError(f"{name} 연속 방송에 시범음 또는 정적 구간의 소리가 남음")
    print(f"{name} 연속 {len(taps)}타, 시범 타격음 대비 최대 {scale:.3f}, 끝 타 직전 피크 {silence:.6f}")
    check_cues(show, stereo.mean(axis=1), step)


def check_cues(show, mono, step, continuous=True):
    """압축 후에도 접점이 제자리에 있고 쉬는 칸에는 같은 신호가 없는지 검사한다."""
    expected = {}
    handoffs = set()
    demos = set()
    pos = 8
    groups = show.get("solo_patterns", show["patterns"]) if continuous else show["patterns"]
    previous = None
    for group in groups.split():
        span = 4 if group.startswith("!") else 8
        for part in range(2):
            for slot, kind in sound.parse(group.lstrip("!")):
                at = pos+slot
                if previous is not None and (at-previous)*step > 1.501*RATE:
                    raise ValueError(f"{show['short']} {at}칸 앞 입력 간격이 1.5초를 넘음")
                previous = at
                if continuous or part:
                    expected[at] = kind
                    if not continuous and slot == 0:
                        handoffs.add(at)
                else:
                    demos.add(at)
            pos += span
    sounds = sound.cue_sounds()
    errors = []
    for slot in range(8, pos):
        if slot in demos:
            continue  # 시범의 실제 악기 소리는 check에서 따로 대조한다.
        i = round(slot*step)
        ref = sounds[expected.get(slot, "tap")]
        strength = np.dot(mono[i:i+len(ref)], ref) / np.dot(ref, ref)
        if slot not in expected:
            if abs(strength) > .5:
                raise ValueError(f"{show['short']} {slot}칸에 불필요한 접점")
            continue
        pad = round(.005*RATE)
        signal = np.diff(mono[i-pad:i+len(ref)+pad])
        lag = int(np.argmax(np.correlate(signal, np.diff(ref)))) - pad
        errors.append(abs(lag)*1000/RATE)
        if strength < .5 or errors[-1] > 1:
            raise ValueError(f"{show['short']} {slot}칸 접점 크기 또는 시각 오류")
        lead = 2 if slot == max(expected) else 1
        if slot not in handoffs and slot-lead not in expected:
            ready = sounds["ready"]
            j = round((slot-lead)*step)
            if np.dot(mono[j:j+len(ready)], ready) < .45*np.dot(ready, ready):
                raise ValueError(f"{show['short']} {slot}칸 예고음 확인 필요")
    print(f"{show['short']} 접점 {len(errors)}개, 최대 차이 {max(errors):.3f}ms")


def check_attacks(hits, pop):
    # 디코딩한 파형의 절대 피크 10%에 처음 닿는 지점. 출력 장치의 지연은 포함하지 않는다.
    times = []
    for name, x in zip(["푸딩", "야구", "찹쌀떡", "펭귄", "김밥", "떼기"], [*hits, pop], strict=True):
        peak = abs(x).max()
        if not 0 < peak < 1:
            raise ValueError(f"{name} 타격음이 무음이거나 클리핑됨")
        onset = np.flatnonzero(abs(x) >= peak * .1)[0] * 1000 / RATE
        if onset > 1:
            raise ValueError(f"{name} 타격음 앞부분 확인 필요 ({onset:.2f}ms)")
        times.append(onset)
    print(f"타격·떼기 {len(times)}개, 피크의 10%에 도달하기까지 최대 {max(times):.2f}ms")


def check_tables(shows):
    """음원과 별개로 동작 수와 120박을 검사한다. 제작실도 마지막 타격 전 정적을 확인한다."""
    tracks = [(str(i), show, table) for i, (show, table) in enumerate(zip(
        shows, json.loads((GAME / "sound/tune.json").read_text()), strict=True))]
    for index, chart, table in [(5, "remix", "remix"), (6, "studio_show", "studio"),
                                (7, "caption_show", "caption"), (8, "cutin_show", "cutin"),
                                (9, "studio_remix", "studio_remix"),
                                (10, "edit_show", "edit"), (11, "camera_show", "camera")]:
        tracks.append((str(index), json.loads((GAME / f"game/{chart}.json").read_text()),
                       json.loads((GAME / f"sound/tune_{table}.json").read_text())))
    for key, show, table in tracks:
        groups = show["patterns"].split()
        if len(groups) != 16 or any(g.startswith("!") != (i >= 12) for i, g in enumerate(groups)):
            raise ValueError(f"show{key} 120박 구성 오류")
        if sum(len(sound.parse(g.lstrip("!"))) for g in groups) != len(table):
            raise ValueError(f"show{key} 응답과 음높이 수 불일치")
        if int(key) >= 6:
            x = decode(f"show{key}.ogg", 2).reshape(-1, 2)
            step = RATE * 30 / show["bpm"]
            check_cues(show, x.mean(axis=1), step, continuous=False)
            hit = round((228 + sound.parse(groups[-1][1:])[-1][0]) * step)
            silence = abs(x[hit-round(.29*RATE):hit-round(.01*RATE)]).max()
            if len(x) != round(240 * step) or silence > 10**(-70/20):
                raise ValueError(f"show{key} 제작실 길이 또는 마지막 정적 오류")
            print(f"{show['short']} {len(table)}타, {len(x)}프레임, 끝 타 직전 피크 {silence:.6f}")


def main():
    shows = json.loads((GAME / "game/shows.json").read_text())
    hits = [decode(f"hit{i}.wav") for i in range(len(shows))]
    pop = decode("pop.wav")
    check_tables(shows)
    check_attacks(hits, pop)
    check_solo("0_cherry", dict(shows[0]["cherry"], short="체리"), hits[0], pop)
    for index, show in enumerate(shows):
        check_solo(index, show, hits[index], pop)
        check(index, show, hits, pop)
    # 리믹스는 독자적인 타격음 난수를 쓴다. 생성기와 같은 순서로 기준 파형을 얻는다.
    sound.rng = np.random.default_rng(21)
    remix_sound.fx_zap()
    check(5, remix_sound.REMIX, [fn() for fn in sound.HITS], sound.fx_pop())


if __name__ == "__main__":
    main()
