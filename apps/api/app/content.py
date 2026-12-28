"""Studio v2 manuscript validation and run-specific public views.

The manuscript is private. A choice is a navigation edge in this starter.
Only author-approved text fields are projected; mission grading is separate.
"""
from __future__ import annotations

import re
from collections import defaultdict, deque
from graphlib import CycleError, TopologicalSorter


class CaseError(ValueError):
    """An authoring error that must stop publication."""


# Mirror studio/model.js defaults. A new Studio type must opt into validation
# AND public projection separately.
_FIELDS = {
    "modules": "id title enabled",
    "scenes": "id module title body kind",
    "choices": "id module from to label action order",
    "people": "id module name handle role voice knows secret",
    "posts": "id module author writer scene parent time body",
    "dms": "id module person scene question reply needs fallback summary",
    "clues": "id module title scene sourceType source origin fact limit",
    "missions": "id module title scene kind question slots answer hints success retry requires",
}
_REQUIRED = {
    "modules": "title",
    "scenes": "title",
    "choices": "label",
    "people": "name",
    "posts": "body",
    "dms": "question reply",
    "clues": "title fact",
    "missions": "title question answer",
}
_ACTIONS = set(("ask check_comparison confirm_conclusion enter_side exit_side navigate "
                "open_comparison open_record preview_replay revise send_request submit_summary").split())


def _check(ok: bool, field: str, message: str = "형식을 확인해 주세요.") -> None:
    if not ok:
        raise CaseError(f"{field} · {message}")


def _text(value: object) -> bool:
    return (isinstance(value, str) and len(value) <= 30_000
            and not re.search(r"[\x00\ud800-\udfff]", value))


def _id(value: object) -> bool:
    return bool(isinstance(value, str) and value not in {"constructor", "prototype"}
                and re.fullmatch(r"[a-z][a-z0-9_-]{0,63}", value))


def _items(value: object) -> bool:
    return isinstance(value, list) and len(value) <= 3_000


def _validate_field(field: str, value: object, path: str) -> None:
    if field == "enabled":
        _check(type(value) is bool, path)
    elif field == "order":
        _check(type(value) is int and 0 <= value <= 2_147_483_647, path)
    elif field in {"needs", "requires", "hints"}:
        valid = _text if field == "hints" else _id
        _check(_items(value) and all(valid(x) for x in value), path)
    elif field == "slots":
        _check(_items(value), path)
        for slot in value:
            _check(isinstance(slot, dict) and set(slot) == {"label", "options"}, path)
            _check(_text(slot["label"]) and slot["label"].strip(), path, "근거 칸에 이름이 필요합니다.")
            opts = slot["options"]
            _check(_items(opts) and opts and all(_id(x) for x in opts), path, "근거 후보가 필요합니다.")
    elif field in {"id", "origin", "module"}:
        _check(_id(value), path, "식별자를 확인해 주세요.")
    else:
        _check(_text(value), path)


def _shape(payload: dict) -> dict:
    _check(isinstance(payload, dict)
           and set(payload) == {"id", "title", "description", "start", *_FIELDS},
           "사건 원고", "Studio v2의 ‘사건 원고’ 파일을 사용해 주세요.")
    _check(_id(payload["id"]) and _id(payload["start"]), "id / start")
    _check(_text(payload["title"]) and payload["title"].strip(), "title")
    _check(_text(payload["description"]), "description")
    index = {}
    for kind, fields in _FIELDS.items():
        _check(_items(payload[kind]), kind)
        index[kind] = {}
        for pos, row in enumerate(payload[kind]):
            _check(isinstance(row, dict), f"{kind}[{pos}]")
            if kind == "posts":  # Early Studio copies predate the private writer field.
                row = {"writer": "", **row}
            _check(set(row) == set(fields.split()), f"{kind}[{pos}]", "필수/추가 항목을 확인해 주세요.")
            key = row["id"]
            _check(_id(key), f"{kind}[{pos}].id")
            path = f"{kind}.{key}"
            _check(key not in index[kind], path, "같은 종류에서 식별자가 중복됩니다.")
            for field, value in row.items():
                _validate_field(field, value, f"{path}.{field}")
            _check(all(row[k].strip() for k in _REQUIRED[kind].split()), path, "필수 문구가 비어 있습니다.")
            index[kind][key] = row
    _check(index["modules"].get("core", {}).get("enabled"), "modules.core", "기본 진행이 필요합니다.")
    return index


