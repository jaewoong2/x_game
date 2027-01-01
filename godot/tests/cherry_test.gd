extends SceneTree

const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
const Cherry = Round.Cherry
const REST := Vector3(0,9.8,0)
const BUMP := Vector3(7,9.8,0)
const BASE := Vector2(210,610)
var game: BroadcastGame
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",label)

func touch(ms: int, phase: String, delta := Vector2.ZERO, id := 0) -> void:
	var event
	if phase=="drag":
		event = InputEventScreenDrag.new()
	else:
		event = InputEventScreenTouch.new()
		event.pressed = phase=="start"
		event.canceled = phase=="cancel"
	event.index = id
	event.position = game.board.get_global_transform()*(BASE+delta)
	game.start_us = Time.get_ticks_usec()-(ms-game.start_ms)*1000
	game._input(event)

func perform(n: Dictionary) -> void:
	var t: int = n.at
	match n.kind:
		"left","right":
			var side := Vector2(70 if n.kind=="right" else -70,0)
			touch(t-140,"start")
			touch(t,"drag",side)
			touch(t+20,"end",side)
		"flick":
			touch(t-155,"start")
			touch(t-64,"drag",Vector2(10,-32))
			touch(t,"end",Vector2(20,-108))
		"shake":
			touch(t-180,"start")
			touch(t-90,"drag",Vector2(61,0))
			touch(t,"drag")
			touch(t+15,"end")
		"tap":
			touch(t,"start")
			touch(t+20,"end")

func boundaries() -> void:
	var play := Round.new(game.shows[0],false,0,true,true)
	var at: int = play.notes[2].at
	for diff in [-121,-120,-56,-55,0,55,56,120,121]:
		play.rewind(play.start)
		play.tap(at+diff,0,false,"left")
		var score := play.result()
		check(score.hits==int(absi(diff)<=120) and score.exact==int(absi(diff)<=55),"끌기 판정 경계 %d"%diff)
	play.rewind(play.start)
	play.tap(at,0)
	play.tap(at,0,false,"right")
	check(play.result().hits==0,"탭과 반대 방향은 통과하지 않음")
	var sensor := Cherry.new()
	check(not sensor.shake(0,REST) and not sensor.shake(20,REST+Vector3.ONE),"중력과 미세 진동")
	check(sensor.shake(40,BUMP) and not sensor.shake(60,BUMP),"한 번만 감지")
	sensor.shake(80,REST)
	check(not sensor.shake(120,BUMP),"흔들림 반동 무시")
	sensor.shake(240,REST)
	sensor.shake(360,REST)
	check(sensor.shake(500,BUMP),"다음 박에 다시 감지")

func mouse_flick(p: Round, device: int) -> void:
	var t: int = p.notes[2].at
	var click := InputEventMouseButton.new()
	click.device = device
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = game.board.get_global_transform()*BASE
	click.pressed = true
	game.cherry_view.handle(click,t-450,true)
	var motion := InputEventMouseMotion.new()
	motion.device = device
	motion.position = game.board.get_global_transform()*(BASE+Vector2(15,-84))
	game.cherry_view.handle(motion,t-26,false)
	click.position = motion.position
	click.pressed = false
	game.cherry_view.handle(click,t,true)

