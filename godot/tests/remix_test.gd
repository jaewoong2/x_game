extends SceneTree

# 특집 채널 돌리기 리믹스(128 BPM), 타격감/피버/방송사고 연출, 한국어 보이스 큐를 검사한다.
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
var checks := 0
var failed := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func run():
	var file := "user://remix-test-%d.cfg"%Time.get_ticks_usec()
	var game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.motion_file = file+".motion"
	root.add_child(game)
	game.set_process(false)
	game.motion_mode = 2
	game.apply_motion()
	game.home(0)

	# 1. 리믹스 박자표 & 128 BPM 길이·음원 일치
	var remix_data: Dictionary = game.remix_show
	var rplay = Round.new(remix_data)
	check(rplay.is_remix and rplay.bpm==128,"리믹스 128 BPM 설정")
	check(rplay.intro_ms==1875 and rplay.ending_ms==54375 and rplay.end==56250,"128 BPM 구간 시각")
	check(rplay.total==42 and game.sound.remix_tune.size()==42,"리믹스 동작 수와 멜로디 수 일치")
	for key in remix_data.answers:
		var g := int(key)
		var part = Round.new(remix_data,false,g)
		var swap: int = part.handoff_at(g)
		check(part.channel_of(swap-1)==int(remix_data.channels[g]) and part.channel_of(swap)==int(remix_data.answers[key])
			and not part.is_responding(swap) and not part.quiet(swap,80),"교대 반 박 전 전환과 대사 비우기 %d"%g)
		check(part.notes.all(func(n): return n.ch==part.channel_of(n.at)) and part.notes.front().ch!=part.notes.back().ch,"시범과 응답의 타격음이 무대와 일치 %d"%g)
	check(rplay.bar_channels[13]==0 and rplay.answer_channels[13]==3 and rplay.channel_of(rplay.end)==0,"푸딩에서 펭귄으로, 마지막은 푸딩 엔딩")
	var track: AudioStream = load("res://sound/show5.ogg")
	check(absf(track.get_length()-56.25)<0.001,"리믹스 음원 길이 56.25초")
	for key in ["go","fever","super","oops","zap"]:
		check(game.sound.voice_streams.has(key) and game.sound.voice_streams[key].get_length()>0.1,"보이스/전환음 "+key)

	# 2. 홈 화면에서 바로 리믹스 시작 & 채널 전환 확인
	game.records.data.set_value("4","rating",50.0)
	game.home(5)
	check(game.mode=="home" and game.picked()==5,"다이얼 여섯 번째 칸이 특집 리믹스")
	game.ui.get_children().filter(func(n): return n is Button and n.text=="방송 시작")[0].pressed.emit()
	if game.hud.has("skip_lessons"):
		game.hud.skip_lessons.pressed.emit()
	check(game.mode=="play" and game.remix_mode and game.play.is_remix and game.play.practice<0,"리믹스 본방 시작")
	game.play.hearts = false  # 입력 없이 모든 무대의 배치를 확인한다.
	check(game.stage.active_channel()==0,"첫 구간은 푸딩 채널")

	# 16개 구간 순회하며 채널 전환과 TV 노이즈/OSD 동작 확인
	var seen := {}
	var cues_clear := true
	for bar in remix_data.channels.size():
		var t: int = roundi(game.play.bar_starts[bar] + 100)
		game.update_play(t)
		var expected_ch: int = int(remix_data.channels[bar])
		seen[expected_ch] = true
		if expected_ch==4:
			cues_clear = cues_clear and game.hud.turn.get_rect().end.x<190 and game.hud.beats.position.x>250
		else:
			cues_clear = cues_clear and game.hud.turn.get_rect().get_center().x==210 and game.hud.beats.scale==Vector2.ONE
		check(game.stage.active_channel()==expected_ch,"리믹스 %d구간 채널 %d 전환"%[bar+1,expected_ch])
	check(seen.size()==5,"다섯 방송이 리믹스에 모두 등장한다")
	check(cues_clear,"김밥 채널은 집게 양쪽에 차례와 박자를 놓고 다른 채널은 중앙으로 복귀")

	# 3. 타격감(판정·링·펀치줌) + 피버(15/25콤보) + 시청자 댓글 + 방송사고 컬러바
	game.start_remix(false)
	game.effects.reduced = false
	var first_note = null
	for n in game.play.notes:
		if not n.demo:
			first_note = n
			break
	game.press(first_note.at, 1, false)
	check(game.play.feedback=="exact" and game.effects.punch_age==0.0,"정확 타격 시 판정·펀치 줌")
	# 25콤보까지 연속 정확 타격 -> 피버 & 황금시간대 & 시청자 댓글 확인
	var hit_count := 0
	var saw_chat := false
	for n in game.play.notes:
		if not n.demo:
			if hit_count > 0:
				game.press(n.at, 1, n.kind=="up")
			game.update_play(n.at + 5)
			if game.effects.combo>=10 and game.stage.active_channel() in [0,1] and game.effects.chats.size()==1:
				saw_chat = true
			hit_count += 1
			if hit_count == 26:
				break
	check(game.fever_tier==2 and game.effects.combo>=25,"25콤보 달성 시 황금시간대 피버 진입")
	check(saw_chat,"10콤보 이상에서 푸딩·직장인에 댓글 한 개 등장")
	game.update_play(game.play.bar_times[10]+1)
	check(game.stage.active_channel()==3 and game.effects.chats.all(func(c):return c.text not in game.effects.CHAT_SHOW[0] and c.text not in game.effects.CHAT_SHOW[1]),"펭귄 무대로 넘어가면 이전 댓글 제거")
	# 2인 교대에서는 9구간의 마지막 입력 뒤 컷인이 다음 준비를 가리지 않는다.
	game.session.relay = true
	game.start_remix(false)
	game.effects.reduced = false
	for n in game.play.notes:
		if n.demo or n.hit>=0:
			continue
		if n.at==roundi(game.play.bar_starts[8]+12*game.play.step_ms):
			game.update_play(n.at+150)
			break
		game.press(n.at, 1, n.kind=="up")
		game.update_play(n.at+5)
	check(game.effects.glitch_age==0.0,"큰 콤보가 끊기고 다음 예고까지 여유가 있으면 컬러바 발동")
	game.session.relay = false
	for id in 5:
		game.records.data.set_value(str(id),"rating",60.0)
	game.home(3)
	game.begin(false)
	# 7구간 엇박 연타의 첫 박을 놓치고 반 박 뒤에 바로 돌아온다.
	var miss_at: int = roundi(game.play.bar_starts[6]+3*game.play.step_ms)
	var back_at: int = roundi(game.play.bar_starts[6]+4*game.play.step_ms)
	for n in game.play.notes:
		if not n.demo and n.at<miss_at:
			game.press(n.at,1,n.kind=="up")
			game.update_play(n.at+5)
	game.update_play(miss_at+150)
	check(game.effects.glitch_age>=0.24 and game.effects.miss_streak==1,"연타 도중 놓쳐도 바로 다음 펭귄 예고가 보인다")
	game.press(back_at,1,false)
	game.update_play(back_at+5)
	check(game.hud.judge.text=="딱 맞아요!","연타 복귀 시 앞선 판정과 겹치지 않는다")

	# 대사는 어느 방송에서도 시범, 내 박자와 앞뒤로 겹치지 않는다. 소리가 늦는 이어폰에서도 같다.
	for id in 6:
		game.records.data.set_value("tickets","count",5)
		for setup in [[0,16],[0,33],[180,16],[180,33]]:
			var lead: int = setup[0]
			game.session.kind = game.Kind.REMIX if id==5 else game.Kind.STANDARD
			game.channel = id%5
			game.begin(false)
			game.lead = lead
			var talked := 0
			var go := 0
			var clean := true
			var due: Array = game.play.notes.filter(func(n): return not n.demo)
			for t in range(0,game.play.ending_ms,setup[1]):
				while not due.is_empty() and due[0].at<=t:
					game.press(due[0].at,1,due[0].kind=="up")
					due.pop_front()
				game.sound.spoken = ""
				game.sound.last = ""
				game.update_play(t)
				if game.sound.last=="cheer":
					game.sound.spoken = "cheer"
				if game.sound.spoken!="":
					talked += 1
					go += int(game.sound.spoken=="go")
					var from: int = t+lead
					var to: int = from+game.voice_ms(game.sound.spoken)
					clean = clean and not game.play.notes.any(func(n): return n.at>from-(30 if n.demo else 100) and n.at<to+50)
			print("  %d번 방송 대사 %d번, 그중 간다 %d번 (지연 %d, 화면 간격 %dms)"%[id+1,talked,go,lead,setup[1]])
			check(clean and go==0,"%d번 연속 방송에 교대 대사 없음 (지연 %d)"%[id+1,lead])
	game.records.data.set_value("tickets","count",5)
	# 축하 대사를 기다리는 동안 콤보가 끊기면 버린다.
	game.session.kind = game.Kind.STANDARD
	game.channel = 0
	game.begin(false)
	game.say("fever",3000)
	game.update_play(3000)
	check(game.line=="","콤보가 끊긴 뒤 축하하지 않는다")
	# 특집 결과는 다이얼이 마지막으로 가리킨 방송과 섞이지 않는다.
	game.records.data.set_value("3","rating",0.0)
	game.channel = 4
	game.start_remix(true)
	game.finish()
	var labels := func(): return game.ui.get_children().filter(func(n): return n is Button).map(func(n): return n.text)
	check("직접 하기" in labels.call(),"특집 자동 보기 뒤 바로 직접 하기")
	game.records.data.set_value("4","rating",95.0)
	game.start_remix(false)
	game.finish()
	check("기념 앨범" in labels.call() and not "특별 엔딩 보기" in labels.call(),"특집 결과에서 다른 방송의 보상을 권하지 않는다")
	check(game.hud.has("watch") and game.hud.watch.text=="시범 보기","특집 결과 아래에 시범 보기 링크 표시")
	var left_before: int = game.tickets.left()
	game.hud.watch.pressed.emit()
	check(game.mode=="play" and game.play.watch and game.remix_mode and game.tickets.left()==left_before,"결과 아래 시범 보기는 시청권 없이 특집 시범 시작")
	game.finish()
	check(not game.hud.has("watch") and "다시 보기" in labels.call(),"시범 결과에는 시범 보기 중복 없이 다시 보기만 표시")
	game.home(5)
	game.practice(0)
	game.resume()
	game.finish()
	game.exit_practice()
	check(game.picked()==5,"특집 연습을 마치면 특집 채널로 돌아온다")
	# 2인 방송은 멈췄다가 이어 해도 시범 뒤 첫 입력 앞에 원·투가 다시 나온다.
	game.session.kind = game.Kind.STANDARD
	game.channel = game.Track.MOCHI
	game.session.relay = true
	check(game.begin(false),"차례 구령이 있는 떡메치기 교대 시작")
	for again in 2:
		var calls = game.voice.calls
		var first: int = game.play.phrases[1][0].at
		check(calls.next==0 and calls.events[0].name=="one" and calls.events[1].name=="two","이어 해도 첫 구령부터 %d"%again)
		for t in range(2000,first-game.lead,16):
			game.update_play(t)
		check(calls.next==2 and calls.last_end<first and calls.events[0].at>game.play.phrases[0][-1].at and calls.events[1].target==first and game.sound.cue_fx.playing,"시범 뒤 첫 타를 예고 %d"%again)
		game.start_ms = 2000
		game.play.rewind(2000)
		game.resume()
	game.session.relay = false
	game.records.data.clear()
	game.records.data.set_value("4","rating",50.0)
	game.start_remix(false)

	# 4. 동작 줄이기 켜면 방송사고 컬러바/흔들림/파동 생략
	game.motion_mode = 1
	game.apply_motion()
	game.effects.glitch_age = 1.0
	game.effects.trigger_glitch()
	check(game.effects.glitch_age==1.0,"동작 줄이기에서 방송사고 컬러바 생략")
	game.motion_mode = 0
	game.apply_motion()

	# 5. 리믹스 완주 시 기록이 키 "5"에 저장되고 본편 5개 해금/스티커를 건드리지 않는다
	game.start_remix(false)
	for n in game.play.notes:
		if not n.demo:
			game.press(n.at, 1, n.kind=="up")
	game.update_play(game.play.ending_ms + 100)
	check(game.hud.has("special"),"리믹스 90% 이상 특별 엔딩 표시")
	game.finish()
	check(game.mode=="result" and game.records.best(5)==100.0 and game.records.count()==0 and not game.records.unlocked(1),
		"리믹스 기록은 별도 저장되고 본편 해금에 영향을 주지 않는다")

	game.sound.stop()
	game.free()
	await create_timer(0.5).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".motion"))
	print("리믹스·연출 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
