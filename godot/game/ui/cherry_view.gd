extends RefCounted

const Palette = preload("res://game/palette.gd")
const Difficulty = preload("res://game/difficulty.gd")
const LevelBadge = preload("res://game/ui/level_badge.gd")
const Round = preload("res://game/round.gd")
const Cherry = Round.Cherry
const Session = preload("res://game/session.gd")
const Stage = preload("res://game/stage.gd")
const Track = preload("res://game/show_catalog.gd").Track
const AirButton = preload("res://game/air_button.gd")
const EDGE := 36.0  # 방송 선택과 같은 세로선
const GAP := 12.0
const DEMO := Vector2(244,600)   # TV에 비출 무대의 윗변과 무대 전체 높이
const STILL := 2900   # 동작 줄이기에서 멈춰 둘 시각. 오른쪽 끌기 직전이다.
const LESSONS := ["CHERRY_LESSON_DRAG","CHERRY_LESSON_TOSS","CHERRY_LESSON_SHAKE"]   # 첫 세 구간과 순서가 같다.

var game: BroadcastGame
var result := {}
var demo: Round
var previous_kind := Session.Kind.STANDARD
var previous_channel: int = Track.PUDDING

func _init(owner: BroadcastGame) -> void:
	game = owner

func open(summary := {}) -> void:
	# 시범과 연습을 마치면 다시 이 화면으로 온다. 처음 들어온 채널만 기억한다.
	if not game.cherry_mode:
		previous_kind = game.session.kind
		previous_channel = game.channel
		game.channel = Track.PUDDING
	result = summary
	game.session.kind = Session.Kind.CHERRY
	game.screen = Session.Mode.CHERRY
	game.refresh_ui()
	game.menu_view.menu_music()

func close(to_home := false) -> void:
	game.session.kind = previous_kind
	game.channel = previous_channel
	if to_home:
		game.menu_view.home(game.picked())
	else:
		game.editions.extras()

func finish() -> void:
	if game.play.watch:
		open()
		return
	var r := game.play.result()
	game.Achievements.take(game.records,game.play,r)
	game.records.save()
	open(r)
	game.photos.notify(game.photos.evaluate())
	game.tickets.prompt_if_empty(0.55)

# 방송 선택, 결과와 같은 TV를 쓴다. 동작은 글 대신 TV 속 시범과 한 줄 안내로 보여 준다.
func menu() -> void:
	var kit := game.kit
	var at := kit.tv_place()
	show_demo()
	var k: float = 420.0/game.marks.tv[0]
	var middle: float = at.y+(game.marks.dial[1]-20)*k
	var again := not result.is_empty()
	var row: float = game.result_view.action_y(at) if again else at.y+game.marks.tv[1]*k+24
	var badge := LevelBadge.new(Difficulty.analyze(game.show_data(),{"cherry":true,"solo":true}))
	var right := 420-EDGE-badge.custom_minimum_size.x
	var center := kit.header_y()+25 if again else 31.0
	if again:
		game.result_view.tv_header(at,tr("CHERRY_SHOW"),tr("EXTRAS_TITLE"))
		score(middle)
	else:
		kit.tv_body(at)
		kit.side_words(tr("CHERRY_HEADER"),31,18,Palette.MIST).size.x = right-EDGE-GAP
		lessons(middle)
	game.hud.level = kit.put(badge,Rect2(Vector2(right,center-LevelBadge.HEIGHT/2),badge.custom_minimum_size))
	var box := Rect2(EDGE,row,420-2*EDGE,64)
	if again:
		game.hud.launch = game.tickets.attach(kit.button(tr("UI_AGAIN"),box,Callable(),Palette.RED,24),game.begin.bind(false))
		game.result_view.footer_link(row,0,1,tr("CHERRY_MOVES"),open)
	else:
		game.hud.launch = game.tickets.attach(kit.button(tr("CHERRY_START"),box,Callable(),Palette.RED,24),game.begin.bind(false,true),AirButton.Icon.PLAY)
		game.hud.demo = kit.small_link(tr("UI_AUTO_WATCH"),Rect2(92,row+64,96,48),game.begin.bind(true))
		game.hud.back = kit.small_link(tr("EXTRAS_TITLE"),Rect2(232,row+64,96,48),close)
	refresh(game.sound.menu_ms(game.shift))

func lessons(middle: float) -> void:
	var kit := game.kit
	kit.side_words(tr("CHERRY_SHOW"),middle-46,35,Palette.INK)
	game.hud.move = kit.side_words("",middle-8,20,Palette.INK)
	game.hud.move.size.x = 420-2*EDGE
	game.hud.lessons = []
	var width := (420-2*EDGE-2*GAP)/3
	for i in LESSONS.size():
		var b := kit.button(LESSONS[i],Rect2(EDGE+i*(width+GAP),middle+20,width,52),game.review_view.practice.bind(i),Palette.LIGHT,15)
		b.accessibility_name = LESSONS[i]
		game.hud.lessons.append(b)

