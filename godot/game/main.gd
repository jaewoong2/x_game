extends Control

const Stars = preload("res://game/stars.gd")
const Studio = preload("res://game/studio.gd")
const Beats = preload("res://game/beats.gd")
const Round = preload("res://game/round.gd")
const Stage = preload("res://game/stage.gd")
const Effects = preload("res://game/effects.gd")
const Records = preload("res://game/records.gd")
const Sound = preload("res://game/sound.gd")
const Tuner = preload("res://game/tuner.gd")
const Dial = preload("res://game/dial.gd")
const Static = preload("res://game/static.gd")
const Confetti = preload("res://game/confetti.gd")
const TitleStage = preload("res://game/title_stage.gd")
const Rewards = preload("res://game/rewards.gd")
const Schedule = preload("res://game/schedule.gd")
const Graph = preload("res://game/graph.gd")
const TV = preload("res://art/tv/tv.png")
const FONT = preload("res://art/Jua-Regular.ttf")
const STICKERS = preload("res://art/stickers.png")
const ENDINGS = preload("res://art/endings.png")
const INK := Color("492828")
# 배색 "밤 방송국": 남색 벽, 아이보리 카드, 강조는 산호색 하나.
const PAPER := Color("f7ecd8")
const GOLD := Color("f3c77b")   # 켜진 상태와 배지
const RED := Color("e2674e")    # 가장 중요한 단추 하나
const NIGHT := Color("2b2f4a")  # 벽, 그리고 카드 위의 제목 글자
const DUSK := Color("3f4467")   # 벽 위의 보통 단추
const SOFT := Color("e9dbc1")   # 카드 위의 보통 단추
const LIGHT := Color("fff8ea")
const SPOTS := [0,1,2,3,4,1,3,2]   # 특집 채널 미리보기에서 네 박 묶음마다 나오는 방송
const PAD := 24.0   # 카드 안쪽 여백
const GAP := 12.0   # 버튼 사이 간격
const FINALE := "우리 방송, 계속됩니다"
const SAYS := {"exact":"딱 맞아요!", "fast":"살짝 빨라요", "slow":"살짝 늦어요", "extra":"엇!", "early":"일찍 뗐어요", "timeout":"너무 오래 눌렀어요"}
const REST := ["", "반 박 쉬고", "한 박 쉬고", "한 박 반 쉬고", "두 박 쉬고"]
var shows = JSON.parse_string(FileAccess.get_file_as_string("res://game/shows.json"))
var remix_show = JSON.parse_string(FileAccess.get_file_as_string("res://game/remix.json"))
var studio_show = JSON.parse_string(FileAccess.get_file_as_string("res://game/studio_show.json"))
var records = Records.new()
var board := Control.new()
var stage = Stage.new()
var effects := Effects.new()
var ui := Control.new()
var dial := Dial.new()
var wall := Studio.new()   # TV 뒤의 벽. 무대보다 뒤에 있어야 TV 화면이 가려지지 않는다.
var marks = JSON.parse_string(FileAccess.get_file_as_string("res://art/tv/marks.json"))  # TV 그림에서 화면, 글판, 다이얼의 자리
var sound := Sound.new()
var channel := 0
var remix_mode := false
var encore_mode := false
var studio_mode := false
var encore_lives := 3
var encore_wave := 1
var encore_speed := 1.0
var encore_bars := 0
var encore_hits := 0
var encore_failed := false
var coop_mode := false
var slot_hour := -1   # -1이면 기기 시계 사용. 검사에서 시간대 고정 가능.
var last_remix_ch := -1
var last_turn_group := -1
var fever_tier := 0
var line := ""        # 조용한 틈을 기다리는 대사
var line_until := 0   # 이때까지 틈이 없으면 버린다
var talk_until := 0   # 앞 대사가 끝나는 시각
var offbeat := false  # 결과에서 박자 맞추기를 권할지
var tune_back := "settings"
var mode := "home"
var dial_used := false
var result_details := false
var play
var start_us := 0
var start_ms := 0
var muted := false
var backgrounded := false
var unfocused := false
var motion_file := "user://motion.cfg"
var motion_mode := 0
var guide := false   # 본방에서도 위쪽 박자 점을 보여 줄지. 연습에서는 늘 보인다.
var save_error := false
var shift := 0      # 박자 맞추기로 정한 보정값(ms). 클수록 그림과 판정을 늦춘다.
var lead := 0       # 자동 보기의 타격음을 미리 내보낼 시간(ms)
var tuner = Tuner.new(self)
var hud := {}
var album_return := "home"
var selected := -1
var series := false
var remaining := 0
var scores: Array = []
var report_index := 0
var news := ""
var show_finale := false
var cheered := -10000
var count_until := 0
var count_beat := 3
var original_play

func _ready():
	for node in [board,sound]:
		add_child(node)
	board.add_child(wall)
	board.add_child(stage)
	board.add_child(effects)
	board.add_child(ui)
	board.add_child(dial)
	dial.knob = load("res://art/tv/knob.png")
	dial.turned.connect(home)
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	wall.mouse_filter = MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	effects.mouse_filter = MOUSE_FILTER_IGNORE
	ui.mouse_filter = MOUSE_FILTER_IGNORE
	load_motion()
	resized.connect(fit)
	fit()
	title()

# 다이얼이 가리키는 칸. 5는 특집 리믹스다.
func picked() -> int:
	return 5 if remix_mode or studio_mode else channel

func show_data(index := -1) -> Dictionary:
	var id := (6 if studio_mode else picked()) if index < 0 else index
	if id == 6:
		return studio_show
	return remix_show if id == 5 else shows[id]

func fit():
	var dial_at := dial.get_global_transform()
	var area := Rect2(Vector2.ZERO,size)
	if OS.has_feature("mobile"):
		var pixels := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if pixels.x > 0 and safe.has_area():
			area = area.intersection(Rect2(safe.position*size/pixels,safe.size*size/pixels))
	var scale_by := minf(area.size.x/420,area.size.y/760)
	if scale_by <= 0:
		return
	board.scale = Vector2.ONE*scale_by
	board.size = Vector2(420,minf(940,area.size.y/scale_by))
	board.position = area.get_center() - board.size*scale_by/2
	ui.size = board.size
	if play:
		refresh_ui()
	# 돌리는 중에 다이얼이 옮겨지면 손가락 자리의 뜻이 달라지므로 놓는다.
	if not dial_at.is_equal_approx(dial.get_global_transform()):
		dial.let_go()

func box(color: Color, radius := 16, border := 2, shadow := 0):
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border)
	style.border_color = INK
	style.shadow_size = shadow
	style.shadow_offset = Vector2(0,shadow)
	style.shadow_color = INK
	return style

func put(node: Control, rect: Rect2):
	ui.add_child(node)
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = MOUSE_FILTER_IGNORE
	return node

func panel(rect: Rect2, color: Color, radius := 16, border := 2):
	var node = put(Panel.new(),rect)
	node.add_theme_stylebox_override("panel",box(color,radius,border))
	return node

# 카드 안쪽을 y=0부터 채운 뒤 부른다. 위아래 여백이 같아지도록 높이를 맞추고 화면 가운데로 옮긴다.
func settle(card: Control, bottom: float):
	card.size.y = bottom+PAD
	var top := roundf((board.size.y-card.size.y)/2)
	for i in range(card.get_index(),ui.get_child_count()):
		ui.get_child(i).position.y += top

func words(value: String, y: float, height: float, px := 20, color := INK, x := 0.0, width := 420.0):
	var node = put(Label.new(),Rect2(x,y,width,height))
	node.text = value
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font",FONT)
	node.add_theme_font_size_override("font_size",px)
	node.add_theme_color_override("font_color",color)
	return node

func button(value: String, rect: Rect2, action: Callable, color := SOFT, px := 18):
	var b = put(Button.new(),rect)
	b.text = value
	b.mouse_filter = MOUSE_FILTER_STOP
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",px)
	for state in ["normal","hover","pressed","disabled"]:
		b.add_theme_stylebox_override(state,flat(color.darkened(0.07) if state=="pressed" else color,state=="pressed"))
		b.add_theme_color_override("font_"+state+"_color",LIGHT if color in [RED,DUSK] else Color(LIGHT,0.5) if color.a<1 else INK)
	b.add_theme_color_override("font_color",LIGHT if color in [RED,DUSK] else Color(LIGHT,0.5) if color.a<1 else INK)
	b.pressed.connect(sound.tap.play)
	b.pressed.connect(action)
	return b

