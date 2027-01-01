"""Terraform으로 만든 전용 원본에 선택 설치 콘텐츠를 추가하고 실제 앱으로 검증한다."""
import argparse
from base64 import b64encode
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from urllib.request import urlopen

import boto3
from botocore.exceptions import ClientError

import studio_delivery as studio

PROFILE = "woongs_full"
CACHE = "public, max-age=31536000, immutable"
TYPES = {".json": "application/json", ".ctex": "application/octet-stream", ".ogg": "audio/ogg"}
INFRA = studio.ROOT / "infra/studio"


def target():
    config = json.loads(subprocess.check_output([INFRA / "tf.sh", "output", "-json", "delivery"]))
    session = boto3.Session(profile_name=PROFILE, region_name=config["region"])
    account = session.client("sts").get_caller_identity()["Account"]
    bucket = f"hanip-studio-{account}-ap-northeast-2"
    if (config["bucket"] != bucket or config["prefix"] != "studio/v1" or
            not re.fullmatch(r"https://[a-z0-9]+\.cloudfront\.net/studio/v1", config["origin"])):
        raise ValueError("현재 프로필과 Terraform 배포 대상이 다릅니다.")
    return session.client("s3"), config, account


def objects(index, platform, project):
    # 디렉터리 전체를 올리지 않는다. 생성한 방별 목록에서 참조한 파일만 허용한다.
    catalog = json.loads(index.read_text())
    files = set()
    for track, (key, chart, tune, poses) in enumerate(studio.ROOMS, 6):
        room = catalog[key]
        manifest = index.parent / (room["pin"] + ".json")
        spec = json.loads(manifest.read_text())
        expected = {pose + ".ctex" for pose in poses} | {f"show{track}.ogg", f"show_hard{track}.ogg"}
        if (spec["schema"] != 1 or spec["format"] != platform or
                spec["show_id"] != key or spec["files"] != room["files"] or
                set(spec["files"]) != expected or
                spec["chart"] != studio.digest((project / f"game/{chart}.json").read_bytes()) or
                spec["solo_tune"] != studio.digest((project / f"sound/tune{track}_solo.json").read_bytes()) or
                spec["tune"] != studio.digest((project / f"sound/{tune}.json").read_bytes())):
            raise ValueError(f"빌드 중 방 정보가 변경됐습니다. {key}")
        files.add(manifest)
        for name, entry in room["files"].items():
            path = index.parent / (entry["sha256"] + Path(name).suffix)
            if path.stat().st_size != entry["bytes"]:
                raise ValueError(name)
            files.add(path)
    if "lite" in catalog:
        lite = catalog["lite"]
        expected = {Path(name).name.replace(".png", ".ctex") for name in studio.assets(True)}
        if lite["format"] != platform or set(lite["files"]) != expected:
            raise ValueError("경량판 형식 또는 파일 목록 오류")
        for name, entry in lite["files"].items():
            path = index.parent / (entry["sha256"] + Path(name).suffix)
            if path.stat().st_size != entry["bytes"]:
                raise ValueError(name)
            files.add(path)
    for path in files:
        if (path.parent != index.parent or path.is_symlink() or
                studio.digest(path.read_bytes()) != path.stem):
            raise ValueError(f"배포 파일 불일치 {path.name}")
    return files


def upload(s3, config, account, path, publish):
    args = dict(Bucket=config["bucket"], Key=config["prefix"] + "/" + path.name,
                ExpectedBucketOwner=account)
    checksum = b64encode(bytes.fromhex(path.stem)).decode()
    attrs = dict(ChecksumSHA256=checksum, CacheControl=CACHE, ContentType=TYPES[path.suffix])
    try:
        meta = s3.head_object(**args, ChecksumMode="ENABLED")
    except ClientError as exc:
        if exc.response["ResponseMetadata"]["HTTPStatusCode"] != 404:
            raise
        if publish:
            # 동시 발행 시에도 기존 키를 덮어쓰지 않는다.
            s3.put_object(**args, **attrs, Body=path.read_bytes(), IfNoneMatch="*")
        return True
    if any(meta.get(k) != v for k, v in attrs.items()) or meta["ContentLength"] != path.stat().st_size:
        raise ValueError(f"기존 객체나 캐시 설정 불일치 {path.name}")
    return False


def verify(origin, path):
    url = origin + "/" + path.name
    with urlopen(url, timeout=20) as response:
        data = response.read(path.stat().st_size + 1)
        if (response.status != 200 or response.url != url or response.headers.get("Cache-Control") != CACHE
                or studio.digest(data) != path.stem):
            raise ValueError(f"CDN 응답 불일치 {path.name}")
        return response.headers.get("X-Cache", "")


def release(work, publish, verify_only, out, lite=False):
    s3, config, account = target()
    origin = config["origin"]
    public = work / "public"
    desktop = studio.build(public, "s3tc", lite)
    mobile = studio.build(public, "etc2", lite)
    app = studio.PROJECT
    if publish or verify_only:
        # 검사와 발행에 사용할 사본의 채보·음높이 표를 두 형식 모두와 대조한다.
        app = work / "app"
        studio.stripped_copy(app, lite)
    files = sorted(objects(desktop, "s3tc", app) | objects(mobile, "etc2", app),
                   key=lambda p: (p.suffix == ".json", p.name))
    print(f"{origin}  배포 대상 {len(files)}개  {sum(p.stat().st_size for p in files):,} bytes", flush=True)
    mode, requests = ("lite", studio.LITE_REQUESTS) if lite else ("rooms", studio.ROOM_REQUESTS)
    if publish or verify_only:
        with studio.serve(public) as local:
            studio.configure(app, local, desktop)
            studio.run(mode, local, work / "local", desktop, requests, app)
    changed = sum(upload(s3, config, account, path, publish) for path in files)
    print("신규 업로드" if publish else "미배포", changed, "개, 재사용", len(files)-changed, "개", flush=True)
    if not publish and not verify_only:
        return
    if verify_only and changed:
        raise RuntimeError("현재 빌드의 파일이 S3에 없습니다.")
    for path in files:
        verify(origin, path)
    print("CDN 전체 해시와 캐시 헤더 일치, 재요청", verify(origin, files[0]), flush=True)
    studio.configure(app, origin, desktop)
    studio.run(mode, origin, work / "client", desktop, requests, app)
    studio.configure(app, "", desktop)
    studio.run(mode, "offline", work / "client", desktop, 0, app)
    if out:
        studio.configure(app, origin, mobile)
        shutil.copytree(app, out)
        print("모바일 프로젝트", out)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--publish", action="store_true", help="없는 해시만 추가한 뒤 CDN과 오프라인 재생 검사")
    mode.add_argument("--verify", action="store_true", help="쓰기 없이 현재 빌드의 CDN과 오프라인 재생 검사")
    parser.add_argument("--lite", action="store_true", help="정규 무대와 하드·특집, 오락실까지 분리")
    parser.add_argument("--out", type=Path, help="검증한 모바일용 분리 사본을 저장할 새 폴더")
    args = parser.parse_args()
    if args.out:
        args.out = args.out.resolve()
        if not (args.publish or args.verify) or args.out.exists() or studio.PROJECT in args.out.parents:
            parser.error("--out은 --publish 또는 --verify와 함께 godot/ 밖의 새 폴더로 지정하세요.")
    with tempfile.TemporaryDirectory(prefix="hanip-publish-") as folder:
        release(Path(folder).resolve(), args.publish, args.verify, args.out, args.lite)


if __name__ == "__main__":
    main()
