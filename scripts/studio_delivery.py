"""제작실 여섯 방의 정적 파일을 만들고 임시 루프백 서버로 Godot 배포 경로를 검사한다."""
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


# 맨 앞은 ShowCatalog의 제작실 트랙 번호다. 오락실 공용 키캡은 앱에 남긴다.
ROOMS = [
    (6, "studio-bleep", "studio_show", "tune_studio", ("console", "buzzer")),
    (7, "studio-caption", "caption_show", "tune_caption", ("console", "buzzer")),
    (8, "studio-cutin", "cutin_show", "tune_cutin", ("console", "lever")),
    (9, "studio-remix", "studio_remix", "tune_studio_remix", ("console", "buzzer", "lever", "scissors", "camera")),
    (10, "studio-edit", "edit_show", "tune_edit", ("console", "scissors")),
    (11, "studio-camera", "camera_show", "tune_camera", ("console", "buzzer", "camera")),
]


# 분리 사본에만 적용한다. 제작실 손님, 키캡, 푸딩·체리 음원은 계속 내장한다.
STUDIO_ART = ["poses/" + name for name in ("console", "buzzer", "lever", "scissors", "camera")]
LITE_ART = [f"sets/set{i}" for i in range(1, 5)] + ["poses/baseball_props", "poses/rice", "poses/props", "poses/gimbap", "rabbit_cues"]
ARCADE = ([f"art/arcade/{name}.png" for name in ("desk", "squish1", "squish2", "squish3", "diner", "burger")]
          + [f"sound/arcade/{name}.ogg" for name in ("wax", "toy", "burger", "remix")])
ROOM_REQUESTS = len(ROOMS) * 4 + len(STUDIO_ART)  # 방별 목록, 교대·연속·하드 반주와 공용 그림
LITE_SONGS = ([str(i) for i in range(1, 6)] + ["1_solo", "2_solo", "3_solo", "4_solo_94", "5_solo"]
              + [f"_hard{i}" for i in range(6)]
              + [f"_{name}{suffix}" for name in ("wake", "dub", "boss") for suffix in ("", "_hard")])

LITE_REQUESTS = ROOM_REQUESTS + len(LITE_ART) + len(LITE_SONGS) + len(ARCADE)


def assets(lite):
    images = STUDIO_ART + (LITE_ART if lite else [])
    songs = [name for i, *_ in ROOMS for name in (str(i), f"{i}_solo", f"_hard{i}")] + (LITE_SONGS if lite else [])
    return ([f"art/{name}.png" for name in images] + [f"sound/show{name}.ogg" for name in songs]
            + (ARCADE if lite else []))


def build(folder, platform, lite=False):
    folder = folder.resolve()
    if folder == PROJECT or PROJECT in folder.parents:
        raise ValueError("내보내기 대상과 겹치지 않게 godot/ 밖에 저장하세요.")
    folder.mkdir(parents=True, exist_ok=True)
    objects = {}
    for source_name in assets(lite):
        source = PROJECT / source_name
        if source.suffix == ".ogg":
            objects[source.name] = source
            continue
        meta = source.with_suffix(".png.import").read_text()
        # 오락실은 두 플랫폼에서 공용 WebP 텍스처를 쓴다.
        key = "path" if source_name in ARCADE else rf"path\.{platform}"
        match = re.search(rf'^{key}="res://(\.godot/imported/[^/"]+\.ctex)"', meta, re.M)
        if not match:
            raise ValueError(f"{source}의 {platform} 임포트 파일이 없습니다.")
        objects[source.stem + ".ctex"] = PROJECT / match[1]
    if len(objects) != len(assets(lite)):
        raise ValueError("배포 파일 이름 중복")
    entries = {}
    for name, source in objects.items():
        data = source.read_bytes()
        entries[name] = dict(bytes=len(data), sha256=publish(folder, source.suffix, data))

    catalog = {}
    for track, key, chart, tune, poses in ROOMS:
        names = [name + ".ctex" for name in poses] + [f"show{track}.ogg", f"show{track}_solo.ogg", f"show_hard{track}.ogg"]
        spec = dict(schema=1, show_id=key, format=platform,
                    files={name: entries[name] for name in names},
                    chart=digest((PROJECT / f"game/{chart}.json").read_bytes()),
                    hard_tune=digest((PROJECT / f"sound/tune_hard{track}.json").read_bytes()),
                    solo_tune=digest((PROJECT / f"sound/tune{track}_solo.json").read_bytes()),
                    tune=digest((PROJECT / f"sound/{tune}.json").read_bytes()))
        catalog[key] = dict(pin=manifest(folder, spec), files=spec["files"])
    if lite:
        catalog["lite"] = dict(format=platform, files=entries)
    index = manifest(folder, catalog)
    size = sum(x["bytes"] for x in entries.values())
    print(f"{platform}  공용 파일 포함 {size:,} bytes  내장용 목록 {index}.json", flush=True)
    return folder / (index + ".json")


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


