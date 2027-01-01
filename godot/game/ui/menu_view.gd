extends RefCounted

const MenuRow = preload("res://game/ui/menu_row.gd")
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
const BANDS := ["MENU_BAND_REGULAR","MENU_BAND_STUDIO","MENU_BAND_ARCADE"]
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

func tune_from_list(band: int, slot: int) -> void:
	game.kit.close_list()
	if band==2:
		game.arcade.open(slot)
	else:
		home(Catalog.desk_track(slot) if band==1 else slot)

func turn_dial(slot: int, count_spin := true) -> void:
	if game.screen==Mode.ARCADE:
		game.arcade.turn(slot)
		return
	var track := Catalog.desk_track(slot) if game.studio_mode else slot
	var turned := game.screen==Mode.HOME and track!=game.picked()
	home(track)
	if turned and count_spin:
		game.photos.turned()

# 잠긴 방에서는 바로 앞 조건을 보여 주고, 실제로 갈 수 있는 가장 가까운 방을 연다.
func available(index: int) -> int:
	while not game.records.unlocked(Catalog.record(index)):
		index = Catalog.previous_track(index)
	return index

func home(index: int) -> void:
	game.shorts.active = false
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
	return game.screen in [Mode.TITLE,Mode.HOME,Mode.OPTIONS,Mode.SETTINGS,Mode.CHERRY,Mode.EDITIONS] or (game.screen==Mode.ALBUM and game.album_return in [Mode.HOME,Mode.ARCADE]) or game.screen==Mode.ARCADE and game.arcade.step in [game.arcade.Step.HUB,game.arcade.Step.MIX]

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
	# 메뉴 음악 한 바퀴에 첫 여덟 구간을 보여 주면 다섯 방이 모두 나온다.
	if game.picked()==Track.STUDIO_REMIX and not game.stage.reduced:
		ms = Round.INTRO+posmod(song_ms,8*Round.GROUP)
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
		return tr("GOAL_OPEN_SOLO").format({"name":before})
	if not game.records.unlocked(index):
		return tr("GOAL_OPEN_SHOW").format({"name":game.shows[index-1].short})
	if index==Track.GIMBAP and not game.records.unlocked(Track.REMIX):
		return tr("GOAL_REMIX")
	if index<Track.GIMBAP and not game.records.unlocked(index+1):
		return tr("GOAL_NEXT")
	if game.records.best(index) < Records.STICKER:
		return tr("GOAL_STICKER")
	if game.records.best(index) < Records.ENDING:
		return tr("GOAL_ENDING")
	# 특별 엔딩 다음 목표는 왕관이다. 모두 정확하고 헛친 것이 없어야 한다.
	var total: int = Round.new(game.show_data(index),true,-1,false,true).total
	var exact: int = game.records.best(index,"solo_exact")
	if game.records.best(index,"crown"):
		return tr("GOAL_CROWNED")
	return tr("GOAL_CROWN") if exact==0 else tr("GOAL_CROWN_LEFT").format({"hits":mini(exact,total), "total":total, "left":maxi(1,total-exact)})

