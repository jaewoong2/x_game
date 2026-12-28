"""한국어 문장에서 AI 말투로 읽히기 쉬운 표현을 찾는다. 파일을 고치거나 외부로 보내지 않는다.

python scripts/check_tone.py              아직 커밋하지 않은 새 문장
python scripts/check_tone.py README.md    파일 전체
Claude Code 훅은 --hook으로 실행하고 이벤트 JSON을 표준 입력으로 넘긴다.

규칙은 im-not-ai와 fluent-korean(모두 MIT)을 추려 개발 문서와 UI 문구에 맞췄다.
출처와 라이선스는 docs/SKILLS.md를 참고한다.
"""
from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
STATE = ROOT / ".local" / "tone"
TYPES = {".md", ".txt", ".html", ".css", ".js", ".cjs", ".mjs", ".ts", ".tsx", ".py", ".json", ".yml", ".yaml"}
# 나쁜 예문을 일부러 담은 파일, 생성물, 외부 원본은 검사하지 않는다.
SKIP = re.compile(r"(^|/)(node_modules|dist|\.venv|\.git|\.local|legacy|skill-licenses)/"
                  r"|^\.(claude|agents)/skills/(?!deadfeed-(ai|branch))"
                  r"|check_tone\.py$|^apps/studio/[^/]+\.html$|^contracts/|package-lock\.json$")
SHELL_WRITE = re.compile(r"<<|\bsed\s+-i|\btee\b|\bgit\s+commit\b|\bgh\s+(pr|issue|release)\b")

# 원고와 AI가 본뜨는 예시, 플레이어가 보는 화면.
CONTENT = re.compile(r"^content/|^apps/studio/(examples/|studio/(seed|episode|ai)\.)|^apps/api/web/|^apps/mobile/src/")
QUOTED = re.compile(r"`[^`]*`|\"[^\"]*\"|“[^”]*”|(?<!\w)'[^']*'")

# (이름, 몇 번부터 알릴지, 패턴, 고치는 방향)
RULES = [(name, least, re.compile(pattern), fix) for name, least, pattern, fix in [
    ("이중 피동", 1, r"되어[지진질집져졌]|보여[지진질집]", "'된다', '보인다'로 줄이거나 누가 하는지 쓴다"),
    ("번역투 '~에 있어서'", 1, r"에 있어서", "'~에서', '~할 때'로 쓴다"),
    ("번역투 '가지고 있다'", 1,
     r"(기능|특징|장점|의미|역할|가치|영향|구조|성격|경쟁력)[을를] (가지고|갖고) 있", "'~가 있다', '~하다'로 쓴다"),
    ("사무적 동사", 1,
     r"(검사|테스트|검증|확인|수정|개선|처리|분석|작업|배포|설치|검토|저장|실행)[을를] (수행|진행|실시)[하합한할함했]",
     "'검사한다'처럼 동사 하나로 쓴다"),
    ("과장", 1, r"혁신적|획기적|극대화|한층 더|새로운 차원|시사하는 바|주목할 만|성공적으로",
     "빼거나 실제로 달라진 점을 쓴다"),
    ("상투적 도입과 결산", 1, r"결론적으로|(요약|정리)하자면|(살펴|알아)보(겠습니다|았습니다|도록 하겠)",
     "빼고 본론부터 쓴다"),
    ("챗봇 인사", 1, r"물론입니다|좋은 질문|도움이 되(었으면|셨|시[길기])|궁금한 (점|사항)이 있으(시면|면)",
     "문서와 UI에서는 뺀다"),
    ("범위 부풀리기", 1, r"단순(한|히|한 것)[^.\n]{0,25}(넘어|아니라)", "뒤에 오는 내용만 바로 쓴다"),
    ("돌려 말하는 강조", 1, r"(핵심|관건|중요한 것|중요한 점)은[^.\n]{0,60}(점|것|데 있)(입니다|이다|다)[.\s]",
     "강조하려던 내용을 주어와 서술어로 바로 쓴다"),
    ("이모지 장식", 1, r"^\s*(#{1,6}|[-*])\s+[\U0001F300-\U0001FAFF\u2705\u2728\u26A1\u274C]", "이모지를 뺀다"),
    ("번역투", 1, r"에도 불구하고|[으]?로 기능[하합한]|하는 것을 돕", "'~인데도', '~이다', '~하기 쉽다'로 쓴다"),
    ("비유로 바꾼 낱말", 1, r"떠받[치칩쳐]|조용히 삼[키킨켜]|[두세네] 축[으이을]|박아 ?넣|(발판|토대|초석)[을를] (마련|놓|다지)",
     "평범한 낱말로 무슨 일인지 쓴다"),
    ("과한 경어", 1, r"시겠(어요|습니까)|여쭤|여쭙", "'~할까요?', '물어보다'로 쓴다"),
    ("전보체 반복", 2, r"(완료|필요|요망|예정|불가|누락|미확인|미구현)\.(?=\s|$|[\"'`<])", "조사와 서술어를 살려 문장으로 끝낸다"),
    ("'~에 의해' 반복", 2, r"에 의해", "누가 했는지를 주어로 쓴다"),
    ("'A가 아니라 B' 반복", 2, r"[이가은] 아니라|것은 아니", "하나만 남기고 나머지는 바로 쓴다"),
    ("'~을 통해' 반복", 2, r"[을를] 통[해한]", "'~로', '~해서'로 바꾼다"),
    ("'~것이다' 반복", 2, r"[는한할된] 것(입니다|이다)", "'~한다'로 끝낸다"),
    ("'다양한' 반복", 2, r"다양한", "무엇이 있는지 쓴다"),
    ("'~할 수 있다' 반복", 4, r"할 수 있(습니다|다|어요)", "가능 여부가 중요하지 않으면 '~한다'로 쓴다"),
    ("대시 반복", 3, r" [—–] ", "마침표나 쉼표로 나눈다"),
]]