def run(mode, origin, cache, pin, expected=None, project=None, previous=None, pack=None):
    cmd = [str(ROOT / "scripts/run-godot.command")]
    if project:
        cmd += ["--path", str(project)]
    if pack:
        cmd += ["--main-pack", str(pack)]
    if mode not in ("preview", "screens"):
        cmd += ["--headless"]
    if mode == "screens":
        cmd += ["--audio-driver", "Dummy", "--position", "4000,4000"]
    cmd += ["--script", str(SCRIPT), "--", mode, origin, str(cache), str(pin)]
    if previous:
        cmd.append(previous)
    if mode == "preview":
        subprocess.run(cmd, check=True)
        return
    result = subprocess.run(cmd, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=150 if mode=="lite" else 45)
    output = result.stdout
    print(mode, output.partition("\n")[2].strip(), flush=True)
    if (result.returncode or "ERROR:" in output or "WARNING:" in output or
            "개 중 0개 실패" not in output or f"요청 {expected}회" not in output):
        raise RuntimeError(f"{mode} 검사 실패")


def stripped_copy(destination, lite=False):
    # art/props.png와 art/poses/props.png는 이름이 같아 임포트 경로까지 비교한다.
    excluded = set()
    imports = set()
    # 김밥 혼자 하기는 94 BPM 파일을 쓴다. 이전 원본은 사본에 넣지 않는다.
    for name in assets(lite) + (["sound/show4_solo.ogg"] if lite else []):
        source = PROJECT / name
        if not source.exists() and name == "sound/show4_solo.ogg":
            continue
        meta = Path(str(source) + ".import")
        excluded.update([source, meta])
        if source.suffix == ".ogg":
            excluded.update([source.with_suffix(".mp3"), source.with_suffix(".mp3.import")])
        for path in re.findall(r'res://\.godot/imported/([^"]+)', meta.read_text()):
            imports.add(".".join(path.split(".")[:2]))

    def skip(directory, names):
        root = Path(directory)
        ignored = {"build", ".git", "editor", "exported"}
        for name in names:
            if root / name in excluded or (root == PROJECT / ".godot/imported" and
                                           ".".join(name.split(".")[:2]) in imports):
                ignored.add(name)
        return ignored

    shutil.copytree(PROJECT, destination, ignore=skip)


def configure(destination, origin, index):
    # 네트워크 권한은 분리 사본의 Android 프리셋에만 넣는다.
    presets = destination / "export_presets.cfg"
    text = presets.read_text()
    if "permissions/internet=true" not in text:
        text = text.replace("[preset.0.options]", "[preset.0.options]\npermissions/internet=true", 1)
        presets.write_text(text)
    config = dict(origin=origin, rooms=json.loads(index.read_text()))
    (destination / "studio_delivery.json").write_text(json.dumps(config, separators=(",", ":")))


