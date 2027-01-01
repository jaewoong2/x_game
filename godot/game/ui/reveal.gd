extends Control

# 결과가 나타나는 순서. 숫자가 오르며 별을 하나씩 켜고, 멈추는 순간 TV 속 그림이 튀어나온다.
# 화면은 result_view가 다 만들어 둔 뒤라 언제 끊겨도 결과는 그대로 남는다. 단추도 처음부터 눌린다.
const Palette = preload("res://game/palette.gd")
const Records = preload("res://game/records.gd")
const Confetti = preload("res://game/confetti.gd")
const FONT = Palette.FONT
const SHADOW := Color(0.18,0.1,0.04,0.22)   # 앨범에서 아직 못 받은 스티커와 같은 실루엣
const MARKS := [Records.NEXT,Records.STICKER,Records.ENDING]
# 결과 음악에서 음이 울리는 때(ms). 별은 앞의 음에, 숫자는 마지막 음에 맞춘다.
const NOTES := {"perfect":[240,500,880,1380], "win":[240,500,880,1120], "fine":[240,500,740,1000], "lose":[260,520,820], "doom":[660,1020]}
const GUARD := 350.0   # 박자를 치던 손가락이 연출을 바로 넘기지 않게 기다리는 시간

var game: BroadcastGame
var steps: Array[Vector2] = []   # 시각과 그때의 숫자
var stop := 0.0                  # 숫자가 멈추는 때
var figure := ""
var sad := false
var party := false
var age := 0.0
var landed := false

func _init(owner: BroadcastGame, song: String, rating: float) -> void:
	game = owner
	mouse_filter = MOUSE_FILTER_IGNORE
	figure = game.hud.score.text
	var notes: Array = NOTES[song]
	stop = notes.back()
	steps.append(Vector2.ZERO)
	if game.hud.has("stars"):
		var won: int = game.hud.stars.stars
		for i in won:
			steps.append(Vector2(notes[notes.size()-1-won+i],MARKS[i]))
		sad = rating<Records.NEXT
		party = rating>=100
	steps.append(Vector2(stop,figure.to_float()))

func _ready() -> void:
	show_at()

func _process(delta: float) -> void:
	age += minf(delta,0.05)*1000
	show_at()

func _input(event: InputEvent) -> void:
	var pressed: bool = event.is_pressed() and not event.is_echo() and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey)
	if pressed and age>GUARD and age<stop:
		age = stop
		show_at()

# 부딪힌 뒤 커졌다가 두어 번 되튀며 제 크기로 돌아온다.
static func spring(since: float, high: float) -> float:
	return 1.0 if since<0 else 1+high*exp(-since*0.008)*cos(since*0.021)

func count() -> float:
	for i in range(1,steps.size()):
		if age<steps[i].x:
			var u := (age-steps[i-1].x)/(steps[i].x-steps[i-1].x)
			return lerpf(steps[i-1].y,steps[i].y,1-pow(1-u,1.6))
	return steps.back().y

func show_at() -> void:
	var after := age-stop
	if after>=0 and not landed:
		landed = true
		if party:
			var confetti := game.kit.put(Confetti.new(),Rect2(Vector2.ZERO,game.board.size))
			if game.hud.has("photo_toast"):
				game.ui.move_child(confetti,game.hud.photo_toast.get_index())
	number(after)
	if game.hud.has("stars"):
		for i in game.hud.stars.stars:
			game.hud.stars.ages[i] = age-steps[i+1].x
		game.hud.stars.ages[3] = after
		game.hud.stars.queue_redraw()
	picture(after)
	caption(after)
	game.wall.throb(exp(-after*0.004) if after>=0 else 0.0)

func number(after: float) -> void:
	var score: Label = game.hud.score
	var unit: Label = game.hud.unit
	score.text = figure if after>=0 else str(floori(count()))
	var wide := FONT.get_string_size(score.text,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x
	unit.position.x = score.position.x+wide+4
	# 낮은 점수는 왼쪽 아래를 축으로 털썩 기운다.
	var pivot := Vector2(0 if sad else wide/2,score.size.y*0.75)
	for node in [score,unit]:
		node.pivot_offset = score.position+pivot-node.position
		node.scale = Vector2.ONE*spring(after,0.12 if sad else 0.32)
		node.rotation = deg_to_rad(6*(1-exp(-after*0.009)*cos(after*0.016))) if sad and after>0 else 0.0

func picture(after: float) -> void:
	if not game.hud.has("prize"):
		return
	var prize: Control = game.hud.prize
	prize.pivot_offset = prize.size/2
	if after<0:
		# 무엇이 나올지 실루엣만 보여 주며 점점 크게 들썩인다.
		# TV를 가득 채운 특별 엔딩은 불 꺼진 장면으로 두었다가 켠다.
		prize.modulate = Palette.NIGHT if game.hud.has("scene") else SHADOW
		prize.rotation = 0.0 if game.hud.has("scene") else deg_to_rad(5*age/stop*sin(age*0.03))
		return
	prize.modulate = Palette.NIGHT.lerp(Color.WHITE,clampf(after/160,0,1)) if game.hud.has("scene") else Color.WHITE
	if not game.hud.has("scene"):
		prize.scale = Vector2.ONE*spring(after,0.34)
		prize.rotation = 0.0 if sad else deg_to_rad(2.2*sin(after*0.0026))

# 방송 자막처럼 왼쪽부터 써진다. 새로 얻은 것이 있으면 노란 줄이 먼저 그어진다.
func caption(after: float) -> void:
	if game.hud.has("peek"):
		var peek: Button = game.hud.peek
		peek.visible = after>=300
		peek.modulate.a = smoothstep(300,460,after)
	if game.hud.has("tape"):
		game.hud.tape.scale.x = smoothstep(60,320,after)
	if game.hud.has("line"):
		game.hud.line.visible_ratio = clampf((after-120)/360,0,1)
	for key in ["tune","finale","guide_retry"]:
		if game.hud.has(key):
			game.hud[key].modulate.a = clampf((after-120)/200,0,1)
