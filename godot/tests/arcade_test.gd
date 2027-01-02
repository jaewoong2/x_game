extends SceneTree

# 오락실 공통 검사. 백룸의 세부 규칙은 maze_test.gd 참고. 채보, 판정 경계, 여러 손가락, 되감기, 홈과 결과, 저장, 말랑이 몸을 확인한다.
const Arcade = preload("res://game/arcade/arcade.gd")
const Claw = preload("res://game/arcade/claw_judge.gd")
const Judge = preload("res://game/arcade/judge.gd")
const Shelf = preload("res://game/arcade/shelf.gd")
const Toys = preload("res://game/arcade/toys.gd")
const Jelly = preload("res://game/arcade/jelly.gd")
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

# 인형이 들려주는 박자도 포함해서 실제로 조용한 간격을 잰다.
func rhythm_events(j: Judge) -> Array:
	var timeline := j.notes.duplicate()
	for n in j.notes:
		if not j.games.is_empty() and j.games[n.group]=="claw":
			timeline.append({"at":n.at-Claw.CALL,"until":n.until-Claw.CALL,"kind":"demo"})
	timeline.sort_custom(func(a,b): return a.at<b.at)
	return timeline

# 채보가 연주할 수 있는 모양인지. 손가락 하나로 같은 키캡을 너무 빨리 두 번 누르게 하지 않는다.
func chart_rules():
	for id in ["wax","keys0","keys1","keys2","burger","remix"]:
		var j := judge_of(id.left(4) if id.begins_with("keys") else id,int(id.right(1)) if id.begins_with("keys") else -1)
		var last := {}
		var free := {}
		var before := -1
		var released := -1
		var rests := 0
		for n in rhythm_events(j):
			if n.kind=="trap":
				continue
			if released>=0:
				check(n.at-released<=1501,id+" 1.5초 안에 다음 박 %d"%n.at)
				rests += int(n.at-released>=1000)
			released = maxi(released,n.until)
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
		check(rests>=8,id+" 여덟 번 이상 짧게 숨 고르기")
		check(j.group_of(0)==0 and j.group_of(j.end)==j.groups.size()-1,id+" 묶음 찾기")
		var song: AudioStream = load("res://sound/arcade/%s.ogg"%(id.left(4) if id.begins_with("keys") else id))
		check(song.get_length()*1000>=j.end-1 and song.get_length()*1000<j.end+3000,id+" 음원 길이")
	check(judge_of("wax").groups.size()==12 and charts.remix.games.count("wax")==6,"왁뿌볼 단독 열두 개와 리믹스 여섯 개")
	var order := Toys.ORDER.duplicate()
	order.sort()
	check(Toys.LIST.size()==20 and order==range(Toys.LIST.size()),"말랑이 수집 순서에 모든 종류가 한 번씩 등장")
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
			j.press(6000+sign*off,0,1)   # 첫 음 앞의 터치는 세지 않으므로 둘째 음으로 잰다.
			var hit: bool = off<=120
			check(j.hits==int(hit) and j.exact==int(off<=55),"판정 경계 %d"%[sign*off])
			# 늦은 121은 이미 놓친 뒤라 같은 박을 두 번 벌하지 않는다.
			check(j.extras.is_empty(),"빈 박은 감점 없음 %d"%[sign*off])
	var trap := only([{"t":2000,"g":0,"p":60,"k":"trap"},{"t":2500,"g":0,"p":60}])
	check(whats(trap.advance(2200))==["pass"] and trap.total==1,"보내야 할 것을 보냄")
	trap = only([{"t":2000,"g":0,"p":60,"k":"trap"},{"t":2500,"g":0,"p":60}])
	check(whats(trap.press(2010,0,1))==["trap"] and trap.lives==4 and trap.extras.size()==1 and not trap.clean(0),"함정을 치면 실수")
	trap.press(2500,0,1)
	check(trap.rating()==50.0 and not trap.crown(),"함정 뒤의 점수")
	var hold := only([{"t":2000,"g":0,"p":60,"k":"hold","e":3000}])
	hold.press(2000,0,7)
	check(hold.release(2400,8).is_empty() and hold.notes[0].held==7,"다른 손가락을 떼도 이어짐")
	check(hold.release(2749,7)[0].why=="early" and hold.combo==0 and hold.lives==4 and hold.hurt_at==2749,"일찍 떼면 바로 하나 차감")
	check(whats(hold.press(2700,0,9))==["grab"] and whats(hold.advance(3000))==["tail"] and hold.hits==2 and not hold.clean(0),"다시 잡으면 끝은 살림")
	hold = only([{"t":2000,"g":0,"p":60,"k":"hold","e":3000},{"t":4000,"g":0,"p":60}])
	check(whats(hold.press(2200,0,7))==["miss","grab"] and hold.extras.is_empty() and hold.holding(),"늦게 눌러도 꾹을 이어 잡음")
	check(hold.release(2300,7).is_empty() and not hold.holding() and hold.notes[0].tail<0,"다시 놓은 것은 또 벌하지 않음")
	hold.press(2400,0,7)
	check(whats(hold.release(2760,7))==["tail"] and hold.hits==1 and hold.combo==1,"이어 잡은 꾹의 끝")
	hold.rewind(3500)
	check(hold.hits==1 and hold.combo==1,"되감아도 이어 잡은 꾹 유지")
	var brief := only([{"t":2000,"g":0,"p":60,"k":"hold","e":2500}])
	check(Judge.free_at(brief.notes[0])==2300,"짧은 꾹은 길이의 일부만 봐줌")
	hold = only([{"t":2000,"g":0,"p":60,"k":"hold","e":3000}])
	hold.press(2000,0,7)
	check(whats(hold.release(2750,7))==["tail"] and hold.crown(),"250 앞에서 떼면 성공")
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

# 같은 칸을 반 박으로 이어 칠 때 늘 늦는 사람도 앞 음부터 차례로 맞힌다.
func reasons():
	var j := only([{"t":2000,"g":0,"p":69},{"t":4000,"g":0,"p":69}])
	j.press(2150,0,1)
	check(j.says=="late" and j.extras.is_empty(),"늦은 탭은 늦었다고 알림")
	j.press(3850,0,1)
	check(j.says=="soon","이른 탭은 빨랐다고 알림")
	j.press(3000,0,1)
	check(j.extras.is_empty() and j.lives==4,"빈 박에는 추가 실수 없음")
	var k := judge_of("keys",1)
	k.press(k.notes[0].at+150,k.notes[0].lane,1)
	check(k.says=="late" and k.extras.is_empty() and k.lives==Judge.LIVES-1,"키캡도 첫 음부터 놓치면 한 개")