def test(work, public, cache, index, lite=False):
    pin = json.loads(index.read_text())["studio-bleep"]["pin"]
    spec = json.loads((public / (pin + ".json")).read_text())
    isolated = work / "stripped"
    stripped_copy(isolated, lite)
    fresh = work / "fresh"
    with serve(public) as base:
        run("compare", base, cache, pin, 6)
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
        run("stripped", base, fresh, pin, 6, isolated)
        configure(isolated, base, index)
        run("rooms", base, work / "rooms", index, ROOM_REQUESTS, isolated)
        run("remix", base, work / "remix", index, 9, isolated)
        run("cancel", base, work / "cancel", index, 2, isolated)
        run("retry", base, work / "retry", index, 7, isolated)
        if lite:
            run("arcade", base, work / "arcade", index, 11, isolated)  # 취소 3, 설치 7, 손상 복구 1
            run("lite", base, work / "lite", index, LITE_REQUESTS, isolated)
            run("series", base, work / "series", index, len(LITE_ART) + 8, isolated)
            run("extras", base, work / "extras", index, len(STUDIO_ART) + 4, isolated)  # 탭 전환 전 3개 취소
    (isolated / "studio_delivery.json").unlink()
    run("stripped", "offline", fresh, pin, 0, isolated)
    configure(isolated, "", index)
    run("rooms", "offline", work / "rooms", index, 0, isolated)
    if lite:
        run("lite", "offline", work / "lite", index, 0, isolated)
        run("series", "offline", work / "series", index, 0, isolated)
    print(f"서버 종료 및 원본 {len(assets(lite))}개 제외 후 오프라인 재생 통과")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("build", "stage", "test", "preview", "screens"))
    parser.add_argument("--out", type=Path)
    parser.add_argument("--lite", action="store_true", help="정규 무대와 하드·특집, 오락실까지 선택 설치")
    parser.add_argument("--pack", type=Path, help="test에서 경량 PCK로 오락실 CDN 설치와 오프라인 재생 검사")
    parser.add_argument("--format", choices=("s3tc", "etc2"))
    parser.add_argument("--origin", help="분리 사본에 넣을 정적 파일의 HTTPS 주소")
    args = parser.parse_args()
    if args.pack:
        if (args.action!="test" or args.lite or args.out or args.format or args.origin
                or args.pack.suffix!=".pck" or not args.pack.is_file()):
            parser.error("test --pack에 경량 PCK 파일만 지정하세요.")
        # 개발 프로젝트의 원본 리소스가 섞이지 않도록 빈 경로에서 같은 캐시로 두 번 실행한다.
        with tempfile.TemporaryDirectory(prefix="arcade-pck-") as folder:
            work = Path(folder).resolve()
            empty = work / "empty"
            empty.mkdir()
            for origin, expected in [("online", len(ARCADE)), ("offline", 0)]:
                run("arcade-pack", origin, work / "cache", "embedded", expected, empty, pack=args.pack.resolve())
        return
    args.format = args.format or ("etc2" if args.action == "stage" else "s3tc")
    if args.action == "stage":
        if not args.out or not args.origin or not args.origin.startswith("https://"):
            parser.error("stage에는 새 --out 폴더와 HTTPS --origin을 지정하세요.")
        folder = args.out.resolve()
        if folder.exists() or PROJECT in folder.parents:
            parser.error("godot/ 바깥에 새 폴더를 지정하세요.")
        index = build(folder / "public", args.format, args.lite)
        stripped_copy(folder / "app", args.lite)
        configure(folder / "app", args.origin.rstrip("/"), index)
        return
    if args.origin:
        parser.error("--origin은 stage에서 사용합니다.")
    if args.action == "build":
        if not args.out:
            parser.error("build에는 --out 경로를 지정하세요.")
        build(args.out, args.format, args.lite)
        return
    if args.action == "screens":
        if not args.out or args.out.exists() or args.format != "s3tc":
            parser.error("screens는 새 --out 폴더와 데스크톱 형식을 사용합니다.")
        with tempfile.TemporaryDirectory(prefix="studio-screens-") as scratch:
            isolated = Path(scratch) / "app"
            stripped_copy(isolated, args.lite)
            index = build(Path(scratch) / "public", "s3tc", args.lite)
            configure(isolated, "", index)
            run("screens", "offline", args.out.resolve(), index, 0, isolated)
        return
    if args.out or args.format != "s3tc":
        parser.error("test와 preview는 임시 폴더와 데스크톱 형식을 사용합니다.")
    with tempfile.TemporaryDirectory(prefix="studio-delivery-") as folder:
        work = Path(folder).resolve()
        public, cache = work / "public", work / "cache"
        index = build(public, "s3tc", args.lite)
        if args.action == "preview":
            isolated = work / "stripped"
            stripped_copy(isolated, args.lite)
            with serve(public) as base:
                configure(isolated, base, index)
                run("preview", base, cache, index, project=isolated)
        else:
            test(work, public, cache, index, args.lite)


if __name__ == "__main__":
    main()
