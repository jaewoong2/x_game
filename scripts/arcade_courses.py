"""Build the small, validated stage pools for the Godot arcade. Run after editing the base charts."""
import json
import random
from collections import deque
from itertools import combinations
from pathlib import Path

import arcade_sound as music
from bird_sound import TONES

ROOT = Path(__file__).resolve().parents[1] / "godot/sound/arcade"
# North, east, south, west in maze_judge.gd order. Each cell is a complex coordinate.
DIRS = (-1j, 1, 1j, -1)
BUDGETS = ((14, 21, 25), (15, 24, 27), (17, 25, 30))


def distances(cells, goal):
    costs = {goal: 0}
    todo = deque([goal])
    while todo:
        here = todo.popleft()
        for d in DIRS:
            if here+d in cells and here+d not in costs:
                costs[here+d] = costs[here]+1
                todo.append(here+d)
    return costs


def trace(start, goal, costs):
    # Same tie break as the in-game footprints and automatic demonstration.
    path = [start]
    while path[-1] != goal:
        p = path[-1]
        path.append(next(p+d for d in DIRS if costs.get(p+d, 999) < costs[p]))
    return path


def actions(path):
    facing = path[1]-path[0]
    moves = ''
    for a, b in zip(path, path[1:]):
        d = b-a
        moves += ('', 'R', 'RR', 'L')[(DIRS.index(d)-DIRS.index(facing)) % 4]+'F'
        facing = d
    return moves