# 테두리 없이 아래쪽 두께만 있는 단추. 누르면 두께가 사라진다.
func flat(color: Color, down := false) -> StyleBoxFlat:
	var style: StyleBoxFlat = box(color,16,0,0)
	style.border_color = Color(color.darkened(0.16),color.a)
	style.border_width_bottom = 0 if down else 4
	return style

func picture(index: int, rect: Rect2, ending := false, missing := false):
	var art := AtlasTexture.new()
	art.atlas = ENDINGS if ending else STICKERS
	art.region = Rect2(index%3*512+5,floori(index/3.0)*512+5,502,502)
	if not ending and index == 0:
		art.region.size.x = 494
	art.filter_clip = true
	if not ending and index==2:
		art = Rewards.rabbit()
	var node = put(TextureRect.new(),rect)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.texture = art
	if missing:
		node.modulate = Color(0.18,0.1,0.04,0.22)
	return node

func refresh_ui():
	var previous: String = hud.get("page","")
	var entering := previous != mode
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	hud.clear()
	hud.page = mode
	stage.visible = mode in ["home","play","pause","countdown","review"] or mode=="tempo" and tuner.step=="check"
	stage.position = Vector2.ZERO
	stage.scale = Vector2.ONE
	stage.size = board.size
	effects.visible = mode == "play"
	effects.position = Vector2.ZERO
	effects.size = board.size
	dial.visible = mode=="home"
	dial.modulate = Color.WHITE   # 앞 화면의 밝아지는 효과가 중간에 끊겨도 제 색으로 돌아온다.
	wall.visible = mode=="home"
	wall.size = board.size
	if mode!="home":
		dial.let_go()
	match mode:
		"title": title_ui()
		"home": menu()
		"options": options_ui()
		"play": game_ui()
		"pause": pause_ui()
		"countdown": countdown_ui()
		"review": review_ui()
		"result": result_ui()
		"timing": timing_ui()
		"album": album_ui()
		"settings": settings_ui()
		"tempo": tuner.draw_ui()
	# 새 카드의 글자와 단추는 제자리에서 밝아진다. 입력 영역은 움직이지 않는다.
	if entering and previous!="" and not stage.reduced and mode in ["home","settings","result","album","timing"]:
		var shade = put(ColorRect.new(),Rect2(Vector2.ZERO,board.size))
		shade.color = Color(NIGHT,0.42)
		var fade = shade.create_tween()
		fade.tween_property(shade,"modulate:a",0.0,0.14)
		# 다이얼은 막 위에 있어 따로 밝힌다. 막을 지우면 이 효과도 끝나므로 지우기 전에 함께 돌린다.
		dial.modulate = Color(0.6,0.62,0.72)
		fade.parallel().tween_property(dial,"modulate",Color.WHITE,0.14)
		fade.tween_callback(shade.queue_free)

# 앱을 켜면 처음 나온다. 음악은 반주만 흐르고, 누르면 TV가 켜지면서 방송 선택으로 간다.
func title():
	original_play = null
	mode = "title"
	play = Round.new(shows[channel],true)
	refresh_ui()
	menu_music()

func title_ui():
	# 요리사가 숟가락으로 푸딩을 두드린다. 본방에서 볼 동작을 여기서 먼저 보여 준다.
	hud.title = put(TitleStage.new(),Rect2(Vector2.ZERO,board.size))
	hud.title.reduced = stage.reduced
	hud.logo = put(Control.new(),hud.title.logo_rect())
	hud.logo.pivot_offset = Vector2(150,95)
	for i in 2:
		var half = words(["한입","박자"][i],0,120,80,[RED,NIGHT][i],-3+i*146,160)
		half.reparent(hud.logo,false)
	hud.start = words("화면을 눌러 시작",board.size.y-104,40,24,PAPER)
	hud.title.refresh(0 if stage.reduced else sound.menu_ms(shift))
	var enter = button("",Rect2(Vector2.ZERO,board.size),open_tv)
	for state in ["normal","hover","pressed","disabled"]:
		enter.add_theme_stylebox_override(state,StyleBoxEmpty.new())

func open_tv():
	home(picked())
	snow()

# TV 화면에만 지지직을 얹는다. 테두리와 다이얼은 그대로 보인다.
func snow():
	sound.effect("static")
	if not stage.reduced:
		ui.move_child(put(Static.new(),hud.screen),0)

func home(index: int):
	var switching := mode=="home" and index!=picked()
	if switching:
		dial_used = true
	original_play = null
	remix_mode = index==5
	encore_mode = false
	studio_mode = false
	encore_speed = 1.0
	effects.clear()
	if not remix_mode:
		channel = index
	mode = "home"
	tune_in(0 if remix_mode else channel)
	refresh_ui()
	menu_music()
	preview(sound.menu_ms(shift))
	if switching:
		sound.effect("dial")
		snow()

func in_menu() -> bool:
	return mode in ["title","home","options","settings"] or (mode=="album" and album_return=="home")

func menu_music():
	if not unfocused and not backgrounded:
		sound.menu(-1 if mode=="title" else stage.channel)

# 선택한 채널과 관계없이 같은 반주 위에 시범 네 묶음을 반복한다.
func preview(song_ms: int):
	if remix_mode and not stage.reduced:
		var spot: int = SPOTS[posmod(song_ms,32000)/Round.GROUP]
		if spot!=stage.channel:
			tune_in(spot)
			sound.lead = spot
			ui.move_child(put(Static.new(),hud.screen),0)
	var ms := 2900 if stage.reduced else Round.INTRO+posmod(song_ms,4*Round.GROUP)
	stage.refresh(ms,play.result(ms))
	if stage.reduced:
		return
	var pulse := beat_pulse(song_ms)
	var accent := posmod(song_ms,2*Round.BEAT)<Round.BEAT
	hud.left.scale.y = 1+0.08*pulse if accent else 1.0
	hud.right.scale.y = 1.0 if accent else 1+0.08*pulse

# TV 화면에 방송 하나를 맞춘다. 특집에서는 다섯 방송이 돌아가며 나온다.
func tune_in(index: int):
	play = Round.new(shows[index],true)
	stage.setup(index,play,false)

func beat_pulse(song_ms: int) -> float:
	return pow(1.0-posmod(song_ms,Round.BEAT)/float(Round.BEAT),3)

func goal(index: int) -> String:
	if not records.unlocked(index):
		return "%s 편 시청률 50%%로 열려요" % shows[index-1].short
	if index<4 and not records.unlocked(index+1):
		return "시청률 50%에 다음 방송이 열려요"
	if records.best(index) < Records.STICKER:
		return "시청률 70%에 기념 스티커를 받아요"
	if records.best(index) < Records.ENDING:
		return "시청률 90%에 특별 엔딩이 열려요"
	return "최고 시청률 100% 달성!" if records.best(index)>=100 else "헛치지 않고 풀 콤보하면 시청률 100%!"

func sound_button(x: float):
	button("소리 끔" if muted else "소리 켬",Rect2(x,7 if mode=="home" else 8,76,48),mute,DUSK if mode=="home" else SOFT,16)

func mute():
	muted = not muted
	AudioServer.set_bus_mute(0,muted)
	refresh_ui()

func load_motion():
	var settings := ConfigFile.new()
	if FileAccess.file_exists(motion_file) and settings.load(motion_file)==OK:
		motion_mode = clampi(int(settings.get_value("screen","reduce",0)),0,2)
		guide = settings.get_value("screen","guide",false)==true
		shift = clampi(int(settings.get_value("sound","shift",0)),Tuner.Tempo.LOW,Tuner.Tempo.HIGH)
	apply_motion()

func apply_motion():
	stage.reduced = motion_mode==1 or (motion_mode==0 and DisplayServer.accessibility_should_reduce_animation()==1)
	effects.reduced = stage.reduced
	stage.queue_redraw()

func cycle_motion():
	motion_mode = (motion_mode+1)%3
	apply_motion()
	save_settings()
	refresh_ui()

func toggle_guide():
	guide = not guide
	save_settings()
	refresh_ui()

func toggle_coop():
	coop_mode = not coop_mode
	refresh_ui()

func set_shift(amount: int):
	shift = amount
	save_settings()

func save_settings():
	var file := ConfigFile.new()
	file.load(motion_file)   # 다른 설정은 그대로 둔다. 없거나 깨진 파일이면 새로 만든다.
	file.set_value("screen","reduce",motion_mode)
	file.set_value("screen","guide",guide)
	file.set_value("sound","shift",shift)
	save_error = file.save(motion_file)!=OK