def _references(kind: str, row: dict):
    if "scene" in row:
        yield "scenes", row["scene"]
    if kind == "choices":
        yield "scenes", row["from"]
        yield "scenes", row["to"]
    elif kind == "posts":
        yield "people", row["author"]
        if row["writer"]:
            yield "people", row["writer"]
        if row["parent"]:
            yield "posts", row["parent"]
    elif kind == "dms":
        yield "people", row["person"]
        for clue in row["needs"]:
            yield "clues", clue
    elif kind == "clues":
        yield row["sourceType"], row["source"]
    elif kind == "missions":
        yield "scenes", row["success"]
        yield "scenes", row["retry"]
        for other in row["requires"]:
            yield "missions", other


def _validate_links(index: dict, start: str) -> None:
    first = index["scenes"].get(start)
    _check(first and first["module"] == "core" and first["kind"] == "normal", "start",
           "기본 진행의 일반 장면을 시작점으로 지정하세요.")
    orders = set()
    for kind, rows in index.items():
        if kind == "modules":
            continue
        for key, row in rows.items():
            path = f"{kind}.{key}"
            module = row["module"]
            _check(module in index["modules"], path, f"모듈 {module} 없음")
            if kind == "clues":
                _check(row["sourceType"] in {"posts", "scenes", "dms"}, path + ".sourceType")
            for target, ref in _references(kind, row):
                dest = index[target].get(ref)
                _check(dest, path, f"{target}.{ref} 연결을 찾을 수 없습니다.")
                _check(dest["module"] in {"core", module}, path, f"{ref} 연결은 모듈을 끄면 끊깁니다.")
            if kind == "scenes":
                _check(row["kind"] in {"normal", "ending"}, path + ".kind")
            elif kind == "people":
                _check(re.fullmatch(r"@\S+", row["handle"]), path + ".handle")
            elif kind == "choices":
                _check(row["action"] in _ACTIONS, path + ".action")
                ending = index["scenes"][row["from"]]["kind"] == "ending"
                _check(ending == (row["action"] == "preview_replay"), path, "결말의 다시 보기 설정 오류")
                pos = row["from"], row["order"]
                _check(pos not in orders, path, "같은 장면에서 선택지 표시 순서가 겹칩니다.")
                orders.add(pos)
            elif kind == "missions":
                _check(row["kind"] in {"main", "side"}, path + ".kind")
                for slot in row["slots"]:
                    _check(all(c in index["clues"] for c in slot["options"]), path, "근거 연결이 없습니다.")
                    _check(any(index["clues"][c]["module"] in {"core", module}
                               for c in slot["options"]), path, "모듈을 끄면 빈 근거 칸이 생깁니다.")
                _check(_independent(row["slots"], index["clues"], module), path,
                       "기본 진행과 이 미션의 소속 모듈만으로 모든 근거 칸을 서로 다른 원출처로 채울 수 없습니다.")
    for name, deps in {
        "posts.parent": {i: [r["parent"]] if r["parent"] else [] for i, r in index["posts"].items()},
        "missions.requires": {i: r["requires"] for i, r in index["missions"].items()},
        "dms.needs": {i: index["dms"][r["source"]]["needs"]
                      for i, r in index["clues"].items() if r["sourceType"] == "dms"},
    }.items():
        try:
            tuple(TopologicalSorter(deps).static_order())
        except CycleError as exc:
            raise CaseError(f"{name} · 선행 조건이 순환합니다. {exc.args[1]}") from exc