func start_label() -> String:
	if game.cherry_mode:
		return tr("CHERRY_START")
	var prefix := tr("MENU_DUO_PREFIX") if game.coop_mode else ""
	return prefix+(tr("MENU_START_SERIES") if game.series and not game.remix_mode and not game.studio_mode and game.records.unlocked(Track.GIMBAP) else tr("MENU_START"))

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
	# 띄어 쓰지 않는 말도 있으므로 제목이 방송 이름으로 시작하면 그 이름에서 나눈다.
	var show := game.show_data()
	var said: PackedStringArray = show.title.split(" ",true,1)
	if now==Track.STUDIO_REMIX:
		said = show.short.split(" ",true,1)
	elif show.title.begins_with(show.short):
		said = PackedStringArray([show.short,show.title.trim_prefix(show.short).lstrip(" :·")])
	game.hud.name = game.kit.side_words(said[0],middle-46,35,INK)
	if said.size()>1:
		game.kit.side_words(said[1],middle-15,preload("res://game/cutin.gd").fit(said[1],188,22),INK)
	# 다이얼 왼쪽 글판에서 난이도와 달성도를 한 줄씩 나눠 둔다.
	# 첫 방송을 50%로 마치기 전에는 시작, 연습, 방송 방식만 보여 준다.
	var newcomer: bool = now==Track.PUDDING and game.records.best(Track.PUDDING)<Records.NEXT
	level_badge(middle,open and not newcomer and not (downloads and downloads.pack))
	var last := available(now)
	if not open:
		var tip := goal(now) if game.studio_mode or last==now-1 else tr("MENU_IN_ORDER")
		game.hud.tip = game.kit.side_words(tip,middle+46,16,Color("7a5a48"))
	elif newcomer:
		game.hud.tip = game.kit.side_words(tr("MENU_FIRST_GOAL"),middle+46,16,INK)
	else:
		game.hud.goals = game.kit.put(game.editions.goals(),Rect2(EDGE,middle+30,150,34))
	header()
	var row: float = at.y+game.marks.tv[1]*k+game.kit.deck_gap()
	var start := Rect2(EDGE,row,420-2*EDGE,64)
	var below := row+72
	if downloads and downloads.pack:
		downloads.buttons(start,below,open,last)
		return
	if open:
		game.hud.launch = game.tickets.attach(game.kit.button(start_label(),start,Callable(),RED,24),game.editions.go,AirButton.Icon.PLAY)
		var extra := game.remix_mode and game.records.unlocked(Catalog.ENCORE)
		var rows := tools(below,tr("MENU_MORE_PRACTICE"),tr("MENU_TOOLS"),2+int(not newcomer)+int(extra))
		game.hud.practice = game.kit.menu_row(rows,MenuRow.Kind.LINK,tr("MENU_PRACTICE"),tr("MENU_PRACTICE_NOTE"),game.review_view.practice.bind(0))
		game.hud.watch_free = game.kit.menu_row(rows,MenuRow.Kind.LINK,tr("MENU_DEMO"),tr("MENU_DEMO_NOTE"),game.begin.bind(true))
		if not newcomer:
			game.hud.extras = game.kit.menu_row(rows,MenuRow.Kind.LINK,tr("MENU_EXTRAS"),tr("MENU_EXTRAS_NOTE"),game.editions.extras)
		if extra:
			game.hud.encore = game.kit.menu_row(rows,MenuRow.Kind.LINK,tr("MENU_ENCORE"),tr("MENU_ENCORE_NOTE"))
			game.tickets.guard(game.hud.encore,game.encore.start_encore.bind(true))
		var options := tr("MENU_REMIX_OPTIONS") if game.remix_mode else tr("MENU_OPTIONS")
		game.hud.options = game.kit.menu_row(rows,MenuRow.Kind.LINK,options,tr("MENU_OPTIONS_NOTE"),game.settings_view.options)
		game.tickets.offer_practice(start,0,[game.hud.launch,game.hud.practice])
		game.hud.free_practice.visibility_changed.connect(update_more)
		update_more()
	else:
		# 미리 보기는 TV에서 이미 나온다. 큰 단추는 지금 할 수 있는 방송으로 보낸다.
		var target: String = tr("MENU_GOTO").format({"name":game.show_data(last).short}) if last>=Catalog.CHANNELS else tr("MENU_GOTO_SHOW").format({"name":game.shows[last].short})
		game.hud.go = game.kit.button_icon(game.kit.button(target,start,home.bind(last),RED,24),AirButton.Icon.TV)
		if game.remix_mode:
			game.kit.menu_link(tr("MENU_PREVIEW"),Rect2(92,below,96,48),game.begin.bind(true))
			game.hud.options = game.kit.menu_link(tr("MENU_REMIX_OPTIONS"),Rect2(232,below,96,48),game.settings_view.options)
		else:
			game.kit.menu_link(tr("MENU_PREVIEW"),Rect2(162,below,96,48),game.begin.bind(true))

