class_name BroadcastGame
extends Control

const Achievements = preload("res://game/achievements.gd")
const PhotoBook = Achievements.Book
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Content = preload("res://game/show_content.gd")
const Track = Catalog.Track
const Extras = preload("res://game/extras.gd")
const Studio = preload("res://game/studio.gd")
const Round = preload("res://game/round.gd")
const Stage = preload("res://game/stage.gd")
const Effects = preload("res://game/effects.gd")
const Records = preload("res://game/records.gd")
const Sound = preload("res://game/sound.gd")
const Tuner = preload("res://game/tuner.gd")
const Dial = preload("res://game/dial.gd")
const TitleStage = preload("res://game/title_stage.gd")
const TV = preload("res://art/tv/tv.png")
const INK := Palette.INK
# 배색 "밤 방송국": 남색 벽, 아이보리 카드, 강조는 산호색 하나.
const PAPER := Palette.PAPER
const GOLD := Palette.GOLD   # 켜진 상태와 배지
const RED := Palette.RED    # 가장 중요한 단추 하나
const NIGHT := Palette.NIGHT  # 벽, 그리고 카드 위의 제목 글자
const SOFT := Palette.SOFT   # 카드 위의 보통 단추
const LIGHT := Palette.LIGHT
const EDGE := 36.0  # 방송 선택에서 로고, 제목, 별, 시작 단추가 시작하는 세로선
const PAD := 24.0   # 카드 안쪽 여백
const FINALE := "RESULT_FINALE_LINE"
var photos := preload("res://game/ui/photo_album.gd").new(self)
var shorts := preload("res://game/shorts.gd").new(self)
var cherry_view := preload("res://game/ui/cherry_view.gd").new(self)
var kit := preload("res://game/ui/ui_kit.gd").new(self)
var editions := preload("res://game/ui/edition_view.gd").new(self)
var menu_view := preload("res://game/ui/menu_view.gd").new(self)
var settings_view := preload("res://game/ui/settings_view.gd").new(self)
var clock := preload("res://game/clock_controller.gd").new(self)
var voice := preload("res://game/voice_director.gd").new(self)
var encore := preload("res://game/encore_controller.gd").new(self)
var play_hud := preload("res://game/ui/play_hud.gd").new(self)
var result_view := preload("res://game/ui/result_view.gd").new(self)
var review_view := preload("res://game/ui/review_view.gd").new(self)
var timing_view := preload("res://game/ui/timing_view.gd").new(self)
var cinema := preload("res://game/cinema/cinema.gd").new(self)
var arcade := preload("res://game/arcade/arcade.gd").new(self)
var sponsor := preload("res://game/sponsor.gd").new(self)
var tickets := preload("res://game/viewing_tickets.gd").new(self)
var sponsor_view := preload("res://game/ui/sponsor_view.gd").new(self)
var notices := preload("res://game/notices.gd").new(self)
var coins := preload("res://game/coins.gd").new(self)
var coin_view := preload("res://game/ui/coin_view.gd").new(self)

var shows: Array = Content.read(Content.chart(Track.PUDDING))
var remix_show: Dictionary = Content.read(Content.chart(Track.REMIX))
# 제작실 네 방. 음원 번호는 6부터, 저장 번호는 7부터다.
var studio_shows: Array = Catalog.DESK_TRACKS.map(func(id): return Content.read(Content.chart(id)))
var records: Records
var board := Control.new()
var stage := Stage.new()
var effects := Effects.new()
var ui := Control.new()
var dial := Dial.new()
var wall := Studio.new()   # TV 뒤의 벽. 무대보다 뒤에 있어야 TV 화면이 가려지지 않는다.
var marks = JSON.parse_string(FileAccess.get_file_as_string("res://art/tv/marks.json"))  # TV 그림에서 화면, 글판, 다이얼의 자리
# 분리판은 트리에 들어가기 전에 음원을 연결할 수 있다. 첫 실행은 타이틀의 재생기를 이어 쓴다.
var sound: Sound:
	get:
		if not sound:
			sound = Sound.new()
		return sound
var channel := 0
const Session = preload("res://game/session.gd")
const Kind = Session.Kind
var session := Session.new()
var cherry_mode: bool:
	get: return session.kind == Kind.CHERRY
var remix_mode: bool:
	get: return editions.track==Track.REMIX if editions.active else session.kind in [Kind.REMIX, Kind.ENCORE]
var encore_mode: bool:
	get: return session.kind == Kind.ENCORE
