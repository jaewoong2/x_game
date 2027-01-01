#!/usr/bin/env python3
"""오락실 원화에서 칸마다 그림이 있는 자리를 재서 godot/art/arcade/boxes.json에 적는다.

  uv run --with numpy --with pillow python scripts/arcade_boxes.py
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent/'godot/art/arcade'
out = {}
for name, cols, rows in (('burger', 4, 3), ('squish1', 3, 2), ('squish2', 3, 2), ('squish3', 4, 2)):
    alpha = np.array(Image.open(ART/f'{name}.png').convert('RGBA'))[..., 3] > 60
    h, w = alpha.shape; cells = []
    for r in range(rows):
        for c in range(cols):
            x0, x1, y0, y1 = w*c//cols, w*(c+1)//cols, h*r//rows, h*(r+1)//rows
            part = alpha[y0:y1, x0:x1]
            ys = np.flatnonzero(part.sum(1) > 2)
            if name == 'burger' and (r, c) == (2, 3):       # 베이컨 두 줄 가운데 윗줄만 쓴다.
                ys = ys[:np.flatnonzero(np.diff(ys) > 4)[0]+1]
            xs = np.flatnonzero(part[ys[0]:ys[-1]+1].sum(0) > 2)
            cells.append([int(x0+xs[0]), int(y0+ys[0]), int(xs[-1]-xs[0]+1), int(ys[-1]-ys[0]+1)])
    out[name] = cells
(ART/'boxes.json').write_text(json.dumps(out)+'\n')
print(json.dumps(out, indent=0))
