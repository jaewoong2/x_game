#!/usr/bin/env python3
"""번역에 쓰는 글자와 나라별 상용 글자만 남겨 게임용 글꼴을 만든다.

  python3 scripts/subset_fonts.py            # godot/art/fonts/를 다시 만든다
  python3 scripts/subset_fonts.py --check    # 번역에 쓰는 글자가 모두 들어 있는지만 본다

원본은 assets/fonts/에 두고, 없으면 아래 주소에서 받아 SHA-256을 확인한다. fonttools가 필요하다.
글꼴마다 다른 글자 크기와 줄 높이는 주아체에 맞춘다. 그래야 언어를 바꿔도 줄과 단추의 높이가 그대로다.
"""
import argparse
import hashlib
import io
import json
import re
import sys
import urllib.request
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.ttLib.scaleUpem import scale_upem
from fontTools.varLib import instancer

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT/"assets/fonts"
OUT = ROOT/"godot/art/fonts"
LOCALE = ROOT/"godot/locale"
JUA = ROOT/"godot/art/Jua-Regular.ttf"
GOOGLE = "https://raw.githubusercontent.com/google/fonts/main/ofl/"
# 이름, 원본, 주소, 해시, 주아체 옆에서 비슷해 보이는 크기, 변형 축
FONTS = {
    "latin": ("TelebeatLatin", "Fredoka.ttf", GOOGLE+"fredoka/Fredoka%5Bwdth,wght%5D.ttf", "2ba02e68b152868aef9ba28e24b3648c7d457fe6f25c761f2c2c53fb61a73fc8", 1.0, {"wght": 600, "wdth": 92}),
    "jp": ("TelebeatJP", "ZenMaruGothic-Bold.ttf", GOOGLE+"zenmarugothic/ZenMaruGothic-Bold.ttf", "fe24426b9c8b5523a0146a8235c8674eccf0493af354a53ec895c3596d9eb745", 0.94, None),
    "tc": ("TelebeatTC", "jf-openhuninn-2.1.ttf", "https://github.com/justfont/open-huninn-font/releases/download/v2.1/jf-openhuninn-2.1.ttf", "9d5bf4932d31fe94c18cd8cfddc98bc1b14ce10f4e354c682179db290a99c825", 0.94, None),
    "sc": ("TelebeatSC", "ResourceHanRoundedCN-Bold.ttf", "", "f713907a21a10701cd68a7ce3e345ccdce46c789e1809d65ace54e095d7107c3", 0.92, None),
}


def pairs(codec, first, last, low):
    """문자 집합 표에서 상용 글자 구간을 뽑는다."""
    out = set()
    for hi in range(first, last+1):
        for lo in low:
            try:
                out.add(bytes([hi, lo]).decode(codec))
            except UnicodeDecodeError:
                pass
    return out


def common(name):
    ascii_ = {chr(c) for c in range(0x20, 0x7f)}
    if name == "latin":
        return ascii_ | {chr(c) for c in range(0xa0, 0x180)} | set("‘’“”–—…•·€₩×→−")
    kana = {chr(c) for c in range(0x3000, 0x3100)}
    wide = {chr(c) for c in range(0xff01, 0xff5f)}
    marks = ascii_ | wide | set("、。〈〉《》「」『』【】〜‘’“”–—…•·×±→−●○─◯★☆♪")
    if name == "jp":    # JIS X 0208 제1수준 2,965자
        return marks | kana | pairs("euc_jp", 0xb0, 0xcf, range(0xa1, 0xff))
    if name == "tc":    # Big5 상용자 5,401자
        return marks | pairs("big5", 0xa4, 0xc6, [*range(0x40, 0x7f), *range(0xa1, 0xff)])
    return marks | pairs("gb2312", 0xb0, 0xd7, range(0xa1, 0xff))    # GB 2312 1급 3,755자