var studio_mode: bool:
	get: return editions.track>=Catalog.CHANNELS if editions.active else session.kind == Kind.STUDIO
var encore_lives: int:
	get: return encore.encore_lives
	set(value): encore.encore_lives = value
var encore_wave: int:
	get: return encore.encore_wave
	set(value): encore.encore_wave = value
var encore_speed: float:
	get: return encore.encore_speed
	set(value): encore.encore_speed = value
var encore_bars: int:
	get: return encore.encore_bars
	set(value): encore.encore_bars = value
var encore_hits: int:
	get: return encore.encore_hits
	set(value): encore.encore_hits = value
var encore_failed: bool:
	get: return encore_mode and encore.encore_lives==0
var coop_mode: bool:
	get: return not editions.active and not shorts.active and session.coop()
var slot_hour := -1   # -1이면 기기 시계 사용. 검사에서 시간대 고정 가능.
var last_remix_ch := -1
var fever_tier: int:
	get: return voice.fever_tier
	set(value): voice.fever_tier = value
var line: String:
	get: return voice.line
	set(value): voice.line = value
var talk_until: int:
	get: return voice.talk_until
	set(value): voice.talk_until = value
var offbeat := false  # 결과에서 박자 맞추기를 권할지
var tune_back := "settings"
const Mode = Session.Mode
var screen: Mode = Mode.HOME
var mode: String:
	get: return Session.MODE_NAMES[screen]
	set(value):
		var index := Session.MODE_NAMES.find(value)
		if index >= 0:
			screen = index as Mode
var dial_used := false
var regular_pick := 0
var fresh := ""   # 이번 방송으로 새로 열린 것. 결과의 한 줄에 가장 먼저 쓴다.
var result_details := false
var play: Round
var start_us: int:
	get: return clock.start_us
	set(value): clock.start_us = value
var start_ms: int:
	get: return clock.start_ms
	set(value): clock.start_ms = value
var muted := false
var backgrounded := false
var unfocused := false
var saving_frames := false
var previous_low_usage := false
var previous_sleep_usec := 0
var motion_file := preload("res://game/motion_settings.gd").PATH
var motion_mode := 0
var easy_timing := false   # 박자를 넉넉히 받아 준다. 목숨은 그대로 줄어든다.
var guide := false   # 본방에서도 위쪽 박자 점을 보여 줄지. 연습에서는 늘 보인다.
var beat_ring := true   # 정규 방송에서 다음 입력을 원으로 예고한다.
var save_error := false
var shift := 0      # 박자 맞추기로 정한 보정값(ms). 클수록 그림과 판정을 늦춘다.
var lead: int:
	get: return clock.lead
	set(value): clock.lead = value
var tuner := Tuner.new(self)
var hud: Dictionary[String, Variant] = {}
var album_return := Mode.HOME
var selected := -1
var series: bool:
	get: return session.series
	set(value): session.series = value
var remaining := 0
var scores: Array = []
var report_index := 0
var news := ""
var show_finale := false
var hurried := -10000  # 시범 중에 성급하게 누른 시각
var count_until: int:
	get: return clock.count_until
	set(value): clock.count_until = value
@onready var edges = get_node_or_null("Edges")
var original_play: Round

func _ready() -> void:
	if records == null:
		records = Records.new()
	Achievements.evaluate(records,arcade)
	menu_view.load_delivery()
	add_child(board)
	if not sound.get_parent():
		add_child(sound)
	board.add_child(wall)
	board.add_child(stage)
	board.add_child(effects)
	board.add_child(arcade.layer)
	board.add_child(ui)
	board.add_child(dial)
	dial.turned.connect(menu_view.turn_dial)
	dial.tap_hint.connect(menu_view.hint_dial)
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	wall.mouse_filter = MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	effects.mouse_filter = MOUSE_FILTER_IGNORE
	ui.mouse_filter = MOUSE_FILTER_IGNORE
	settings_view.load_motion()
	notices.clear()
	resized.connect(fit)
	fit()
	menu_view.title()

# 정규 방송과 리믹스는 0~5, 제작실은 6~9.
func picked() -> int:
	return editions.track if editions.active else session.track(channel)

func show_data(index := -1) -> Dictionary:
	if editions.active and index<0:
		return editions.chart
	var id := session.track(channel) if index < 0 else index
	if id >= Catalog.CHANNELS:
		return studio_shows[Catalog.desk_index(id)]
	return remix_show if id == Track.REMIX else shows[id]

