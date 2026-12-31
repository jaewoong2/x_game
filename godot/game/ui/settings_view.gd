extends RefCounted

const Difficulty = preload("res://game/difficulty.gd")
const LevelBadge = preload("res://game/ui/level_badge.gd")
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

var game: BroadcastGame

func _init(owner: BroadcastGame) -> void:
	game = owner

func mute() -> void:
	game.muted = not game.muted
	game.sound.set_muted(game.muted)
	if game.hud.has("sound"):
		game.hud.sound.set_kind(AirButton.Icon.MUTED if game.muted else AirButton.Icon.SOUND)
	if game.hud.has("manual"):
		game.hud.manual.text = "소리 켜고 직접 조절" if game.muted else "직접 조절"
		game.hud.start.text = "소리 켜고 시작" if game.muted else "시작하기"

# 푸딩에서 먼저 제공한 가림 해제 설정의 저장 키를 유지한다.
func load_motion() -> void:
	var settings := ConfigFile.new()
	if FileAccess.file_exists(game.motion_file) and settings.load(game.motion_file)==OK:
		game.motion_mode = clampi(int(settings.get_value("screen","reduce",0)),0,2)
		game.guide = settings.get_value("screen","guide",false)==true
		game.stage.keep_guide = settings.get_value("screen","keep_chef",false)==true
		game.shift = clampi(int(settings.get_value("sound","shift",0)),Tuner.Tempo.LOW,Tuner.Tempo.HIGH)
	apply_motion()

func apply_motion() -> void:
	game.stage.reduced = game.motion_mode==1 or (game.motion_mode==0 and DisplayServer.accessibility_should_reduce_animation()==1)
	game.effects.reduced = game.stage.reduced
	game.stage.queue_redraw()
	update_settings("motion")

# 0 자동, 1 켬, 2 끔
func set_motion(mode: int) -> void:
	game.motion_mode = mode
	save_settings()
	apply_motion()

func toggle_guide() -> void:
	game.guide = not game.guide
	save_settings()
	update_settings("guide")

func toggle_background_guide() -> void:
	game.stage.keep_guide = not game.stage.keep_guide
	save_settings()
	update_settings("background_guide")

func set_tier(index: int) -> void:
	if index==Difficulty.Tier.PRO and not game.records.pro_unlocked():
		return
	game.session.tier = index as Difficulty.Tier
	update_options("tier")

func set_coop(on: bool) -> void:
	game.session.relay = on
	update_options("coop")

func set_shift(amount: int) -> void:
	game.shift = amount
	save_settings()

func save_settings() -> void:
	var file := ConfigFile.new()
	file.load(game.motion_file)   # 다른 설정은 그대로 둔다. 없거나 깨진 파일이면 새로 만든다.
	file.set_value("screen","reduce",game.motion_mode)
	file.set_value("screen","guide",game.guide)
	file.set_value("screen","keep_chef",game.stage.keep_guide)
	file.set_value("sound","shift",game.shift)
	game.save_error = file.save(game.motion_file)!=OK

func settings() -> void:
	if game.screen in [Mode.HOME,Mode.ARCADE]:
		game.arcade.return_here = game.screen==Mode.ARCADE
	game.menu_view.menu_music()
	game.screen = Mode.SETTINGS
	game.refresh_ui()

func tune(back := "settings") -> void:
	game.tune_back = back
	game.screen = Mode.TEMPO
	game.tuner.open()

# 박자 맞추기를 마치면 연 곳으로 돌아간다.
func tuned() -> void:
	if game.tune_back=="result":
		game.screen = Mode.RESULT
		game.refresh_ui()
	else:
		settings()

func close_settings() -> void:
	if game.arcade.return_here:
		game.arcade.open()
	else:
		game.menu_view.home(game.picked())