func late_runs():
	var j := only([{"t":2000,"g":0,"p":69},{"t":2217,"g":0,"p":69},{"t":2434,"g":0,"p":69}],138.0,4)
	for at in [2112,2329,2546]:
		check(whats(j.press(at,0,1)).has("hit"),"늦은 연타를 놓침 %d"%at)
		j.release(at+40,1)
	check(j.notes.map(func(n): return n.hit)==[2112,2329,2546] and j.extras.is_empty(),"늦은 연타가 앞 음부터 채움")

func hearts():
	var keys := only([{"t":2000,"g":0,"p":60,"l":0},{"t":2000,"g":0,"p":61,"l":2},{"t":2250,"g":0,"p":62,"l":3}],120,4)
	check(keys.press(2000,1,1)[0].why=="wrong" and keys.lives==4,"틀린 키는 화음 중 한 음만 즉시 차감")
	check(keys.press(2001,2,2)[0].what=="hit" and keys.advance(2121).is_empty() and keys.lives==4,"남은 화음은 칠 수 있고 오답 재차감 없음")
	check(keys.advance(2371)[0].what=="miss" and keys.lives==3,"250ms 뒤 다음 음도 놓치면 차감")
	var list := []
	for i in 40:
		list.append({"t":5000+i*600,"g":1,"p":60})
	var chart := {"bpm":100,"start":1000,"ending":40000,"end":41000,"groups":[[0,4900],[4900,20000],[20000,40000]],"notes":[{"t":2000,"g":0,"p":60},{"t":2600,"g":0,"p":60}]+list}
	var j := Judge.new(chart)
	check(whats(j.press(1500,0,1))==["idle"] and j.extras.is_empty(),"첫 음이 오기 전에 눌러 보는 것은 실수가 아님")
	j.advance(4800)
	check(j.lives==3 and not j.clean(0),"첫 묶음도 두 번 놓치면 두 개")
	j.advance(5000+Judge.WINDOW+1)
	check(j.lives==2,"놓치면 하나 줄어듦")
	j.press(5150,0,1)
	j.press(5300,0,1)
	check(j.lives==2,"놓친 뒤 늦은 탭과 빈 박은 추가 차감 없음")
	for i in range(1,21):
		j.press(5000+i*600,0,1)
	check(j.lives==2,"피버 없는 게임은 연속으로 맞혀도 회복 없음")
	j.advance(20000)
	j.advance(22000)
	var then := j.lives
	j.rewind(20000)
	check(then<2 and j.lives==then,"되감아도 목숨은 그대로")
	for ms in range(20000,40000,100):
		j.advance(ms)
	check(j.lives==0,"계속 놓치면 끝")
	var auto := Judge.new(chart,true)
	auto.advance(40000)
	check(auto.lives==5,"자동 보기는 목숨이 줄지 않음")

	for kind in ["keys","burger"]:
		var target := 30 if kind=="keys" else 15
		var notes := []
		for i in 40:
			notes.append({"t":2000+500*i,"g":1,"p":65,"i":"T" if kind=="burger" else ""})
		var run := Judge.new({"bpm":120,"start":2000,"ending":23000,"end":24000,"notes":notes,"lanes":4 if kind=="keys" else 1})
		run.advance(2200)
		run.advance(2700)
		for i in range(2,40):
			run.press(run.notes[i].at,0,1)
			check(run.lives==(3 if run.combo<target else 4),"%s 피버 한 번만 회복 %d"%[kind,run.combo])

# 전부 맞히면 완주하고, 하나 걸러 놓치면 끝난다.
func fair():
	for key in ["wax","burger","keys0","keys1","keys2"]:
		for gap in [0,2]:
			var j := judge_of(key) if not key.begins_with("keys") else judge_of("keys",int(key[-1]))
			var low := 5
			for i in j.notes.size():
				var n: Dictionary = j.notes[i]
				j.advance(n.at)
				if n.kind!="trap" and (gap==0 or i%gap!=gap-1):
					j.press(n.at,n.lane,n.lane)
					if n.kind!="hold":
						j.release(n.at+20,n.lane)
				low = mini(low,j.lives)
			j.advance(j.end)
			check(low==5 if gap==0 else low==0,"%s 완주와 탈락 (누락 간격 %d, 목숨 %d)"%[key,gap,low])

# 버거는 새 빵이 나오고 두 박 뒤에 첫 재료가 오고, 그때까지 재료는 화면 밖에서 들어온다.
func burger_pace():
	var j := judge_of("burger")
	check(j.notes[0].at>=5000,"첫 재료까지 5초")
	for g in j.groups.size():
		var own := j.notes.filter(func(n): return n.group==g)
		check(own[0].at-j.groups[g][0]==(1000 if g==0 else 500) and j.groups[g][1]-own[-1].at>=990,"주문 %d 앞뒤의 틈"%g)
	var v = load("res://game/arcade/burger_stage.gd").new()
	v.size = Vector2(420,800)
	v.live = true
	v.setup(j)
	for g in range(1,j.groups.size()):
		var first: Dictionary = v.by_group[g][0]
		check((first.at-(j.groups[g][0]-j.beat))*v.paces[g]>300,"주문 %d의 첫 재료는 화면 밖에서 출발"%g)
	check(v.paces[0]<v.paces[11],"첫 주문이 더 느림")
	v.free()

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
	check(game.hud.bands.size()==4 and not game.hud.bands[2].disabled and not arc.layer.visible,"정규 방송 옆의 오락실 탭")
	for i in 4:
		for j in range(i+1,4):
			check(not game.hud.bands[i].get_rect().intersects(game.hud.bands[j].get_rect()),"탭끼리 겹치지 않음")
		check(game.hud.bands[i].size.x>=48 and game.hud.bands[i].get_rect().end.x<=420,"탭 크기")
	var regular: int = game.regular_pick
	game.hud.bands[2].pressed.emit()
	check(game.screen==Mode.ARCADE and arc.in_menu() and game.dial.visible and game.dial.slots==8 and game.dial.star,"오락실 홈")
	check(game.hud.bands[2]==game.hud.schedule and "오락실 선택됨" in game.hud.schedule.accessibility_name,"선택한 오락실 이름으로 편성표 열기")
	for i in 4:
		game.menu_view.turn_dial(i)
		check(arc.stages.size()<=2,"다이얼은 현재와 직전 무대만 유지")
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

