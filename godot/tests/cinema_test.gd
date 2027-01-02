extends SceneTree

const Judge = preload("res://game/cinema/judge.gd")
const Records = preload("res://game/records.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const Goals = preload("res://game/goals.gd")
const POINT := Vector2(214,620)
var game: BroadcastGame
var failed := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()
	create_timer(40).timeout.connect(func(): quit(2))

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",what)

func strike(j: Judge, n: Dictionary, late := 0) -> void:
	var ms := int(n.at)+late
	j.press(ms,1,POINT)
	if n.kind=="H":
		j.advance(int(n.end)+170)
	elif n.kind in Judge.AXES:
		j.move(ms+75,1,POINT+Judge.AXES[n.kind]*45)
	j.release(ms+90,1,POINT)

func chart_test(name_: String, data: Dictionary) -> void:
	var j := Judge.new(data,false)
	var kinds := {}
	var max_gap := 0
	var prev := -1
	for n in j.notes:
		if prev>=0:
			var gap := int(n.at)-prev
			max_gap = maxi(gap,max_gap)
			check(gap>=250,name_+" 손을 다시 놓을 간격")
		prev = int(n.end)
		kinds[n.kind] = true
		strike(j,n)
	check(kinds.size()==5 and j.index==40 and j.hits==40 and j.crown() and j.rating()==100,name_+" 전 타 정확")
	check(max_gap>=1000 and max_gap<=1500 and j.end>prev,name_+" 쉼과 결말")
	var music: AudioStream = load("res://sound/cinema/"+name_+".ogg")
	check(absf(music.get_length()*1000-j.end)<2,name_+" 음원 길이")
	j = Judge.new(data,false)
	j.advance(j.end)
	check(j.index==40 and j.hits==0 and j.rating()==0,name_+" 무입력")
	j = Judge.new(data,false)
	for i in j.notes.size():
		var n: Dictionary = j.notes[i]
		var start := j.pause(int(n.at)-20)
		if name_=="lines":
			check(j.phrases.size()==16 and not j.phrases.any(func(span): return start>span[0] and start<span[1]),"구절 중간 재생 방지")
		for done in j.notes.slice(0,i):
			if done.at>=start:
				strike(j,done)
		check(j.index==i and j.combo==i and j.extras==0,name_+" 되감은 박자 %d"%i)
		strike(j,n)
	check(j.crown(),name_+" 되감기 뒤 왕관 유지")
	j = Judge.new(data,false)
	for i in j.notes.size():
		var n: Dictionary = j.notes[i]
		var pair: bool = i+1<j.notes.size() and j.notes[i+1].at-n.at<300
		if pair:
			check(n.kind=="P" and j.notes[i+1].kind=="P","반 박은 탭끼리")
		strike(j,n,130 if pair else 0)
	check(j.hits==40 and j.extras==0,name_+" 늦은 연타가 뒷동작을 먹지 않음")

func gestures(charts: Dictionary) -> void:
	for action in Judge.AXES:
		var data: Dictionary = charts.roll.duplicate(true)
		data.notes = data.notes.filter(func(n): return n.kind==action)
		var j := Judge.new(data,false)
		var at := int(j.current().at)
		var v: Vector2 = Judge.AXES[action]*50
		j.press(at-320,1,POINT)
		j.move(at-50,1,POINT+Vector2(2,2))
		j.move(at,2,POINT+v)
		check(j.index==0 and j.finger==Judge.FREE,action+" 다른 손 무시")
		j.move(at,1,POINT+v)
		check(j.exact==1 and j.extras==0,action+" 미리 누르고 정박에 밀기")
		for reason in ["wrong","short","cancel","timeout","end"]:
			j = Judge.new(data,false)
			j.press(at,1,POINT)
			j.press(at,2,POINT)
			j.release(at,2,POINT+v)
			check(j.index==0 and j.finger==1,"두 번째 손으로 완료 불가")
			match reason:
				"wrong": j.move(at+40,1,POINT-v)
				"short": j.release(at+40,1,POINT+v*.4)
				"cancel": j.release(at+40,1,POINT+v,true)
				"timeout": j.advance(int(j.current().end)+Judge.WINDOW+1)
				"end": j.release(at+40,1,POINT+v)
			check(j.index==1 and j.hits==int(reason=="end") and j.finger==Judge.FREE,action+reason)
	var h := Judge.new(charts.prize,false)
	var first := h.current()
	h.press(int(first.at),1,POINT)
	h.release(int(first.at)+90,1,POINT)
	check(h.hits==0 and h.message=="ARCADE_SAY_EARLY","짧은 탭으로 꾹 불가")
	strike(h,h.current())
	check(h.hits==1 and h.combo==1,"틀린 뒤 복귀")
	h = Judge.new(charts.prize,false)
	h.press(int(first.at),1,POINT)
	h.release(int(first.end)-180,1,POINT)
	check(h.exact==1,"조금 일찍 놓아도 성공")
	h = Judge.new(charts.lines,false)
	strike(h,h.current())
	h.press(int(h.current().at)-270,1,POINT)
	check(h.extras==1 and h.combo==0,"빈 박 감점")

func seek(ms: int) -> void:
	game.start_ms = ms
	game.start_us = Time.get_ticks_usec()+100000

func touch(ms: int, down: bool, pos: Vector2) -> void:
	seek(ms)
	var event := InputEventScreenTouch.new()
	event.index = 4
	event.position = game.board.get_global_transform()*pos
	event.pressed = down
	game._input(event)

func play_touch(n: Dictionary) -> void:
	var at := int(n.at)
	var pos := POINT
	touch(at,true,pos)
	if n.kind in Judge.AXES:
		var move := InputEventScreenDrag.new()
		move.index = 4
		pos += Judge.AXES[n.kind]*38
		move.position = game.board.get_global_transform()*pos
		seek(at+80)
		game._input(move)
	touch(int(n.end) if n.kind=="H" else at+90,false,pos)

func sound_test() -> void:
	var c := game.cinema
	var sound := game.sound
	var theme: AudioStreamOggVorbis = load(c.PATH+"lobby.ogg")
	check(theme.loop and sound.music.stream==theme and sound.music.playing and not sound.lobby.playing,"영화관 전용 반주 반복")
	var loop_playback := sound.music.get_stream_playback()
	c.open(2)
	check(sound.music.get_stream_playback()==loop_playback,"다이얼을 돌려도 처음으로 돌아가지 않음")
	c.open(0)
	check(tr("CINE_FILMS").split("|",false).size()==8,"여덟 장면 제목")
	for line in c.Stage.LINES:
		check(tr(line).split("|",false).size()==5,"대사 다섯 조각 "+line)
	sound.calls_enabled = false
	c.begin(true)
	check(c.dialogue and sound.cue_fx.playing and sound.music.playing,"차례 소리를 꺼도 영화 대사는 유지")
	c.pause()
	sound.calls_enabled = true
	c.begin(true)
	check(c.dialogue and absf(c.dialogue.get_length()-sound.music.stream.get_length())<.002,"대사와 반주 길이 일치")
	check(sound.cue_fx.playing and sound.cue_fx.bus==&"Voice","명대사 음성 경로")
	seek(13500)
	c.tick()
	c.pause()
	check(not sound.cue_fx.playing and not sound.music.playing and c.paused_at>0,"되감기 때 대사와 반주 함께 중지")
	c.resume()
	check(sound.cue_fx.playing and sound.music.playing and game.start_ms==c.paused_at,"같은 시각에서 이어하기")
	c.pause()
	c.open()
	check(not c.dialogue and c.samples.is_empty() and not sound.cue_fx.playing,"목록 복귀 시 음성 해제")

func desktop_controls() -> void:
	var c := game.cinema
	c.open(1)
	c.begin(false)
	var j := c.judge
	var at := int(j.current().at)
	seek(at)
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	button.position = game.board.get_global_transform()*POINT
	button.device = InputEvent.DEVICE_ID_EMULATION
	game._input(button)
	check(j.finger==Judge.FREE,"터치에서 생긴 마우스 중복 제외")
	button.device = 0
	game._input(button)
	var motion := InputEventMouseMotion.new()
	motion.position = game.board.get_global_transform()*(POINT+Vector2.UP*52)
	seek(at+75)
	game._input(motion)
	button.pressed = false
	button.position = motion.position
	game._input(button)
	check(j.exact==1,"마우스 드래그")
	for n in j.notes.slice(1):
		var key := InputEventKey.new()
		key.keycode = {"L":KEY_LEFT,"U":KEY_UP,"R":KEY_RIGHT}.get(n.kind,KEY_SPACE)
		seek(int(n.at))
		key.pressed = true
		game._input(key)
		key.echo = true
		game._input(key)
		seek(int(n.end))
		key.echo = false
		key.pressed = false
		game._input(key)
	check(j.crown() and j.hits==40,"스페이스와 방향키, 꾹, 키 반복 무시")
	c.pause()
	c.open()
	game.tickets.grant(1)

func run() -> void:
	var path := "user://cinema-test-%d"%OS.get_process_id()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(path)
	game.records.data.set_value("0","rating",72)
	game.motion_file = path+".motion"
	game.arcade.shelf = Shelf.new(path+".arcade")
	game.arcade.shelf.data.set_value("wax","rating",81)
	game.sponsor.path = path+".ads"
	root.add_child(game)
	game.set_process(false)
	game.stage.reduced = true
	game.home(0)
	game.hud.bands[3].pressed.emit()
	var c := game.cinema
	check(game.mode=="cinema" and game.dial.slots==4 and not game.dial.star,"영화관 진입")
	for name_ in c.FILMS:
		chart_test(name_,c.charts[name_])
	sound_test()
	gestures(c.charts)
	desktop_controls()
	for score in [49.9,50,69.9,70,89.9,90,100]:
		check(Goals.earned(score)==int(score>=50)+int(score>=70)+int(score>=90),"별 경계")
	game.settings()
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(game.sound.music.stream==load(c.PATH+"lobby.ogg") and game.sound.music.playing,"설정 앱 전환 후 영화관 음악 유지")
	game.go_back()
	check(game.mode=="cinema" and c.in_menu(),"설정에서 영화관 복귀")
	game.album(-1)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	game.go_back()
	check(game.sound.music.stream==load(c.PATH+"lobby.ogg") and game.sound.music.playing,"앨범 앱 전환 후 영화관 음악 유지")
	check(game.mode=="cinema" and c.in_menu(),"앨범에서 영화관 복귀")
	for i in 4:
		game.hud.schedule.pressed.emit()
		game.hud.lineup[i].pressed.emit()
		check(c.pick==i and game.dial.value==i,"상영작 바로 선택")
		game.hud.watch.pressed.emit()
		check(c.samples.size()==5 and not c.samples.values().has(null),"손대기·톡·밀기·꾹·실패 "+c.FILMS[i])
		check(game.sound.cue_fx.playing==(i==0),"명대사만 음성 사용")
		var at := int(c.judge.current().at)
		game.lead = 120
		seek(at-119)
		game.tick()
		check(c.judge.index==0 and (c.demo_note==1 or c.last_contact==0),"소리만 앞당김")
		if i==1:
			seek(at+99)
			game.tick()
			check(c.judge.index==1,"시범 밀기 100ms 안에 성공")
		seek(c.judge.end)
		game.tick()
		check(c.step==c.Step.RESULT and game.tickets.left()==5-i and game.arcade.shelf.best(c.key(i))==0,"시범 무료·기록 제외")
		var start: Button = game.hud.go
		start.pressed.emit()
		start.pressed.emit()
		check(c.step==c.Step.PLAY and not c.judge.watch and game.tickets.left()==4-i,"직접 시작 한 장")
		if i in [1,3]:
			touch(at,true,POINT)
			seek(at+50)
			game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
			check(c.step==c.Step.PAUSE and c.judge.finger==Judge.FREE and c.judge.index==0,"앱 전환 중 홀드와 드래그 해제")
			game.go_back()
			check(c.step==c.Step.PLAY and game.tickets.left()==4-i,"무료 이어하기")
		for n in c.judge.notes:
			play_touch(n)
		seek(c.judge.end)
		game.tick()
		check(c.step==c.Step.RESULT and c.judge.rating()==100 and c.judge.crown(),"터치 완주 "+c.FILMS[i])
		var saved := Shelf.new(path+".arcade")
		check(saved.best(c.key(i))==100 and saved.best(c.key(i),"combo")==40 and saved.best(c.key(i),"crown")==1,"별·왕관 재실행")
		check(saved.best("wax")==81 and game.records.best(0)==72,"이전 기록 보존")
		if i<3:
			game.hud.next_game.pressed.emit()
	game.sponsor.shop()
	game.sponsor.close_shop()
	check(game.mode=="cinema" and c.step==c.Step.RESULT,"상점에서 결과 복귀")
	game.hud.go.pressed.emit()
	check(game.tickets.left()==0 and c.step==c.Step.PLAY,"마지막 한 장 재도전")
	seek(c.judge.end)
	game.tick()
	check(game.arcade.shelf.best(c.key(3))==100,"낮은 점수로 최고 기록 유지")
	c.begin(false)
	check(c.step==c.Step.RESULT and game.tickets.left()==0,"0장 직접 플레이 제한")
	c.begin(true)
	check(c.step==c.Step.PLAY and c.judge.watch,"0장 자동 보기")
	game.go_back()
	c.open()
	game.go_back()
	check(game.mode=="home","정규 복귀")
	game.sound.stop()
	game.queue_free()
	await create_timer(.8).timeout
	for ext in ["",".motion",".arcade",".ads"]:
		if FileAccess.file_exists(path+ext):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ext))
	print("영화관 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(int(failed>0))