func settings():
	menu_music()
	mode = "settings"
	refresh_ui()

func tune(back := "settings"):
	tune_back = back
	mode = "tempo"
	tuner.open()

# 박자 맞추기를 마치면 연 곳으로 돌아간다.
func tuned():
	if tune_back=="result":
		mode = "result"
		refresh_ui()
	else:
		settings()

func settings_ui():
	put(Studio.new(),Rect2(Vector2.ZERO,board.size))
	var card = panel(Rect2(18,0,384,10),PAPER,26,3)
	words("설정",PAD+4,40,29,INK,42,100)
	button("닫기",Rect2(306,PAD,72,48),home.bind(picked()))
	hud.guide = button("본방 박자 점     "+("켬" if guide else "끔"),Rect2(42,100,336,54),toggle_guide,GOLD if guide else SOFT)
	words("몸짓과 소리만으로 어려울 때 켜 보세요",158,26,16)
	hud.motion = button("동작 줄이기     "+["자동","켬","끔"][motion_mode],Rect2(42,208,336,54),cycle_motion,GOLD if stage.reduced else SOFT)
	words("화면의 흔들림과 반짝임을 줄여요",266,26,16)
	hud.tune = button("박자 맞추기     "+Tuner.label(shift),Rect2(42,316,336,54),tune.bind("settings"),SOFT)
	words("이어폰을 바꾸거나 박자가 밀릴 때 맞춰요",374,26,16)
	if save_error:
		words("설정을 저장하지 못했어요",410,26,15,RED)
	settle(card,436 if save_error else 400)

func options():
	mode = "options"
	refresh_ui()

func options_ui():
	put(Studio.new(),Rect2(Vector2.ZERO,board.size))
	var card = panel(Rect2(18,0,384,10),PAPER,26,3)
	words("특집 메뉴" if remix_mode else "방송 방식",PAD,48,27,INK,42,170)
	button("닫기",Rect2(306,PAD,72,48),home.bind(picked()))
	var y := 98
	if remix_mode:
		var best := int(records.best(6,"bars"))
		hud.encore = button("무한 앙코르",Rect2(42,y,336,54),start_encore,GOLD,20)
		words("세 번 틀릴 때까지 계속해요" if best==0 else "최고 기록   %d구간 돌파"%best,y+57,28,16)
		y += 106
		hud.studio = button("제작실  ·  삐 처리!",Rect2(42,y,336,54),start_studio.bind(false),GOLD,20)
		words("말풍선이 빨개지면 길게 눌러요",y+57,28,16)
		y += 106
	hud.coop = button("2인 교대" if coop_mode else "혼자 하기",Rect2(42,y,336,52),toggle_coop,GOLD if coop_mode else SOFT)
	words("누르면 혼자 하기로 바뀌어요" if coop_mode else "누르면 둘이 한 구간씩 번갈아 해요",y+55,28,16)
	y += 100
	if not remix_mode and records.unlocked(4):
		button("5편 이어서  "+("켜짐" if series else "꺼짐"),Rect2(42,y,336,52),toggle_series,GOLD if series else SOFT)
		y += 52+GAP
	button("리믹스 자동 보기" if remix_mode else "자동 보기",Rect2(42,y,336,52),begin.bind(true),SOFT)
	y += 52+GAP
	button("리믹스 시작" if remix_mode else start_label(),Rect2(42,y,336,56),begin.bind(false),RED,22)
	settle(card,y+56)

func start_label() -> String:
	var prefix := "2인 " if coop_mode else ""
	return prefix+("5편 시작" if series and not remix_mode and not studio_mode and records.unlocked(4) else "방송 시작")

func menu():
	var h := board.size.y
	var now := picked()
	var open: bool = remix_mode or records.unlocked(channel)
	# 위 단추 줄과 아래 단추 줄 사이에 TV를 놓는다. 남는 높이는 위아래로 나눈다.
	var room := Rect2(0,62,420,h-62-124)
	var k := minf(room.size.x/marks.tv[0],room.size.y/marks.tv[1])
	var at := room.position+(room.size-Vector2(marks.tv[0],marks.tv[1])*k)/2
	var place := func(m: Array) -> Rect2: return Rect2(at+Vector2(m[0],m[1])*k,Vector2(m[2],m[3])*k)
	hud.screen = place.call(marks.screen)
	# 무대는 폭 420을 기준으로 그리므로 화면 자리에 맞춰 통째로 줄인다.
	stage.scale = Vector2.ONE*hud.screen.size.x/420
	stage.position = hud.screen.position
	stage.size = Vector2(420,hud.screen.size.y/stage.scale.x)
	var body = put(TextureRect.new(),Rect2(at,Vector2(marks.tv[0],marks.tv[1])*k))
	body.texture = TV
	body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var corner: Vector2 = hud.screen.position+Vector2(16,hud.screen.size.y-42)
	panel(Rect2(corner,Vector2(76 if open else 122,30)),NIGHT,9,0)
	words("특집" if remix_mode else "CH %d"%(channel+1)+("" if open else "  잠김"),corner.y,30,18,GOLD,corner.x,76 if open else 122)
	var time_slot := Schedule.slot(slot_hour)
	var sheet: Rect2 = place.call(marks.panel)
	# 줄바꿈을 켠 뒤에 글을 넣어야 글판 폭을 넘지 않는다.
	var lines: Label = words("",0,60,24,INK,sheet.position.x,sheet.size.x)
	lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.text = show_data().title
	var tip: Label = words("",0,42,15,Color("7a5a48"),sheet.position.x,sheet.size.x)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	tip.text = ("다섯 방송이 번갈아 나와요" if remix_mode else goal(channel)).replace("하면 ","하면\n")
	var best: Label = words(("128 BPM 빠른 방송" if remix_mode else "오늘의 방송") if not records.best(now) else "최고 시청률 %.1f%%"%records.best(now),0,20,15,Color("825444"),sheet.position.x,sheet.size.x)
	if not time_slot.badge.is_empty():
		# 편성 안내가 출연자의 머리나 접시와 겹치지 않게 글판 안에서만 표시한다.
		best.text = time_slot.badge+("  ·  %.1f%%"%records.best(now) if records.best(now) else "")
		hud.slot_badge = best
	hud.tip = tip
	var top := sheet.get_center().y-58
	best.position.y = top
	lines.position.y = top+17
	tip.position.y = top+66
	var d: Array = marks.dial
	dial.position = at+(Vector2(d[0],d[1])-Vector2.ONE*d[2])*k
	dial.size = Vector2.ONE*2*d[2]*k
	dial.still = stage.reduced
	dial.choose(now)
	hud.left = words("한입",7,48,34,RED,10,62)
	hud.right = words("박자",7,48,34,PAPER,70,62)
	for half in [hud.left,hud.right]:
		half.pivot_offset = Vector2(31,40)
	button("스티커 %d/5"%records.count(),Rect2(148,7,100,48),album.bind(-1),DUSK,16)
	sound_button(258)
	hud.settings = button("설정",Rect2(344,7,64,48),settings,DUSK,16)
	var row := h-80
	if open:
		hud.practice = button("연습",Rect2(14,row,78,56),practice.bind(0),DUSK)
		button(start_label(),Rect2(104,row,188,56),begin.bind(false),RED,22)
		hud.options = button("특집 메뉴" if remix_mode else "방송 방식",Rect2(304,row,102,56),options,DUSK,17)
	else:
		button("미리 보기",Rect2(14,row,392,56),begin.bind(true),RED,22)
	words(show_data().help if dial_used else "다이얼을 돌려 채널을 바꿔요",row-38,30,17,PAPER)

func start_remix(watch := false):
	remix_mode = true
	encore_mode = false
	studio_mode = false
	encore_speed = 1.0
	original_play = null
	remaining = 0
	scores.clear()
	show_finale = false
	launch(watch)

func start_encore():
	remix_mode = true
	encore_mode = true
	studio_mode = false
	encore_lives = 3
	encore_wave = 1
	encore_speed = 1.0
	encore_bars = 0
	encore_hits = 0
	encore_failed = false
	original_play = null
	remaining = 0
	scores.clear()
	show_finale = false
	launch(false)

func start_studio(watch := false):
	remix_mode = false
	encore_mode = false
	studio_mode = true
	encore_speed = 1.0
	original_play = null
	remaining = 0
	scores.clear()
	show_finale = false
	launch(watch)