func opening_beats():
	var arc := game.arcade
	var reduced := game.stage.reduced
	game.stage.reduced = false
	for ch in [Arcade.WAX,Arcade.KEYS,Arcade.BURGER,Arcade.REMIX]:
		arc.open(ch)
		arc.begin(false)
		var j := arc.judge
		var first: int = j.notes[0].at
		check(arc.cues[0].at==first-roundi(j.beat/2) and arc.cues[0].file=="arcade/ready.wav","오락실 %d 반 박 전 예고"%ch)
		check(arc.cues[1].at==first and arc.cues[1].file=="arcade/tap.wav","오락실 %d 첫 입력음"%ch)
		var previous := -1
		for cue in arc.cues:
			check(previous<=cue.at and cue.at<j.end,"오락실 %d 신호 순서와 끝 시각"%ch)
			previous = cue.at
		for left in [4,3,2,1,0]:
			arc.update(first-roundi(left*j.beat)+30)
			var word: String = ["시작!","1","2","3","준비"][left]
			check(game.hud.countdown.text==word and game.hud.countdown.visible,"오락실 %d 첫 타 기준 %s"%[ch,word])
			check(arc.view().demo_age==(30 if left in [1,2,3] else -1),"오락실 %d 자동 시범 %s"%[ch,word])
		check(j.hits==0 and j.lives==5 and j.extras.is_empty(),"오락실 %d 시범 무득점"%ch)
		arc.update(first+roundi(j.beat))
		check(not game.hud.countdown.visible,"오락실 %d 시작 자막 종료"%ch)
	game.stage.reduced = reduced

func empty_taps():
	var arc = game.arcade
	for channel in [Arcade.KEYS, Arcade.BURGER, Arcade.MAZE, Arcade.BIRD, Arcade.CLAW]:
		game.records.data.set_value("tickets","count",5)
		arc.open(channel)
		arc.begin(false)
		var j: Judge = arc.judge
		var at: int = j.notes[0].at - 300
		arc.update(at)
		arc.strike(at,0,3,true)
		arc.strike(at+5,0,3,false)
		arc.update(at+40)
		check(arc.view().swing()>0 and j.hits==0 and j.extras.is_empty() and j.lives==5, "%d 빈 탭은 떼어도 잠깐 움직이고 점수 유지"%channel)
		arc.update(at+200)
		check(arc.view().swing()==0, "%d 빈 탭 복귀"%channel)

func playing():
	var arc = game.arcade
	for channel in [Arcade.KEYS,Arcade.BURGER,Arcade.MAZE,Arcade.BIRD,Arcade.REMIX,Arcade.WAX]:
		game.records.data.set_value("tickets","count",5)
		arc.open(channel)
		game.hud.go.pressed.emit()
		var practice: Judge = arc.judge
		check(practice.lesson and game.hud.has("skip_lessons") and not game.hud.hearts.visible,"오락실 %d 첫 묶음을 따로 연습"%channel)
		arc.update(practice.end-1)
		check(practice.lives==5 and arc.judge==practice,"오락실 %d 놓쳐도 끝까지 연습"%channel)
		arc.update(practice.end)
		check(arc.judge!=practice and not arc.judge.lesson and arc.judge.hits==0 and arc.judge.lives==5,"오락실 %d 연습 후 본게임으로"%channel)
	# 왁뿌볼에서 화면을 직접 눌러 앞의 볼을 다 깨고, 뒤는 놓친다.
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
	squeezing(j)
	var cut: int = j.groups[3][0]+900
	at_ms(cut)
	arc.update(cut)
	var hits := j.hits
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(arc.step==Arcade.Step.PAUSE and not game.sound.music.playing and game.hud.has("go"),"앱을 벗어나면 멈춤")
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(arc.step==Arcade.Step.PAUSE and j.hits==hits,"돌아와도 저절로 이어지지 않음")
	var paused_at: int = arc.from_ms
	game.hud.demo.pressed.emit()
	check(arc.judge.watch and arc.judge.end==j.groups[3][1],"두 박 앞에서 준비해도 멈춘 볼까지 시범")
	arc.update(arc.judge.end-1)
	arc.update(arc.judge.end)
	check(arc.step==Arcade.Step.PAUSE and arc.judge==j and arc.from_ms==paused_at and j.hits==hits,"시범을 봐도 멈춘 위치와 점수 보존")
	arc.resume()
	check(arc.step==Arcade.Step.COUNT and game.hud.count.text=="3","셋을 세고 이어 함")
	arc.count_until = 0
	arc.tick()
	check(arc.step==Arcade.Step.PLAY and arc.from_ms<=j.groups[3][0] and arc.from_ms>=j.groups[3][0]-j.beat*2-1,"묶음 두 박 앞에서 이어짐")
	arc.update(j.end)
	check(arc.step==Arcade.Step.RESULT and arc.fresh_toys==[0,2,5] and arc.shelf.count()==6,"말끔히 깬 볼의 말랑이만 얻음")
	check(arc.news=="새 말랑이 3개를 꺼냈어요!" and game.wall.visible and is_equal_approx(arc.shelf.best("wax/1"),j.rating()),"왁뿌볼 결과와 기록")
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
	check(arc.step==Arcade.Step.RESULT and j.extras.size()>=1 and j.rating()<100 and arc.shelf.best("burger/1")>90,"버거 결과")
	var saved: float = arc.shelf.best("burger/1")
	arc.begin(true)
	arc.update(arc.judge.end)
	check(arc.step==Arcade.Step.RESULT and game.hud.go.text=="직접 하기" and arc.shelf.best("burger/1")==saved,"자동 보기 뒤 기록 변경 없이 직접 하기 안내")

# 콤보 연출은 판정을 읽기만 한다. 30에 피버, 80에 슈퍼 피버, 50마다 알림이 뜨고 끊기면 꺼진다.
func fever():
	var v = load("res://game/arcade/keys_stage.gd").new()
	v.size = Vector2(420,800)
	v.live = true
	var j := judge_of("keys",1)
	v.setup(j)
	var seen := []
	var last := -1
	for n in j.notes:
		if j.combo>=101:
			break
		var score := [j.hits,j.exact,j.lives]
		v.react(j.advance(n.at),n.at)
		v.react(j.press(n.at,n.lane,n.lane),n.at)
		v.refresh(n.at)
		check(j.hits>=score[0] and v.tier==int(j.combo>=30)+int(j.combo>=80),"콤보 %d의 조명 단계"%j.combo)
		if v.surge_at!=last and v.surge_at>=0:
			last = v.surge_at
			seen.append(v.surge_says)
	check(seen==["피버!","50콤보!","슈퍼 피버!","100콤보!"],"피버와 콤보 알림 %s"%[seen])
	check(v.heat==1.0 and v.gold==1.0,"슈퍼 피버의 조명")
	check(not v.booms.is_empty() and v.booms.size()<30 and v.booms.all(func(b): return v.t-b.at<=v.BOOM),"폭죽은 방금 친 자리에서만 터짐")
	v.rewound()
	check(v.tier==2 and v.surge_at<0 and v.heat==1.0,"이어 하면 알림 없이 조명만 이어짐")
	check(v.booms.is_empty(),"이어 하면 지난 폭죽은 사라짐")
	var late: int = v.t+3000
	v.react(j.advance(late),late)
	v.refresh(late)
	check(j.combo==0 and v.tier==0 and v.broke_at==late and v.heat==0.0 and v.surge_at<0,"끊기면 조명이 꺼짐")
	var auto := judge_of("keys",1,true)
	v.setup(auto)
	v.react(auto.advance(40000),40000)
	check(v.booms.is_empty(),"자동 보기에는 폭죽이 없음")
	check(auto.combo>80 and v.tier==0 and v.surge_at<0,"자동 보기에는 피버가 없음")
	v.free()
	burger_fever()

