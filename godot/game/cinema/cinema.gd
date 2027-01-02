extends RefCounted

const Judge = preload("res://game/cinema/judge.gd")
const Stage = preload("res://game/cinema/stage.gd")
const Goals = preload("res://game/goals.gd")
const Palette = preload("res://game/palette.gd")
const Air = preload("res://game/air_button.gd")
const Mode = preload("res://game/session.gd").Mode
const FILMS := ["lines","roll","slate","prize"]
const TITLES := Stage.TITLE
const TIPS := ["CINE_LINES_TIP","CINE_ROLL_TIP","CINE_SLATE_TIP","CINE_PRIZE_TIP"]
const PATH := "res://sound/cinema/"
const KEYS := {KEY_LEFT:Vector2.LEFT,KEY_UP:Vector2.UP,KEY_RIGHT:Vector2.RIGHT}
enum Step { HUB, PLAY, PAUSE, RESULT }

var game: BroadcastGame
var pick := 0
var step := Step.HUB
var return_here := false
var judge: Judge
var charts := {}
var paused_at := 0
var news := ""
var samples := {}
var dialogue: AudioStream
var last_sound := -9999
var last_contact := -1
var demo_note := 0

func _init(owner: BroadcastGame) -> void:
	game = owner

func in_menu() -> bool:
	return step==Step.HUB

func on_tv() -> bool:
	return step in [Step.HUB,Step.RESULT]

func key(i: int) -> String:
	return "cinema/"+FILMS[i]

func open(index := pick) -> void:
	var switch := game.screen==Mode.CINEMA and in_menu() and index!=pick
	if charts.is_empty():
		charts = JSON.parse_string(FileAccess.get_file_as_string(PATH+"charts.json"))
	pick = index
	step = Step.HUB
	judge = null
	samples.clear()
	dialogue = null
	game.encore_speed = 1.0
	game.sound.set_speed(1.0)
	game.stage.release_art()
	game.effects.clear()
	game.screen = Mode.CINEMA
	game.refresh_ui()
	game.menu_view.menu_music()
	if switch:
		game.sound.effect("dial")
		game.menu_view.snow()

func lobby() -> void:
	var sound := game.sound
	var theme: AudioStream = load(PATH+"lobby.ogg")
	if sound.music.playing and sound.music.stream==theme:
		return
	sound.stop()
	sound.at_park = false
	sound.music.stream = theme
	sound.music.play()

func ui() -> void:
	var kit := game.kit
	var view := Stage.new()
	view.film = pick
	view.reduced = game.stage.reduced
	view.round_data = judge
	view.preview = on_tv()
	view.clip_contents = true
	view.texture = load("res://art/cinema_roles.png" if pick==0 else "res://art/cinema.png")
	game.hud.cinema = view
	if on_tv():
		var at := kit.tv_place()
		game.wall.tone = Palette.GOLD
		kit.put(view,game.hud.screen)
		if in_menu():
			hub(at)
		else:
			result(at)
		return
	kit.put(view,Rect2(Vector2.ZERO,game.board.size))
	view.ms = paused_at if step==Step.PAUSE else game.elapsed()
	if step==Step.PAUSE:
		pause_ui()
	else:
		game.hud.pause = kit.air_button(Air.Icon.PAUSE,354,pause)
		game.hud.pause.ink = Palette.LIGHT
		game.hud.sound = kit.sound_button(8)

func hub(at: Vector2) -> void:
	var kit := game.kit
	var shelf := game.arcade.shelf
	kit.tv_body(at)
	var scale: float = 420.0/game.marks.tv[0]
	var d: Array = game.marks.dial
	game.dial.position = at+(Vector2(d[0],d[1]-20)-Vector2.ONE*d[2])*scale
	game.dial.size = Vector2.ONE*2*d[2]*scale
	game.dial.still = game.stage.reduced
	var marks: Array[Color] = []
	var crowns: Array[bool] = []
	for i in FILMS.size():
		marks.append(Palette.GOLD if shelf.best(key(i))>=game.Records.ENDING else Color(Palette.INK,0.65))
		crowns.append(bool(shelf.best(key(i),"crown")))
	game.dial.custom(marks,crowns)
	game.dial.choose(pick)
	game.menu_view.bands(at.y,3)
	game.menu_view.header()
	var middle := game.dial.get_rect().get_center().y
	var best := float(shelf.best(key(pick)))
	kit.side_words("%02d / 04    ·    %d BPM"%[pick+1,charts[FILMS[pick]].bpm],middle-42,16,Palette.INK)
	game.hud.name = kit.side_words(TITLES[pick],middle-6,34,Palette.INK)
	if best>0:
		kit.put(Goals.new(Goals.earned(best),crowns[pick]),Rect2(36,middle+19,126,35))
		kit.words("%d%%"%floori(best),middle+18,36,18,Palette.INK,162,56)
	else:
		game.hud.tip = kit.side_words(TIPS[pick],middle+35,17,Palette.INK)
	var row := game.result_view.action_y(at)
	var start := kit.button(tr("CINE_START"),Rect2(36,row,348,64),Callable(),Palette.RED,24)
	game.hud.go = game.tickets.attach(start,begin.bind(false),Air.Icon.PLAY)
	game.hud.watch = game.result_view.footer_link(row,0,2,tr("UI_AUTO_WATCH"),begin.bind(true))
	game.hud.list_films = game.result_view.footer_link(row,1,2,tr("CINE_LIST"),game.menu_view.lineup.bind(3))