func toggle_series():
	series = not series
	refresh_ui()

func begin(watch: bool):
	if not studio_mode and not remix_mode and not watch and not records.unlocked(channel):
		return
	encore_mode = false
	encore_speed = 1.0
	original_play = null
	remaining = 4 if not studio_mode and not remix_mode and series and records.unlocked(4) else 0
	scores.clear()
	show_finale = false
	launch(watch)

func launch(watch: bool, rehearsal := -1):
	var id := 6 if studio_mode else (5 if remix_mode else channel)
	play = Round.new(show_data(id),watch,rehearsal)
	stage.setup(id,play,true)
	sound.setup(id)
	sound.set_speed(encore_speed)
	start_ms = play.start
	last_remix_ch = play.channel_of(start_ms, channel)
	last_turn_group = -1
	fever_tier = 0
	line = ""
	talk_until = 0
	effects.reset(stage, last_remix_ch, play.beat_ms / encore_speed, Schedule.slot(slot_hour))
	if encore_mode:
		effects.set_encore(encore_lives, encore_wave, roundi(play.bpm * encore_speed))
	if play.practice>=0:
		count_in()
	else:
		resume()
	if not stage.reduced:
		# 방송을 여는 동안에도 준비 숫자와 일시정지는 셔터 위에 보인다.
		ui.move_child(put(Studio.new(true),stage.get_rect()),0)

func practice(group: int):
	if not studio_mode and not remix_mode and not records.unlocked(channel) or group<0 or group>=play.patterns.size():
		return
	if mode=="result":
		original_play = play
	launch(false,group)

func exit_practice():
	sound.stop()
	if original_play:
		play = original_play
		original_play = null
		mode = "result"
		refresh_ui()
	else:
		home(picked())

func count_in():
	if start_ms==0 or start_ms>=play.ending_ms:
		resume()
		return
	mode = "countdown"
	count_beat = 3
	stage.refresh(start_ms-300,play.result(start_ms-300))
	refresh_ui()
	count_until = Time.get_ticks_msec()+roundi(count_beat*play.beat_ms)
	sound.effect("count")

func countdown_ui():
	var y := board.size.y-163
	panel(Rect2(24,y,372,139),PAPER,24,3)
	words("연습   %d / %d"%[play.practice+1,play.patterns.size()] if play.practice>=0 else "시범부터 이어서",y+14,26,19,NIGHT)
	hud.countdown = words(str(count_beat),y+42,52,48,RED)
	words(show_data().help,y+99,24,16)
	button("일시정지",Rect2(320,8,88,48),pause,PAPER,16)

func resume():
	mode = "play"
	refresh_ui()
	cheered = start_ms-1
	# 되감은 자리부터 대사도 새로 센다.
	line = ""
	talk_until = 0
	last_turn_group = -1
	last_remix_ch = play.channel_of(start_ms, channel)
	effects.reset(stage, last_remix_ch, play.beat_ms / encore_speed, Schedule.slot(slot_hour))
	if encore_mode:
		effects.set_encore(encore_lives, encore_wave, roundi(play.bpm * encore_speed))
	if remix_mode:
		effects.trigger_zap(last_remix_ch, shows[last_remix_ch].short)
	run_clock(start_ms,shift)
	sound.set_speed(encore_speed)
	sound.start(start_ms)

# 소리가 귀에 들리는 때에 맞춰 시계를 늦춘다. 그림, 판정과 결말이 모두 이 시계를 읽는다.
# 기기가 알려 주는 출력 지연에 박자 맞추기로 잰 값을 더한다.
func run_clock(ms: int, extra: int):
	var latency := AudioServer.get_output_latency()
	start_ms = ms
	start_us = Time.get_ticks_usec()+roundi((AudioServer.get_time_to_next_mix()+latency)*1000000)+extra*1000
	lead = maxi(0,roundi(latency*1000)+extra)

func elapsed() -> int:
	return start_ms+maxi(0,int((Time.get_ticks_usec()-start_us)*encore_speed/1000.0))

func pause():
	if mode=="countdown":
		sound.stop()
		mode = "pause"
		refresh_ui()
		return
	if mode != "play":
		return
	var ms := elapsed()
	start_ms = play.start if play.practice>=0 else play.resume_at(ms)
	play.rewind(start_ms)
	effects.clear()
	sound.stop()
	mode = "pause"
	refresh_ui()

func pause_ui():
	panel(Rect2(Vector2.ZERO,board.size),Color("191b2ea8"),0,0)
	var card = panel(Rect2(24,0,372,10),PAPER,24,3)
	words("잠시 쉬어 갈게요",PAD,40,28)
	words("계속하면 방금 본 시범부터 다시 시작해요.",70,24,16)
	button("계속하기",Rect2(48,114,324,56),count_in,RED,22)
	if play.practice>=0:
		button("연습 마치기",Rect2(48,170+GAP,324,52),exit_practice)
	else:
		button("처음부터",Rect2(48,170+GAP,156,52),start_encore if encore_mode else launch.bind(play.watch))
		button("방송 선택",Rect2(216,170+GAP,156,52),home.bind(picked()))
	settle(card,222+GAP)

func game_ui():
	var h := board.size.y
	sound_button(12)
	button("일시정지",Rect2(320,8,88,48),pause,PAPER,16)
	# 본방에서는 누구 차례인지만 알린다. 박자는 출연자의 몸짓과 소리로 읽고, 점은 연습이나 설정에서만 보인다.
	var dots: bool = guide or play.practice>=0
	stage.studio_cast.guide = dots
	var bottom := 61 if dots else 56
	if play.practice>=0:
		bottom += 24
	panel(Rect2(129,6,162,bottom-6),INK,21,0)
	hud.turn = words("",9 if dots else 16,30,21,Color.WHITE,129,162)
	hud.beats = put(Beats.new(),Rect2(151,39,118,20))
	hud.beats.visible = dots
	if play.practice>=0:
		words("연습   %d / %d"%[play.practice+1,play.patterns.size()],60,23,16,GOLD,129,162)
	# 한 박에 한 가지 판정만 보여 준다. 점수와 별은 결과에서 확인한다.
	hud.combo_plate = panel(Rect2(14,h-78,108,46),NIGHT,23,0)
	hud.combo = words("",h-78,46,24,GOLD,15,56)
	hud.combo.pivot_offset = hud.combo.size/2
	hud.combo_label = words("콤보",h-78,46,17,PAPER,67,46)
	var judge_x := 74 if play.watch else 134
	hud.judge_plate = panel(Rect2(judge_x,h-78,272,46),PAPER,23,1)
	hud.judge = words("",h-78,46,19,INK,judge_x,272)
	hud.track = panel(Rect2(20,h-13,380,8),PAPER,4,1)
	hud.meter = panel(Rect2(20,h-13,0,8),RED,4,0)

func _process(_delta):
	if mode=="countdown":
		var left := count_until-Time.get_ticks_msec()
		if left<=0:
			resume()
		else:
			var number := ceili(float(left)/play.beat_ms)
			if count_beat!=number:
				count_beat = number
				hud.countdown.text = str(number)
				sound.effect("count")
	elif mode == "tempo":
		tuner.update(elapsed())
	elif mode == "title":
		if sound.lobby.playing and not stage.reduced:
			var pulse := beat_pulse(sound.menu_ms(shift))
			hud.logo.scale = Vector2(1+0.006*pulse,1+0.015*pulse)
			hud.title.refresh(sound.menu_ms(shift))
	elif mode == "home":
		if sound.lobby.playing and not stage.reduced:
			preview(sound.menu_ms(shift))
	elif mode == "play":
		var ms := elapsed()
		if encore_mode and ms >= play.ending_ms:
			next_encore_wave(ms)
		elif ms >= play.end:
			finish()
		else:
			update_play(ms)

func next_encore_wave(ms: int):
	encore_bars += play.patterns.size()
	encore_hits += play.result(ms).hits
	encore_wave += 1
	encore_speed = minf(1.22, 1.0 + (encore_wave - 1) * 0.06)
	play.rewind(play.intro_ms)
	last_turn_group = -1
	last_remix_ch = play.channel_of(play.intro_ms, 0)
	sound.set_speed(encore_speed)
	run_clock(play.intro_ms, shift)
	sound.start(play.intro_ms)
	effects.beat_ms = play.beat_ms / encore_speed
	effects.trigger_wave(encore_wave, roundi(play.bpm * encore_speed))
	say("fever", play.intro_ms)

