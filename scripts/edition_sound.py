"""추가 편성만 별도 폴더에 렌더링한다. 정규 음원은 그대로 둔다."""
import json
import sys
import numpy as np
import sound as S
import remix_sound
import studio_sound

GAME = S.ROOT / "godot/game"


def read(name):
    return json.loads((GAME / f"{name}.json").read_text())


def render(track, name, show):
    S.rng = np.random.default_rng(300 + track)
    if track < 5:
        S.tempo(show["bpm"])
        samples, table = S.build(track, show["patterns"].split(), None, None, None, continuous=True)
        S.beat_cues(samples, show["patterns"].split())
        gain = 10 ** ((S.TARGET - S.loudness(samples)) / 20)
        S.save_track(name, S.limit(samples * gain))
        (S.OUT / f"tune{name}.json").write_text(json.dumps(table))
    elif track == 5:
        remix_sound.build_remix(S.limit(remix_sound.fx_zap()), show, name, continuous=True)
    else:
        studio_sound.build(track, show, name, continuous=True)
    print(name, show["bpm"], "BPM", flush=True)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("출력 폴더를 지정하세요")
    S.OUT.mkdir(exist_ok=True, parents=True)
    editions = read("editions")
    originals = read("shows") + [read("remix")] + [read(room["show"]) for room in studio_sound.TRACKS.values()]
    for i, original in enumerate(originals):
        render(i, f"_hard{i}", original | editions["hard"][i])
    for show in editions["specials"]:
        name = "_" + show["id"]
        render(show["track"], name, show)
        render(show["track"], name + "_hard", show | {"patterns": show["hard"]})
    S.renew_songs()