def korean(line, least=1):
    return len(re.findall("[가-힣]", line)) >= least


def rel(path):
    """검사 대상이면 저장소 기준 경로, 아니면 None."""
    try:
        name = Path(path).resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return None
    return None if Path(name).suffix not in TYPES or SKIP.search(name) else name


def read(name):
    try:
        return (ROOT / name).read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return ""


def git(*args):
    done = subprocess.run(["git", "-c", "core.quotepath=off", *args], cwd=ROOT, capture_output=True)
    return done.stdout.decode("utf-8", "replace") if done.returncode == 0 else ""


def scan(lines, markdown=False):
    """(규칙, 고치는 방향, 걸린 줄 목록). 인용한 표현과 코드는 마크다운에서만 제외한다."""
    clean, fenced = [], False
    for line in lines:
        if markdown and line.lstrip().startswith("```"):
            fenced = not fenced
        elif korean(line) and not fenced:
            clean.append((line.strip(), QUOTED.sub("", line) if markdown else line))
    found = []
    for name, least, pattern, fix in RULES:
        hits = [(raw, m) for raw, text in clean for m in pattern.finditer(text)]
        # 반복 규칙은 긴 파일에서 띄엄띄엄 나온 경우를 뺀다.
        if len(hits) >= least and (least == 1 or len(hits) * 12 >= len(clean)):
            found.append((name, fix, [excerpt(raw, m.group().strip()) for raw, m in hits]))
    return found


def excerpt(line, hit):
    at = max(line.find(hit), 0)
    start, end = max(at - 25, 0), at + len(hit) + 25
    return ("…" if start else "") + line[start:end] + ("…" if end < len(line) else "")


def report(found, limit=3):
    return "\n".join(f"- {name}: {fix}\n" + "\n".join(f"    {x}" for x in hits[:limit])
                     + (f"\n    그 밖에 {len(hits) - limit}곳" if len(hits) > limit else "")
                     for name, fix, hits in found)


def new_lines(name, tool, data):
    """이번 호출로 새로 생긴 줄. 원래 있던 문장은 다른 사람이 쓴 글일 수 있어 뺀다."""
    if tool == "Write":
        before = {x.strip() for x in git("show", f"HEAD:{name}").splitlines()}
        return [x for x in data.get("content", "").splitlines() if x.strip() not in before]
    text, new = read(name), data.get("new_string", "")
    before = {x.strip() for x in data.get("old_string", "").splitlines()}
    at = text.find(new) if new else -1
    if at < 0:
        lines = new.splitlines()
    else:  # 단어만 바꿔도 앞뒤가 이어지는지 볼 수 있게 줄 전체를 읽는다.
        end = text.find("\n", at + len(new))
        lines = text[text.rfind("\n", 0, at) + 1:end if end >= 0 else None].splitlines()
    return [x for x in lines if x.strip() not in before]