func fit() -> void:
	var dial_at := dial.get_global_transform()
	preload("res://game/board_layout.gd").place(board,size)
	ui.size = board.size
	if play:
		refresh_ui()
	# 돌리는 중에 다이얼이 옮겨지면 손가락 자리의 뜻이 달라지므로 놓는다.
	if not dial_at.is_equal_approx(dial.get_global_transform()):
		dial.let_go()

# 방송 이름과 목소리를 지금 언어로 다시 읽는다.
func reread() -> void:
	shows = Content.read(Content.chart(Track.PUDDING))
	remix_show = Content.read(Content.chart(Track.REMIX))
	studio_shows = Catalog.DESK_TRACKS.map(func(id): return Content.read(Content.chart(id)))
	editions.relocalize()
	sound.reload_voices()

# 언어가 바뀌면 지금 화면을 새로 그린다. 앱을 다시 켜지 않는다.
func relocalize() -> void:
	reread()
	refresh_ui()
	for layer in [stage,effects,wall,arcade.layer]:
		layer.queue_redraw()

func has_dial() -> bool:
	return screen==Mode.HOME or screen==Mode.ARCADE and arcade.in_menu() or screen==Mode.CINEMA and cinema.in_menu()

func refresh_ui() -> void:
	update_render_mode()
	tickets.on_ui_refresh(screen)
	if screen not in [Mode.HOME,Mode.EDITIONS,Mode.ARCADE] and menu_view.downloads:
		menu_view.downloads.leave()
	var previous: int = hud.get("page",-1)
	var entering := previous != screen
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	hud.clear()
	hud.page = screen
	stage.visible = screen in [Mode.HOME,Mode.PLAY,Mode.PAUSE,Mode.COUNTDOWN,Mode.REVIEW,Mode.OFFER] or screen==Mode.BREAK and sponsor.step=="after" or screen==Mode.RESULT and not result_details and result_view.on_air() or screen==Mode.TEMPO and tuner.step=="check"
	stage.position = Vector2.ZERO
	stage.scale = Vector2.ONE
	stage.size = board.size
	effects.visible = screen == Mode.PLAY
	effects.position = Vector2.ZERO
	effects.size = board.size
	dial.visible = has_dial()
	arcade.layer.visible = screen==Mode.ARCADE
	if screen!=Mode.ARCADE and not (screen==Mode.ALBUM and album_return==Mode.ARCADE) and not (screen==Mode.SHOP and sponsor.shop_back==Mode.ARCADE):
		arcade.leave()
	dial.modulate = Color.WHITE   # 앞 화면의 밝아지는 효과가 중간에 끊겨도 제 색으로 돌아온다.
	wall.visible = screen in [Mode.HOME,Mode.BREAK,Mode.SHOP,Mode.OPTIONS,Mode.CHERRY,Mode.EDITIONS,Mode.SHORTS] or screen==Mode.RESULT and not result_details or screen==Mode.TEMPO and tuner.step!="check" or screen==Mode.ARCADE and arcade.on_tv() or screen==Mode.CINEMA and cinema.on_tv()
	wall.size = board.size
	wall.clear()
	if not dial.visible:
		dial.let_go()
	match screen:
		Mode.TITLE: menu_view.title_ui()
		Mode.HOME: menu_view.menu()
		Mode.OPTIONS: settings_view.options_ui()
		Mode.EDITIONS: editions.menu()
		Mode.SHORTS: shorts.ui()
		Mode.CHERRY: cherry_view.menu()
		Mode.ARCADE: arcade.ui()
		Mode.CINEMA: cinema.ui()
		Mode.PLAY: play_hud.game_ui()
		Mode.PAUSE: settings_view.pause_ui()
		Mode.COUNTDOWN: play_hud.countdown_ui()
		Mode.REVIEW: review_view.review_ui()
		Mode.RESULT: result_view.result_ui()
		Mode.TIMING: timing_view.timing_ui()
		Mode.NEWS: Extras.news_ui(self)
		Mode.ALBUM: result_view.album_ui()
		Mode.SETTINGS: settings_view.settings_ui()
		Mode.TEMPO: tuner.draw_ui()
		Mode.BREAK: sponsor_view.break_ui()
		Mode.OFFER: sponsor_view.offer_ui()
		Mode.SHOP: sponsor_view.shop_ui()
	# 새 카드의 글자와 단추는 제자리에서 밝아진다. 입력 영역은 움직이지 않는다.
	if entering and previous>=0 and not stage.reduced and screen in [Mode.HOME,Mode.SETTINGS,Mode.RESULT,Mode.ALBUM,Mode.TIMING]:
		kit.fade_in()
	tickets.restore_modal()
	coins.update()