func check_encore_damage(events: Array[Dictionary], ms: int) -> bool:
	if not encore_mode:
		return false
	for ev in events:
		if ev.what in ["miss", "extra"]:
			encore_lives = maxi(0, encore_lives - 1)
			effects.set_encore(encore_lives, encore_wave, roundi(play.bpm * encore_speed))
			effects.trigger_glitch()
			if encore_lives <= 0:
				encore_bars += maxi(0, play.group_of(ms))
				encore_hits += play.result(ms).hits
				encore_failed = true
				finish()
				return true
	return false

func update_play(ms: int):
	# 자동 보기의 타격음은 스피커로 나가는 시간만큼 먼저 내야 그림과 맞는다.
	var adv: Array[Dictionary] = play.advance(ms+(lead if play.watch else 0))
	sound.hear(adv)
	var r = play.result(ms)
	var active_ch: int = play.channel_of(ms, channel)
	if remix_mode and active_ch != last_remix_ch:
		last_remix_ch = active_ch
		effects.trigger_zap(active_ch, shows[active_ch].short)
	if not adv.is_empty():
		if check_encore_damage(adv, ms):
			return
		var was_glitch := effects.glitch_age
		effects.on_events(adv, play.watch, play.quiet(ms, 240 + roundi(play.step_ms), true))
		if effects.glitch_age == 0.0 and was_glitch > 0.0:
			say("oops",ms,250)
	if r.combo < 15:
		fever_tier = 0
		# 기다리는 동안 콤보가 끊기면 축하하지 않는다.
		if line in ["fever","super"] or line=="cheer" and r.combo==0:
			line = ""
	elif not play.watch:
		if r.combo >= 25 and fever_tier < 2:
			fever_tier = 2
			say("super",ms)
		elif r.combo >= 15 and fever_tier < 1:
			fever_tier = 1
			say("fever",ms)
	if r.burst > cheered:
		cheered = r.burst
		if line=="":
			say("cheer",ms)
	speak(ms+lead)
	effects.sync(ms, r.combo, 6 if studio_mode else active_ch)
	stage.refresh(ms,r)
	update_cues(ms,r)
	hud.combo.text = str(r.combo)
	var ending: bool = ms>=play.ending_ms and not encore_mode
	effects.visible = not ending
	for part in [hud.combo_plate,hud.combo,hud.combo_label]:
		part.visible = not ending and not play.watch
	hud.judge_plate.visible = not ending and hud.judge.text!=""
	hud.judge.visible = hud.judge_plate.visible
	hud.track.visible = not ending
	hud.meter.visible = not ending
	hud.meter.size.x = 380.0*(ms-play.start)/(play.end-play.start)
	if ms>=play.ending_ms and not play.watch and not encore_mode and r.rating>=Records.ENDING and not hud.has("special"):
		# 그림 뒤에 남은 상단 버튼이 탭을 받지 않게 한다.
		for node in ui.get_children():
			node.hide()
		stage.hide()
		panel(Rect2(Vector2.ZERO,board.size),NIGHT,0,0)
		var y := board.size.y/2-216
		words("특별 엔딩",y-12,40,21,GOLD)
		hud.special = picture(5 if (remix_mode or studio_mode) else channel,Rect2(40,y+40,340,340),true)
		words(show_data().ending,y+392,40,26,PAPER)
		if not stage.reduced:
			# 사진이 찍히듯 한 번 밝아지고 그림이 튀어나온다.
			hud.special.pivot_offset = Vector2(170,170)
			hud.special.scale = Vector2.ONE*0.92
			var pop = hud.special.create_tween()
			pop.tween_property(hud.special,"scale",Vector2.ONE*1.03,0.12)
			pop.tween_property(hud.special,"scale",Vector2.ONE,0.13)
			var flash = put(ColorRect.new(),Rect2(Vector2.ZERO,board.size))
			flash.color = Color(LIGHT,0.7)
			var fade = flash.create_tween()
			fade.tween_property(flash,"modulate:a",0.0,0.25)
			fade.tween_callback(flash.queue_free)

# 대사는 박자를 가리지 않게 틈이 날 때만 한다. 6박 안에 틈이 없으면 하지 않는다.
func say(name: String, ms: int, wait := 3000):
	line = name
	line_until = ms+wait

func voice_ms(name: String) -> int:
	return roundi((sound.FX.cheer if name=="cheer" else sound.VOICE[name]).get_length()*1000)

# heard는 지금 낸 소리가 귀에 닿을 시각이다.
func speak(heard: int):
	# "간다!"는 내 차례가 오기 직전, 시범이 끝난 빈 박에서 끝난다.
	var group: int = play.group_of(heard)
	var turn: int = roundi(play.bar_starts[group] + play.bar_spans[group] * 0.5) if group >= 0 else 0
	if not play.watch and group>=0 and group!=last_turn_group and heard>=turn-voice_ms("go")-100:
		last_turn_group = group
		var switched: bool = remix_mode and group>0 and play.bar_channels[group]!=play.bar_channels[group-1]
		if (group%4==0 or switched) and heard>=talk_until and play.quiet(heard,voice_ms("go")):
			talk("go",heard,-2.5)
	if line=="":
		return
	if heard>=talk_until and play.quiet(heard,voice_ms(line)):
		talk(line,heard)
		line = ""
	elif heard>line_until+lead:
		line = ""

func talk(name: String, heard: int, db := 0.0):
	talk_until = heard+voice_ms(name)+80
	if name=="cheer":
		sound.effect(name)
	else:
		sound.cue(name,db)

func update_cues(ms: int, r: Dictionary):
	var mine: bool = play.is_responding(ms)
	var group: int = play.group_of(ms)
	var is_coop: bool = coop_mode and not play.watch and play.practice < 0
	var player_tag := ("%dP "%(1 if group % 2 == 0 else 2)) if is_coop and group >= 0 else ""
	var pattern: String = play.patterns[group] if group>=0 else ""
	var actions: PackedStringArray = play.kinds[group] if group>=0 else PackedStringArray()
	var first := 0 if pattern.is_empty() else int(pattern[0])
	var slots: int = play.bar_steps[group] if group>=0 else 8
	var local: float = play.local_ms(ms)
	var waiting: bool = mine and local<first*play.step_ms and r.last<ms-int(local)
	var trace: bool = not mine or play.watch or play.active>=0
	hud.beats.show_pattern(pattern,ms,actions,mine,trace,stage.reduced,play.step_ms,play.intro_ms,slots,local)
	var turn := player_tag+"준비!" if is_coop else "잘 봐요"
	if ms<play.intro_ms:
		turn = "준비!"
	elif ms>=play.ending_ms:
		turn = "방송 끝!"
	elif play.watch:
		turn = "자동 시범"
	elif waiting and hud.beats.visible:
		turn = REST[first]
	elif mine:
		turn = player_tag+"차례!" if is_coop else "내 차례!"
	hud.turn.text = turn
	var turn_color := Beats.MINT if not is_coop or group % 2 == 0 else GOLD
	hud.turn.modulate = turn_color if mine and not (waiting and hud.beats.visible) else GOLD
	var since_hit: int = ms-r.last
	var since_break: int = ms-r.broken
	var bump := 0.0 if stage.reduced or r.combo==0 else sin(PI*clampf(since_hit/190.0,0,1))
	hud.combo.scale = Vector2.ONE*(1+0.19*bump)
	hud.combo.position.x = 15 if stage.reduced or since_break>=300 or r.combo>0 else 15+4*sin(since_break*PI/50)*(1-since_break/300.0)
	hud.judge.text = judgment(ms,r,mine,waiting,since_break)

