extends RefCounted

const Palette = preload("res://game/palette.gd")

# 손그림 컷인(해골, 영혼 가출, 까마귀, 번개)과 자막 리본을 그린다. 본방, 제작실, 결과와 속보 이미지가 함께 쓴다.
const FONT = Palette.FONT
const SHEET = preload("res://art/poses/cutins.png")
const PAPER_SHEET = preload("res://art/poses/stamp.png")
const INK := Palette.INK
const PAPER := Palette.LIGHT
const GOLD := Palette.GOLD
enum Kind { SKULL, SOUL, CROW, BOLT }
const ART := [Rect2(76,86,404,391), Rect2(585,73,362,409), Rect2(49,567,426,405), Rect2(539,536,447,442)]
const RIBBON := Rect2(53,714,970,233)
const RIBBON_TEXT := 0.68   # 리본에서 글을 쓸 수 있는 평평한 부분의 폭

# at은 그림의 가운데, tall은 그려질 높이다.
static func draw(on: CanvasItem, kind: int, at: Vector2, tall: float, angle := 0.0, alpha := 1.0, tint := Color.WHITE) -> void:
	var art: Rect2 = ART[kind]
	var dim := art.size*tall/art.size.y
	on.draw_set_transform(at,deg_to_rad(angle))
	on.draw_texture_rect_region(SHEET,Rect2(-dim/2,dim),art,Color(tint,alpha))
	on.draw_set_transform(Vector2.ZERO)

# 해골을 겹쳐 쌓는다. 뒤쪽부터 그려 가운데 해골이 가장 앞에 온다.
static func pile(on: CanvasItem, at: Vector2, tall: float, count: int, alpha := 1.0) -> void:
	if count>=3:
		draw(on,Kind.SKULL,at+Vector2(tall*0.62,tall*0.08),tall*0.78,13,alpha)
	if count>=2:
		draw(on,Kind.SKULL,at+Vector2(-tall*0.62,tall*0.08),tall*0.78,-13,alpha)
	draw(on,Kind.SKULL,at,tall,0,alpha)

# 폭에 맞춰 글자를 줄여 리본 밖으로 넘치지 않게 한다.
static func ribbon(on: CanvasItem, text: String, at: Vector2, width: float, px: int, angle := 0.0, alpha := 1.0, color := INK) -> void:
	var dim := Vector2(width,width*RIBBON.size.y/RIBBON.size.x)
	on.draw_set_transform(at,deg_to_rad(angle))
	on.draw_texture_rect_region(PAPER_SHEET,Rect2(-dim/2,dim),RIBBON,Color(1,1,1,alpha))
	px = fit(text,width*RIBBON_TEXT,px)
	on.draw_string(FONT,Vector2(-width/2,px*0.36),text,HORIZONTAL_ALIGNMENT_CENTER,width,px,Color(color,alpha))
	on.draw_set_transform(Vector2.ZERO)

static func fit(text: String, room: float, px: int) -> int:
	while px>10 and FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>room:
		px -= 1
	return px

# 글의 폭을 한글 음절 수로 잰다. 칸을 글 길이에 맞춰 나눌 때 쓴다.
static func span(text: String) -> float:
	return FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,100).x/83

static func badge(on: CanvasItem, count: int, at: Vector2, px: int, alpha := 1.0) -> void:
	on.draw_string_outline(FONT,at,"×%d"%count,HORIZONTAL_ALIGNMENT_LEFT,-1,px,8,Color(INK,alpha))
	on.draw_string(FONT,at,"×%d"%count,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(GOLD,alpha))
