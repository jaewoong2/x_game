"""근거 연결은 이야기 선택과 독립적이다. 정답 문장과 원출처는 공개하지 않는다."""
from collections import deque


def independent(slots: list, clues: dict, module: str | None = None) -> bool:
    """원고 검사 때는 필수 모듈만, 플레이 때는 실제 획득하거나 제출한 단서만 사용한다."""
    guaranteed = {"core", module}
    candidates = [{clues[c]["origin"] for c in s["options"]
                   if c in clues and (module is None or clues[c]["module"] in guaranteed)}
                  for s in slots]
    occupied, selected = {}, {}
    for pos in range(len(slots)):
        pending = deque([pos])
        parents = {}
        while pending:
            slot = pending.popleft()
            for origin in candidates[slot]:
                if origin in parents:
                    continue
                parents[origin] = slot
                if origin in occupied:
                    pending.append(occupied[origin])
                    continue
                while origin is not None:
                    idx = parents[origin]
                    occupied[origin] = idx
                    origin, selected[idx] = selected.get(idx), origin
                break
            else:
                continue
            break
        else:
            return False
    return True


def matches(mission, held):
    """한 칸마다 서로 다른 관찰을 배정한다. 제출 순서에는 의미가 없다."""
    return bool(mission["slots"]) and independent(mission["slots"], held)


def available(case, history, held, proofs):
    visited = set(history)
    return [m for m in case["missions"] if m["scene"] in visited
            and m["id"] not in proofs and matches(m, held)]
