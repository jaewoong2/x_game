"""Portable project launcher. Usage: python dev.py --help"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import venv
import webbrowser

ROOT = Path(__file__).resolve().parent
API = ROOT / "apps/api"
STUDIO = ROOT / "apps/studio"
ENV = ROOT / ".venv"
PY = ENV / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
LOCK = API / "requirements.txt"


def environment():
    if sys.version_info < (3, 11):
        raise SystemExit("Python 3.12 권장 · 최소 3.11")
    fingerprint = hashlib.sha256(LOCK.read_bytes() + (API / "constraints.txt").read_bytes()).hexdigest()
    installed = ENV / ".dependencies"
    if not PY.is_file():
        print("프로젝트 전용 Python 환경을 준비합니다.", flush=True)
        venv.create(ENV, with_pip=True)
    if not installed.exists() or installed.read_text(encoding="ascii") != fingerprint:
        subprocess.run([str(PY), "-m", "pip", "install", "--disable-pip-version-check",
                        "-r", str(LOCK)], check=True)
        installed.write_text(fingerprint, encoding="ascii")
    if Path(sys.prefix).resolve() != ENV.resolve():
        argv = [str(PY), "-X", "utf8", str(ROOT / "dev.py"), *sys.argv[1:]]
        if os.name == "nt":
            raise SystemExit(subprocess.call(argv))
        os.execv(str(PY), argv)


def file_dialog():
    try:
        import tkinter as tk
        from tkinter import filedialog
        root = tk.Tk()
        root.withdraw()
        result = filedialog.askopenfilename(title="Studio에서 내보낸 사건 원고 선택",
                                            filetypes=[("사건 원고", "*.json")])
        root.destroy()
    except Exception as exc:
        raise SystemExit('파일 창을 열지 못했습니다. python dev.py import "파일경로" 를 사용하세요.') from exc
    if not result:
        raise SystemExit("불러오기를 취소했습니다.")
    return result


def studio_action(action):
    if action == "studio":
        page = STUDIO / "DEADFEED-Studio-v2.html"
        print(page)
        webbrowser.open(page.as_uri())
        return
    subprocess.run([sys.executable, "-X", "utf8", "studio/build.py"], cwd=STUDIO, check=True)
    if action == "build-studio":
        shutil.copyfile(STUDIO / "studio/public/index.html", STUDIO / "DEADFEED-Studio-v2.html")
        return
    for file in sorted((STUDIO / "studio").glob("*test*.cjs")):
        subprocess.run(["node", "studio/" + file.name], cwd=STUDIO, check=True,
                       env={**os.environ, "DEADFEED_PYTHON": sys.executable})


def verify():
    """Run repeatable checks without attaching to a developer's DB or running server."""
    mobile = ROOT / "apps/mobile"
    npm = shutil.which("npm")
    if not npm or not shutil.which("node") or not (mobile / "node_modules/typescript").is_dir():
        raise SystemExit("Node.js 24와 npm을 준비하고 apps/mobile에서 npm ci를 먼저 실행하세요.")
    os.environ.update(DATABASE_URL="sqlite:///:memory:", DEADFEED_TEST_POSTGRES="")
    from app.main import app

    if app.openapi() != json.loads((ROOT / "contracts/openapi.json").read_text(encoding="utf-8")):
        raise SystemExit("API 계약이 달라졌습니다. python dev.py openapi 실행 후 변경 내용을 확인하세요.")
    python = [sys.executable, "-X", "utf8"]
    subprocess.run([*python, "scripts/check_skills.py"], cwd=ROOT, check=True)
    subprocess.run([*python, "dev.py", "test"], cwd=ROOT, check=True)
    studio_action("test-studio")
    built = (STUDIO / "studio/public/index.html").read_text(encoding="utf-8")
    if built != (STUDIO / "DEADFEED-Studio-v2.html").read_text(encoding="utf-8"):
        raise SystemExit("Studio 배포본이 소스와 다릅니다. python dev.py build-studio 후 확인하세요.")
    subprocess.run(["node", "--test", "apps/api/tests/web-player.cjs"], cwd=ROOT, check=True)
    subprocess.run([npm, "test"], cwd=mobile, check=True)
    subprocess.run([npm, "run", "typecheck"], cwd=mobile, check=True)
    print("통합 검사 통과 · API 및 원고, Studio, 웹, 모바일, 스킬 사본")


