extends Control

const I18n = preload("res://game/i18n.gd")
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
const TOP := 30.0
const BOTTOM_PAD := 22.0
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
		return I18n.t("NEWS_COOP").format({"a":int(stats.p1_hits), "b":int(stats.p1_total), "c":int(stats.p2_hits), "d":int(stats.p2_total)})
	if r.exact==r.total:
		return I18n.t("NEWS_ALL_EXACT").format({"name":show_short})
	if r.rating >= 90.0:
		return I18n.t("NEWS_ENDING_SEEN").format({"name":show_short})
	if worst >= 0:
		return I18n.t("NEWS_PRACTICE_BAR").format({"n":int(worst+1)})
	return I18n.t("NEWS_SHOW_DONE").format({"name":show_short})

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
	# 언어마다 제목 길이가 달라 바로 뒤에 이어 적는다.
	var after := maxf(88,24+FONT.get_string_size(tr("RESULT_BAR_CHART"),HORIZONTAL_ALIGNMENT_LEFT,-1,13).x)
	draw_string(FONT,Vector2(12,18),tr("RESULT_BAR_CHART"),HORIZONTAL_ALIGNMENT_LEFT,-1,13,PAPER)
	if relay:
		for player in 2:
			draw_string(FONT,Vector2(after+2+player*54,18),"%dP"%(player+1),HORIZONTAL_ALIGNMENT_LEFT,-1,14,PLAYERS[player])
	elif peak_bar >= 0:
		draw_circle(Vector2(after,14),4.0,GOLD,false,1.8,true)
		draw_string(FONT,Vector2(after+8,18),tr("GRAPH_BEST").format({"n":int(peak_bar+1)}),HORIZONTAL_ALIGNMENT_LEFT,-1,12,GOLD)
	var tag := tr("GRAPH_PRACTICE").format({"n":int(worst_bar+1)}) if worst_bar >= 0 else tr("GRAPH_ALL_EXACT")
	var tag_col := RED if worst_bar >= 0 else GOLD
	if worst_bar >= 0:
		var tw := FONT.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
		draw_circle(Vector2(size.x-12-tw-8,14),4.0,RED,false,1.8,true)
	draw_string(FONT,Vector2(0,18),tag,HORIZONTAL_ALIGNMENT_RIGHT,size.x-12,13,tag_col)
	var bottom := size.y - BOTTOM_PAD
	var mid_y := lerpf(bottom,TOP,0.5)
	for ref in [[TOP,"100%"],[mid_y,"50%"],[bottom,"0%"]]:
		draw_line(Vector2(SIDE,ref[0]),Vector2(size.x-SIDE,ref[0]),Color(PAPER,0.16 if ref[1]=="50%" else 0.24),1.0)
	draw_string(FONT,Vector2(SIDE,mid_y-3),"50%",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color(PAPER,0.52))
	var line := PackedVector2Array()
	for i in points.size():
		var x := SIDE + (size.x-2*SIDE)*i/maxi(1,points.size()-1)
		var y := lerpf(bottom,TOP,clampf(points[i]/100.0,0.0,1.0))
		line.append(Vector2(x,y))
	if line.size() >= 2:
		draw_polyline(line,Color(PAPER,0.8),2.0,true)
	for i in line.size():
		draw_circle(line[i],4.0 if relay else 2.5,PLAYERS[i%2] if relay else PAPER,true,-1,true)
	if peak_bar >= 0 and peak_bar < line.size():
		draw_circle(line[peak_bar],6.5,GOLD,false,2.0,true)
	if worst_bar >= 0 and worst_bar < line.size():
		draw_circle(line[worst_bar],7.0,RED,false,2.0,true)
	if points.size() >= 2:
		var mid_i := points.size()/2
		for idx in [0,mid_i,points.size()-1]:
			var label := tr("GRAPH_BAR").format({"n":int(idx+1)}) if idx==0 or idx==points.size()-1 else str(idx+1)
			var align := HORIZONTAL_ALIGNMENT_LEFT if idx==0 else (HORIZONTAL_ALIGNMENT_RIGHT if idx==points.size()-1 else HORIZONTAL_ALIGNMENT_CENTER)
			var room := maxf(36,FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+2)
			var lx := SIDE if idx==0 else (line[idx].x-room if idx==points.size()-1 else line[idx].x-18)
			draw_string(FONT,Vector2(lx,size.y-6),label,align,room if idx!=mid_i else 36.0,11,Color(PAPER,0.62))
