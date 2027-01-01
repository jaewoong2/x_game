extends SceneTree

const Claw = preload("res://game/arcade/claw_judge.gd")
const Course = preload("res://game/arcade/course.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const Records = preload("res://game/records.gd")
const Book = preload("res://game/achievement_book.gd")
const Backup = preload("res://game/backup.gd")
var temp := "user://claw-test-%d.cfg"%OS.get_process_id()
var count := 0
var failed := 0

func check(ok: bool, message: String) -> void:
	count += 1
	if not ok:
		printerr("실패  ",message)
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func new_round(level := 1, watch := false) -> Claw:
	return Claw.new(Course.new(Claw.chart(),"claw",level,1042,[]).data,watch)

func timing() -> void:
	for level in 3:
		var demo := new_round(level,true)
		demo.advance(demo.end)
		check(demo.crown() and demo.double_catch() and demo.prizes().size()==15,"자동 보기 완주")
		var j := new_round(level)
		check(j.notes[0].at==4000 and j.notes[3].at==8000 and j.end==60000,"시범 한 마디와 첫 네 타")
		for n in j.notes:
			j.press(n.at,n.lane,4)
			j.release(n.until,4)
		j.advance(j.end)
		check(j.rating()==100 and j.crown() and j.prizes()==demo.prizes(),"직접 치기와 자동 보기 일치")
		j.rewind(j.groups[-1][0])
		check(not j.double_catch() and j.prizes().size()==13 and j.pending==13,"마지막 묶음 되감기")
		var first: Dictionary = j.rounds[-1].notes[0]
		j.press(first.at,1,4)
		check(first.missed==(level>0),"쉬움은 한 손, 보통부터 마지막에 방향 검사")
		for n in j.rounds[-1].notes.slice(1):
			j.press(n.at,n.lane,4)
		j.press(j.rounds[-1].rescue,0,4)
		check(j.double_catch()==(level==0),"구출은 한 마리만")
	for off in [-121,-120,0,120,121]:
		var j := new_round()
		j.press(2000,0,1)
		j.press(4000,0,1)
		j.press(4500,0,1)
		j.advance(5121)
		check(j.rounds[0].state==Claw.State.SLIP and j.lives==5,"한 음 놓쳐도 구출까지 하트 유지")
		j.press(5500+off,0,2)
		j.advance(5700)
		var saved := absi(off)<=120
		check(j.hits==2 and j.prizes().size()==int(saved) and j.lives==4+int(saved),"구출 경계 %dms"%off)
		j.press(5701,0,1)
		check(j.prizes().size()==int(saved),"중복 구출 방지")
	var miss := new_round()
	miss.advance(5800)
	check(miss.lives==4 and miss.prizes().is_empty(),"여러 음을 놓쳐도 인형마다 한 하트")
	miss.advance(22000)
	check(miss.lives==0 and miss.pending==5,"다섯 마리 분실")
	var hold := new_round()
	hold.rewind(hold.groups[5][0])
	var note: Dictionary = hold.rounds[5].notes.front()
	hold.press(note.at,0,1)
	hold.release(note.at+50,1)
	hold.press(note.at+1000,0,1)
	check(hold.rounds[5].state==Claw.State.SLIP,"물범을 일찍 놓아도 한 번 구출 가능")

func run() -> void:
	timing()
	var game: BroadcastGame = preload("res://main.tscn").instantiate()
	game.records = Records.new(temp)
	game.motion_file = temp+".motion"
	var arc := game.arcade
	arc.shelf = Shelf.new(temp+".arcade")
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.home(0)
	arc.open(arc.CLAW)
	check(arc.pick==6 and game.dial.slots==8 and arc.record_key()=="claw/1","리믹스 앞에 보통 난이도로 진입")
	var old := game.tickets.left()
	arc.begin(true)
	arc.update(arc.judge.end)
	check(game.tickets.left()==old and not Book.date(game.records,38) and arc.shelf.setting("dolls",[]).is_empty(),"자동 보기 보상과 차감 제외")
	seed(3084)
	arc.open(arc.CLAW)
	arc.start()
	var plan := arc.course
	check(arc.judge.lesson and arc.judge.notes.size()==3 and game.tickets.left()==old-1,"시청권 한 장과 연습")
	arc.update(arc.judge.end)
	check(arc.course==plan and not arc.judge.lesson and game.tickets.left()==old-1,"연습 뒤 같은 코스 시작")
	check(absf(game.sound.music.stream.get_length()-60)<.01,"60초 반주")
	var j := arc.judge as Claw
	for n in j.notes:
		check(arc.cues.any(func(c): return c.at==n.at-Claw.CALL and c.file.ends_with("claw_knock.wav")),"시범 노크 %d"%n.at)
		check(arc.cues.any(func(c): return c.at==n.at and c.file.ends_with("down.wav" if n.kind=="hold" else "tap.wav")),"입력 신호 %d"%n.at)
		if n.group==13:
			var key := InputEventKey.new()
			key.keycode = KEY_RIGHT if n.lane else KEY_LEFT
			key.pressed = true
			game.start_us = Time.get_ticks_usec()-(n.at-game.start_ms)*1000
			arc.handle(key,7,false)
		else:
			arc.strike(n.at,1,7,true)
			arc.strike(n.until,1,7,false)
	arc.update(j.end)
	var saved := Shelf.new(arc.shelf.path)
	check(saved.best("claw/1")==100 and saved.best("claw/1","crown")==1,"난이도별 기록")
	var dolls: Array = saved.setting("dolls",[])
	check(4 in dolls and 0 in dolls and dolls.size()<=5 and saved.count()==3,"인형 진열장과 말랑이 독립 저장")
	check(Book.date(Records.new(temp),38)>0 and game.photos.evaluate().is_empty(),"결과에서 업적 사진 한 번 지급")
	var copy := Records.new(temp+".copy")
	check(Backup.merge(copy,Backup.encode(game.records)) and Book.date(copy,38)>0,"사진 백업과 복원")
	game.photos.open(38)
	game.close_album()
	check(arc.step==arc.Step.RESULT and game.hud.has("same_map"),"업적 사진에서 결과로")
	game.hud.same_map.pressed.emit()
	check(arc.course==plan and game.tickets.left()==old-2,"같은 코스 재도전")
	arc.update(22000)
	check(arc.step==arc.Step.DOWN,"무입력 탈락")
	arc.finish()
	check(arc.shelf.best("claw/1")==100 and arc.shelf.setting("dolls",[])==dolls,"탈락해도 진열장과 최고 점수 유지")
	arc.open(arc.CLAW)
	game.records.data.set_value("tickets","count",0)
	game.records.data.set_value("tickets","next_at",int(Time.get_unix_time_from_system())+600)
	arc.begin(false)
	check(arc.in_menu() and game.tickets.left()==0,"시청권 0장에서 시작 차단")
	game.tickets.grant(1)
	arc.start()
	check(arc.judge.lesson and game.tickets.left()==0,"마지막 시청권으로 진입")
	arc.go_live()
	check(not arc.judge.lesson and game.tickets.left()==0,"남은 시청권 없이 연습에서 본게임 전환")
	game.home(0)
	game.sound.stop()
	game.queue_free()
	await create_timer(.35).timeout
	for suffix in ["",".motion",".arcade",".copy"]:
		if FileAccess.file_exists(temp+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(temp+suffix))
	print("인형뽑기 검사 %d개 중 %d개 실패"%[count,failed])
	quit(int(failed>0))