# 버거의 콤보·타격 연출. 15에 피버, 30에 슈퍼 피버, 50에 알림이 뜨고 끊기면 꺼진다. 판정은 바꾸지 않는다.
func burger_fever():
	var v = load("res://game/arcade/burger_stage.gd").new()
	v.size = Vector2(420,800)
	v.live = true
	var j := judge_of("burger")
	v.setup(j)
	var seen := []
	var last := -1
	for n in j.notes:
		if n.kind=="trap":
			continue
		if j.combo>=52:
			break
		var score := [j.hits,j.exact,j.lives]
		v.react(j.advance(n.at),n.at)
		v.react(j.press(n.at,0,1),n.at)
		v.refresh(n.at)
		check(j.hits>=score[0] and v.tier==int(j.combo>=15)+int(j.combo>=30),"버거 콤보 %d의 조명 단계"%j.combo)
		if v.surge_at!=last and v.surge_at>=0:
			last = v.surge_at
			seen.append(v.surge_says)
	check(seen==["피버!","슈퍼 피버!","50콤보!"],"버거 피버와 콤보 알림 %s"%[seen])
	check(v.heat==1.0 and v.gold==1.0,"버거 슈퍼 피버의 조명")
	check(not v.booms.is_empty() and v.booms.size()<20 and v.booms.all(func(b): return v.t-b.at<=v.BOOM),"버거 타격 연출은 최근 맞힌 자리만 유지")
	v.rewound()
	check(v.tier==2 and v.surge_at<0 and v.heat==1.0 and v.booms.is_empty(),"버거 이어 하면 알림과 지난 폭죽 없이 조명만 이어짐")
	var late: int = v.t+4000
	v.react(j.advance(late),late)
	v.refresh(late)
	check(j.combo==0 and v.tier==0 and v.broke_at==late and v.broke_many>=3 and v.heat==0.0 and v.surge_at<0,"버거 콤보가 끊기면 조명이 꺼짐")
	var auto := judge_of("burger",-1,true)
	v.setup(auto)
	for n in auto.notes:
		if n.at>45000:
			break
		v.react(auto.advance(n.at),n.at)
		v.refresh(n.at)
	check(auto.combo>=30 and v.tier==0 and v.heat==0.0 and v.surge_at<0,"버거 자동 보기에는 피버가 없음")
	v.free()

# 왁스는 누른 곳부터 갈라지고 볼은 손가락을 따라 눌린다. 판정에는 영향이 없다.
func squeezing(j: Judge):
	var v = game.arcade.view()
	# 볼이 멈춰 있는 동안 두 번째 박을 기다리며 만져 본다. 첫 박은 놓친 것으로 둔다.
	var n: Dictionary = j.notes.filter(func(m): return m.group==3)[1]
	var from: int = j.groups[3][0]+150
	at_ms(from)
	game.arcade.update(from)
	check(v.harm.count(0.0)==v.plates.size() and v.presses.is_empty(),"새 볼은 말끔함")
	var hits := j.hits
	var at: Vector2 = v.middle()+Vector2(0.4,0.2)*v.radius()
	v.grip(7,v.aim(at),from+10)
	v.refresh(from+120)
	check(v.depth(v.presses[0])>0.95 and v.harm.count(0.0)==v.plates.size(),"누르고 있으면 움푹, 박자가 아니면 안 깨짐")
	var move := InputEventScreenDrag.new()
	move.index = 7
	move.position = game.board.get_global_transform()*(at+Vector2(-90,0))
	game.arcade.handle(move,-3,false)
	check(v.presses[0].at.x<0.4,"끌면 자국이 따라옴")
	v.let_go(7,from+130)
	v.refresh(from+900)
	check(absf(v.depth(v.presses[0]))<0.1 and j.hits==hits and j.extras.is_empty(),"떼면 돌아옴")
	v.refresh(n.at)
	v.react([{"what":"hit","why":"exact","note":n.merged({"hit":n.at})}] as Array[Dictionary],n.at)
	var near := 0
	for i in v.plates.size():
		if v.harm[i]>0:
			near = maxi(near,int(v.centers[i].distance_to(v.spot(n))>0.8))
	check(v.harm.count(0.0)<v.plates.size() and near==0,"누른 자리 둘레만 갈라짐")
	v.t = n.at+2000
	check(absf(v.depth(v.presses[-1])-v.LEFT)<0.02,"친 자리는 조금 찌그러진 채 남음")
	for kind in v.kinds:
		var area := 0.0
		for cell in kind:
			for i in cell.size():
				area += cell[i].cross(cell[(i+1)%cell.size()])/2
		check(absf(area-PI)<0.02 and kind.size()==v.SPLIT,"왁스 조각이 볼을 빈틈없이 덮음")
	v.group = -1

