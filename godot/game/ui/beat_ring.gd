extends Control

# 화면 어디를 눌러도 된다. 한 자리에서 다음 동작 하나만 예고한다.
const Round = preload("res://game/round.gd")
const Palette = preload("res://game/palette.gd")
const Strokes = preload("res://game/strokes.gd")
const Track = Strokes.Track
const Cutin = preload("res://game/cutin.gd")
enum Action { TAP, HOLD, RELEASE }
const WORDS := ["RING_TAP","RING_HOLD","RING_RELEASE"]
const TARGET := 22.0
const CONTACT_MS := 65
const LEAD := 2.0      # 몇 박 전부터 다가오는지
const REACH := 48.0    # 그동안 줄어드는 거리
const NEXT := 2        # 뒤따라오는 원의 수

var action := Action.TAP
var room := -1         # 긋는 방에서는 글자 대신 움직일 쪽을 화살표로 보인다.
var way := 1.0
var radius := TARGET
var fill := -1.0
var counting := false
var later: Array[Dictionary] = []   # 다음에 올 원 {radius, hold, alpha}
var pulse := 0.0       # 정박마다 1에서 0으로 잦아든다. 쉬는 박에도 박을 짚는다.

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
	# 연타에서도 예고가 짧아지지 않게, 뒤따르는 원은 앞 원과 함께 흐리게 보인다.
	var lead := play.beat_ms*LEAD
	var reach := REACH*(0.55 if reduced else 1.0)
	later.clear()
	for j in range(i+1,mini(i+1+NEXT,play.notes.size())):
		var after := play.notes[j]
		var wait: float = (after.at-ms)/lead
		if after.demo or wait>=1:
			break
		later.append({"radius":TARGET+reach*wait,"hold":after.kind!="tap","alpha":0.5*smoothstep(0.0,0.3,1.0-wait)})
	room = note.get("ch",room)
	way = Strokes.toward(note)
	var phase := fposmod((ms-play.intro_ms)/play.beat_ms,1.0)
	pulse = 0.0 if reduced else (1-phase)*(1-phase)
	fill = -1.0
	if note.kind=="up":
		# 꾹을 놓치거나 손을 먼저 뗐다면 떼기 신호를 보내지 않는다.
		if not play.watch and play.active!=i-1 and note.hit<0:
			return false
		var down := play.note_times[i-1]
		fill = clampf(float(ms-down)/(note.at-down),0,1)
		action = Action.RELEASE if due<=note.window_ms else Action.HOLD
	elif due>=lead:
		return false
	else:
		action = Action.HOLD if note.kind=="down" else Action.TAP
	var remaining := clampf(due/lead,0,1)
	counting = ms<start_ms
	# 동작 줄이기에서도 접점은 유지하고 이동 거리만 줄인다.
	radius = TARGET + reach*remaining
	modulate.a = 1.0 if counting or fill>=0 else smoothstep(0.0,0.15,1.0-remaining)
	if i>0 and play.notes[i-1].demo:
		# 시범이 끝난 자리에서 반쯤 줄어든 원이 갑자기 튀어나오지 않게 한다.
		modulate.a *= smoothstep(0.0,80.0,ms-play.note_times[i-1]-CONTACT_MS)
	return true

func _draw() -> void:
	var at := size/2
	var ink := Palette.INK
	var color := Palette.BEAT_GOLD if action==Action.TAP else Palette.MINT
	var contact := radius==TARGET
	for ring in later:
		draw_circle(at,ring.radius,Color(Palette.MINT if ring.hold else Palette.BEAT_GOLD,ring.alpha),false,3,true)
	draw_circle(at,TARGET+2.5+3.5*pulse,Color(Palette.LIGHT,0.75*pulse),false,5,true)
	draw_circle(at,TARGET,color if contact else Palette.LIGHT,true,-1,true)
	draw_circle(at,TARGET,ink,false,8 if fill>=0 else 4,true)
	if fill>0:
		draw_arc(at,TARGET,-PI/2,TAU*fill-PI/2,48,color,4,true)
	draw_circle(at,radius,ink,false,8,true)
	draw_circle(at,radius,color,false,4,true)
	# 탭은 원이 닿는 순간에만 글자를 보여 준다. 준비음과 입력을 구별한다.
	if Strokes.room(room) and (action!=Action.HOLD or room==Track.CAMERA and fill<0):
		arrow(at,ink)
	elif Strokes.room(room):
		word(tr("RING_FREEZE") if room==Track.CAMERA else tr("RING_GRAB"),at,19,ink)
	elif action==Action.TAP and not contact:
		draw_circle(at,4.0,ink,true,-1,true)
	else:
		word(tr(WORDS[action]),at,22,ink)

# 원 안에 들어갈 만큼만 줄인다.
func word(value: String, at: Vector2, px: int, ink: Color) -> void:
	px = Cutin.fit(value,TARGET*2-10,px)
	draw_string(Palette.FONT,at+Vector2(-TARGET,px*0.36),value,HORIZONTAL_ALIGNMENT_CENTER,TARGET*2,px,ink)

# 카메라실은 달아나는 쪽, 편집실은 위아래(장면을 던질 때는 비스듬히)
func arrow(at: Vector2, ink: Color) -> void:
	var to := Vector2(way,0)
	if room==Track.EDIT:
		to = Vector2(way,-1).normalized() if action==Action.RELEASE else Vector2(0,way)
	var tip := at+to*12
	var wing := to.orthogonal()*7
	draw_line(at-to*12,tip,ink,5,true)
	draw_polyline(PackedVector2Array([tip-to*8+wing,tip,tip-to*8-wing]),ink,5,true)