func begin(watch: bool, warmup := false) -> bool:
	if not watch and not records.unlocked(session.record_id(channel)):
		return false
	var marathon := session.kind==Kind.STANDARD and series and records.unlocked(Track.GIMBAP)
	if marathon and menu_view.downloads and menu_view.downloads.series_missing():
		home(channel)
		if menu_view.downloads.series_missing():
			remaining = 0
			return false
	if not clock.available() or (not watch and not tickets.spend()):
		return false
	if encore_mode:
		encore.reset()
	encore.encore_speed = 1.0
	original_play = null
	remaining = Catalog.REGULAR-1 if marathon else 0
	scores.clear()
	show_finale = false
	clock.launch(watch,-1,warmup)
	return true

func update_render_mode() -> void:
	if DisplayServer.get_name()=="headless":
		return
	var hidden := backgrounded or unfocused
	var still_menu: bool = stage.reduced and screen in [Mode.HOME,Mode.TITLE,Mode.SETTINGS,Mode.OPTIONS,Mode.EDITIONS]
	var paused := screen==Mode.PAUSE or (screen==Mode.ARCADE and arcade.step==arcade.Step.PAUSE) or (screen==Mode.CINEMA and cinema.step==cinema.Step.PAUSE)
	if not hidden and not still_menu and not paused:
		restore_render_mode()
		return
	# Godot이 화면 변경을 감지해 그린다. 정지 화면의 터치와 다운로드 갱신은 계속 받는다.
	if not saving_frames:
		previous_low_usage = OS.low_processor_usage_mode
		previous_sleep_usec = OS.low_processor_usage_mode_sleep_usec
		saving_frames = true
	OS.low_processor_usage_mode_sleep_usec = 50000 if hidden else 16000
	OS.low_processor_usage_mode = true

func restore_render_mode() -> void:
	if saving_frames:
		OS.low_processor_usage_mode = previous_low_usage
		OS.low_processor_usage_mode_sleep_usec = previous_sleep_usec
		saving_frames = false

func _exit_tree() -> void:
	restore_render_mode()

func _process(delta: float) -> void:
	if backgrounded or unfocused:
		return
	tick()
	wall.step(delta,stage.reduced)
	sync_edges()

func sync_edges() -> void:
	if not edges:
		return
	var backdrop: int = edges.MENU
	var overlay := Color.TRANSPARENT
	var top := 0.0
	if screen == Mode.TITLE:
		backdrop = edges.TITLE
		top = hud.title.tv_top()
	elif screen==Mode.CINEMA and not cinema.on_tv():
		backdrop = edges.CINEMA
	elif screen == Mode.ARCADE and not arcade.on_tv():
		backdrop = edges.ARCADE_BASE + arcade.active
	elif stage.visible and screen not in [Mode.HOME,Mode.RESULT,Mode.BREAK,Mode.SHOP]:
		backdrop = stage.active_channel()
	if screen in [Mode.PAUSE,Mode.OFFER] or (screen==Mode.CINEMA and cinema.step==cinema.Step.PAUSE) or (screen == Mode.ARCADE and arcade.step in [arcade.Step.PAUSE,arcade.Step.OFFER]):
		overlay = Color("191b2ea8")
	elif screen == Mode.REVIEW:
		overlay = Color("191b2e88")
	edges.sync(board,size,stage,backdrop,overlay,top,wall,screen==Mode.SETTINGS)

func tick() -> void:
	if hud.has("ticket_buttons") or hud.has("ticket_row") or hud.has("ticket_clock") or tickets.modal_open():
		tickets.tick()
	if screen==Mode.COUNTDOWN:
		clock.update_countdown()
	elif screen == Mode.ARCADE:
		arcade.tick()
	elif screen == Mode.CINEMA:
		cinema.tick()
	elif screen == Mode.TEMPO:
		tuner.update(clock.elapsed())
	elif screen == Mode.TITLE:
		if sound.lobby.playing and not stage.reduced:
			var song_ms := sound.menu_ms(shift)
			hud.logo.refresh(song_ms)
			hud.title.refresh(song_ms)
	elif screen == Mode.HOME:
		if sound.lobby.playing and not stage.reduced:
			menu_view.preview(sound.menu_ms(shift))
	elif screen == Mode.CHERRY:
		if sound.lobby.playing and not stage.reduced:
			cherry_view.refresh(sound.menu_ms(shift))
	elif screen == Mode.PLAY and play.fell_at>=0:
		play_hud.fallen()
	elif screen == Mode.PLAY:
		var ms := clock.elapsed()
		if clock.paused_round and ms>=play.end:
			clock.pause()
		elif encore_mode and ms >= play.ending_ms:
			encore.next_encore_wave(ms)
		elif ms >= play.end:
			result_view.finish()
		else:
			play_hud.update_play(ms)

