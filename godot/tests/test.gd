extends SceneTree

const Round = preload("res://game/round.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Static = preload("res://game/static.gd")
const Studio = preload("res://game/studio.gd")
const Records = preload("res://game/records.gd")
var checks := 0
var failed := 0
var game

func landed(play, ms: int, id := 1, up := false) -> bool:
	return play.tap(ms,id,up).any(func(event): return event.what=="hit")

func _initialize():
	run.call_deferred()

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func perfect(play, offset := 0):
	for n in play.notes:
		if not n.demo:
			play.tap(n.at+offset,7,n.kind=="up")

# 긴 음의 입력 검사를 시작하기 전에 앞선 박을 맞혀 본방을 유지한다.
func play_until(ms: int) -> int:
	var hits := 0
	for n in game.play.notes:
		if n.at>=ms:
			break
		if not n.demo:
			game.play.tap(n.at,7,n.kind=="up")
			hits += 1
	return hits

func touch(ms: int, down: bool):
	game.start_us = Time.get_ticks_usec()-(ms-game.start_ms)*1000
	var event := InputEventScreenTouch.new()
	event.position = Vector2(200,500)
	event.index = 3
	event.pressed = down
	game._input(event)

# 다이얼 가운데에서 본 방향(도, 위가 0)과 거리로 손가락을 놓는다.
func dial_touch(kind: String, degrees := 0.0, reach := 0.8, id := 1):
	var event = InputEventScreenDrag.new() if kind=="drag" else InputEventScreenTouch.new()
	if kind!="drag":
		event.pressed = kind=="down"
	event.index = id
	var dial = game.dial
	event.position = dial.get_global_transform()*(dial.center()+Vector2.from_angle(deg_to_rad(degrees-90))*dial.size.x/2*reach)
	game._input(event)

func band_checks():
	var old = game.records
	game.records = Records.new("user://band-%d.cfg"%OS.get_process_id())
	game.home(3)
	game.hud.bands[1].pressed.emit()
	check(game.studio_mode and game.picked()==6 and game.dial.slots==6 and game.play.is_studio,"제작실 첫 방의 시범과 여섯 칸 다이얼")
	check(game.hud.go.text=="푸딩 편 하러 가기" and game.hud.tip.get_minimum_size().x<=190 and "찹쌀떡" in game.hud.tip.text,"첫 방송부터 열어야 하는 제작실")
	game.begin(false)
	check(game.mode=="home","잠긴 방 본방 차단")
	game.begin(true)
	game.finish()
	game.next_channel()
	check(game.mode=="home" and game.picked()==0,"제작실 시범 뒤 갈 수 있는 방송으로 복귀")
	game.records.data.set_value("0","rating",95.0)
	game.records.data.set_value("0","crown",true)
	game.home(1)
	check(game.dial.marks[0]==game.GOLD and game.dial.crowns[0] and game.dial.marks[2].a<game.dial.marks[1].a,"다이얼의 엔딩·왕관·잠금")
	game.hud.bands[1].pressed.emit()
	game.hud.go.pressed.emit()
	check(game.picked()==1,"푸딩을 마치면 직장인 편 안내")
	game.records.data.set_value("1","rating",50.0)
	check(not game.records.unlocked(7),"직장인으로는 제작실 잠금 유지")
	game.records.data.set_value("2","rating",50.0)
	game.hud.bands[1].pressed.emit()
	check(game.hud.has("practice") and game.hud.bands[1]==game.hud.schedule,"찹쌀떡 50%에 음향실 해금")
	var slots := []
	dial_touch("down",0)
	for i in 36:
		dial_touch("drag",(i+1)*10.0)
		if slots.is_empty() or slots[-1]!=game.picked():
			slots.append(game.picked())
	dial_touch("up",360)
	check(slots==[6,7,8,10,11,9,6],"제작실 드래그 한 바퀴")
	for i in Catalog.DESKS:
		var id: int = Catalog.desk_track(i)
		game.home(id)
		check(game.picked()==id and game.session.record_id(game.channel)==Catalog.record(id) and game.dial.value==i,"제작실 %d번 화면과 저장 번호"%i)
		check(game.hud.name.get_minimum_size().x<=190 and game.hud.bands.all(func(b): return b.size.y>=48 and b.get_rect().end.y<game.hud.screen.position.y),"제작실 %d번 제목·밴드 크기"%i)
		# 리믹스는 컷인실 다음에 이미 열렸다.
		check(game.records.unlocked(Catalog.record(id))==(i in [0,5]),"제작실 %d번 잠금"%i)
		if i in range(1,5):
			check(game.hud.tip.get_minimum_size().x<=190,"제작실 잠금 안내가 손잡이 왼쪽에 들어간다")
			game.hud.go.pressed.emit()
			var before: int = Catalog.previous_track(id)
			check(game.picked()==before,"잠긴 방에서 직전 방으로 이동")
			game.records.data.set_value(str(Catalog.record(before)),"rating",50.0)
			game.home(id)
		game.hud.options.pressed.emit()
		game.go_back()
		check(game.picked()==id and game.hud.has("practice"),"제작실 방송 방식에서 선택 유지")
		game.records.data.set_value("tickets","count",5)
		game.begin(false)
		check(game.stage.channel==id and game.sound.scene==id and not game.remaining,"제작실 바로 시작과 음원 번호")
		game.sound.stop()
	game.home(9)
	game.hud.bands[0].pressed.emit()
	check(game.picked()==1 and game.dial.slots==6,"정규 방송 마지막 칸 복원")
	game.hud.bands[1].pressed.emit()
	check(game.picked()==9 and game.dial.value==5,"제작실 마지막 칸 복원")
	game.records = old
	game.home(0)

func dial_checks():
	var seen := []
	var note := func(i): seen.append(i)
	game.dial.turned.connect(note)
	dial_touch("down",0)
	for i in 36:
		dial_touch("drag",(i+1)*10.0)
	dial_touch("up",360)
	check(seen==[1,2,3,4,5,0] and not game.remix_mode and game.channel==0,"한 바퀴 돌리면 채널을 하나씩 지난다")
	seen.clear()
	dial_touch("down",0)
	for i in 8:
		dial_touch("drag",-(i+1)*10.0)
	dial_touch("up",-80)
	check(seen==[5] and game.remix_mode and game.picked()==5,"왼쪽으로 돌리면 특집 채널")
	check(game.ui.get_children().any(func(n): return n is Button and n.text=="미리 보기" and not n.disabled) and not game.hud.has("practice") and game.hud.go.text=="푸딩 편 하러 가기","특집 잠금 중에는 할 수 있는 방송으로 보낸다")
	var shown := {}
	for i in 8:
		game.preview(i*4000+100)
		shown[game.stage.channel] = true
		check(game.sound.lead==game.stage.channel and game.stage.t==2100+i%4*4000,"특집의 그림과 멜로디가 함께 바뀐다")
	check(shown.size()==5,"특집에서 다섯 방송이 모두 나온다")
	game.settings()
	game.go_back()
	check(game.picked()==5,"설정에서 돌아와도 특집 채널")
	game.go_back()
	game.open_tv()
	check(game.picked()==5,"타이틀에서 돌아와도 특집 채널")
	game.home(0)
	seen.clear()
	dial_touch("down",0)
	for angle in [25.0,34.0,28.0,34.0]:
		dial_touch("drag",angle)
	dial_touch("up",34)
	check(seen.is_empty(),"칸의 60%를 넘지 않으면 바뀌지 않는다")
	for i in 6:
		game.home(i)
		dial_touch("down",i*60,0.0)
		dial_touch("up",i*60,0.0)
		check(game.picked()==(i+1)%6 and game.dial.value==(i+1)%6,"다이얼 가운데를 누르면 다음 채널")
		dial_touch("down",i*60)
		dial_touch("up",i*60)
		check(game.picked()==i and game.dial.value==i,"눈금을 누르면 해당 채널")
	game.home(0)
	seen.clear()
	dial_touch("down",0,0.0)
	dial_touch("down",40,0.8,2)
	dial_touch("drag",130,0.8,2)
	dial_touch("up",130,0.8,2)
	check(game.dial.finger==1 and seen.is_empty(),"다른 손가락은 돌리지 못한다")
	dial_touch("up",0,0.0)
	check(seen==[1],"처음 누른 손가락을 떼면 톡으로 친다")
	seen.clear()
	game.home(0)
	# 단추를 누른 채 앱을 벗어나면, 돌아온 뒤 늦게 온 떼기로 방송이 시작되지 않아야 한다.
	var start: Button = game.ui.get_children().filter(func(n): return n is Button and n.text=="방송 시작")[0]
	for back in [false,true]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.position = start.get_global_transform()*(start.size/2)
		press.pressed = true
		root.push_input(press,true)
		check(start.button_pressed or start.is_pressed(),"단추가 눌렸다")
		game._notification(game.NOTIFICATION_APPLICATION_FOCUS_OUT)
		if back:
			game._notification(game.NOTIFICATION_APPLICATION_FOCUS_IN)
		press = press.duplicate()
		press.pressed = false
		root.push_input(press,true)
		check(game.mode=="home" and not game.sound.music.playing,"벗어난 사이 뗀 단추는 누르지 않은 것으로 친다")
		game._notification(game.NOTIFICATION_APPLICATION_FOCUS_IN)
	seen.clear()
	dial_touch("down",0)
	dial_touch("drag",0,0.05)
	dial_touch("drag",180)
	dial_touch("up",180)
	dial_touch("down",0)
	dial_touch("drag",180)
	dial_touch("up",180)
	dial_touch("down",0)
	dial_touch("drag",0,0.05)
	dial_touch("up",0,0.05)
	check(seen.is_empty(),"가운데를 가로질러 끌면 채널이 튀지 않는다")
	dial_touch("down",0)
	game.fit()
	check(game.dial.finger==1,"크기가 그대로면 계속 돌릴 수 있다")
	var before: Vector2 = game.size
	for tall in [Vector2(420,940),Vector2(420,760)]:
		game.size = Vector2(420,760) if tall.y>800 else Vector2(420,940)
		game.fit()
		dial_touch("up",0)
		dial_touch("down",0)
		game.size = tall
		game.fit()
		check(game.dial.finger==-100,"돌리던 중 화면 높이가 %d로 바뀌면 다이얼을 놓는다"%tall.y)
	game.size = before
	game.fit()
	game.home(0)
	seen.clear()
	dial_touch("down",0,0.175)
	for i in 5:
		dial_touch("drag",(i+1)*10.0,0.175)
	dial_touch("up",50,0.175)
	check(seen==[1],"가운데 가까이에서 돌려도 한 번만 바뀐다")
	game.home(0)
	dial_touch("down",0)
	game.settings()
	check(game.dial.finger==-100 and not game.dial.visible and not game.wall.visible,"다른 화면으로 가면 다이얼을 놓는다")
	game.home(0)
	game.dial.turned.disconnect(note)
	var rect := Rect2(Vector2.ZERO,game.board.size)
	check([game.dial.knob,game.TV,game.TitleStage.STUDIO].all(func(t): return t.get_image().has_mipmaps()),"다이얼과 TV 그림이 줄여도 깨지지 않는다")
	check(rect.encloses(game.hud.screen) and rect.encloses(game.dial.get_rect()) and game.dial.size.x>=120,"TV와 다이얼이 화면 안에 있다")
	var kept = game.records.data.get_value("0","rating") if game.records.data.has_section_key("0","rating") else null
	game.records.data.set_value("0","rating",92.0)
	game.home(0)
	check(game.hud.goals.stars==3 and not game.hud.goals.crowned and not game.hud.has("tip"),"별 셋을 모으면 빈 왕관이 보인다")
	game.records.data.set_value("0","crown",true)
	game.home(0)
	check(game.hud.goals.crowned,"왕관을 받으면 채워진다")
	game.records.data.set_value("0","crown",null)
	game.records.data.set_value("0","rating",70.0)
	game.home(0)
	check(game.hud.goals.stars==2,"70%는 별 둘")
	for i in 6:
		game.home(i)
		await process_frame
		var line: Label = game.hud.get("tip",game.hud.name)
		check(game.hud.name.get_minimum_size().x<=190 and line.get_minimum_size().x<=190 and game.hud.name.get_rect().end.x<=game.dial.position.x+1,"%d번 제목이 다이얼과 겹치지 않는다"%(i+1))
		check(game.ui.get_children().all(func(n): return not n is Button or rect.encloses(n.get_rect()) and n.size.y>=48),"%d번 화면의 단추가 화면 안에 있고 누르기 충분하다"%(i+1))
	game.records.data.set_value("0","exact",null)
	game.records.data.set_value("0","rating",kept)
	game.home(0)
	check(game.stage.get_global_rect().size.x<game.board.size.x*game.board.scale.x,"방송은 TV 화면 안에서만 나온다")

func menu_checks():
	var lobby = game.sound.lobby
	check(game.mode=="title" and lobby.playing and game.sound.lead==-1 and not game.sound.music.playing,"처음에는 타이틀과 반주만")
	check(not game.stage.visible and not game.dial.visible,"타이틀에는 무대와 다이얼이 없다")
	var logo = game.hud.logo
	for beat in 4:
		logo.refresh(beat*500)
		check(logo.hit(beat)==1 and logo.hit((beat+1)%4)==0,"테레비트 로고 %d박"%(beat+1))
	logo.refresh(-1)
	check(logo.hit(0)==0 and logo.hit(3)==0,"동작 줄이기에서 로고 정지")
	var track = lobby.get_stream_playback()
	game.motion_mode = 2
	game.apply_motion()
	game.open_tv()
	check(game.mode=="home" and lobby.get_stream_playback()==track and game.sound.lead==0,"누르면 음악이 이어진 채 TV가 켜진다")
	await create_timer(0.4).timeout
	check(game.dial.modulate==Color.WHITE,"TV가 켜진 뒤 다이얼이 제 색으로 돌아온다")
	game.go_back()
	check(game.mode=="title","방송 선택에서 뒤로 가면 타이틀")
	game.open_tv()
	await dial_checks()
	band_checks()
	track = lobby.get_stream_playback()   # 앱을 벗어났다 돌아오는 검사에서 음악이 새로 시작된다
	game.motion_mode = 2
	game.apply_motion()
	for i in [1,2,3,4,0]:
		game.home(i)
		check(lobby.get_stream_playback()==track and game.sound.lead==i,"채널 %d의 악기만 바꾼다"%i)
		game.preview(15999)
		check(game.stage.t==17999 and not game.stage.live,"미리보기 마지막 프레임")
		game.preview(16000)
		check(game.stage.t==2000 and game.hud.left.scale.y>1,"다음 마디 첫 박에 돌아온다")
		game.preview(16500)
		check(game.stage.t==2500 and game.hud.right.scale.y>1,"다음 박에 로고 오른쪽이 반응한다")
	var overlay = game.ui.get_child(0)
	check(overlay is Static and overlay.mouse_filter==Control.MOUSE_FILTER_IGNORE and overlay.get_rect()==game.hud.screen,"지지직은 TV 화면에만 나온다")
	game.mute()
	check(game.muted and AudioServer.is_bus_mute(0) and lobby.get_stream_playback()==track,"음소거해도 메뉴 박자 유지")
	game.mute()
	game.settings()
	check(lobby.get_stream_playback()==track,"설정에서도 반주 유지")
	game.tune()
	check(not lobby.playing,"박자 맞추기 안내부터 메뉴 음악 정지")
	game.go_back()
	check(lobby.playing,"설정 복귀 시 메뉴 음악 재생")
	game.go_back()
	game.album(-1)
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game._notification(game.NOTIFICATION_APPLICATION_PAUSED)
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not lobby.playing,"중단 중 포커스만 돌아와도 음악 정지 유지")
	game._notification(game.NOTIFICATION_APPLICATION_RESUMED)
	check(lobby.playing,"홈에서 연 앨범으로 복귀하면 재생")
	game.close_album()
	game.practice(0)
	check(not lobby.playing and game.hud.countdown.text=="준비" and game.ui.get_child(0) is Studio,"푸딩 연습 네 박은 셔터 위, 음악은 정지")
	game.home(0)
	game.begin(true)
	check(not lobby.playing and game.sound.music.playing and game.mode=="play","셔터와 동시에 본방 시작")
	game.finish()
	await create_timer(0.3).timeout
	check(game.mode=="result" and game.wall.visible and game.stage.visible and game.stage.scale.x<1,"시범이 끝나면 무대가 TV 안에 남는다")
	game.album(-1)
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not lobby.playing,"결과에서 연 앨범에는 메뉴 음악 없음")
	game.motion_mode = 1
	game.apply_motion()
	game.home(0)
	game.home(1)
	game.preview(1000)
	check(game.stage.t==2900 and game.hud.left.scale==Vector2.ONE
		and not game.ui.get_children().any(func(n): return n is Static or n is ColorRect),"동작 줄이기는 정지 화면과 즉시 전환")
	game.motion_mode = 0
	game.apply_motion()
	game.home(0)