func remix():
	var arc = game.arcade
	arc.open(Arcade.REMIX)
	check(game.dial.value==Arcade.REMIX and game.hud.name.text=="오락실","마지막 별은 오락실 리믹스")
	var preview := {}
	for ms in [1200,3200,5200,9200,11200,13600,1200]:
		arc.preview(ms)
		preview[arc.active] = true
	check(preview.size()==6 and arc.active==Arcade.WAX,"리믹스 미리보기 여섯 게임과 반복")
	game.stage.reduced = true
	arc.open()
	var frozen: int = arc.preview_ms
	arc.preview(9300)
	check(arc.active==Arcade.WAX and frozen==arc.preview_ms,"동작 줄이기에서는 리믹스 미리보기 정지")
	game.stage.reduced = false
	var toys: int = arc.shelf.count()
	var wax: float = arc.shelf.best("wax/1")
	arc.begin(true)
	var j: Judge = arc.judge
	check(j.groups.size()==18 and j.games.size()==18 and j.end==74000,"리믹스 18구간 74초")
	for ms in range(0,j.end,100):
		arc.update(ms)
		if ms>=4000 and ms%4000==500:
			check(not game.hud.help.visible,"전환 뒤 첫 타에 조작 안내 종료")
		if ms%4000==3200 and ms<j.ending-4000:
			check(game.hud.help.visible and "다음은" in game.hud.help.text,"다음 게임을 두 박 전부터 안내")
	arc.update(j.end)
	check(arc.shelf.setting("dolls",[]).is_empty(),"시범에서 뽑은 인형은 저장하지 않음")
	check(j.crown() and arc.step==Arcade.Step.RESULT and arc.shelf.best("remix")==0 and arc.shelf.count()==toys,"자동 보기 완주와 기록 보호")
	game.hud.go.pressed.emit()
	j = arc.judge
	check(not j.watch and game.sound.music.stream==arc.stream("arcade/remix.ogg"),"시범에서 같은 곡 직접 하기")
	for g in j.groups.size():
		var start := int(j.groups[g][0])
		arc.update(start)
		check(arc.active==Arcade.ACTS[j.games[g]] and arc.view().visible and arc.view().judge==j,"리믹스 %d구간 전환과 판정 공유"%g)
		if g in [1,2,3,4,5,6,7,13,14]:
			var lead := start if j.games[g-1]=="claw" else start-1000
			at_ms(start+700)
			arc.pause()
			check(arc.step==Arcade.Step.PAUSE and arc.from_ms==lead,"전환 재개 시 직전 인형의 구출 박자는 반복하지 않음")
			game.hud.demo.pressed.emit()
			arc.update(start+500)
			check(arc.judge.watch and arc.active==Arcade.ACTS[j.games[g]],"시범도 리믹스의 같은 게임으로 전환")
			game.go_back()
			check(arc.step==Arcade.Step.PAUSE and arc.view().judge==j and arc.from_ms==lead,"시범 중단 뒤 리믹스 판정 복원")
			arc.resume()
			arc.count_until = 0
			arc.tick()
			arc.update(arc.from_ms)
			arc.update(start)
		for n in j.notes:
			if n.group!=g or n.kind=="trap":
				continue
			arc.update(n.at-10)
			at_ms(n.at)
			var x: float = arc.view().lane_x(n.lane) if arc.active==Arcade.KEYS else 210.0
			var point: Vector2 = arc.view().button(n.lane).get_center() if arc.active in [Arcade.BIRD,Arcade.MAZE] else Vector2(x,500)
			if arc.active==Arcade.CLAW:
				point.x = 100+220*n.lane
			if arc.active==Arcade.MAZE:
				check(arc.view().maze.direction()==n.lane,"복도와 진행 방향 일치")
			touch(point,0,true)
			at_ms(n.until)
			touch(point,0,false)
			arc.update(n.until+1)
	check(j.hits==j.total and j.combo==j.total and j.lives==5,"여섯 게임을 터치로 완주하고 콤보와 목숨 유지")
	arc.update(j.ending)
	check(arc.view().still and arc.view().before.toys.size()==6,"마지막 네 박에 이번 판의 말랑이 모음")
	arc.update(j.end)
	check(arc.step==Arcade.Step.RESULT and arc.shelf.best("remix")==100 and arc.shelf.best("wax/1")==wax,"리믹스 결과와 개별 기록 분리")
	check(Shelf.new(arc.shelf.path).setting("dolls",[])==[0,4] and arc.shelf.best("claw/1")==0,"리믹스에서 진열장만 공유하고 중복 인형 제외")
	check(arc.fresh_toys.size()==6 and arc.shelf.count()==toys+6,"왁뿌볼 여섯 개에서만 말랑이 보상")
	arc.open()
	check(arc.pick==Arcade.REMIX and game.dial.crowns[Arcade.REMIX],"리믹스 별로 돌아와 왕관 표시")
	arc.begin(false)
	for ms in range(0,15000,100):
		arc.update(ms)
		if arc.step==Arcade.Step.DOWN:
			break
	check(arc.step==Arcade.Step.DOWN and arc.active==Arcade.KEYS,"리믹스 키캡에서 목숨을 모두 잃으면 멈춤")
	arc.down_until = 0
	arc.tick()
	check(arc.step==Arcade.Step.RESULT and arc.fresh_toys.is_empty() and arc.shelf.best("remix")==100,"도중 탈락해도 보상과 최고 기록 보호")
	for game_id in ["bird","backrooms"]:
		var trial: Judge = arc.make_judge(charts.remix,false)
		var group := trial.games.find(game_id)
		var begin := int(trial.groups[group][0])
		var first: Dictionary = trial.notes.filter(func(n): return n.group==group)[0]
		trial.rewind(begin)
		trial.press(first.at,1-first.lane,0)
		check(first.missed and trial.lives==4,game_id+" 리믹스 반대 방향은 한 번만 감점")
		trial.advance(first.at+Judge.WINDOW+1)
		trial.rewind(begin)
		trial.press(first.at,first.lane,0)
		check(first.hit==first.at and not first.missed and trial.lives==4,game_id+" 리믹스 재개 후 첫 타와 남은 목숨")
	var rules := judge_of("remix")
	rules.press(4200,0,1)
	check(rules.extras.is_empty(),"리믹스 키캡은 빈 키 허용")
	rules.press(8200,0,1)
	check(rules.extras.is_empty(),"리믹스 버거도 빈 박 허용")

func remix_claw():
	var arc = game.arcade
	var mix = arc.mix
	for mode in [mix.NORMAL,mix.HARD,mix.PRO]:
		mix.version = mode
		var crane := arc.make_judge(arc.course_data(),false) as Claw
		check(crane.games.count("claw")==2,"리믹스에서 집게 두 번")
		for g in [6,13]:
			var r := crane.rounds[g]
			var start := int(crane.groups[g][0])
			crane.rewind(start)
			check(r.notes.size()==(5 if mode==mix.HARD else 3) and r.duet==(g==13),"버전별 집게 응답과 좌우 조작")
			for i in r.notes.size():
				var n: Dictionary = r.notes[i]
				check(n.lane==(i%2 if r.duet else 0) and n.at==start+Claw.CALL+i*(250 if mode==mix.HARD else 500),"인형 시범과 응답 간격")
				if i>0 or r.duet:
					crane.press(n.at,1-n.lane if i==0 else n.lane,1)
			check(r.state==Claw.State.SLIP and crane.lives==5,"한 번 놓치거나 좌우를 틀리면 구출 기회")
			var score := crane.hits
			crane.press(r.rescue+crane.window_ms,0,1)
			check(r.state==Claw.State.SAVED and crane.lives==5 and crane.hits==score,"구출 경계에서 하트와 인형만 유지")
			crane.rewind(start)
			check(r.state==Claw.State.WAIT and r.notes[0].hit<0,"다시 들을 때 집게 초기화")
			for n in r.notes:
				if not n.smash:
					crane.press(n.at,n.lane,1)
			crane.press(r.rescue+crane.window_ms+1,0,1)
			crane.advance(start+4000)
			check(r.state==Claw.State.LOST and crane.lives==4,"구출 범위를 벗어나면 한 번만 감점")
			crane = arc.make_judge(arc.course_data(),false) as Claw
	mix.version = mix.NORMAL