func _input(event: InputEvent) -> void:
	# 앱 전환 도중 들어온 탭이 일시정지 카드의 계속하기로 전달되지 않게 한다.
	if backgrounded or unfocused:
		get_viewport().set_input_as_handled()
		return
	var pointer: bool = event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION)
	var id: int = event.index if event is InputEventScreenTouch else -3
	if pointer and kit.button_touch(event,id):
		return
	if event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()
		return
	if screen==Mode.TEMPO:
		settings_view.tempo_input(event)
		return
	if screen==Mode.HOME:
		menu_view.dial_input(event)
		return
	if screen==Mode.CINEMA:
		cinema.handle(event,id,pointer)
		return
	if screen==Mode.ARCADE:
		arcade.handle(event,id,pointer)
		return
	if screen != Mode.PLAY or play.watch or play.fell_at>=0 or hud.has("special"):
		return
	if play.cherry:
		cherry_view.handle(event,clock.elapsed(),pointer)
	elif event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		play_hud.press(clock.elapsed(),-2,not event.pressed)
	else:
		var ms := clock.elapsed()
		if play_hud.strokes.handles(ms):
			play_hud.strokes.handle(event,ms,pointer)
		elif not pointer:
			return
		elif event.canceled:
			sound.hear(play.cancel(ms,id))
			if stage.studio_cast.touch(ms,id,true):
				sound.lift_key()
		else:
			play_hud.press(ms,id,not event.pressed)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if what==NOTIFICATION_APPLICATION_PAUSED:
			backgrounded = true
		else:
			unfocused = true
		if is_node_ready() and menu_view.in_menu():
			sound.stop()
			menu_view.cancel_swipe()
			dial.let_go()
		# 누르고 있던 단추를 놓는다. 벗어난 사이에 늦게 온 떼기로 방송이 시작되지 않게 한다.
		for node in ui.find_children("*","Button",true,false):
			if node is Button and not node.disabled:
				node.disabled = true
				node.disabled = false
		if screen==Mode.TEMPO and tuner.step!="guide":
			tuner.guide()
		clock.pause()
		if is_node_ready() and screen==Mode.ARCADE:
			arcade.pause()
		if is_node_ready() and screen==Mode.CINEMA:
			cinema.pause()
		if is_node_ready():
			notices.plan()
			update_render_mode()
	elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready():
		if what==NOTIFICATION_APPLICATION_RESUMED:
			backgrounded = false
		else:
			unfocused = false
		if backgrounded or unfocused:
			return
		notices.clear()
		update_render_mode()
		if menu_view.in_menu():
			menu_view.menu_music()
		elif screen==Mode.ARCADE:
			arcade.wake()
		if motion_mode==0:
			settings_view.apply_motion()
			if screen in [Mode.TITLE,Mode.HOME]:
				refresh_ui()
				if screen==Mode.HOME:
					menu_view.preview(sound.menu_ms(shift))
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()

func go_back() -> void:
	if tickets.close_modal() or coins.close():
		return
	if kit.close_list():
		return
	match screen:
		Mode.PLAY,Mode.COUNTDOWN: clock.pause()
		Mode.PAUSE: clock.count_in()
		Mode.REVIEW: review_view.exit_practice()
		Mode.RESULT:
			if result_details:
				result_view.toggle_details()
			else:
				menu_view.home(picked())
		Mode.TIMING,Mode.NEWS:
			screen = Mode.RESULT
			refresh_ui()
		Mode.ALBUM:
			if photos.active and photos.selected>0:
				photos.show_list()
			elif selected<0:
				result_view.close_album()
			else:
				result_view.album(-1)
		Mode.SETTINGS: settings_view.close_settings()
		Mode.EDITIONS: editions.close()
		Mode.SHORTS: shorts.back()
		Mode.OPTIONS: menu_view.home(picked())
		Mode.CHERRY: cherry_view.close()
		Mode.ARCADE: arcade.back()
		Mode.CINEMA: cinema.back()
		Mode.TEMPO: tuner.close()
		Mode.BREAK:
			if sponsor.step=="after":
				menu_view.home(picked())
		Mode.OFFER: sponsor.decline()
		Mode.SHOP: sponsor.close_shop()
		Mode.HOME: menu_view.title()
		Mode.TITLE:
			if OS.has_feature("android"):
				get_tree().quit()

