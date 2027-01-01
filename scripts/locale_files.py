#!/usr/bin/env python3
"""locales.json과 .po에서 엔진·스토어용 언어 파일을 만든다. 따로 설치할 것이 없다.

  locale_files.py project godot/project.godot          번역 목록과 기기별 앱 이름을 적는다
  locale_files.py ios <내보낸 Xcode 폴더> <앱 이름>     *.lproj/InfoPlist.strings를 넣고 프로젝트에 등록한다
  locale_files.py android <res 폴더>                    values-*/strings.xml을 만든다
"""
import json
import re
import subprocess
import sys
from pathlib import Path
from xml.sax.saxutils import escape

LOCALE = Path(__file__).resolve().parents[1]/"godot/locale"
TABLE = json.loads((LOCALE/"locales.json").read_text(encoding="utf-8"))
NAME, PHOTOS = "APP_NAME", "APP_PHOTO_USAGE"


def text(code, key):
    """한 줄짜리 문구 하나를 .po에서 읽는다."""
    body = (LOCALE/f"{code}.po").read_text(encoding="utf-8")
    found = re.search(rf'^msgid "{key}"\nmsgstr (".*")$', body, re.M)
    value = json.loads(found[1]) if found else ""
    if not value:
        sys.exit(f"{code}.po: {key} 번역이 없습니다")
    return value


def project(path):
    codes = [x["code"] for x in TABLE["locales"]]
    body = path.read_text(encoding="utf-8")
    files = ", ".join(f'"res://locale/{code}.po"' for code in codes)
    # Android 템플릿은 zh, zh_HK처럼 별칭으로도 이름을 찾는다.
    every = {tag: x["code"] for x in TABLE["locales"] for tag in [x["code"], *x["aliases"]]}
    names = ",\n".join(f'"{tag}": {json.dumps(text(every[tag], NAME), ensure_ascii=False)}' for tag in sorted(every))
    body, a = re.subn(r"^locale/translations=.*$", lambda _: f"locale/translations=PackedStringArray({files})", body, flags=re.M)
    body, b = re.subn(r"^config/name_localized=\{.*?\n\}", lambda _: "config/name_localized={\n"+names+"\n}", body, flags=re.M | re.S)
    if (a, b) != (1, 1):
        sys.exit("project.godot에서 언어 설정을 찾지 못했습니다")
    path.write_text(body, encoding="utf-8")


def ios(root, app):
    folder, pbx = root/app, root/f"{app}.xcodeproj/project.pbxproj"
    body = pbx.read_text(encoding="utf-8")
    line = re.compile(r'^(\s*)(\w{24}) /\* ([^*]+) \*/ = \{isa = PBXFileReference;[^\n]*\.lproj/InfoPlist\.strings[^\n]*\n', re.M)
    old = line.findall(body)
    group = re.search(r"/\* InfoPlist\.strings \*/ = \{\s*isa = PBXVariantGroup;\s*children = \((.*?)\);", body, re.S)
    regions = re.search(r"knownRegions = \((.*?)\);", body, re.S)
    if not old or not group or not regions:
        sys.exit("Xcode 프로젝트에서 InfoPlist.strings를 찾지 못했습니다")
    codes, refs, kids = [], "", "\n"
    for i, item in enumerate(TABLE["locales"]):
        code = item["ios"]
        codes.append(code)
        out = folder/f"{code}.lproj"
        out.mkdir(exist_ok=True)
        (out/"InfoPlist.strings").write_text("".join(
            f"{key} = {json.dumps(text(item['code'], name), ensure_ascii=False)};\n"
            for key, name in [("CFBundleDisplayName", NAME), ("NSPhotoLibraryAddUsageDescription", PHOTOS)]), encoding="utf-8")
        ident = f"7E1EBEA7{i:016X}"
        refs += f'\t\t{ident} /* {code} */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.strings; name = "{code}"; path = "{code}.lproj/InfoPlist.strings"; sourceTree = "<group>"; }};\n'
        kids += f"\t\t\t\t{ident} /* {code} */,\n"
    # 엔진이 넣은 참조를 모두 걷어 내고 우리 목록으로 바꾼다. 같은 언어가 zh_TW와 zh-Hant로 겹치지 않는다.
    first = line.search(body).start()
    group_text, region_text = group[1], regions[1]
    body = body.replace(group_text, kids+"\t\t\t", 1)
    body = body.replace(region_text, "\n"+"".join(f'\t\t\t\t"{x}",\n' for x in codes)+"\t\t\t\tBase,\n\t\t\t", 1)
    body = line.sub("", body)
    body = body[:first]+refs+body[first:]
    pbx.write_text(body, encoding="utf-8")
    for extra in folder.glob("*.lproj"):
        if extra.name[:-6] not in codes:
            (extra/"InfoPlist.strings").unlink(missing_ok=True)
            extra.rmdir()
    for code in codes:
        subprocess.run(["plutil", "-lint", "-s", folder/f"{code}.lproj/InfoPlist.strings"], check=True)
    subprocess.run(["plutil", "-lint", "-s", pbx], check=True)


def android(res):
    """직접 빌드(Gradle)할 때 쓸 앱 이름. values는 목록에 없는 언어의 기본값이다."""
    items = [("values", TABLE["default"])]+[("values-"+x["android"], x["code"]) for x in TABLE["locales"]]
    for folder, code in items:
        name = escape(text(code, NAME)).replace("'", r"\'").replace('"', r'\"')
        out = res/folder
        out.mkdir(parents=True, exist_ok=True)
        (out/"strings.xml").write_text('<?xml version="1.0" encoding="utf-8"?>\n<!-- scripts/locale_files.py가 만든다 -->\n<resources>\n'
            f'    <string name="godot_project_name_string">{name}</string>\n</resources>\n', encoding="utf-8")


if __name__ == "__main__":
    kind, *args = sys.argv[1:] or [""]
    if kind == "project" and len(args) == 1:
        project(Path(args[0]))
    elif kind == "ios" and len(args) == 2:
        ios(Path(args[0]), args[1])
    elif kind == "android" and len(args) == 1:
        android(Path(args[0]))
    else:
        sys.exit(__doc__)
