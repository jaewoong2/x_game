# 제목 원화(assets/poses/logo.png)로 게임용 큰 로고와 방송 선택 화면의 한 줄 로고를 만든다.
# 작은 로고는 남색 벽 위에 놓이므로 "쿵짝"만 아이보리로 바꾼다. 실행: python3 scripts/logo_small.py
from pathlib import Path
from shutil import copyfile
from PIL import Image
root=Path(__file__).resolve().parent.parent
src=root/"assets/poses/logo.png"
copyfile(src,root/"godot/art/tv/logo.png")
art=Image.open(src).convert("RGBA")
PAPER=(247,236,216)
def piece(box,height,paper):
    im=art.crop(box)
    if paper:   # 산호색 손잡이는 남기고 남색 획만 바꾼다.
        px=im.load()
        for y in range(im.height):
            for x in range(im.width):
                r,g,b,a=px[x,y]
                if a and r<140: px[x,y]=(*PAPER,a)
    return im.resize((round(im.width*height/im.height),height),Image.LANCZOS)
parts=[(0,piece((455,60,1077,332),150,False)),(372,piece((70,423,733,965),184,True)),(612,piece((830,406,1452,927),180,True))]
out=Image.new("RGBA",(840,192),(0,0,0,0))
for x,im in parts: out.alpha_composite(im,(x,(192-im.height)//2))
out.save(root/"godot/art/tv/logo_small.png")
print([(x,im.size) for x,im in parts])