func run() -> void:
	var file := "user://cherry-%d.cfg"%Time.get_ticks_usec()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.motion_file = file+".motion"
	game.sponsor.path = file+".sponsor"
	root.add_child(game)
	game.set_process(false)
	game.home(0)
	boundaries()
	check(not game.hud.has("difficulty") and not game.hud.has("extras"),"첫 본방 전에는 추가 편성을 숨김")
	game.records.data.set_value("0","rating",50.0)
	game.home(0)
	check(game.hud.has("difficulty") and game.hud.has("extras"),"푸딩 50%에 난이도와 번외편 표시")
	game.session.relay = true
	game.series = true
	game.hud.extras.pressed.emit()
	check(game.mode=="editions" and game.hud.extras.all(func(row): return row.disabled)==false,"번외편 목록")
	game.hud.cherry.pressed.emit()
	check(game.cherry_mode and not game.coop_mode and game.mode=="cherry","첫 방송에서 특집 진입")
	check(game.hud.level.label=="Lv.4 · 제스처" and game.hud.level.get_rect().end.x<=384,"체리 특집 난이도와 태그")
	for i in 3:
		game.hud.scene.reduced = false
		var move: Dictionary = game.cherry_view.demo.notes.filter(func(n): return n.at>=game.cherry_view.demo.bar_times[i])[0]
		game.cherry_view.refresh(move.at-Round.INTRO)
		check(game.hud.move.text==game.cherry_view.tip(move.kind),"TV 시범과 안내 글 일치 %d"%i)
		check(game.hud.lessons[i].get_rect().end.y<game.hud.launch.position.y,"연습 단추와 시작 단추 분리 %d"%i)
	game.hud.lessons[1].pressed.emit()
	check(game.play.practice==1 and game.play.kinds[1][0]=="flick","던지기 단추는 던지기 연습으로")
	game.exit_practice()
	game.hud.launch.pressed.emit()
	check(game.play.lessons==[0,1,2],"체리 세 가지 동작 연습")
	game.hud.skip_lessons.pressed.emit()
	var p := game.play
	var normal := Round.new(game.shows[0].cherry)
	check(game.sound.music.stream.resource_path.ends_with("show0_cherry.ogg") and game.sound.tune.size()==p.total,"체리 전용 반주와 전체 멜로디")
	check(p.total==88 and p.note_times==normal.note_times and p.end==normal.end and game.remaining==0,"원곡 16구간의 앞뒤 88동작")
	var first: int = p.notes[2].at
	check(p.cherry_cue(p.bar_times[2]-50).kind=="shake","구간 경계에서도 흔들기 예고")
	check(p.cherry_cue(p.turn_at(2)-160).kind=="shake","차례가 오기 전에 첫 흔들기 예고")
	check(p.continuous and not game.hud.has("ring") and p.notes.all(func(n): return not n.demo),"체리 특집은 동작 화살표로 연속 플레이")
	touch(first-100,"start")
	touch(first,"drag",Vector2(-75,0),1)
	touch(first,"cancel",Vector2(-75,0))
	touch(first,"drag",Vector2(-75,0))
	check(p.result().hits==0,"다른 손가락과 취소한 입력 무시")
	touch(first,"start")
	touch(first,"drag",Vector2(-80,0))
	touch(first+10,"drag",Vector2(-110,0))
	touch(p.notes[3].at,"drag",Vector2(0,0))
	check(p.result().hits==2 and p.penalties.is_empty(),"손을 떼지 않고 양쪽으로 끌기")
	game.pause()
	check(p.cherry.finger==Cherry.NONE and p.result().hits==0,"일시정지와 되감기")
	game.resume()
	for n in p.notes:
		if not n.demo:
			perform(n)
			check(n.hit>=0 and absi(n.hit-n.at)<=Round.EXACT,"실제 입력 경로 %s %d"%[n.kind,n.at])
	check(p.result().score==100 and p.penalties.is_empty(),"터치로 전체 만점")
	game.finish()
	check(game.mode=="cherry" and game.cherry_view.result.score==100 and Records.new(file).best(0)==50.0 and game.records.best(0)==50.0 and game.records.best(1)==0,"특집 결과와 정규 방송 분리")
	check(game.hud.score.text=="88" and not game.hud.has("again"),"만점이면 다시 연습할 구간 없음")
	game.practice(1)
	game.resume()
	p = game.play
	first = p.notes[2].at
	touch(first-500,"start")
	touch(first-300,"drag",Vector2(0,-80))
	touch(first,"end",Vector2(0,-80))
	touch(first,"start")
	touch(first,"end",Vector2(0,88))
	check(p.result().hits==0,"멈춘 뒤 놓거나 아래로 던지면 실패")
	touch(first,"start")
	touch(first,"drag",Vector2(0,-88))
	check(p.result().hits==0,"던지기는 손을 뗄 때 판정")
	touch(first+60,"end",Vector2(0,-110))
	check(p.result().hits==1 and p.feedback=="slow","던진 시각으로 판정")
	game.finish()
	check(game.mode=="review" and game.hud.tip.text.contains("위로"),"연습에 놓친 동작 안내")
	game.hud.retry.pressed.emit()
	game.resume()
	p = game.play
	for i in p.kinds[p.practice].size():
		perform(p.notes[i])
	game.finish()
	check(p.result().hits*2==p.total and game.hud.tip.text.contains("위로"),"뒷마디에서 처음 놓친 던지기도 안내")
	game.hud.retry.pressed.emit()
	game.resume()
	p = game.play
	mouse_flick(p,InputEvent.DEVICE_ID_EMULATION)
	check(p.result().hits==0,"터치에서 온 중복 마우스 무시")
	mouse_flick(p,0)
	check(p.result().hits==1 and p.notes[2].has("launch"),"오래 잡았다가 마우스로 던지기")
	game.finish()
	game.hud.next.pressed.emit()
	game.resume()
	p = game.play
	first = p.notes[3].at
	game.cherry_view.sensor(first-20,REST)
	game.cherry_view.sensor(first,BUMP)
	game.cherry_view.sensor(first+15,BUMP)
	check(p.result().hits==1 and p.penalties.is_empty(),"센서 판정 중복 없음")
	var key := InputEventKey.new()
	key.keycode = KEY_DOWN
	key.pressed = true
	game.cherry_view.handle(key,p.notes[4].at,false)
	game.cherry_view.sensor(p.notes[5].at-50,REST)
	game.cherry_view.sensor(p.notes[5].at,BUMP)
	check(p.result().hits==2 and p.penalties.is_empty(),"키보드 대체 입력과 다른 동작에서 센서 차단")
	game.exit_practice()
	game.hud.demo.pressed.emit()
	game.update_play(game.play.ending_ms)
	game.finish()
	check(game.mode=="cherry" and game.cherry_view.result.is_empty(),"시범 결과는 남기지 않음")
	game.go_back()
	game.begin(false)
	check(game.coop_mode and game.series and not game.play.cherry and game.play.notes[2].kind=="tap","원래 방송 설정과 탭 복원")
	game.sound.stop()
	game.queue_free()
	await create_timer(0.65).timeout
	print("체리 특집 %d개 중 %d개 통과"%[checks,checks-failed])
	quit(int(failed>0))
