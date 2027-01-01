"""추가 편성의 반주 길이, 음높이 개수, 마지막 한 타 앞의 정적과 리믹스 시범음 제거 여부을 확인한다."""
import json
import numpy as np
import soundfile as sf
from check_broadcast_audio import check_cues
from edition_sound import S, read, remix_sound, studio_sound


def check(name, chart, track):
    path = S.ROOT / "godot/sound"
    samples, rate = sf.read(path / f"show{name}.ogg")
    table = json.loads((path / f"tune{name}.json").read_text())
    assert rate == S.R and samples.shape[1] == 2
    assert np.isfinite(samples).all() and abs(samples).max() > .1
    step = rate * 30 / chart["bpm"]
    offset = 8
    count = 0
    levels = []
    if track == 5:
        S.rng = np.random.default_rng(300 + track)
        remix_sound.fx_zap()
        hits = [fn() for fn in S.HITS]
        pop = S.fx_pop()
        signal = np.diff(samples.mean(axis=1))
    for i, raw in enumerate(chart["patterns"].split()):
        half = 4 if raw.startswith("!") else 8
        last = -1
        for slot, kind in S.parse(raw.lstrip("!")):
            assert last < slot < half, (name, i, raw)
            last = slot
            count += 2
            if track == 5:
                ref = np.diff((pop if kind == "up" else hits[chart["channels"][i]])[:2300])
                t = round((offset+slot)*step)
                levels.append(abs(np.dot(signal[t:t+len(ref)], ref)) / np.dot(ref, ref))
        offset += half*2
    check_cues(dict(short=name, patterns=chart["patterns"]), samples.mean(axis=1), step)
    assert count == len(table), name
    assert len(samples) == round((offset+8)*step), name
    t = round((offset-half+last)*step)
    assert abs(samples[t-round(rate*.29):t-round(rate*.01)]).max() < 10**(-70/20), name
    assert max(levels, default=0) < .5, (name, max(levels, default=0))
    print(name, count, "타", len(samples), "프레임", f"시범 타격음 대비 최대 {max(levels):.3f}" if levels else "")


if __name__ == "__main__":
    data = read("editions")
    originals = read("shows") + [read("remix")] + [read(room["show"]) for room in studio_sound.TRACKS.values()]
    check("5_solo", originals[5], 5)
    for i, original in enumerate(originals):
        check(f"_hard{i}", original | data["hard"][i], i)
    for i in studio_sound.TRACKS:
        check(f"{i}_solo", originals[i], i)
    for show in data["specials"]:
        check("_"+show["id"], show, show["track"])
        check("_"+show["id"]+"_hard", show | {"patterns":show["hard"]}, show["track"])
