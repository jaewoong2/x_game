extends RefCounted

const Motion = preload("res://game/motion_settings.gd")
const I18n = preload("res://game/i18n.gd")
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const Extras = preload("res://game/extras.gd")
const Tuner = preload("res://game/tuner.gd")
const MenuRow = preload("res://game/ui/menu_row.gd")
const Kind = MenuRow.Kind
const AirButton = preload("res://game/air_button.gd")
const INK := Palette.INK
const RED := Palette.RED    # 가장 중요한 단추 하나
const SOFT := Palette.SOFT   # 카드 위의 보통 단추
const Session = preload("res://game/session.gd")
const Mode = Session.Mode

# 셀렉트에서 고르는 것. 번호가 그대로 저장값이나 단계가 된다.
const CUES := [["SET_CUES_OFF","SET_CUES_OFF_NOTE"],["SET_CUES_ON","SET_CUES_ON_NOTE"],["SET_CUES_MORE","SET_CUES_MORE_NOTE"]]
const TIMING := [["SET_TIMING_NORMAL","SET_TIMING_NORMAL_NOTE"],["SET_TIMING_EASY","SET_TIMING_EASY_NOTE"]]
const EFFECTS := [["SET_FX_AUTO","SET_FX_AUTO_NOTE"],["SET_FX_LESS","SET_FX_LESS_NOTE"],["SET_FX_ALL","SET_FX_ALL_NOTE"]]
const FILES := [["SET_BACKUP","SET_BACKUP_NOTE"],["SET_RESTORE","SET_RESTORE_NOTE"]]

# 글꼴 이름과 저작권 표시는 번역하지 않는다. 전문은 art/fonts/OFL-LICENSES.txt에 있다.
const CREDITS := "{fonts} Jua · Fredoka · Zen Maru Gothic · jf open 粉圓 · Resource Han Rounded · SIL OFL 1.1\n{voice} Inworld · Minji, Yoona"

var game: BroadcastGame
var paused_ms := 0

func _init(owner: BroadcastGame) -> void:
	game = owner

func mute() -> void:
	game.muted = not game.muted
	game.sound.set_muted(game.muted)
	game.Achievements.restrict_options(game)
	if game.hud.has("sound"):
		game.hud.sound.set_kind(AirButton.Icon.MUTED if game.muted else AirButton.Icon.SOUND)
	if game.hud.has("manual"):
		game.hud.manual.text = tr("TUNER_MANUAL_UNMUTE") if game.muted else tr("TUNER_MANUAL")
		game.hud.start.text = tr("UI_START_UNMUTE") if game.muted else tr("UI_START")

# 첫 칸은 기기 언어를 따른다. 언어 이름은 어느 화면에서든 그 나라 말로 적는다.
func language_row(rows: Container) -> void:
	var options := [["SET_LANGUAGE_AUTO","SET_LANGUAGE_AUTO_NOTE"]]
	options.append_array(I18n.locales().map(func(item): return [item.native,""]))
	var chosen := func(): return I18n.codes().find(I18n.chosen)+1
	game.hud.language = game.kit.select_row(rows,tr("SET_LANGUAGE"),options,chosen,func(i: int): set_language(I18n.codes()[i-1] if i else ""))
	game.hud.language.show_state(tr(options[chosen.call()][0]))

func set_language(code: String) -> void:
	I18n.set_locale(code)
	save_settings()
	game.relocalize()

# 박자 원, 박자 점, 가림 해제의 예전 저장 키를 그대로 쓴다. 따로 켜 두었던 설정은 가까운 단계로 맞춘다.
func load_motion() -> void:
	var settings := Motion.read(game.motion_file)
	game.motion_mode = Motion.mode(settings)
	game.guide = settings.get_value("screen","guide",false)==true
	game.easy_timing = settings.get_value("screen","easy_timing",false)==true
	game.beat_ring = settings.get_value("screen","beat_ring",true)==true
	game.stage.keep_guide = settings.get_value("screen","keep_chef",false)==true
	apply_cues(cues())
	game.sound.calls_enabled = settings.get_value("sound","calls",true)==true
	game.notices.on = settings.get_value("general","ticket_notice",false)==true
	game.shift = Motion.shift(settings)
	apply_motion()
	var before := I18n.current
	I18n.set_locale(Motion.locale(settings))
	if I18n.current!=before:
		game.reread()   # 아직 화면을 열기 전이라 글만 다시 읽는다.

