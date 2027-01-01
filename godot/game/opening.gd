extends Control

# 본체를 타입이나 preload로 참조하면 타이틀을 그리기 전에 모든 화면을 읽게 된다.
const Layout = preload("res://game/board_layout.gd")
const Motion = preload("res://game/motion_settings.gd")
const I18n = preload("res://game/i18n.gd")
const Title = preload("res://game/title_stage.gd")
var board := Control.new()
var edges := preload("res://game/edges.gd").new()
var sound := preload("res://game/sound.gd").new()
var title: Title
var worker := Thread.new()
var shift := 0
var started := false
var holding := false
var paused := false
var unfocused := false
var game

func _ready() -> void:
	var settings := Motion.read(Motion.PATH)
	I18n.set_locale(Motion.locale(settings))   # 로고와 첫 글자를 만들기 전에 언어부터 정한다.
	sound.reload_voices()
	title = Title.new()
	title.reduced = Motion.reduced(Motion.mode(settings))
	shift = Motion.shift(settings)
	for child in [edges,board,sound]:
		add_child(child)
	board.add_child(title)
	title.mount(sound,enter)
	title.enter.button_down.connect(func(): holding = true)
	title.enter.button_up.connect(func(): holding = false)
	resized.connect(fit)
	fit()
	sound.menu(-1)
	prepare()

func fit() -> void:
	Layout.place(board,size)
	title.size = board.size
	edges.sync(board,size,title,edges.TITLE,Color.TRANSPARENT,title.tv_top())

# 작업 스레드에서는 리소스만 읽고 노드와 오디오는 메인 스레드에서 다룬다.
static func load_game() -> PackedScene:
	return load("res://main.tscn")

func prepare() -> void:
	if worker.start(load_game)!=OK:
		show_game(load_game())

func enter() -> void:
	started = true
	title.prompt.text = tr("TITLE_LOADING")
	title.enter.disabled = true
	if not worker.is_started():
		prepare()

func _process(_delta: float) -> void:
	if paused or unfocused:
		return
	if sound.lobby.playing and not title.reduced:
		var ms := sound.menu_ms(shift)
		title.refresh(ms)
		title.logo.refresh(ms)
	# 누르는 중에는 같은 단추가 떼기까지 받도록 한다.
	if not holding and worker.is_started() and not worker.is_alive():
		show_game(worker.wait_to_finish())

func show_game(scene: PackedScene) -> void:
	if not scene:
		started = false
		title.prompt.text = tr("TITLE_RETRY")
		title.enter.disabled = false
		return
	game = scene.instantiate()
	game.sound = sound
	resized.disconnect(fit)
	set_process(false)
	board.hide()
	edges.hide()
	add_child(game)
	if started:
		game.menu_view.open_tv()
	board.queue_free()
	edges.queue_free()

func _exit_tree() -> void:
	if worker.is_started():
		worker.wait_to_finish()

func _notification(what: int) -> void:
	if game or not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED: paused = true
		NOTIFICATION_APPLICATION_RESUMED: paused = false
		NOTIFICATION_APPLICATION_FOCUS_OUT: unfocused = true
		NOTIFICATION_APPLICATION_FOCUS_IN: unfocused = false
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if OS.has_feature("android"):
				get_tree().quit()
			return
		_: return
	if paused or unfocused:
		sound.stop()
		title.enter.disabled = true
		holding = false
	else:
		title.enter.disabled = started
		sound.menu(-1)
