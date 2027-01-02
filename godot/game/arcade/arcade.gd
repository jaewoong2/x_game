extends RefCounted

# 오락실. 정규 방송과 따로 도는 짧은 손맛 게임 여덟 편의 홈, 시작, 멈춤, 결과를 맡는다.
# 시계는 clock_controller, 재생은 sound.gd의 플레이어를 그대로 쓰고 판정만 arcade/judge.gd가 한다.
const Palette = preload("res://game/palette.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Goals = preload("res://game/goals.gd")
const Static = preload("res://game/static.gd")
const Records = preload("res://game/records.gd")
const AirButton = preload("res://game/air_button.gd")
const Session = preload("res://game/session.gd")
const CountIn = preload("res://game/ui/count_in.gd")
const Course = preload("res://game/arcade/course.gd")
const RemixOptions = preload("res://game/arcade/remix_options.gd")
const Judge = preload("res://game/arcade/judge.gd")
const Maze = preload("res://game/arcade/maze_judge.gd")
const Claw = preload("res://game/arcade/claw_judge.gd")
const Bird = preload("res://game/arcade/bird_judge.gd")
const Hearts = preload("res://game/arcade/hearts.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const ToyPicker = preload("res://game/arcade/toy_picker.gd")
const Toys = preload("res://game/arcade/toys.gd")
const Burger = preload("res://game/arcade/burger_stage.gd")
const INK := Palette.INK
const PAPER := Palette.PAPER
const RED := Palette.RED
const LIGHT := Palette.LIGHT
const MIST := Palette.MIST
const EDGE := 36.0
const GAP := 0.09     # 키가 눌렸다가 올라오기까지. scripts/arcade_sound.py와 같다.
enum Step { HUB, PLAY, PAUSE, COUNT, RESULT, TOY, DOWN, MIX, OFFER }
enum { WAX, KEYS, BURGER, TOY, MAZE, BIRD, CLAW, REMIX }
const VARIABLE := [WAX,BURGER,MAZE,BIRD,CLAW]
const ACTS := {"wax":WAX,"keys":KEYS,"burger":BURGER,"bird":BIRD,"backrooms":MAZE,"claw":CLAW}
const MIX_NAME := {WAX:"ARCADE_MIX_WAX",KEYS:"ARCADE_MIX_KEYS",BURGER:"ARCADE_MIX_BURGER",BIRD:"ARCADE_MIX_BIRD",MAZE:"ARCADE_MIX_MAZE",CLAW:"ARCADE_CLAW_TITLE_B"}
const MIX_HINT := {WAX:"ARCADE_HINT_WAX",KEYS:"ARCADE_HINT_KEYS",BURGER:"ARCADE_HINT_BURGER",BIRD:"ARCADE_HINT_BIRD",MAZE:"ARCADE_HINT_MAZE",CLAW:"ARCADE_CLAW_HELP"}
const GAMES := [
	{"id":"wax","title":["ARCADE_WAX_TITLE_A","ARCADE_WAX_TITLE_B"],"tip":"ARCADE_WAX_TIP","help":"ARCADE_WAX_HELP","glow":"9d95d8","zoom":0.72,"from":28,"view":"res://game/arcade/wax_stage.gd"},
	{"id":"keys","title":["ARCADE_KEYS_TITLE_A","ARCADE_KEYS_TITLE_B"],"tip":"ARCADE_KEYS_TIP","help":"ARCADE_KEYS_HELP","glow":"e8a24f","zoom":1.0,"from":52,"view":"res://game/arcade/keys_stage.gd"},
	{"id":"burger","title":["ARCADE_BURGER_TITLE_A","ARCADE_BURGER_TITLE_B"],"tip":"ARCADE_BURGER_TIP","help":"ARCADE_BURGER_HELP","glow":"ff9b86","zoom":0.52,"from":32,"view":"res://game/arcade/burger_stage.gd"},
	{"id":"toy","title":["ARCADE_TOY_TITLE_A","ARCADE_TOY_TITLE_B"],"tip":"","help":"","glow":"b9a8f0","zoom":0.8,"from":0,"view":"res://game/arcade/toy_stage.gd"},
	{"id":"backrooms","title":["ARCADE_MAZE_TITLE_A","ARCADE_MAZE_TITLE_B"],"tip":"ARCADE_MAZE_TIP","help":"ARCADE_MAZE_HELP","glow":"efbe58","zoom":1.0,"from":0,"view":"res://game/arcade/maze_stage.gd"},
	{"id":"bird","title":["ARCADE_BIRD_TITLE_A","ARCADE_BIRD_TITLE_B"],"tip":"ARCADE_BIRD_TIP","help":"ARCADE_BIRD_HELP","glow":"7fc4dc","zoom":0.66,"from":52,"view":"res://game/arcade/bird_stage.gd"},
	{"id":"claw","title":["ARCADE_CLAW_TITLE_A","ARCADE_CLAW_TITLE_B"],"tip":"ARCADE_CLAW_TIP","help":"ARCADE_CLAW_HELP","glow":"72c9c0","zoom":1.0,"from":4,"view":"res://game/arcade/claw_stage.gd"},
	{"id":"remix","title":["ARCADE_REMIX_TITLE_A","ARCADE_REMIX_TITLE_B"],"tip":"ARCADE_REMIX_TIP","glow":"e79869","from":0}]
const LEVELS := ["ARCADE_LEVEL_EASY","ARCADE_LEVEL_NORMAL","ARCADE_LEVEL_HARD"]
const SAYS := {"saved":"ARCADE_SAY_SAVED","wrong":"ARCADE_SAY_WRONG","up":"ARCADE_SAY_UP","down":"ARCADE_SAY_DOWN","wall":"ARCADE_SAY_WALL","exact":"ARCADE_SAY_EXACT","fast":"ARCADE_SAY_FAST","slow":"ARCADE_SAY_SLOW","extra":"ARCADE_SAY_EXTRA","late":"ARCADE_SAY_LATE","soon":"ARCADE_SAY_SOON","miss":"ARCADE_SAY_MISS","early":"ARCADE_SAY_EARLY","full":"ARCADE_SAY_FULL","trap":"ARCADE_SAY_TRAP"}
const HANDS := {4:[KEY_D,KEY_F,KEY_J,KEY_K],6:[KEY_S,KEY_D,KEY_F,KEY_J,KEY_K,KEY_L]}
const TELL := 650        # 틀린 이유를 읽을 시간(ms)
const REMIND := 2600     # 세 번 이어 틀리면 누르는 법을 다시 알려 주는 시간
const PREVIEW := 16000   # 메뉴 음악 32박을 한 바퀴로 돈다.
const DROPS := {"P":2,"E":0,"T":0,"O":1,"L":1,"C":0,"A":2,"B":0}

var slips := 0           # 이어서 틀린 수
var remind_at := -99999
var game: BroadcastGame
var mix: RemixOptions
var shelf := Shelf.new()
var layer := Control.new()
var stages := {}
var charts := {}
var course: Course
var remembered := false
var calls := preload("res://game/turn_calls.gd").new()
var cues: Array[Dictionary] = []
var cue_index := 0
var daylight := Color.TRANSPARENT
var streams := {}
var installed := {}   # 검증한 오락실 그림과 음원의 캐시 경로
var step := Step.HUB
var pick := WAX
var active := WAX   # 다이얼과 기록은 pick을 유지하고, 입력과 그림은 지금 무대를 따른다.
var judge: Judge
var paused_judge: Judge
var paused_from := 0
var level: int:
	get: return clampi(int(shelf.setting(level_key(),0 if pick==KEYS else 1)),0,2)
var speed: int:
	get: return clampi(int(shelf.setting("speed",1)),0,2)
var preview_ms := -1
var crush := -1          # 재생 중인 바스락 소리
var count_until := 0
var count_beat := 3
var down_until := 0      # 목숨이 다 된 뒤 결과로 넘어가는 시각
var fell_ms := 0
var from_ms := 0
var served := -1
var news := ""
var fresh_toys: Array[int] = []
var pokes := 0
var next_toy_buzz := 0
var banner_ms := -9999
var return_here := false   # 오락실에서 연 설정을 닫으면 오락실로 돌아온다.

func _init(owner: BroadcastGame) -> void:
	game = owner
	mix = RemixOptions.new(owner)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.clip_contents = true
	layer.visible = false
	layer.tree_exiting.connect(leave)

func chart(index: int) -> Dictionary:
	if charts.is_empty():
		charts = JSON.parse_string(FileAccess.get_file_as_string("res://sound/arcade/charts.json"))
	if index==CLAW and not charts.has("claw"):
		charts.claw = Claw.chart()
	if index==MAZE and not charts.has("backrooms"):
		charts.backrooms = JSON.parse_string(FileAccess.get_file_as_string("res://sound/arcade/backrooms.json"))
		charts.backrooms.base = charts.keys.base
	if index==BIRD and not charts.has("bird"):
		charts.bird = JSON.parse_string(FileAccess.get_file_as_string("res://sound/arcade/bird.json"))
	return charts[GAMES[index].id]

func make_judge(data: Dictionary, watch: bool) -> Judge:
	if pick==BIRD:
		return Bird.new(data,watch)
	if pick==MAZE:
		return Maze.new(data,watch)
	if pick in [CLAW,REMIX]:
		var play := Claw.new(data,watch)
		if pick==REMIX and mix.version==mix.PRO:
			play.use_pro()
		return play
	return Judge.new(data,watch,level if pick==KEYS else -1)

func stream(name: String) -> AudioStream:
	if not streams.has(name):
		var path := "res://sound/%s"%name
		streams[name] = AudioStreamOggVorbis.load_from_file(installed[path]) if installed.has(path) else load(path)
	return streams[name]

func level_key() -> String:
	return "level" if pick==KEYS else GAMES[pick].id+"_level"

func record_key() -> String:
	if pick==REMIX:
		return mix.key()
	if pick in VARIABLE:
		return "%s/%d"%[GAMES[pick].id,level]
	return "keys%d"%level if pick==KEYS else GAMES[pick].id

func course_data() -> Dictionary:
	if pick==REMIX and mix.version==mix.HARD:
		var data := chart(REMIX)
		return data.merged({"notes":data.hard_notes},true)
	return course.data if course else chart(pick)

func prepare_course(watch: bool, reuse: bool) -> void:
	if pick not in VARIABLE:
		course = null
		return
	var key := "courses_%d_%s"%[Course.VERSION,record_key()]
	var recent: Array = shelf.setting(key,[])
	if not reuse or not course:
		course = Course.new(chart(pick),GAMES[pick].id,level,randi(),recent)
		remembered = false
		var h: int = game.slot_hour if game.slot_hour>=0 else Time.get_time_dict_from_system().hour
		if h<6 or h>=21:
			daylight = Color("25286736")
		elif h<11:
			daylight = Color("ffce7026")
		elif h<17:
			daylight = Color("a1edff12")
		else:
			daylight = Color("ff765635")
	if not watch and not remembered:
		recent.push_front(course.choices)
		if recent.size()>Course.HISTORY:
			recent.pop_back()
		shelf.choose(key,recent)
		remembered = true

func full_title(index: int) -> String:
	return tr(GAMES[index].title[0])+" "+tr(GAMES[index].title[1])

func view():
	return stages.get(active)

func on_tv() -> bool:
	return step in [Step.HUB,Step.RESULT,Step.MIX]

func in_menu() -> bool:
	return step==Step.HUB

# ---------- 들어오고 나가기 ----------
func open(index := pick) -> void:
	var switching: bool = game.screen==Session.Mode.ARCADE and step==Step.HUB and index!=pick
	game.encore_speed = 1.0
	game.sound.set_speed(1.0)
	trim_stages(index,active)
	pick = index
	course = null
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

# 다이얼은 현재 칸과 직전 무대만 보관한다. 리믹스의 무대 교대 중에는 비우지 않는다.
func trim_stages(index: int, previous: int) -> void:
	var next := WAX if index==REMIX else index
	for key in stages.keys():
		if key!=next and key!=previous:
			var node: Control = stages[key]
			node.hide()
			node.queue_free()
			stages.erase(key)
	if next not in [WAX,TOY,CLAW] and not stages.has(WAX) and not stages.has(TOY) and not stages.has(CLAW):
		Toys.sheets.clear()
	for path in streams.keys():
		if path.ends_with(".ogg") and (index<0 or path!="arcade/%s.ogg"%GAMES[index].id):
			streams.erase(path)

func leave() -> void:
	if active==-1 and stages.is_empty() and installed.is_empty() and streams.is_empty():
		return
	installed.clear()
	trim_stages(-1,-1)
	streams.clear()
	judge = null
	step = Step.HUB
	active = -1

func act(group: int) -> int:
	return ACTS[judge.games[group]] if pick==REMIX else pick

func stage_on(index: int) -> void:
	if index==REMIX:
		index = WAX
	active = index
	if not stages.has(index):
		var scene = load(GAMES[index].view)
		var made = scene.new(installed) if index in [WAX,TOY,BURGER] else scene.new()
		if index in [WAX,TOY,CLAW]:
			for path in Toys.SHEETS:
				if installed.has(path) and not Toys.sheets.has(path):
					Toys.sheets[path] = load(installed[path])
		stages[index] = made
		layer.add_child(made)
		if index==TOY:
			made.felt.connect(feel)
	for key in stages:
		stages[key].visible = key==index
	view().reduced = game.stage.reduced
	if index in VARIABLE:
		view().daylight = daylight if course else Color.TRANSPARENT
	if index==WAX:
		view().tastes.clear()
		if course:
			view().tastes.assign(course.tastes)
	view().live = false
	view().still = false
	if index==TOY:
		view().size = Vector2(525,360)
		view().choose(int(shelf.setting("toy",Toys.GIFTS[0])))
	elif index==CLAW:
		view().collection = shelf.setting("dolls",[])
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
		Step.MIX: mix.menu()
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
			prepare_course(true,false)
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
		crowns.append(i in [MAZE,BIRD,CLAW,REMIX] and best(i,"crown")>0)
	game.dial.custom(marks,crowns,true)
	game.dial.choose(pick)
	game.menu_view.bands(at.y,2)
	var middle := game.dial.get_rect().get_center().y
	game.hud.name = game.kit.side_words(GAMES[pick].title[0],middle-36,42,INK)
	var subtitle := tr(GAMES[pick].title[1])
	if pick==MAZE and shelf.best(record_key(),"tapes"):
		subtitle += "  ·  %d/3"%shelf.best(record_key(),"tapes")
	if pick==CLAW:
		subtitle += "  ·  %d/5"%shelf.setting("dolls",[]).size()
	game.kit.side_words(subtitle,middle+3,24,INK)
	if pick==TOY:
		game.hud.tip = game.kit.side_words(tr("ARCADE_TOY_COUNT").format({"n":shelf.count(), "total":Toys.LIST.size()}),middle+41,16,Color("7a5a48"))
	elif float(shelf.best(record_key()))<=0:
		game.hud.tip = game.kit.side_words(GAMES[pick].tip,middle+41,16,Color("7a5a48"))
	else:
		game.hud.goals = game.kit.put(Goals.new(Goals.earned(shelf.best(record_key())),bool(shelf.best(record_key(),"crown"))),Rect2(EDGE,middle+23,150,36))
	game.menu_view.header()
	var row: float = at.y+game.marks.tv[1]*k+game.kit.deck_gap()
	if downloads and downloads.pack:
		downloads.buttons(Rect2(EDGE,row,420-2*EDGE,64),row+68,true,KEYS)
		return
	var box := Rect2(EDGE,row,420-2*EDGE,64)
	if pick==TOY:
		game.hud.go = game.kit.button_icon(game.kit.button(tr("ARCADE_TOY_START"),box,start,RED,24),AirButton.Icon.PLAY)
	else:
		game.hud.go = game.tickets.attach(game.kit.button(tr("ARCADE_START"),box,Callable(),RED,24),start,AirButton.Icon.PLAY,mix.label() if pick==REMIX else "")
	var below := box.end.y+8
	game.hud.links = []
	if pick==TOY:
		return
	if pick==REMIX:
		game.hud.links.append(game.kit.menu_link(tr("ARCADE_MIX_MENU"),Rect2(44,below,180,48),mix_menu))
		game.hud.links.append(game.kit.menu_link(tr("UI_AUTO_WATCH"),Rect2(228,below,148,48),begin.bind(true)))
		return
	var caption := tr("ARCADE_LEVEL").format({"level":tr(LEVELS[level])})
	if pick==KEYS:
		caption = tr("ARCADE_CAPTION_SPEED").format({"caption":caption, "n":speed+1})
	var rows := game.menu_view.tools(below,tr("ARCADE_CAPTION_MORE").format({"caption":caption}),tr("ARCADE_MENU"),3 if pick==KEYS else 2)
	var link := game.kit.MenuRow.Kind.LINK
	var difficulty := game.kit.menu_row(rows,link,tr("ARCADE_DIFFICULTY"),tr("ARCADE_DIFFICULTY_NOTE"),next_level)
	difficulty.show_state(tr(LEVELS[level]))
	game.hud.links.append(difficulty)
	if pick==KEYS:
		var rate := game.kit.menu_row(rows,link,tr("ARCADE_SPEED"),tr("ARCADE_SPEED_NOTE"),next_speed)
		rate.show_state(tr("ARCADE_SPEED_STEP").format({"n":int(speed+1)}))
		game.hud.links.append(rate)
	game.hud.links.append(game.kit.menu_row(rows,link,tr("UI_AUTO_WATCH"),tr("ARCADE_WATCH_NOTE"),begin.bind(true)))

func mix_menu() -> void:
	step = Step.MIX
	game.refresh_ui()

func best(index: int, field := "rating") -> float:
	var id: String = GAMES[index].id
	var result := float(shelf.best(id,field))
	if index==REMIX:
		for slot in shelf.data.get_sections():
			if slot.begins_with("remix/"):
				result = maxf(result,float(shelf.best(slot,field)))
	if index==KEYS or index in VARIABLE:
		var prefix := id if index==KEYS else id+"/"
		for i in 3:
			result = maxf(result,float(shelf.best(prefix+str(i),field)))
	return result

func next_level() -> void:
	shelf.choose(level_key(),(level+1)%3)
	if pick in VARIABLE:
		prepare_course(true,false)
		stage_on(pick)
	preview_ms = -1
	refresh_tools()
	preview(game.sound.menu_ms(game.shift))

func next_speed() -> void:
	shelf.choose("speed",(speed+1)%3)
	view().speed = speed
	refresh_tools()

# 조절할 때마다 목록이 닫히면 여러 번 눌러야 하는 설정이 불편하다.
func refresh_tools() -> void:
	var opened := game.hud.has("list")
	game.refresh_ui()
	if opened:
		game.menu_view.show_sheet(game.hud.tools,false)

# 메뉴 음악의 박에 맞춰 게임을 스스로 보여 준다.
func preview(song_ms: int) -> void:
	var node = view()
	if not node:
		return
	if pick==TOY:
		node.beat_ms = 500.0
		node.song_ms = song_ms
		return
	var beat: float = 60000.0/chart(pick).bpm
	var at: float = [4.4,6.6,6.6,0,0.0,1.0,5.2,5.4][pick] if game.stage.reduced else posmod(song_ms,PREVIEW)/500.0
	if pick==REMIX and not game.stage.reduced:
		# 메뉴 음악 32박에 첫 여덟 무대를 네 박씩 보여 준다.
		at = floorf(at/4)*8+fmod(at,4)+2
	var ms := roundi((GAMES[pick].from+at)*beat)
	var reset := preview_ms<0 or ms<preview_ms
	if reset:
		judge = make_judge(course_data(),true)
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
		begin(false,true)

func begin(watch: bool, lesson := false, reuse := false) -> void:
	if game.menu_view.downloads and game.menu_view.downloads.missing_arcade(GAMES[pick].id):
		open(pick)
		return
	if not watch and not game.tickets.spend():
		return
	_play(watch,lesson,reuse)

func go_live() -> void:
	if step in [Step.PLAY,Step.PAUSE] and judge.lesson:
		_play(false,false,true)

func _play(watch: bool, lesson: bool, reuse: bool) -> void:
	game.sound.stop()
	game.encore_speed = mix.rate() if pick==REMIX else 1.0
	prepare_course(watch,reuse or step==Step.HUB)
	step = Step.PLAY
	from_ms = 0
	served = -1
	banner_ms = -9999
	fresh_toys.clear()
	game.screen = Session.Mode.ARCADE
	judge = make_judge(course_data(),watch)
	if lesson:
		judge.practice_until(judge.start+roundi(8*judge.beat) if pick==MAZE else int(judge.groups[0][1]))
	slips = 0
	remind_at = -99999
	setup_stages()
	if pick in [WAX,REMIX]:
		# 아직 없는 말랑이를 앞쪽 볼에 넣는다.
		var order: Array = Toys.ORDER.filter(func(i): return not shelf.has_toy(i))
		# 수집이 끝나도 뒷번호가 볼에서 빠지지 않게 이미 모은 것만 섞는다.
		var owned := Toys.ORDER.filter(shelf.has_toy)
		owned.shuffle()
		order.append_array(owned)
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
	for index in ([BURGER,KEYS,BIRD,MAZE,CLAW,WAX] if pick==REMIX else [pick]):
		stage_on(index)
		view().live = true
		view().setup(judge)
	if pick==REMIX:
		switch_act(from_ms)

func run(ms: int) -> void:
	from_ms = ms
	step = Step.PLAY
	prepare_cues(ms)
	game.clock.run_clock(ms,game.shift)
	game.sound.set_speed(game.encore_speed)
	game.sound.start(ms)
	crush = -1

func play_ui() -> void:
	layout()
	var h := game.board.size.y
	var kit := game.kit
	var dark := active not in [BURGER,BIRD]
	var ink := LIGHT if dark else INK
	var rim := Palette.NIGHT if dark else LIGHT
	if step==Step.PAUSE:
		pause_ui()
		return
	if step==Step.OFFER:
		game.sponsor_view.offer_ui()
		return
	game.hud.pause = kit.air_button(AirButton.Icon.PAUSE,354,pause)
	game.hud.pause.ink = LIGHT if dark else Palette.NIGHT
	var top := active in [KEYS,MAZE,BIRD,CLAW]
	if pick==CLAW:
		game.hud.help = kit.words(GAMES[CLAW].help,h-102,42,21,LIGHT)
	elif pick==MAZE:
		game.hud.help = kit.words(GAMES[MAZE].help,h-240,40,22,ink,30,310)
	elif pick==BIRD:
		game.hud.help = kit.words(GAMES[BIRD].help,h-160,34,22,ink,40,340)
	elif pick==REMIX:
		# 교대 안내는 재료와 떨어지는 키캡 위쪽에 둔다.
		game.hud.help = kit.words("",46,38,21,ink,146,202) if top else kit.words("",12,38,21,ink,106,242)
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
	game.hud.hearts = kit.put(Hearts.new(),Rect2(24,18,Hearts.STEP*4+Hearts.SIDE,Hearts.SIDE))
	game.hud.hearts.reduced = game.stage.reduced
	game.hud.hearts.refresh(judge.lives,-9999,-9999,from_ms)
	game.hud.hearts.visible = not judge.watch and not judge.lesson
	if judge.lesson:
		kit.lesson_controls(tr("ARCADE_PRACTICE"),go_live)
	var stars = game.hud.live_stars
	stars.live = true
	stars.visible = not judge.watch and not judge.lesson
	stars.size.x = stars.wide()
	stars.position.x = 24 if top else 420-EDGE-stars.size.x
	stars.pivot_offset = stars.size/2
	game.hud.track = kit.put(ColorRect.new(),Rect2(0,h-4,420,4))
	game.hud.track.color = Color(ink,0.2)
	game.hud.meter = kit.put(ColorRect.new(),Rect2(0,h-4,0,4))
	game.hud.meter.color = RED
	if judge.watch:
		var tag := kit.words(tr("UI_AUTO_WATCH"),14,32,16,ink,24,90)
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
			var remaining := ceili(left*game.encore_speed/judge.beat)
			if left<=0:
				step = Step.PLAY
				game.refresh_ui()
				run(from_ms)
			elif remaining<count_beat:
				count_beat = remaining
				game.hud.count.text = str(count_beat)
				game.sound.effect("count")
		Step.PLAY:
			update(game.clock.elapsed())
		Step.DOWN:
			if Time.get_ticks_msec()>=down_until:
				fallen()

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

# 이번 판의 채보에서 재생 순서를 한 번 만든다. 되감으면 지난 신호는 버린다.
func prepare_cues(ms: int) -> void:
	cues.clear()
	cue_index = 0
	if game.sound.calls_enabled:
		calls.arcade(judge,ms,pick==MAZE)
	else:
		calls.reset(judge.beat)
	if pick==MAZE:
		return  # 발걸음은 반주에 있다.
	var previous := -9999
	var half := roundi(judge.beat*0.5)
	# 왁뿌볼 단독 곡에서는 기타와 피아노 위로 반복되는 짧은 신호만 낮춘다.
	var tick_db := -4.0 if pick==WAX else 0.0
	for n in judge.notes:
		if n.kind=="trap":
			if pick==BURGER:  # 리믹스의 함정 소리는 반주에 있다.
				add_cue(ms,n.at-roundi(judge.beat),"quack",-7)
			continue
		var gap: int = n.at-previous
		previous = maxi(previous,n.until)
		if act(n.group)==CLAW:
			claw_cues(ms,n)
			continue
		# 키캡은 선율이 박자를 맡는다. 쉰 다음 첫 박만 보강하고 화음은 한 번만 친다.
		if pick==KEYS and gap<900:
			continue
		var flight := act(n.group)==BIRD
		if gap>half and (not flight or gap>=900):
			add_cue(ms,n.at-half,"ready",tick_db)
		if flight:
			add_cue(ms,n.at,"note_keys",-11,pow(2.0,(n.pitch-chart(BIRD).base)/12.0))
		elif n.kind=="hold" and pick!=KEYS:
			add_cue(ms,n.at,"down")
			add_cue(ms,n.until,"up")
		else:
			add_cue(ms,n.at,"tap",tick_db)
	if pick in [CLAW,REMIX]:
		cues.sort_custom(func(a,b): return a.at<b.at)

func claw_cues(ms: int, n: Dictionary) -> void:
	var pitch := pow(2.0,(n.pitch-72)/12.0)
	add_cue(ms,n.at-Claw.CALL,"claw_knock",0,pitch)
	if n.kind=="hold":
		add_cue(ms,n.at-Claw.CALL,"claw_motor")
	if n.at==judge.groups[n.group][0]+Claw.CALL:
		add_cue(ms,n.at-500,"claw_motor",-8 if not calls.events.is_empty() else -3)
	add_cue(ms,n.at,"down" if n.kind=="hold" else "tap",-4)
	if n.kind=="hold":
		add_cue(ms,n.until,"up",-5)
	if n.smash:
		add_cue(ms,judge.groups[n.group][0]+Claw.RESCUE,"tap",-1,1.25,n.group)

func add_cue(ms: int, at: int, name: String, db := 0.0, pitch := 1.0, rescue := -1) -> void:
	if at<ms or at>=judge.end:
		return
	var file := "arcade/%s.wav"%name
	stream(file)  # 재생 전에 캐시에 올린다.
	var cue := {"at":at,"file":file,"db":db,"pitch":pitch}
	if rescue>=0:
		cue.rescue = rescue
	cues.append(cue)

func play_cues(ms: int) -> void:
	var clock_ms := ms+game.clock.lead
	calls.advance(clock_ms,game.sound)
	while cue_index<cues.size() and cues[cue_index].at<=clock_ms:
		var cue := cues[cue_index]
		cue_index += 1
		if cue.has("rescue") and (judge as Claw).rounds[cue.rescue].state!=Claw.State.SLIP:
			continue
		if cue.file=="arcade/ready.wav" and not calls.free_at(clock_ms,100):
			continue
		if clock_ms-cue.at<=judge.window_ms:
			sfx(cue.file,cue.db,cue.pitch)

func update(ms: int) -> void:
	if ms>=judge.end:
		if judge.lesson:
			go_live()
		elif paused_judge:
			pause()
		else:
			finish()
		return
	if pick==REMIX:
		switch_act(ms)
	play_cues(ms)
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
	var was: int = view().tier if active in [KEYS,BURGER,BIRD] else 0
	view().react(events,ms)
	if active in [KEYS,BURGER,BIRD] and view().tier>was:
		var line := "super" if view().tier>1 else "fever"
		if calls.free_at(ms+game.clock.lead,game.voice.voice_ms(line)+80):
			game.sound.cue(line,-3.0)
	for event in events:
		if event.what in ["hit","tail","grab"]:
			slips = 0
		elif event.what in ["miss","extra","trap"]:
			slips += 1
			if slips%3==0:
				remind_at = ms
	if step==Step.PLAY and judge.lives==0:
		fall(ms)
	elif step==Step.PLAY and game.hud.hearts.lives!=judge.lives:
		game.hud.hearts.refresh(judge.lives,judge.hurt_at,judge.healed_at,ms)

# 목숨이 다 되면 음악이 멎고 잠깐 뒤 결과로 간다.
func fall(ms: int) -> void:
	step = Step.DOWN
	fell_ms = ms
	down_until = Time.get_ticks_msec()+Hearts.DOWN_MS
	view().refresh(ms)
	hud(ms)
	game.sound.stop()
	game.sound.effect("oops")
	Hearts.curtain(game)
	game.hud.pause.hide()
	game.hud.help.hide()
	game.hud.judge.hide()

func fallen() -> void:
	if not game.coins.can_offer():
		finish()
		return
	var maze := pick==MAZE
	var i: int = (judge as Maze).room if maze else judge.fell_group
	var n: int = (judge as Maze).rooms.size() if maze else judge.groups.size()
	game.sponsor.ask({"group":judge.fell_group,"close":finish,
		"label":tr("OFFER_ROOM" if maze else "OFFER_PART").format({"i":i+1, "n":n}),
		"tip":tr("OFFER_FROM_HERE" if maze else "OFFER_FROM").format({"n":Hearts.COUNT})})

# 목숨을 모두 채운다. 미로는 서 있던 자리에서, 나머지는 틀린 묶음의 처음부터 잇는다.
func revive(group: int) -> void:
	judge.lives = judge.LIVES
	judge.hurt_at = -9999
	if pick==MAZE:
		from_ms = mini(fell_ms,judge.end-1)
	else:
		rewind_to(judge.groups[group][0])
	resume()

func rewind_to(back: int) -> void:
	judge.rewind(back)
	from_ms = lead_in(back)
	served = judge.group_of(back)-1 if back<judge.ending else judge.groups.size()-1
	if pick==REMIX:
		switch_act(from_ms)
		view().still = false
	view().rewound()
	view().refresh(from_ms)

func hud(ms: int) -> void:
	var h: Dictionary = game.hud
	if (from_ms==0 or pick==MAZE) and h.has("countdown"):
		var first: int = judge.start if pick==CLAW else judge.notes[0].at
		h.countdown.refresh(first-ms,judge.beat,game.stage.reduced)
	h.help.visible = ms<judge.notes[0].at-judge.beat*0.2 and from_ms==0
	var remind := ms>=remind_at and ms-remind_at<REMIND and not judge.watch and ms<judge.ending and pick!=MAZE
	h.help.visible = h.help.visible or remind
	if pick==CLAW:
		h.help.visible = ms<judge.start and from_ms==0
	if pick==REMIX:
		var g := judge.group_of(ms)
		var bounds: Array = judge.groups[g]
		var soon: bool = not judge.lesson and g+1<judge.groups.size() and ms>=bounds[1]-2*judge.beat
		h.help.visible = soon or (remind and mix.version!=mix.PRO) or ms<bounds[0]+(4 if g==0 else 1)*judge.beat-100
		h.help.text = tr("ARCADE_NEXT_MIX").format({"name":tr(MIX_NAME[act(g+1)])}) if soon else tr(MIX_HINT[active])
	h.hearts.refresh(judge.lives,judge.hurt_at,judge.healed_at,ms)
	h.combo.visible = judge.combo>=5 and not judge.watch and ms<judge.ending
	if pick==REMIX and active in [KEYS,BIRD,MAZE,CLAW] and h.help.visible:
		h.combo.hide()
	h.combo.text = str(judge.combo) if active==KEYS else tr("ARCADE_COMBO").format({"n":int(judge.combo)})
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
			h.combo.text = tr("ARCADE_SUPER") if view().tier>1 else tr("ARCADE_FEVER")   # 숫자는 레인 가운데에 크게 찍는다
			h.combo.scale = Vector2.ONE*(0.82+0.08*view().pulse())
		h.combo.modulate = Palette.GOLD if view().tier else Color.WHITE
	h.judge.visible = ms-judge.said_at<(TELL if judge.says in ["late","soon","trap","miss","up","down"] else 420) and not judge.watch and ms<judge.ending
	h.judge.text = tr(SAYS.get(judge.says,""))
	if active==CLAW and judge.says in ["saved","miss"]:
		h.judge.hide() # 구출과 낙하는 집게 위에 크게 표시한다.
	if pick==MAZE and ms<judge.start+judge.beat:
		h.judge.hide()
	# 떼는 때를 재지 않아도 된다는 것을 누르고 있는 동안 알려 준다.
	if not h.judge.visible and not judge.watch and judge.holding():
		h.judge.visible = true
		h.judge.text = tr("ARCADE_HOLD_ON")
	# 위쪽 가운데를 함께 쓰는 키캡에서는 까닭을 읽는 동안 준비 숫자를 비운다.
	if active==KEYS and h.judge.visible and h.has("countdown"):
		h.countdown.hide()
	h.banner.visible = ms-banner_ms<900
	if h.banner.visible:
		h.banner.pivot_offset = h.banner.size/2
		var pop_b := 0.0 if game.stage.reduced else exp(-maxf(0.0,float(ms-banner_ms))/85.0)
		h.banner.scale = Vector2.ONE*(1+0.26*pop_b)
		var deluxe: bool = h.banner.text==tr("BURGER_DELUXE")
		h.banner.add_theme_color_override("font_color",Palette.GOLD if deluxe else RED)
		h.banner.add_theme_color_override("font_outline_color",Color(INK if deluxe else LIGHT,0.92))
	if pick==MAZE and not judge.lesson:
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
		var grade: int = stages[BURGER].grade(g)
		var bad: bool = grade in [Burger.Grade.TRAP,Burger.Grade.BUN]
		sfx("arcade/quack.wav" if bad else "arcade/bite.wav",-2.0)
		if grade==Burger.Grade.DELUXE and not judge.watch:
			sfx("shine.wav",-5.0,1.25)
		if pick==REMIX:
			continue
		game.hud.banner.text = stages[BURGER].verdict(g)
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
		take(judge.advance(judge.end+judge.window_ms),judge.end)
	step = Step.RESULT
	game.sound.stop()
	game.encore_speed = 1.0
	game.sound.set_speed(1.0)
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
	news = tr("ARCADE_BEST") if higher else tr("ARCADE_RECAP").format({"n":judge.longest, "pct":roundi(100.0*judge.exact/judge.total)})
	if pick in [WAX,REMIX]:
		stage_on(WAX)
		var got := prizes()
		for toy in got:
			if shelf.add_toy(toy):
				fresh_toys.append(toy)
		shelf.save()
		picture.toys = got
		if not fresh_toys.is_empty():
			news = tr("ARCADE_NEW_TOYS").format({"n":fresh_toys.size()})
		elif got.is_empty():
			news = tr("ARCADE_NO_TOYS")
	elif pick==CLAW:
		var crane := judge as Claw
		var got := crane.prizes()
		var dolls: Array = shelf.setting("dolls",[])
		view().collection = dolls
		news = tr("CLAW_NEWS_GOT").format({"n":got.size(), "total":dolls.size()})
		if crane.double_catch():
			news = tr("CLAW_NEWS_DOUBLE").format({"total":dolls.size()})
		elif got.is_empty():
			news = tr("CLAW_NEWS_NONE")
	elif pick==BURGER:
		# 가장 높고 반듯한 버거를 결과 그림으로 남긴다.
		var top := -1.0
		var fine := 0
		for g in judge.groups.size():
			var grade: int = view().grade(g)
			fine += int(grade in [Burger.Grade.DELUXE,Burger.Grade.TASTY,Burger.Grade.WOBBLY])
			var tall: float = view().layers(g,judge.end).size()+(20 if grade==Burger.Grade.TRAP else 0)
			if tall>=top:
				top = tall
				picture.group = g
		if not higher:
			news = tr("ARCADE_DELIVERED").format({"total":judge.groups.size(), "n":int(fine)})
	else:
		picture.longest = judge.longest
	if pick==MAZE:
		var maze := judge as Maze
		if maze.together():
			picture.worker = game.kit.reward_art(Catalog.Track.OFFICE,false)
			news = tr("ARCADE_MAZE_SECRET")
		elif maze.escaped:
			news = tr("ARCADE_MAZE_RECAP").format({"n":maze.tapes.size(), "steps":int(maze.steps), "turns":int(maze.turns)})
		else:
			news = tr("ARCADE_MAZE_TIMEOUT").format({"n":int(maze.room+1)})
		picture.glad = maze.escaped
	if fell and fresh_toys.is_empty():
		news = tr("RESULT_FELL")
	if shelf.save_error:
		news = tr("ARCADE_SAVE_FAIL")
	view().live = false
	view().still = true
	view().before = picture
	step = Step.RESULT
	game.Achievements.arcade_result(game.records,GAMES[pick].id,judge)
	game.records.save()
	var fresh := game.photos.evaluate()
	game.refresh_ui()
	game.photos.notify(fresh)
	game.sound.ending("lose" if fell or pick==MAZE and not picture.glad else "perfect" if rating>=100 else "win" if rating>=Records.STICKER else "fine" if rating>=Records.NEXT else "lose")
	if not judge.watch:
		game.tickets.prompt_if_empty(0.55)

func result_ui() -> void:
	var at := game.kit.tv_place()
	game.wall.tone = Color(GAMES[pick].glow)
	layout()
	var kit := game.kit
	var result := game.result_view
	result.tv_header(at,full_title(pick),tr("ARCADE_LINK"),tr("ARCADE_BACK"))
	var level_text := mix.label() if pick==REMIX else tr(LEVELS[level])
	var difficulty := kit.words(level_text,kit.header_y(),50,18,MIST,156,420-156-EDGE)
	difficulty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var middle := result.score_y(at)
	var row := result.action_y(at)
	if judge.watch:
		kit.side_words(tr("ARCADE_DEMO_OVER"),middle-26,42,INK)
		game.hud.news = kit.side_words(tr("ARCADE_TRY_IT"),middle+34,20,INK)
		game.hud.news.size.x = 420-2*EDGE
		game.hud.go = game.tickets.attach(kit.button(tr("ARCADE_PLAY_MYSELF"),Rect2(EDGE,row,420-2*EDGE,64),Callable(),RED,24),begin.bind(false,false,true),AirButton.Icon.PLAY)
		game.hud.watch = result.footer_link(row,0,1,tr("ARCADE_WATCH_AGAIN"),begin.bind(true,false,true))
		return
	var fell := judge.lives==0
	result.rating_score(middle,judge.rating(),judge.crown(),tr("UI_RATING"))
	if fell and fresh_toys.is_empty() and not shelf.save_error:
		game.hud.demo = game.result_view.line_link(tr("ARCADE_FELL_DEMO"),middle+34,begin.bind(true,false,true))
	else:
		game.hud.news = kit.side_words(news,middle+34,20,INK)
		game.hud.news.size.x = 420-2*EDGE
	var again := kit.button(tr("ARCADE_NEW_MAP") if pick in VARIABLE else tr("ARCADE_AGAIN"),Rect2(EDGE,row,420-2*EDGE,64),Callable(),RED,24)
	game.hud.go = game.tickets.attach(again,begin.bind(false))
	var count := 2 if pick in VARIABLE else 1
	if pick in VARIABLE:
		var same := result.footer_link(row,0,count,tr("ARCADE_SAME_MAP"),Callable())
		game.hud.same_map = game.tickets.guard(same,begin.bind(false,false,true))
	if not fresh_toys.is_empty():
		game.hud.toy = result.footer_link(row,count-1,count,tr("ARCADE_TOUCH_TOY"),visit.bind(fresh_toys[0]))
	else:
		game.hud.next_game = result.footer_link(row,count-1,count,tr("ARCADE_NEXT"),open.bind((pick+1)%GAMES.size()))

# ---------- 멈춤 ----------
func lead_in(back: int) -> int:
	if back>judge.start and (pick==CLAW or pick==REMIX and act(judge.group_of(back-1))==CLAW):
		return back
	return maxi(0,roundi(back-judge.beat*2)) if back>judge.start else 0

func show_demo() -> void:
	paused_judge = judge
	paused_from = from_ms
	judge = make_judge(course_data(),true)
	if pick==MAZE:
		# 현재 칸에서 출구로 가는 다음 여덟 박만 보여 준다.
		var maze := judge as Maze
		var here := paused_judge as Maze
		maze.tapes = here.tapes.duplicate()
		if here.passed_at>=0:
			maze.enter(mini(here.room+1,maze.rooms.size()-1))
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
		view().rewound()
		# 길과 판정을 보존한다. 이어서 세 박을 센 다음 같은 지점부터 재생한다.
		from_ms = mini(game.clock.elapsed(),judge.end-1)
	elif step==Step.PLAY:
		step = Step.PAUSE
		var ms := game.clock.elapsed()
		var back: int = judge.groups[judge.group_of(ms)][0]
		if ms>=judge.ending:
			back = judge.ending
		rewind_to(back)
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
	var column := game.kit.card_column(tr("ARCADE_PAUSED"),Callable(),game.hud.sound)
	game.kit.row_text(column,tr("ARCADE_RESUME_MAZE") if pick==MAZE else tr("ARCADE_RESUME_TIP"))
	game.hud.go = game.kit.button_icon(game.kit.row_button(column,tr("ICON_RESUME"),resume,RED,24,64),AirButton.Icon.PLAY)
	if not judge.watch:
		game.hud.demo = game.kit.row_button(column,tr("ARCADE_SHOW_DEMO"),show_demo)
	var row := game.kit.row_pair(column)
	if judge.lesson or judge.watch:
		game.kit.button_icon(game.kit.row_button(row,tr("ARCADE_REAL") if judge.lesson else tr("ICON_RESTART"),go_live if judge.lesson else begin.bind(true,false,true)),AirButton.Icon.RETRY)
	else:
		game.tickets.attach(game.kit.row_button(row,tr("ICON_RESTART"),Callable()),begin.bind(false,false,true))
	game.kit.button_icon(game.kit.row_button(row,tr("ARCADE_BACK"),open),AirButton.Icon.TV)

func resume() -> void:
	# 처음으로 돌아가면 곡 자체의 네 박만 센다.
	if from_ms==0:
		step = Step.PLAY
		game.refresh_ui()
		run(0)
		return
	step = Step.COUNT
	count_beat = 3
	count_until = Time.get_ticks_msec()+roundi(3*judge.beat/game.encore_speed)
	game.refresh_ui()
	game.sound.effect("count")

func back() -> void:
	match step:
		Step.PLAY,Step.COUNT: pause()
		Step.PAUSE: resume()
		Step.OFFER: game.sponsor.decline()
		Step.HUB: game.menu_view.home(game.regular_pick)
		Step.TOY:
			if game.hud.picker.expanded:
				game.hud.picker.expand(false)
			else:
				open()
		_: open()

# ---------- 말랑이 ----------
func visit(index: int) -> void:
	shelf.choose("toy",index)
	pick = TOY
	play_toy()

func play_toy() -> void:
	# 말랑 개봉쇼 결과에서 선물로 건너올 때 말랑이 전용 반주가 아직 없을 수 있다.
	if game.menu_view.downloads and game.menu_view.downloads.missing_arcade(GAMES[TOY].id):
		open(TOY)
		if game.menu_view.downloads.pack:
			game.menu_view.downloads.visit_toy = true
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
	if game.PhotoBook.keep(game.records,"toy"):
		game.records.save()
		game.photos.notify(game.photos.evaluate())

func toy_ui() -> void:
	layout()
	var kit := game.kit
	var toy: Dictionary = Toys.LIST[view().kind]
	game.hud.name = kit.words(toy.name,12,34,26,LIGHT,24,200)
	game.hud.feel = kit.words(toy.feel,42,24,16,MIST,24,200)
	for label in [game.hud.name,game.hud.feel]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	game.hud.close = kit.button(tr("ARCADE_LINK"),Rect2(332,8,72,48),open,Palette.DUSK,16)
	game.hud.close.accessibility_name = tr("ARCADE_BACK")
	game.hud.sound = kit.sound_button(272)
	game.hud.sound.ink = LIGHT
	game.hud.tip = kit.words(poke_line(),view().floor_y()+10,28,17,Palette.NIGHT)
	game.hud.picker = kit.put(ToyPicker.new(),Rect2(Vector2.ZERO,game.board.size))
	game.hud.picker.setup(game,view(),shelf,take_toy)

func poke_line() -> String:
	return tr("ARCADE_TOY_PLAY") if pokes==0 else tr("ARCADE_TOY_POKES").format({"n":int(pokes)})

func take_toy(index: int) -> void:
	if not shelf.has_toy(index):
		if game.hud.picker.expanded:
			game.hud.picker.locked(index)
		else:
			game.hud.tip.text = tr("ARCADE_TOY_HOW")
		return
	shelf.choose("toy",index)
	view().choose(index)
	game.hud.name.text = tr(Toys.LIST[index].name)
	game.hud.feel.text = tr(Toys.LIST[index].feel)
	game.hud.tip.text = poke_line()
	game.hud.picker.select(index)

func feel(what: String, power: float) -> void:
	if step!=Step.TOY:
		return
	var toy: Dictionary = Toys.LIST[view().kind]
	var press := "arcade/toy_%s_press.wav"%toy.sound
	var lift := "arcade/toy_%s_lift.wav"%toy.sound
	var pulse := 0.0
	match what:
		"squish":
			pokes += 1
			if game.PhotoBook.keep(game.records,"squish",game.PhotoBook.stat(game.records,"squish")+1):
				game.records.save()
				if game.PhotoBook.stat(game.records,"squish")==50:
					game.photos.notify(game.photos.evaluate())
			game.hud.tip.text = poke_line()
			# 위쪽을 누르면 높은 음, 아래쪽은 낮은 음. 재질 소리 뒤에 작게 얹는다.
			var scale := [0,2,4,7,9,12]
			var at := clampi(roundi((0.5-power)*5),0,5)
			sfx("arcade/note_toy.wav",-12.0,pow(2.0,(scale[at]+(12 if toy.pitch>6 else 0))/12.0))
			sfx(press,-2.0,0.94+at*0.024)
			pulse = 1.0
		"lift":
			sfx(lift,-8.0,clampf(power,0.9,1.2))
		"stretch":
			sfx("stretch.wav",-13.0,1.0+0.03*toy.pitch)
			sfx(press,-6.0,0.72)
			pulse = 0.55
		"snap":
			sfx(lift,-1.0,clampf(power*0.85,1.12,1.42))
			pulse = 1.25
		"splat":
			sfx("arcade/splat.wav",linear_to_db(power)-10,1.0+0.015*toy.pitch)
			sfx(press,linear_to_db(power)-2,0.83)
			pulse = power
	# 두 손가락이나 연속 충돌이 한 번의 진동을 잘라 먹지 않게 한다.
	var now := Time.get_ticks_msec()
	if pulse>0 and now>=next_toy_buzz and not view().reduced:
		game.effects.buzz(roundi(toy.buzz*pulse),minf(toy.strength*pulse,1.0))
		next_toy_buzz = now+70

# ---------- 소리 ----------
func sfx(name: String, db := 0.0, pitch := 1.0, from := 0.0) -> int:
	var fx := game.sound.fx
	if not fx.playing:
		fx.play()
	game.sound.last = name
	return fx.get_stream_playback().play_stream(stream(name),from,db,maxf(0.1,pitch*game.encore_speed))

func hush_crush() -> void:
	if crush>=0 and game.sound.fx.playing:
		game.sound.fx.get_stream_playback().stop_stream(crush)
	crush = -1

func hear(events: Array[Dictionary]) -> void:
	for event in events:
		var n: Dictionary = event.note
		var instrument := act(n.group) if n.has("group") else active
		match event.what:
			"prize","slip","lost":
				sfx("arcade/claw_%s.wav"%("fall" if event.what=="lost" else event.what))
			"hit":
				var sharp: bool = event.why=="exact"
				var pitch := pow(2.0,(n.pitch-chart(instrument).base)/12.0)
				match instrument:
					CLAW:
						sfx("arcade/claw_catch.wav",0 if sharp else -3,pitch)
						if n.kind=="hold":
							sfx("arcade/claw_motor.wav")
					MAZE:
						sfx("arcade/note_keys.wav",-5.0 if sharp else -9.0,pitch)
						sfx("arcade/thock_d%d.wav"%n.lane,-5.0)
						if n.pitch==74:
							sfx("shine.wav",-5.0)
						elif n.item=="tape":
							sfx("blip.wav",-5.0,1.25)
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
					BIRD:
						sfx("arcade/flap.wav",-3.0,1.15 if n.lane==Bird.UP else 0.85)
						sfx("arcade/note_keys.wav",-3.0 if sharp else -7.0,pitch)
					BURGER:
						sfx("arcade/drop%d.wav"%DROPS[n.item],0.0 if sharp else -2.0)
						sfx("arcade/note_burger.wav",-2.0 if sharp else -7.0,pitch)
				if sharp and instrument not in [KEYS,MAZE,BIRD,CLAW]:
					sfx("shine.wav",-6.0,pow(2.0,(n.pitch-72)/12.0))
			"tail":
				if instrument==CLAW:
					sfx("arcade/claw_catch.wav",-3,1.5)
				elif instrument==WAX:
					hush_crush()
					sfx("arcade/crack2.wav")
					sfx("pop.wav",-4.0)
				else:
					sfx("arcade/thock_u%d.wav"%(n.lane%6),0.0,1.0,GAP)
			"miss":
				hush_crush()
				if instrument!=CLAW:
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
		game.hud.picker.cancel()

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
		elif active==CLAW and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
			lane = int(event.keycode in [KEY_RIGHT,KEY_D])
		elif active==BIRD:
			lane = [KEY_UP,KEY_DOWN].find(event.keycode)
			if lane<0:
				lane = [KEY_W,KEY_S].find(event.physical_keycode if event.physical_keycode else event.keycode)
		elif event.keycode==KEY_SPACE:
			lane = 0
		if lane>=0:
			strike(ms,lane,-10-lane,event.pressed)
		return
	if not (pointer or event is InputEventScreenDrag or event is InputEventMouseMotion):
		return
	var at: Vector2 = node.get_global_transform().affine_inverse()*event.position
	if step==Step.TOY:
		if game.hud.picker.handle(event,id,pointer,at):
			return
		if not pointer:
			node.drag(id,at)
		elif event.pressed and not event.canceled:
			node.press(id,at)
		else:
			node.release(id)
	elif not pointer and active==WAX:
		node.drag(id,node.aim(at))
	elif pointer and not judge.watch:
		strike(ms,node.lane_at(at) if active in [KEYS,MAZE,BIRD,CLAW] else 0,id,event.pressed and not event.canceled,at)

func strike(ms: int, lane: int, id: int, pressed: bool, at := Vector2.INF) -> void:
	var node = view()
	if active==MAZE and (not pressed or lane<0):
		if pressed:
			node.stroke(ms, -1, false)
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
	if active in [BIRD,CLAW]:
		node.tapped(lane,ms)
	var events := judge.press(ms,lane,id)
	if active != WAX:
		var hit := events.any(func(e): return e.what in ["hit", "grab", "prize", "trap"])
		node.stroke(ms, lane, hit)
	for event in events:
		if active==WAX and event.what=="hit" and at.is_finite() and not event.note.smash and node.aim(at).length()<0.95:
			event.note.point = node.aim(at)
	if active==KEYS and events.any(func(e): return e.what=="idle"):
		sfx("arcade/thock_d%d.wav"%(lane%6),-3.0)
	take(events,ms)
	if active==WAX:
		node.grip(id,node.aim(at) if at.is_finite() else Vector2.ZERO,ms)
