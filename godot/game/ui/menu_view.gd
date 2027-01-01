extends RefCounted

const LevelBadge = preload("res://game/ui/level_badge.gd")
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Track = Catalog.Track
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
const AirButton = preload("res://game/air_button.gd")
const Static = preload("res://game/static.gd")
const TitleStage = preload("res://game/title_stage.gd")
const Logo = preload("res://game/ui/title_logo.gd")
const TV = preload("res://art/tv/tv.png")
const INK := Palette.INK
const GOLD := Palette.GOLD   # 켜진 상태와 배지
const RED := Palette.RED    # 가장 중요한 단추 하나
const MIST := Palette.MIST   # 벽 위의 작은 글자와 아이콘
const EDGE := 36.0  # 방송 선택에서 로고, 제목, 별, 시작 단추가 시작하는 세로선
const SPOTS := Catalog.SPOTS   # 특집 채널 미리보기에서 네 박 묶음마다 나오는 방송
const Session = preload("res://game/session.gd")
const Kind = Session.Kind
const Mode = Session.Mode

const Downloads = preload("res://game/ui/studio_downloads.gd")
const DELIVERY := "res://studio_delivery.json"
var game: BroadcastGame
var studio_cache := "user://studio"
var downloads: Downloads

func _init(owner: BroadcastGame) -> void:
	game = owner

# 분리 빌드에만 들어가는 목록이다. 첫 실행에 서버를 조회하지 않는다.
func load_delivery() -> void:
	if FileAccess.file_exists(DELIVERY):
		var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DELIVERY))
		downloads = Downloads.new(game,config.origin,studio_cache,config.rooms)
		game.add_child(downloads)

# 앱을 켜면 처음 나온다. 음악은 반주만 흐르고, 누르면 TV가 켜지면서 방송 선택으로 간다.
func title() -> void:
	game.stage.release_art()
	game.original_play = null
	game.screen = Mode.TITLE
	game.play = sample(game.channel)
	game.refresh_ui()
	menu_music()

func title_ui() -> void:
	# 요리사가 숟가락으로 푸딩을 두드린다. 본방에서 볼 동작을 여기서 먼저 보여 준다.
	game.hud.title = game.kit.put(TitleStage.new(),Rect2(Vector2.ZERO,game.board.size))
	game.hud.title.reduced = game.stage.reduced
	game.hud.title.mount(game.sound,open_tv)
	game.hud.logo = game.hud.title.logo
	game.hud.start = game.hud.title.prompt
	game.hud.title.refresh(0 if game.stage.reduced else game.sound.menu_ms(game.shift))

func open_tv() -> void:
	home(game.picked())
	snow()

# TV 화면에만 지지직을 얹는다. 테두리와 다이얼은 그대로 보인다.
func snow() -> void:
	game.sound.effect("static")
	if not game.stage.reduced:
		game.ui.move_child(game.kit.put(Static.new(),game.hud.screen),0)

# 누를 때는 기기에 준비된 그림만 요청한다. 해금·설치·화면 전환은 선택이 확정된 뒤에 한다.
func hint_dial(slot: int) -> void:
	if slot<0:
		game.stage.cast.content.cancel_hint()
		return
	if game.screen!=Mode.HOME or game.remix_mode or slot==game.dial.value:
		return
	var track := Catalog.desk_track(slot) if game.studio_mode else slot
	if track==Track.REMIX or (downloads and (downloads.pack or downloads.missing(track))):
		return
	game.stage.prefetch(track,true)

func turn_dial(slot: int) -> void:
	if game.screen==Mode.ARCADE:
		game.arcade.turn(slot)
		return
	home(Catalog.desk_track(slot) if game.studio_mode else slot)

# 잠긴 방에서는 바로 앞 조건을 보여 주고, 실제로 갈 수 있는 가장 가까운 방을 연다.
func available(index: int) -> int:
	while not game.records.unlocked(Catalog.record(index)):
		index = Catalog.previous_track(index)
	return index

func home(index: int) -> void:
	game.editions.active = false
	game.stage.challenge = false
	var switching := game.screen==Mode.HOME and index!=game.picked()
	if switching:
		game.dial_used = true
	game.original_play = null
	if index>=Catalog.CHANNELS:
		game.session.kind = Kind.STUDIO
		game.session.desk = Catalog.desk_index(index)
	else:
		game.regular_pick = index
		game.session.kind = Kind.REMIX if index==Track.REMIX else Kind.STANDARD
		if not game.remix_mode:
			game.channel = index
	game.encore.encore_speed = 1.0
	game.effects.clear()
	game.screen = Mode.HOME
	game.editions.sync(index)
	if downloads:
		downloads.select(index)
	if downloads and downloads.pack:
		game.play = sample(index)
	else:
		tune_in(Track.PUDDING if game.remix_mode else index)
	game.refresh_ui()
	menu_music()
	preview(game.sound.menu_ms(game.shift))
	if switching:
		game.sound.effect("dial")
		snow()