# 120 BPM으로 적은 시각을 지금 방송의 빠르기로 옮긴다.
func beat(ms: float) -> int:
	return roundi(ms*game.play.beat_ms/500.0)

# 판정 규칙만 볼 때는 시각을 읽기 쉽게 120 BPM으로 만든다.
func steady(show: Dictionary) -> Dictionary:
	return show.merged({"bpm":120},true)

# 같은 실수는 어디서 해도 같은 값을 잃는다.
func fair_checks():
	for info in game.shows:
		var seen := {}
		var last := Round.new(info)
		var due: Array = last.notes.filter(func(n): return not n.demo)
		for skip in due.size():
			if due[skip].kind!="tap":
				continue
			var play := Round.new(info)
			for n in play.notes:
				if not n.demo and n.order!=skip:
					play.tap(n.at,1,n.kind=="up")
			play.advance(play.end)
			seen[play.result().rating] = true
		check(seen.size()==1 and seen.keys()[0]>=Records.ENDING,info.short+" 편은 어느 박을 한 번 놓쳐도 특별 엔딩이 열린다")
		# 60초보다 긴 방송도 마지막 박까지 센다.
		perfect(last)
		check(last.result().hits==last.total and last.end>due.back().at+Round.WINDOW,info.short+" 편의 마지막 박까지 결과에 들어간다")
		check(game.sample(game.shows.find(info)).bpm==120,"미리보기는 메뉴 음악의 빠르기를 따른다")
	# 빗나간 탭은 시간 안에 다시 맞힐 수 있고 놓치면 한 번만 알린다.
	for off in [-130,130]:
		var play := Round.new({"patterns":"26"})
		var events := play.tap(4500+off,1)
		events.append_array(play.advance(5000))
		check(events.size()==1 and events[0].what=="miss" and play.result(5000).lives==4 and play.result(5000).rating==0,"빗나간 탭 하나는 목숨 하나 %dms"%off)
		play.tap(5500,1)
		check(play.result().rating==50.0,"빗나간 탭을 시청률에서 두 번 빼지 않는다")
	var stray := Round.new({"patterns":"26"})
	stray.tap(4500,1)
	stray.tap(5000,1)
	stray.tap(5500,1)
	check(stray.result().rating==66.7,"쉬는 박에 헛친 것은 시청률이 깎인다")
	# 계속 늦게 치는 사람도 빠른 연타에서 박을 건너뛰지 않는다.
	var rush := Round.new({"patterns":"0123456","bpm":156})
	for n in rush.notes:
		if not n.demo:
			rush.tap(n.at+92,1)
	check(rush.result().hits==7 and rush.penalties.is_empty(),"156 BPM 연타를 상한인 92ms씩 늦게 쳐도 모두 맞는다")
	# 왕관은 모두 정확할 때만 받고, 다음에 못해도 남는다.
	var crown = Records.new("user://crown-%d.cfg"%Time.get_ticks_usec())
	for late in [100,0,100]:
		var play := Round.new(game.shows[0])
		perfect(play,late)
		crown.record(0,play)
		check(bool(crown.best(0,"crown"))==(late==0 or crown.best(0,"exact")==play.total),"왕관 기록")
	check(crown.best(0,"crown") and crown.best(0,"exact")==42,"왕관과 딱 맞춘 수가 남는다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(crown.path))
	# 푸딩은 첫 마디부터 채점한다. 교대 연습은 시범 중에 누르면 한 번 알려 준다.
	game.home(0)
	game.practice(0)
	game.resume()
	game.press(beat(2500),1,false)
	game.update_play(beat(2600))
	check(game.play.result().hits==1 and game.hud.judge.text=="딱 맞아요!","푸딩 연습 첫 마디부터 입력")
	game.session.relay = true
	game.practice(0)
	game.resume()
	game.press(beat(2600),1,false)
	game.update_play(beat(2700))
	check(game.hud.judge.text=="먼저 보고 따라 해요" and game.play.penalties.is_empty(),"성급한 탭은 감점 없이 안내한다")
	game.session.relay = false
	game.home(0)

func practice_checks(file: String):
	var before := FileAccess.get_file_as_bytes(file)
	var shows = game.shows
	for i in shows.size():
		var full = Round.new(shows[i])
		var schedule := []
		for group in full.patterns.size():
			var part = Round.new(shows[i],false,group)
			for note in part.notes:
				schedule.append(note.duplicate())
			perfect(part)
			check(part.result().score==100 and part.total==full.patterns[group].length()
				and part.start==roundi(full.bar_starts[group]) and part.end==roundi(full.bar_starts[group]+full.bar_spans[group]),
				"%d번 방송 %d구간만 채점"%[i+1,group+1])
		check(schedule==full.notes,"연습 구간을 이으면 본방과 같은 시각과 동작")
		perfect(full)
		check(full.practice_target()==-1,"만점은 추천 구간이 없다")
		game.home(i)
		game.guide = false
		game.begin(true)
		game.update_play(beat(4000)+2)
		check(not game.hud.beats.visible and game.hud.turn.text=="자동 시범","자동 시범은 직접 입력을 요구하지 않는다")
		check(not game.hud.has("live_stars") and not game.hud.combo.visible,"자동 시범은 별과 콤보를 감춘다")
		game.home(i)
		game.guide = true
		game.begin(true)
		var solo := Round.new(shows[i],true,-1,false,true)
		game.update_play(solo.intro_ms+2)
		check(game.hud.turn.text=="자동 시범" and game.hud.beats.pattern==solo.patterns[0],"자동 시범 중 첫 쉼은 박자 점으로 확인")
		game.update_play(solo.note_times[0])
		check(game.hud.turn.text=="자동 시범" and game.hud.beats.pattern==solo.patterns[0],"첫 박에도 시범 표시 유지")
		check(game.hud.beats.visible and game.hud.beats.get_rect().end.y<game.board.size.y*0.12,"%d번 방송 박자 점이 무대를 가리지 않는다"%(i+1))
	game.guide = false
	game.home(1)
	game.practice(0)
	check(game.mode=="home" and not game.hud.has("practice"),"잠긴 방송 연습 차단")
	var sees := func(text): return game.ui.get_children().filter(func(n): return n is Button and n.text==text)
	check(sees.call("미리 보기").size()==1 and sees.call("방송 시작").is_empty() and game.hud.tip.text=="푸딩 편 시청률 50%로 열려요","잠긴 방송은 여는 방법을 알려 준다")
	game.hud.go.pressed.emit()
	check(game.mode=="home" and game.picked()==0,"큰 단추가 지금 할 수 있는 방송으로 다이얼을 돌린다")
	game.home(0)
	var large: Button = sees.call("방송 시작")[0]
	check(large.get_rect().end.y<=game.hud.more.position.y and large.size.x>game.hud.more.size.x and not game.hud.practice.is_visible_in_tree() and sees.call("자동 보기").is_empty(),"방송 시작만 크게, 연습은 더보기 안에")
	game.hud.more.pressed.emit()
	check(game.hud.practice.is_visible_in_tree(),"더보기에서 무료 연습 노출")
	game.hud.practice.pressed.emit()
	check(game.play.practice==0,"홈에서 연습 시작")
	touch(4500,true)
	check(game.mode=="countdown" and game.play.result().hits==0,"준비 숫자에서 터치 무시")
	game.go_back()
	check(game.mode=="pause" and not game.sound.fx.playing,"준비 중 중단")
	game.go_back()
	# 푸딩은 구간이 열린 한 박 뒤가 첫 타다.
	game.count_until = Time.get_ticks_msec()+750-(game.play.note_times[0]-game.play.start)
	game._process(0)
	check(game.hud.countdown.text=="2","중단 후 준비 박자")
	game.sound.last = ""
	game.fit()
	game._process(0)
	check(game.hud.countdown.text=="2" and game.sound.last=="","화면 크기가 바뀌어도 같은 준비 박자 유지")
	game.count_until = 0
	game._process(0)
	check(game.mode=="play" and game.start_ms==game.play.intro_ms,"연습 첫 마디부터 재생")
	touch(beat(4500)-100,true)
	game.update_play(beat(4500)-90)
	check(not game.hud.turn.visible and game.hud.judge.text=="살짝 빨라요","교대 문구 없이 빠른 입력 판정")
	check(game.play.stray(beat(5500)+150)==150 and game.play.stray(beat(5500)-150)==-150 and game.play.stray(beat(5000))==0,"헛친 탭의 방향")
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.mode=="pause" and game.play.result().hits==0 and game.start_ms==game.play.intro_ms,"연습 중 앱 중단")
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_IN)
	game.go_back()
	game.count_until = 0
	game._process(0)
	perfect(game.play)
	game.records.record(0,game.play)
	game.start_us = Time.get_ticks_usec()-beat(4000)*1000-5000
	game._process(0)
	check(game.mode=="review" and game.scores.is_empty() and FileAccess.get_file_as_bytes(file)==before
		and not game.records.unlocked(1),"연습 만점은 기록과 보상 제외")
	game.hud.next.pressed.emit()
	check(game.play.practice==1 and game.mode=="countdown","다음 구간 시범으로 이동")
	game.resume()
	game.finish()
	game.hud.retry.pressed.emit()
	check(game.play.practice==1 and game.play.result().hits==0,"같은 구간 연습 초기화")
	game.practice(15)
	check(game.play.end==game.play.ending_ms and game.play.end-game.play.start==beat(2000),"마지막 연습은 결말 전에 끝난다")
	game.resume()
	game.finish()
	game.hud.next.pressed.emit()
	check(game.play.practice==0,"마지막 구간 뒤 첫 구간으로 순환")
	game.resume()
	game.finish()
	game.go_back()
	check(game.mode=="home","홈에서 시작한 연습 종료")
	game.begin(false)
	game.press(beat(4500),1,false)
	game.update_play(beat(5500)+150)
	check(game.hud.judge.text=="콤보 끊김" and game.hud.combo.text=="0","놓침 직후 콤보 초기화")
	game.stage.reduced = true
	game.update_play(beat(5500)+160)
	check(game.hud.combo.scale==Vector2.ONE,"동작 줄이기에서 정지한 콤보")
	game.apply_motion()

