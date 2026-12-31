extends Button

# 설정과 메뉴 카드의 한 줄. 이름은 왼쪽, 상태는 오른쪽에 둔다.
# SWITCH는 켜고 끄는 줄, LINK는 다른 화면이나 창을 여는 줄, PICK은 오른쪽에 고르는 칸을 얹는 줄이다.
const Palette = preload("res://game/palette.gd")
const FONT = Palette.FONT
const INK := Palette.INK
const SIDE := 16.0
const PILL := Vector2(50,30)
enum Kind { SWITCH, LINK, PICK }
var kind: Kind
var title := ""
var note := ""
var state := ""
var on := false
var slide := 0.0   # 스위치 손잡이의 자리. 0은 끔, 1은 켬
var glide: Tween
static var fill := StyleBoxFlat.new()

func _init(what: Kind, name_text: String, note_text := "") -> void:
	kind = what
	title = name_text
	note = note_text
	focus_mode = Control.FOCUS_NONE
	clip_text = true
	custom_minimum_size.y = 68 if note!="" or kind==Kind.PICK else 56
	if kind==Kind.PICK:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	var empty := StyleBoxEmpty.new()
	for look in ["normal","hover","pressed","disabled"]:
		add_theme_stylebox_override(look,empty)
	# 글은 아래에서 직접 그린다. text에는 화면 읽기 프로그램이 읽을 말만 담는다.
	for look in ["font_color","font_hover_color","font_pressed_color","font_disabled_color","font_hover_pressed_color"]:
		add_theme_color_override(look,Color.TRANSPARENT)
	text = title

func show_state(value: String, name_text := title, note_text := note) -> void:
	state = value
	title = name_text
	note = note_text
	text = title if state=="" else title+"  "+state
	queue_redraw()

func turn(value: bool, still := true) -> void:
	on = value
	show_state("켬" if on else "끔")
	if glide:
		glide.kill()
	if still or not is_inside_tree():
		slide = float(on)
		return
	glide = create_tween()
	glide.tween_method(func(at: float): slide = at; queue_redraw(),slide,float(on),0.12)

func _draw() -> void:
	if get_index()>0:
		draw_rect(Rect2(SIDE,-1,size.x-2*SIDE,2),Palette.SOFT)
	if get_draw_mode() in [DRAW_PRESSED,DRAW_HOVER_PRESSED]:
		round_box(Rect2(4,4,size.x-8,size.y-8),Color(Palette.SOFT,0.7),14)
	var ink := Color(INK,0.55) if disabled else INK
	var middle := size.y/2
	write(title,SIDE,middle-(11.0 if note!="" else 0.0),19,ink)
	if note!="":
		write(note,SIDE,middle+13,15,Color(INK,0.72))
	var right := size.x-SIDE
	if kind==Kind.SWITCH:
		right -= PILL.x
		var pill := Rect2(Vector2(right,middle-PILL.y/2),PILL)
		round_box(pill,Palette.SOFT.darkened(0.14).lerp(Palette.GOLD,slide),15)
		draw_circle(Vector2(lerpf(pill.position.x+15,pill.end.x-15,slide),middle),11,Palette.LIGHT,true,-1.0,true)
		right -= 10
	elif kind==Kind.LINK and not disabled:
		right -= 8
		draw_polyline(PackedVector2Array([Vector2(right,middle-6),Vector2(right+6,middle),Vector2(right,middle+6)]),INK,2.5,true)
		right -= 12
	if state!="":
		write(state,right-FONT.get_string_size(state,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x,middle,17,ink)

func write(value: String, x: float, y: float, px: int, color: Color) -> void:
	draw_string(FONT,Vector2(x,y+px*0.36),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func round_box(rect: Rect2, color: Color, radius: int) -> void:
	fill.bg_color = color
	fill.set_corner_radius_all(radius)
	draw_style_box(fill,rect)
