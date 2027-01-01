"""새 프로세스와 전용 저장 경로에서 시작 장면을 검증하고 프레임을 측정한다."""

import argparse
import json
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def run(source, script, flags, args, timeout):
    command = [ROOT / "scripts/run-godot.command", *source, "--audio-driver", "Dummy", *flags]
    if script:
        command.extend(["--script", ROOT / "scripts" / script, "--", *args])
    result = subprocess.run(command, cwd=ROOT, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=timeout)
    print(result.stdout, end="", flush=True)
    if result.returncode or "ERROR:" in result.stdout or "leaked at exit" in result.stdout:
        raise SystemExit("Godot 검증 실패")
    return result.stdout.splitlines()


def install_idle_probe(project):
    config = project / "project.godot"
    preset = project / "export_presets.cfg"
    text, count = re.subn(r"^run/main_scene=.*$", 'run/main_scene="res://idle_probe.tscn"',
                          config.read_text(), flags=re.MULTILINE)
    if count != 1:
        raise SystemExit("측정 시작 장면 지정 실패")
    exports = preset.read_text()
    for key in ("package/unique_name", "application/bundle_identifier"):
        exports, count = re.subn(rf"^{key}=.*$", f'{key}="com.channelkungjjak.idlebench"',
                                 exports, flags=re.MULTILINE)
        if count != 1:
            raise SystemExit(f"측정용 앱 ID 분리 실패 {key}")
    preset.write_text(re.sub(r"^package/name=.*$", 'package/name="테레비트 측정"',
                             exports, flags=re.MULTILINE))
    config.write_text(text)
    shutil.copyfile(ROOT / "scripts/measure_idle.gd", project / "idle_probe.gd")
    (project / "idle_probe.tscn").write_text("""[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://idle_probe.gd" id="1"]
[node name="IdleProbe" type="Node"]
script = ExtResource("1")
""")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="화면 없이 시작과 입력만 검사")
    parser.add_argument("--dial", action="store_true", help="내장판 다이얼 탭과 판정 문구 갱신 측정")
    parser.add_argument("--idle", action="store_true", help="대기와 플레이 화면별 렌더링 빈도 측정")
    parser.add_argument("--idle-project", type=Path, help="실기기 측정용 프로젝트를 새 경로에 생성 후 종료")
    parser.add_argument("--early", action="store_true", help="첫 화면이 그려지자마자 탭")
    parser.add_argument("--direct", action="store_true", help="같은 코드에서 main.tscn을 바로 여는 대조군")
    parser.add_argument("--pack", choices=["Android", "iOS"], help="해당 프리셋으로 임시 PCK를 만들어 실행")
    parser.add_argument("--runs", type=int, default=3)
    parser.add_argument("--frames", type=int, default=90)
    parser.add_argument("--project", type=Path, default=ROOT / "godot")
    options = parser.parse_args()
    if (options.idle or options.idle_project) and (options.check or options.direct or options.early or options.dial):
        parser.error("대기 측정은 시작 화면 및 다이얼 검사와 따로 실행하세요")
    if options.idle_project and (options.pack or options.idle):
        parser.error("--idle-project는 측정용 프로젝트만 생성합니다")
    if options.check and (options.direct or options.early or options.dial):
        parser.error("--direct, --early, --dial은 성능 측정용입니다")
    if min(options.runs, options.frames) < 1:
        parser.error("반복 횟수와 프레임 수는 양수여야 합니다")
    with tempfile.TemporaryDirectory(prefix="hanip-runtime-") as tmp:
        project = Path(tmp) / "game"
        shutil.copytree(options.project, project,
                        ignore=shutil.ignore_patterns("build", "editor", "exported", ".git"))
        config = project / "project.godot"
        name = "HanipBench-" + Path(tmp).name
        text, count = re.subn(r"^config/name=.*$", f'config/name="{name}"',
                              config.read_text(), flags=re.MULTILINE)
        # 데스크톱의 기존 저장 경로를 가리키는 플랫폼별 설정도 격리 사본에서 제거한다.
        text = re.sub(r"^config/(?:use_custom_user_dir|custom_user_dir_name)[^=]*=.*\n", "",
                      text, flags=re.MULTILINE)
        if count != 1 or "config/use_custom_user_dir" in text:
            raise SystemExit("저장 경로를 분리할 수 없습니다")
        config.write_text(text)
        if options.idle or options.idle_project:
            install_idle_probe(project)
        if options.idle_project:
            if options.idle_project.exists():
                parser.error("이미 있는 경로입니다. 새 경로를 지정하세요")
            shutil.copytree(project, options.idle_project)
            print(options.idle_project.resolve())
            return
        if not (project / ".godot/imported").exists():
            subprocess.run([ROOT / "scripts/run-godot.command", "--path", project,
                            "--headless", "--import"], check=True, timeout=240)
        source = ["--path", project]
        if options.pack:
            pack = Path(tmp) / "runtime.pck"
            subprocess.run([ROOT / "scripts/run-godot.command", *source, "--headless",
                            "--export-pack", options.pack, pack], check=True, timeout=240)
            # 실행 래퍼의 기본 godot/ 경로에서 빠진 파일을 읽지 못하게 한다.
            empty = Path(tmp) / "empty"
            empty.mkdir()
            source = ["--path", empty, "--main-pack", pack]
        if options.check:
            lines = run(source, "check_opening.gd", ["--headless"], [], 45)
            if not any(line.startswith("OPENING ") for line in lines):
                raise SystemExit("시작 검사 결과 없음")
            return
        display = ["--position", "20,50", "--max-fps", "60"]
        args = [str(options.frames), "early" if options.early else "normal"]
        if options.direct:
            args.append("direct")
        if options.dial:
            args.append("dial")
        samples = []
        prefix = "IDLE " if options.idle else "RUNTIME "
        for _ in range(options.runs):
            lines = (run(source, None, display, [], 60) if options.idle else
                     run(source, "measure_runtime.gd", display, args, 30 + options.frames/10))
            rows = [json.loads(line[len(prefix):]) for line in lines if line.startswith(prefix)]
            if len(rows) != 1:
                raise SystemExit("프레임 측정 결과 없음")
            samples.extend(rows)
        median = {k: round(statistics.median(row[k] for row in samples), 3)
                  for k, value in samples[0].items() if type(value) in (int, float)}
        print("MEDIAN", json.dumps(median, sort_keys=True))


if __name__ == "__main__":
    main()