func update_more() -> void:
	if game.hud.has("more") and game.hud.has("free_practice"):
		var caption := tr("MENU_DEMO") if game.hud.free_practice.visible else tr("MENU_PRACTICE")
		game.hud.more.text = tr("MENU_MORE").format({"name":caption})
		game.hud.more.accessibility_name = tr("MENU_MORE_A11Y").format({"name":caption})

# 시작 아래에는 한 줄만 남긴다. 시청권이 충전되면 같은 목록 안에서 연습과 시범이 교대한다.
func tools(y: float, caption: String, title: String, count: int) -> VBoxContainer:
	var kit := game.kit
	var shade := backdrop(title)
	game.hud.tools = shade
	shade.hide()
	var h := 96+68*count
	var sheet := kit.panel(Rect2(18,game.board.size.y-h-16,384,h),Palette.PAPER,26,0)
	sheet.reparent(shade,false)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	var heading := kit.words(title,14,48,24,INK,24,248)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.reparent(sheet,false)
	kit.button(tr("UI_CLOSE"),Rect2(288,14,72,48),kit.close_list).reparent(sheet,false)
	var column := VBoxContainer.new()
	sheet.add_child(column)
	column.position = Vector2(18,76)
	column.size = Vector2(348,h-96)
	var link := kit.menu_link(caption,Rect2(78,y,240,48),show_sheet.bind(shade))
	link.add_theme_color_override("font_color",MIST)
	link.accessibility_name = tr("MENU_TOOLS_A11Y").format({"title":title, "name":caption})
	link.draw.connect(draw_up.bind(link))
	game.hud.more = link
	return kit.row_group(column)

