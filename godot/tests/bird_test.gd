extends SceneTree

# 김밥펭귄. 채보의 높이, 방향 판정, 부딪힘, 하트 회복, 되감기와 입력을 확인한다.
const Arcade = preload("res://game/arcade/arcade.gd")
const Bird = preload("res://game/arcade/bird_judge.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
var count := 0
var failed := 0
var temp := "user://bird-test-%d.cfg"%OS.get_process_id()

func check(ok: bool, message: String) -> void:
	count += 1
	if not ok:
		printerr("실패  ",message)
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func chart_rules(data: Dictionary) -> void:
	var j := Bird.new(data)
	var pitches := {}
	var before := j.start-500
	var level := Bird.MIDDLE
	for n in j.notes:
		check(n.level>=0 and n.level<Bird.LEVELS and n.from==level and absi(n.level-n.from)==1,"한 칸씩 움직임 %d"%n.at)
		check(pitches.get(n.level,n.pitch)==n.pitch,"높이마다 한 음 %d"%n.at)
		check(n.at-before>=250 and (n.at-j.start)%250==0,"반 박 자리와 간격 %d"%n.at)
		check(n.at>=j.groups[n.group][0] and n.at<j.groups[n.group][1],"묶음 안의 음 %d"%n.at)
		pitches[n.level] = n.pitch
		before = n.at
		level = n.level
	check(pitches.size()==Bird.LEVELS and range(1,Bird.LEVELS).all(func(i): return pitches[i]>pitches[i-1]),"높을수록 높은 음")
	check(j.groups[0][0]==j.start and j.groups[-1][1]==j.ending,"묶음이 곡 전체를 덮음")

func rules(data: Dictionary) -> void:
	for off in [-120,-56,-55,0,55,56,120]:
		var trial := Bird.new(data)
		trial.press(trial.start+off,trial.notes[0].lane,1)
		check(trial.hits==1 and trial.exact==int(absi(off)<=55),"판정 %dms"%off)
	var j := Bird.new(data)
	var n := j.notes[0]
	check(j.press(300,Bird.UP,1)[0].what=="idle" and j.extras.is_empty(),"첫 음 전 눌러 보기")
	var wrong := j.press(n.at,1-n.lane,1)
	check(wrong.size()==1 and wrong[0].what=="miss" and j.says==("up" if n.lane==Bird.UP else "down") and n.gone==n.at,"반대로 누르면 맞는 방향을 알려 줌")
	check(j.press(n.at+60,n.lane,2).is_empty() and j.extras.is_empty() and j.hits==0 and j.says in ["up","down"],"급히 고쳐 눌러도 또 벌하지 않음")
	check(j.lives==4 and j.hurt_at==n.at,"첫 음도 방향을 틀리면 바로 한 개")
	# 두 방향을 늘 함께 누르는 것으로는 점수가 나지 않는다.
	var mash := Bird.new(data)
	for note in mash.notes:
		mash.press(note.at,0,1)
		mash.press(note.at,1,2)
	check(mash.rating()<60,"양쪽을 함께 누르면 절반 이하 %.1f"%mash.rating())
	# 둘째 묶음에서 목숨이 줄고 피버에서 하나 돌아온다.
	j = Bird.new(data)
	var hurt_index := -1
	for i in j.notes.size():
		var note := j.notes[i]
		if note.group==1 and hurt_index<0:
			hurt_index = i
			j.press(note.at,1-note.lane,1)
			check(j.lives==4 and j.combo==0,"둘째 묶음에서 목숨이 줄어듦")
			continue
		j.press(note.at,note.lane,1)
		if hurt_index>=0 and i==hurt_index+Bird.FEVER-1:
			check(j.lives==4,"피버 직전까지 목숨 유지")
		if hurt_index>=0 and i==hurt_index+Bird.FEVER:
			check(j.lives==5 and j.healed_at==note.at,"20콤보 피버에 하트 하나 회복")
	check(j.hits==j.notes.size()-1 and not j.crown(),"하나 놓친 완주")
	var back: int = j.groups[1][0]
	j.rewind(back)
	check(j.hits==8 and j.notes[hurt_index].gone==-1 and not j.notes[hurt_index].flip and j.next==8,"되감으면 부딪힌 자국도 지움")
	var auto := Bird.new(data,true)
	auto.advance(auto.ending)
	check(auto.crown() and auto.hits==auto.notes.size(),"자동 보기 완주")
	var still := Bird.new(data)
	for at in range(0,still.ending,100):
		still.advance(at)
	check(still.hits==0 and still.lives==0 and still.notes.slice(0,100).all(func(x): return x.gone>x.at),"아무것도 누르지 않으면 모두 부딪힘")

func run() -> void:
	var game: BroadcastGame = load("res://main.tscn").instantiate()
	game.records = preload("res://game/records.gd").new(temp)
	game.motion_file = temp+".motion"
	var arc := game.arcade
	arc.shelf = Shelf.new(temp+".arcade")
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.home(0)
	arc.open(Arcade.BIRD)
	check(arc.record_key()=="bird/1" and game.dial.value==Arcade.BIRD and game.hud.name.text=="날아라!","여섯 번째 눈금")
	var data := arc.chart(Arcade.BIRD)
	chart_rules(data)
	rules(data)
	arc.begin(true)
	arc.update(arc.judge.ending)
	arc.update(arc.judge.end)
	check(arc.step==Arcade.Step.RESULT and arc.shelf.best("bird/1")==0,"자동 보기는 기록하지 않음")
	arc.begin(false)
	var j := arc.judge as Bird
	var node = arc.view()
	check(game.sound.music.stream.get_length()*1000>=j.end-1,"음원과 채보 길이")
	check(node.lane_at(node.button(Bird.UP).get_center())==Bird.UP and node.lane_at(node.button(Bird.DOWN).get_center())==Bird.DOWN,"위와 아래 단추")
	check(node.button(1).end.x<=420 and node.button(0).end.x<node.button(1).position.x and node.button(0).end.y<node.size.y,"단추가 화면 안에서 겹치지 않음")
	var keys := [[KEY_UP,KEY_W],[KEY_DOWN,KEY_S]]
	for i in j.notes.size():
		var n := j.notes[i]
		arc.update(n.at-100)
		var event: InputEvent
		if i%3:
			event = InputEventKey.new()
			event.keycode = keys[n.lane][i%3-1]
			event.physical_keycode = event.keycode
		else:
			event = InputEventScreenTouch.new()
			event.position = node.get_global_transform()*node.button(n.lane).get_center()
		event.pressed = true
		game.start_us = Time.get_ticks_usec()-(n.at-game.start_ms)*1000
		arc.handle(event,3,event is InputEventScreenTouch)
		check(n.hit>=0,"누른 방향으로 이동 %d"%n.at)
		var now: Dictionary = node.flight(n.hit+200)
		check(is_equal_approx(now.y,node.height(n.level)) and not now.bonk,"펭귄이 틈의 높이에 있음 %d"%n.at)
		check(absf(node.height(n.level)-node.height(n.from))>40,"한 칸의 높이 차이")
		if i==40:
			check(node.tier==1,"피버 꼬리")
			var hits := j.hits
			arc.pause()
			check(arc.step==Arcade.Step.PAUSE and j.hits<=hits,"멈춤")
			break
	arc.begin(false)
	j = arc.judge as Bird
	for n in j.notes:
		arc.strike(n.at,n.lane,1,true)
	arc.update(j.end)
	check(arc.step==Arcade.Step.RESULT and Shelf.new(temp+".arcade").best("bird/1")==100 and bool(arc.shelf.best("bird/1","crown")),"만점과 왕관 저장")
	arc.begin(false)
	var first: Dictionary = arc.judge.notes[0]
	arc.strike(first.at,1-first.lane,1,true)
	check(game.hud.hearts.lives==4 and game.sound.last=="miss","첫 반대 방향 입력에서 하트와 실패음 동시 반영")
	for at in range(first.at,arc.judge.ending,100):
		if arc.step==Arcade.Step.PLAY:
			arc.update(at)
	check(arc.step==Arcade.Step.DOWN and arc.judge.lives==0,"목숨을 다 쓰면 종료")
	arc.finish()
	check(arc.shelf.best("bird/1")==100,"실패해도 최고 기록 보호")
	game.home(0)
	game.sound.stop()
	await process_frame
	game.queue_free()
	await create_timer(0.2).timeout
	for file in [temp,temp+".motion",temp+".arcade"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("김밥펭귄 %d개 중 %d개 통과"%[count,count-failed])
	quit(1 if failed else 0)