func score(middle: float) -> void:
	var kit := game.kit
	var hits := str(result.hits)
	game.hud.score = kit.side_words(hits,middle-16,64,Palette.INK)
	var total := kit.side_words("/ %d"%result.total,middle-4,30,Palette.INK)
	total.position.x = EDGE+Palette.FONT.get_string_size(hits,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x+8
	var combo := kit.side_words(tr("RESULT_BEST_COMBO_SHORT").format({"n":result.longest}),middle-4,20,Palette.INK)
	combo.position.x = 420-EDGE-combo.size.x
	combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var target := game.play.practice_target()
	if target>=0:
		game.hud.again = game.result_view.line_link(tr("CHERRY_AGAIN").format({"n":int(target+1)}),middle+44,game.review_view.practice.bind(target))
	else:
		kit.side_words(tr("CHERRY_ALL"),middle+44,20,Palette.INK).size.x = 420-2*EDGE

# 본방 무대를 높이 DEMO.y로 그리고 푸딩과 체리가 있는 곳만 TV에 비춘다.
func show_demo() -> void:
	var rect: Rect2 = game.hud.screen
	var glass := game.kit.put(Control.new(),rect.grow(6))
	glass.clip_contents = true
	var scene := Stage.new()
	glass.add_child(scene)
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.scale = Vector2.ONE*glass.size.x/420
	scene.position.y = -DEMO.x*scene.scale.y
	scene.size = Vector2(420,DEMO.y)
	scene.reduced = game.stage.reduced
	demo = Round.new({"cherry":game.show_data().cherry.merged({"bpm":120},true)},true,-1,true)
	scene.setup(Track.PUDDING,demo,false)
	game.hud.scene = scene

# 메뉴 음악의 박자를 따라 앞의 네 구간(끌기, 던지기, 흔들기, 섞기)을 되풀이한다.
func refresh(song_ms: int) -> void:
	var scene: Stage = game.hud.scene
	var ms := STILL if scene.reduced else Round.INTRO+posmod(song_ms,4*Round.GROUP)
	scene.refresh(ms,demo.live_result(ms))
	if not game.hud.has("move"):
		return
	if scene.reduced:
		game.hud.move.text = tr("CHERRY_ARROWS")
		return
	var n := demo.cherry_cue(ms)
	if not n.is_empty():
		game.hud.move.text = tip(n.kind)
	elif game.hud.move.text=="":
		game.hud.move.text = tr("CHERRY_ARROWS")

func tip(kind: String) -> String:
	match kind:
		"left": return tr("CHERRY_TIP_LEFT")
		"right": return tr("CHERRY_TIP_RIGHT")
		"shake": return tr("CHERRY_TIP_SHAKE")
		"flick": return tr("CHERRY_TIP_FLICK")
	return tr("CHERRY_TIP_TAP")

func judgment(ms: int) -> String:
	var play := game.play
	if ms<play.intro_ms:
		return tr("CHERRY_SHOW")
	if ms-play.feedback_at<250:
		if play.feedback=="wrong":
			return tr("CHERRY_CHECK")
		return tr(game.play_hud.SAYS[play.feedback])
	var n := play.cherry_cue(ms)
	if not n.is_empty():
		return tip(n.kind)
	return ""

func handle(event: InputEvent, ms: int, pointer: bool) -> void:
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	var move := ""
	var id := -2
	if event is InputEventKey and event.pressed and not event.echo:
		move = Cherry.KEYS.get(event.keycode,"")
	elif pointer or event is InputEventScreenDrag or event is InputEventMouseMotion:
		id = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -3
		var phase := "drag"
		if pointer:
			phase = "cancel" if event.canceled else ("start" if event.pressed else "end")
		var at: Vector2 = game.board.get_global_transform().affine_inverse()*event.position
		var n := game.play.upcoming(ms)
		move = game.play.cherry.pointer(ms,id,at,phase,n.get("kind",""))
		if phase == "start" and move == "" and game.play.cherry.finger == id:
			game.stage.swing(ms)
	if move!="":
		game.play_hud.press(ms,id,false,move)

func sensor(ms: int, acceleration: Vector3) -> void:
	var play := game.play
	if play.watch or not play.cherry.shake(ms,acceleration):
		return
	# 걷거나 화면을 밀 때 생긴 진동은 다른 동작이나 시범에 간섭하지 않는다.
	var n := play.upcoming(ms)
	if not n.is_empty() and not n.demo and n.kind=="shake" and absi(n.at-ms)<=n.window_ms:
		game.play_hud.press(ms,-4,false,"shake")