func in_menu() -> bool:
	return game.screen in [Mode.TITLE,Mode.HOME,Mode.OPTIONS,Mode.SETTINGS,Mode.CHERRY,Mode.EDITIONS] or (game.screen==Mode.ALBUM and game.album_return in [Mode.HOME,Mode.ARCADE]) or game.screen==Mode.ARCADE and game.arcade.in_menu()

func menu_music() -> void:
	if not game.unfocused and not game.backgrounded:
		game.sound.menu(-1 if game.screen==Mode.TITLE else Track.BLEEP if game.screen==Mode.ARCADE or (downloads and downloads.pack) else game.stage.channel)

# 선택한 채널과 관계없이 같은 반주 위에 시범 네 묶음을 반복한다.
func preview(song_ms: int) -> void:
	if downloads and downloads.pack:
		return
	if game.remix_mode and not game.stage.reduced:
		var slot: int = posmod(song_ms,32000)/Round.GROUP
		var spot: int = SPOTS[slot]
		if spot!=game.stage.channel:
			tune_in(spot)
			game.sound.lead = spot
			game.ui.move_child(game.kit.put(Static.new(),game.hud.screen),0)
		game.stage.prefetch(SPOTS[(slot+1)%SPOTS.size()])
	var ms := 2900 if game.stage.reduced else Round.INTRO+posmod(song_ms,4*Round.GROUP)
	# 제작실 리믹스는 세 방이 한 구간씩 교대하는 7~10구간을 보여 준다.
	if game.picked()==Track.STUDIO_REMIX and not game.stage.reduced:
		ms = roundi(game.play.bar_starts[6])+posmod(song_ms,4*Round.GROUP)
	game.stage.refresh(ms,game.play.live_result(ms))
	if game.stage.reduced:
		return
	var pulse := beat_pulse(song_ms)
	var accent := posmod(song_ms,2*Round.BEAT)<Round.BEAT
	game.hud.left.scale.y = 1+0.08*pulse if accent else 1.0
	game.hud.right.scale.y = 1.0 if accent else 1+0.08*pulse
	game.wall.throb(pulse)

# 메뉴 음악은 120 BPM 하나다. 미리보기는 본방 빠르기 대신 메뉴 음악에 맞춘다.
func sample(index: int) -> Round:
	return Round.new(game.show_data(index).merged({"bpm":120},true),true)

# TV 화면에 방송 하나를 맞춘다. 특집에서는 다섯 방송이 돌아가며 나온다.
func tune_in(index: int) -> void:
	game.play = sample(index)
	game.stage.setup(index,game.play,false,game.remix_mode and not game.stage.reduced)

func beat_pulse(song_ms: int) -> float:
	return pow(1.0-posmod(song_ms,Round.BEAT)/float(Round.BEAT),3)

func goal(index: int) -> String:
	if index>=Catalog.CHANNELS:
		var before: String = game.show_data(Catalog.previous_track(index)).short
		return "%s 혼자 50%%에 열려요"%before
	if not game.records.unlocked(index):
		return "%s 편 시청률 50%%로 열려요" % game.shows[index-1].short
	if index==Track.GIMBAP and not game.records.unlocked(Track.REMIX):
		return "시청률 50%에 리믹스가 열려요"
	if index<Track.GIMBAP and not game.records.unlocked(index+1):
		return "시청률 50%에 다음 방송이 열려요"
	if game.records.best(index) < Records.STICKER:
		return "시청률 70%에 기념 스티커를 받아요"
	if game.records.best(index) < Records.ENDING:
		return "시청률 90%에 특별 엔딩이 열려요"
	# 특별 엔딩 다음 목표는 왕관이다. 모두 정확하고 헛친 것이 없어야 한다.
	var total: int = Round.new(game.show_data(index),true,-1,false,true).total
	var exact: int = game.records.best(index,"solo_exact" if game.show_data(index).has("solo_patterns") else "exact")
	if game.records.best(index,"crown"):
		return "왕관까지 받았어요!"
	return "모두 딱 맞추면 왕관을 받아요" if exact==0 else "딱 맞춤 %d/%d · 왕관까지 %d번"%[mini(exact,total),total,maxi(1,total-exact)]

func start_label() -> String:
	if game.cherry_mode:
		return "체리 특집 시작"
	var prefix := "2인 " if game.coop_mode else ""
	return prefix+("5편 시작" if game.series and not game.remix_mode and not game.studio_mode and game.records.unlocked(Track.GIMBAP) else "방송 시작")