func practice_return(file: String):
	game.home(2)
	game.begin(false)
	for n in game.play.notes:
		if not n.demo and game.play.group_of(n.at)!=14:
			game.play.tap(n.at,3,n.kind=="up")
	game.finish()
	var saved := FileAccess.get_file_as_bytes(file)
	var original = game.play
	var scores: Array = game.scores.duplicate(true)
	check(original.practice_target()==14,"가장 많이 감점된 구간 추천")
	game.hud.details.pressed.emit()
	check(game.hud.graph.worst_bar==14,"기록에서 놓친 홀드 연습 추천")
	game.hud.graph.jump_practice.emit(14)
	game.resume()
	touch(55000,true)
	game.update_play(55100)
	check(game.play.active>=0 and game.hud.judge.text=="꾹… 빈 원에서 떼요!","연습에서 누른 손 유지")
	game.update_play(55450)
	check(game.hud.judge.text=="지금 떼요!","마지막 빈 원에서 떼기 안내")
	touch(55500,false)
	game.update_play(55550)
	check(game.hud.judge.text=="톡! 딱 맞아요!","제때 떼었을 때 튕김 표시")
	game.finish()
	check(game.mode=="review" and game.play.result().hits==2,"첫 꾹을 놓쳐도 다음 꾹과 떼기를 판정")
	game.go_back()
	check(game.mode=="result" and game.play==original and game.scores==scores
		and FileAccess.get_file_as_bytes(file)==saved,"연습 후 본방 결과와 저장 파일 유지")
	game.hud.report.pressed.emit()
	check(game.scores[0].timing.offsets.slice(-6)==[null,null,null,null,0,0],"본방 리포트에 연습 기록 미포함")
	game.go_back()