func apply_motion() -> void:
	game.stage.reduced = Motion.reduced(game.motion_mode)
	game.update_render_mode()
	game.effects.reduced = game.stage.reduced
	game.stage.queue_redraw()
	update_settings()

# 0 자동, 1 줄임, 2 모두
func set_motion(mode: int) -> void:
	game.motion_mode = mode
	save_settings()
	apply_motion()

# 박자 안내는 한 단계로 묶는다. 0 없음, 1 박자 원, 2 박자 점까지 보이고 가리지 않음
func cues() -> int:
	return 2 if game.guide or game.stage.keep_guide else int(game.beat_ring)

func apply_cues(level: int) -> void:
	game.beat_ring = level>0
	game.guide = level==2
	game.stage.keep_guide = level==2

func set_cues(level: int) -> void:
	apply_cues(level)
	save_settings()
	update_settings()

func set_timing(level: int) -> void:
	game.easy_timing = level==1
	save_settings()
	if game.screen==Mode.PAUSE and game.clock.can_ease():
		game.clock.fit_window()
	update_settings()

func cue_row(rows: Container) -> void:
	game.hud.cues = game.kit.select_row(rows,tr("SET_CUES"),CUES,cues,set_cues)

func timing_row(rows: Container) -> void:
	game.hud.timing = game.kit.select_row(rows,tr("SET_TIMING"),TIMING,func(): return int(game.easy_timing),set_timing)

func set_coop(on: bool) -> void:
	game.session.relay = on
	update_options("coop")

func toggle_calls() -> void:
	game.sound.calls_enabled = not game.sound.calls_enabled
	game.hud.calls.turn(game.sound.calls_enabled,game.stage.reduced)
	save_settings()
	update_settings()

func set_shift(amount: int) -> void:
	game.shift = amount
	save_settings()

func save_settings() -> void:
	var file := ConfigFile.new()
	file.load(game.motion_file)   # 다른 설정은 그대로 둔다. 없거나 깨진 파일이면 새로 만든다.
	file.set_value("screen","reduce",game.motion_mode)
	file.set_value("screen","guide",game.guide)
	file.set_value("screen","easy_timing",game.easy_timing)
	file.set_value("screen","beat_ring",game.beat_ring)
	file.set_value("screen","keep_chef",game.stage.keep_guide)
	file.set_value("sound","calls",game.sound.calls_enabled)
	file.set_value("sound","shift",game.shift)
	file.set_value("general","locale",I18n.chosen)
	file.set_value("general","ticket_notice",game.notices.on)
	game.save_error = file.save(game.motion_file)!=OK

func settings() -> void:
	if game.screen in [Mode.HOME,Mode.ARCADE,Mode.CINEMA]:
		game.cinema.return_here = game.screen==Mode.CINEMA
		game.arcade.return_here = game.screen==Mode.ARCADE
	game.menu_view.menu_music()
	game.screen = Mode.SETTINGS
	game.refresh_ui()

func tune(back := "settings") -> void:
	game.tune_back = back
	paused_ms = game.start_ms   # 재는 동안 시계를 0부터 쓰므로 멈춘 자리를 적어 둔다.
	game.screen = Mode.TEMPO
	game.tuner.open()

# 박자 맞추기를 마치면 연 곳으로 돌아간다.
func tuned() -> void:
	if game.tune_back=="result":
		game.screen = Mode.RESULT
		game.refresh_ui()
	elif game.tune_back=="pause":
		game.clock.dress()
		game.start_ms = paused_ms
		game.stage.refresh(game.start_ms,game.play.result(game.start_ms))
		game.screen = Mode.PAUSE
		game.refresh_ui()
	else:
		settings()