def _independent(slots: list, clues: dict, module: str) -> bool:
    """Match distinct origins with only the modules guaranteed to accompany this mission."""
    # Other modules can only add alternatives. Checking this minimum covers every toggle combination.
    guaranteed = {"core", module}
    candidates = [{clues[c]["origin"] for c in s["options"] if clues[c]["module"] in guaranteed}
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


def _walk(start: set, edges: dict) -> set:
    reached = set(start)
    queue = deque(start)
    while queue:
        for target in edges[queue.popleft()]:
            if target not in reached:
                reached.add(target)
                queue.append(target)
    return reached


def _routes(case: dict, core: bool) -> None:
    scenes = {s["id"]: s for s in case["scenes"] if not core or s["module"] == "core"}
    endings = {i for i, s in scenes.items() if s["kind"] == "ending"}
    _check(endings, "scenes", "기본 진행에 결말이 필요합니다.")
    forward, backward = defaultdict(list), defaultdict(list)
    for row in case["choices"]:
        if not core or row["module"] == "core":
            forward[row["from"]].append(row["to"])
            backward[row["to"]].append(row["from"])
    missing = scenes.keys() - _walk({case["start"]}, forward)
    trapped = scenes.keys() - _walk(endings, backward)
    scope = "기본 진행" if core else "활성 모듈"
    _check(not missing, scope, f"시작점에서 도달할 수 없는 장면 {sorted(missing)}")
    _check(not trapped, scope, f"결말로 갈 수 없는 장면 {sorted(trapped)}")


def load_case(payload: dict) -> dict:
    """Validate a private Studio v2 export and return its playable subset."""
    index = _shape(payload)
    _validate_links(index, payload["start"])
    enabled = {key for key, row in index["modules"].items() if row["enabled"]}
    case = {**payload, **{kind: [r for r in rows.values() if r.get("module", r["id"]) in enabled]
                         for kind, rows in index.items()}}
    # End-of-preview shortcuts belong to Studio. A restart always starts a new run.
    case["choices"] = [r for r in case["choices"] if r["action"] != "preview_replay"]
    available = {r["id"]: r for r in case["clues"]}
    missions = []
    for mission in case["missions"]:
        slots = [{**s, "options": [c for c in s["options"] if c in available]} for s in mission["slots"]]
        missions.append({**mission, "slots": slots})
    case["missions"] = missions
    _routes(case, core=True)
    _routes(case, core=False)
    return case


def _notebook(case: dict, history: list[str]) -> dict:
    """Replay access in order. A later attachment never unlocks a skipped DM retroactively."""
    source_seen = set()
    held = {}
    by_scene = defaultdict(list)
    for kind in ("posts", "dms", "clues"):
        for row in case[kind]:
            by_scene[row["scene"]].append((kind, row))
    for scene in history:
        source_seen.add(("scenes", scene))
        # Resolve dependencies within this scene, even when authored in reverse order.
        changed = True
        while changed:
            changed = False
            for kind, row in by_scene[scene]:
                key = row["id"]
                if kind == "clues":
                    if key not in held and (row["sourceType"], row["source"]) in source_seen:
                        held[key] = row
                        changed = True
                elif (kind, key) not in source_seen:
                    if kind == "posts" or all(c in held for c in row["needs"]):
                        source_seen.add((kind, key))
                        changed = True
    return held


def _pick(row: dict, fields: str) -> dict:
    return {k: row[k] for k in fields.split()}


def project_state(case: dict, scene_id: str, visited: list[str]) -> dict:
    """Return only the current scene and the run's acquired notes. No author DTO passthrough."""
    scene = next((s for s in case["scenes"] if s["id"] == scene_id), None)
    _check(scene, "scene_id", "활성 장면을 찾을 수 없습니다.")
    people = {p["id"]: p for p in case["people"]}
    history = visited if visited and visited[-1] == scene_id else [*visited, scene_id]
    notes = _notebook(case, history)
    choices = sorted((c for c in case["choices"] if c["from"] == scene_id), key=lambda c: c["order"])
    messages = []
    for dm in case["dms"]:
        if dm["scene"] != scene_id:
            continue
        allowed = all(c in notes for c in dm["needs"])
        reply = dm["reply"] if allowed else dm["fallback"] or "먼저 필요한 자료를 확인해 주세요."
        messages.append({**_pick(dm, "id question"), "name": people[dm["person"]]["name"], "reply": reply})
    return {
        "scene": _pick(scene, "id title body kind"),
        "choices": [_pick(c, "id label") for c in choices],
        "posts": [{**_pick(p, "id time body parent"), **_pick(people[p["author"]], "name handle")}
                  for p in case["posts"] if p["scene"] == scene_id],
        "dms": messages,
        "missions": [_pick(m, "id title question hints") for m in case["missions"] if m["scene"] == scene_id],
        "notes": [_pick(n, "id title fact limit") for n in notes.values()],
    }
