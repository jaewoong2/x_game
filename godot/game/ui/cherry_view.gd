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
const LESSONS := ["끌기","던지기","흔들기"]   # 첫 세 구간과 순서가 같다.

var game: BroadcastGame
var result := {}
var demo: Round

func _init(owner: BroadcastGame) -> void:
	game = owner

func open(summary := {}) -> void:
	result = summary
	game.session.kind = Session.Kind.CHERRY
	game.screen = Session.Mode.CHERRY
	game.refresh_ui()
	game.menu_view.menu_music()

func finish() -> void:
	open({} if game.play.watch else game.play.result())

# 방송 선택, 결과와 같은 TV를 쓴다. 동작은 글 대신 TV 속 시범과 한 줄 안내로 보여 준다.
func menu() -> void:
	var kit := game.kit
	var at := kit.tv_place()
	show_demo()
	kit.tv_body(at)
	var k: float = 420.0/game.marks.tv[0]
	var middle: float = at.y+(game.marks.dial[1]-20)*k
	var row: float = at.y+game.marks.tv[1]*k+24
	var again := not result.is_empty()
	var badge := LevelBadge.new(Difficulty.analyze(game.show_data(),{"cherry":true}))
	var right := 420-EDGE-badge.custom_minimum_size.x
	game.hud.level = kit.put(badge,Rect2(Vector2(right,31-LevelBadge.HEIGHT/2),badge.custom_minimum_size))
	kit.side_words("체리 특집" if again else game.show_data().title,31,18,Palette.MIST).size.x = right-EDGE-GAP
	if again:
		score(middle)
	else:
		lessons(middle)
	game.hud.launch = kit.button_icon(kit.button("한 번 더" if again else "체리 특집 시작",Rect2(EDGE,row,420-2*EDGE,64),game.begin.bind(false),Palette.RED,24),AirButton.Icon.RETRY if again else AirButton.Icon.PLAY)
	var other := kit.small_link("동작 연습" if again else "자동 보기",Rect2(92,row+68,96,48),open if again else game.begin.bind(true))
	if not again:
		game.hud.demo = other
	game.hud.back = kit.small_link("방송 선택",Rect2(232,row+68,96,48),game.menu_view.home.bind(game.picked()))
	refresh(game.sound.menu_ms(game.shift))

func lessons(middle: float) -> void:
	var kit := game.kit
	kit.side_words("체리 특집",middle-46,35,Palette.INK)
	game.hud.move = kit.side_words("",middle-8,20,Palette.INK)
	game.hud.move.size.x = 420-2*EDGE
	game.hud.lessons = []
	var width := (420-2*EDGE-2*GAP)/3
	for i in LESSONS.size():
		var b := kit.button(LESSONS[i],Rect2(EDGE+i*(width+GAP),middle+20,width,52),game.review_view.practice.bind(i),Palette.LIGHT)
		b.accessibility_name = LESSONS[i]+" 연습"
		game.hud.lessons.append(b)

func score(middle: float) -> void:
	var kit := game.kit
	var hits := str(result.hits)
	game.hud.score = kit.side_words(hits,middle-16,64,Palette.INK)
	var total := kit.side_words("/ %d"%result.total,middle-4,30,Palette.INK)
	total.position.x = EDGE+Palette.FONT.get_string_size(hits,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x+8
	var combo := kit.side_words("최고 %d콤보"%result.longest,middle-4,20,Palette.INK)
	combo.position.x = 420-EDGE-combo.size.x
	combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var target := game.play.practice_target()
	if target>=0:
		game.hud.again = game.result_view.line_link("%d구간 다시 연습하기  >"%(target+1),middle+44,game.review_view.practice.bind(target))
	else:
		kit.side_words("체리를 모두 올렸어요!",middle+44,20,Palette.INK).size.x = 420-2*EDGE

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
		game.hud.move.text = "화살표대로 움직여요"
		return
	var n := demo.cherry_cue(ms)
	if not n.is_empty():
		game.hud.move.text = tip(n.kind)
	elif game.hud.move.text=="":
		game.hud.move.text = "화살표대로 움직여요"

func tip(kind: String) -> String:
	match kind:
		"left": return "왼쪽으로 쓱!"
		"right": return "오른쪽으로 쓱!"
		"shake": return "흔들거나 쓱싹!"
		"flick": return "위로 휙 놓아요!"
	return "가볍게 톡!"

func judgment(ms: int) -> String:
	var play := game.play
	if ms<play.intro_ms:
		return "체리 특집"
	if ms-play.feedback_at<250:
		if play.feedback=="wrong":
			return "동작을 확인해요"
		return game.play_hud.SAYS[play.feedback]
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
