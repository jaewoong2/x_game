extends Control

const Palette = preload("res://game/palette.gd")
const Round = preload("res://game/round.gd")
const TARGET := 24.0
const PITCH := 40.0
const MINT := Palette.MINT
const GOLD := Palette.BEAT_GOLD
const STAMP_MS := 165

var pattern := ""
var kinds := PackedStringArray()
var responding := false
var half_slots := 8
var progress := -1.0
var play: Round
var now := 0
var first_note := 0
var pitch := PITCH
var rail := StyleBoxFlat.new()
var stamp_at := -10000
var stamped_note := -1
var success := false
var still := false

func _init() -> void:
	rail.bg_color = Palette.NIGHT
	rail.border_color = Palette.PAPER
	rail.set_border_width_all(1)
	rail.set_corner_radius_all(12)

func stamp(ms: int, hit: bool, note_at: int) -> void:
	stamp_at = ms
	success = hit
	stamped_note = note_at

# 현재 차례의 자막은 기존 패턴을 쓴다. 점은 차례를 넘어 다음 타까지 한 줄로 흐른다.
func refresh(round_data: Round, ms: int, reduced: bool, start_ms: int) -> void:
	play = round_data
	now = ms
	still = reduced
	pitch = 32.0 if reduced or size.x<150 else PITCH
	var frame := play.frame_at(ms)
	var group := frame.group
	pattern = play.patterns[group] if group>=0 else ""
	kinds = play.kinds[group] if group>=0 else PackedStringArray()
	half_slots = play.bar_steps[group] if group>=0 else 8
	responding = frame.responding
	progress = -1.0
	if not visible:
		return
	var first := maxi(play.start,start_ms)
	first_note = play.note_times.bsearch(maxi(first,now-ceili(TARGET*play.beat_ms/pitch)))
	# 꾹의 시작점이 왼쪽으로 사라진 뒤에도 떼는 점까지 선을 남긴다.
	if first_note>0 and first_note<play.notes.size() and play.notes[first_note].kind=="up" and play.note_times[first_note-1]>=first:
		first_note -= 1
	# 놓쳤거나 일찍 뗀 꾹은 채우지 않는다. 자동 보기에서도 화면 시각을 따른다.
	if ms>=first and (not responding or play.watch or play.active>=0):
		var i := play.note_times.bsearch(ms)
		if i>0 and i<play.notes.size() and play.notes[i].kind=="up":
			var down := play.note_times[i-1]
			var elapsed := float(ms-down)
			if reduced and ms<play.note_times[i]:
				elapsed = floorf((elapsed+0.5)/play.step_ms)*play.step_ms
			progress = elapsed/(play.note_times[i]-down)
	queue_redraw()

# 판정 커서와 무관하게 음표의 절대 시각이 되면 정확히 흰 원을 지난다.
func x_at(at: int) -> float:
	return TARGET+(at-now)*pitch/play.beat_ms

func _draw() -> void:
	if not play or now>=play.ending_ms or play.fell_at>=0:
		return
	draw_style_box(rail,Rect2(Vector2.ZERO,size))
	var y := size.y/2
	var target := Vector2(TARGET,y)
	var right := size.x-10.0
	# 쉬는 박에도 같은 속도로 작은 눈금이 흐른다.
	var tick := TARGET-fposmod((now-play.intro_ms)/play.beat_ms,1.0)*pitch
	while tick<=right:
		if tick>=10:
			draw_line(Vector2(tick,y-3),Vector2(tick,y+3),Color(Palette.MIST,0.55),1.5,true)
		tick += pitch

	var contact := 0.0
	for j in range(first_note,play.notes.size()):
		var note := play.notes[j]
		var x := x_at(note.at)
		if x>right or note.at>=play.end:
			break
		if note.at<=now:
			contact = 1.0-smoothstep(0,100,now-note.at)
		var tint := GOLD if note.demo else MINT
		if note.kind=="down":
			var end := minf(right,x_at(play.note_times[j+1]))
			var begin := maxf(x,10.0)
			if end>begin:
				draw_line(Vector2(begin,y),Vector2(end,y),tint,5,true)
		var fade := smoothstep(6,18,x)*smoothstep(0,12,right-x)
		# 판정된 점을 도장 뒤로 흘려보내면 같은 박을 다시 치는 것처럼 보인다.
		if fade<=0 or (note.at==stamped_note and now>=stamp_at):
			continue
		var center := Vector2(x,y)
		draw_circle(center,7.5,Color(Palette.NIGHT,fade),true,-1,true)
		draw_circle(center,6,Color(tint,fade),true,-1,true)
		if note.kind=="up":
			draw_circle(center,3.5,Color(Palette.NIGHT,fade),true,-1,true)

	draw_circle(target,9,Palette.LIGHT,false,2+1.5*contact,true)
	if progress>0:
		draw_arc(target,7,-PI/2,TAU*progress-PI/2,48,MINT if responding else GOLD,2,true)
	var age := now-stamp_at
	if age>=0 and age<STAMP_MS and not play.watch:
		draw_stamp(target,age)

# 흰 원에만 찍는다. 바로 뒤의 점과 길게 누르는 선은 같은 속도로 계속 흐른다.
func draw_stamp(at: Vector2, age: int) -> void:
	var color := Palette.BEAT_GREEN if success else Palette.NEWS_RED
	var alpha := 1.0-smoothstep(95,STAMP_MS,age)
	var pop := 0.0 if still else 1.0-smoothstep(0,115,age)
	var radius := 9.0+3.0*pop
	# 다음 박이 들어오는 오른쪽은 비운다.
	if success and pop>0:
		for i in range(-1,2):
			var ray := Vector2.LEFT.rotated(i*0.56)
			var tip := at+ray*(21-3*pop)
			draw_line(tip-ray*5*pop,tip,Color(color,pop),2,true)
	draw_circle(at,radius+1.5,Color(Palette.LIGHT,alpha),true,-1,true)
	draw_circle(at,radius,Color(color,alpha),true,-1,true)
	if success:
		var ink := Color(Palette.NIGHT,alpha)
		draw_line(at+Vector2(-5,0),at+Vector2(-1,4),ink,3,true)
		draw_line(at+Vector2(-2,4),at+Vector2(5,-4),ink,3,true)
	else:
		for dx in [-4,4]:
			draw_line(at+Vector2(dx,-4),at-Vector2(dx,-4),Color(Palette.LIGHT,alpha),3,true)