func mochi_checks(show: Dictionary):
	var rice = Round.new(show)
	var taps := 0
	var holds := 0
	for bar in rice.kinds.size():
		var actions = rice.kinds[bar]
		taps += actions.count("tap")
		holds += actions.count("down")
		check(actions.count("down")<=int(bar>=4) and actions.count("down")==actions.count("up")
			and (not actions.has("down") or actions.find("up")==actions.find("down")+1),
			"떡메치기 %d구간 길게 누르기 짝과 횟수"%(bar+1))
	check(taps==29 and holds==6 and rice.total==41,"떡메치기 29번 탭, 6쌍 길게 누르기")
	# 박자를 듣지 않고 반 박마다 누르면 어느 방송도 다음 편을 열 수 없다.
	for info in game.shows:
		var mash = Round.new(info)
		for ms in range(mash.intro_ms,mash.ending_ms,roundi(mash.step_ms)):
			if mash.is_responding(ms):
				mash.tap(ms,1)
				mash.tap(ms+100,1,true)
		check(mash.result().rating<Records.NEXT,"연타로는 다음 방송이 열리지 않는다")
		# 한 박을 크게 빗나가면 놓침과 헛침이 함께 생기지만 시청률은 놓친 것과 같다.
		var ratings := []
		for wrong in [false,true]:
			var play = Round.new(info)
			for i in play.notes.size():
				var n = play.notes[i]
				if n.demo:
					continue
				if n.order==0:
					if wrong:
						play.tap(n.at+125,1)
					continue
				play.tap(n.at,1,n.kind=="up")
			ratings.append([play.result().rating,play.penalties.size()])
		check(ratings[0][0]==ratings[1][0] and ratings[1][1]==1,"한 번 빗나간 박을 두 번 벌주지 않는다")
	# 콤보가 끊긴 시각은 처음 끊긴 때 하나다. 이미 0인 콤보가 다시 끊기지 않는다.
	var slip = Round.new(steady(game.shows[0]))
	slip.tap(4500,1)
	slip.tap(4700,1)
	check(slip.result(5620).combo==1 and slip.result(5621).broken==5621,"빈 박을 누른 뒤 실제 놓친 순간에만 콤보가 끊긴다")
	slip = Round.new(steady(game.shows[0]))
	slip.tap(4500,1)
	slip.tap(5700,1)
	check(slip.result(5621).broken==5621 and slip.result(5700).broken==5621,"놓친 뒤 헛쳐도 콤보는 한 번만 끊긴다")
	check(landed(rice,4000) and rice.active<0 and not landed(rice,4100,1,true),"쿵 한 번은 누를 때만 채점한다")
	check(landed(rice,20000) and landed(rice,21000) and rice.active>=0,"한 구간에서 탭 뒤 꾹")
	check(not landed(rice,21500,2,true) and landed(rice,21500,1,true),"누른 손으로 떼야 한다")
	check(rice.result().released and rice.result().hits==4 and rice.penalties.is_empty(),"성공한 떼기에서만 톡")
	rice.tap(24000,1)
	rice.advance(25180)
	check(rice.active>=0,"떼기 범위가 끝나기 전에는 계속 누름")
	rice.advance(25600)
	check(rice.active<0 and rice.feedback=="slow" and rice.notes.any(func(n): return n.hit==25180 and not n.exact),"오래 눌러도 범위 끝에서 저절로 성공")
	check(not landed(rice,25650,1,true) and rice.penalties.is_empty(),"저절로 떨어진 뒤 손을 떼는 것은 실수가 아님")
	rice.tap(39940,1)
	rice.tap(41090,1,true)
	check(rice.timing_report().press==0 and rice.timing_report().release==90,"떡 누르기와 떼기 분리")
	check(landed(rice,41500) and not rice.result().released,"꾹 직후 일반 탭")
	var early = Round.new(show,false,9)
	early.tap(40000,1)
	check(not landed(early,40100,1,true) and early.feedback=="early" and landed(early,41500),"일찍 뗀 뒤 바로 다음 떡메치기")
	early.rewind(early.start)
	check(early.result().hits==0 and early.active<0 and not early.notes[4].has("release_miss"),"일시정지 후 꾹 취소")
	game.home(2)
	game.begin(true)
	game.update_play(19250)
	check(game.hud.judge.text=="꾹… 귀 펴면 떼요!","박자 점이 없으면 토끼 귀로 떼는 시점 안내")
	game.home(2)
	game.guide = true
	game.begin(true)
	game.update_play(18000)
	check(game.hud.beats.pattern=="046" and game.hud.beats.kinds==PackedStringArray(["tap","down","up"]),
		"셋 중 두 번째와 세 번째 박만 선으로 연결")
	game.update_play(19250)
	check(game.hud.judge.text=="꾹… 빈 원에서 떼요!","시범에서도 떼는 시점 안내")
	game.update_play(20900)
	check(game.hud.judge.text=="이번엔 꾹!" and game.sound.hit_sound.resource_path.ends_with("hit2.wav"),"꾹 예고와 타격음")
	game.update_play(21000)
	check(not game.play.result(21000).released,"자동 보기의 꾹은 타격음")
	game.update_play(21500)
	check(game.play.result(21500).released and game.sound.last=="pop","자동 보기의 떼기는 톡")
	game.update_play(24500)
	check(game.hud.judge.text=="꾹… 빈 원에서 떼요!","자동 보기 1초 꾹 도중에도 안내 유지")
	game.guide = false
	game.home(0)

