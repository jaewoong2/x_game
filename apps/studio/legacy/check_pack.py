#!/usr/bin/env python3
"""DEADFEED · casepack-1 장면 연결 검사. Python 3.9 이상, 표준 라이브러리 전용."""
import argparse
import csv
import io
import itertools
import json
import re
import sys
from collections import defaultdict
from graphlib import CycleError, TopologicalSorter
from pathlib import Path


FILES = {"scenes": "scenes.csv", "choices": "choices.csv", "modules": "modules.csv"}
HEADERS = {
    "scenes": "scene_id module_id title is_terminal legacy_page",
    "modules": "module_id kind requires default_enabled",
    "choices": ("choice_id scene_id label_line_id label_ko action_kind target_scene_id "
                "module_id sort_key legacy_page legacy_target_page"),
}
ACTIONS = set(("ask check_comparison confirm_conclusion enter_side exit_side navigate "
               "open_comparison open_record preview_replay revise send_request submit_summary").split())
CHECKS = {"all_enabled_scenes_reachable", "each_reachable_scene_can_finish",
          "first_ending_stops_traversal", "required_terminals_without_optional_modules"}
MAX_BYTES = 16 * 1024 * 1024
MAX_INT = 2147483647


class Invalid(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise Invalid(message)


def names(items):
    return ", ".join(sorted(items)) or "없음"


def fixed_text(folder, filename):
    """매니페스트에서 가져온 경로는 열지 않는다."""
    require(filename in {"manifest.json", *FILES.values()}, "허용되지 않은 파일명")
    p = folder / filename
    require(not p.is_symlink() and p.is_file() and p.resolve().parent == folder,
            f"{filename} 누락 또는 외부 경로·링크")
    with p.open("rb") as handle:
        raw = handle.read(MAX_BYTES + 1)
    require(len(raw) <= MAX_BYTES, f"{filename} 크기가 16 MiB를 초과함")
    require(b"\x00" not in raw, f"{filename}에 NUL 문자 포함")
    return raw.decode("utf-8-sig")


def unique_json(pairs):
    record = {}
    for key, value in pairs:
        require(key not in record, f"manifest.json 중복 키 {key!r}")
        record[key] = value
    return record


def identifier(value, label):
    require(isinstance(value, str) and re.fullmatch("[a-z][a-z0-9_-]{0,63}", value),
            f"{label} 식별자 형식 오류 {value!r}")


def text_field(value):
    return isinstance(value, str) and value.strip() and "\x00" not in value


def id_set(values, label):
    require(isinstance(values, list) and values, f"{label}에는 ID가 하나 이상 필요함")
    for x in values:
        identifier(x, label)
    require(len(set(values)) == len(values), f"{label}에 중복 ID")
    return set(values)


def manifest(folder):
    m = json.loads(fixed_text(folder, "manifest.json"), object_pairs_hook=unique_json)
    required = set("case_id variant_id package_format package_version title locale scope "
                   "entry_scene_id files checks".split())
    require(isinstance(m, dict) and required <= m.keys() <= required | {"roles", "notes"},
            "manifest.json 최상위 필드 누락 또는 미지원 필드")
    require(m["package_format"] == "casepack-1" and m["scope"] == "navigation_only",
            "casepack-1 형식의 navigation_only만 지원함")
    require(m["files"] == FILES, "files에는 고정된 CSV 파일명 세 개만 지정 가능")
    for key in ["case_id", "variant_id", "entry_scene_id"]:
        identifier(m[key], key)
    require(type(m["package_version"]) is int and 1 <= m["package_version"] <= MAX_INT,
            "package_version은 양의 정수여야 함")
    require(text_field(m["title"]), "title 누락 또는 형식 오류")
    require(isinstance(m["locale"], str) and re.fullmatch("[a-z]{2,3}(-[A-Z]{2})?", m["locale"]),
            "locale 형식 오류")
    if "roles" in m:
        r = m["roles"]
        require(isinstance(r, dict) and set(r) == set(FILES) and all(map(text_field, r.values())),
                "roles 항목 오류")
    if "notes" in m:
        require(isinstance(m["notes"], list) and all(map(text_field, m["notes"])), "notes 항목 오류")
    c = m["checks"]
    require(isinstance(c, dict) and set(c) == CHECKS | {"required_module_ids", "required_terminal_scene_ids"}
            and all(c[key] is True for key in CHECKS), "checks 필드 오류 또는 필수 검사 비활성화")
    required = id_set(c["required_module_ids"], "필수 모듈")
    ends = id_set(c["required_terminal_scene_ids"], "필수 결말")
    return m, required, ends


def read_table(folder, name, pk):
    filename = FILES[name]
    reader = csv.reader(io.StringIO(fixed_text(folder, filename), newline=""), strict=True)
    keys = HEADERS[name].split()
    require(next(reader, None) == keys, f"{filename} 헤더 또는 열 순서 오류")
    rows = {}
    for values in reader:
        tag = f"{filename} {reader.line_num}행"
        require(len(values) == len(keys), f"{tag} 열 개수 오류")
        row = dict(zip(keys, values))
        for k, v in row.items():
            if k.endswith("_id"):
                identifier(v, tag + " " + k)
            elif k in {"is_terminal", "default_enabled"}:
                require(v in ("true", "false"), f"{tag} {k}는 true 또는 false여야 함")
                row[k] = (v == "true")
            elif k in {"label_ko", "title"}:
                require(text_field(v), f"{tag} {k} 본문이 없음")
            elif k == "sort_key" or (k.startswith("legacy_") and v):
                require(re.fullmatch("[0-9]{1,10}", v) and (0 if k == "sort_key" else 1) <= int(v) <= MAX_INT,
                        f"{tag} {k} 정수 범위 오류")
                row[k] = int(v)
        key = row[pk]
        require(key not in rows, f"{tag} {pk} 중복 {key}")
        rows[key] = row
    require(rows, f"{filename}에 자료 없음")
    return rows


def load_pack(folder):
    require(folder.is_dir() and not folder.is_symlink(), "패키지 디렉터리가 없거나 링크임")
    folder = folder.resolve(strict=True)
    m, required, ends = manifest(folder)
    mods = read_table(folder, "modules", "module_id")
    scenes = read_table(folder, "scenes", "scene_id")
    choices = read_table(folder, "choices", "choice_id")
    deps = {}
    defaults = set()
    for k, mod in mods.items():
        require(mod["kind"] in ("required", "optional"), f"{k} kind 형식 오류")
        require((mod["kind"] == "required") == (k in required), f"{k} 필수 여부 불일치")
        if mod["default_enabled"]:
            defaults.add(k)
        d = mod["requires"]
        deps[k] = id_set(d.split("|"), k + " requires") if d else set()
        require(deps[k] <= mods.keys() and k not in deps[k], f"{k} 의존 대상 누락 또는 자기 참조")
        if k in required:
            require(deps[k] <= required, f"필수 모듈 {k}가 선택 모듈에 의존함")
    require(required <= defaults, "필수 모듈 누락 또는 기본값 비활성화")
    for k in defaults:
        require(deps[k] <= defaults, f"{k}의 선행 모듈이 기본값에서 꺼져 있음")
    try:
        tuple(TopologicalSorter(deps).static_order())
    except CycleError as err:
        raise Invalid(f"모듈 순환 의존 {err.args[1]}") from err
    for k, sc in scenes.items():
        require(sc["module_id"] in mods, f"{k} 소유 모듈 없음")
    start = m["entry_scene_id"]
    require(start in scenes and not scenes[start]["is_terminal"]
            and scenes[start]["module_id"] in required, "진입 장면이 없거나 필수 비결말 장면이 아님")
    require(ends == {k for k, s in scenes.items() if s["is_terminal"]}, "필수 결말과 장면 결말 불일치")
    require(all(scenes[k]["module_id"] in required for k in ends), "필수 결말이 선택 모듈에 속함")
    orders, labels = set(), set()
    for k, row in choices.items():
        owner = row["module_id"]
        require(owner in mods, f"{k} 소유 모듈 없음")
        for col in ("scene_id", "target_scene_id"):
            node = row[col]
            require(node in scenes, f"{k}의 {col} 대상 없음 {node}")
            require(scenes[node]["module_id"] in deps[owner] | {owner},
                    f"{k}에서 미선언 모듈 장면 {node} 참조")
        require(row["action_kind"] in ACTIONS, f"{k}의 행동 종류 미지원")
        require((row["action_kind"] == "preview_replay") == (row["scene_id"] in ends),
                f"{k} 결말 뒤 다시 보기 행동 구분 오류")
        sort_pair = row["scene_id"], row["sort_key"]
        require(sort_pair not in orders, f"{k} 같은 장면의 sort_key 중복")
        orders.add(sort_pair)
        require(row["label_line_id"] not in labels, f"{k} 문구 ID 중복")
        labels.add(row["label_line_id"])
    return m, required, ends, deps, defaults, scenes, choices


def configurations(args, required, deps, defaults):
    off, on = set(args.off), set(args.on)
    require(not off & on, f"같은 모듈을 켜고 끌 수 없음 {names(off & on)}")
    require((off | on) <= deps.keys(), f"모르는 모듈 {names((off | on) - deps.keys())}")
    require(not required & off, f"필수 모듈을 끌 수 없음 {names(required & off)}")
    if not args.all:
        active = (defaults | on) - off
        for k in active:
            require(deps[k] <= active, f"{k}에 필요한 모듈이 꺼짐 {names(deps[k]-active)}")
        return [active]
    optional = deps.keys() - required
    require(len(optional) <= 8, "--all은 선택 모듈 8개 이내에서 지원함")
    free = sorted(optional - off - on)
    results = []
    for bits in itertools.product((True, False), repeat=len(free)):
        active = required | on | {k for k, v in zip(free, bits) if v}
        if all(deps[k] <= active for k in active):
            results.append(active)
    require(results, "지정한 조건과 의존성을 함께 만족하는 조합이 없음")
    if len(results) < 2**len(free):
        print(f"의존관계가 성립하지 않아 제외한 조합 {2**len(free)-len(results)}개")
    return results


def walk(initial, graph):
    seen = set(initial)
    todo = list(seen)
    while todo:
        for v in graph.get(todo.pop(), ()):
            if v not in seen:
                seen.add(v)
                todo.append(v)
    return seen


def inspect(active, start, ends, deps, required, scenes, choices):
    nodes = {k for k, v in scenes.items() if v["module_id"] in active}
    rows = [c for c in choices if c["module_id"] in active]
    forward, reverse = defaultdict(set), defaultdict(set)
    for row in rows:
        a, b = row["scene_id"], row["target_scene_id"]
        require(a in nodes and b in nodes, f"활성 버튼 {row['choice_id']}이 비활성 장면 참조")
        if a not in ends:
            forward[a].add(b)
            reverse[b].add(a)
    reached = walk({start}, forward)
    trapped = reached - walk(ends, reverse)
    issues = []
    for label, ids in (("미도달 장면", nodes-reached), ("결말로 갈 수 없는 장면", trapped),
                       ("도달 불가 결말", ends-reached)):
        if ids:
            issues.append(label + " " + names(ids))
    # 선택 모듈을 하나씩 빼고, 그 모듈이 필요한 하위 모듈도 함께 뺀다.
    bypass = [("필수 모듈만 사용", required)]
    for skip in sorted(active - required):
        kept = active - {skip}
        while True:
            valid = {m for m in kept if deps[m] <= kept}
            if kept == valid:
                break
            kept = valid
        bypass.append((skip + " 생략", kept))
    for label, kept in bypass:
        graph = defaultdict(set)
        for row in rows:
            if row["module_id"] in kept and row["scene_id"] not in ends:
                graph[row["scene_id"]].add(row["target_scene_id"])
        missing = ends - walk({start}, graph)
        if missing:
            issues.append(f"{label} 시 결말 차단 {names(missing)}")
    print(f"[{'보류' if issues else '통과'}] {names(active)} | 장면 {len(nodes)} · 버튼 {len(rows)} · "
          f"도달 {len(reached)} · 막힘 {len(trapped)} · 결말 {len(ends & reached)}/{len(ends)}")
    for issue in issues:
        print("  - " + issue)
    return not issues


def main():
    parser = argparse.ArgumentParser(description="체험판 장면 연결만 검사합니다. 파일에 쓰지 않습니다.",
                                     allow_abbrev=False)
    parser.add_argument("folder", type=Path, help="패키지 디렉터리")
    parser.add_argument("--all", action="store_true", help="선택 모듈의 모든 유효 조합 검사")
    parser.add_argument("--on", action="append", default=[], metavar="ID", help="모듈 켜기, 여러 번 가능")
    parser.add_argument("--off", action="append", default=[], metavar="ID", help="모듈 끄기, 여러 번 가능")
    parser.add_argument("--without-choice", action="append", default=[], metavar="ID",
                        help="버튼을 검사에서만 제외, 여러 번 가능")
    args = parser.parse_args()
    m, required, ends, deps, defaults, scenes, choices = load_pack(args.folder)
    exclude = set(args.without_choice)
    require(exclude <= choices.keys(), f"모르는 버튼 {names(exclude - choices.keys())}")
    records = [v for k, v in choices.items() if k not in exclude]
    cases = configurations(args, required, deps, defaults)
    print(f"{m['case_id']} / {m['variant_id']} · 버전 {m['package_version']} · 장면 연결 검사")
    if exclude:
        print("가상 제외 버튼 " + names(exclude))
    count = sum(inspect(active, m["entry_scene_id"], ends, deps, required, scenes, records)
                for active in cases)
    print(f"조합 {len(cases)}개 중 통과 {count}개 · 보류 {len(cases)-count}개")
    return 0 if count == len(cases) else 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (Invalid, ValueError, OSError, csv.Error, RuntimeError) as exc:
        print(f"입력 오류 · {exc}", file=sys.stderr)
        sys.exit(2)