func judgment(ms: int, r: Dictionary, mine: bool, waiting: bool, since_break: int) -> String:
	var active_ch: int = play.channel_of(ms, channel)
	var hold_on := "꾹… 빈 원에서 떼요!" if hud.beats.visible else "꾹…"
	if ms<play.intro_ms:
		return show_data().title
	elif ms>=play.ending_ms:
		return "수고했어요!"
	elif play.active>=0:
		return "지금 떼요!" if play.notes[play.active+1].at-ms<=Round.WINDOW else hold_on
	elif ms-play.feedback_at<350 and play.feedback in ["early","timeout"]:
		return SAYS[play.feedback]
	elif since_break<350 and r.combo==0:
		return "콤보 끊김"
	# 같은 박자표에서 시범과 자동 보기의 길게 누르는 구간도 끝까지 안내한다.
	var hold: int = hud.beats.kinds.find("down")
	if hold>=0:
		var local: float = play.local_ms(ms)
		var down: float = int(hud.beats.pattern[hold])*play.step_ms
		var up: float = int(hud.beats.pattern[hold+1])*play.step_ms
		if local>=down-350 and local<down and (not mine or play.watch or r.last<ms-int(local)+int(down)-Round.WINDOW):
			return "이번엔 꾹!"
		if (not mine or play.watch) and local>=down and local<=up+Round.WINDOW:
			return "톡! 떼요" if up-local<=Round.WINDOW else hold_on
	if not play.watch and r.combo and r.combo%5==0 and ms-r.last<380:
		return "%d연속!"%r.combo
	elif ms-play.feedback_at<285:
		if r.released and play.feedback=="exact":
			return "톡! 딱 맞아요!"
		return "아직 쉬는 박이에요" if waiting and play.feedback=="extra" else SAYS[play.feedback]
	elif play.watch and ms-r.last<240:
		return ""
	if not mine or waiting:
		if "down" in hud.beats.kinds and hud.beats.visible:
			return "점은 쿵! 선은 꾹!"
		return (show_data().cue if studio_mode else shows[active_ch].cue) if hud.beats.visible or play.group_of(ms)==0 else ""
	for n in play.notes:
		if not n.demo and n.hit<0 and ms-n.at>Round.WINDOW and ms-n.at<420:
			return "아차!"
	return ""

func press(ms: int, id: int, up: bool):
	var events: Array[Dictionary] = play.tap(ms,id,up)
	sound.hear(events)
	if not events.is_empty():
		if check_encore_damage(events, ms):
			return
		var was_glitch := effects.glitch_age
		effects.on_events(events, play.watch, play.quiet(ms, 240 + roundi(play.step_ms), true))
		if effects.glitch_age == 0.0 and was_glitch > 0.0:
			say("oops",ms,250)

func _input(event):
	if event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()
		return
	if mode=="tempo":
		tempo_input(event)
		return
	if mode=="home":
		dial_input(event)
		return
	if mode != "play" or play.watch or hud.has("special"):
		return
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		press(elapsed(),-2,not event.pressed)
	elif event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION):
		var id: int = event.index if event is InputEventScreenTouch else -3
		if event.canceled:
			sound.hear(play.cancel(elapsed(),id))
			return
		var pos = board.get_global_transform().affine_inverse()*event.position
		if event.pressed and pos.y<62 and (pos.x<100 or pos.x>310):
			return
		press(elapsed(),id,not event.pressed)

# 돌리는 동안 화면을 새로 그려도 끊기지 않게 다이얼의 손가락은 여기서 따라간다.
func dial_input(event):
	if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT,KEY_RIGHT]:
		home(posmod(picked()+(1 if event.keycode==KEY_RIGHT else -1),Dial.CHANNELS))
	if event.device==InputEvent.DEVICE_ID_EMULATION or not (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse):
		return
	var id: int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -3
	var at: Vector2 = dial.get_global_transform().affine_inverse()*event.position
	var held := dial.finger==id
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		dial.drag(id,at)
	elif event is InputEventScreenTouch or event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			held = dial.press(id,at)
		else:
			dial.release(id,at,event.is_canceled())
	if held:
		get_viewport().set_input_as_handled()

# 단추가 아닌 곳을 누르거나 스페이스를 누르면 박자로 센다. 떼기와 키 반복은 무시한다.
func tempo_input(event):
	var pressed: bool = event is InputEventKey and event.keycode==KEY_SPACE and event.pressed and not event.echo
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION):
		var pos = board.get_global_transform().affine_inverse()*event.position
		pressed = event.pressed and not event.canceled and not ui.get_children().any(func(node): return node is Button and node.get_rect().has_point(pos))
	if pressed and tuner.step!="guide":
		# 박자로 쓴 탭이 곧바로 바뀐 화면의 단추까지 누르지 않게 여기서 끝낸다.
		get_viewport().set_input_as_handled()
		tuner.tap(elapsed())

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if what==NOTIFICATION_APPLICATION_PAUSED:
			backgrounded = true
		else:
			unfocused = true
		if is_node_ready() and in_menu():
			sound.stop()
			dial.let_go()
		# 누르고 있던 단추를 놓는다. 벗어난 사이에 늦게 온 떼기로 방송이 시작되지 않게 한다.
		for node in ui.get_children():
			if node is Button and not node.disabled:
				node.disabled = true
				node.disabled = false
		if mode=="tempo" and tuner.step!="guide":
			tuner.guide()
		pause()
	elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready():
		if what==NOTIFICATION_APPLICATION_RESUMED:
			backgrounded = false
		else:
			unfocused = false
		if in_menu():
			menu_music()
		if motion_mode==0:
			apply_motion()
			if mode in ["title","home","settings"]:
				refresh_ui()
				if mode=="home":
					preview(sound.menu_ms(shift))
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()

func go_back():
	match mode:
		"play","countdown": pause()
		"pause": count_in()
		"review": exit_practice()
		"result":
			if result_details:
				toggle_details()
			else:
				home(picked())
		"timing":
			mode = "result"
			refresh_ui()
		"album": close_album() if selected<0 else album(-1)
		"settings","options": home(picked())
		"tempo": tuner.close()
		"home": title()
		"title":
			if OS.has_feature("android"):
				get_tree().quit()

# 다섯 편을 이어서 하면 화면과 결과 음악 모두 평균을 쓴다.
func average(key: String) -> float:
	var sum := 0.0
	for entry in scores:
		sum += entry[key]
	return sum/scores.size()

func accuracy() -> int:
	var sum := 0
	for item in scores:
		sum += Stars.accuracy(item)
	return roundi(sum/float(scores.size()))

func finish():
	if mode!="play":
		return
	sound.stop()
	effects.clear()
	if play.practice>=0:
		play.advance(play.end)
		mode = "review"
		refresh_ui()
		if play.result().hits==play.total and play.penalties.is_empty():
			sound.ending("fine")
		return
	result_details = false
	var r = play.result()
	var id := 7 if studio_mode else (6 if encore_mode else (5 if remix_mode else channel))
	var old_count := records.count()
	var old_best: float = records.best(id)
	var next := (channel+1)%5
	var open := records.unlocked(next)
	if encore_mode:
		if encore_bars > int(records.best(6, "bars")):
			records.data.set_value("6", "bars", encore_bars)
			records.data.set_value("6", "wave", encore_wave)
			if not records.save_error:
				records.save_error = records.data.save(records.path) != OK
	elif not coop_mode:
		records.record(id,play)
	r.bar_stats = play.bar_stats()
	if OS.is_debug_build() and not play.watch and not encore_mode:
		r.timing = play.timing_report()
		r.timing.channel = 6 if studio_mode else (5 if remix_mode else channel)
	show_finale = show_finale or (old_count<5 and records.count()==5)
	scores.append(r)
	if remaining>0:
		remaining -= 1
		channel = next
		launch(play.watch)
		return
	if encore_mode:
		news = "내 최고 기록  %d구간"%int(records.best(6,"bars"))
	else:
		news = Graph.headline(show_data(6 if studio_mode else id).short, r, r.bar_stats.worst_bar, coop_mode, r.bar_stats) if not play.watch and scores.size()==1 and (coop_mode or studio_mode or remix_mode or records.best(id)>=Records.ENDING) else ("특집 리믹스 완료! 시청률 %.1f%%"%r.rating if remix_mode else goal(channel))
	if not play.watch and not coop_mode and not studio_mode and not remix_mode and scores.size()==1:
		if old_best<Records.ENDING and r.rating>=Records.ENDING:
			news = "%s 특별 엔딩을 열었어요!"%shows[channel].short
		elif old_best<Records.STICKER and r.rating>=Records.STICKER:
			news = "%s 스티커를 받았어요!"%shows[channel].short
	# 누르긴 했는데 거의 안 맞거나, 맞힌 탭의 가운데가 정확 범위를 벗어나면 기기 지연일 수 있다.
	var middle = play.timing_report().get("median")
	offbeat = false
	if not encore_mode and (r.hits*3<r.total and (r.hits+play.penalties.size())*2>=r.total or middle!=null and r.hits>=8 and absf(middle)>Round.EXACT):
		news = "박자가 계속 어긋나면 소리에 맞춰 보세요"
		offbeat = not play.watch and scores.size()==1
	if not offbeat and not encore_mode and not studio_mode and not remix_mode and not open and records.unlocked(next) and r.rating<Records.STICKER:
		news = "%s 편이 열렸어요!"%shows[next].short
	if scores.size()>1:
		news = "다섯 편의 방송을 마쳤어요!"
	if play.watch:
		news = "이번엔 직접 따라 해 볼까요?" if studio_mode or remix_mode or records.unlocked(channel) else goal(channel)
	elif records.save_error:
		news = "기록을 저장하지 못했어요. 기기 여유 공간을 확인해 주세요."
	mode = "result"
	refresh_ui()
	if not play.watch:
		var rating := average("rating")
		if not encore_mode and rating>=100 and not stage.reduced:
			put(Confetti.new(),Rect2(Vector2.ZERO,board.size))
		sound.ending("lose" if encore_failed else ("perfect" if rating>=100 else "win" if rating>=Records.STICKER else ("fine" if rating>=Records.NEXT else "lose")))
		if not stage.reduced and hud.has("stars") and hud.stars.count>0:
			var pop = hud.stars.create_tween()
			pop.tween_property(hud.stars,"scale",Vector2.ONE*1.15,0.12)
			pop.tween_property(hud.stars,"scale",Vector2.ONE,0.16)