func draw_up(link: Button) -> void:
	var at := link.size/2+Vector2(Palette.FONT.get_string_size(link.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x/2+16,0)
	link.draw_polyline(PackedVector2Array([at+Vector2(-6,3),at-Vector2(0,3),at+Vector2(6,3)]),MIST,2.5,true)

# 다이얼 왼쪽의 난이도 배지. 고를 수 있으면 화살표가 붙고, 위아래로 넓힌 자리까지 눌린다.
func level_badge(middle: float, choosable: bool) -> void:
	var view := game.editions
	var badge := LevelBadge.new(view.level_info(),view.badge(),choosable)
	game.hud.level = game.kit.put(badge,Rect2(Vector2(EDGE,middle),badge.custom_minimum_size))
	if not choosable:
		return
	var press := game.kit.menu_link("",Rect2(EDGE-8,middle-10,badge.size.x+16,48),view.open)
	press.accessibility_name = tr("MENU_BADGE_A11Y").format({"name":badge.accessibility_name})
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

# 화살표와 TV 스와이프는 같은 방향으로 순환한다. 가운데 이름은 편성표를 연다.
func bands(top: float, active: int) -> void:
	var kit := game.kit
	var y := kit.tv_heading_y(top)
	game.hud.band = active
	game.hud.bands = []
	for i in BANDS.size():
		var direction := 0 if active==i else (1 if i==(active+1)%BANDS.size() else -1)
		var center := Vector2(210+direction*95,y+24)
		var size := Vector2(130 if direction==0 else 60,48)
		var action := lineup.bind(active) if direction==0 else change_band.bind(i)
		var tab := kit.menu_link("",Rect2(center-size/2,size),action)
		tab.accessibility_name = tr(BANDS[i])
		if direction==0:
			tab.accessibility_name = tr("MENU_TAB_A11Y").format({"name":tr(BANDS[i])})
			tab.tooltip_text = tr("LINEUP_TITLE")
			game.hud.schedule = tab
		else:
			tab.tooltip_text = tr(BANDS[i])
		tab.draw.connect(draw_band.bind(tab,direction,active))
		game.hud.bands.append(tab)

func draw_band(tab: Button, direction: int, active: int) -> void:
	var ink := GOLD if tab.button_pressed or tab.is_hovered() else MIST
	var at := tab.size/2-Vector2(0,4)
	if direction:
		var end := at-Vector2(4*direction,0)
		tab.draw_polyline(PackedVector2Array([end-Vector2(0,7),at+Vector2(4*direction,0),end+Vector2(0,7)]),ink,3.5,true)
		return
	# 전환 거리까지 끌면 손을 떼기 전에 목적지를 보여 준다.
	if game.hud.has("swipe"):
		active = game.hud.swipe.target
	var font := Palette.FONT
	var width := font.get_string_size(tr(BANDS[active]),HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
	var start := at-Vector2((width+25)*0.5,0)
	for y in [-6,0,6]:
		tab.draw_line(start+Vector2(0,y),start+Vector2(16,y),ink,2.5,true)
	tab.draw_string(font,start+Vector2(25,8),tr(BANDS[active]),HORIZONTAL_ALIGNMENT_LEFT,-1,24,Palette.LIGHT)
	var x := at.x-21
	for i in BANDS.size():
		var point := Vector2(x+3,41)
		if active==i:
			tab.draw_line(point,point+Vector2(10,0),GOLD,6,true)
			tab.draw_circle(point,3,GOLD,true,-1,true)
			tab.draw_circle(point+Vector2(10,0),3,GOLD,true,-1,true)
			x += 10
		else:
			tab.draw_circle(point,3,Color(MIST,0.6),true,-1,true)
		x += 13

func change_band(band: int) -> void:
	game.dial.let_go()
	match band:
		0: home(game.regular_pick)
		1: home(Catalog.desk_track(game.session.desk))
		2: game.arcade.open()

func backdrop(title: String) -> Button:
	var kit := game.kit
	var shade := kit.button("",Rect2(Vector2.ZERO,game.board.size),kit.close_list)
	var dim := kit.box(Color(Palette.NEWS_NIGHT,0.82),0,0)
	for state in ["normal","hover","pressed","hover_pressed"]:
		shade.add_theme_stylebox_override(state,dim)
	shade.accessibility_name = tr("UI_CLOSE_NAMED").format({"name":title})
	return shade

func show_sheet(shade: Button, animate := true) -> void:
	game.dial.let_go()
	game.dial.hide()
	cancel_swipe()
	game.hud.list = shade
	shade.move_to_front()
	shade.show()
	if animate:
		game.kit.arrive(shade.get_child(0))

# 편성표 안에서 방송국을 둘러봐도 실제 TV는 한 편을 고를 때만 바뀐다.
func lineup(active: int) -> void:
	var browsing := game.hud.has("list")
	if browsing:
		if not game.hud.has("lineup"):
			return
		game.kit.close_list()
	var kit := game.kit
	var shade := backdrop(tr("LINEUP_TITLE"))
	game.hud.lineup = []
	game.hud.lineup_tabs = []
	# 방송국을 바꿔도 탭과 닫기의 자리는 고정하고, 행 높이로 남는 공간을 나눈다.
	var counts := [Catalog.CHANNELS,Catalog.DESKS,game.arcade.GAMES.size()]
	var count: int = counts[active]
	var height := 188+int(counts.max())*72
	var pitch := (height-188.0)/count
	var inset := (pitch-72)/2
	var sheet := kit.panel(Rect2(18,(game.board.size.y-height)/2,384,height),Palette.PAPER,26,0)
	sheet.reparent(shade,false)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	var title := kit.words(tr("LINEUP_TITLE"),12,48,25,INK,24,250)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.reparent(sheet,false)
	kit.button(tr("UI_CLOSE"),Rect2(288,12,72,48),kit.close_list).reparent(sheet,false)
	for i in BANDS.size():
		var tab := kit.menu_link(tr(BANDS[i]),Rect2(20+i*116,68,112,48),lineup.bind(i))
		tab.reparent(sheet,false)
		tab.disabled = i==active
		tab.add_theme_stylebox_override("disabled",kit.selected_style)
		for state in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]:
			tab.add_theme_color_override(state,INK if tab.disabled else Palette.DUSK)
		game.hud.lineup_tabs.append(tab)
	for i in count:
		var channel := Catalog.desk_track(i) if active==1 else i
		var label: String
		var hint: String
		if active==2:
			var entry: Dictionary = game.arcade.GAMES[i]
			label = game.arcade.full_title(i)
			hint = tr(entry.tip) if entry.tip else tr("LINEUP_TOYS_HINT")
		else:
			var show := game.show_data(channel)
			label = show.title
			if active==1:
				label = show.short if channel==Track.STUDIO_REMIX else show.short+"  ·  "+label.trim_prefix(show.short).lstrip(" :·")
			var id := Catalog.record(channel)
			var best: float = game.records.best(id)
			hint = tr("LINEUP_BEST").format({"pct":"%.1f"%best}) if best>0 else tr("LINEUP_FIRST")
			if not game.records.unlocked(id):
				hint = tr("LINEUP_LOCKED").format({"name":game.show_data(Catalog.previous_track(channel)).short})
		var current: bool = active==game.hud.band and i==game.dial.value
		var row := kit.button("",Rect2(20,128+i*pitch,344,pitch-8),tune_from_list.bind(active,i),GOLD if current else Palette.LIGHT)
		row.reparent(sheet,false)
		row.accessibility_name = tr("LINEUP_ROW_A11Y").format({"n":i+1, "name":label, "hint":hint})
		if current:
			row.accessibility_name = tr("UI_SELECTED_NAMED").format({"name":row.accessibility_name})
		var number := kit.words("%02d"%(i+1),10+inset,40,21,Palette.LIGHT,10,44)
		number.add_theme_stylebox_override("normal",kit.box(Palette.NIGHT,13,0))
		number.reparent(row,false)
		var name_label := kit.words(label,5+inset,28,preload("res://game/cutin.gd").fit(label,242,20),INK,66,246)
		var note := kit.words(hint,32+inset,23,16,Palette.DUSK,66,252)
		for line in [name_label,note]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			line.reparent(row,false)
		kit.words(">",9+inset,42,20,INK,314,24).reparent(row,false)
		game.hud.lineup.append(row)
	kit.words(tr("LINEUP_PICK_GAME") if active==2 else tr("LINEUP_PICK_SHOW"),height-52,32,17,Palette.DUSK,0,384).reparent(sheet,false)
	show_sheet(shade,not browsing)

# 로고, 스티커, 소리, 설정. 방송 선택과 오락실이 함께 쓴다.
func header() -> void:
	var y := game.kit.header_y()
	for i in 2:
		var word := game.kit.put(Logo.new(i),Rect2(18+i*58,y+5,58,39))
		word.pivot_offset = Vector2(29,36)
		game.hud[["left","right"][i]] = word
	if game.screen==Mode.HOME and not game.remix_mode and not game.studio_mode and not (downloads and downloads.pack):
		today_icon(Vector2(198,y),game.shorts.open)
	game.hud.album = game.kit.air_button(AirButton.Icon.STICKER,250,game.result_view.album.bind(-1))
	game.hud.album.accessibility_name += " %d/5"%game.records.count()
	game.hud.sound = game.kit.sound_button(302)
	game.hud.settings = game.kit.air_button(AirButton.Icon.GEAR,354,game.settings_view.settings)
	for icon in [game.hud.album,game.hud.sound,game.hud.settings]:
		icon.position.y = y
		icon.size = Vector2(50,50)
	var clock := game.kit.words("",37,17,15,Palette.BEAT_GOLD,0,50)
	clock.reparent(game.hud.settings,false)
	clock.size = Vector2(50,17)
	game.hud.ticket_clock = clock
	game.tickets.refresh()
	game.photos.badge()

func today_icon(at: Vector2, action: Callable) -> void:
	var today := game.kit.air_button(AirButton.Icon.TODAY,at.x,action)
	today.position.y = at.y
	today.size = Vector2(50,50)
	today.accessibility_name = tr("SHORTS_ICON_A11Y")
	today.tooltip_text = today.accessibility_name
	game.hud.today = today
	game.shorts.refresh_day()
	if game.shorts.Book.read(game.records,game.shorts.Book.DAY)!=game.shorts.date:
		game.kit.panel(Rect2(35,6,9,9),Palette.MINT,5,0).reparent(today,false)

func start_remix(watch := false, warmup := false) -> void:
	if not watch and not game.records.unlocked(Track.REMIX):
		return
	var previous := game.session.kind
	game.session.kind = Kind.REMIX
	if not game.begin(watch,warmup) and game.screen!=Mode.HOME:
		game.session.kind = previous

func start_studio(watch := false, desk := -1, warmup := false) -> void:
	if desk < 0:
		desk = game.session.desk
	if not watch and not game.records.unlocked(Catalog.record(Catalog.desk_track(desk))):
		return
	var previous := game.session.kind
	var old_desk := game.session.desk
	game.session.kind = Kind.STUDIO
	game.session.desk = desk
	if not game.begin(watch,warmup) and game.screen!=Mode.HOME:
		game.session.kind = previous
		game.session.desk = old_desk

# 돌리는 동안 화면을 새로 그려도 끊기지 않게 다이얼의 손가락은 여기서 따라간다.
func dial_input(event) -> void:
	if game.hud.has("list") or game.tickets.modal_open():
		return
	if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT,KEY_RIGHT]:
		turn_dial(posmod(game.dial.value+(1 if event.keycode==KEY_RIGHT else -1),game.dial.slots))
	if event.device==InputEvent.DEVICE_ID_EMULATION or not (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse):
		return
	var id: int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -3
	if swipe_input(event,id):
		game.get_viewport().set_input_as_handled()
		return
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