def main():
    parser = argparse.ArgumentParser(description="DEADFEED · 로컬 개발 도구")
    sub = parser.add_subparsers(dest="command")
    server = sub.add_parser("serve", help="FastAPI와 웹 미리보기 실행 (기본)")
    server.add_argument("--port", type=int, default=8000)
    server.add_argument("--lan", action="store_true", help="같은 사설망 기기에서 접속 허용")
    server.add_argument("--reload", action="store_true", help="API 코드 변경 시 재시작")
    for key, desc in {
        "menu": "번호로 작업 선택", "setup": "가상 환경과 DB 준비", "studio": "작가 편집기 열기", "cases": "전체 판본 목록",
        "test": "격리된 임시 DB에서 API와 원고 검사", "test-studio": "Node로 편집기 테스트",
        "verify": "임시 SQLite와 Node로 서버·Studio·웹·모바일 통합 검사",
        "build-studio": "편집기 HTML 재빌드", "openapi": "공개 API 계약 다시 쓰기",
    }.items():
        sub.add_parser(key, help=desc)
    for key, desc in [("check", "원고만 검사"), ("import", "원고 검사 후 로컬 목록에 적용")]:
        sub.add_parser(key, help=desc).add_argument("file", nargs="?")
    activate = sub.add_parser("activate", help="수록된 판본을 신규 회차에 사용")
    activate.add_argument("case_id")
    activate.add_argument("version", type=int)
    sub.add_parser("hide", help="신규 시작 숨김. 기존 회차는 유지").add_argument("case_id")
    args = parser.parse_args(sys.argv[1:] or ["serve"])
    cmd = args.command
    if cmd == "menu":
        options = {"1":"serve", "2":"studio", "3":"check", "4":"import", "5":"cases", "6":"test"}
        while True:
            print("\nDEADFEED  /  로컬 개발\n"
                  "  1   FastAPI 실행  ·  브라우저에서 http://127.0.0.1:8000 열기\n"
                  "  2   작가 편집기 열기\n  3   원고 파일 선택 후 검사\n"
                  "  4   원고 파일 선택 후 로컬 목록에 적용\n  5   판본 목록\n"
                  "  6   테스트\n  0   끝내기")
            pick = input("번호를 입력하세요  >  ").strip()
            if pick == "0":
                return
            if pick in options:
                subprocess.run([sys.executable, "-X", "utf8", str(ROOT / "dev.py"), options[pick]])
    if cmd in ("studio", "build-studio", "test-studio"):
        return studio_action(cmd)
    environment()
    sys.path.insert(0, str(API))
    if cmd == "verify":
        return verify()
    if cmd == "serve":
        import uvicorn
        print(f"미리보기 http://127.0.0.1:{args.port}/  ·  API 문서 http://127.0.0.1:{args.port}/docs", flush=True)
        if args.lan:
            print("개발 서버를 네트워크에 엽니다. 신뢰하는 테스트망에서만 사용하세요.", flush=True)
        uvicorn.run("app.main:app", host="0.0.0.0" if args.lan else "127.0.0.1",
                    port=args.port, reload=args.reload, reload_dirs=[str(API)] if args.reload else None)
        return
    if cmd == "test":
        return subprocess.run([sys.executable, "-X", "utf8", "-m", "unittest", "discover",
                               "-s", "tests", "-v"], cwd=API).returncode
    if cmd == "openapi":
        from app.main import app
        target = ROOT / "contracts/openapi.json"
        target.write_text(json.dumps(app.openapi(), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(target)
        return

    from app.content import load_case
    from app.db import engine_for
    from app.publication import read_draft, publish, bootstrap, switch, list_cases
    if cmd in {"check", "import"}:
        draft = read_draft(args.file or file_dialog())
        ready = load_case(draft)
        print(f"{ready['id']} · {ready['title']} · 장면 {len(ready['scenes'])} · 선택지 {len(ready['choices'])}")
        if cmd == "check":
            from app.simulation import proof_routes
            found, missing, complete = proof_routes(ready)
            if found or missing:
                print(f"단서 연결 가능 경로 · {len(found)}/{len(found) + len(missing)}건")
            for key, steps in found.items():
                print(f"  {key} · 최단 {steps}번 선택")
            if missing:
                reason = "획득 경로 없음" if complete else "탐색 한도 도달로 미확인"
                print(f"주의 · {reason} · {', '.join(sorted(missing))}")
            return
    db = engine_for()
    try:
        bootstrap(db)
        if cmd == "setup":
            print("준비 완료", db.dialect.name)
        if cmd == "import":
            version = publish(db, draft)
            print(f"로컬 목록 적용 완료 · v{version} · 이전 회차는 시작한 판본을 유지합니다.")
        if cmd in {"activate", "hide"}:
            switch(db, args.case_id, getattr(args, "version", None))
        if cmd in {"activate", "hide", "cases"}:
            for row in list_cases(db, full=True):
                marker = ("공개" if row["visible"] else "숨김") if row["version"] == row["active"] else "보관"
                print(f"{marker}  {row['case_id']}  v{row['version']}  {row['title']}")
    finally:
        db.dispose()


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        raise SystemExit(130)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"작업을 마치지 못했습니다. {error}")