func review_notes(offsets: Array, y: float, release_miss: String):
	var width := minf(76,336.0/offsets.size())
	var actions: PackedStringArray = play.kinds[play.practice]
	var bar_ch: int = play.bar_channels[play.practice] if play.is_remix else channel
	for i in offsets.size():
		var x := 210+width*(i-offsets.size()/2.0)
		var caption: String = {"tap":"쿵", "down":"꾹", "up":"떼기"}[actions[i]] if bar_ch==2 else "%d번째"%(i+1)
		var mark := "정확"
		var color := Color("cfe0d3")
		if offsets[i]==null:
			mark = "놓침"
			if actions[i]=="up" and release_miss!="":
				mark = "일찍 뗌" if release_miss=="early" else "시간 초과"
			color = Color("f4cdbd")
		elif absi(offsets[i])>Round.EXACT:
			mark = "빠름" if offsets[i]<0 else "늦음"
			color = GOLD
		panel(Rect2(x+2,y,width-4,54),color,12,1)
		words(caption,y+3,21,15,INK,x,width)
		words(mark,y+22,28,18,INK,x,width)

func review_ui():
	var r = play.result()
	var data = play.timing_report()
	var tip := "모든 박자가 딱 맞았어요!"
	# 다음 탭이 성공해도 앞서 놓친 떼기의 원인을 연습 결과에 남긴다.
	var release_miss := ""
	for note in play.notes:
		if note.has("release_miss"):
			release_miss = note.release_miss
	if release_miss=="early":
		tip = "빈 원까지 조금 더 길게 눌러요"
	elif release_miss=="late":
		tip = "빈 원에 닿으면 바로 떼요"
	elif r.hits<r.total:
		tip = "선을 따라 꾹, 빈 원에서 떼요" if "down" in play.kinds[play.practice] else (studio_show.cue if studio_mode else shows[play.bar_channels[play.practice] if play.is_remix else channel].cue)
	elif data.extras:
		tip = "큰 점에만 맞춰 보세요"
	elif data.early or data.late:
		tip = "시범의 간격을 따라 해 봐요" if data.early==data.late else ("조금만 더 늦게 해 봐요" if data.early>data.late else "조금만 더 일찍 해 봐요")
	panel(Rect2(Vector2.ZERO,board.size),Color("191b2e88"),0,0)
	var card = panel(Rect2(22,0,376,10),PAPER,24,3)
	words("%s  ·  연습 %d / %d"%[show_data().short,play.practice+1,play.patterns.size()],PAD,24,18,NIGHT)
	words("성공 %d / %d"%[r.hits,r.total],52,48,38)
	var marks_text := "정확 %d회"%r.exact
	if r.total>r.hits:
		marks_text += "  ·  놓침 %d회"%(r.total-r.hits)
	if data.extras:
		marks_text += "  ·  추가 탭 %d회"%data.extras
	words(marks_text,104,24,17)
	review_notes(data.offsets,142,release_miss)
	hud.tip = words(tip,210,30,21,NIGHT)
	words("연습 기록은 저장하지 않아요",242,22,15)
	var clear: bool = r.hits==r.total and data.extras==0
	var next: int = (play.practice+1)%play.patterns.size()
	hud.retry = button("한 번 더",Rect2(46,282,158,52),practice.bind(play.practice),SOFT if clear else RED,20)
	hud.next = button("다음 구간" if next else "첫 구간",Rect2(216,282,158,52),practice.bind(next),RED if clear and next else SOFT,20)
	button(start_label(),Rect2(46,334+GAP,328,52),begin.bind(false),RED if clear and not next else SOFT,20)
	button("결과로" if original_play else "방송 선택",Rect2(46,398+GAP,328,48),exit_practice)
	settle(card,458)

func next_channel():
	if encore_mode:
		start_encore()
		return
	if studio_mode:
		start_studio(false)
		return
	if remix_mode:
		start_remix(false)
		return
	if play.watch:
		if not records.unlocked(channel):
			while channel>0 and not records.unlocked(channel):
				channel -= 1
			home(channel)
			return
	elif records.unlocked((channel+1)%5):
		channel = (channel+1)%5
	series = false
	begin(false)

func toggle_details():
	result_details = not result_details
	refresh_ui()

func detail_ui(card: Control, r: Dictionary):
	words("방송 기록",PAD,42,29)
	words("정확도 %d%%   ·   최대 %d콤보"%[accuracy(),r.longest],80,36,22)
	words("성공 %d / %d회    정확 %d회"%[r.hits,r.total,r.exact],120,28,18)
	hud.graph = put(Graph.new(),Rect2(42,166,336,124))
	hud.graph.setup(r.bar_stats)
	hud.graph.jump_practice.connect(practice)
	var y := 304
	if hud.graph.worst_bar>=0:
		words("그래프를 누르면 추천 구간을 연습해요",y,28,16)
		y += 40
	if not remix_mode and not studio_mode and records.best(channel)>=Records.STICKER:
		var caption := "특별 엔딩 보기" if records.best(channel)>=Records.ENDING else "스티커 보기"
		button(caption,Rect2(42,y,336,50),album.bind(channel))
		y += 50+GAP
	if r.has("timing"):
		hud.report = button("박자 리포트",Rect2(42,y,336,50),show_timing.bind(0))
		y += 50+GAP
	button("결과로",Rect2(42,y,336,54),toggle_details,RED,20)
	settle(card,y+54)