func remix_options():
	var arc = game.arcade
	var previous = arc.shelf
	var mix = arc.mix
	arc.shelf = Shelf.new(temp+".mix")
	game.records.data.set_value("tickets","count",5)
	arc.open(Arcade.REMIX)
	game.hud.links[0].pressed.emit()
	check(arc.step==Arcade.Step.MIX and game.menu_view.in_menu() and not game.dial.visible and not arc.layer.visible,"오락실 리믹스 버전과 빠르기 창")
	check(not game.hud.rates[0].disabled and game.hud.rates[2].disabled,"기본과 느림으로 시작")
	game.hud.edition_types[1].pressed.emit()
	check(mix.version==mix.NORMAL and "70%" in game.hud.level_tip.text,"잠긴 하드 안내")
	game.hud.edition_types[2].pressed.emit()
	check(mix.version==mix.NORMAL and "별 셋" in game.hud.level_tip.text,"잠긴 프로 안내")
	game.hud.rates[0].pressed.emit()
	game.hud.watch.pressed.emit()
	check(is_equal_approx(game.sound.music.pitch_scale,0.92) and arc.judge.watch,"느리게 자동 보기")
	arc.update(arc.judge.end)
	check(arc.shelf.data.get_sections().is_empty() and game.tickets.left()==5,"시범과 선택은 시청권과 기록 보존")
	var half := only([{"t":2000,"g":0,"p":70},{"t":3000,"g":0,"p":72}])
	half.press(2000,0,1)
	for i in 3:
		arc.shelf.record("remix",half)
		check(mix.max_speed()==2 and mix.locked(mix.HARD).is_empty()==(i==2),"기본 50%% %d번으로 다음 빠르기와 하드 열기"%(i+1))
	arc.shelf = Shelf.new(arc.shelf.path)
	check(mix.locked(mix.HARD).is_empty(),"하드 해금 횟수 저장")
	arc.shelf.data.clear()
	arc.shelf.data.set_value("remix","rating",70)
	arc.open()
	game.hud.links[0].pressed.emit()
	game.hud.edition_types[1].pressed.emit()
	game.hud.rates[2].pressed.emit()
	check(arc.record_key()=="remix/hard108" and game.hud.rates[3].disabled,"기존 70% 기록으로 하드와 ×1.08 열기")
	game.hud.go.pressed.emit()
	check(arc.judge.lesson and arc.judge.total==5 and game.tickets.left()==4,"하드 연습부터 선택한 채보와 시청권 한 장")
	arc.update(arc.judge.end)
	var j: Judge = arc.judge
	check(not j.lesson and j.total==133 and game.tickets.left()==4,"하드 본게임으로 전환")
	check(is_equal_approx(game.sound.music.pitch_scale,1.08) and mix.bpm()==130,"음원과 표시 빠르기")
	at_ms(0)
	game.clock.start_us -= 1000000
	check(absi(game.clock.elapsed()-1080)<10,"판정 시계에 배속 적용")
	at_ms(4700)
	arc.pause()
	game.hud.demo.pressed.emit()
	check(arc.judge.watch and arc.judge.total==133 and is_equal_approx(game.encore_speed,1.08),"하드 시범도 같은 채보와 빠르기")
	game.go_back()
	arc.resume()
	check(arc.step==Arcade.Step.COUNT and absi(arc.count_until-Time.get_ticks_msec()-1389)<40,"배속에 맞춰 세 박 세기")
	arc.count_until = 0
	arc.tick()
	check(arc.judge==j and is_equal_approx(game.sound.music.pitch_scale,1.08),"재개 후 채보와 배속 유지")
	# 첫 구간까지 포함해 실제 여섯 무대를 모두 잇는다.
	game.hud.pause.pressed.emit()
	arc.begin(false)
	j = arc.judge
	for n in j.notes:
		arc.update(n.at-40)
		if n.has("level"):
			check(n.level>=0 and n.level<=4,"하드 비행 높이")
		if n.kind!="trap":
			arc.strike(n.at,n.lane,1,true)
			arc.strike(n.until,n.lane,1,false)
	arc.update(j.end)
	check(j.crown() and j.combo==133 and game.encore_speed==1.0,"하드 완주와 결과에서 배속 해제")
	check(arc.shelf.best("remix")==70 and Shelf.new(arc.shelf.path).best("remix/hard108")==100 and arc.best(arc.REMIX,"crown")==1,"버전과 빠르기별 최고 기록 및 왕관 분리")
	check(mix.max_speed()==3 and mix.locked(mix.PRO).is_empty(),"하드 ×1.08 왕관으로 ×1.16과 프로 PD 열림")
	for i in 3:
		arc.shelf.record(mix.key(i%2,3),half)
		check(mix.max_speed()==(4 if i==2 else 3),"일반과 하드 ×1.16 성공 횟수 합산")
	arc.open()
	game.hud.links[0].pressed.emit()
	game.hud.rates[4].pressed.emit()
	game.hud.edition_types[2].pressed.emit()
	check(not game.hud.has("rates") and mix.rate()==1.0 and arc.record_key()=="remix/pro","프로 PD는 기본 빠르기")
	for offset in [42,43,92,93]:
		var pro: Judge = arc.make_judge(arc.course_data(),false)
		pro.press(pro.notes[0].at+offset,0,0)
		check(pro.total==91 and pro.hits==int(offset<=92) and pro.exact==int(offset<=42),"프로 PD 판정 경계 %dms"%offset)
		var hold: Dictionary = pro.notes.filter(func(n): return n.kind=="hold")[0]
		check(Judge.free_at(hold)==hold.until-92,"프로 PD 꾹 끝 판정")
	game.hud.go.pressed.emit()
	arc.go_live()
	play_all(arc.judge)
	arc.update(arc.judge.end)
	check(arc.shelf.best("remix/pro")==100 and arc.shelf.best("remix")==70,"프로 PD 완주와 기록 분리")
	arc.open()
	arc.mix_menu()
	game.hud.edition_types[0].pressed.emit()
	check(mix.rate()==1.24 and arc.record_key()=="remix/live124","프로를 나가면 빠르기 복원")
	game.go_back()
	check(arc.step==Arcade.Step.HUB and arc.judge.total==91 and game.dial.visible,"닫으면 일반 채보 미리보기")
	arc.begin(true)
	check(is_equal_approx(game.sound.music.pitch_scale,1.24),"최고 빠르기 재생")
	arc.pause()
	arc.open(arc.BIRD)
	arc.begin(true)
	check(game.encore_speed==1.0 and game.sound.music.pitch_scale==1.0 and arc.judge.window_ms==Judge.WINDOW,"개별 게임은 원래 빠르기와 판정")
	arc.open(arc.REMIX)
	arc.mix_menu()
	for mode in [mix.NORMAL,mix.HARD]:
		game.hud.edition_types[mode].pressed.emit()
		var test: Judge = arc.make_judge(arc.course_data(),false)
		var last := -1
		for n in rhythm_events(test):
			if last>=0:
				check(n.at-last>=250 and n.at-last<=1500,"리믹스 음 사이 간격 %d"%n.at)
			last = n.until
		for i in mix.RATES.size():
			game.hud.rates[i].pressed.emit()
			game.hud.watch.pressed.emit()
			var rate: float = mix.RATES[i]/100.0
			check(is_equal_approx(game.sound.music.pitch_scale,rate) and is_equal_approx(game.encore_speed,rate),"재생과 판정 배속 "+mix.label())
			var watch: Judge = arc.judge
			var knocks: Array = arc.cues.filter(func(c): return c.file.ends_with("claw_knock.wav"))
			var answers := watch.notes.filter(func(n): return watch.games[n.group]=="claw")
			check(knocks.map(func(c): return c.at+Claw.CALL)==answers.map(func(n): return n.at),"배속별 시범 노크와 응답 일치 "+mix.label())
			for t in range(0,watch.end,250):
				arc.update(t)
			arc.update(watch.end)
			check(watch.crown() and watch.total==test.total,"자동 보기 완주 "+mix.label())
			arc.open()
			arc.mix_menu()
	mix.choose_version(mix.NORMAL)
	mix.choose_speed(mix.BASE)
	arc.shelf = previous
	arc.open()

