"""작가용 경로 검사. 활성 판본에서 미션별로 단서 연결이 가능한 첫 경로를 찾는다."""
from collections import defaultdict, deque

from .content import collect, sources_by_scene
from .grading import available


def proof_routes(case, limit=5000):
    pending = {m["id"] for m in case["missions"] if m["slots"]}
    found = {}
    rows, edges = sources_by_scene(case), defaultdict(list)
    for edge in case["choices"]:
        edges[edge["from"]].append(edge["to"])
    # 이후 획득 여부에 영향을 주는 출처와 방문 기록만 분기 상태로 유지한다.
    relevant = {(c["sourceType"], c["source"]) for c in case["clues"]}
    relevant.update(("scenes", m["scene"]) for m in case["missions"])
    queue = deque([(case["start"], frozenset(), frozenset(), 0)])
    seen = set()
    clues = {c["id"]: c for c in case["clues"]}
    while queue and pending:
        if len(seen) >= limit:
            return found, pending, False
        scene, previous, inventory, depth = queue.popleft()
        sources = set(previous)
        held = {key: clues[key] for key in inventory}
        collect(scene, rows[scene], sources, held)
        state = scene, frozenset(sources & relevant), frozenset(held)
        if state in seen:
            continue
        seen.add(state)
        visited = {key for kind, key in sources if kind == "scenes"}
        for mission in available(case, visited, held, found):
            found[mission["id"]] = depth
            pending.remove(mission["id"])
        if pending and len(queue) + len(edges[scene]) > limit * 2:
            return found, pending, False
        for target in edges[scene]:
            queue.append((target, state[1], state[2], depth + 1))
    return found, pending, True