func settings_ui() -> void:
	var column := game.kit.card_column("설정",close_settings)
	var rows := game.kit.row_group(column)
	game.hud.guide = game.kit.menu_row(rows,Kind.SWITCH,"본방 박자 점","위쪽에 박자를 점으로 보여 줘요",toggle_guide)
	game.hud.background_guide = game.kit.menu_row(rows,Kind.SWITCH,"박자 동작 계속 보기","뒤쪽 박자 힌트를 가리지 않아요",toggle_background_guide)
	game.hud.motion = game.kit.menu_row(rows,Kind.PICK,"동작 줄이기","",game.cycle_motion)
	game.hud.motion.mouse_filter = Control.MOUSE_FILTER_STOP
	game.hud.motion_choices = game.kit.choices(game.hud.motion,["자동","켬","끔"],set_motion,17)
	var track: Control = game.hud.motion.get_child(0)
	track.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	track.offset_left = -MenuRow.SIDE-162
	track.offset_right = -MenuRow.SIDE
	track.offset_top = -26
	track.offset_bottom = 26
	game.hud.tune = game.kit.menu_row(rows,Kind.LINK,"박자 맞추기","소리와 박자가 어긋날 때 맞춰요",tune.bind("settings"))
	game.hud.tune.show_state(Tuner.label(game.shift))
	rows = game.kit.row_group(column)
	if game.sponsor.on_sale():
		game.hud.shop = game.kit.menu_row(rows,Kind.LINK,"광고 없음" if game.sponsor.owned else "광고 없애기","",game.sponsor.shop)
		game.hud.shop.show_state("켜짐" if game.sponsor.owned else game.sponsor.link.price())
	game.kit.menu_row(rows,Kind.LINK,"기록 백업","",Extras.pick.bind(game,"backup"))
	game.kit.menu_row(rows,Kind.LINK,"기록 복원","",Extras.pick.bind(game,"restore"))
	game.hud.transfer = game.kit.row_text(column,"복원해도 더 높은 기록이 남아요")
	game.hud.save_warning = game.kit.row_text(column,"설정을 저장하지 못했어요")
	game.hud.save_warning.add_theme_color_override("font_color",RED.darkened(0.16))
	var credits := game.kit.row_text(column,"글꼴 Jua · SIL OFL 1.1 · © 2018 The Jua Project Authors\nAI 음성 Inworld · Minji, Yoona",13,36)
	credits.add_theme_color_override("font_color",Color(INK,0.72))
	update_settings()

func update_settings(changed := "") -> void:
	if not game.hud.has("guide"):
		return
	game.hud.save_warning.visible = game.save_error
	if changed in ["","guide"]:
		game.hud.guide.turn(game.guide,changed=="" or game.stage.reduced)
	if changed in ["","background_guide"]:
		game.hud.background_guide.turn(game.stage.keep_guide,changed=="" or game.stage.reduced)
	if changed in ["","motion"]:
		game.kit.pick(game.hud.motion_choices,game.motion_mode)
		# 자동일 때는 기기 설정을 따라 지금 켜졌는지 함께 알린다.
		var now := "지금 켜짐" if game.stage.reduced else "지금 꺼짐"
		game.hud.motion.show_state("","동작 줄이기",["자동 · "+now,"효과를 줄여요","효과를 다 보여요"][game.motion_mode])

func options_ui() -> void:
	var column := game.kit.card_column("특집 메뉴" if game.remix_mode else "방송 방식",game.menu_view.home.bind(game.picked()))
	var rows := game.kit.row_group(column)
	if game.remix_mode:
		var best := int(game.records.best(Catalog.ENCORE,"bars"))
		var solo := "혼자 도전 · 목숨 3개로 시작" if best==0 else "혼자 도전 · 최고 %d구간 돌파"%best
		var unlocked := game.records.unlocked(Catalog.ENCORE)
		game.hud.encore = door(rows,"무한 앙코르",solo if unlocked else "리믹스 혼자 하기 50%에 열려요",unlocked,game.encore.start_encore)
		unlocked = game.records.unlocked(Catalog.FIRST_DESK)
		game.hud.studio = door(rows,"예능 제작실","효과음, 자막, 컷인을 직접 넣어요" if unlocked else "직장인 편 혼자 하기 50%에 열려요",unlocked,desks)
	elif not game.studio_mode and game.records.unlocked(Track.GIMBAP):
		game.hud.series = game.kit.menu_row(rows,Kind.SWITCH,"5편 이어서","",toggle_series)
	game.kit.menu_row(rows,Kind.LINK,"리믹스 자동 보기" if game.remix_mode else "자동 보기","",game.begin.bind(true))
	game.hud.tiers = game.kit.choices(column,["생방송","프로 PD"],set_tier)
	game.hud.tier_tip = game.kit.row_text(column,"")
	var pair := game.kit.choices(column,["혼자 하기","2인 교대"],func(i: int): set_coop(i==1))
	game.hud.solo = pair[0]
	game.hud.coop = pair[1]
	game.hud.coop_tip = game.kit.row_text(column,"")
	var locked := game.remix_mode and not game.records.unlocked(Track.REMIX)
	game.hud.launch = game.kit.row_button(column,"",game.begin.bind(false),SOFT if locked else RED,22,56)
	game.hud.launch.disabled = locked
	if not locked:
		game.kit.button_icon(game.hud.launch,AirButton.Icon.PLAY)
	update_options()

