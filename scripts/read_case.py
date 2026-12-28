"""사건 원고나 Studio AI 제안을 검토하기 쉽게 인물별 대본으로 보여 준다. 원고는 고치지 않는다.

python scripts/read_case.py content/cases/case01.json

출력에는 정답과 비밀 설정이 들어간다. 로그나 PR에 붙이지 않는다.
"""
import json
from pathlib import Path
import re
import sys

import check_tone as tone


KINDS = ["scenes", "choices", "people", "posts", "dms", "clues", "missions"]
BOOKISH = re.compile(r"또한|반면|따라서|그러므로|해당 |[가-힣] 및 |하였|(으)?로 인해|에 대해|관련(하여|된)|확인(되었|됐습)|타종|소등")
STYLES = [("해요체", r"(요|죠)$"), ("합니다체", r"(니다|니까|십시오)$"), ("한다체", r"(다|자|가|까)$"),
          ("반말", r"(어|아|야|해|봐|지|줘|져|려|돼|래|네|거든|게)$")]


def rows(data):
    """원고, deadfeed-edit-1, deadfeed-episode-1을 같은 모양으로 맞춘다."""
    if data.get("format") == "deadfeed-episode-1":
        s = data["story"]
        return {"scenes": [{"id": "retry", "body": s["retry"]}, {"id": "reveal", "body": s["reveal"]}],
                "people": [{"id": "person", "name": s["name"]}],
                "posts": [{"id": "post", "author": "person", "body": s["post"]}],
                "dms": [{"id": "dm", "person": "person", "question": s["ask"], "reply": s["reply"]}],
                "choices": [{"id": k, "label": s[k]} for k in ("first", "second")],
                "missions": [{"id": "mission", "question": s["question"], "hints": [s["hint"], s["hint2"]]}]}
    if "changes" in data:
        return {kind: [{"id": c["id"], **c.get("fields", {})} for c in data["changes"] if c["type"] == kind]
                for kind in KINDS}
    return data


def style(sentence):
    text = re.sub(r"[\s.?!…~ㅋㅎ”’\"')]+$", "", sentence)
    return next((name for name, pattern in STYLES if re.search(pattern, text)), None)


def sentences(text):
    """대사는 빼고 내레이션만 문장으로 나눈다."""
    text = re.sub(r"“[^”]*”", "\n", text)
    return [x.strip() for x in re.split(r"(?<=[.?!])\s+|\n+", text) if tone.korean(x, 4)]


def main(path):
    sys.stdout.reconfigure(encoding="utf-8")
    data = rows(json.loads(Path(path).read_text(encoding="utf-8")))
    get = lambda kind: data.get(kind) or []
    lines = {}
    for post in get("posts"):
        who = post.get("writer") or post.get("author", "?")
        note = f" · {post['author']} 계정으로 씀" if post.get("writer") else ""
        lines.setdefault(who, []).append((f"{post['id']}{note}", post.get("body", "")))
    for dm in get("dms"):
        for key in ("reply", "fallback"):
            if dm.get(key):
                lines.setdefault(dm.get("person", "?"), []).append((f"{dm['id']}.{key}", dm[key]))
        if dm.get("question"):
            lines.setdefault("나", []).append((f"{dm['id']}.question", dm["question"]))
    for scene in get("scenes"):
        for said in re.findall(r"^나 “([^”]*)”", scene.get("body", ""), re.M):
            lines.setdefault("나", []).append((scene["id"], said))

    people = {p["id"]: p for p in get("people")}
    print("# 인물별 대사")
    for who in [*people, *(x for x in lines if x not in people)]:
        person = people.get(who, {})
        print(f"\n## {person.get('name', who)}\n말투: {person.get('voice') or '설정 없음'}")
        for key, text in lines.get(who, []):
            print(f"- [{key}] " + text.replace("\n", " / "))
            if hits := sorted({m.group().strip() for m in BOOKISH.finditer(text)}):
                print(f"    글말 후보: {', '.join(hits)}")

    print("\n# 내레이션과 안내문 말끝")
    texts = [(s["id"], s.get("body", "")) for s in get("scenes")]
    texts += [(f"{m['id']}.힌트", x) for m in get("missions") for x in m.get("hints") or []]
    groups = {}
    for key, text in texts:
        for sentence in sentences(text):
            if name := style(sentence):
                groups.setdefault(name, []).append(f"[{key}] {sentence}")
    for name, found in sorted(groups.items(), key=lambda x: -len(x[1])):
        print(f"\n## {name} {len(found)}문장")
        for x in found:
            print("- " + x)

    print("\n# 문장 규칙에 걸린 표현")
    every = [x for kind in KINDS for r in get(kind) for v in r.values()
             for t in (v if isinstance(v, list) else [v]) if isinstance(t, str) for x in t.splitlines()]
    print(tone.report(tone.scan(every)) or "없음")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    main(sys.argv[1])
