"""푸딩 전후 비교와 방송별 피날레 청음용. uv run --with numpy --with soundfile python scripts/preview_finale.py"""
import json
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
import soundfile as sf

import sound as S

SOUND = S.ROOT / "godot/sound"
OUT = S.ROOT / "docs/hanip/godot"


def strikes(patterns, tune):
    """두 예시 모두 같은 12타를 정시에 친다. 실제 게임에서는 플레이어가 직접 채운다."""
    taps = []
    for bar, group in enumerate(patterns):
        acts = S.parse(group[1:])
        for half in (0, 4):
            for j, (slot, kind) in enumerate(acts):
                assert kind == 'tap'
                taps.append((bar*8 + half + slot, j == len(acts)-1))
    fx = np.zeros((round(5*S.BAR), 2))
    sounds = {}
    for name in ("hit0", "tune0", "shine", "finish"):
        sounds[name], rate = sf.read(SOUND / f"{name}.wav")
        assert rate == S.R

    for (slot, end), pitch in zip(taps, tune[-len(taps):], strict=True):
        i = round(slot*S.STEP)

        def put(name, db=0, speed=1):
            y = sounds[name]
            if speed != 1:
                y = np.interp(np.arange(0, len(y), speed), np.arange(len(y)), y)
            fx[i:i+len(y)] += y[:, None] * 10**(db/20)

        last = slot == taps[-1][0]
        put("hit0", 3 if last else 0)
        put("tune0", 0, 2**(pitch/12))
        put("shine", 0 if end else -5, 2**(pitch/12))
        if last:
            put("finish")
    return fx


def main():
    show = json.loads((S.ROOT / "godot/game/shows.json").read_text())[0]
    patterns = show["solo_patterns"].split()
    assert patterns[-4:] == ["!2", "!02", "!02", "!2"]
    S.tempo(show["bpm"])
    S.rng = np.random.default_rng(21)
    base, tune = S.build(0, patterns, None, None, None, continuous=True, dynamics=False)
    S.beat_cues(base, patterns)
    assert tune == json.loads((SOUND / "tune0_solo.json").read_text())
    start = len(base) - round(5*S.BAR)
    gain = 1.
    for _ in range(3):
        gain *= 10**((S.TARGET-S.loudness(S.limit(base*gain)))/20)
    # 기존 편곡은 임시 폴더에만 만들고, 새 편곡은 게임에 들어간 파일을 직접 비교한다.
    with TemporaryDirectory() as folder:
        S.OUT = Path(folder)
        S.save_track("0_solo", S.limit(base*gain))
        compare(S.OUT / "show0_solo.ogg", SOUND / "show0_solo.ogg", start, strikes(patterns[-4:], tune))


def compare(before, after, start, fx):
    clips = []
    for path in (before, after):
        bgm, rate = sf.read(path)
        assert rate == S.R and bgm.shape == (S.LONG, 2)
        hit = start + round(30*S.STEP)
        peak = abs(bgm[hit-round(.29*S.R):hit-round(.01*S.R)]).max()
        assert peak < 10**(-70/20)
        clip = bgm[start:] + fx
        clip[:128] *= np.linspace(0, 1, 128)[:, None]
        print(path.name, len(bgm), 'frames, pre-hit peak', peak, 'mix', S.loudness(clip), 'LUFS')
        clips.append(clip)
    gap = np.zeros((12*S.R-len(fx), 2))
    ab = np.vstack((clips[0], gap, clips[1]))
    S.OUT = OUT
    S.save("pudding-finale-ab.mp3", S.limit(ab * .8), "-b:a", "224k")


def sampler(name, tracks):
    """반주만 12초 간격으로 들려준다. 성공 효과음과 판정음은 넣지 않는다."""
    audio = np.zeros((len(tracks)*12*S.R, 2), dtype=np.float32)
    for i, (track, end) in enumerate(tracks):
        with sf.SoundFile(SOUND / f"{track}.ogg") as source:
            assert source.samplerate == S.R and source.channels == 2
            stop = round(end*S.R) if end else len(source)
            source.seek(stop - 11*S.R)
            clip = source.read(11*S.R, dtype="float32")
        clip[:2205] *= np.linspace(0, 1, 2205)[:, None]
        clip[-8820:] *= np.linspace(1, 0, 8820)[:, None]
        start = i*12*S.R
        audio[start:start+len(clip)] = clip
    S.OUT = OUT
    S.save(f"finale-{name}.mp3", audio, "-b:a", "192k")


def highlights():
    sampler("shows", [(f"show{S.solo_name(i)}", None) for i in range(1, 6)])
    sampler("studio", [(f"show{i}_solo", None) for i in (6, 7, 8, 10, 11, 9)] +
            [("show"+i, None) for i in ("0_cherry", "_wake", "_dub", "_boss")])
    charts = json.loads((SOUND / "arcade/charts.json").read_text())
    for key in ("bird", "backrooms"):
        charts[key] = json.loads((SOUND / f"arcade/{key}.json").read_text())
    # 오락실은 게임이 끝난 뒤의 잔향을 제외한다. 말랑이는 반복곡 중간의 변주다.
    sampler("arcade", [("arcade/"+key, (charts[key]["ending"]+650)/1000)
            for key in ("wax", "keys", "burger", "backrooms", "bird", "remix")] +
            [("arcade/toy", 14*240/charts["toy"]["bpm"])])


def beat_preview():
    """정규, 리믹스, 제작실 순서로 10~11구간을 각 10초 칸에 배치한다."""
    game = S.ROOT / "godot/game"
    charts = json.loads((game / "shows.json").read_text())
    for name in ("remix", "studio_show", "caption_show", "cutin_show", "studio_remix", "edit_show", "camera_show"):
        charts.append(json.loads((game / f"{name}.json").read_text()))
    audio = np.zeros((len(charts)*10*S.R, 2), dtype=np.float32)
    for i, chart in enumerate(charts):
        beat = S.R * 60 / chart["bpm"]
        # 직전 타의 꼬리와 첫 준비음 사이에서 시작해 다음 구간 준비음 전에 끝낸다.
        first = 4 + 9*8
        with sf.SoundFile(SOUND / f"show{S.solo_name(i)}.ogg") as source:
            assert source.samplerate == S.R and source.channels == 2
            source.seek(round((first-.8)*beat))
            clip = source.read(round(16.25*beat), dtype="float32")
        clip[:2205] *= np.linspace(0, 1, 2205)[:, None]
        clip[-6615:] *= np.linspace(1, 0, 6615)[:, None]
        start = i*10*S.R
        audio[start:start+len(clip)] = clip
    S.OUT = OUT
    S.save("beat-preview.mp3", audio, "-b:a", "192k")


if __name__ == "__main__":
    main()
    highlights()
    beat_preview()
