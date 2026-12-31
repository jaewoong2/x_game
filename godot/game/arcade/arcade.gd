extends RefCounted

# 오락실. 정규 방송과 따로 도는 짧은 손맛 게임 네 편의 홈, 시작, 멈춤, 결과를 맡는다.
# 시계는 clock_controller, 재생은 sound.gd의 플레이어를 그대로 쓰고 판정만 arcade/judge.gd가 한다.
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Goals = preload("res://game/goals.gd")
const Static = preload("res://game/static.gd")
const Records = preload("res://game/records.gd")
const AirButton = preload("res://game/air_button.gd")
const Session = preload("res://game/session.gd")
const Judge = preload("res://game/arcade/judge.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const Toys = preload("res://game/arcade/toys.gd")
const INK := Palette.INK
const PAPER := Palette.PAPER
const RED := Palette.RED
const LIGHT := Palette.LIGHT
const MIST := Palette.MIST
const EDGE := 36.0
enum Step { HUB, PLAY, PAUSE, COUNT, RESULT, TOY }
enum { WAX, KEYS, BURGER, TOY }
const GAMES := [
	{"id":"wax","title":["왁뿌볼","뿌시기!"],"tip":"박자에 맞춰 왁스를 깨요","help":"줄어드는 원이 겹칠 때 톡!","glow":"9d95d8","zoom":0.72,"from":28,"view":"res://game/arcade/wax_stage.gd"},
	{"id":"keys","title":["키캡","콘서트"],"tip":"키캡 여러 개로 연주해요","help":"노란 줄에 닿을 때 그 키캡을 톡!","glow":"e8a24f","zoom":0.8,"from":52,"view":"res://game/arcade/keys_stage.gd"},
	{"id":"burger","title":["버거","박자 맞춰 쌓기"],"tip":"빵 위에 올 때 떨어뜨려요","help":"빵 위에 왔을 때 톡! 이상한 건 보내요","glow":"ff9b86","zoom":0.52,"from":36,"view":"res://game/arcade/burger_stage.gd"},
	{"id":"toy","title":["말랑이","조물조물"],"tip":"","help":"","glow":"b9a8f0","zoom":0.8,"from":0,"view":"res://game/arcade/toy_stage.gd"}]
const LEVELS := ["쉬움","보통","어려움"]
const SAYS := {"exact":"딱 맞아요!","fast":"살짝 빨라요","slow":"살짝 늦어요","extra":"엇!","miss":"놓쳤어요","early":"일찍 뗐어요","trap":"그건 아니에요!"}
const HANDS := {4:[KEY_D,KEY_F,KEY_J,KEY_K],6:[KEY_S,KEY_D,KEY_F,KEY_J,KEY_K,KEY_L]}
const PREVIEW := 16000   # 메뉴 음악 32박을 한 바퀴로 돈다.
const DROPS := {"P":2,"E":0,"T":0,"O":1,"L":1,"C":0,"A":2,"B":0}

var game: BroadcastGame
var shelf := Shelf.new()
var layer := Control.new()
var stages := {}
var charts := {}
var streams := {}
var step := Step.HUB
var pick := WAX
var judge: Judge
var level: int:
	get: return clampi(int(shelf.setting("level",0)),0,2)
var speed: int:
	get: return clampi(int(shelf.setting("speed",1)),0,2)
var preview_ms := -1
var crush := -1          # 재생 중인 바스락 소리
var count_until := 0
var count_beat := 3
var from_ms := 0
var served := -1
var news := ""
var fresh_toys: Array[int] = []
var pokes := 0
var banner_ms := -9999
var return_here := false   # 오락실에서 연 설정을 닫으면 오락실로 돌아온다.

func _init(owner: BroadcastGame) -> void:
	game = owner
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.clip_contents = true
	layer.visible = false
	layer.tree_exiting.connect(leave)

func chart(index: int) -> Dictionary:
	if charts.is_empty():
		charts = JSON.parse_string(FileAccess.get_file_as_string("res://sound/arcade/charts.json"))
	return charts[GAMES[index].id]

func stream(name: String) -> AudioStream:
	if not streams.has(name):
		streams[name] = load("res://sound/%s"%name)
	return streams[name]

func record_key() -> String:
	return "keys%d"%level if pick==KEYS else GAMES[pick].id

func view():
	return stages.get(pick)

func on_tv() -> bool:
	return step in [Step.HUB,Step.RESULT]

func in_menu() -> bool:
	return step==Step.HUB

# ---------- 들어오고 나가기 ----------
func open(index := pick) -> void:
	var switching: bool = game.screen==Session.Mode.ARCADE and step==Step.HUB and index!=pick
	pick = index
	step = Step.HUB
	game.stage.release_art()
	game.effects.clear()
	game.screen = Session.Mode.ARCADE
	stage_on(pick)
	preview_ms = -1
	game.refresh_ui()
	game.menu_view.menu_music()
	preview(game.sound.menu_ms(game.shift))
	if switching:
		game.sound.effect("dial")
		game.menu_view.snow()

func turn(slot: int) -> void:
	open(slot)

# 정규 방송으로 돌아가면 오락실 그림을 놓는다.
func leave() -> void:
	if stages.is_empty():
		return
	for node in stages.values():
		node.queue_free()
	stages.clear()
	streams.clear()
	Toys.sheets.clear()
	preload("res://game/arcade/toy_stage.gd").alphas.clear()
	judge = null
	step = Step.HUB

func stage_on(index: int) -> void:
	if not stages.has(index):
		var made = load(GAMES[index].view).new()
		stages[index] = made
		layer.add_child(made)
		if index==TOY:
			made.owned = shelf.has_toy
			made.felt.connect(feel)
	for key in stages:
		stages[key].visible = key==index
	view().reduced = game.stage.reduced
	view().live = false
	view().still = false
	if index==TOY:
		view().size = Vector2(525,360)
		view().choose(int(shelf.setting("toy",Toys.GIFTS[0])))
	elif index==KEYS:
		view().speed = speed

func layout() -> void:
	var node = view()
	if not node:
		return
	if on_tv():
		var screen: Rect2 = game.hud.screen
		layer.position = screen.position
		layer.size = screen.size
		var k: float = screen.size.x/420*float(GAMES[pick].zoom)
		node.scale = Vector2.ONE*k
		node.size = screen.size/k
	else:
		layer.position = Vector2.ZERO
		layer.size = game.board.size
		node.scale = Vector2.ONE
		node.size = game.board.size
	if pick==TOY:
		node.fit()
	node.queue_redraw()

func ui() -> void:
	match step:
		Step.HUB: hub_ui()
		Step.RESULT: result_ui()
		Step.TOY: toy_ui()
		_: play_ui()

# ---------- 홈 ----------
func hub_ui() -> void:
	if not view():       # 설정이나 앨범에 다녀오면 그림을 다시 읽는다.
		stage_on(pick)
		preview_ms = -1
	var at := game.kit.tv_place()
	game.wall.tone = Color(GAMES[pick].glow)
	layout()
	game.kit.tv_body(at)
	var k: float = 420.0/game.marks.tv[0]
	var d: Array = game.marks.dial
	game.dial.position = at+(Vector2(d[0],d[1]-20)-Vector2.ONE*d[2])*k
	game.dial.size = Vector2.ONE*2*d[2]*k
	game.dial.still = game.stage.reduced
	var marks: Array[Color] = []
	var crowns: Array[bool] = []
	for i in GAMES.size():
		var gold: bool = shelf.count()==Toys.LIST.size() if i==TOY else best(i)>=Records.ENDING
		marks.append(Palette.GOLD if gold else Color(INK,0.65))
		crowns.append(false)
	game.dial.custom(marks,crowns)
	game.dial.choose(pick)
	game.menu_view.bands(at.y,2)
	var middle := game.dial.get_rect().get_center().y
	game.hud.name = game.kit.side_words(GAMES[pick].title[0],middle-36,42,INK)
	game.kit.side_words(GAMES[pick].title[1],middle+3,24,INK)
	if pick==TOY:
		game.hud.tip = game.kit.side_words("모은 말랑이 %d / %d"%[shelf.count(),Toys.LIST.size()],middle+41,16,Color("7a5a48"))
	elif float(shelf.best(record_key()))<=0:
		game.hud.tip = game.kit.side_words(GAMES[pick].tip,middle+41,16,Color("7a5a48"))
	else:
		game.hud.goals = game.kit.put(Goals.new(Goals.earned(shelf.best(record_key())),bool(shelf.best(record_key(),"crown"))),Rect2(EDGE,middle+23,150,36))
	game.menu_view.header()
	var row: float = at.y+game.marks.tv[1]*k+24
	game.hud.go = game.kit.button_icon(game.kit.button("조물조물 하기" if pick==TOY else "게임 시작",Rect2(EDGE,row,420-2*EDGE,64),start,RED,24),AirButton.Icon.PLAY)
	var links := []
	if pick==KEYS:
		links = [["난이도 "+LEVELS[level],next_level],["속도 %d단"%(speed+1),next_speed]]
	if pick!=TOY:
		links.append(["자동 보기",begin.bind(true)])
	game.hud.links = []
	var gap := 116.0
	for i in links.size():
		game.hud.links.append(game.kit.small_link(links[i][0],Rect2(210+(i-(links.size()-1)/2.0)*gap-54,row+68,108,48),links[i][1]))

func best(index: int) -> float:
	if index==KEYS:
		return range(3).map(func(i): return float(shelf.best("keys%d"%i))).max()
	return float(shelf.best(GAMES[index].id))

func next_level() -> void:
	shelf.choose("level",(level+1)%3)
	preview_ms = -1
	game.refresh_ui()

func next_speed() -> void:
	shelf.choose("speed",(speed+1)%3)
	view().speed = speed
	game.refresh_ui()

# 메뉴 음악의 박에 맞춰 게임을 스스로 보여 준다.
func preview(song_ms: int) -> void:
	var node = view()
	if not node:
		return
	if pick==TOY:
		node.beat_ms = 500.0
		node.song_ms = song_ms
		return
	var data := chart(pick)
	var beat: float = 60000.0/data.bpm
	var at: float = [4.4,6.6,6.6][pick] if game.stage.reduced else posmod(song_ms,PREVIEW)/500.0
	var ms := roundi((GAMES[pick].from+at)*beat)
	if preview_ms<0 or ms<preview_ms:
		judge = Judge.new(data,true,level if pick==KEYS else -1)
		judge.advance(ms)
		node.setup(judge)
	preview_ms = ms
	node.react(judge.advance(ms),ms)
	node.refresh(ms)

# ---------- 플레이 ----------
func start() -> void:
	if pick==TOY:
		play_toy()
	else:
		begin(false)

func begin(watch: bool) -> void:
	game.sound.stop()
	game.encore.encore_speed = 1.0
	step = Step.PLAY
	served = -1
	banner_ms = -9999
	fresh_toys.clear()
	game.screen = Session.Mode.ARCADE
	judge = Judge.new(chart(pick),watch,level if pick==KEYS else -1)
	stage_on(pick)
	view().live = true
	view().setup(judge)
	if pick==WAX:
		# 아직 없는 말랑이를 앞쪽 볼에 넣는다.
		var order: Array = Toys.ORDER.filter(func(i): return not shelf.has_toy(i))
		order.append_array(Toys.ORDER.filter(shelf.has_toy))
		view().toys = order
	game.sound.music.stream = stream("arcade/%s.ogg"%GAMES[pick].id)
	game.refresh_ui()
	run(0)
	if not game.stage.reduced:
		game.ui.move_child(game.kit.put(preload("res://game/studio.gd").new(true),Rect2(Vector2.ZERO,game.board.size)),0)

func run(ms: int) -> void:
	from_ms = ms
	step = Step.PLAY
	game.clock.run_clock(ms,game.shift)
	game.sound.set_speed(1.0)
	game.sound.start(ms)
	crush = -1

func play_ui() -> void:
	layout()
	var h := game.board.size.y
	var kit := game.kit
	var dark := pick!=BURGER
	var ink := LIGHT if dark else INK
	var rim := Palette.NIGHT if dark else LIGHT
	if step==Step.PAUSE:
		pause_ui()
		return
	game.hud.pause = kit.air_button(AirButton.Icon.PAUSE,354,pause)
	game.hud.pause.ink = LIGHT if dark else Palette.NIGHT
	game.hud.help = kit.words(GAMES[pick].help,h*0.17 if pick==KEYS else h*0.265 if pick==WAX else h*0.36,40,22,ink)
	game.hud.combo = kit.words("",h*0.24 if pick==KEYS else h-78,60,46 if pick==KEYS else 38,ink,0 if pick==KEYS else 28,420 if pick==KEYS else 130)
	game.hud.judge = kit.words("",h*0.24+54 if pick==KEYS else h-70,44,22,ink,0 if pick==KEYS else 112,420 if pick==KEYS else 196)
	game.hud.banner = kit.words("",10,46,30,RED,130,220)
	for label in [game.hud.help,game.hud.combo,game.hud.judge,game.hud.banner]:
		label.add_theme_color_override("font_outline_color",Color(rim if label!=game.hud.banner else LIGHT,0.9))
		label.add_theme_constant_override("outline_size",8)
	if pick!=KEYS:
		game.hud.combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	game.hud.live_stars = kit.put(Goals.new(0 if judge.watch else Goals.earned(judge.rating()),false),Rect2(0,16 if pick==KEYS else h-64,10,32))
	var stars = game.hud.live_stars
	stars.live = true
	stars.visible = not judge.watch
	stars.size.x = stars.wide()
	stars.position.x = 24 if pick==KEYS else 420-EDGE-stars.size.x
	stars.pivot_offset = stars.size/2
	game.hud.track = kit.put(ColorRect.new(),Rect2(0,h-4,420,4))
	game.hud.track.color = Color(ink,0.2)
	game.hud.meter = kit.put(ColorRect.new(),Rect2(0,h-4,0,4))
	game.hud.meter.color = RED
	if judge.watch:
		var tag := kit.words("자동 보기",14,32,16,ink,24,90)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if step==Step.COUNT:
		game.hud.help.text = ""
		game.hud.count = kit.words(str(count_beat),h*0.36,110,92,RED)
		game.hud.count.add_theme_color_override("font_outline_color",LIGHT)
		game.hud.count.add_theme_constant_override("outline_size",16)

func tick() -> void:
	match step:
		Step.HUB:
			if game.sound.lobby.playing and not game.stage.reduced:
				preview(game.sound.menu_ms(game.shift))
		Step.TOY:
			if game.sound.music.playing:
				view().song_ms = game.sound.music.get_playback_position()*1000
		Step.COUNT:
			var left := count_until-Time.get_ticks_msec()
			if left<=0:
				step = Step.PLAY
				game.refresh_ui()
				run(from_ms)
			elif ceili(left/judge.beat)<count_beat:
				count_beat = ceili(left/judge.beat)
				game.hud.count.text = str(count_beat)
				game.sound.effect("count")
		Step.PLAY:
			update(game.clock.elapsed())

func update(ms: int) -> void:
	if ms>=judge.end:
		finish()
		return
	take(judge.advance(ms+(game.clock.lead if judge.watch else 0)),ms)
	view().refresh(ms)
	if pick==BURGER:
		serve(ms)
	hud(ms)

func take(events: Array[Dictionary], ms: int) -> void:
	hear(events)
	view().react(events,ms)

func hud(ms: int) -> void:
	var h: Dictionary = game.hud
	h.help.visible = ms<judge.start-judge.beat*0.2 and from_ms==0
	h.combo.visible = judge.combo>=5 and not judge.watch and ms<judge.ending
	h.combo.text = str(judge.combo) if pick==KEYS else "%d콤보"%judge.combo
	if pick!=KEYS:
		h.combo.add_theme_font_size_override("font_size",26)
	h.judge.visible = ms-judge.said_at<420 and not judge.watch and ms<judge.ending
	h.judge.text = SAYS.get(judge.says,"")
	h.banner.visible = ms-banner_ms<900
	h.meter.size.x = 420*clampf(float(ms)/judge.end,0,1)
	var stars = h.live_stars
	var had: int = stars.stars
	stars.earn(Goals.earned(judge.rating()))
	if stars.stars>had and not game.stage.reduced and not judge.watch:
		var pop = stars.create_tween()
		pop.tween_property(stars,"scale",Vector2.ONE*1.25,0.1)
		pop.tween_property(stars,"scale",Vector2.ONE,0.15)

# 다 된 버거가 창가에 닿으면 손님이 한 입 먹고 이름이 뜬다.
func serve(ms: int) -> void:
	for g in range(served+1,judge.groups.size()):
		if ms<judge.groups[g][1]:
			break
		served = g
		var said: String = view().verdict(g)
		game.hud.banner.text = said
		banner_ms = ms
		var bad := "?!" in said or "빵만" in said
		sfx("arcade/quack.wav" if bad else "arcade/bite.wav",-2.0)

func finish() -> void:
	take(judge.advance(judge.end+Judge.WINDOW),judge.end)
	game.sound.stop()
	if judge.watch:
		open()
		return
	var rating := judge.rating()
	var higher := shelf.record(record_key(),judge)
	var picture := {"glad":rating>=Records.NEXT}
	news = "최고 기록이에요!" if higher else "최대 %d콤보 · 딱 맞춤 %d%%"%[judge.longest,roundi(100.0*judge.exact/judge.total)]
	if pick==WAX:
		var got: Array = []
		for g in judge.groups.size():
			if judge.clean(g):
				var toy: int = view().toys[g%Toys.LIST.size()]
				got.append(toy)
				if shelf.add_toy(toy):
					fresh_toys.append(toy)
		shelf.save()
		picture.toys = got
		if not fresh_toys.is_empty():
			news = "새 말랑이 %d개를 꺼냈어요!"%fresh_toys.size()
		elif got.is_empty():
			news = "볼 하나를 다 맞히면 말랑이가 나와요"
	elif pick==BURGER:
		# 가장 높고 반듯한 버거를 결과 그림으로 남긴다.
		var top := -1.0
		var fine := 0
		for g in judge.groups.size():
			var said: String = view().verdict(g)
			fine += int(said.ends_with("버거!"))
			var tall: float = view().layers(g,judge.end).size()+(20 if "?!" in said else 0)
			if tall>=top:
				top = tall
				picture.group = g
		if not higher:
			news = "%d개 가운데 %d개 배달 성공!"%[judge.groups.size(),fine]
	else:
		picture.longest = judge.longest
	if shelf.save_error:
		news = "기록을 저장하지 못했어요"
	view().live = false
	view().still = true
	view().before = picture
	step = Step.RESULT
	game.refresh_ui()
	game.sound.ending("perfect" if rating>=100 else "win" if rating>=Records.STICKER else "fine" if rating>=Records.NEXT else "lose")

func result_ui() -> void:
	var at := game.kit.tv_place()
	game.wall.tone = Color(GAMES[pick].glow)
	layout()
	var kit := game.kit
	kit.tv_body(at)
	var title: String = " ".join(GAMES[pick].title)
	kit.side_words(title+(" · "+LEVELS[level] if pick==KEYS else ""),31,18,MIST).size.x = 330
	var middle: float = at.y+(game.marks.dial[1]-20)*420.0/game.marks.tv[0]+10
	var figure := str(floori(judge.rating()))
	game.hud.score = kit.side_words(figure,middle-26,64,INK)
	kit.side_words("%",middle-14,30,INK).position.x = EDGE+Palette.FONT.get_string_size(figure,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x+4
	game.hud.stars = kit.put(Goals.new(Goals.earned(judge.rating()),judge.crown()),Rect2(0,middle-46,10,43))
	game.hud.stars.size.x = game.hud.stars.wide()
	game.hud.stars.position.x = 420-EDGE-game.hud.stars.size.x
	game.hud.news = kit.side_words(news,middle+34,20,INK)
	game.hud.news.size.x = 420-2*EDGE
	var row: float = at.y+game.marks.tv[1]*420.0/game.marks.tv[0]+24
	game.hud.go = kit.button_icon(kit.button("한 번 더!",Rect2(EDGE,row,420-2*EDGE,64),begin.bind(false),RED,24),AirButton.Icon.RETRY)
	var links := [["다음 게임",open.bind((pick+1)%GAMES.size())],["오락실",open]]
	if not fresh_toys.is_empty():
		links[0] = ["말랑이 만지기",visit.bind(fresh_toys[0])]
	for i in 2:
		kit.small_link(links[i][0],Rect2(210+(i-0.5)*140-54,row+68,108,48),links[i][1])

# ---------- 멈춤 ----------
func pause() -> void:
	if step==Step.TOY:
		release_all()
		game.sound.music.stream_paused = true
		return
	if step not in [Step.PLAY,Step.COUNT]:
		return
	if step==Step.PLAY:
		var ms := game.clock.elapsed()
		var back: int = judge.groups[judge.group_of(ms)][0]
		if ms>=judge.ending:
			back = judge.ending
		judge.rewind(back)
		from_ms = maxi(0,roundi(back-judge.beat*2)) if back>judge.start else 0
		served = judge.group_of(back)-1 if back<judge.ending else judge.groups.size()-1
		view().rewound()
		view().refresh(from_ms)
	game.sound.stop()
	step = Step.PAUSE
	game.refresh_ui()

func wake() -> void:
	if step==Step.TOY:
		game.sound.music.stream_paused = false

func pause_ui() -> void:
	var shade = game.kit.put(ColorRect.new(),Rect2(Vector2.ZERO,game.board.size))
	shade.color = Color("191b2ea8")
	var column := game.kit.card_column("잠깐 멈춤",resume)
	game.kit.row_text(column,"멈춘 자리 조금 앞에서 이어져요",17)
	game.hud.go = game.kit.button_icon(game.kit.row_button(column,"계속하기",resume,RED,22,60),AirButton.Icon.PLAY)
	var row := game.kit.row_pair(column)
	game.kit.row_button(row,"처음부터",begin.bind(judge.watch))
	game.kit.row_button(row,"오락실로",open)
	game.kit.row_button(column,"소리 켜기" if game.muted else "소리 끄기",flip_sound)

func flip_sound() -> void:
	game.settings_view.mute()
	game.refresh_ui()

func resume() -> void:
	step = Step.COUNT
	count_beat = 3
	count_until = Time.get_ticks_msec()+roundi(3*judge.beat)
	game.refresh_ui()
	game.sound.effect("count")

func back() -> void:
	match step:
		Step.PLAY,Step.COUNT: pause()
		Step.PAUSE: resume()
		Step.HUB: game.menu_view.home(game.regular_pick)
		_: open()

# ---------- 말랑이 ----------
func visit(index: int) -> void:
	shelf.choose("toy",index)
	pick = TOY
	play_toy()

func play_toy() -> void:
	game.sound.stop()
	step = Step.TOY
	pokes = 0
	stage_on(TOY)
	view().live = true
	view().beat_ms = 60000.0/84
	view().last_beat = -1
	var song: AudioStreamOggVorbis = stream("arcade/toy.ogg")
	song.loop = true
	game.sound.music.stream = song
	game.sound.set_speed(1.0)
	game.refresh_ui()
	view().choose(int(shelf.setting("toy",Toys.GIFTS[0])))
	game.sound.start(0)

func toy_ui() -> void:
	layout()
	var kit := game.kit
	var toy: Dictionary = Toys.LIST[view().kind]
	game.hud.name = kit.words(toy.name,12,34,26,LIGHT,24,200)
	game.hud.feel = kit.words(toy.feel,42,24,16,MIST,24,200)
	for label in [game.hud.name,game.hud.feel]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	game.hud.close = kit.air_button(AirButton.Icon.TV,354,open)
	game.hud.close.ink = LIGHT
	game.hud.close.accessibility_name = "오락실로"
	game.hud.sound = kit.sound_button(298)
	game.hud.sound.ink = LIGHT
	game.hud.tip = kit.words(poke_line(),game.board.size.y-view().TRAY-30,26,16,Palette.NIGHT)
	game.hud.toys = []
	for i in Toys.LIST.size():
		var pad: Button = kit.button("",view().tray(i),take_toy.bind(i))
		for state in ["normal","hover","pressed","disabled"]:
			pad.add_theme_stylebox_override(state,kit.empty)
		pad.accessibility_name = Toys.LIST[i].name if shelf.has_toy(i) else "아직 없는 말랑이"
		game.hud.toys.append(pad)

func poke_line() -> String:
	return "누르고, 늘리고, 던져 보세요" if pokes==0 else "%d번 조물조물"%pokes

func take_toy(index: int) -> void:
	if not shelf.has_toy(index):
		game.hud.tip.text = "왁뿌볼 하나를 다 맞히면 나와요"
		return
	shelf.choose("toy",index)
	view().choose(index)
	game.refresh_ui()

func feel(what: String, power: float) -> void:
	if step!=Step.TOY:
		return
	var toy: Dictionary = Toys.LIST[view().kind]
	match what:
		"squish":
			pokes += 1
			game.hud.tip.text = poke_line()
			sfx("arcade/squish%d.wav"%(pokes%4),-3.0,1.0+0.02*toy.pitch)
			# 위쪽을 누르면 높은 음, 아래쪽은 낮은 음. 배경 음악과 어울리는 다섯 음만 쓴다.
			var scale := [0,2,4,7,9,12]
			var at := clampi(roundi((0.5-power)*5),0,5)
			sfx("arcade/note_toy.wav",-5.0,pow(2.0,(scale[at]+(12 if toy.pitch>6 else 0))/12.0))
		"lift": sfx("pop.wav",-13.0,1.0+0.03*toy.pitch)
		"stretch": sfx("stretch.wav",-7.0,1.0+0.03*toy.pitch)
		"snap":
			sfx("pop.wav",-3.0)
			sfx("arcade/splat.wav",-9.0,1.3)
		"splat": sfx("arcade/splat.wav",linear_to_db(power)-2,1.0+0.015*toy.pitch)

# ---------- 소리 ----------
func sfx(name: String, db := 0.0, pitch := 1.0) -> int:
	var fx := game.sound.fx
	if not fx.playing:
		fx.play()
	game.sound.last = name
	return fx.get_stream_playback().play_stream(stream(name),0,db,maxf(0.1,pitch))

func hush_crush() -> void:
	if crush>=0 and game.sound.fx.playing:
		game.sound.fx.get_stream_playback().stop_stream(crush)
	crush = -1

func hear(events: Array[Dictionary]) -> void:
	for event in events:
		var n: Dictionary = event.note
		match event.what:
			"hit":
				var sharp: bool = event.why=="exact"
				var pitch := pow(2.0,(n.pitch-chart(pick).base)/12.0)
				match pick:
					WAX:
						sfx("arcade/smash.wav" if n.smash else "arcade/crack%d.wav"%(n.at/7%4),0.0 if sharp else -3.0)
						sfx("arcade/note_wax.wav",-1.0 if sharp else -6.0,pitch)
						if n.smash:
							sfx("pop.wav",-2.0)
						if n.kind=="hold":
							hush_crush()
							crush = sfx("arcade/crush.wav",-2.0)
					KEYS:
						sfx("key_d%d.wav"%(n.lane%6),-3.0)
						if n.sound=="":
							sfx("arcade/note_keys.wav",0.0 if sharp else -5.0,pitch)
						if judge.watch:
							sfx("key_u%d.wav"%(n.lane%6),-6.0)
					BURGER:
						sfx("arcade/drop%d.wav"%DROPS[n.item],0.0 if sharp else -2.0)
						sfx("arcade/note_burger.wav",-2.0 if sharp else -7.0,pitch)
				if sharp and pick!=KEYS:
					sfx("shine.wav",-6.0,pow(2.0,(n.pitch-72)/12.0))
			"tail":
				if pick==WAX:
					hush_crush()
					sfx("arcade/crack2.wav")
				else:
					sfx("key_u%d.wav"%(n.lane%6),-5.0)
			"miss":
				hush_crush()
				game.sound.effect("miss",-4.0 if pick==KEYS else 0.0)
			"trap":
				sfx("arcade/quack.wav")
			"extra":
				game.sound.effect("oops")
			"idle":
				if pick==KEYS:
					continue
				if pick==WAX:
					sfx("arcade/squish1.wav",-10.0)

# ---------- 입력 ----------
func release_all() -> void:
	if step==Step.TOY and view().jelly:
		view().jelly.grabs.clear()

func handle(event: InputEvent, id: int, pointer: bool) -> void:
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	if step==Step.HUB:
		game.menu_view.dial_input(event)
		return
	if step not in [Step.PLAY,Step.TOY]:
		return
	var node = view()
	if event is InputEventScreenDrag:
		id = event.index
	if event is InputEventKey:
		if event.echo or step==Step.TOY or judge.watch:
			return
		var lane := -1
		if pick==KEYS:
			lane = HANDS[judge.lanes].find(event.physical_keycode if event.physical_keycode else event.keycode)
		elif event.keycode==KEY_SPACE:
			lane = 0
		if lane>=0:
			strike(game.clock.elapsed(),lane,-10-lane,event.pressed)
		return
	if not (pointer or event is InputEventScreenDrag or event is InputEventMouseMotion):
		return
	var at: Vector2 = node.get_global_transform().affine_inverse()*event.position
	if step==Step.TOY:
		if not pointer:
			node.drag(id,at)
		elif event.pressed and not event.canceled:
			node.press(id,at)
		else:
			node.release(id)
	elif pointer and not judge.watch:
		strike(game.clock.elapsed(),node.lane_at(at) if pick==KEYS else 0,id,event.pressed and not event.canceled,at)

func strike(ms: int, lane: int, id: int, pressed: bool, at := Vector2.INF) -> void:
	var node = view()
	if pick==KEYS:
		if pressed:
			node.down[id] = lane
		elif node.down.has(id):
			var done := judge.release(ms,id)
			if done.is_empty():
				sfx("key_u%d.wav"%(node.down[id]%6),-6.0)
			node.down.erase(id)
			take(done,ms)
			return
	if not pressed:
		take(judge.release(ms,id),ms)
		return
	var events := judge.press(ms,lane,id)
	for event in events:
		if pick==WAX and event.what=="hit" and at.is_finite() and not event.note.smash and node.aim(at).length()<0.95:
			event.note.point = node.aim(at)
	if pick==KEYS and events.any(func(e): return e.what=="idle"):
		sfx("key_d%d.wav"%(lane%6),-6.0)
	take(events,ms)
