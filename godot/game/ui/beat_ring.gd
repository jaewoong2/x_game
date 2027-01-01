extends Control

# 화면 어디를 눌러도 된다. 한 자리에서 다음 동작 하나만 예고한다.
const Round = preload("res://game/round.gd")
const Palette = preload("res://game/palette.gd")
const TARGET := 22.0
const CONTACT_MS := 65

var action := ""
var radius := TARGET
var fill := -1.0
var counting := false

func refresh(play: Round, ms: int, reduced: bool, start_ms: int) -> void:
	visible = prepare(play,ms,reduced,start_ms)
	if visible:
		queue_redraw()

func prepare(play: Round, ms: int, reduced: bool, start_ms: int) -> bool:
	if play.fell_at>=0 or ms>=play.ending_ms:
		return false
	# 자동 보기에서는 소리가 앞서 재생된다. 판정 커서 대신 화면 시각을 쓴다.
	var i := play.note_times.bsearch(maxi(start_ms,ms-CONTACT_MS))
	if i>=play.notes.size():
		return false
	var note := play.notes[i]
	var due: int = note.at-ms
	if note.demo:
		return false
	var lead := play.beat_ms
	if i>0:
		# 반 박 연타도 앞 원이 닫히자마자 다음 원이 바깥에서 출발한다.
		lead = minf(lead,note.at-play.note_times[i-1]-CONTACT_MS)
	fill = -1.0
	if note.kind=="up":
		# 꾹을 놓치거나 손을 먼저 뗐다면 떼기 신호를 보내지 않는다.
		if not play.watch and play.active!=i-1 and note.hit<0:
			return false
		var down := play.note_times[i-1]
		fill = clampf(float(ms-down)/(note.at-down),0,1)
		action = "떼!" if due<=note.window_ms else "꾹"
	elif due>=lead:
		return false
	else:
		action = "꾹" if note.kind=="down" else "톡"
	var remaining := clampf(due/lead,0,1)
	counting = ms<start_ms
	# 동작 줄이기에서도 접점은 유지하고 이동 거리만 줄인다.
	radius = TARGET + (17.0 if reduced else 29.0)*remaining
	modulate.a = 1.0 if counting or fill>=0 else smoothstep(0.0,0.15,1.0-remaining)
	return true

func _draw() -> void:
	var at := size/2
	var ink := Palette.INK
	var color := Palette.BEAT_GOLD if action=="톡" else Palette.MINT
	var contact := radius==TARGET
	draw_circle(at,TARGET,color if contact else Palette.LIGHT,true,-1,true)
	draw_circle(at,TARGET,ink,false,8 if fill>=0 else 4,true)
	if fill>0:
		draw_arc(at,TARGET,-PI/2,TAU*fill-PI/2,48,color,4,true)
	draw_circle(at,radius,ink,false,8,true)
	draw_circle(at,radius,color,false,4,true)
	draw_string(Palette.FONT,at+Vector2(-TARGET,8),action,HORIZONTAL_ALIGNMENT_CENTER,TARGET*2,22,ink)
