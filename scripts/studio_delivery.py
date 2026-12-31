"""음향실용 정적 파일을 만들고 임시 루프백 서버로 Godot 배포 경로를 검사한다."""
import argparse
from contextlib import contextmanager
from functools import partial
from hashlib import sha256
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from threading import Thread

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "godot"
SCRIPT = Path(__file__).resolve().with_suffix(".gd")


def digest(data):
    return sha256(data).hexdigest()


def publish(folder, suffix, data):
    pin = digest(data)
    path = folder / (pin + suffix)
    if path.exists() and path.read_bytes() != data:
        raise ValueError(f"기존 파일 불일치 {path}")
    if not path.exists():
        path.write_bytes(data)
    return pin


def manifest(folder, spec):
    return publish(folder, ".json", json.dumps(spec, sort_keys=True, separators=(",", ":")).encode())


def build(folder, platform):
    folder = folder.resolve()
    if folder == PROJECT or PROJECT in folder.parents:
        raise ValueError("내보내기 대상과 겹치지 않게 godot/ 밖에 저장하세요.")
    folder.mkdir(parents=True, exist_ok=True)
    spec = dict(schema=1, show_id="studio-bleep", format=platform, files={},
                chart=digest((PROJECT / "game/studio_show.json").read_bytes()),
                tune=digest((PROJECT / "sound/tune_studio.json").read_bytes()))
    sources = {"show6.ogg": PROJECT / "sound/show6.ogg"}
    for name in ("console", "buzzer"):
        source = PROJECT / f"art/poses/{name}.png"
        meta = source.with_suffix(".png.import").read_text()
        match = re.search(rf'^path\.{platform}="res://(\.godot/imported/[^/"]+\.ctex)"', meta, re.M)
        if not match:
            raise ValueError(f"{name}의 {platform} 임포트 파일이 없습니다.")
        sources[name + ".ctex"] = PROJECT / match[1]
    for name, source in sources.items():
        data = source.read_bytes()
        spec["files"][name] = dict(bytes=len(data), sha256=publish(folder, source.suffix, data))
    pin = manifest(folder, spec)
    size = sum(x["bytes"] for x in spec["files"].values())
    print(f"{platform}  본문 {size:,} bytes  목록 {pin}.json", flush=True)
    return pin, spec


@contextmanager
def serve(folder):
    class Handler(SimpleHTTPRequestHandler):
        def log_message(self, *args):
            pass

    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(folder))) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}"
        finally:
            server.shutdown()
            thread.join()


def run(mode, origin, cache, pin, expected=None, project=None, previous=None):
    cmd = [str(ROOT / "scripts/run-godot.command")]
    if project:
        cmd += ["--path", str(project)]
    if mode != "preview":
        cmd += ["--headless"]
    cmd += ["--script", str(SCRIPT), "--", mode, origin, str(cache), pin]
    if previous:
        cmd.append(previous)
    if mode == "preview":
        subprocess.run(cmd, check=True)
        return
    result = subprocess.run(cmd, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=40)
    output = result.stdout
    print(mode, output.partition("\n")[2].strip(), flush=True)
    if (result.returncode or "ERROR:" in output or "WARNING:" in output or
            "개 중 0개 실패" not in output or f"요청 {expected}회" not in output):
        raise RuntimeError(f"{mode} 검사 실패")


def stripped_copy(destination):
    # 원본과 임포트 캐시를 모두 제외한다. 사용자 프로젝트에는 쓰지 않는다.
    skipped = shutil.ignore_patterns("build", ".git", "editor", "exported",
                                     "buzzer.png*", "console.png*", "show6.ogg*", "show6.mp3*")
    shutil.copytree(PROJECT, destination, ignore=skipped)


def test(work, public, cache, pin, spec):
    isolated = work / "stripped"
    stripped_copy(isolated)
    fresh = work / "fresh"
    with serve(public) as base:
        run("compare", base, cache, pin, 4)
        run("compare", base, cache, pin, 0)
        wrong = manifest(public, dict(spec, chart="0" * 64))
        run("reject", base, cache, wrong, 1)
        run("reject", base, cache, manifest(public, dict(spec, format="etc2")), 1)
        extra = manifest(public, dict(spec, files={**spec["files"], "other.gd": {}}))
        run("reject", base, cache, extra, 1)
        oversized = dict(spec["files"])
        oversized["show6.ogg"] = dict(oversized["show6.ogg"], bytes=99999999)
        run("reject", base, cache, manifest(public, dict(spec, files=oversized)), 1)
        # 손상된 새 목록과 본문을 받아도 기존 버전은 동작한다.
        invalid = "1" * 64
        (public / (invalid + ".json")).write_bytes(b"{}")
        run("reject", base, cache, invalid, 1)
        broken_files = dict(spec["files"])
        broken_files["show6.ogg"] = dict(sha256=invalid, bytes=3)
        (public / (invalid + ".ogg")).write_bytes(b"bad")
        run("reject", base, cache, manifest(public, dict(spec, files=broken_files)), 2)
        run("fallback", base, cache, "2" * 64, 1, previous=pin)
        run("compare", "offline", cache, pin, 0)
        # 손상된 캐시와 강제 종료 때 남은 임시 파일을 복구한다.
        song = cache / (spec["files"]["show6.ogg"]["sha256"] + ".ogg")
        song.write_bytes(b"broken")
        Path(str(song) + ".part").write_bytes(b"partial")
        run("reject", "offline", cache, pin, 0)
        run("reject", "offline", cache, wrong, 0, previous=pin)
        run("compare", base, cache, pin, 1)
        if list(cache.glob("*.part")):
            raise RuntimeError("다운로드 임시 파일이 남았습니다.")
        run("stripped", base, fresh, pin, 4, isolated)
    run("stripped", "offline", fresh, pin, 0, isolated)
    print("서버 종료 및 원본 3개 제외 후 오프라인 재생 통과")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("build", "test", "preview"))
    parser.add_argument("--out", type=Path)
    parser.add_argument("--format", choices=("s3tc", "etc2"), default="s3tc")
    args = parser.parse_args()
    if args.action == "build":
        if not args.out:
            parser.error("build에는 --out 경로를 지정하세요.")
        build(args.out, args.format)
        return
    if args.out or args.format != "s3tc":
        parser.error("test와 preview는 임시 폴더와 데스크톱 형식을 사용합니다.")
    with tempfile.TemporaryDirectory(prefix="studio-delivery-") as folder:
        work = Path(folder).resolve()
        public, cache = work / "public", work / "cache"
        pin, spec = build(public, "s3tc")
        if args.action == "preview":
            with serve(public) as base:
                run("preview", base, cache, pin)
        else:
            test(work, public, cache, pin, spec)


if __name__ == "__main__":
    main()