func begin(watch: bool) -> void:
	if game.screen!=Mode.CINEMA or step==Step.PLAY:
		return
	var track: AudioStream = load(PATH+FILMS[pick]+".ogg")
	var chart: Dictionary = charts[FILMS[pick]]
	if not track or absf(track.get_length()*1000-chart.end)>2:
		return
	var bank := {"miss":load(PATH+"miss.wav")}
	for suffix in ["","_touch","_drag","_hold"]:
		bank[suffix] = load(PATH+FILMS[pick]+suffix+".wav")
	if bank.values().has(null):
		return
	var voice: AudioStream
	if pick==0:
		voice = load(PATH+"dialogue.ogg")
		if not voice or absf(voice.get_length()*1000-chart.end)>2:
			return
	if not watch and not game.tickets.spend():
		return
	game.sound.stop()
	samples = bank
	dialogue = voice
	game.sound.music.stream = track
	judge = Judge.new(chart,watch)
	paused_at = 0
	resume()

func resume() -> void:
	step = Step.PLAY
	last_sound = -9999
	last_contact = -1
	demo_note = judge.index
	game.refresh_ui()
	game.run_clock(paused_at,game.shift)
	game.sound.start(paused_at)
	if dialogue:
		var player := game.sound.cue_fx
		player.play()
		player.get_stream_playback().play_stream(dialogue,paused_at/1000.0)

func tick() -> void:
	var view: Stage = game.hud.cinema
	if in_menu():
		if not view.reduced:
			view.ms = roundi(game.sound.music.get_playback_position()*1000)-game.shift
			view.queue_redraw()
	elif step==Step.PLAY:
		var ms := game.elapsed()
		if judge.watch:
			demo_sound(ms+game.clock.lead)
		judge.advance(ms)
		react(ms)
		if ms>=judge.end:
			finish()

# Schedule only the audio ahead of output latency. Poses and notes stay on the audible beat.
func demo_sound(until: int) -> void:
	while demo_note<judge.notes.size():
		var n: Dictionary = judge.notes[demo_note]
		if until<int(n.at):
			return
		if n.kind!="P" and last_contact!=demo_note:
			last_contact = demo_note
			play_fx(samples["_touch"],-11.0)
		if until<judge.demo_end(n):
			return
		play_hit(demo_note)
		demo_note += 1

func play_hit(i: int) -> void:
	var kind: String = judge.notes[i].kind
	var variant := "_drag" if kind in Judge.AXES else "_hold" if kind=="H" else ""
	var pitch: float = {"L":.88,"R":1.12,"U":1.0}.get(kind,1.0)
	var accent := i%5==4
	play_fx(samples[variant],(-7.0 if pick==0 else -5.0)+(1.5 if accent else 0.0),pitch)

func play_fx(stream: AudioStream, db: float, pitch := 1.0) -> void:
	var fx := game.sound.fx
	if fx.playing:
		fx.get_stream_playback().play_stream(stream,0,db,pitch)

func react(ms: int) -> void:
	var view: Stage = game.hud.cinema
	view.ms = ms
	view.queue_redraw()
	if judge.watch:
		return
	if last_contact!=judge.contact:
		last_contact = judge.contact
		play_fx(samples["_touch"],-11.0)
	if last_sound==judge.last_ms:
		return
	last_sound = judge.last_ms
	if judge.success:
		play_hit(judge.last_index)
	else:
		play_fx(samples.miss,-9.0)

