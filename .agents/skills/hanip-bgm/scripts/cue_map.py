"""Print a read-only arrangement timeline for Telebeat's five regular broadcasts."""
import argparse
import json
from pathlib import Path

GAME = Path(__file__).resolve().parents[4] / "godot/game"


def cue_map(channel, mode):
    show = json.loads((GAME / "shows.json").read_text())[channel]
    if mode == "hard":
        show.update(json.loads((GAME / "editions.json").read_text())["hard"][channel])
    groups = show["solo_patterns" if mode == "solo" else "patterns"].split()
    bpm = show["bpm"]
    # Keep positions in eighth notes until final conversion, as in scripts/sound.py.
    def seconds(slot):
        return round(slot * 30 / bpm, 6)

    cursor = 8
    rows = []
    for group in groups:
        span = 4 if group.startswith("!") else 8
        offsets = [int(c) for c in group if c.isdigit()]
        if not offsets or max(offsets) >= span:
            raise ValueError(f"Invalid pattern {group}")
        # In duo mode the first half is the demonstration in the backing track.
        parts = (1,) if mode == "duo" else (0, 1)
        taps = [seconds(cursor + part * span + offset) for part in parts for offset in offsets]
        rows.append(dict(pattern=group, start_s=seconds(cursor), input_s=taps))
        cursor += 2 * span
    if cursor != 29 * 8:
        raise ValueError("Recheck the broadcast length against scripts/sound.py")
    return dict(track=show["title"], mode=mode, bpm=bpm, meter="4/4",
                duration_s=seconds(cursor + 8), frames_44100=round((cursor + 8) * 30 * 44100 / bpm),
                ending_s=seconds(cursor), last_input_s=rows[-1]["input_s"][-1],
                input_count=sum(len(row["input_s"]) for row in rows), groups=rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("channel", type=int, choices=range(5), help="0 푸딩, 1 야구, 2 찹쌀떡, 3 펭귄, 4 김밥")
    parser.add_argument("mode", choices=["solo", "duo", "hard"], default="solo", nargs="?")
    args = parser.parse_args()
    print(json.dumps(cue_map(args.channel, args.mode), ensure_ascii=False, indent=2))