func falling():
	var arc = game.arcade
	arc.open(Arcade.KEYS)
	arc.begin(false)
	check(game.hud.hearts.visible and game.hud.hearts.lives==5,"하트 다섯 개로 시작")
	var ms := 0
	while arc.step==Arcade.Step.PLAY and ms<60000:
		at_ms(ms)
		arc.update(ms)
		ms += 50
	check(arc.step==Arcade.Step.DOWN and arc.judge.lives==0 and game.hud.has("down") and not game.sound.music.playing,"목숨이 다 되면 멈춤")
	var hits: int = arc.judge.hits
	touch(Vector2(50,600),0,true)
	arc.pause()
	check(arc.step==Arcade.Step.DOWN and arc.judge.hits==hits,"끝난 뒤의 입력은 받지 않음")
	arc.down_until = 0
	arc.tick()
	check(arc.step==Arcade.Step.RESULT and "NG" in arc.news,"결과로 이어짐")
	arc.begin(true)
	check(not game.hud.hearts.visible,"자동 보기에는 하트가 없음")
	arc.open()

# 직후에 다시 펴져도 한 프레임이라도 그물눈이 접히면 테두리가 잘린다.
func intact(jelly: Jelly) -> bool:
	var room := jelly.room.grow(0.01)
	for i in jelly.pos.size():
		if not jelly.pos[i].is_finite() or (jelly.solid[i] and not room.has_point(jelly.pos[i])):
			return false
	var cell_area := jelly.size.x*jelly.size.y/((Jelly.N-1)*(Jelly.N-1))
	for i in range(0,jelly.faces.size(),3):
		var a := jelly.pos[jelly.faces[i]]
		var b := jelly.pos[jelly.faces[i+1]]
		var c := jelly.pos[jelly.faces[i+2]]
		if (b-a).cross(c-a)<cell_area*0.01:
			return false
	return true

func press_edges(jelly: Jelly, title: String):
	for direction: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN,
			Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		jelly.place(jelly.room.get_center())
		var held := jelly.grab(1,jelly.center)
		jelly.drag(1,jelly.center+direction*jelly.room.size)
		var whole := true
		var contact := Vector2.ZERO
		for frame in 40:
			if frame==28:
				jelly.let_go(1)
			jelly.update(0.1 if frame==5 else 1.0/60)
			whole = whole and intact(jelly)
			if frame<28:
				for i in jelly.pos.size():
					if jelly.solid[i]:
						contact = contact.max((jelly.pos[i]-jelly.room.get_center())*direction)
		var reached := contact+Vector2(0.01,0.01)-jelly.room.size*direction.abs()/2
		check(held and reached.x>=0 and reached.y>=0 and whole,"%s 경계 %s에 눌렀다 떼도 그물 유지"%[title,direction])

func toy_swipe(start: Vector2, end: Vector2):
	touch(start,7,true)
	var event := InputEventScreenDrag.new()
	event.index = 7
	event.position = game.board.get_global_transform()*end
	game.arcade.handle(event,7,false)
	touch(end,7,false)

func toy_picker():
	var arc = game.arcade
	var stage = arc.view()
	var picker = game.hud.picker
	var reduced: bool = stage.reduced
	stage.reduced = true
	var bar: Vector2 = picker.position+picker.ROW.get_center()
	var more: Vector2 = picker.position+picker.MORE.get_center()
	check(picker.size.y<=100 and stage.jelly.size.x>=280 and stage.floor_y()>=stage.size.y-144,"큰 말랑이와 한 줄 선택 바")
	check(picker.owned==range(20).filter(arc.shelf.has_toy) and picker.row.get_child_count()==arc.shelf.count(),"한 줄에는 모은 것만")
	var count: int = arc.pokes
	toy_swipe(bar,bar-Vector2(0,90))
	check(picker.expanded and picker.sheet.visible and not picker.strip.visible and stage.drawer_lift>250,"위로 밀면 전체 목록")
	check(picker.position.y+picker.grid.back().get_rect().end.y<=stage.size.y,"펼쳐도 마지막 줄을 누를 수 있음")
	var locked: Vector2 = picker.position+picker.grid[1].get_rect().get_center()
	toy_swipe(locked,locked)
	check(stage.kind==3 and picker.expanded and "말랑 개봉쇼" in picker.hint.text and "고양이" in picker.heading.text,"잠긴 칸의 이름과 얻는 법")
	game.go_back()
	check(arc.step==Arcade.Step.TOY and not picker.expanded and stage.drawer_lift==0,"뒤로 가면 목록부터 접음")
	toy_swipe(more,more)
	check(picker.expanded,"격자 단추로 전체 목록")
	var cloud: Vector2 = picker.position+picker.grid[8].get_rect().get_center()
	toy_swipe(cloud,cloud)
	check(stage.kind==8 and not picker.expanded and game.hud.name.text=="구름" and arc.shelf.setting("toy",-1)==8,"고르면 바로 접고 선택 저장")
	toy_swipe(bar,bar-Vector2(0,100))
	toy_swipe(cloud,cloud+Vector2(0,90))
	check(not picker.expanded and stage.kind==8,"칸에서 아래로 끌면 선택 없이 접음")
	toy_swipe(more,more)
	toy_swipe(Vector2(200,240),Vector2(200,240))
	check(not picker.expanded and arc.pokes==count and stage.marks.is_empty(),"목록 바깥을 눌러 닫아도 무대에 입력이 새지 않음")
	toy_swipe(stage.jelly.center,more)
	check(arc.pokes==count+1 and not picker.expanded and stage.jelly.grabs.is_empty(),"말랑이를 선택 바까지 끌어도 손을 놓음")
	arc.take_toy(3)
	stage.reduced = reduced