func handle(event: InputEvent, id: int, pointer: bool) -> void:
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	if in_menu():
		game.menu_view.dial_input(event)
		return
	if step!=Step.PLAY or judge.watch:
		return
	var ms := game.elapsed()
	if event is InputEventKey:
		if event.echo or (event.keycode!=KEY_SPACE and not KEYS.has(event.keycode)):
			return
		id = -10-int(event.keycode)
		if event.pressed:
			judge.press(ms,id,Vector2.ZERO)
			if KEYS.has(event.keycode):
				judge.move(ms,id,KEYS[event.keycode]*Judge.DISTANCE)
		else:
			judge.release(ms,id,Vector2.ZERO)
		game.get_viewport().set_input_as_handled()
	elif pointer or event is InputEventScreenDrag or event is InputEventMouseMotion:
		var at: Vector2 = game.board.get_global_transform().affine_inverse()*event.position
		if not pointer:
			judge.move(ms,event.index if event is InputEventScreenDrag else id,at)
		elif event.pressed and not event.canceled:
			judge.press(ms,id,at)
		else:
			judge.release(ms,id,at,event.canceled)
	else:
		return
	react(ms)

func pause() -> void:
	if step!=Step.PLAY:
		return
	paused_at = judge.pause(game.elapsed())
	step = Step.PAUSE
	game.sound.stop()
	game.refresh_ui()

func pause_ui() -> void:
	var kit := game.kit
	var shade := kit.put(ColorRect.new(),Rect2(Vector2.ZERO,game.board.size)) as ColorRect
	shade.color = Color("191b2ea8")
	game.hud.sound = kit.sound_button(334)
	game.hud.sound.ink = Palette.INK
	var column := kit.card_column(tr("ARCADE_PAUSED"),Callable(),game.hud.sound)
	kit.row_text(column,tr("ARCADE_RESUME_TIP"))
	game.hud.go = kit.button_icon(kit.row_button(column,tr("ICON_RESUME"),resume,Palette.RED,24,64),Air.Icon.PLAY)
	var row := kit.row_pair(column)
	if judge.watch:
		kit.row_button(row,tr("ICON_RESTART"),begin.bind(true))
	else:
		game.tickets.attach(kit.row_button(row,tr("ICON_RESTART"),Callable()),begin.bind(false))
	kit.row_button(row,tr("MENU_BAND_CINEMA"),open)

func back() -> void:
	match step:
		Step.HUB: game.home(game.regular_pick)
		Step.RESULT: open()
		Step.PAUSE: resume()
		Step.PLAY: pause()

func finish() -> void:
	if step!=Step.PLAY:
		return
	step = Step.RESULT
	game.sound.stop()
	game.sound.music.stream = null
	samples.clear()
	dialogue = null
	if not judge.watch:
		var shelf := game.arcade.shelf
		var higher := shelf.record(key(pick),judge)
		news = tr("ARCADE_BEST") if higher else tr("ARCADE_RECAP").format({"n":judge.longest,"pct":roundi(100.0*judge.exact/judge.notes.size())})
		if shelf.save_error:
			news = tr("ARCADE_SAVE_FAIL")
		game.sound.ending("perfect" if judge.crown() else "win" if judge.rating()>=70 else "fine" if judge.rating()>=50 else "lose")
	game.refresh_ui()
	if not judge.watch:
		game.tickets.prompt_if_empty()

func result(at: Vector2) -> void:
	var rv := game.result_view
	var kit := game.kit
	rv.tv_header(at,tr(TITLES[pick]),tr("MENU_BAND_CINEMA"))
	var middle := rv.score_y(at)
	var row := rv.action_y(at)
	if judge.watch:
		kit.side_words(tr("ARCADE_DEMO_OVER"),middle-26,42,Palette.INK)
	else:
		rv.rating_score(middle,judge.rating(),judge.crown(),tr("UI_RATING"))
		kit.words("%d / %d"%[judge.hits,judge.notes.size()],kit.header_y(),50,20,Palette.MIST,265,118)
	game.hud.news = kit.words(tr("ARCADE_TRY_IT") if judge.watch else news,middle+16,36,19,Palette.INK,36,348)
	var start := kit.button(tr("ARCADE_PLAY_MYSELF" if judge.watch else "UI_AGAIN"),Rect2(36,row,348,64),Callable(),Palette.RED,24)
	game.hud.go = game.tickets.attach(start,begin.bind(false),Air.Icon.PLAY if judge.watch else Air.Icon.RETRY)
	game.hud.watch = rv.footer_link(row,0,2,tr("UI_AUTO_WATCH"),begin.bind(true))
	game.hud.next_game = rv.footer_link(row,1,2,tr("CINE_NEXT"),open.bind((pick+1)%FILMS.size()))