func hold_guidance_checks():
	game.home(2)
	game.practice(5)
	game.resume()
	game.stage.reduced = false
	game.press(22000,3,false)
	game.update_play(22500)
	check(game.hud.beats.progress==0.5,"연속판 첫 마디에서 직접 누른 꾹의 진행 위치")
	game.press(23000,3,true)
	game.update_play(24000)
	check(game.hud.beats.progress<0,"응답에서 직접 누르기 전에는 채우지 않는다")
	game.press(24000,3,false)
	game.update_play(24250)
	check(game.hud.beats.progress==0.25,"한 박 안에서도 진행 위치를 갱신")
	game.stage.reduced = true
	game.update_play(24450)
	check(game.hud.beats.progress==0.25 and game.hud.judge.text.contains("빈 원"),"동작 줄이기는 반 박 안에서 진행 표시를 고정")
	game.update_play(24500)
	check(game.hud.beats.progress==0.5,"동작 줄이기에서도 반 박마다 차오른다")
	game.stage.reduced = false
	game.update_play(25000)
	check(game.hud.beats.progress==1.0,"목표 시각에 빈 원 도착")
	game.press(25000,3,true)
	game.update_play(25010)
	check(game.hud.beats.progress<0,"정확히 떼고 나면 선을 원래대로")
	game.finish()
	check(game.hud.tip.text=="모든 박자가 딱 맞았어요!","정확한 떼기")
	game.practice(6)
	game.resume()
	var hold_at: int = game.play.first_hold
	game.press(hold_at,3,false)
	game.press(hold_at+300,3,true)
	game.update_play(hold_at+310)
	check(game.hud.beats.progress<0,"일찍 떼면 차오름 중단")
	game.press(game.play.note_times[2],3,false)
	game.finish()
	check(game.hud.tip.text.contains("더 길게") and game.play.result().hits==2,"마지막 탭을 맞혀도 일찍 뗀 원인을 안내")
	game.practice(5)
	game.resume()
	game.press(24000,3,false)
	game.update_play(25181)
	game.finish()
	check(not game.hud.tip.text.contains("바로 떼요") and game.play.result().hits==2,"오래 누른 꾹도 성공으로 채점")
	game.hud.retry.pressed.emit()
	game.resume()
	game.finish()
	check(not game.hud.tip.text.contains("바로 떼요"),"누르기부터 놓치면 이전 초과 안내를 지운다")
	game.apply_motion()
	game.home(0)

