extends Button

# 작은 아이콘 주위까지 손가락으로 누를 수 있다.
enum Icon { SOUND, MUTED, PAUSE, STICKER, GEAR, SHARE, PLAY, TV, RETRY, HEART, TODAY }
const ART = preload("res://art/tv/icons.png")
# 아이콘 그림은 4열 3행이고 흰색이라 글자색으로 물들인다.
const CELLS := {
	Icon.STICKER:Vector2(0,0), Icon.SOUND:Vector2(1,0), Icon.MUTED:Vector2(2,0), Icon.GEAR:Vector2(3,0),
	Icon.SHARE:Vector2(2,1), Icon.PAUSE:Vector2(3,1),
	Icon.PLAY:Vector2(0,2), Icon.TV:Vector2(1,2), Icon.RETRY:Vector2(2,2), Icon.HEART:Vector2(3,2),
}
const CELL := 128.0
var nudge := 0.0   # 옆에 글자를 둘 때 아이콘을 옮긴다.
var icon_kind: Icon
var ink: Color

func set_kind(kind: Icon) -> void:
	icon_kind = kind
	accessibility_name = [tr("ICON_MUTE"), tr("ICON_UNMUTE"), tr("ICON_PAUSE"), tr("ICON_ALBUM"), tr("ICON_SETTINGS"), tr("ICON_SHARE"), tr("ICON_RESUME"), tr("UI_CHANNELS"), tr("ICON_RESTART"), tr("ICON_LIKE"), tr("ICON_TODAY")][kind]
	queue_redraw()

func _init(kind: Icon, color: Color) -> void:
	set_kind(kind)
	ink = color
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	focus_mode = FOCUS_NONE
	flat = true
	var empty := StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","disabled"]:
		add_theme_stylebox_override(state,empty)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func _draw() -> void:
	var k := 0.88 if button_pressed else 1.0
	draw_set_transform(size/2+Vector2(nudge,0),0,Vector2.ONE*k)
	if icon_kind==Icon.TODAY:
		# 달력 안에 재생 표시. 나머지 아이콘과 같은 크기와 색을 쓴다.
		var edge := StyleBoxFlat.new()
		edge.bg_color = ink
		edge.set_corner_radius_all(4)
		draw_style_box(edge,Rect2(-11,-9,22,20))
		for x in [-6,6]:
			draw_line(Vector2(x,-11),Vector2(x,-7),ink,3,true)
			draw_circle(Vector2(x,-11),1.5,ink,true,-1,true)
		var cut := preload("res://game/palette.gd").NIGHT
		draw_line(Vector2(-11,-3),Vector2(11,-3),cut,2,true)
		draw_colored_polygon(PackedVector2Array([Vector2(-2,-0.5),Vector2(5,3.5),Vector2(-2,7.5)]),cut)
	else:
		draw_texture_rect_region(ART,Rect2(-16,-16,32,32),Rect2(CELLS[icon_kind]*CELL,Vector2.ONE*CELL),ink)
	draw_set_transform(Vector2.ZERO)