def used(table):
    """글꼴별로 꼭 있어야 하는 글자. 각 언어의 번역과 모든 언어의 이름."""
    need = {name: set() for name in table["fonts"]}
    names = set("".join(item["native"] for item in table["locales"]))
    for item in table["locales"]:
        text = (LOCALE/f"{item['code']}.po").read_text("utf-8")
        body = "".join(json.loads('"%s"' % line) for line in re.findall(r'^(?:msgstr(?:\[\d\])? )?"(.*)"$', text, re.M))
        for name in item["font"]:
            need[name] |= set(body)
    return {name: {c for c in chars | names if ord(c) >= 0x20} for name, chars in need.items()}


def source(name, file, url, digest):
    path = SOURCES/file
    if not path.exists():
        if not url:
            sys.exit(f"{path}가 없다. assets/fonts/NOTES.md의 주소에서 받아 넣는다.")
        SOURCES.mkdir(parents=True, exist_ok=True)
        path.write_bytes(urllib.request.urlopen(url, timeout=120).read())
    found = hashlib.sha256(path.read_bytes()).hexdigest()
    if found != digest:
        sys.exit(f"{file}의 해시가 다르다: {found}")
    return path


def build(key, need, jua):
    family, file, url, digest, grow, axes = FONTS[key]
    font = TTFont(source(key, file, url, digest))
    if axes:
        font = instancer.instantiateVariableFont(font, axes)
    options = subset.Options(layout_features=["kern", "palt", "ccmp", "locl", "mark", "mkmk"], hinting=False, notdef_outline=True, name_IDs=[0, 1, 2, 3, 4, 5, 6, 13, 14])
    cutter = subset.Subsetter(options)
    # 간체 글꼴의 가운뎃점은 전각이라 벌어져 보인다. 번체 글꼴의 좁은 점을 쓴다.
    cutter.populate(text="".join((common(key) | need)-({"·"} if key == "sc" else set())))
    cutter.subset(font)
    for tag in ("vhea", "vmtx", "VORG", "DSIG"):
        if tag in font:
            del font[tag]
    # 글자를 grow배로 키운 뒤 em을 다시 1000으로 적는다.
    scale_upem(font, round(1000*grow))
    font["head"].unitsPerEm = 1000
    # 세로 기준은 주아체와 같게 둔다.
    hhea, os2 = font["hhea"], font["OS/2"]
    hhea.ascent, hhea.descent, hhea.lineGap = (getattr(jua["hhea"], k) for k in ("ascent", "descent", "lineGap"))
    for k in ("sTypoAscender", "sTypoDescender", "sTypoLineGap", "usWinAscent", "usWinDescent"):
        setattr(os2, k, getattr(jua["OS/2"], k))
    # 고친 글꼴에는 원래 이름(Reserved Font Name)을 쓰지 않는다. 저작권과 라이선스 문구는 남긴다.
    for record in font["name"].names:
        if record.nameID in (1, 3, 4, 6):
            record.string = family
    font["head"].created = font["head"].modified = 0    # 같은 입력이면 같은 파일이 나온다.
    font.recalcTimestamp = False
    data = io.BytesIO()
    font.save(data)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT/f"{family}.ttf").write_bytes(data.getvalue())
    print(f"{family}.ttf  {len(data.getvalue())/1024:.0f} KB  {len(font.getBestCmap())}자")


def main():
    args = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    args.add_argument("--check", action="store_true")
    check = args.parse_args().check
    table = json.loads((LOCALE/"locales.json").read_text("utf-8"))
    need = used(table)
    if not check:
        jua = TTFont(JUA)
        for key in FONTS:
            build(key, need[key], jua)
    charts = {name: set(map(chr, TTFont(ROOT/"godot"/path.removeprefix("res://"), lazy=True).getBestCmap())) for name, path in table["fonts"].items()}
    bad = 0
    for item in table["locales"]:
        have = set().union(*charts.values())
        text = set().union(*(need[name] for name in item["font"]))
        lost = sorted(c for c in text if c not in have)
        first = sorted(c for c in text if c not in charts[item["font"][0]])
        print(f"{item['code']}: 없는 글자 {len(lost)}개 {''.join(lost)}  ·  첫 글꼴에 없어 다른 글꼴로 나오는 글자 {len(first)}개")
        bad += len(lost)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