# 소리가 180ms 늦게 들리는 이어폰을 쓰는 사람이 박자를 맞추고 본편을 하는 과정이다.
func tuner_checks():
	var tuner = game.tuner
	game.hud.tune.pressed.emit()
	check(game.mode=="tempo" and tuner.step=="guide","박자 맞추기 안내")
	game.muted = true
	game.hud.start.pressed.emit()
	check(tuner.step=="tap" and not game.muted and game.sound.music.playing and not game.stage.visible,"소리를 켜고 그림 없이 잰다")
	for i in 5:
		tuner.tap(1000+i*1000+180)
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(tuner.step=="guide" and not game.sound.music.playing and game.shift==0,"앱을 벗어나면 저장하지 않고 멈춘다")
	game._notification(game.NOTIFICATION_APPLICATION_FOCUS_IN)
	tuner.measure()
	for i in 10:
		tuner.tap(1000+i*1000+[180,140,190,175,180,260,180,185,170,180][i])
	check(tuner.step=="check" and tuner.value==180 and game.shift==0,"열 번 누르면 확인 화면으로 간다")
	check(game.stage.visible and game.sound.music.playing,"확인할 때는 그림과 소리를 함께 낸다")
	check(game.hud.save.disabled and game.hud.locks.size()==5,"다 잰 직후의 탭은 단추를 누르지 않는다")
	tuner.locked_until = 0
	tuner.update(500)
	check(not game.hud.save.disabled,"잠시 뒤 단추를 쓸 수 있다")
	var before: int = game.start_us
	tuner.nudge(190)
	check(game.start_us-before==10000 and tuner.value==190 and game.hud.value.text=="+190 ms","10ms 조절은 바로 시계에 반영된다")
	tuner.tap(3010)
	check(tuner.said=="딱 맞아요!","확인 화면에서 눌러 보기")
	tuner.tap(3920)
	check(tuner.said=="살짝 빨라요","확인 화면의 빠름")
	tuner.nudge(999)
	check(tuner.value==400,"보정 범위의 끝")
	tuner.nudge(180)
	game.hud.save.pressed.emit()
	check(game.mode=="settings" and game.shift==180 and not game.sound.music.playing,"보정값 저장")
	var extra := ConfigFile.new()
	extra.load(game.motion_file)
	extra.set_value("other","keep",7)
	extra.save(game.motion_file)
	game.set_motion(1)
	extra.load(game.motion_file)
	check(extra.get_value("other","keep",0)==7,"모르는 설정을 지우지 않는다")
	game.shift = 0
	game.load_motion()
	check(game.shift==180 and game.motion_mode==1,"동작 줄이기와 박자 보정을 함께 저장한다")
	game.motion_mode = 0
	game.apply_motion()
	game.settings()
	game.tune()
	game.mute()
	check(game.hud.manual.text=="소리 켜고 직접 조절","소리를 껐을 때의 안내")
	game.hud.manual.pressed.emit()
	check(tuner.step=="check" and not game.muted and tuner.value==180 and not game.hud.save.disabled,"직접 조절도 소리를 켠다")
	tuner.nudge(250)
	game.go_back()
	check(tuner.value==180 and game.shift==180,"그만두면 조절하던 값은 버린다")
	# 결과의 안내는 한쪽으로 뚜렷하게 치우친 때에만 나온다.
	for item in [[40,99,false],[70,99,true],[70,3,false]]:
		game.home(0)
		game.begin(false)
		var left: int = item[1]
		for n in game.play.notes:
			if not n.demo and left>0:
				left -= 1
				game.play.tap(n.at+item[0],1)
		game.finish()
		check(game.news.contains("소리에 맞춰")==item[2] and game.offbeat==item[2],"결과의 보정 안내 %s"%str(item))
		check(game.hud.has("tune")==item[2] and game.hud.has("guide_retry" if item[1]==3 else "lean")!=item[2],"보정 안내는 한 줄 자리에서 바로 누른다")
		if item[0]==40:
			# 조금씩 늘 늦으면 한 번에 맞추고, 다시 누르면 되돌린다.
			var was: int = game.shift
			game.hud.lean.pressed.emit()
			check(game.shift==was+40 and game.hud.lean.text.contains("맞췄어요"),"결과에서 한 번에 내 손에 맞추기")
			game.hud.lean.pressed.emit()
			check(game.shift==was and game.hud.lean.text.contains("늦게"),"다시 누르면 되돌림")
		if item[2]:
			# 결과에서 연 박자 맞추기는 저장해도 닫아도 그 결과로 돌아온다.
			for keep in [true,false]:
				var saved: int = game.shift
				game.hud.tune.pressed.emit()
				check(game.mode=="tempo" and tuner.step=="guide","결과에서 바로 박자 맞추기")
				if keep:
					tuner.check(saved)
					tuner.save()
				else:
					game.go_back()
				check(game.mode=="result" and game.scores.size()==1 and game.hud.has("tune") and not game.sound.lobby.playing,"맞춘 뒤 결과로 복귀")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.records.path))
	game.records = Records.new(game.records.path)
	# 보정하지 않으면 놓칠 탭이 보정한 시계에서는 정확하다.
	game.home(0)
	game.begin(false)
	var heard: int = game.start_us-game.shift*1000
	var first: int = beat(4500)
	var tap_ms: int = roundi((heard+(first+180)*1000-game.start_us)/1000.0)
	game.update_play(first-100)
	game.press(tap_ms,1,false)
	check(tap_ms==first and game.play.result(first).exact==1,"보정한 만큼 본편 판정이 맞는다")
	var free: int = Time.get_ticks_usec()
	game.run_clock(0,180)
	var late: int = game.start_us-free
	free = Time.get_ticks_usec()
	game.run_clock(0,0)
	check(absi(late-(game.start_us-free)-180000)<40000,"보정값만큼 시계가 늦게 간다")
	game.tune()
	tuner.measure()
	for i in 10:
		tuner.tap(1000+i*1000+i%3*200)
	check(tuner.step=="guide" and tuner.note.contains("흔들렸어요") and game.shift==180,"흔들린 측정은 쓰지 않는다")
	tuner.measure()
	for i in 10:
		tuner.tap(1000+i*1000+600)
	check(tuner.step=="guide" and tuner.note.contains("너무 어긋나요"),"범위를 넘으면 자르지 않고 알린다")
	check(game.hud.start.disabled and game.hud.manual.disabled,"실패를 알린 직후의 탭은 다시 시작하지 않는다")
	tuner.locked_until = 0
	tuner.update(0)
	check(not game.hud.start.disabled,"잠시 뒤 다시 시작할 수 있다")
	tuner.measure()
	tuner.update(13000)
	check(tuner.step=="guide" and tuner.note.contains("소리가 날 때마다"),"누르지 않으면 안내로 돌아간다")
	# 노란 칸을 누른 것만 센다. 떼기, 단추, 키 반복은 박자가 아니다.
	tuner.measure()
	game.start_us = Time.get_ticks_usec()-1020*1000
	var place = game.board.get_global_transform()
	var pad: Control = game.hud.pad
	for item in [[game.board.size/2,false],[Vector2(330,pad.position.y-40),true]]:
		var touch_event := InputEventScreenTouch.new()
		touch_event.position = place*item[0]
		touch_event.pressed = item[1]
		game._input(touch_event)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	key.echo = true
	game._input(key)
	check(tuner.tempo.last==-1,"떼기, 단추와 키 반복은 세지 않는다")
	key.echo = false
	game._input(key)
	check(tuner.tempo.last==0,"누른 순간을 센다")
	game.go_back()
	check(tuner.step=="guide" and not game.sound.music.playing,"재는 중 뒤로 가면 안내")
	game.go_back()
	check(game.mode=="settings","뒤로 가면 설정")
	game.go_back()
	check(game.mode=="home","설정에서 홈으로")
	game.set_shift(0)

