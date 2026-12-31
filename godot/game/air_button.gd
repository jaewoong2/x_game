extends Button

# 작은 아이콘 주위까지 손가락으로 누를 수 있다.
enum Icon { SOUND, MUTED, PAUSE, STICKER, GEAR, SHARE, PLAY, TV, RETRY, HEART }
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
	accessibility_name = ["소리 끄기", "소리 켜기", "일시정지", "스티커 앨범", "설정", "속보 이미지 만들기", "계속하기", "방송 선택", "처음부터", "좋아요"][kind]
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
	draw_texture_rect_region(ART,Rect2(-16,-16,32,32),Rect2(CELLS[icon_kind]*CELL,Vector2.ONE*CELL),ink)
	draw_set_transform(Vector2.ZERO)
