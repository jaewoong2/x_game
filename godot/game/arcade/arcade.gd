extends RefCounted

# 오락실. 정규 방송과 따로 도는 짧은 손맛 게임 여섯 편의 홈, 시작, 멈춤, 결과를 맡는다.
# 시계는 clock_controller, 재생은 sound.gd의 플레이어를 그대로 쓰고 판정만 arcade/judge.gd가 한다.
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Goals = preload("res://game/goals.gd")
const Static = preload("res://game/static.gd")
const Records = preload("res://game/records.gd")
const AirButton = preload("res://game/air_button.gd")
const Session = preload("res://game/session.gd")
const CountIn = preload("res://game/ui/count_in.gd")
const Judge = preload("res://game/arcade/judge.gd")
const Maze = preload("res://game/arcade/maze_judge.gd")
const Hearts = preload("res://game/arcade/hearts.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const Toys = preload("res://game/arcade/toys.gd")
const INK := Palette.INK
const PAPER := Palette.PAPER
const RED := Palette.RED
const LIGHT := Palette.LIGHT
const MIST := Palette.MIST
const EDGE := 36.0
const GAP := 0.09     # 키가 눌렸다가 올라오기까지. scripts/arcade_sound.py와 같다.
enum Step { HUB, PLAY, PAUSE, COUNT, RESULT, TOY, DOWN }
enum { WAX, KEYS, BURGER, TOY, MAZE, REMIX }
const ACTS := {"wax":WAX,"keys":KEYS,"burger":BURGER}
const MIX_HINT := ["원이 겹칠 때 톡!","노란 선에서 톡!","빵 위에서 톡! 함정은 패스"]
const GAMES := [
	{"id":"wax","title":["왁뿌볼","뿌시기!"],"tip":"박자에 맞춰 왁스를 깨요","help":"줄어드는 원이 겹칠 때 톡!","glow":"9d95d8","zoom":0.72,"from":28,"view":"res://game/arcade/wax_stage.gd"},
	{"id":"keys","title":["키캡","콘서트"],"tip":"키캡 여러 개로 연주해요","help":"노란 줄에 닿을 때 그 키캡을 톡!","glow":"e8a24f","zoom":0.8,"from":52,"view":"res://game/arcade/keys_stage.gd"},
	{"id":"burger","title":["버거","박자 맞춰 쌓기"],"tip":"빵 위에 올 때 떨어뜨려요","help":"빵 위에 왔을 때 톡! 이상한 건 보내요","glow":"ff9b86","zoom":0.52,"from":32,"view":"res://game/arcade/burger_stage.gd"},
	{"id":"toy","title":["말랑이","조물조물"],"tip":"","help":"","glow":"b9a8f0","zoom":0.8,"from":0,"view":"res://game/arcade/toy_stage.gd"},
	{"id":"backrooms","title":["백룸","미로 탈출"],"tip":"박자에 맞춰 초록 문까지","help":"한 박에 한 동작!","glow":"efbe58","zoom":1.0,"from":4,"view":"res://game/arcade/maze_stage.gd"},
	{"id":"remix","title":["오락실","리믹스"],"tip":"왁뿌볼 · 키캡 · 버거","glow":"e79869","from":0}]
const LEVELS := ["쉬움","보통","어려움"]
const SAYS := {"wall":"벽이에요!","exact":"딱 맞아요!","fast":"살짝 빨라요","slow":"살짝 늦어요","extra":"엇!","miss":"놓쳤어요","early":"조금만 더 꾹!","full":"꾹 성공!","trap":"그건 아니에요!"}
const HANDS := {4:[KEY_D,KEY_F,KEY_J,KEY_K],6:[KEY_S,KEY_D,KEY_F,KEY_J,KEY_K,KEY_L]}
const PREVIEW := 16000   # 메뉴 음악 32박을 한 바퀴로 돈다.
const DROPS := {"P":2,"E":0,"T":0,"O":1,"L":1,"C":0,"A":2,"B":0}

var game: BroadcastGame
var shelf := Shelf.new()
var layer := Control.new()
var stages := {}
var charts := {}
var streams := {}
var installed := {}   # 검증한 오락실 그림과 음원의 캐시 경로
var step := Step.HUB
var pick := WAX
var active := WAX   # 다이얼과 기록은 pick을 유지하고, 입력과 그림은 지금 무대를 따른다.
var judge: Judge
var paused_judge: Judge
var paused_from := 0
var level: int:
	get: return clampi(int(shelf.setting("level",0)),0,2)
var speed: int:
	get: return clampi(int(shelf.setting("speed",1)),0,2)
var preview_ms := -1
var crush := -1          # 재생 중인 바스락 소리
var count_until := 0
var count_beat := 3
var down_until := 0      # 목숨이 다 된 뒤 결과로 넘어가는 시각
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
	if index==MAZE and not charts.has("backrooms"):
		charts.backrooms = JSON.parse_string(FileAccess.get_file_as_string("res://sound/arcade/backrooms.json"))
		charts.backrooms.base = charts.keys.base
	return charts[GAMES[index].id]

func make_judge(data: Dictionary, watch: bool) -> Judge:
	return Maze.new(data,watch) if pick==MAZE else Judge.new(data,watch,level if pick==KEYS else -1)

func stream(name: String) -> AudioStream:
	if not streams.has(name):
		var path := "res://sound/%s"%name
		streams[name] = AudioStreamOggVorbis.load_from_file(installed[path]) if installed.has(path) else load(path)
	return streams[name]

func record_key() -> String:
	return "keys%d"%level if pick==KEYS else GAMES[pick].id

func view():
	return stages.get(active)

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
	if game.menu_view.downloads:
		game.menu_view.downloads.leave()
	active = -1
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
	installed.clear()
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

func act(group: int) -> int:
	return ACTS[judge.games[group]] if pick==REMIX else pick

func stage_on(index: int) -> void:
	if index==REMIX:
		index = WAX
	active = index
	if not stages.has(index):
		var scene = load(GAMES[index].view)
		var made = scene.new(installed) if index in [WAX,TOY,BURGER] else scene.new()
		if index in [WAX,TOY]:
			for path in Toys.SHEETS:
				if installed.has(path) and not Toys.sheets.has(path):
					Toys.sheets[path] = load(installed[path])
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
		var k: float = screen.size.x/420*float(GAMES[active].zoom)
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
	var downloads = game.menu_view.downloads
	if not view():       # 설정이나 앨범에 다녀오면 그림을 다시 읽는다.
		if downloads and not downloads.pack:
			downloads.select_arcade(GAMES[pick].id)
		if not downloads or not downloads.pack:
			stage_on(pick)
		preview_ms = -1
	var at := game.kit.tv_place()
	game.wall.tone = Color(GAMES[pick].glow)
	if downloads and downloads.pack:
		layer.hide()
		downloads.screen(true)
	else:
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
		crowns.append(i in [MAZE,REMIX] and bool(shelf.best(GAMES[i].id,"crown")))
	game.dial.custom(marks,crowns,true)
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
	if downloads and downloads.pack:
		downloads.buttons(Rect2(EDGE,row,420-2*EDGE,64),row+68,true,KEYS)
		return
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
	var at: float = [4.4,6.6,6.6,0,3.0,5.4][pick] if game.stage.reduced else posmod(song_ms,PREVIEW)/500.0
	var ms := roundi((GAMES[pick].from+at)*beat)
	var reset := preview_ms<0 or ms<preview_ms
	if reset:
		judge = make_judge(data,true)
		judge.advance(ms)
	var target := act(judge.group_of(ms))
	if active!=target:
		stage_on(target)
		layout()
		node = view()
		reset = true
	if reset:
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
	if game.menu_view.downloads and game.menu_view.downloads.missing_arcade(GAMES[pick].id):
		open(pick)
		return
	game.sound.stop()
	game.encore.encore_speed = 1.0
	step = Step.PLAY
	from_ms = 0
	served = -1
	banner_ms = -9999
	fresh_toys.clear()
	game.screen = Session.Mode.ARCADE
	judge = make_judge(chart(pick),watch)
	setup_stages()
	if pick in [WAX,REMIX]:
		# 아직 없는 말랑이를 앞쪽 볼에 넣는다.
		var order: Array = Toys.ORDER.filter(func(i): return not shelf.has_toy(i))
		order.append_array(Toys.ORDER.filter(shelf.has_toy))
		var balls := 0
		view().toys.resize(judge.groups.size())
		for g in judge.groups.size():
			if act(g)==WAX:
				view().toys[g] = order[balls]
				balls += 1
	game.sound.music.stream = stream("arcade/%s.ogg"%GAMES[pick].id)
	game.refresh_ui()
	run(0)
	if not game.stage.reduced:
		game.ui.move_child(game.kit.put(preload("res://game/studio.gd").new(true),Rect2(Vector2.ZERO,game.board.size)),0)

# 리믹스에서 교대할 무대도 지금 판의 판정표를 공유한다.
func setup_stages() -> void:
	for index in ([BURGER,KEYS,WAX] if pick==REMIX else [pick]):
		stage_on(index)
		view().live = true
		view().setup(judge)
	if pick==REMIX:
		switch_act(from_ms)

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
	var dark := active!=BURGER
	var ink := LIGHT if dark else INK
	var rim := Palette.NIGHT if dark else LIGHT
	if step==Step.PAUSE:
		pause_ui()
		return
	game.hud.pause = kit.air_button(AirButton.Icon.PAUSE,354,pause)
	game.hud.pause.ink = LIGHT if dark else Palette.NIGHT
	var top := active in [KEYS,MAZE]
	if pick==MAZE:
		game.hud.help = kit.words(GAMES[MAZE].help,h-240,40,22,ink,30,310)
	elif pick==REMIX:
		# 교대 안내는 재료와 떨어지는 키캡 위쪽에 둔다.
		game.hud.help = kit.words("",46,38,21,ink,146,202) if active==KEYS else kit.words("",12,38,21,ink,106,242)
	else:
		game.hud.help = kit.words(GAMES[active].help,h*0.17 if active==KEYS else h*0.235 if active==WAX else h*0.36,40,22,ink)
	game.hud.combo = kit.words("",44 if top else h-104,40 if top else 60,36 if top else 38,ink,150 if top else 28,200 if top else 130)
	game.hud.judge = kit.words("",10 if top else h-98,36 if top else 44,22,ink,150 if top else 112,200 if top else 196)
	game.hud.banner = kit.words("",10,46,30,RED,130,220)
	for label in [game.hud.help,game.hud.combo,game.hud.judge,game.hud.banner]:
		label.add_theme_color_override("font_outline_color",Color(rim if label!=game.hud.banner else LIGHT,0.9))
		label.add_theme_constant_override("outline_size",8)
	if not top:
		game.hud.combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	game.hud.live_stars = kit.put(Goals.new(0 if judge.watch else Goals.earned(judge.rating()),false),Rect2(0,50 if top else h-52,10,32))
	game.hud.hearts = kit.put(Hearts.new(),Rect2(24,18 if top else h-49,Hearts.STEP*4+Hearts.SIDE,Hearts.SIDE))
	game.hud.hearts.reduced = game.stage.reduced
	game.hud.hearts.visible = not judge.watch
	var stars = game.hud.live_stars
	stars.live = true
	stars.visible = not judge.watch
	stars.size.x = stars.wide()
	stars.position.x = 24 if top else 420-EDGE-stars.size.x
	stars.pivot_offset = stars.size/2
	game.hud.track = kit.put(ColorRect.new(),Rect2(0,h-4,420,4))
	game.hud.track.color = Color(ink,0.2)
	game.hud.meter = kit.put(ColorRect.new(),Rect2(0,h-4,0,4))
	game.hud.meter.color = RED
	if judge.watch:
		var tag := kit.words("자동 보기",14,32,16,ink,24,90)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if step==Step.PLAY:
		# 레일과 볼을 비우고 조작 안내와도 겹치지 않게 한다.
		var rect := Rect2(134,0,200,92) if top else Rect2(110,h*0.13-60,200,120)
		game.hud.countdown = kit.put(CountIn.new(),rect)
		game.hud.countdown.hide()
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
		Step.DOWN:
			if Time.get_ticks_msec()>=down_until:
				finish()

func switch_act(ms: int) -> void:
	var target := act(judge.group_of(ms))
	if active==target:
		return
	hush_crush()
	stage_on(target)
	view().live = true
	banner_ms = -9999
	if step==Step.PLAY:
		view().rewound()
		game.refresh_ui()

func update(ms: int) -> void:
	if ms>=judge.end:
		if paused_judge:
			pause()
		else:
			finish()
		return
	if pick==REMIX:
		switch_act(ms)
	take(judge.advance(mini(ms+game.clock.lead,judge.end-1) if judge.watch else ms),ms)
	if step==Step.DOWN:
		return
	view().refresh(ms)
	if pick==REMIX and active==WAX and ms>=judge.ending and not view().still:
		# 마지막 두 마디 뒤에 이번 판에서 꺼낸 말랑이를 모아 보여 준다.
		view().before = {"toys":prizes()}
		view().still = true
	if pick in [BURGER,REMIX] and not paused_judge:
		serve(ms)
	hud(ms)

func take(events: Array[Dictionary], ms: int) -> void:
	hear(events)
	var was: int = view().tier if active in [KEYS,BURGER] else 0
	view().react(events,ms)
	if active in [KEYS,BURGER] and view().tier>was:
		game.sound.cue("super" if view().tier>1 else "fever",-3.0)
	if step==Step.PLAY and judge.lives==0:
		fall(ms)

# 목숨이 다 되면 음악이 멎고 잠깐 뒤 결과로 간다.
func fall(ms: int) -> void:
	step = Step.DOWN
	down_until = Time.get_ticks_msec()+Hearts.DOWN_MS
	view().refresh(ms)
	hud(ms)
	game.sound.stop()
	game.sound.effect("oops")
	Hearts.curtain(game)
	game.hud.pause.hide()
	game.hud.help.hide()
	game.hud.judge.hide()

func hud(ms: int) -> void:
	var h: Dictionary = game.hud
	if (from_ms==0 or pick==MAZE) and h.has("countdown"):
		var first: int = judge.notes[0].at
		h.countdown.refresh(first-ms,judge.beat,game.stage.reduced)
	h.help.visible = ms<judge.notes[0].at-judge.beat*0.2 and from_ms==0
	if pick==REMIX:
		var g := judge.group_of(ms)
		var bounds: Array = judge.groups[g]
		var soon: bool = g+1<judge.groups.size() and ms>=bounds[1]-2*judge.beat
		h.help.visible = soon or ms<bounds[0]+(4 if g==0 else 2)*judge.beat-100
		h.help.text = "다음은 "+GAMES[act(g+1)].title[0]+"!" if soon else MIX_HINT[active]
	h.hearts.refresh(judge.lives,judge.hurt_at,judge.healed_at,ms)
	h.combo.visible = judge.combo>=5 and not judge.watch and ms<judge.ending
	if pick==REMIX and active==KEYS and h.help.visible:
		h.combo.hide()
	h.combo.text = str(judge.combo) if active==KEYS else "%d콤보"%judge.combo
	if active==BURGER:
		h.combo.add_theme_font_size_override("font_size",26)
		view().counting = h.combo.visible
		h.combo.pivot_offset = Vector2(36,h.combo.size.y/2)
		h.combo.scale = Vector2.ONE*(1+0.16*view().pop())
		if view().tier>1:
			h.combo.add_theme_color_override("font_color",Palette.GOLD)
			h.combo.add_theme_color_override("font_outline_color",Color(INK,0.92))
		elif view().tier==1:
			h.combo.add_theme_color_override("font_color",RED)
			h.combo.add_theme_color_override("font_outline_color",Color(LIGHT,0.92))
		else:
			h.combo.add_theme_color_override("font_color",INK)
			h.combo.add_theme_color_override("font_outline_color",Color(LIGHT,0.9))
	elif active!=KEYS:
		h.combo.add_theme_font_size_override("font_size",26)
	else:
		# 맞힐 때마다 숫자가 튀고 피버에서는 금색이 된다.
		view().counting = h.combo.visible
		h.combo.pivot_offset = h.combo.size/2
		h.combo.scale = Vector2.ONE*(1+0.2*view().pop())
		if view().tier:
			h.combo.text = "슈퍼 피버" if view().tier>1 else "피버"   # 숫자는 레인 가운데에 크게 찍는다
			h.combo.scale = Vector2.ONE*(0.82+0.08*view().pulse())
		h.combo.modulate = Palette.GOLD if view().tier else Color.WHITE
	h.judge.visible = ms-judge.said_at<420 and not judge.watch and ms<judge.ending
	h.judge.text = SAYS.get(judge.says,"")
	if pick==MAZE and ms<judge.start+judge.beat:
		h.judge.hide()
	# 떼는 때를 재지 않아도 된다는 것을 누르고 있는 동안 알려 준다.
	if not h.judge.visible and not judge.watch and judge.holding():
		h.judge.visible = true
		h.judge.text = "끝까지 꾹~"
	h.banner.visible = ms-banner_ms<900
	if h.banner.visible:
		h.banner.pivot_offset = h.banner.size/2
		var pop_b := 0.0 if game.stage.reduced else exp(-maxf(0.0,float(ms-banner_ms))/85.0)
		h.banner.scale = Vector2.ONE*(1+0.26*pop_b)
		var deluxe: bool = h.banner.text=="명품 버거!"
		h.banner.add_theme_color_override("font_color",Palette.GOLD if deluxe else RED)
		h.banner.add_theme_color_override("font_outline_color",Color(INK if deluxe else LIGHT,0.92))
	if pick==MAZE:
		h.meter.size.x = 420*judge.rating()/100.0
	else:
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
		if act(g)!=BURGER:
			continue
		var said: String = stages[BURGER].verdict(g)
		var bad := "?!" in said or "빵만" in said
		sfx("arcade/quack.wav" if bad else "arcade/bite.wav",-2.0)
		if said=="명품 버거!" and not judge.watch:
			sfx("shine.wav",-5.0,1.25)
		if pick==REMIX:
			continue
		game.hud.banner.text = said
		banner_ms = ms

func prizes() -> Array:
	var got := []
	for g in judge.groups.size():
		if act(g)==WAX and judge.clean(g):
			got.append(stages[WAX].toys[g])
	return got

func finish() -> void:
	var fell := judge.lives==0 and not judge.watch
	if not fell:
		take(judge.advance(judge.end+Judge.WINDOW),judge.end)
	step = Step.RESULT
	game.sound.stop()
	if judge.watch:
		# 정규 방송의 자동 보기처럼 끝을 알리고 직접 하기로 잇는다. 기록은 남기지 않는다.
		stage_on(pick)
		preview_ms = -1
		preview(0)
		game.refresh_ui()
		return
	var rating := judge.rating()
	var higher := shelf.record(record_key(),judge)
	var picture := {"glad":rating>=Records.NEXT}
	news = "최고 기록이에요!" if higher else "최대 %d콤보 · 딱 맞춤 %d%%"%[judge.longest,roundi(100.0*judge.exact/judge.total)]
	if pick in [WAX,REMIX]:
		stage_on(WAX)
		var got := prizes()
		for toy in got:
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
	if pick==MAZE:
		var maze := judge as Maze
		news = "탈출 성공!  ·  %d걸음  ·  %d회전"%[maze.steps,maze.turns] if maze.escaped else "시간 끝!  ·  지하 %d층까지 왔어요"%(maze.room+1)
		picture.glad = maze.escaped
	if fell and fresh_toys.is_empty():
		news = "목숨이 다 됐어요. 조금 더!"
	if shelf.save_error:
		news = "기록을 저장하지 못했어요"
	view().live = false
	view().still = true
	view().before = picture
	step = Step.RESULT
	game.refresh_ui()
	game.sound.ending("lose" if fell or pick==MAZE and not picture.glad else "perfect" if rating>=100 else "win" if rating>=Records.STICKER else "fine" if rating>=Records.NEXT else "lose")

func result_ui() -> void:
	var at := game.kit.tv_place()
	game.wall.tone = Color(GAMES[pick].glow)
	layout()
	var kit := game.kit
	kit.tv_body(at)
	var title: String = " ".join(GAMES[pick].title)
	kit.side_words(title+(" · "+LEVELS[level] if pick==KEYS else ""),31,18,MIST).size.x = 330
	var middle: float = at.y+(game.marks.dial[1]-20)*420.0/game.marks.tv[0]+10
	var row: float = at.y+game.marks.tv[1]*420.0/game.marks.tv[0]+24
	if judge.watch:
		kit.side_words("시범 끝!",middle-26,42,INK)
		game.hud.news = kit.side_words("이번엔 직접 해 볼까요?",middle+34,20,INK)
		game.hud.news.size.x = 420-2*EDGE
		game.hud.go = kit.button_icon(kit.button("직접 하기",Rect2(EDGE,row,420-2*EDGE,64),begin.bind(false),RED,24),AirButton.Icon.PLAY)
		pair_links([["다시 보기",begin.bind(true)],["오락실",open]],row)
		return
	var figure := str(floori(judge.rating()))
	game.hud.score = kit.side_words(figure,middle-26,64,INK)
	kit.side_words("%",middle-14,30,INK).position.x = EDGE+Palette.FONT.get_string_size(figure,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x+4
	game.hud.stars = kit.put(Goals.new(Goals.earned(judge.rating()),judge.crown()),Rect2(0,middle-46,10,43))
	game.hud.stars.size.x = game.hud.stars.wide()
	game.hud.stars.position.x = 420-EDGE-game.hud.stars.size.x
	game.hud.news = kit.side_words(news,middle+34,20,INK)
	game.hud.news.size.x = 420-2*EDGE
	game.hud.go = kit.button_icon(kit.button("한 번 더!",Rect2(EDGE,row,420-2*EDGE,64),begin.bind(false),RED,24),AirButton.Icon.RETRY)
	var links := [["다음 게임",open.bind((pick+1)%GAMES.size())],["오락실",open]]
	if not fresh_toys.is_empty():
		links[0] = ["말랑이 만지기",visit.bind(fresh_toys[0])]
	pair_links(links,row)

func pair_links(links: Array, row: float) -> void:
	for i in 2:
		game.kit.small_link(links[i][0],Rect2(210+(i-0.5)*140-54,row+68,108,48),links[i][1])

# ---------- 멈춤 ----------
func lead_in(back: int) -> int:
	return maxi(0,roundi(back-judge.beat*2)) if back>judge.start else 0

func show_demo() -> void:
	paused_judge = judge
	paused_from = from_ms
	judge = make_judge(chart(pick),true)
	if pick==MAZE:
		# 현재 칸에서 출구로 가는 다음 여덟 박만 보여 준다.
		var maze := judge as Maze
		var here := paused_judge as Maze
		if here.passed_at>=0:
			maze.enter(mini(here.room+1,Maze.ROOMS.size()-1))
		else:
			maze.enter(here.room)
			maze.cell = here.cell
			maze.facing = here.facing
			maze.trail = here.trail.duplicate()
			maze.closest = here.closest
		from_ms = 0
		judge.end = judge.start+roundi(8*judge.beat)
	else:
		# 이어 하기의 두 박 여유 때문에 from_ms는 앞 구간에 걸칠 수 있다.
		var group := mini(served+1,judge.groups.size()-1)
		var back := int(judge.groups[group][0])
		from_ms = lead_in(back)
		judge.rewind(back)
		judge.end = mini(judge.ending,judge.groups[group][1])
	setup_stages()
	view().refresh(from_ms)
	run(from_ms)
	game.refresh_ui()

func pause() -> void:
	if paused_judge:
		game.sound.stop()
		step = Step.PAUSE
		judge = paused_judge
		paused_judge = null
		from_ms = paused_from
		setup_stages()
		view().refresh(from_ms)
		game.refresh_ui()
		return
	if step==Step.TOY:
		release_all()
		game.sound.music.stream_paused = true
		return
	if step not in [Step.PLAY,Step.COUNT]:
		return
	if step==Step.PLAY and pick==MAZE:
		# 길과 판정을 보존한다. 이어서 세 박을 센 다음 같은 지점부터 재생한다.
		from_ms = mini(game.clock.elapsed(),judge.end-1)
	elif step==Step.PLAY:
		step = Step.PAUSE
		var ms := game.clock.elapsed()
		var back: int = judge.groups[judge.group_of(ms)][0]
		if ms>=judge.ending:
			back = judge.ending
		judge.rewind(back)
		from_ms = lead_in(back)
		served = judge.group_of(back)-1 if back<judge.ending else judge.groups.size()-1
		if pick==REMIX:
			switch_act(from_ms)
			view().still = false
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
	# 정규 방송의 일시정지 카드와 같은 모양이다.
	game.hud.sound = game.kit.sound_button(334)
	game.hud.sound.ink = INK
	var column := game.kit.card_column("잠깐 쉴까요?",Callable(),game.hud.sound)
	game.kit.row_text(column,"멈춘 칸에서 이어져요" if pick==MAZE else "멈춘 자리 조금 앞에서 이어져요")
	game.hud.go = game.kit.button_icon(game.kit.row_button(column,"계속하기",resume,RED,24,64),AirButton.Icon.PLAY)
	if not judge.watch:
		game.hud.demo = game.kit.row_button(column,"시범 보기",show_demo)
	var row := game.kit.row_pair(column)
	game.kit.button_icon(game.kit.row_button(row,"처음부터",begin.bind(judge.watch)),AirButton.Icon.RETRY)
	game.kit.button_icon(game.kit.row_button(row,"오락실로",open),AirButton.Icon.TV)

func resume() -> void:
	# 처음으로 돌아가면 곡 자체의 네 박만 센다.
	if from_ms==0:
		step = Step.PLAY
		game.refresh_ui()
		run(0)
		return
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
	# 왁뿌볼 결과에서 선물로 건너올 때 말랑이 전용 반주가 아직 없을 수 있다.
	if game.menu_view.downloads and game.menu_view.downloads.missing_arcade(GAMES[TOY].id):
		open(TOY)
		if game.menu_view.downloads.pack:
			return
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
func sfx(name: String, db := 0.0, pitch := 1.0, from := 0.0) -> int:
	var fx := game.sound.fx
	if not fx.playing:
		fx.play()
	game.sound.last = name
	return fx.get_stream_playback().play_stream(stream(name),from,db,maxf(0.1,pitch))

func hush_crush() -> void:
	if crush>=0 and game.sound.fx.playing:
		game.sound.fx.get_stream_playback().stop_stream(crush)
	crush = -1

func hear(events: Array[Dictionary]) -> void:
	for event in events:
		var n: Dictionary = event.note
		var instrument := act(n.group) if n.has("group") else active
		match event.what:
			"hit":
				var sharp: bool = event.why=="exact"
				var pitch := pow(2.0,(n.pitch-chart(instrument).base)/12.0)
				match instrument:
					MAZE:
						sfx("arcade/note_keys.wav",-5.0 if sharp else -9.0,pitch)
						sfx("arcade/thock_d%d.wav"%n.lane,-5.0)
						if n.pitch==74:
							sfx("shine.wav",-5.0)
					WAX:
						sfx("arcade/smash.wav" if n.smash else "arcade/crack%d.wav"%(n.at/7%4),0.0 if sharp else -3.0)
						sfx("arcade/note_wax.wav",-1.0 if sharp else -6.0,pitch)
						if n.smash:
							sfx("pop.wav",-2.0)
						if n.kind=="hold":
							hush_crush()
							crush = sfx("arcade/crush.wav",-2.0)
					KEYS:
						sfx("arcade/thock_d%d.wav"%(n.lane%6))
						if n.sound=="":
							sfx("arcade/note_keys.wav",-6.0 if sharp else -10.0,pitch)
						if judge.watch and n.kind!="hold":
							sfx("arcade/thock_u%d.wav"%(n.lane%6))
					BURGER:
						sfx("arcade/drop%d.wav"%DROPS[n.item],0.0 if sharp else -2.0)
						sfx("arcade/note_burger.wav",-2.0 if sharp else -7.0,pitch)
				if sharp and instrument not in [KEYS,MAZE]:
					sfx("shine.wav",-6.0,pow(2.0,(n.pitch-72)/12.0))
			"tail":
				if instrument==WAX:
					hush_crush()
					sfx("arcade/crack2.wav")
					sfx("pop.wav",-4.0)
				else:
					sfx("arcade/thock_u%d.wav"%(n.lane%6),0.0,1.0,GAP)
			"miss":
				hush_crush()
				game.sound.effect("miss",-4.0 if instrument==KEYS else 0.0)
			"grab":
				if instrument==WAX:
					hush_crush()
					crush = sfx("arcade/crush.wav",-2.0)
				else:
					sfx("arcade/thock_d%d.wav"%(n.lane%6),-3.0)
			"trap":
				sfx("arcade/quack.wav")
			"extra":
				game.sound.effect("oops")
			"idle":
				if instrument==KEYS:
					continue
				if instrument==WAX:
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
	var ms := game.clock.elapsed() if step==Step.PLAY else 0
	if pick==REMIX:
		switch_act(ms)
	var node = view()
	if event is InputEventScreenDrag:
		id = event.index
	if event is InputEventKey:
		if event.echo or step==Step.TOY or judge.watch:
			return
		var lane := -1
		if active==KEYS:
			lane = HANDS[judge.lanes].find(event.physical_keycode if event.physical_keycode else event.keycode)
		elif active==MAZE:
			lane = [KEY_UP,KEY_LEFT,KEY_RIGHT].find(event.keycode)
			if lane<0:
				lane = [KEY_W,KEY_A,KEY_D].find(event.physical_keycode if event.physical_keycode else event.keycode)
		elif event.keycode==KEY_SPACE:
			lane = 0
		if lane>=0:
			strike(ms,lane,-10-lane,event.pressed)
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
	elif not pointer and active==WAX:
		node.drag(id,node.aim(at))
	elif pointer and not judge.watch:
		strike(ms,node.lane_at(at) if active in [KEYS,MAZE] else 0,id,event.pressed and not event.canceled,at)

func strike(ms: int, lane: int, id: int, pressed: bool, at := Vector2.INF) -> void:
	var node = view()
	if active==MAZE and (not pressed or lane<0):
		return
	if active==KEYS:
		if pressed:
			node.down[id] = lane
		elif node.down.has(id):
			var done := judge.release(ms,id)
			if done.is_empty():
				sfx("arcade/thock_u%d.wav"%(node.down[id]%6),0.0,1.0,GAP)
			node.down.erase(id)
			take(done,ms)
			return
	if not pressed:
		take(judge.release(ms,id),ms)
		if active==WAX:
			node.let_go(id,ms)
		return
	var events := judge.press(ms,lane,id)
	for event in events:
		if active==WAX and event.what=="hit" and at.is_finite() and not event.note.smash and node.aim(at).length()<0.95:
			event.note.point = node.aim(at)
	if active==KEYS and events.any(func(e): return e.what=="idle"):
		sfx("arcade/thock_d%d.wav"%(lane%6),-3.0)
	take(events,ms)
	if active==WAX:
		node.grip(id,node.aim(at) if at.is_finite() else Vector2.ZERO,ms)