func choose_motion(mode: int) -> void:
	game.hud.motion.pressed.emit()
	game.hud.list_items[mode].pressed.emit()
	check(not game.hud.has("list"),"고르면 목록이 닫힘")

func run():
	var file := "user://test-%d.cfg"%Time.get_ticks_usec()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.arcade.shelf = game.arcade.Shelf.new(file+".arcade")
	game.motion_file = file+".motion"
	root.add_child(game)
	game.set_process(false)
	check(game.motion_mode==0 and game.stage.reduced==(DisplayServer.accessibility_should_reduce_animation()==1),"기기 설정을 따르는 기본값")
	await menu_checks()
	var after_dial := Records.new(file)
	check(game.PhotoBook.date(after_dial,24)>0 and after_dial.data.get_sections()==PackedStringArray(["achievements"]),"다이얼 20칸은 업적만 기록")
	var before_motion := FileAccess.get_file_as_bytes(file)
	game.hud.settings.pressed.emit()
	check(game.mode=="settings" and game.shift==0,"설정 화면과 박자 보정 기본값")
	check(game.hud.motion.state=="자동 · "+("줄임" if game.stage.reduced else "모두"),"자동일 때 지금 상태를 알린다")
	choose_motion(1)
	check(game.stage.reduced and game.motion_mode==1,"동작 줄이기 켬")
	game.motion_mode = 0
	game.load_motion()
	check(game.motion_mode==1 and game.stage.reduced,"동작 설정 복원")
	choose_motion(2)
	check(not game.stage.reduced and game.motion_mode==2,"동작 줄이기 끔")
	choose_motion(0)
	check(game.motion_mode==0 and FileAccess.get_file_as_bytes(file)==before_motion,"자동 복귀와 기록 파일 분리")
	tuner_checks()
	var shows = game.shows
	practice_checks(file)
	for i in 5:
		var play = Round.new(shows[i])
		check(play.total==[42,41,41,50,50][i],"방송별 동작 수")
		perfect(play)
		var r = play.result()
		check(r.score==100 and r.rating==100 and r.longest==play.total,"모든 동작을 맞힌 결과")
		play = Round.new(shows[i])
		perfect(play,100)
		check(play.result().score==60 and play.result().rating==100,"타이밍과 시청률 구분")
		var track = load("res://sound/show%d.ogg"%i)
		# Vorbis 끝 프레임과 정수 ms 반올림 차이만 허용한다. 음원을 다시 만들고 가져오지 않으면 여기서 걸린다.
		check(absf(track.get_length()-Round.new(shows[i]).end/1000.0)<0.001,"%d번 음원과 판정의 길이가 같다"%(i+1))
	for error in [-121,-120,-56,-55,55,56,120,121]:
		var play = Round.new(steady(shows[0]))
		play.tap(4500+error,1)
		check(play.result().hits==int(absi(error)<=120) and play.result().exact==int(absi(error)<=55),"판정 경계 %d"%error)
		var data = play.timing_report()
		check(data.median==(error if absi(error)<=120 else null) and data.early==int(error>=-120 and error< -55) and data.late==int(error>55 and error<=120),"리포트 경계 %d"%error)
	var sample = Round.new(steady(shows[0]))
	for ms in [4501,5500,8400,9560]:
		sample.tap(ms,1)
	var report = sample.timing_report()
	check(report.median==0.5 and report.offsets.size()==42 and report.offsets.slice(0,5)==[1,0,-100,60,null],"짝수 중앙값과 입력 순서, 놓침")
	sample.rewind(6000)
	check(sample.timing_report().offsets[2]==null and sample.timing_report().late==0,"되돌린 입력 제외")
	var roll = Round.new(steady(shows[0]))
	for t in [4500,5500,8500,8800,9500]:
		roll.tap(t,1)
	check(roll.result(9500).combo==4 and roll.result().longest==4,"빈 박의 중복 입력은 콤보 유지")
	check(roll.timing_report().extras==1 and roll.timing_report().median==0,"추가 탭은 중앙값에서 제외")
	roll.rewind(6000)
	check(roll.result(6000).combo==2 and roll.penalties.is_empty(),"이어하기가 현재 묶음만 되돌린다")
	mochi_checks(shows[2])
	fair_checks()
	for rate in [49.9,50.0,69.9,70.0,89.9,90.0]:
		var temp = Records.new(file)
		temp.data.set_value("0","rating",rate)
		check(temp.unlocked(1)==(rate>=50) and temp.count()==int(rate>=70) and (temp.best(0)>=Records.ENDING)==(rate>=90),"시청률 %.1f"%rate)
	var before_demo := FileAccess.get_file_as_bytes(file)
	game.home(3)
	game.begin(false)
	check(game.mode=="home","잠긴 방송에서 직접 플레이 차단")
	game.begin(true)
	game.update_play(59000)
	check(not game.hud.has("special") and game.stage.normal_ending(),"자동 보기에서 일반 결말만 표시")
	game.finish()
	check(FileAccess.get_file_as_bytes(file)==before_demo and game.records.count()==0,"자동 보기 보상과 기록 제외")
	check(game.play.timing_report().is_empty() and not game.hud.has("report"),"자동 보기 리포트 제외")
	game.next_channel()
	check(game.channel==0 and game.mode=="home","자동 보기 뒤 열린 채널로 복귀")
	game.begin(false)
	touch(beat(4500),true)
	touch(beat(4500)+20,false)
	game.update_play(beat(4600))
	check(game.play.result().hits==1,"터치 입력")
	game.start_us=Time.get_ticks_usec()-beat(8800)*1000
	game.pause()
	check(game.mode=="pause" and game.start_ms==beat(6000) and game.play.result().hits==1,"앱 중단")
	game.resume()
	check(game.mode=="play" and game.elapsed()>=beat(6000),"앱 복귀")
	game.update_play(game.play.ending_ms-1)
	check(not game.stage.normal_ending(),"마지막 응답까지 결말 숨김")
	game.update_play(game.play.ending_ms)
	check(game.stage.normal_ending() and not game.hud.has("special"),"마지막 응답이 끝나면 일반 결말")
	game.home(0)
	game.records.data.set_value("tickets","count",5)
	for i in 5:
		game.begin(false)
		perfect(game.play)
		game.update_play(game.play.ending_ms+500)
		check(game.hud.has("special") and not game.stage.normal_ending(),"특별 엔딩에서 일반 결말 제외")
		game.finish()
		check(game.mode=="result" and game.records.count()==i+1,"스티커 획득")
		game.hud.details.pressed.emit()
		game.hud.report.pressed.emit()
		check(game.mode=="timing" and game.hud.median.text=="0 ms","단편 리포트")
		game.go_back()
		check(game.mode=="result" and game.scores.size()==1,"리포트에서 결과 복귀")
		if i<4:
			game.home(i+1)
	check(game.show_finale and Records.new(file).count()==5,"단체 사진과 저장 복원")
	game.album(5)
	game.go_back()
	check(game.mode=="album" and game.selected==-1,"앨범으로 돌아오기")
	game.go_back()
	check(game.mode=="result","기존 결과로 복귀")
	game.records.data.set_value("tickets","count",5)
	practice_return(file)
	hold_guidance_checks()
	game.home(2)
	game.series = true
	game.begin(false)
	var earlier := play_until(24000)
	touch(24000,true)
	touch(25000,false)
	check(game.play.result().hits==earlier+2,"꾹 누르고 떼기")
	var playbacks: Array[WeakRef] = []
	for i in 5:
		playbacks.append(weakref(game.sound.music.get_stream_playback()))
		game.finish()
	check(game.scores.size()==5 and game.mode=="result" and game.channel==1,"다섯 편 이어서")
	game.hud.report.pressed.emit()
	check(game.scores[0].timing.channel==2 and game.scores[0].timing.release!=null,"연속 방송 첫 편 입력 유지")
	game.show_timing(4)
	check(game.scores[4].timing.channel==1 and game.hud.median.text=="기록 없음","연속 방송 마지막 편 성공 없음")
	game.go_back()
	check(Records.new(file).best(2)==100,"낮은 기록은 최고 기록을 덮어쓰지 않는다")
	for last_only in [false,true]:
		game.home(0)
		game.series = true
		game.begin(false)
		for i in 5:
			playbacks.append(weakref(game.sound.music.get_stream_playback()))
			if (i==4)==last_only:
				for note in game.play.notes:
					if not note.demo:
						game.play.tap(note.at,1,note.kind=="up")
			game.finish()
		check(game.sound.last==("lose" if last_only else "win"),"이어서 한 결과 음악은 평균 시청률을 따른다")
	game.home(2)
	game.series = false
	game.begin(false)
	playbacks.append(weakref(game.sound.music.get_stream_playback()))
	play_until(24000)
	game.press(24000,0,false)
	check(game.sound.pull>=0,"꾹 소리 시작")
	var cancel := InputEventScreenTouch.new()
	cancel.canceled = true
	game._input(cancel)
	check(game.play.active==-1 and game.sound.pull<0,"터치가 취소되면 꾹 소리도 멈춘다")
	game.sound.stop()
	game.free()
	# 한 프레임에 교체한 다섯 음원이 모두 정리된 뒤 검사를 종료한다.
	var deadline := Time.get_ticks_msec()+2000
	for playback in playbacks:
		while playback.get_ref() != null and Time.get_ticks_msec() < deadline:
			await process_frame
		check(playback.get_ref() == null, "연속 방송 음원 재생 객체 해제")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".motion"))
	print("Godot 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