def mark(line):
    return sha256(line.strip().encode()).hexdigest()[:16]


def state_file(event):
    return STATE / (re.sub(r"[^\w-]", "", event.get("session_id", "")) + ".json")


def load(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {"files": [], "lines": []}


def after_tool(event):
    tool, data = event.get("tool_name"), event.get("tool_input", {})
    if tool == "Bash":
        command = data.get("command", "")
        if not SHELL_WRITE.search(command):
            return None
        name, lines = None, command.splitlines()
    else:
        name = rel(data.get("file_path", ""))
        if not name:
            return None
        lines = new_lines(name, tool, data)
    lines = [x for x in lines if korean(x)]
    if not lines:
        return None
    # 원고가 섞일 수 있으므로 문장 대신 경로와 해시만 남긴다.
    path, state = state_file(event), load(state_file(event))
    state["files"] = sorted({*state["files"], *([name] if name else [])})
    state["lines"] = sorted({*state["lines"], *map(mark, lines)})
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(state), encoding="utf-8")
    found = scan(lines, bool(name) and name.endswith(".md"))
    if found:
        return (f"{name or '셸 명령'}에 새로 쓴 문장에서 AI 말투로 읽힐 수 있는 표현을 찾았다.\n{report(found)}\n"
                "뜻과 수치는 그대로 두고 해당 문장만 고친다. 문맥상 맞는 표현이거나 등장인물의 말투라면 그대로 둔다.")
    return None


def before_stop(event):
    path = state_file(event)
    state = load(path)
    path.unlink(missing_ok=True)
    if event.get("stop_hook_active") or not state["lines"]:
        return None
    marks, total, names, parts = set(state["lines"]), 0, [], []
    changed = git("ls-files", "-m", "-o", "--exclude-standard").splitlines()
    for name in sorted({*state["files"], *(x for x in changed if rel(ROOT / x))}):
        mine = [x for x in read(name).splitlines() if korean(x) and mark(x) in marks]
        if mine:
            names.append(name)
            total += sum(korean(x, 8) for x in mine)
            if found := scan(mine, name.endswith(".md")):
                parts.append(f"{name}\n{report(found)}")
    if total < 3 and not parts:
        return None
    return (f"이번 작업에서 새로 쓴 한국어 문장이 {total}줄 있다. 파일: {', '.join(names)}\n"
            + ("아직 남은 표현\n" + "\n".join(parts) + "\n" if parts else "")
            + ("게임 콘텐츠가 들어 있다. 스킬의 references/game-content.md로 인물 말투, 내레이션, 용어도 확인한다.\n"
               if any(CONTENT.search(x) for x in names) else "")
            + "이 프로젝트는 마치기 전에 deadfeed-korean-tone 스킬로 새 문장만 한 번 더 읽는다. "
              "고칠 곳이 없으면 파일을 건드리지 않고 한 줄로 알린 뒤 끝낸다.")


def hook():
    event = json.loads(sys.stdin.buffer.read().decode("utf-8"))
    kind = event.get("hook_event_name")
    text = {"PostToolUse": after_tool, "Stop": before_stop}[kind](event)
    if text:
        print(json.dumps({"hookSpecificOutput": {"hookEventName": kind, "additionalContext": text}}))


def main(args):
    sys.stdout.reconfigure(encoding="utf-8")
    if args == ["--hook"]:
        return hook()
    if args:
        for arg in args:
            if not Path(arg).is_file():
                raise SystemExit(f"파일이 없습니다: {arg}")
        targets = [(arg, Path(arg).read_text(encoding="utf-8").splitlines()) for arg in args]
    else:
        targets = []
        for name in git("diff", "HEAD", "--name-only", "--diff-filter=d").splitlines():
            if rel(ROOT / name):
                added = git("diff", "HEAD", "-U0", "--", name).splitlines()
                targets.append((name, [x[1:] for x in added if x[:1] == "+" and x[:3] != "+++"]))
        targets += [(x, read(x).splitlines()) for x in git("ls-files", "-o", "--exclude-standard").splitlines()
                    if rel(ROOT / x)]
    count = 0
    for name, lines in targets:
        if found := scan(lines, str(name).endswith(".md")):
            count += sum(len(hits) for *_, hits in found)
            print(f"{name}\n{report(found, 5)}\n")
    print(f"{len(targets)}개 파일 확인 · 다시 볼 표현 {count}곳")


if __name__ == "__main__":
    main(sys.argv[1:])