func menu() -> void:
	var now := game.picked()
	var record := game.session.record_id(game.channel)
	var open: bool = game.records.unlocked(record)
	var k: float = 420.0/game.marks.tv[0]
	var at := game.kit.tv_place()
	if downloads and downloads.pack:
		downloads.screen(open)
	game.kit.tv_body(at)
	var d: Array = game.marks.dial
	# 손잡이의 중심을 TV 하단 가운데에 맞춘다.
	game.dial.position = at+(Vector2(d[0],d[1]-20)-Vector2.ONE*d[2])*k
	game.dial.size = Vector2.ONE*2*d[2]*k
	game.dial.still = game.stage.reduced
	game.dial.band(game.studio_mode,game.records)
	game.dial.choose(game.session.desk if game.studio_mode else now)
	bands(at.y,int(game.studio_mode))
	# 제목의 첫 낱말은 크게, 나머지는 작게. 묶음의 가운데가 다이얼과 같은 높이다.
	var middle := game.dial.get_rect().get_center().y
	var said: PackedStringArray = game.show_data().title.split(" ",true,1)
	if now==Track.STUDIO_REMIX:
		said = game.show_data().short.split(" ")
	elif game.studio_mode:
		said[0] = game.show_data().short
	game.hud.name = game.kit.side_words(said[0],middle-46,35,INK)
	if said.size()>1:
		game.kit.side_words(said[1],middle-15,22,INK)
	# 다이얼 왼쪽 글판에서 난이도와 달성도를 한 줄씩 나눠 둔다.
	# 첫 방송을 50%로 마치기 전에는 시작, 연습, 방송 방식만 보여 준다.
	var newcomer: bool = now==Track.PUDDING and game.records.best(Track.PUDDING)<Records.NEXT
	level_badge(middle,open and not newcomer and not (downloads and downloads.pack))
	var last := available(now)
	if not open:
		var tip: String = goal(now) if game.studio_mode else ("%s 편 별 하나면 열려요"%game.shows[last].short if last==now-1 else "앞 방송부터 차례로 열려요")
		game.hud.tip = game.kit.side_words(tip,middle+46,16,Color("7a5a48"))
	elif not game.dial_used and range(Catalog.CHANNELS).all(func(i): return game.records.best(i)==0):
		game.hud.tip = game.kit.side_words("다이얼을 돌려 보세요",middle+46,16,Color("7a5a48"))
	else:
		game.hud.goals = game.kit.put(game.editions.goals(),Rect2(EDGE,middle+30,150,34))
	header()
	var row: float = at.y+game.marks.tv[1]*k+24
	var start := Rect2(EDGE,row,420-2*EDGE,64)
	var below := row+92-24
	if downloads and downloads.pack:
		downloads.buttons(start,below,open,last)
		return
	if open:
		game.kit.button_icon(game.kit.button(start_label(),start,game.editions.go,RED,24),AirButton.Icon.PLAY)
		var extra := game.remix_mode and game.records.unlocked(Catalog.ENCORE)
		game.hud.practice = game.kit.small_link("연습",Rect2(92,below,96,48) if newcomer else Rect2(36,below,64 if extra else 96,48),game.review_view.practice.bind(0))
		if not newcomer:
			game.hud.extras = game.kit.small_link("번외편",Rect2(104 if extra else 162,below,84 if extra else 96,48),game.editions.extras)
		if extra:
			game.hud.encore = game.kit.small_link("무한 앙코르",Rect2(192,below,96,48),game.encore.start_encore)
		game.hud.options = game.kit.small_link("특집 메뉴" if game.remix_mode else "방송 방식",Rect2(232 if newcomer else 288,below,96,48),game.settings_view.options)
	else:
		# 미리 보기는 TV에서 이미 나온다. 큰 단추는 지금 할 수 있는 방송으로 보낸다.
		var target: String = "%s 하러 가기"%game.show_data(last).short if last>=Catalog.CHANNELS else "%s 편 하러 가기"%game.shows[last].short
		game.hud.go = game.kit.button_icon(game.kit.button(target,start,home.bind(last),RED,24),AirButton.Icon.TV)
		if game.remix_mode:
			game.kit.small_link("미리 보기",Rect2(92,below,96,48),game.begin.bind(true))
			game.hud.options = game.kit.small_link("특집 메뉴",Rect2(232,below,96,48),game.settings_view.options)
		else:
			game.kit.small_link("미리 보기",Rect2(162,below,96,48),game.begin.bind(true))

