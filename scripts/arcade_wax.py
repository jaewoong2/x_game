#!/usr/bin/env python3
"""왁뿌볼 원화에서 모든 맛에 함께 덮는 테두리, 그림자, 반짝임(wax_shine.png)만 뽑는다.

  uv run --no-project --with numpy --with pillow python scripts/arcade_wax.py
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
art = np.array(Image.open(ROOT/'assets/arcade/wax-candy.png').convert('RGBA')).astype(float)
h, w = art.shape[:2]
y, x = np.mgrid[:h, :w]
dx, dy = x-(w-1)/2, y-(h-1)/2
far = np.hypot(dx, dy)
red, green, alpha = art[..., 0], art[..., 1], art[..., 3]
INSIDE = 418      # 테두리 선이 시작되기 바로 안쪽
rim = far > INSIDE
shine = np.where(rim, 0, np.clip((red-155)/(250-155), 0, 1))
line = np.where(rim, np.clip((210-green)/(210-42), 0, 1), 0)
# 그림자는 어느 맛에나 덮을 수 있게 짙은 색을 옅게 깐다.
dark = np.where(rim | (shine > 0), 0, np.clip((240-green)/(240-217), 0, 1))
top = np.zeros_like(art)
top[..., :3] = np.where((shine > 0)[..., None], (255, 255, 255), (0x49, 0x28, 0x28))
k = np.where(rim, INSIDE/np.maximum(far, 1), 1)      # 테두리 밑의 그림자는 바로 안쪽을 늘려 채운다.
sx, sy = np.rint((w-1)/2+dx*k).astype(int), np.rint((h-1)/2+dy*k).astype(int)
top[..., 3] = np.maximum(np.maximum(shine, line), dark[sy, sx]*0.2)*alpha
Image.fromarray(np.clip(np.rint(top), 0, 255).astype('uint8')).save(ROOT/'godot/art/arcade/wax_shine.png')
