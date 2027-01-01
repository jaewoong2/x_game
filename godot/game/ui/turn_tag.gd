extends Control

const Palette = preload("res://game/palette.gd")

# 지금 누구 차례인지 알리는 이름표. 시범은 남색, 내 차례는 산호색이다. 단추가 아니라 눌리지 않는다.
const FONT = Palette.FONT
const NIGHT := Palette.NIGHT
const RED := Palette.RED
const PAPER := Palette.PAPER
var text := ""
var mine := false
var small := false    # 박자 점을 켜면 그 위에 들어가도록 줄인다.
var compact := false  # 교대 방송에서 콤보 오른쪽에 들어가는 이름표
var dark := false     # 제작실처럼 위쪽이 어두우면 남색 대신 아이보리로 칠한다.
var axis := 210.0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func show_turn(value: String, my_turn: bool, center: float) -> void:
	if value==text and my_turn==mine and center==axis:
		return
	text = value
	mine = my_turn
	axis = center
	accessibility_name = value
	var px := font_px()
	var pad := 9 if compact else 16 if small else 22
	size = Vector2(2*ceilf(FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2+pad),34 if small else 42)
	position = Vector2(axis-size.x/2,5 if small else 11)
	pivot_offset = size/2
	queue_redraw()

func font_px() -> int:
	if compact:
		return preload("res://game/cutin.gd").fit(text,68,17)
	return preload("res://game/cutin.gd").fit(text,190,21 if small else 27)

func _draw() -> void:
	var fill := RED if mine else PAPER if dark else NIGHT
	var r := size.y/2
	draw_rect(Rect2(r,0,size.x-2*r,size.y),fill)
	for x in [r,size.x-r]:
		draw_circle(Vector2(x,r),r,fill,true,-1,true)
	draw_string(FONT,Vector2(0,r+font_px()*0.36),text,HORIZONTAL_ALIGNMENT_CENTER,size.x,font_px(),NIGHT if dark and not mine else PAPER)