func close_settings() -> void:
	if game.cinema.return_here:
		game.cinema.open()
	elif game.arcade.return_here:
		game.arcade.open()
	else:
		game.menu_view.home(game.picked())

func settings_ui() -> void:
	var column := game.kit.card_column(tr("SET_TITLE"),close_settings)
	var rows := game.kit.row_group(column)
	cue_row(rows)
	game.hud.calls = game.kit.menu_row(rows,Kind.SWITCH,tr("SET_CALLS"),tr("SET_CALLS_NOTE"),toggle_calls)
	game.hud.calls.turn(game.sound.calls_enabled)
	timing_row(rows)
	game.hud.motion = game.kit.select_row(rows,tr("SET_FX"),EFFECTS,func(): return game.motion_mode,set_motion)
	game.hud.tune = game.kit.menu_row(rows,Kind.LINK,tr("TUNER_TITLE"),"",tune.bind("settings"))
	game.hud.tune.show_state(Tuner.label(game.shift))
	rows = game.kit.row_group(column)
	var manage_tickets := game.tickets.open_modal.bind("manage")
	game.hud.ticket_row = game.kit.menu_row(rows,Kind.LINK,"","",manage_tickets)
	game.tickets.refresh()
	if game.sponsor.on_sale():
		var action: Callable = game.sponsor.shop if game.sponsor.owned else manage_tickets
		game.hud.shop = game.kit.menu_row(rows,Kind.LINK,tr("SET_ADS_NONE") if game.sponsor.owned else tr("TICKET_PASS"),"",action)
		game.hud.shop.show_state(tr("SET_ADS_ON") if game.sponsor.owned else game.sponsor.link.price())
	if game.coins.sells():
		game.hud.coin_row = game.kit.menu_row(rows,Kind.LINK,tr("COIN_TITLE"),"",game.coins.open)
		game.hud.coin_row.show_state(tr("COIN_COUNT").format({"n":game.coins.count()}))
	language_row(rows)
	game.hud.files = game.kit.select_row(rows,tr("SET_FILES"),FILES,func(): return -1,func(i: int): Extras.pick(game,["backup","restore"][i]))
	game.hud.transfer = game.kit.row_text(column,"")
	game.hud.transfer.hide()   # 백업이나 복원을 마치면 결과를 적는다.
	game.hud.save_warning = game.kit.row_text(column,tr("SET_SAVE_FAIL"))
	game.hud.save_warning.add_theme_color_override("font_color",RED.darkened(0.16))
	var credits := game.kit.row_text(column,CREDITS.format({"fonts":tr("SET_CREDITS_FONT"), "voice":tr("SET_CREDITS_VOICE")}),13,36)
	credits.add_theme_color_override("font_color",Color(INK,0.72))
	update_settings()

func update_settings() -> void:
	game.Achievements.restrict_options(game)
	if game.hud.has("cues"):
		game.hud.cues.show_state(tr(CUES[cues()][0]))
	if game.hud.has("timing"):
		game.hud.timing.show_state(tr(TIMING[int(game.easy_timing)][0]))
	if game.hud.has("motion"):
		# 자동일 때는 기기 설정을 따라 지금 줄였는지 함께 알린다.
		var now := tr(EFFECTS[1 if game.stage.reduced else 2][0])
		game.hud.motion.show_state(tr("SET_FX_AUTO_NOW").format({"now":now}) if game.motion_mode==0 else now)
	if game.hud.has("save_warning"):
		game.hud.save_warning.visible = game.save_error