def floors(rng, level, floor):
    w, h = 9+2*floor, 7+2*floor
    rooms = [complex(x, y) for y in range(1, h, 2) for x in range(1, w, 2)]
    walls = [(a, a+d, a+d*2) for a in rooms for d in (1, 1j) if a+d*2 in rooms]
    # Coprime lengths let the game rotate every floor without repeating a triple.
    size = (17, 19, 23)[floor]
    pool = {}
    for _ in range(30000):
        # Grow a connected maze, then open loops so the detour can rejoin the main path.
        rng.shuffle(walls)
        cells = set(rooms)
        regions = {p: {p} for p in rooms}
        spare = []
        for a, gap, b in walls:
            if regions[a] is regions[b]:
                spare.append(gap)
                continue
            cells.add(gap)
            both = regions[a] | regions[b]
            for p in both:
                regions[p] = both
        cells.update(spare[:floor+level])
        ends = [p for p in rooms if sum(p+d in cells for d in DIRS) == 1]
        if len(ends) < 2:
            continue
        start, exit_at = rng.sample(ends, 2)
        costs = distances(cells, exit_at)
        fast = trace(start, exit_at, costs)
        direct = actions(fast)
        limit = BUDGETS[level][floor]
        if direct in pool or not limit-(8 if floor else 1) <= len(direct) <= limit-2*bool(floor):
            continue
        if floor == 0:
            tape = fast[len(fast)//2]
        else:
            # A real fork with two cells of warning, not a dead end requiring a U-turn.
            for tape in rng.sample(rooms, len(rooms)):
                if tape in fast:
                    continue
                via = trace(start, tape, distances(cells, tape))[:-1]+trace(tape, exit_at, costs)
                if len(set(via)) != len(via) or exit_at in via[:-1]:
                    continue
                fork = next(i-1 for i, pair in enumerate(zip(fast, via)) if pair[0] != pair[1])
                if fork < 2 or via[fork]-via[fork-1] != via[fork-1]-via[fork-2]:
                    continue
                if limit-1 <= len(actions(via)) <= limit and len(actions(via)) > len(direct):
                    break
            else:
                continue
        marks = {start: 'S', tape: 'T', exit_at: 'E'}
        pool[direct] = [''.join(marks.get(p, '.' if p in cells else '#')
                                for p in (complex(x, y) for x in range(w))) for y in range(h)]
        if len(pool) == size:
            break
    assert len(pool) == size, (level, floor, len(pool))
    return list(pool.values())


def wax(level, g):
    # Half-beat offsets. A hold occupies four slots and needs two more to release.
    if g == 0:
        return ['0 4 8 12']
    count = ((4, 4, 5, 5), (4, 5, 6, 7), (5, 6, 7, 9))[level][g//3]
    holds = g in ((4, 8), (4, 7, 9), (3, 5, 8, 10))[level]
    if holds:
        count = min(7, count)
    step = 1 if (level == 2 and g >= 3) or (level == 1 and g >= 8) else 2
    grid = 1 if count == 4 and not holds else step
    patterns = []
    for hold in (range(0, 7, 2) if holds else [None]):
        slots = [i for i in range(step, 12, grid) if hold is None or not hold <= i < hold+6]
        fixed = {0, 12} if hold is None else {0, hold, 12}
        for middle in combinations(slots, count-len(fixed)-int(holds)):
            line = sorted(fixed.union(middle))
            if any(not step <= b-a-4*(a == hold) <= 5 for a, b in zip(line, line[1:])):
                continue
            if any(i+3 in line and i+2 in line and i+1 in line for i in line):
                continue
            patterns.append(' '.join(str(i)+('h' if i == hold else '') for i in line))
    return patterns


def burger(level, g, span):
    if g == 0:
        return ['4 8 12']
    count = ((3, 4, 6, 7), (3, 4, 7, 11), (4, 5, 8, 13))[level][0 if g < 3 else 1 if g < 6 else 2 if g < 11 else 3]
    traps = int(g >= (6, 4, 3)[level])+int(level == 2 and g >= 7)
    end = span-4
    patterns = {}
    step = 1 if level == 2 and 6 <= g < 11 else 2
    for middle in combinations(range(2+step, end, step), count-2):
        line = (2, *middle, end)
        if min(b-a for a, b in zip(line, line[1:])) < 2:
            continue
        for skip in combinations(middle, traps):
            if len(skip) == 2 and skip[1]-skip[0] < 6:
                continue
            taps = tuple(i for i in line if i not in skip)
            if any(b-a > 6 for a, b in zip(taps, taps[1:])):
                continue
            patterns[taps] = ' '.join(str(i)+('x' if i in skip else '') for i in line)
    return list(patterns.values())


def bird(rng, level, g):
    # Each phrase returns to the middle so any pair of phrases can be joined.
    count = (8 if g == 0 else 4 if g == 11 else 10 if level == 2 and g == 14 else
             ((4, 4, 6, 6), (4, 6, 8, 10), (6, 8, 10, 12))[level][0 if g < 4 else 1 if g < 7 else 2 if g < 12 else 3])
    patterns = {}
    for _ in range(300):
        if g == 0:
            times = range(0, 32, 4)
        elif count == 4:
            times = [0, 4, 8, 12]
        elif count == 6:
            times = sorted([0, *rng.sample(range(2, 16, 2), 5)])
        elif count == 8 and g < 7:
            times = range(0, 16, 2)
        else:
            times = sorted([0, *rng.sample(range(1, 15), count-1)])
            if any(all(t+j in times for j in range(5 if count == 12 else 4)) for t in times):
                continue
        # 다음 구간 첫 화살표까지 포함한다. 고난도에서도 네 구간마다 두 박을 확보한다.
        longest = max(b-a for a, b in zip(times, [*times[1:], 16 if g else 32]))
        if longest > 6 or (g in (7, 11, 14) and longest < 4):
            continue
        height = 2
        line = []
        for i, t in enumerate(times):
            delta = rng.choice((-1, 1))
            if abs(height+delta-2) > min(1+int(level > 0), count-i-1):
                delta = -delta
            height += delta
            line.append(str(t)+('u' if delta > 0 else 'd'))
        assert height == 2
        patterns[' '.join(line)] = True
        if len(patterns) == 24:
            break
    return list(patterns)


def make():
    rng = random.Random(406)
    charts = json.loads((ROOT/'charts.json').read_text())
    spans = [(end-start)//250 for start, end in charts['burger']['groups']]
    data = {'tones': TONES, 'wax': [], 'burger': [], 'bird': [], 'backrooms': []}
    for key, chords, low in [('wax', music.WAX_CHORDS, 69), ('burger', music.BURGER_CHORDS, 65)]:
        data[key+'_pitches'] = [music.S.voice(name, low)+music.S.voice(name, low+12) for name in chords]
    for level in range(3):
        data['backrooms'].append([floors(rng, level, g) for g in range(3)])
        for key, groups in [('wax', [wax(level, g) for g in range(12)]),
                            ('burger', [burger(level, g, span) for g, span in enumerate(spans)]),
                            ('bird', [bird(rng, level, g) for g in range(16)])]:
            print(key, level, [len(pool) for pool in groups])
            assert all(groups) and len(groups[1]) > 1 and max(map(len, groups)) >= 6
            data[key].append([rng.sample(pool, min(len(pool), 24)) for pool in groups])
    music.OUT.mkdir(parents=True, exist_ok=True)
    (music.OUT/'courses.json').write_text(json.dumps(data, separators=(',', ':'))+'\n')


if __name__ == '__main__':
    make()
