extends Control

const Palette = preload("res://game/palette.gd")

# 방송 선택, 방송 중, 결과의 별 세 개. 다 모으면 옆에 왕관 자리가 나타나고, 왕관을 받으면 금색이 된다.
const ART = preload("res://art/tv/icons.png")
const STAR := Rect2(0,128,128,128)
const CROWN := Rect2(128,128,128,128)
const WON := Color("eba83a")
const LEFT := Color("c4ac8e")
const Records = preload("res://game/records.gd")
var stars := 0
var crowned := false
var ages := [9999.0,9999.0,9999.0,9999.0]   # 결과에서 켜진 뒤 지난 시간(ms). 음수면 아직 켜지지 않았다.
var crownless := false   # 왕관이 없는 하드와 빠르기에서는 빈 왕관도 보여 주지 않는다.
var live := false   # 방송 중에는 무늬 위에서도 보이게 테두리를 두르고 왕관은 보여 주지 않는다.

func _init(count: int, crown: bool) -> void:
	stars = count
	crowned = crown
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	accessibility_name = tr("A11Y_STARS_CROWN" if crowned else "A11Y_STARS").format({"n":stars})

static func earned(rating: float) -> int:
	return int(rating>=Records.NEXT)+int(rating>=Records.STICKER)+int(rating>=Records.ENDING)

# 그림 한 칸은 높이와 같다. 별은 그 가운데 70%를 채우므로 겹쳐서 놓는다.
func step() -> float:
	return size.y*0.83

func wide() -> float:
	return step()*(4 if stars==3 and not crownless else 3)

func earn(count: int) -> void:
	if count!=stars:
		stars = count
		accessibility_name = tr_n("A11Y_STARS","A11Y_STARS",stars).format({"n":stars})
		queue_redraw()

func _draw() -> void:
	if live:
		for i in 3:
			var cell := Rect2(i*step()-size.y*0.147,0,size.y,size.y)
			draw_texture_rect_region(ART,cell.grow(size.y*0.17),STAR,Palette.PAPER)
	for i in 3:
		icon(STAR,i,i<stars and ages[i]>=0)
	if stars==3 and not live and not crownless and ages[2]>=0:
		icon(CROWN,3,crowned and ages[3]>=0)

# 첫 별의 왼쪽 끝이 제목과 같은 세로선에 온다.
func icon(cell: Rect2, i: int, won: bool) -> void:
	var box := Rect2(i*step()-size.y*0.147,0,size.y,size.y)
	var age: float = ages[i]
	if won and age<700:
		# 켜지는 순간 커졌다가 돌아오고, 둘레로 금색 점이 흩어진다.
		var u := clampf(age/340,0,1)
		if u<1:
			for j in 7:
				draw_circle(box.get_center()+Vector2.from_angle(j*TAU/7-PI/2)*size.y*(0.42+0.42*(1-pow(1-u,2))),size.y*0.085*(1-u),WON,true,-1,true)
		box = box.grow(size.y*0.32*exp(-age*0.008)*cos(age*0.021))
	draw_texture_rect_region(ART,box,cell,WON if won else LEFT)
