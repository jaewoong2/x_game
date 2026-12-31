extends Control

const Palette = preload("res://game/palette.gd")

const Round = preload("res://game/round.gd")
const INK := Palette.INK
const MINT := Palette.MINT
const GOLD := Palette.BEAT_GOLD
var pattern := ""
var step := -1
var progress := -1.0
var kinds := PackedStringArray()
var responding := false
var half_slots := 8   # 한 차례 반 박 수: 기본 8(4박), 2박 핑퐁 앙코르는 4(2박)

# 한 칸은 한 박이다. 엇박은 두 점 사이에, 누르고 떼는 쌍은 선으로 표시한다.
func show_pattern(value: String, ms: int, actions: PackedStringArray, mine: bool, trace: bool, reduced: bool, step_ms := 250.0, intro_ms := 2000, slots := 8, local_override := -1.0, window_ms := Round.WINDOW) -> void:
	var half := float(slots) * step_ms
	var local := local_override if local_override >= 0.0 else fposmod(float(ms - intro_ms), half)
	var next := mini(slots - 1, int(floor(local / step_ms)))
	var fill := -1.0
	var start := actions.find("down")
	if trace and start>=0:
		var down := int(value[start]) * step_ms
		var up := int(value[start+1]) * step_ms
		if local>=down and local<=up+window_ms:
			# 동작 줄이기에서도 길이를 알 수 있도록 반 박씩 채운다.
			var position_ms := next * step_ms if reduced else local
			fill = minf(1.0, (position_ms - down) / (up - down))
	if value == pattern and next == step and fill == progress and actions == kinds and mine == responding and slots == half_slots:
		return
	pattern = value
	step = next
	progress = fill
	kinds = actions
	responding = mine
	half_slots = slots
	queue_redraw()

func point(slot: int) -> Vector2:
	if half_slots == 4:
		return Vector2(27 + slot * 24, 10)
	return Vector2(11+slot*16,10)

func _draw() -> void:
	var tint := MINT if responding else GOLD
	for beat in half_slots / 2:
		var center := point(beat*2)
		draw_circle(center,3,Color.WHITE,true,-1,true)
		draw_circle(center,2,INK,true,-1,true)
	if pattern.is_empty():
		return
	var cursor := point(step if pattern.contains(str(step)) else step-step%2)
	for i in range(pattern.length()-1):
		if kinds[i]=="down":
			var a := point(int(pattern[i]))
			var b := point(int(pattern[i+1]))
			draw_line(a,b,INK,6,true)
			draw_line(a,b,tint,3,true)
			if progress>=0:
				cursor = a.lerp(b,progress)
				draw_line(a,cursor,Color.WHITE,5,true)
	for i in pattern.length():
		var center := point(int(pattern[i]))
		draw_circle(center,6.5,INK,true,-1,true)
		draw_circle(center,5,tint,true,-1,true)
		if kinds[i]=="up":
			draw_circle(center,3,INK,true,-1,true)
	if progress>=0 and progress<1:
		draw_circle(cursor,4,Color.WHITE,true,-1,true)
	draw_circle(cursor,8.5,INK,false,3.4,true)
	draw_circle(cursor,8.5,Color.WHITE,false,1.6,true)
