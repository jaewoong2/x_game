extends SceneTree

# 오락실 네 편. 채보, 판정 경계, 여러 손가락, 되감기, 홈과 결과, 저장, 말랑이 몸을 확인한다.
const Arcade = preload("res://game/arcade/arcade.gd")
const Judge = preload("res://game/arcade/judge.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const Toys = preload("res://game/arcade/toys.gd")
const Mode = preload("res://game/session.gd").Mode
var temp := "user://arcade-test-%d.cfg"%OS.get_process_id()
var checks := 0
var failed := 0
var game: BroadcastGame
var charts: Dictionary

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func _initialize():
	run.call_deferred()

func judge_of(id: String, level := -1, watch := false) -> Judge:
	return Judge.new(charts[id],watch,level)

func only(list: Array, bpm := 120.0, lanes := 1) -> Judge:
	return Judge.new({"bpm":bpm,"start":1000,"ending":9000,"end":10000,"groups":[[0,4000],[4000,9000]],"lanes":lanes,"notes":list})

func whats(events: Array) -> Array:
	return events.map(func(e): return e.what)

# 채보가 연주할 수 있는 모양인지. 손가락 하나로 같은 키캡을 너무 빨리 두 번 누르게 하지 않는다.
func chart_rules():
	for id in ["wax","keys0","keys1","keys2","burger"]:
		var j := judge_of(id.left(4) if id.begins_with("keys") else id,int(id.right(1)) if id.begins_with("keys") else -1)
		var last := {}
		var free := {}
		var before := -1
		for n in j.notes:
			check(n.at>=before and n.at>=j.start and n.until<j.ending,id+" 음의 순서와 범위 %d"%n.at)
			check(n.lane>=0 and n.lane<j.lanes,id+" 레일 번호")
			check(n.at-free.get(n.lane,-9999)>=180,id+" 같은 자리 간격 %d"%n.at)
			var off: float = fposmod((n.at-j.start)/(j.beat/4)+0.5,1.0)-0.5
			check(absf(off)<0.05,id+" 16분 자리 %d"%n.at)
			free[n.lane] = n.until
			before = n.at
			if id!="keys2" and not id.begins_with("keys"):
				check(n.at>=j.groups[n.group][0] and n.until<j.groups[n.group][1],id+" 묶음 안의 음 %d"%n.at)
		check(j.group_of(0)==0 and j.group_of(j.end)==j.groups.size()-1,id+" 묶음 찾기")
		var song: AudioStream = load("res://sound/arcade/%s.ogg"%(id.left(4) if id.begins_with("keys") else id))
		check(song.get_length()*1000>=j.end-1 and song.get_length()*1000<j.end+3000,id+" 음원 길이")
	check(judge_of("wax").groups.size()==Toys.LIST.size() and Toys.ORDER.size()==Toys.LIST.size(),"왁뿌볼 하나에 말랑이 하나")
	check(charts.keys.levels.map(func(l): return int(l.lanes))==[4,4,6],"난이도별 키캡 수")
	var sizes: Array = charts.keys.levels.map(func(l): return l.notes.size())
	check(sizes[0]<sizes[1] and sizes[1]<sizes[2],"난이도가 오를수록 음이 많다")
	for i in 3:
		var chords := {}
		for n in charts.keys.levels[i].notes:
			chords[n.t] = chords.get(n.t,0)+1
		check(chords.values().max()<=[1,2,3][i],"난이도 %d에서 함께 누르는 수"%i)

func judging():
	for sign in [-1,1]:
		for off in [0,55,56,120,121,180,181]:
			var j := only([{"t":2000,"g":0,"p":60},{"t":6000,"g":1,"p":60}])
			j.press(2000+sign*off,0,1)
			var hit: bool = off<=120
			check(j.hits==int(hit) and j.exact==int(off<=55),"판정 경계 %d"%[sign*off])
			# 늦은 121은 이미 놓친 뒤라 같은 박을 두 번 벌하지 않는다.
			check(j.extras.size()==int(off>180),"헛친 수 %d"%[sign*off])
	var trap := only([{"t":2000,"g":0,"p":60,"k":"trap"},{"t":2500,"g":0,"p":60}])
	check(whats(trap.advance(2200))==["pass"] and trap.total==1,"보내야 할 것을 보냄")
	trap = only([{"t":2000,"g":0,"p":60,"k":"trap"},{"t":2500,"g":0,"p":60}])
	check(whats(trap.press(2010,0,1))==["trap"] and trap.extras.size()==1 and not trap.clean(0),"함정을 치면 실수")
	trap.press(2500,0,1)
	check(trap.rating()==50.0 and not trap.crown(),"함정 뒤의 점수")
	var hold := only([{"t":2000,"g":0,"p":60,"k":"hold","e":3000}])
	hold.press(2000,0,7)
	check(hold.release(2400,8).is_empty() and hold.notes[0].held==7,"다른 손가락을 떼도 이어짐")
	check(hold.release(2879,7)[0].why=="early" and hold.combo==0,"일찍 떼면 놓침")
	hold = only([{"t":2000,"g":0,"p":60,"k":"hold","e":3000}])
	hold.press(2000,0,7)
	check(whats(hold.release(2880,7))==["tail"] and hold.crown(),"120 앞에서 떼면 성공")
	hold = only([{"t":2000,"g":0,"p":60,"k":"hold","e":3000}])
	hold.press(2000,0,7)
	check(hold.press(2500,0,8).is_empty() and hold.extras.is_empty(),"꾹 누르는 중의 다른 손가락은 세지 않음")
	check(whats(hold.advance(3000))==["tail"] and hold.release(3300,7).is_empty(),"끝까지 누르면 저절로 성공")
	var many := only([{"t":2000,"g":0,"p":60,"l":0},{"t":2000,"g":0,"p":60,"l":2,"k":"hold","e":2600},{"t":2000,"g":0,"p":60,"l":3}],120,4)
	many.press(1990,3,1)
	many.press(2010,0,2)
	many.press(2005,2,3)
	check(many.hits==3 and many.notes[1].held==3,"세 손가락으로 함께 누름")
	check(whats(many.press(2300,1,4))==["idle"] and many.combo==3 and many.extras.is_empty(),"빈 키캡은 실수가 아님")
	many.release(2600,3)
	check(many.crown(),"함께 누르고 끝까지 버티면 왕관")
	for id in ["wax","keys","burger"]:
		for level in (range(3) if id=="keys" else [-1]):
			var auto := judge_of(id,level,true)
			var ms := 0
			while ms<auto.end+200:
				auto.advance(ms)
				ms += 16
			check(auto.crown() and auto.rating()==100.0 and auto.hits==auto.total,"%s 자동 보기 완주 %d"%[id,level])
			# 느린 기기에서 한 번에 건너뛰어도 결과가 같다.
			var slow := judge_of(id,level,true)
			ms = 0
			while ms<slow.end+400:
				slow.advance(ms)
				ms += 137
			check(slow.crown(),"%s 끊겨도 같은 판정 %d"%[id,level])

func play_all(j: Judge, upto := 999999, off := 0, from := 0):
	for n in j.notes:
		if n.at>=upto:
			break
		if n.kind=="trap" or n.at<from:
			continue
		j.press(n.at+off,n.lane,n.lane)
		if n.kind=="hold":
			j.release(n.until,n.lane)

func rewinding():
	for id in ["wax","burger"]:
		var j := judge_of(id)
		var back: int = j.groups[3][0]
		play_all(j,back)
		j.advance(back)
		var kept := [j.hits,j.exact,j.combo,j.longest]
		play_all(j,j.groups[4][0],70,back)
		j.press(j.groups[4][0]-1200,0,9)
		j.rewind(back)
		check([j.hits,j.exact,j.combo,j.longest]==kept and j.extras.is_empty(),id+" 되감으면 묶음 앞의 점수로")
		play_all(j,999999,0,back)
		j.advance(j.end)
		check(j.crown(),id+" 되감은 뒤 이어서 완주")
	var auto := judge_of("keys",2,true)
	auto.advance(30000)
	auto.rewind(auto.groups[auto.group_of(30000)][0])
	auto.advance(auto.end)
	check(auto.hits==auto.total,"자동 보기도 이어서 완주")

func at_ms(ms: int):
	game.clock.start_ms = ms
	game.clock.start_us = Time.get_ticks_usec()

func touch(at: Vector2, id: int, pressed: bool):
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = game.board.get_global_transform()*at
	event.pressed = pressed
	game.arcade.handle(event,id,true)

func screens():
	var arc = game.arcade
	game.home(0)
	check(game.hud.bands.size()==3 and not game.hud.bands[2].disabled and not arc.layer.visible,"정규 방송 옆의 오락실 탭")
	for i in 3:
		for j in range(i+1,3):
			check(not game.hud.bands[i].get_rect().intersects(game.hud.bands[j].get_rect()),"탭끼리 겹치지 않음")
		check(game.hud.bands[i].size.x>=48 and game.hud.bands[i].get_rect().end.x<=420,"탭 크기")
	var regular: int = game.regular_pick
	game.hud.bands[2].pressed.emit()
	check(game.screen==Mode.ARCADE and arc.in_menu() and game.dial.visible and game.dial.slots==4 and not game.dial.star,"오락실 홈")
	check(game.hud.bands[2].disabled and game.hud.bands[2].accessibility_name=="오락실 선택됨","고른 탭 표시")
	for i in 4:
		game.menu_view.turn_dial(i)
		check(arc.pick==i and arc.stages[i].visible and game.hud.name.get_minimum_size().x<=190,"다이얼 %d번"%i)
		if i<3:
			arc.preview(1200)
			arc.preview(15900)
			arc.preview(40)
			check(arc.preview_ms>0 and arc.judge.watch,"미리보기가 돌아감 %d"%i)
	arc.open(Arcade.KEYS)
	for want in [1,2,0]:
		game.hud.links[0].pressed.emit()
		check(arc.level==want,"난이도 바꾸기 %d"%want)
	game.hud.links[1].pressed.emit()
	check(arc.speed==2,"속도 바꾸기")
	game.settings_view.settings()
	check(game.screen==Mode.SETTINGS and arc.stages.is_empty(),"설정을 열면 오락실 그림을 놓음")
	game.go_back()
	check(game.screen==Mode.ARCADE and arc.pick==Arcade.KEYS and arc.stages.size()==1,"설정에서 오락실로 돌아옴")
	game.result_view.album(-1)
	game.go_back()
	check(game.screen==Mode.ARCADE and arc.in_menu() and arc.stages.has(Arcade.KEYS),"앨범에서 오락실로 돌아옴")
	game.go_back()
	check(game.screen==Mode.HOME and game.regular_pick==regular and game.dial.slots!=4 and game.dial.star,"뒤로 가면 정규 방송")
	game.settings_view.settings()
	game.go_back()
	check(game.screen==Mode.HOME,"정규 방송에서 연 설정은 그대로 돌아옴")

func playing():
	var arc = game.arcade
	# 왁뿌볼: 화면을 직접 눌러 앞의 볼을 다 깨고, 뒤는 놓친다.
	arc.open(Arcade.WAX)
	game.hud.go.pressed.emit()
	check(arc.step==Arcade.Step.PLAY and not arc.judge.watch and game.sound.music.stream==arc.stream("arcade/wax.ogg"),"왁뿌볼 시작")
	var j: Judge = arc.judge
	for n in j.notes:
		if n.group>2:
			break
		at_ms(n.at)
		var spot: Vector2 = arc.view().middle()+arc.view().spot(n)*arc.view().radius()
		touch(spot,0,true)
		arc.update(n.at+5)
		if n.kind=="hold":
			at_ms(n.until)
			touch(spot,0,false)
		else:
			touch(spot,0,false)
	check(j.clean(0) and j.clean(1) and j.clean(2) and j.extras.is_empty(),"화면 터치로 볼 세 개")
	var cut: int = j.groups[3][0]+900
	at_ms(cut)
	arc.update(cut)
	var hits := j.hits
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(arc.step==Arcade.Step.PAUSE and not game.sound.music.playing and game.hud.has("go"),"앱을 벗어나면 멈춤")
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(arc.step==Arcade.Step.PAUSE and j.hits==hits,"돌아와도 저절로 이어지지 않음")
	arc.resume()
	check(arc.step==Arcade.Step.COUNT and game.hud.count.text=="3","셋을 세고 이어 함")
	arc.count_until = 0
	arc.tick()
	check(arc.step==Arcade.Step.PLAY and arc.from_ms<=j.groups[3][0] and arc.from_ms>=j.groups[3][0]-j.beat*2-1,"묶음 두 박 앞에서 이어짐")
	arc.update(j.end)
	check(arc.step==Arcade.Step.RESULT and arc.fresh_toys==[0,2,5] and arc.shelf.count()==6,"말끔히 깬 볼의 말랑이만 얻음")
	check(arc.news=="새 말랑이 3개를 꺼냈어요!" and game.wall.visible and is_equal_approx(arc.shelf.best("wax"),j.rating()),"왁뿌볼 결과와 기록")
	check(Shelf.new(arc.shelf.path).count()==6,"다시 켜도 말랑이가 남음")
	# 키캡: 키보드와 손가락을 함께 쓴다.
	arc.shelf.choose("level",1)
	arc.open(Arcade.KEYS)
	arc.begin(false)
	j = arc.judge
	for lane in 4:
		var x: float = arc.view().lane_x(lane)
		check(arc.view().lane_at(Vector2(x,game.board.size.y-40))==lane,"키캡 %d의 자리"%lane)
	check(arc.view().lane_at(Vector2(-5,600))==0 and arc.view().lane_at(Vector2(500,600))==3,"화면 끝을 눌러도 가장 가까운 키캡")
	for n in j.notes:
		if n.at>20000:
			break
		at_ms(n.at)
		if n.lane%2:
			var key := InputEventKey.new()
			key.physical_keycode = Arcade.HANDS[4][n.lane]
			key.pressed = true
			arc.handle(key,-1,false)
			at_ms(n.until)
			key.pressed = false
			arc.handle(key,-1,false)
		else:
			var at := Vector2(arc.view().lane_x(n.lane),500)
			touch(at,n.lane,true)
			at_ms(n.until)
			touch(at,n.lane,false)
	var expected := 0
	for n in j.notes:
		if n.at<=20000:
			expected += 2 if n.kind=="hold" else 1
	check(j.hits>=expected*0.95 and arc.view().down.is_empty(),"키보드와 터치로 연주 %d/%d"%[j.hits,expected])
	arc.back()
	check(arc.step==Arcade.Step.PAUSE,"뒤로 가기는 멈춤")
	arc.open()
	check(arc.step==Arcade.Step.HUB and not game.sound.music.playing,"그만두고 오락실로")
	check(arc.shelf.best("keys1")==0,"그만둔 판은 기록하지 않음")
	# 버거: 마지막까지 두고 이름과 결과를 본다.
	arc.open(Arcade.BURGER)
	arc.begin(false)
	j = arc.judge
	for n in j.notes:
		at_ms(n.at)
		if n.kind!="trap" or n.group==arc.judge.notes.filter(func(m): return m.kind=="trap")[0].group:
			touch(Vector2(200,500),0,true)
			touch(Vector2(200,500),0,false)
		arc.update(mini(n.at+10,j.end-1))
	var odd: int = j.notes.filter(func(m): return m.kind=="trap")[0].group
	check("버거?!" in arc.view().verdict(odd) and arc.view().verdict(0)=="명품 버거!","버거 이름")
	arc.update(j.end)
	check(arc.step==Arcade.Step.RESULT and j.extras.size()>=1 and j.rating()<100 and arc.shelf.best("burger")>90,"버거 결과")
	var saved: float = arc.shelf.best("burger")
	arc.begin(true)
	arc.update(arc.judge.end)
	check(arc.step==Arcade.Step.HUB and arc.shelf.best("burger")==saved,"자동 보기는 기록하지 않음")

func squishies():
	var arc = game.arcade
	arc.open(Arcade.TOY)
	game.hud.go.pressed.emit()
	check(arc.step==Arcade.Step.TOY and game.hud.toys.size()==12 and game.sound.music.stream.loop,"말랑이 방")
	for pad in game.hud.toys:
		check(pad.size.x>=44 and pad.size.y>=44 and pad.get_rect().end.y<=game.board.size.y,"말랑이 고르는 칸 크기")
	arc.take_toy(1)
	check(arc.view().kind==3 and "왁뿌볼" in game.hud.tip.text,"없는 말랑이는 얻는 법을 알려 줌")
	for index in 12:
		arc.view().choose(index)
		var jelly = arc.view().jelly
		for i in 180:
			jelly.update(1/60.0)
		check(jelly.stretch()<1.15 and absf(jelly.center.y+jelly.size.y/2-jelly.room.end.y)<jelly.size.y*0.16,"%s 제 모양으로 앉음 %.2f"%[Toys.LIST[index].name,jelly.stretch()])
		var c: Vector2 = jelly.center
		check(jelly.grab(1,c+Vector2(-50,0)) and jelly.grab(2,c+Vector2(50,0)),"두 손가락으로 잡기")
		jelly.drag(1,c+Vector2(-170,-60))
		jelly.drag(2,c+Vector2(170,-60))
		var far := 0.0
		for i in 60:
			jelly.update(1/60.0)
			far = maxf(far,jelly.stretch())
		check(far>1.3 and far<3.0,"%s 늘어남 %.2f"%[Toys.LIST[index].name,far])
		jelly.let_go(1)
		jelly.drag(2,Vector2(9999,-9999))
		for i in 8:
			jelly.update(1/60.0)
		jelly.let_go(2)
		for i in 300:
			jelly.update(1/60.0 if i%7 else 0.4)
		var inside := true
		for p in jelly.pos:
			inside = inside and p.is_finite() and p.x>-60 and p.x<480 and p.y>-60 and p.y<jelly.room.end.y+40
		check(inside and jelly.stretch()<1.15,"%s 던져도 방 안에서 제 모양 %.2f"%[Toys.LIST[index].name,jelly.stretch()])
	var c: Vector2 = game.board.get_global_transform().affine_inverse()*(arc.view().get_global_transform()*arc.view().jelly.center)
	touch(c,4,true)
	check(arc.pokes==1 and arc.view().jelly.grabs.has(4),"누르면 세고 잡음")
	touch(c,4,false)
	check(arc.view().jelly.grabs.is_empty(),"떼면 놓음")
	game.go_back()
	check(game.screen==Mode.ARCADE and arc.in_menu(),"말랑이 방에서 오락실로")

func shelf_rules():
	var file := temp+".broken"
	var out := FileAccess.open(file,FileAccess.WRITE)
	out.store_string("[wax\nrating==")
	out.close()
	var shelf := Shelf.new(file)
	check(shelf.count()==3 and shelf.best("wax")==0,"깨진 파일에서도 시작")
	var left := 0
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with(file.trim_prefix("user://")+".broken-"):
			left += 1
			DirAccess.remove_absolute("user://"+name)
	check(left==1,"깨진 원본은 따로 남김")
	var good := judge_of("burger")
	play_all(good)
	check(shelf.record("burger",good) and not shelf.record("burger",judge_of("burger")),"낮은 점수는 덮어쓰지 않음")
	check(Shelf.new(file).best("burger")==100.0 and Shelf.new(file).best("burger","crown")==1,"다시 읽은 최고 기록")
	check(shelf.add_toy(1) and not shelf.add_toy(1) and not shelf.add_toy(3),"같은 말랑이는 한 번만")

func run():
	charts = JSON.parse_string(FileAccess.get_file_as_string("res://sound/arcade/charts.json"))
	chart_rules()
	judging()
	rewinding()
	shelf_rules()
	game = load("res://main.tscn").instantiate()
	game.records = load("res://game/records.gd").new(temp)
	game.motion_file = temp+".motion"
	game.motion_mode = 2
	game.arcade.shelf = Shelf.new(temp+".arcade")
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var before := FileAccess.get_file_as_string(temp)
	screens()
	playing()
	squishies()
	check(FileAccess.get_file_as_string(temp)==before,"정규 방송 기록은 그대로")
	game.home(0)
	check(game.arcade.stages.is_empty() and Toys.sheets.is_empty(),"나가면 오락실 그림을 놓음")
	game.queue_free()
	await create_timer(0.3).timeout
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with(temp.trim_prefix("user://")):
			DirAccess.remove_absolute("user://"+name)
	print("오락실 검사 %d개 가운데 %d개 실패"%[checks,failed])
	quit(int(failed>0))