# 잠기면 이름을 흐리게 하고 여는 방법을 적는다.
func door(rows: Container, title: String, note: String, open: bool, action: Callable) -> Button:
	var row := game.kit.menu_row(rows,Kind.LINK,title,note,action)
	row.disabled = not open
	row.show_state("" if open else "잠김")
	return row

func update_options(changed := "") -> void:
	if not game.hud.has("coop"):
		return
	if changed in ["","tier"]:
		var pro: Button = game.hud.tiers[Difficulty.Tier.PRO]
		pro.disabled = not game.records.pro_unlocked()
		pro.add_theme_color_override("font_disabled_color",Color(INK,0.5))
		game.kit.pick(game.hud.tiers,game.session.tier)
		game.hud.tier_tip.text = "아무 편 별 셋에 열려요" if pro.disabled else ("판정이 엄격하고 박자 점이 꺼져요" if game.session.is_pro() else "기본 판정으로 방송해요")
	if changed!="series":
		game.kit.pick([game.hud.solo,game.hud.coop] as Array[Button],int(game.coop_mode))
		game.hud.coop_tip.text = "둘이 한 구간씩 번갈아 해요" if game.coop_mode else "모든 구간을 혼자 해요"
	if changed!="coop" and game.hud.has("series"):
		game.hud.series.turn(game.series,changed=="" or game.stage.reduced)
	game.hud.launch.text = "김밥 편 50%에 열려요" if game.hud.launch.disabled else ("리믹스 시작" if game.remix_mode else game.menu_view.start_label())

func desks_ui() -> void:
	var column := game.kit.card_column("예능 제작실",options)
	var rows := game.kit.row_group(column)
	game.hud.desks = []
	for i in game.studio_shows.size():
		var track := Catalog.desk_track(i)
		var id := Catalog.record(track)
		var open: bool = game.records.unlocked(id)
		var tip := LevelBadge.caption(Difficulty.analyze(game.studio_shows[i]))
		if not open:
			tip += "  ·  "+game.menu_view.goal(track)
		elif game.records.best(id):
			tip += "  ·  최고 시청률 %.1f%%"%game.records.best(id)
		else:
			tip += "  ·  "+game.studio_shows[i].cue
		game.hud.desks.append(door(rows,game.studio_shows[i].title if open else game.studio_shows[i].short,tip,open,game.menu_view.start_studio.bind(false,i)))

func pause_ui() -> void:
	game.kit.panel(Rect2(Vector2.ZERO,game.board.size),Color("191b2ea8"),0,0)
	game.hud.sound = game.kit.sound_button(334)
	var column := game.kit.card_column("잠깐 쉴까요?",Callable(),game.hud.sound)
	game.kit.row_text(column,"이 구간 처음부터 이어져요" if game.play.continuous else "방금 본 시범부터 이어져요")
	game.kit.button_icon(game.kit.row_button(column,"계속하기",game.clock.count_in,RED,24,64),AirButton.Icon.PLAY)
	if game.play.practice>=0:
		game.kit.button_icon(game.kit.row_button(column,"연습 마치기",game.review_view.exit_practice),AirButton.Icon.TV)
	else:
		var row := game.kit.row_pair(column)
		game.kit.button_icon(game.kit.row_button(row,"처음부터",game.encore.start_encore if game.encore_mode else game.clock.launch.bind(game.play.watch)),AirButton.Icon.RETRY)
		game.kit.button_icon(game.kit.row_button(row,"방송 선택",game.menu_view.home.bind(game.picked())),AirButton.Icon.TV)

func options() -> void:
	game.screen = Mode.OPTIONS
	game.refresh_ui()

func desks() -> void:
	game.screen = Mode.DESKS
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