func options_ui() -> void:
	var column := game.kit.card_column(tr("MENU_REMIX_OPTIONS") if game.remix_mode else tr("MENU_OPTIONS"),game.menu_view.home.bind(game.picked()))
	var rows := game.kit.row_group(column)
	if game.remix_mode:
		var best := int(game.records.best(Catalog.ENCORE,"bars"))
		var solo := tr("ENCORE_SOLO") if best==0 else tr("ENCORE_SOLO_BEST").format({"n":int(best)})
		var unlocked := game.records.unlocked(Catalog.ENCORE)
		game.hud.encore = door(rows,tr("ENCORE_TITLE"),solo if unlocked else tr("ENCORE_LOCKED"),unlocked,game.encore.start_encore.bind(true))
	elif not game.studio_mode and game.records.unlocked(Track.GIMBAP):
		game.hud.series = game.kit.menu_row(rows,Kind.SWITCH,tr("SERIES_TITLE"),tr("SERIES_NOTE"),toggle_series)
	var unlocked_diff: bool = game.records.unlocked(game.session.record_id(game.channel)) and not (game.picked()==Track.PUDDING and game.records.best(Track.PUDDING)<game.Records.NEXT)
	if unlocked_diff:
		game.hud.options_level = game.kit.menu_row(rows,Kind.LINK,tr("OPTIONS_LEVEL"),"",game.editions.open)
	game.kit.menu_row(rows,Kind.LINK,tr("OPTIONS_WATCH_REMIX") if game.remix_mode else tr("OPTIONS_WATCH"),"",game.begin.bind(true))
	var pair := game.kit.choices(column,[tr("OPTIONS_SOLO"),tr("OPTIONS_DUO")],func(i: int): set_coop(i==1))
	game.hud.solo = pair[0]
	game.hud.coop = pair[1]
	game.hud.coop_tip = game.kit.row_text(column,"")
	var locked := game.remix_mode and not game.records.unlocked(Track.REMIX)
	game.hud.launch = game.kit.row_button(column,"",Callable(),SOFT if locked else RED,22,56)
	game.hud.launch.disabled = locked
	if not locked:
		game.tickets.attach(game.hud.launch,game.editions.go,AirButton.Icon.PLAY)
	update_options()

# 잠기면 이름을 흐리게 하고 여는 방법을 적는다.
func door(rows: Container, title: String, note: String, open: bool, action: Callable) -> Button:
	var row := game.kit.menu_row(rows,Kind.LINK,title,note)
	if open:
		row.pressed.connect(game.sound.tap.play)
		return game.tickets.guard(row,action)
	row.disabled = true
	row.show_state(tr("UI_LOCKED"))
	return row

func update_options(changed := "") -> void:
	if not game.hud.has("coop"):
		return
	if game.hud.has("options_level"):
		# 교대와 연속 방송은 기본 빠르기다. 혼자로 돌아오면 저장해 둔 선택을 다시 보여 준다.
		game.editions.sync(game.picked())
		var tag := game.editions.badge()
		game.hud.options_level.show_state(tag if tag else (tr("OPTIONS_FIXED") if game.editions.fixed() else tr("OPTIONS_NORMAL")))
	if changed!="series":
		game.kit.pick([game.hud.solo,game.hud.coop] as Array[Button],int(game.coop_mode))
		game.hud.coop_tip.text = tr("OPTIONS_DUO_TIP") if game.coop_mode else tr("OPTIONS_SOLO_TIP")
		if not game.muted and game.sound.use_turn_calls(game.cherry_mode,game.picked()):
			game.hud.coop_tip.text = tr("OPTIONS_DUO_CALL_TIP") if game.coop_mode else tr("OPTIONS_SOLO_CALL_TIP")
	if changed!="coop" and game.hud.has("series"):
		game.hud.series.turn(game.series,changed=="" or game.stage.reduced)
	game.hud.launch.text = tr("OPTIONS_REMIX_LOCKED") if game.remix_mode and not game.records.unlocked(Track.REMIX) else (tr("OPTIONS_REMIX_START") if game.remix_mode else game.menu_view.start_label())
	game.tickets.refresh()