# 다이얼 왼쪽의 난이도 배지. 고를 수 있으면 화살표가 붙고, 위아래로 넓힌 자리까지 눌린다.
func level_badge(middle: float, choosable: bool) -> void:
	var view := game.editions
	var badge := LevelBadge.new(view.level_info(),view.badge(),choosable)
	game.hud.level = game.kit.put(badge,Rect2(Vector2(EDGE,middle),badge.custom_minimum_size))
	if not choosable:
		return
	var press := game.kit.menu_link("",Rect2(EDGE-8,middle-10,badge.size.x+16,48),view.open)
	press.accessibility_name = badge.accessibility_name+", 바꾸기"
	press.button_down.connect(func(): badge.modulate = Color(0.86,0.86,0.86))
	press.button_up.connect(func(): badge.modulate = Color.WHITE)
	game.hud.difficulty = press
	if view.glow==view.track:
		view.glow = -1
		if not game.stage.reduced:
			badge.pivot_offset = badge.size/2
			var shine := badge.create_tween().set_loops(2)
			shine.tween_property(badge,"scale",Vector2.ONE*1.08,0.16)
			shine.parallel().tween_property(badge,"modulate",Color(1.25,1.25,1.25),0.16)
			shine.tween_property(badge,"scale",Vector2.ONE,0.24)
			shine.parallel().tween_property(badge,"modulate",Color.WHITE,0.24)

# 안테나 양옆의 밴드. 0 정규 방송, 1 예능 제작실, 2 오락실. TV 화면과 시작 버튼 높이는 그대로 유지한다.
func bands(top: float, active: int) -> void:
	game.hud.bands = []
	var goes: Array[Callable] = [home.bind(game.regular_pick),home.bind(Catalog.desk_track(game.session.desk)),game.arcade.open]
	for i in 3:
		var tab := game.kit.small_link(["정규 방송","제작실","오락실"][i],Rect2([36,281,342][i],top-3,[72,58,58][i],48),goes[i])
		tab.accessibility_name = ["정규 방송","예능 제작실","오락실"][i]
		tab.disabled = i==active
		if i==active:
			tab.add_theme_color_override("font_disabled_color",GOLD)
			tab.accessibility_name += " 선택됨"
			game.kit.panel(Rect2(tab.get_rect().get_center().x-3,top+34,6,6),GOLD,3,0)
		game.hud.bands.append(tab)

# 로고, 스티커, 소리, 설정. 방송 선택과 오락실이 함께 쓴다.
func header() -> void:
	# 작은 로고는 두 글자씩 번갈아 반응한다.
	for i in 2:
		var word := game.kit.put(Logo.new(i),Rect2(EDGE+i*66,8,66,44))
		word.pivot_offset = Vector2(33,42)
		game.hud[["left","right"][i]] = word
	# 스티커, 소리, 설정의 가운데가 52씩 떨어지고 톱니바퀴의 오른쪽 끝이 세로선에 온다.
	game.hud.album = game.kit.air_button(AirButton.Icon.STICKER,231,game.result_view.album.bind(-1))
	game.hud.album.nudge = -8
	game.hud.album.accessibility_name += " %d/5"%game.records.count()
	game.hud.sound = game.kit.sound_button(295)
	game.hud.settings = game.kit.air_button(AirButton.Icon.GEAR,347,game.settings_view.settings)
	for icon in [game.hud.album,game.hud.sound,game.hud.settings]:
		icon.position.y = 5
		icon.size = Vector2(52,52)
	game.kit.words(str(game.records.count()),21,20,16,MIST,264,20)

func start_remix(watch := false) -> void:
	if not watch and not game.records.unlocked(Track.REMIX):
		return
	game.session.kind = Kind.REMIX
	game.begin(watch)

func start_studio(watch := false, desk := -1) -> void:
	if desk < 0:
		desk = game.session.desk
	if not watch and not game.records.unlocked(Catalog.record(Catalog.desk_track(desk))):
		return
	game.session.kind = Kind.STUDIO
	game.session.desk = desk
	game.begin(watch)

# 돌리는 동안 화면을 새로 그려도 끊기지 않게 다이얼의 손가락은 여기서 따라간다.
func dial_input(event) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT,KEY_RIGHT]:
		turn_dial(posmod(game.dial.value+(1 if event.keycode==KEY_RIGHT else -1),game.dial.slots))
	if event.device==InputEvent.DEVICE_ID_EMULATION or not (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse):
		return
	var id: int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -3
	var at: Vector2 = game.dial.get_global_transform().affine_inverse()*event.position
	var held := game.dial.finger==id
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		game.dial.drag(id,at)
	elif event is InputEventScreenTouch or event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			held = game.dial.press(id,at)
		else:
			game.dial.release(id,at,event.is_canceled())
	if held:
		game.get_viewport().set_input_as_handled()