# 테스트와 외부 화면이 사용하는 진입점. 상태는 담당 모듈에서만 바꾼다.
func put(node: Control, rect: Rect2) -> Control: return kit.put(node, rect)
func panel(rect: Rect2, color: Color, radius := 16, border := 2) -> Panel: return kit.panel(rect, color, radius, border)
func settle(card: Control, bottom: float) -> void: kit.settle(card, bottom)
func words(value: String, y: float, height: float, px := 20, color := INK, x := 0.0, width := 420.0) -> Label: return kit.words(value, y, height, px, color, x, width)
func button(value: String, rect: Rect2, action: Callable, color := SOFT, px := 18) -> Button: return kit.button(value, rect, action, color, px)
func reward_art(index: int, ending: bool) -> AtlasTexture: return kit.reward_art(index, ending)
func picture(index: int, rect: Rect2, ending := false, missing := false) -> TextureRect: return kit.picture(index, rect, ending, missing)
func title() -> void: menu_view.title()
func open_tv() -> void: menu_view.open_tv()
func turn_dial(slot: int) -> void: menu_view.turn_dial(slot)
func home(index: int) -> void: menu_view.home(index)
func preview(song_ms: int) -> void: menu_view.preview(song_ms)
func sample(index: int) -> Round: return menu_view.sample(index)
func mute() -> void: settings_view.mute()
func load_motion() -> void: settings_view.load_motion()
func apply_motion() -> void: settings_view.apply_motion()
func set_motion(value: int) -> void: settings_view.set_motion(value)
func toggle_coop() -> void: settings_view.set_coop(not session.relay)
func set_shift(amount: int) -> void: settings_view.set_shift(amount)
func settings() -> void: settings_view.settings()
func tune(back := "settings") -> void: settings_view.tune(back)
func tuned() -> void: settings_view.tuned()
func options() -> void: settings_view.options()
func start_remix(watch := false) -> void: menu_view.start_remix(watch)
func start_encore() -> void: encore.start_encore()
func start_studio(watch := false, desk := -1) -> void: menu_view.start_studio(watch, desk)
func toggle_series() -> void: settings_view.toggle_series()
func launch(watch: bool, rehearsal := -1) -> void:
	if clock.available() and (watch or rehearsal>=0 or tickets.spend()):
		clock.launch(watch,rehearsal)
func practice(group: int) -> void: review_view.practice(group)
func exit_practice() -> void: review_view.exit_practice()
func count_interval() -> float: return clock.count_interval()
func count_in() -> void: clock.count_in()
func resume() -> void: clock.resume()
func run_clock(ms: int, extra: int) -> void: clock.run_clock(ms, extra)
func elapsed() -> int: return clock.elapsed()
func pause() -> void: clock.pause()
func next_encore_wave(ms: int) -> void: encore.next_encore_wave(ms)
func check_encore_damage(events: Array[Dictionary], ms: int) -> bool: return encore.check_encore_damage(events, ms)
func update_play(ms: int) -> void: play_hud.update_play(ms)
func react(events: Array[Dictionary], ms: int) -> void: play_hud.react(events, ms)
func say(name: String, ms: int, wait := 3000) -> void: voice.say(name, ms, wait)
func voice_ms(name: String) -> int: return voice.voice_ms(name)
func speak(heard: int) -> void: voice.speak(heard)
func talk(name: String, heard: int, db := 0.0) -> void: voice.talk(name, heard, db)
func judgment(ms: int, r: Dictionary, mine: bool, waiting: bool, since_break: int) -> String: return play_hud.judgment(ms, r, mine, waiting, since_break)
func press(ms: int, id: int, up: bool) -> void: play_hud.press(ms, id, up)
func average(key: String) -> float: return result_view.average(key)
func accuracy() -> int: return result_view.accuracy()
func finish() -> void: result_view.finish()
func next_channel() -> void: result_view.next_channel()
func open_news() -> void: result_view.open_news()
func flopped() -> bool: return result_view.flopped()
func next_goal() -> String: return result_view.next_goal()
func show_timing(index: int) -> void: timing_view.show_timing(index)
func album(index: int) -> void: result_view.album(index)
func close_album() -> void: result_view.close_album()
