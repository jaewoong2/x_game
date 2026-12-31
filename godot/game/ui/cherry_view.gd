extends RefCounted

const Difficulty = preload("res://game/difficulty.gd")
const LevelBadge = preload("res://game/ui/level_badge.gd")
const Palette = preload("res://game/palette.gd")
const Round = preload("res://game/round.gd")
const Cherry = Round.Cherry
const Session = preload("res://game/session.gd")
const MenuRow = preload("res://game/ui/menu_row.gd")
const AirButton = preload("res://game/air_button.gd")

var game: BroadcastGame
var result := {}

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

func menu() -> void:
	var kit := game.kit
	var column := kit.card_column("체리 특집",game.menu_view.home.bind(game.picked()))
	game.hud.level = LevelBadge.new(Difficulty.analyze(game.show_data(),{"cherry":true}))
	column.add_child(game.hud.level)
	if result.is_empty():
		kit.row_text(column,"푸딩 위에 체리를 올려 봐요!",22)
		kit.row_text(column,"원이 체리에 닿을 때 동작을 맞춰요.")
	else:
		kit.row_text(column,"성공 %d / %d   ·   %d점"%[result.hits,result.total,result.score],26,38)
		kit.row_text(column,"정확 %d회   ·   최고 %d콤보"%[result.exact,result.longest])
		var target := game.play.practice_target()
		if target>=0:
			kit.row_button(column,"%d구간 다시 연습하기"%(target+1),game.review_view.practice.bind(target))
	var rows := kit.row_group(column)
	var lessons := [
		["좌우로 끌기","박자에 맞춰 화살표 쪽으로 밀어요"],
		["위로 휙 던지기","빠르게 올리다 박자에 맞춰 손을 떼요"],
		["가볍게 흔들기","폰을 살짝 흔들거나 화면을 좌우로 쓱싹!"]]
	for i in lessons.size():
		var lesson := kit.menu_row(rows,MenuRow.Kind.LINK,lessons[i][0],lessons[i][1],game.review_view.practice.bind(i))
		lesson.show_state("연습")
	if not OS.has_feature("mobile"):
		kit.row_text(column,"위 키로 던지기 · 아래 키로 흔들기 · 스페이스로 톡",15)
	kit.row_text(column,"혼자 도전  ·  정규 방송 기록은 그대로예요",15)
	game.hud.launch = kit.button_icon(kit.row_button(column,"한 번 더" if not result.is_empty() else "체리 특집 시작",game.begin.bind(false),Palette.RED,22,58),AirButton.Icon.PLAY)
	game.hud.demo = kit.row_button(column,"자동 보기",game.begin.bind(true))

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