func pause_ui() -> void:
	game.kit.panel(Rect2(Vector2.ZERO,game.board.size),Color("191b2ea8"),0,0)
	game.hud.sound = game.kit.sound_button(334)
	var column := game.kit.card_column(tr("PAUSE_TITLE"),Callable(),game.hud.sound)
	game.kit.row_text(column,tr("PAUSE_FROM_PART") if game.play.continuous else tr("PAUSE_FROM_DEMO"))
	game.kit.button_icon(game.kit.row_button(column,tr("UI_CONTINUE"),game.clock.count_in,RED,24,64),AirButton.Icon.PLAY)
	if not game.play.watch:
		game.hud.demo = game.kit.row_button(column,tr("PAUSE_DEMO"),game.clock.show_demo)
	if not game.play.lessons.is_empty():
		var pair := game.kit.row_pair(column)
		game.kit.row_button(pair,tr("PAUSE_GO_LIVE"),game.clock.go_live)
		var leave := game.shorts.close if game.shorts.active else game.editions.close if game.editions.active else game.review_view.exit_practice
		game.kit.row_button(pair,tr("PAUSE_END_PRACTICE"),leave)
	elif game.shorts.active:
		var pair := game.kit.row_pair(column)
		game.tickets.attach(game.kit.row_button(pair,tr("UI_RESTART"),Callable()),game.shorts.start)
		game.kit.row_button(pair,tr("PAUSE_END_SHORTS"),game.shorts.close)
	elif game.play.practice>=0:
		game.kit.button_icon(game.kit.row_button(column,tr("PAUSE_DONE_PRACTICE"),game.review_view.exit_practice),AirButton.Icon.TV)
	else:
		var row := game.kit.row_pair(column)
		if game.play.watch:
			game.kit.button_icon(game.kit.row_button(row,tr("UI_RESTART"),game.launch.bind(game.play.watch)),AirButton.Icon.RETRY)
		else:
			game.tickets.attach(game.kit.row_button(row,tr("UI_RESTART"),Callable()),game.encore.start_encore if game.encore_mode else game.launch.bind(game.play.watch))
		var leave := game.editions.close if game.editions.active else game.menu_view.home.bind(game.picked())
		if game.cherry_mode:
			leave = game.cherry_view.close.bind(true)
		game.kit.button_icon(game.kit.row_button(row,tr("MENU_EXTRAS") if game.editions.active and game.editions.extra>=0 else tr("UI_CHANNELS"),leave),AirButton.Icon.TV)
	# 치다가 불편한 것은 멈춘 자리에서 바로 고친다. 프로 PD는 쓸 수 없다.
	var rows := game.kit.row_group(column)
	if game.play_hud.allows_ring() or game.play.practice<0 and game.play.allow_guide:
		cue_row(rows)
	if not game.play.watch and game.play.practice<0 and game.clock.can_ease():
		timing_row(rows)
	game.hud.tune = game.kit.menu_row(rows,Kind.LINK,tr("TUNER_TITLE"),"",tune.bind("pause"))
	game.hud.tune.show_state(Tuner.label(game.shift))
	update_settings()

func options() -> void:
	game.screen = Mode.OPTIONS
	game.refresh_ui()

func toggle_series() -> void:
	game.series = not game.series
	update_options("series")

# 단추가 아닌 곳을 누르거나 스페이스를 누르면 박자로 센다. 떼기와 키 반복은 무시한다.
func tempo_input(event) -> void:
	var pressed: bool = event is InputEventKey and event.keycode==KEY_SPACE and event.pressed and not event.echo
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION):
		var pos = game.board.get_global_transform().affine_inverse()*event.position
		pressed = event.pressed and not event.canceled and not game.ui.get_children().any(func(node): return node is Button and node.get_rect().has_point(pos))
	if pressed and game.tuner.step!="guide":
		# 박자로 쓴 탭이 곧바로 바뀐 화면의 단추까지 누르지 않게 여기서 끝낸다.
		game.get_viewport().set_input_as_handled()
		game.tuner.tap(game.clock.elapsed())