func squishies():
	var arc = game.arcade
	arc.open(Arcade.TOY)
	game.hud.go.pressed.emit()
	check(arc.step==Arcade.Step.TOY and game.hud.toys.size()==Toys.LIST.size() and game.sound.music.stream.loop,"말랑이 방")
	for pad in game.hud.toys:
		check(pad.size.x>=44 and pad.size.y>=44 and pad.get_rect().end.y<=game.board.size.y,"말랑이 고르는 칸 크기")
	toy_picker()
	arc.take_toy(1)
	check(arc.view().kind==3 and "말랑 개봉쇼" in game.hud.tip.text,"없는 말랑이는 얻는 법을 알려 줌")
	var sounds := {}
	var pulses := {}
	for index in Toys.LIST.size():
		arc.view().choose(index)
		var toy: Dictionary = Toys.LIST[index]
		var jelly = arc.view().jelly
		for i in 180:
			jelly.update(1/60.0)
		check(intact(jelly),"%s 바닥에 앉아도 테두리 유지"%Toys.LIST[index].name)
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
		press_edges(jelly,Toys.LIST[index].name)
		jelly.place(jelly.room.get_center())
		check(arc.view().press(4,jelly.center) and jelly.grabs.has(4),"누르면 잡음")
		check(game.sound.last=="arcade/toy_%s_press.wav"%toy.sound,"%s 누르는 소리"%toy.name)
		sounds[game.sound.last] = true
		jelly.update(1.0/30)
		check(intact(jelly) and jelly.span.x<jelly.size.x,"%s 가운데를 누르면 오므라듦"%toy.name)
		arc.view().release(4)
		check(game.sound.last=="arcade/toy_%s_lift.wav"%toy.sound,"%s 놓는 소리"%toy.name)
		sounds[game.sound.last] = true
		pulses[toy.buzz] = true
	check(arc.view().masks.size()==Toys.LIST.size(),"말랑이별 충돌점 보관")
	for mask in arc.view().masks.values():
		check(mask is PackedByteArray and mask.size()==Jelly.N*Jelly.N,"충돌점만 보관")
	check(pulses.size()==Toys.LIST.size(),"재질마다 다른 진동 길이")
	check(sounds.size()==2*Toys.LIST.size(),"말랑이마다 전용 누름·놓기 효과음")
	for path in sounds:
		var clip = arc.stream(path)
		check(clip is AudioStreamWAV and clip.get_length()>0 and not clip.loop_mode,path+" 재생 가능")
	var c: Vector2 = game.board.get_global_transform().affine_inverse()*(arc.view().get_global_transform()*arc.view().jelly.center)
	var before: int = arc.pokes
	touch(c,4,true)
	check(arc.pokes==before+1 and arc.view().jelly.grabs.has(4),"누르면 세고 잡음")
	touch(c,4,false)
	check(arc.view().jelly.grabs.is_empty(),"떼면 놓음")
	game.go_back()
	check(game.screen==Mode.ARCADE and arc.in_menu(),"말랑이 방에서 오락실로")

func collect_toys():
	var arc := game.arcade
	arc.shelf = Shelf.new(temp+".collection")
	game.records.data.set_value("tickets","count",5)
	for expected in [12,5,0]:
		arc.open(Arcade.WAX)
		arc.begin(false)
		var prizes: Array = arc.view().toys
		check(prizes.size()==12 and prizes.all(func(i): return prizes.count(i)==1),"한 판의 볼 열두 개에 중복 없음")
		play_all(arc.judge)
		arc.finish()
		check(arc.fresh_toys.size()==expected,"개봉쇼 완주 때 미보유 말랑이 %d개"%expected)
		arc.shelf = Shelf.new(arc.shelf.path)
		check(arc.shelf.count()==(15 if expected==12 else 20),"재시작해도 수집 개수 유지")
		if expected==5:
			arc.visit(arc.fresh_toys[0])
			check(arc.view().kind==15,"두 번째 판의 첫 새 말랑이는 별 젤리")
			var picker = game.hud.picker
			var bar: Vector2 = picker.position+picker.ROW.get_center()
			var before: float = picker.scroll
			toy_swipe(bar+Vector2(110,0),bar-Vector2(110,0))
			check(picker.scroll>before and arc.view().kind==15 and not picker.expanded,"가로로 밀 때는 선택하지 않음")
			var last: Vector2 = picker.position+picker.ROW.end-Vector2(36,36)
			toy_swipe(last,last)
			check(arc.view().kind==19 and Shelf.new(arc.shelf.path).setting("toy",-1)==19,"마지막 칸 김밥 선택 저장")
	# 이전 버전에서 열두 개를 모은 기록에 새 번호만 추가된다.
	arc.shelf = Shelf.new(temp+".legacy")
	for i in 12:
		arc.shelf.add_toy(i)
	arc.shelf.choose("toy",10)
	arc.shelf = Shelf.new(arc.shelf.path)
	arc.open(Arcade.TOY)
	check(arc.view().kind==10 and arc.shelf.count()==12,"기존 선택과 열두 종 유지")
	arc.open(Arcade.WAX)
	arc.begin(false)
	play_all(arc.judge)
	arc.finish()
	check(arc.fresh_toys==range(12,20) and arc.shelf.count()==20,"기존 수집가의 첫 완주에서 새 여덟 종 지급")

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
	late_runs()
	reasons()
	rewinding()
	hearts()
	fair()
	burger_pace()
	fever()
	shelf_rules()
	game = load("res://main.tscn").instantiate()
	game.records = load("res://game/records.gd").new(temp)
	game.motion_file = temp+".motion"
	game.motion_mode = 2
	game.arcade.shelf = Shelf.new(temp+".arcade")
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var before := game.records.data.encode_to_text()
	screens()
	opening_beats()
	empty_taps()
	playing()
	game.records.data.set_value("tickets","count",5)
	falling()
	squishies()
	remix()
	remix_claw()
	remix_options()
	collect_toys()
	var saved := preload("res://game/records.gd").new(temp).data
	saved.erase_section("tickets")
	check(saved.has_section_key("achievements","stat_toy") and saved.has_section_key("achievements","stat_wax"),"오락실 업적을 방송 기록과 별도 섹션에 보관")
	saved.erase_section("achievements")
	check(saved.encode_to_text()==before,"정규 방송 기록은 그대로")
	game.home(0)
	check(game.arcade.stages.is_empty() and Toys.sheets.is_empty(),"나가면 오락실 그림을 놓음")
	# 같은 프레임에 여러 곡을 교체했다. 마지막 오디오 정지를 처리한 뒤 종료한다.
	game.sound.stop()
	await process_frame
	game.queue_free()
	for frame in 40:
		await process_frame
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with(temp.trim_prefix("user://")):
			DirAccess.remove_absolute("user://"+name)
	print("오락실 검사 %d개 가운데 %d개 실패"%[checks,failed])
	quit(int(failed>0))
