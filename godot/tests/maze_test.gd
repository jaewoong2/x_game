extends SceneTree

const Arcade = preload("res://game/arcade/arcade.gd")
const Maze = preload("res://game/arcade/maze_judge.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const ROUTES := ["FFFFRFFFFRFFLFF","FFFFRFFLFFRFFFFLFF","FFRFFFFFFLFFFFFFRFFFF"]
const TAPES := ["FFFFRFFFFRFFLFF","FFFFRFFRFFLFFLFFFFRFFLFF","FFRFFFFRFFLFFLFFFFFFFFRFFFF"]
var count := 0
var failed := 0
var temp := "user://maze-test-%d.cfg"%OS.get_process_id()

func check(ok: bool, message: String) -> void:
	count += 1
	if not ok:
		printerr("실패  ",message)
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func rules(data: Dictionary) -> void:
	for off in [-121,-120,-56,-55,0,55,56,120,121]:
		var trial := Maze.new(data)
		trial.press(3000+off,0,1)
		check(trial.hits==int(absi(off)<=120) and trial.exact==int(absi(off)<=55),"판정 %dms"%off)
		check(trial.lives==5,"박자 밖 입력은 이동도 감점도 없음 %dms"%off)
	var j := Maze.new(data)
	check(j.notes.size()==80 and j.beat==600 and j.start==2400 and j.notes[-1].at==49800,"네 박 준비와 80박")
	var original := j.cell
	j.press(100,0,1)
	j.advance(3000)
	check(j.lives==5 and j.cell==original and j.extras.is_empty(),"준비 중 누르기와 쉬기")
	j.press(3000,Maze.LEFT,1)
	j.press(3001,Maze.FORWARD,2)
	check(j.facing==3 and j.cell==original and j.hits==1,"같은 박에는 회전만")
	j.press(3600,Maze.FORWARD,1)
	check(j.says=="wall" and j.lives==4 and j.cell==original,"벽을 통과할 수 없음")
	j.press(4200,Maze.RIGHT,1)
	check(j.facing==0 and j.cell==original,"제자리 우회전")
	j.press(4800,Maze.FORWARD,1)
	var best := j.rating()
	check(j.cell==original+Vector2i.UP and j.steps==1,"바라보는 방향으로 전진")
	j.press(5400,Maze.RIGHT,1)
	j.press(6000,Maze.RIGHT,1)
	j.press(6600,Maze.FORWARD,1)
	check(j.facing==2 and j.cell==original and j.lives==4 and j.rating()==best,"돌아서 되돌아와도 하트는 그대로")
	var demo := Maze.new(data,true)
	demo.advance(demo.ending)
	check(demo.escaped and demo.hits==54 and demo.crown(),"프레임을 건너뛴 시범도 완주")
	var repeat := Maze.new(data)
	repeat.combo = 7
	repeat.lives = 4
	var ms := repeat.start
	for key in "FFFFRFFFFRRF":
		repeat.press(ms,"FLR".find(key),1)
		ms += 600
	check(repeat.lives==4,"15콤보에 테이프를 주워도 목숨 유지")
	check(repeat.cell==repeat.tape and repeat.tapes==[0] and repeat.picked_at==6600,"되돌아와도 한 번만 줍는다")
	check(repeat.notes[7].item=="tape" and repeat.notes[11].item=="","테이프 효과음은 처음만")

func check_camera(node, data: Dictionary) -> void:
	var j := Maze.new(data)
	var hall = node.corridor
	var area := Vector2(420,800)
	hall.render(j,0,false,0.0,area)
	check(hall.visitor.visible and hall.floor_id==0,"첫 복도 끝의 그림자")
	var start: Vector3 = hall.camera.position
	j.press(2400,Maze.FORWARD,0)
	hall.render(j,2550,false,0.0,area)
	check(is_equal_approx(start.z-hall.camera.position.z,hall.WIDTH/2),"전진 중 카메라 위치")
	j.press(3000,Maze.FORWARD,0)
	hall.render(j,3300,false,0.0,area)
	check(not hall.visitor.visible and j.lives==5,"다가가면 그림자가 사라지고 하트 유지")
	j.press(3600,Maze.RIGHT,0)
	hall.render(j,3750,false,0.0,area)
	check(is_equal_approx(hall.camera.rotation.y,-PI/4),"반 박 동안 우회전")
	hall.render(j,3600,true,0.0,area)
	check(is_equal_approx(hall.camera.rotation.y,-PI/2),"동작 줄이기에서 즉시 회전")

func rescue(arc: Arcade) -> void:
	arc.begin(false,false,true)
	var j := arc.judge as Maze
	var node = arc.view()
	var hall = node.corridor
	var at := j.start
	check(j.tapes.is_empty(),"재도전은 빈 테이프 칸으로 시작")
	for i in TAPES.size():
		for key in TAPES[i]:
			arc.update(at-150)
			var lane := "FLR".find(key)
			check(j.direction(i not in j.tapes)==lane,"발자국과 탈출 경로 %d"%at)
			arc.strike(at,lane,0,true)
			arc.update(at+140)
			if j.hits in [3,4,8,51]:
				hall.render(j,at+140,true,0.0,Vector2(420,800))
				check(hall.prints[0].visible==(j.hits in [4,51]),"발자국 시작·회수·동반 탈출 %d"%j.hits)
				check(hall.cassette.visible==(j.hits<8),"테이프 표시 %d"%j.hits)
			if j.hits in [20,44]:
				check("2칸 앞" in node.fork_hint(),"샛길 두 칸 전 예고")
			if j.hits in [22,46]:
				check("테이프 우회전" in node.fork_hint() and j.direction()!=j.direction(true),"갈림길의 두 선택지")
			at += 600
		check(j.cell==j.door and j.tapes.size()==i+1,"층마다 테이프 하나씩")
		at += 600
	check(j.together() and j.hits==66 and j.rating()==100,"66동작에 비밀 엔딩")
	arc.update(j.end)
	check("비밀 엔딩" in arc.news and node.before.has("worker"),"구출 그림과 제목")
	check(Shelf.new(temp+".arcade").best("backrooms/1","tapes")==3,"한 판에 모아 탈출한 최고 개수")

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
	arc.open(Arcade.MAZE)
	check(arc.record_key()=="backrooms/1" and game.dial.value==4 and game.dial.slots==8,"다섯 번째 눈금")
	rules(arc.chart(Arcade.MAZE))
	game.stage.reduced = true
	arc.open()
	var frozen := arc.preview_ms
	arc.preview(15000)
	check(arc.preview_ms==frozen,"동작 줄이기")
	arc.begin(true)
	var demo := arc.judge as Maze
	for at in range(0,53000,100):
		if arc.step==Arcade.Step.RESULT:
			break
		arc.update(at)
	check(demo.escaped and arc.step==Arcade.Step.RESULT and arc.shelf.best("backrooms/1")==0,"자동 보기 결과와 기록 보호")
	# 아래의 고정 입력·카메라 회귀 검사는 원본 복도에서 진행한다. 새 맵은 course_test에서 전수 검사한다.
	arc.course.data = arc.chart(Arcade.MAZE)
	game.hud.go.pressed.emit()
	var j := arc.judge as Maze
	check(absf(game.sound.music.stream.get_length()*1000-j.end)<2,"음원과 박자표 길이")
	var node = arc.view()
	check_camera(node,arc.chart(Arcade.MAZE))
	for i in 3:
		check(node.lane_at(node.button(i).get_center())==i,"방향 단추 %d"%i)
	check(node.lane_at(node.size/2)==-1,"가운데 고리는 입력하지 않음")
	var at := j.start
	for index in ROUTES.size():
		arc.update(at-150)
		check(j.room==index and j.length==ROUTES[index].count("F"),"층 %d의 최단 거리"%index)
		for letter in ROUTES[index]:
			var lane := "FLR".find(letter)
			game.start_us = Time.get_ticks_usec() - (at-game.start_ms)*1000
			if at==2400:
				var event := InputEventScreenTouch.new()
				event.position = node.get_global_transform()*node.button(0).get_center()
				event.pressed = true
				arc.handle(event,0,true)
			elif at<=4800:
				var key := InputEventKey.new()
				key.keycode = KEY_W if at==3000 else KEY_RIGHT if at==4800 else KEY_UP
				key.pressed = true
				arc.handle(key,-3,false)
			else:
				arc.strike(at,lane,0,true)
			arc.update(at+140)
			if at==3600:
				var here := j.cell
				arc.pause()
				game.hud.demo.pressed.emit()
				check(arc.judge.watch and node.maze.cell==here,"미로 시범은 멈춘 칸에서 시작")
				arc.update(arc.judge.end-1)
				arc.update(arc.judge.end)
				check(arc.step==Arcade.Step.PAUSE and node.maze==j,"시범을 마치면 내 미로로 복귀")
				arc.resume()
				check(arc.step==Arcade.Step.COUNT and j.cell==here and j.hits==3,"멈춰도 위치와 점수 보존")
				arc.count_until = 0
				arc.tick()
				check(arc.step==Arcade.Step.PLAY and absi(game.start_ms-at)<100,"같은 자리에서 재생")
			at += 600
		check(j.cell==j.door,"층 %d 출구"%index)
		if index<2:
			arc.strike(at,1,0,true)
			check(j.lives==5 and j.room==index+1,"층 사이 한 박 보호")
			at += 600
	check(j.escaped and j.steps==44 and j.turns==10 and j.hits==54 and j.rating()==100 and j.crown(),"터치와 키보드로 세 층 탈출")
	arc.update(j.end)
	check(arc.step==Arcade.Step.RESULT and Shelf.new(temp+".arcade").best("backrooms/1")==100,"탈출 기록 저장")
	check(not j.together() and arc.shelf.best("backrooms/1","tapes")==1,"빠른 탈출도 만점과 테이프 한 개")
	rescue(arc)
	arc.begin(false)
	arc.update(arc.judge.end)
	check(arc.step==Arcade.Step.RESULT and "시간 끝" in arc.news and arc.judge.rating()==0,"입력 없이 시간 초과")
	arc.begin(false)
	arc.strike(2400,Maze.LEFT,1,true)
	for i in 5:
		arc.strike(3000+i*600,Maze.FORWARD,1,true)
	check(arc.step==Arcade.Step.DOWN and arc.judge.lives==0,"벽에 다섯 번 부딪히면 종료")
	arc.finish()
	check(arc.shelf.best("backrooms/1")==100 and arc.shelf.best("remix")==0,"최고 기록과 리믹스 보호")
	check(arc.shelf.best("backrooms/1","tapes")==3,"실패해도 비밀 엔딩 기록 보호")
	game.home(0)
	game.sound.stop()
	await process_frame
	game.queue_free()
	for frame in 40:
		await process_frame
	for suffix in ["",".motion",".arcade"]:
		if FileAccess.file_exists(temp+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(temp+suffix))
	print("백룸 검사 %d개, 실패 %d개"%[count,failed])
	quit(1 if failed else 0)
