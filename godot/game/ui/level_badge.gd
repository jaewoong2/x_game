extends Control

const Palette = preload("res://game/palette.gd")
const HEIGHT := 22
var level: int
var label: String

static func caption(info: Dictionary) -> String:
	return "Lv.%d · %s"%[info.level,info.name if info.tags.is_empty() else info.tags[0]]

func _init(info: Dictionary) -> void:
	level = info.level
	label = caption(info)
	accessibility_name = "난이도 "+label
	custom_minimum_size = Vector2(46+Palette.FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x,HEIGHT)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	for i in 5:
		var bar := Rect2(i*8,4,6,14)
		draw_rect(bar,Palette.INK)
		if i>=level:
			draw_rect(bar.grow(-1.5),Palette.GOLD)
	draw_string(Palette.FONT,Vector2(46,17),label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Palette.INK)
