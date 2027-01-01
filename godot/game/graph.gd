extends Control

const Palette = preload("res://game/palette.gd")

# 결과 화면에 구간별 성공률 꺾은선 그래프를 그린다.
# 최고 콤보(금색)와 추천 구간(산호색)을 표시하고, 누르면 가장 가까운 구간을 연습한다. 윗줄의 글자는 추천 구간이다.
signal jump_practice(bar: int)

const FONT = Palette.FONT
const NIGHT := Palette.NIGHT
const PAPER := Palette.LIGHT
const GOLD := Palette.GOLD
const RED := Palette.RED


const PLAYERS := [Color("7ce6d3"),Color("ffb0ad")]
var relay := false
var points: Array[float] = []
var peak_bar := -1
var worst_bar := -1

const SIDE := 14.0
const TOP := 28.0
var box := StyleBoxFlat.new()

func setup(stats: Dictionary, coop := false) -> void:
	relay = coop
	points = stats.points
	peak_bar = stats.peak_bar
	worst_bar = stats.worst_bar
	mouse_filter = MOUSE_FILTER_STOP if worst_bar >= 0 else MOUSE_FILTER_IGNORE
	queue_redraw()

static func headline(show_short: String, r: Dictionary, worst: int, coop := false, stats := {}) -> String:
	if coop and stats.has("p1_total"):
		return "[2인 생방송] 1P %d/%d · 2P %d/%d"%[stats.p1_hits, stats.p1_total, stats.p2_hits, stats.p2_total]
	if r.exact==r.total:
		return "%s의 모든 박자를 정확히 맞혔어요!"%show_short
	if r.rating >= 90.0:
		return "%s 특별 엔딩을 봤어요!"%show_short
	if worst >= 0:
		return "기록 보기에서 %d구간을 연습해 보세요"%(worst+1)
	return "%s 방송을 마쳤어요"%show_short

func _gui_input(event) -> void:
	if worst_bar < 0:
		return
	var clicked: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var touched: bool = event is InputEventScreenTouch and event.pressed
	if clicked or touched:
		jump_practice.emit(bar_at(event.position))
		accept_event()

func bar_at(at: Vector2) -> int:
	if at.y<TOP-4 or points.size()<2:
		return worst_bar
	return clampi(roundi((at.x-SIDE)/(size.x-2*SIDE)*(points.size()-1)),0,points.size()-1)

func _draw() -> void:
	box.bg_color = NIGHT
	box.set_corner_radius_all(12)
	draw_style_box(box,Rect2(Vector2.ZERO,size))
	if points.is_empty():
		return
	# 글과 점 사이 여백은 100%에서도 유지한다.
	var peak := "   최고 콤보 %d구간"%(peak_bar+1) if peak_bar >= 0 else ""
	draw_string(FONT,Vector2(12,17),"구간 성공률"+("" if relay else peak),HORIZONTAL_ALIGNMENT_LEFT,-1,13,PAPER)
	if relay:
		for player in 2:
			draw_string(FONT,Vector2(90+player*54,17),"%dP"%(player+1),HORIZONTAL_ALIGNMENT_LEFT,-1,14,PLAYERS[player])
	var tag := "%d구간 연습  >"%(worst_bar+1) if worst_bar >= 0 else "모든 박 정확!"
	draw_string(FONT,Vector2(0,17),tag,HORIZONTAL_ALIGNMENT_RIGHT,size.x-12,13,GOLD)
	var bottom := size.y - 10.0
	var line := PackedVector2Array()
	for i in points.size():
		var x := SIDE + (size.x-2*SIDE)*i/maxi(1,points.size()-1)
		var y := lerpf(bottom,TOP,clampf(points[i]/100.0,0.0,1.0))
		line.append(Vector2(x,y))
	draw_line(Vector2(14,bottom),Vector2(size.x-14,bottom),Color(PAPER,0.25),1.0)
	if line.size() >= 2:
		draw_polyline(line,Color(PAPER,0.8),2.0,true)
	for i in line.size():
		draw_circle(line[i],4.0 if relay else 2.5,PLAYERS[i%2] if relay else PAPER,true,-1,true)
	if peak_bar >= 0 and peak_bar < line.size():
		draw_circle(line[peak_bar],6.5,GOLD,false,2.0,true)
	if worst_bar >= 0 and worst_bar < line.size():
		draw_circle(line[worst_bar],7.0,RED,false,2.0,true)