func result_ui():
	put(Studio.new(),Rect2(Vector2.ZERO,board.size))
	var card = panel(Rect2(18,0,384,10),PAPER,26,3)
	var r = scores.back()
	if result_details:
		detail_ui(card,r)
		return
	var rating := average("rating")
	var title := "앙코르 종료" if encore_mode else (("평균 " if scores.size()>1 else "")+"시청률 %.1f%%"%rating)
	# 있는 내용만 위에서부터 쌓는다. y는 다음 내용이 시작할 자리다.
	var y := PAD
	if not play.watch and not encore_mode:
		hud.stars = put(Stars.new(),Rect2(156,y,108,29))
		hud.stars.pivot_offset = hud.stars.size/2
		hud.stars.update_rating(rating)
		y += 34
	words("시범을 마쳤어요" if play.watch else title,y,44,35)
	if r.has("timing") and scores.size()>1:
		hud.report = button("박자 리포트",Rect2(282,12,100,44),show_timing.bind(0),SOFT,15)
	y += 44+GAP
	if not play.watch and not encore_mode and scores.all(func(item): return Stars.perfect(item)):
		hud.crown = put(TextureRect.new(),Rect2(100,PAD-6,42,42))
		hud.crown.texture = Rewards.crown()
		hud.crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hud.crown.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if scores.size()>1:
		for i in scores.size():
			var item = scores[i]
			words("%s  ·  %.1f%%  ·  정확도 %d%%"%[shows[(channel+1+i)%5].short,item.rating,Stars.accuracy(item)],y,30,18)
			y += 34
	elif encore_mode:
		picture(5,Rect2(130,y,160,160))
		y += 166
		words("%d구간 돌파  ·  웨이브 %d"%[encore_bars,encore_wave],y,32,23,INK)
		words("총 성공 %d회  ·  %d BPM"%[encore_hits, roundi(play.bpm*encore_speed)],y+36,28,18)
		y += 70
	elif not play.watch:
		if rating>=Records.STICKER:
			var size_px := 176 if offbeat else 208
			picture(5 if (remix_mode or studio_mode) else channel,Rect2(210-size_px/2,y,size_px,size_px))
			y += size_px+GAP
		words("성공 %d / %d회   ·   최대 %d콤보"%[r.hits,r.total,r.longest],y,32,20)
		y += 36
	else:
		words("자동 보기 기록은 저장하지 않아요",y,28,18)
		y += 32
	words(news,y,30,16,NIGHT,30,360)
	y += 30+GAP
	if offbeat:
		hud.tune = button("박자 맞추기  "+Tuner.label(shift),Rect2(42,y,336,48),tune.bind("result"),SOFT,18)
		y += 48+GAP
	# 특집은 직전에 다이얼이 가리킨 본편의 보상으로 연결하지 않는다.
	var special := remix_mode or studio_mode
	var single: bool = scores.size()==1 and not play.watch and not encore_mode
	var stuck: bool = not special and not play.watch and not records.unlocked((channel+1)%5)
	if not play.watch and not encore_mode and records.count()>0 and (special or show_finale or scores.size()>1):
		button("단체 사진 보기" if show_finale else "기념 앨범 보기",Rect2(42,y,336,48),album.bind(5 if show_finale else -1),SOFT,17)
		y += 48+GAP
	var action := "다시 도전" if stuck else "다음 방송  ·  %s"%shows[(channel+1)%5].short
	if special:
		action = "앙코르 재도전" if encore_mode else "한 번 더!"
	if play.watch:
		action = "직접 하기" if special or records.unlocked(channel) else "열린 방송으로"
	button(action,Rect2(42,y,336,58),next_channel,RED,22)
	y += 58+GAP
	var can_retry: bool = play.watch or (not special and not stuck)
	var count := 1+int(can_retry)+int(single)
	var w := (336.0-(count-1)*GAP)/count
	var x := 42.0
	if can_retry:
		var caption := "시범 다시 보기" if play.watch else ("5편 다시 하기" if scores.size()>1 else "다시 하기")
		button(caption,Rect2(x,y,w,52),retry,SOFT,17)
		x += w+GAP
	if single:
		hud.details = button("기록 보기",Rect2(x,y,w,52),toggle_details,SOFT,17)
		x += w+GAP
	button("방송 선택",Rect2(x,y,w,52),home.bind(picked()),SOFT,17)
	settle(card,y+52)

func show_timing(index: int):
	report_index = index
	mode = "timing"
	refresh_ui()

func timing_label(value) -> String:
	if value == null:
		return "기록 없음"
	if value == 0:
		return "0 ms"
	var amount := str(absi(int(value))) if value == int(value) else str(absf(value))
	return "%s ms %s"%[amount, "빠름" if value < 0 else "늦음"]

func timing_ui():
	var r = scores[report_index]
	var data = r.timing
	var index: int = data.channel
	put(Studio.new(),Rect2(Vector2.ZERO,board.size))
	var card = panel(Rect2(14,0,392,10),PAPER,26,3)
	words("박자 리포트",PAD+4,40,29,INK,32,160)
	button("결과로",Rect2(300,PAD,82,48),go_back)
	if scores.size()==1:
		words(show_data(index).title,86,34,22,NIGHT)
	else:
		for i in scores.size():
			var name_text: String = show_data(scores[i].timing.channel).short
			button(name_text,Rect2(38+70*i,82,64,44),show_timing.bind(i),GOLD if i==report_index else SOFT,15)
	words("성공한 입력의 중앙값",138,22,16,NIGHT)
	hud.median = words(timing_label(data.median),162,42,32)
	if show_data(index).patterns.contains("("):
		words("누르기 %s  ·  떼기 %s"%[timing_label(data.press),timing_label(data.release)],208,24,15)
	else:
		words("성공 %d / %d회"%[r.hits,r.total],208,24,17)
	timing_chart(data.offsets,248)
	for i in 3:
		var x := 38+i*118
		panel(Rect2(x,428,108,76),[Color("d3dcee"),GOLD,Color("f4cdbd")][i],14,1)
		words(["빠름","정확","늦음"][i],436,24,16,INK,x,108)
		words("%d회"%[data.early,r.exact,data.late][i],461,34,24,INK,x,108)
	words("놓침 %d회  ·  추가 탭 %d회"%[r.total-r.hits,data.extras],516,26,18)
	words("정확은 ±%d ms 이내예요.\n성공 범위(±%d ms) 밖의 입력은 중앙값에서 빠져요.\n손의 반응과 기기 지연이 함께 반영돼요."%[Round.EXACT,Round.WINDOW],550,70,15,NIGHT)
	settle(card,620)

func timing_chart(offsets: Array, top: float):
	var center := top+64
	var band := 60.0*Round.EXACT/Round.WINDOW
	panel(Rect2(84,top,298,128),LIGHT,10,1)
	panel(Rect2(85,center-band,296,2*band),Color("f6dfb0"),0,0)
	panel(Rect2(85,center,296,1),Color("af8956"),0,0)
	for i in 3:
		words(["빠름","0 ms","늦음"][i],center-64+53*i,22,14,INK,32,46)
	for i in offsets.size():
		var x := 92+282.0*i/maxi(1,offsets.size()-1)
		if offsets[i] == null:
			panel(Rect2(x-2,top+134,4,6),RED,1,0)
		else:
			var dy: float = offsets[i]*60.0/Round.WINDOW
			panel(Rect2(x-2.5,center+dy-2.5,5,5),NIGHT,3,0)
	words("첫 박",top+144,21,14,INK,84,40)
	words("노란 띠는 정확, 빨간 선은 놓침",top+144,21,14,INK,128,204)
	words("마지막",top+144,21,14,INK,338,44)

func retry():
	if encore_mode:
		start_encore()
		return
	if scores.size()>1:
		channel = (channel+1)%5
	begin(play.watch)

func album(index: int):
	if mode!="album":
		album_return = mode
	mode = "album"
	selected = index
	refresh_ui()

func close_album():
	mode = album_return
	refresh_ui()

func album_ui():
	put(Studio.new(),Rect2(Vector2.ZERO,board.size))
	var card = panel(Rect2(12,0,396,10),PAPER,24,3)
	words("스티커 %d / 5장"%records.count(),PAD+4,40,18,NIGHT,36,120)
	button("닫기",Rect2(312,PAD,72,48),close_album)
	if selected<0:
		words("방송 기념 앨범",80,44,32)
		for i in 6:
			var x := 36+i%3*120
			var top := 140+floori(i/3.0)*164
			var has: bool = records.count()==5 if i==5 else records.best(i)>=70
			var caption := "단체 사진" if i==5 else str(shows[i].short)
			button("",Rect2(x,top,108,152),album.bind(i),LIGHT if has else SOFT)
			picture(i,Rect2(x+4,top+5,100,100),false,not has)
			words(caption,top+104,24,18,INK,x,108)
			var tag := "엔딩 보기" if records.best(i)>=90 else "스티커"
			if has:
				words("완성" if i==5 else tag,top+127,18,15,NIGHT,x,108)
			elif i==5 or records.unlocked(i):
				words("5장 모으기" if i==5 else "시청률 70%",top+127,18,15,NIGHT,x,108)
		words("그림을 눌러 특별 엔딩과 단체 사진을 다시 보세요." if records.count()==5 else "시청률 70%에 스티커, 90%에 특별 엔딩이 열려요.\n다섯 장을 모으면 단체 사진을 볼 수 있어요.",472,48,16)
		settle(card,520)
	else:
		var has: bool = records.count()==5 if selected==5 else records.best(selected)>=70
		var ending: bool = has and (selected==5 or records.best(selected)>=90)
		var title := "단체 사진" if selected==5 else str(shows[selected].title)
		words((FINALE if selected==5 else str(shows[selected].ending)) if ending else title,80,44,29)
		picture(selected,Rect2(50,136,320,320),ending,not has)
		var hint := "스티커를 %d장 더 모아 보세요."%(5-records.count())
		if selected<5:
			hint = "최고 시청률 %.1f%%"%records.best(selected)
			if not ending:
				hint += "  ·  다음 목표 %d%%"%(90 if has else 70)
		elif has:
			hint = "신입 PD님, 내일도 잘 부탁해요!"
		words(hint,470,28,18,NIGHT)
		button("앨범으로",Rect2(108,514,204,52),album.bind(-1),GOLD)
		settle(card,566)