func cancel_swipe() -> void:
	if game.hud.erase("swipe"):
		game.hud.schedule.queue_redraw()

# TV 유리나 방송국 이름에서 시작한 가로 동작만 받는다. 짧게 누르면 원래 단추로 보낸다.
func swipe_input(event: InputEvent, id: int) -> bool:
	if not game.hud.has("band"):
		return false
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
		return false
	var motion := event is InputEventScreenDrag or event is InputEventMouseMotion
	var at: Vector2 = game.board.get_global_transform().affine_inverse()*event.position
	if not motion and event.pressed:
		if game.hud.has("swipe"):
			cancel_swipe()
			return false
		var glass: bool = game.hud.screen.has_point(at)
		var more: bool = game.hud.has("more") and game.hud.more.get_rect().has_point(at)
		if game.dial.finger==-100 and (glass or more or game.hud.schedule.get_rect().has_point(at)):
			game.hud.swipe = {"id":id,"start":at,"glass":glass,"more":more,"target":game.hud.band}
			return glass
		return false
	if not game.hud.has("swipe") or game.hud.swipe.id!=id:
		return false
	var swipe: Dictionary = game.hud.swipe
	var delta: Vector2 = at-swipe.start
	if swipe.more:
		# 더보기는 탭으로도, 링크를 위로 끌어 올려도 열린다.
		if not motion:
			cancel_swipe()
			if not event.is_canceled() and delta.y<=-48 and -delta.y>absf(delta.x)*1.4:
				show_sheet(game.hud.tools)
		return false
	var target: int = game.hud.band
	if absf(delta.x)>=48 and absf(delta.x)>absf(delta.y)*1.4:
		target = posmod(target-(1 if delta.x>0 else -1),BANDS.size())
	if motion:
		if target!=swipe.target:
			swipe.target = target
			game.hud.schedule.queue_redraw()
		return swipe.glass
	cancel_swipe()
	if not event.is_canceled() and target!=game.hud.band:
		change_band(target)
		return true
	return swipe.glass
