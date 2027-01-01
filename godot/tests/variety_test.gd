extends SceneTree

# 예능 후반작업을 검사한다: 본방 멘붕 컷인, 앙코르 강제 종영, 대참사 결과, 제작실 네 방의 박자와 소리와 기록.
const Round = preload("res://game/round.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Content = preload("res://game/show_content.gd")
const Records = preload("res://game/records.gd")
const Backup = preload("res://game/backup.gd")
const Cutin = preload("res://game/cutin.gd")
const Cutoff = preload("res://game/cutoff.gd")
const CaptionDesk = preload("res://game/caption_desk.gd")
const CutinDesk = preload("res://game/cutin_desk.gd")
const SecretDesk = preload("res://game/secret_desk.gd")
var checks := 0
var failed := 0
var game

func _initialize():
	# 스크립트 오류로 멈추면 끝없이 기다리지 않고 실패로 끝낸다.
	create_timer(60).timeout.connect(func():
		printerr("실패  60초 안에 끝나지 않음")
		quit(1))
	run.call_deferred()

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func answers() -> Array:
	return game.play.notes.filter(func(n): return not n.demo)

func run():
	var file := "user://variety-test-%d.cfg"%Time.get_ticks_usec()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.motion_file = file+".motion"
	root.add_child(game)
	game.set_process(false)
	game.motion_mode = 2
	game.apply_motion()
	cutins()
	fair()
	masking()
	game.records.data.set_value("tickets","count",5)
	await results()
	await desks()
	backup()
	game.sound.stop()
	game.free()
	await create_timer(0.4).timeout
	for path in [file,file+".motion"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("예능 후반작업 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)

# 언제 어떤 컷인이 나오는지
func cutins():
	var fx = game.effects
	var miss: Array[Dictionary] = [{"what":"miss","why":"none","note":{}}]
	var twin: Array[Dictionary] = [{"what":"miss","why":"none","note":{},"same":true}]
	var hit: Array[Dictionary] = [{"what":"hit","why":"exact","note":{}}]
	game.home(0)
	game.begin(false)
	check(fx.on_events(miss,false,true)=="" and fx.cut_age>=fx.CUT,"한 번 틀리면 컷인 없음")
	check(fx.on_events(twin,false,true)=="" and fx.miss_streak==1,"한 번 빗나간 탭의 두 판정은 한 번의 실수")
	check(fx.on_events(miss,false,true)!="" and fx.cut_level==1 and fx.cut_age==0.0 and fx.glitch_age==0.0,"두 번 이어 틀리면 첫 컷인")
	fx.on_events(miss,false,true)
	check(fx.cut_level==2,"세 번째는 해골 두 개")
	for i in 3:
		fx.on_events(miss,false,true)
	check(fx.cut_level==3,"해골은 세 개까지만 쌓임")
	fx.on_events(hit,false,true)
	fx.cut_age = 1.0
	check(fx.on_events(miss,false,true)=="" and fx.cut_age==1.0,"맞히면 연속 실수를 다시 셈")
	fx.on_events(hit,false,true)
	var extra: Array[Dictionary] = [{"what":"extra","why":"","note":null}]
	var early: Array[Dictionary] = [{"what":"miss","why":"early","note":{}}]
	fx.on_events(miss,false,true)
	check(fx.on_events(extra,false,true)=="crow" and fx.cut_kind==Cutin.Kind.CROW,"두 번째 실수가 헛침이면 까마귀")
	fx.on_events(hit,false,true)
	fx.on_events(miss,false,true)
	check(fx.on_events(early,false,true)=="thud" and fx.cut_kind==Cutin.Kind.SOUL,"두 번째 실수가 조기 떼기면 영혼")
	fx.on_events(hit,false,true)
	fx.combo = 12
	check(fx.on_events(miss,false,false)=="","다음 예고가 가까우면 그리지 않음")
	fx.combo = 0
	check(fx.on_events(twin,false,true)=="thud" and fx.cut_kind==Cutin.Kind.BOLT,"끊긴 10콤보는 같은 실수의 빈 때에 번개")
	fx.on_events(hit,false,true)
	fx.combo = 24
	fx.on_events(miss,false,true)
	check(fx.cut_kind==Cutin.Kind.SOUL,"20콤보가 끊기면 영혼 가출")
	fx.cut_age = 1.0
	check(fx.on_events(miss,true,true)=="" and fx.cut_age==1.0,"자동 보기에는 컷인 없음")
	fx.reduced = true
	fx.glitch_age = 1.0
	fx.on_events(miss,false,true)
	check(fx.cut_age==0.0 and fx.glitch_age==1.0,"동작 줄이기에서는 흑백 없이 그림과 자막만")
	fx.reduced = false
	# 가장 낮은 화면과 높은 화면, 박자 점을 켰을 때도 위쪽 30% 안에 들어간다.
	for height in [760.0,940.0]:
		for top in [48.0,64.0]:
			fx.size = Vector2(420,height)
			fx.cut_top = top
			for ch in 5:
				fx.show_channel = ch
				var zone: Rect2 = fx.cut_zone()
				check(zone.position.x>=0 and zone.end.x<=420 and zone.end.y<=height*0.30 and zone.size.y>=60,"%d번 방송의 컷인 자리 (%d, %d)"%[ch+1,height,top])
	# 연습에서는 나오지 않는다.
	game.practice(4)
	game.resume()
	fx.cut_age = 1.0
	fx.combo = 12
	game.react(miss,roundi(game.play.bar_starts[4]))
	check(fx.cut_age==1.0,"연습에는 컷인 없음")

# 연출을 거친 방송과 박자표만으로 계산한 점수가 같다.
func fair():
	for id in Catalog.CHANNELS+Catalog.DESKS:
		game.records.data.set_value("tickets","count",5)
		game.effects.encore_lives = -1
		game.session.kind = game.Kind.STUDIO if id>=6 else (game.Kind.REMIX if id==5 else game.Kind.STANDARD)
		game.session.desk = maxi(0,Catalog.desk_index(id))
		game.channel = id if id<5 else 0
		game.launch(false)
		game.play.hearts = false   # 점수만 비교한다
		var plain = Round.new(game.show_data(),false,-1,false,true)
		var k := 0
		for n in answers():
			k += 1
			if k%5==0 or k%7==0:
				continue
			var at: int = n.at+(k%3-1)*50
			game.press(at,1,n.kind=="up")
			plain.tap(at,1,n.kind=="up")
			game.update_play(at+5)
			plain.advance(at+5)
			if k%6==0:
				game.press(at+150,1,false)
				plain.tap(at+150,1,false)
		game.play.advance(game.play.end)
		plain.advance(plain.end)
		var a: Dictionary = game.play.result()
		var b: Dictionary = plain.result()
		check(a.score==b.score and a.rating==b.rating and a.longest==b.longest,"%d번 음원: 연출이 점수를 바꾸지 않음"%id)

# 컷인 소리는 화면 간격과 이어폰 지연에 관계없이 시범이나 내 박자를 덮지 않는다.
func masking():
	for name in game.sound.CUTINS:
		check(game.sound.CUTINS[name].get_length()<=0.37,"%s 컷인 소리 길이"%name)
	for name in ["flat","crow"]:
		check(game.sound.FX[name].get_length()<=0.205,"%s 실패음 길이"%name)
	for id in 7:
		game.records.data.set_value("tickets","count",5)
		game.session.relay = id==6
		for lead in [0,180]:
			game.session.kind = game.Kind.REMIX if id>=5 else game.Kind.STANDARD
			game.channel = id%5
			game.launch(false)
			game.play.hearts = false  # 실수가 이어져도 마지막 컷인까지 검사한다.
			game.lead = lead
			var shown := 0
			var clean := true
			var due := answers()
			var k := 0
			for t in range(0,game.play.ending_ms,16):
				while not due.is_empty() and due[0].at<=t:
					k += 1
					if k%6 not in [0,1,2]:
						game.press(due[0].at,1,due[0].kind=="up")
					due.pop_front()
				game.effects.cut_age = 1.0
				game.talk_until = 0
				game.update_play(t)
				if game.effects.cut_age==0.0:
					shown += 1
					var until: int = t+roundi(game.effects.CUT*1000)
					if game.play.continuous:
						until += roundi(game.play.beat_ms)
					clean = clean and not game.play.notes.any(func(n): return n.at>t and n.at<until)
			# 리믹스도 짧은 쉼에만 컷인이 들어가고 다음 입력 한 박 전에는 사라진다.
			check(clean and shown>0,"%d번 방송 컷인 %d번이 다음 박자 전에 사라짐 (지연 %d)"%[id+1,shown,lead])
	game.session.relay = false

func results():
	for i in 5:
		game.records.data.set_value(str(i),"rating",60.0)
	game.home(1)
	game.begin(false)
	game.finish()
	check(game.hud.has("flop") and game.flopped(),"50% 미만 결과에 대참사 그림")
	game.open_news()
	check(game.hud.preview.get_child(0).get_child(0).flop!=null,"속보 이미지에도 대참사 그림")
	game.begin(true)
	game.finish()
	check(not game.hud.has("flop"),"자동 보기에는 대참사 없음")
	game.begin(false)
	for n in answers():
		game.play.tap(n.at,1,n.kind=="up")
	game.finish()
	check(not game.hud.has("flop"),"성공한 결과에는 대참사 없음")
	# 강제 종영은 결과를 먼저 정하고 잠깐 덮었다가 스스로 사라진다.
	game.records.data.set_value("5","rating",60.0)
	game.home(5)
	game.start_encore()
	game.press(game.play.notes[0].at,1,false)
	game.update_play(game.play.notes[3].at+game.play.window_ms+1)
	var over: Array = game.get_children().filter(func(n): return n is Cutoff)
	check(game.mode=="result" and over.size()==1 and game.sound.last=="doom","목숨을 모두 잃으면 강제 종영 화면과 소리")
	check(over[0].mouse_filter==Control.MOUSE_FILTER_STOP,"급하게 누르던 탭이 결과 단추를 누르지 않음")
	await create_timer(1.0).timeout
	check(game.get_children().all(func(n): return not n is Cutoff),"강제 종영 화면은 1초 안에 사라짐")

# 제작실 여섯 방
func desks():
	game.records.data.clear()
	game.records.data.set_value("2","rating",50.0)
	for i in Catalog.DESKS:
		var track: int = Catalog.desk_track(i)
		game.records.data.set_value("tickets","count",5)
		check(game.records.unlocked(Catalog.record(track)) and (i>=4 or not game.records.unlocked(Catalog.record(Catalog.desk_track(i+1)))),"%d번째 방까지만 열림"%(i+1))
		game.session.relay = true
		game.start_studio(false,i)
		var old: Round = game.play
		check(not old.continuous and old.notes[0].demo and game.sound.music.stream.resource_path==Content.song(track) and game.sound.tune.size()==old.total,"제작실 %d번 방 2인 시범과 응답"%(i+1))
		game.session.relay = false
		game.start_studio(false,i)
		var play: Round = game.play
		check(play.continuous and play.total==2*old.total and play.end==old.end and play.finish_ms==old.finish_ms,"제작실 %d번 방 곡 길이와 마지막 박 유지"%(i+1))
		check(play.notes.all(func(n): return not n.demo and n.hit<0 and play.is_responding(n.at)),"제작실 %d번 방 첫 타부터 끝까지 직접 입력"%(i+1))
		check(game.sound.music.stream.resource_path==Content.song(track,true),"제작실 %d번 방 연속 반주"%(i+1))
		game.update_play(play.intro_ms-roundi(play.beat_ms))
		check(game.hud.countdown.text=="1" and not game.stage.demo_notes().is_empty() and play.result().hits==0,"제작실 %d번 방 시작 전 시범은 무득점"%(i+1))
		await process_frame
		game.update_play(play.intro_ms)
		check(game.hud.countdown.text=="시작!" and game.hud.ring.visible and not game.hud.turn.visible,"제작실 %d번 방 시작과 첫 박자 원"%(i+1))
		check(game.mode=="play" and game.play.is_studio and game.play.patterns.size()==16,"%d번째 방 시작"%(i+1))
		check(game.sound.tune.size()==game.play.total,"%d번째 방 멜로디 음 수"%(i+1))
		check(absf(game.sound.music.stream.get_length()-game.play.end/1000.0)<0.15,"%d번째 방 음원 길이"%(i+1))
		check(game.stage.active_channel()==6 and game.effects.show_channel>=6,"%d번째 방의 배경"%(i+1))
		# 무대가 모든 구간에서 오류 없이 그려진다. 한 박은 놓치고 한 박은 늦게 친다.
		var k := 0
		for n in answers():
			k += 1
			if k!=4:
				game.press(n.at+(70 if k==5 else 0),1,n.kind=="up")
			game.update_play(n.at+80)
			if k==1:
				check(n.hit==n.at and play.result().hits==1,"첫 타를 채점")
			if k%4==0:
				await process_frame
		check(play.result().hits==play.total-1 and not game.hud.turn.visible,"제작실 %d번 방 한 번 놓치고 끝까지 연속 진행"%(i+1))
		game.finish()
		check(game.records.best(Catalog.record(track))>=90 and game.records.count()==0,"%d번째 방 기록은 따로 저장"%(i+1))
	game.home(9)
	check(game.hud.name.text=="제작실" and game.dial.star and game.dial.value==5,"제작실 마지막 별은 제작실 리믹스")
	var preview := {}
	for g in 8:
		game.menu_view.preview(g*Round.GROUP+100)
		preview[game.stage.studio_cast.scene_at(game.play,game.stage.t)] = true
	check(preview.size()==5,"제작실 리믹스 미리보기에 다섯 방 모두 등장")
	# 리믹스에서는 구간마다 방이 바뀌고 소리도 그 방 것을 쓴다.
	game.start_studio(true,5)
	var seen := {}
	for g in game.play.patterns.size():
		game.update_play(roundi(game.play.bar_starts[g]+10))
		seen[game.stage.studio_cast.scene_at(game.play,game.stage.t)] = true
	check(seen.keys().size()==5,"제작실 리믹스에 다섯 방이 모두 나옴")
	# 음향실의 모든 구간에서 동작마다 가릴 말이 하나씩 있고, 앞뒤 마디의 말이 같다.
	for desk in [0,5]:
		game.start_studio(true,desk)
		for g in game.play.patterns.size():
			if desk==5 and game.play.bar_channels[g]!=6: continue
			var first: Array = game.play.phrases[2*g]
			var shown: Array = SecretDesk.cells(g,first).map(func(c): return c.text)
			var mine: Array = SecretDesk.cells(g,game.play.phrases[2*g+1]).map(func(c): return c.text)
			var starts: int = first.filter(func(n): return n.kind!="up").size()
			check(shown==mine and shown.size()==starts and shown.all(func(w): return w!="" and w.length()<=11),"음향실 %d번 방 %d구간의 비밀"%[desk+1,g+1])
	game.records.data.set_value("tickets","count",5)
	# 떼는 시각은 박자 점이 없어도 반 박 전부터 알 수 있다.
	for i in 3:
		game.guide = false
		game.start_studio(false,i)
		game.play.hearts = false   # 치지 않고 건너뛰는 검사라 목숨을 끈다
		var down = answers().filter(func(n): return n.kind=="down")[0]
		var up = game.play.notes[game.play.notes.find(down)+1]
		game.press(down.at,1,false)
		check(game.sound.pull>=0,"%d번째 방 누르는 동안 소리"%(i+1))
		game.update_play(up.at-200)
		check(not game.hud.judge.visible and game.stage.studio_cast.hold_prompt(game.play,game.stage.t,game.stage.Cast.motion(game.play,game.stage.t))=="떼기 준비","%d번째 방 떼기 예고"%(i+1))
		game.press(up.at-400,1,true)
		check(game.sound.last=="miss" and game.sound.pull<0,"%d번째 방 일찍 떼면 실패음"%(i+1))
	# 자막실과 컷인실도 앞뒤 마디에 같은 글자와 해골이 나온다. 키캡에 적을 글은 두 글자까지다.
	for desk in [1,2]:
		game.start_studio(true,desk)
		for g in game.play.patterns.size():
			var lists := [game.play.phrases[2*g],game.play.phrases[2*g+1]]
			var starts: int = lists[0].filter(func(n): return n.kind!="up").size()
			if desk==1:
				var texts: Array = lists.map(func(l): return CaptionDesk.keys(g,l).map(func(c): return c.text))
				check(texts[0]==texts[1] and texts[0].size()==starts and texts[0].all(func(w): return w!="" and w.length()<=2),"자막실 %d구간의 키캡"%(g+1))
			else:
				check(CutinDesk.drops(lists[0]).size()==starts and CutinDesk.drops(lists[1]).size()==starts,"컷인실 %d구간의 해골"%(g+1))
	# 꾹을 일찍 떼면 글자와 삐가 그 자리에서 멈춘다.
	game.start_studio(false,1)
	var held = answers().filter(func(n): return n.kind=="down")[0]
	var end = game.play.notes[game.play.notes.find(held)+1]
	for n in answers():
		if n.at>=held.at:
			break
		game.play.tap(n.at,1,n.kind=="up")
	game.press(held.at,1,false)
	game.press(end.at-400,1,true)
	var cast = game.stage.studio_cast
	check(cast.held_until(game.play,end,end.at-400)==end.at-400 and cast.held_until(game.play,end,end.at+300)==end.at-400,"일찍 뗀 자리에서 멈춤")
	check(cast.just_lost(game.play,end.at),"일찍 뗀 박은 실패 말풍선으로 알림")
	# 다음 마디도 직접 친다. 이어지는 꾹을 맞히면 앞선 실패 안내만 사라진다.
	var next_hold = game.play.notes[game.play.notes.find(end)+1]
	game.press(next_hold.at,1,false)
	check(next_hold.hit==next_hold.at and not cast.just_lost(game.play,end.at+1500),"다음 꾹을 맞히면 앞서 놓친 박의 안내는 1초 뒤 사라짐")
	# 키는 손을 떼어야 올라오고, 그때 '각' 소리가 난다. 판정은 누를 때 끝나 점수와는 상관없다.
	game.start_studio(false,1)
	var desk_keys = cast.captions
	var first = answers()[0]
	game.press(first.at,1,false)
	check(game.sound.key_up!=null and first.exact,"누르면 '각'을 기다림")
	check(desk_keys.up_at(game.play,first,first.at+300)>first.at+300,"누르고 있으면 키가 올라오지 않음")
	game.press(first.at+310,2,true)
	check(game.sound.key_up!=null,"다른 손가락을 떼어도 그대로")
	var before: Dictionary = game.play.result(first.at+320)
	game.press(first.at+320,1,true)
	check(game.sound.key_up==null and desk_keys.up_at(game.play,first,first.at+330)==first.at+320,"떼면 '각' 하고 올라옴")
	check(game.play.result(first.at+320)==before,"떼는 동작은 점수를 바꾸지 않음")
	check(CaptionDesk.depth(60,-1,false)>0.85 and CaptionDesk.depth(400,75,false)<0.0 and CaptionDesk.depth(700,300,false)==0.0,"키가 바닥에 닿고 살짝 튀어 오른 뒤 멈춤")
	check(CaptionDesk.depth(5,-1,true)==1.0 and CaptionDesk.depth(100,5,true)==0.0,"동작 줄이기에서는 튕기지 않음")
	game.start_studio(true,1)
	check(game.sound.auto_lift,"자동 보기는 스스로 '각' 소리를 냄")
	# 안내 문구가 오른쪽 별과 겹치지 않는다(판정 글자의 자리는 216).
	for i in Catalog.DESKS:
		var wide: float = Cutin.FONT.get_string_size(game.studio_shows[i].cue,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
		check(wide<=220,"%d번째 방 안내 문구 폭 %d"%[i+1,wide])

func backup():
	game.records.data.clear()
	game.records.data.set_value("9","rating",77.0)
	var text: String = Backup.encode(game.records)
	game.records.data.clear()
	check(Backup.merge(game.records,text) and game.records.best(9)==77.0,"새 방 기록도 백업하고 되돌림")
	var old := {"hanip":1,"records":[]}
	for i in 8:
		old.records.append({"rating":80.0} if i==7 else {})
	check(Backup.merge(game.records,JSON.stringify(old)) and game.records.best(7)==80.0,"예전 여덟 줄 백업도 읽음")
