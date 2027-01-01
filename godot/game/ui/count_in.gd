extends Control

# 시각은 곡 기준이다. 프레임을 건너뛰거나 화면을 다시 만들어도 그 박만 그린다.
const Palette = preload("res://game/palette.gd")
const WORDS := ["COUNT_GO", "1", "2", "3", "COUNT_READY"]
const FONT = Palette.FONT
var text := ""
var remaining := 0
var size_px := 0
var color := Palette.LIGHT

# 음표와 같은 방식으로 박 경계를 ms로 반올림한다.
static func beats_left(left: int, beat: float) -> int:
	var n := 0
	while n<4 and left>roundi(n*beat):
		n += 1
	return n

func refresh(left: int, beat: float, reduced: bool) -> void:
	visible = left > -0.8*beat and left <= roundi(4*beat)
	if not visible:
		return
	remaining = beats_left(left,beat)
	var phase := (roundi(remaining*beat)-left)/beat
	var word := tr(WORDS[remaining])
	if text!=word:
		text = word
		accessibility_name = text
		size_px = 96 if remaining in [1,2,3] else 64
		if size.y<=60:
			size_px = roundi(size_px*0.5)
		elif size.y<100:
			size_px = roundi(size_px*0.8)
		size_px = preload("res://game/cutin.gd").fit(text,size.x-20,size_px)
		color = Palette.MINT if remaining==0 else Palette.LIGHT if remaining==4 else Palette.BEAT_GOLD
		queue_redraw()
	pivot_offset = size/2
	scale = Vector2.ONE if reduced else Vector2.ONE*(1.0+0.14*(1.0-smoothstep(0,0.36,phase)))
	modulate.a = 1.0 if reduced or remaining>0 else 1.0-smoothstep(0.5,0.8,phase)

func _draw() -> void:
	var base := Vector2(0,roundf(size.y/2+size_px*0.34))
	var align := HORIZONTAL_ALIGNMENT_CENTER
	draw_string_outline(FONT,base+Vector2(0,4),text,align,size.x,size_px,17,Palette.NIGHT)
	draw_string_outline(FONT,base,text,align,size.x,size_px,14,Palette.NIGHT)
	draw_string(FONT,base,text,align,size.x,size_px,color)
