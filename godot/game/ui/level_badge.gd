extends Control

const I18n = preload("res://game/i18n.gd")
const Palette = preload("res://game/palette.gd")
const HEIGHT := 28
const PX := 16
const PAD_X := 13
const ARROW := 18   # 누를 수 있을 때 글자 뒤에 놓는 화살표 자리
static var pill: StyleBoxFlat
var level: int
var label: String
var choosable: bool

# 입문은 태그보다 먼저 쉽다고 알린다. "가림"은 정규 방송 모두에 붙어 방송을 구분하지 못하므로 건너뛴다.
static func feature(info: Dictionary) -> String:
	if info.level>1:
		for tag in info.tags:
			if tag!=I18n.t("DIFF_TAG_COVER"):
				return tag
	return I18n.t(info.name)

static func caption(info: Dictionary) -> String:
	return "Lv.%d · %s"%[info.level,feature(info)]

static func style() -> StyleBoxFlat:
	if pill==null:
		pill = StyleBoxFlat.new()
		pill.bg_color = Palette.GOLD
		pill.set_corner_radius_all(HEIGHT/2)
	return pill

# said를 주면 방송의 특징 대신 고른 난이도를 적는다.
func _init(info: Dictionary, said := "", can_choose := false) -> void:
	level = info.level
	label = "Lv.%d · %s"%[level,said] if said else caption(info)
	choosable = can_choose
	accessibility_name = tr("LEVEL_A11Y").format({"name":label})
	var label_width := Palette.FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,PX).x
	custom_minimum_size = Vector2(ceilf(label_width+PAD_X*2+(ARROW if choosable else 0)),HEIGHT)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var w := custom_minimum_size.x
	draw_style_box(style(),Rect2(0,0,w,HEIGHT))
	draw_string(Palette.FONT,Vector2(PAD_X,20),label,HORIZONTAL_ALIGNMENT_LEFT,-1,PX,Palette.INK)
	if choosable:
		var x := w-PAD_X-10
		draw_polyline(PackedVector2Array([Vector2(x,12),Vector2(x+5,17),Vector2(x+10,12)]),Palette.INK,2.5,true)
