"""플라이 버드의 그림 두 장을 기존 원화에서 잘라 만든다. 경량판에는 펭귄과 김밥 편의 원화가 없어서 따로 둔다.
uv run --no-project --with pillow python scripts/bird_art.py
"""
import json
from pathlib import Path
from PIL import Image

ART = Path(__file__).resolve().parent.parent/'godot/art'
boxes = json.loads((ART/'poses/boxes.json').read_text())
CELL = 232
sheet = Image.new('RGBA', (CELL*4, CELL*2))
penguin, gimbap = (Image.open(ART/f'poses/{n}.png').convert('RGBA') for n in ('penguin', 'gimbap'))
# 0~5는 펭귄 자세, 6은 김밥 한 조각. 펭귄은 모두 같은 비율로 줄인다.
for i, (art, box) in enumerate([(penguin, b) for b in boxes['penguin']]+[(gimbap, boxes['gimbap'][4])]):
    x, y, w, h = box
    part = art.crop((x, y, x+w, y+h))
    part = part.resize((round(w/2), round(h/2)), Image.LANCZOS)
    sheet.paste(part, (CELL*(i % 4)+(CELL-part.width)//2, CELL*(i//4)+(CELL-part.height)//2))
    print(i, part.size)
sheet.save(ART/'arcade/bird.png', optimize=True)
Image.open(ART/'sets/set3.png').convert('RGB').crop((0, 0, 941, 566)).save(ART/'arcade/bird_sky.png', optimize=True)
