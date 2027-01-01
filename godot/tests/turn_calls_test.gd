extends SceneTree

const Calls = preload("res://game/turn_calls.gd")
const Round = preload("res://game/round.gd")
const Catalog = preload("res://game/show_catalog.gd")
const Content = preload("res://game/show_content.gd")
const Arcade = preload("res://game/arcade/arcade.gd")
const Course = preload("res://game/arcade/course.gd")
const Judge = preload("res://game/arcade/judge.gd")
var calls := Calls.new()
var checks := 0
var failed := 0
var charts := 0
var relays := 0
var sounds := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed<20:
			printerr("실패  ",title)

func turn_call(_sample: AudioStream, _rate: float) -> void:
	sounds += 1

func broadcast(play: Round) -> void:
	charts += 1
	calls.broadcast(play,0)
	var targets := {}
	var previous := -1
	for e in calls.events:
		var index := play.note_times.bsearch(e.target)
		check(e.at>previous and e.until<=e.target-50 and (index==0 or e.at>play.notes[index-1].at),"시범과 접점 사이 %s"%e)
		var note := play.notes[index]
		check(not note.demo and (note.kind=="up")==(e.name=="lift"),"떼는 박에는 상승음만")
		if e.name=="press":
			check(note.kind=="down","누르는 박에만 하강음")
		check(play.finish_ms<0 or e.until<=play.finish_ms-350,"마지막 300ms 정적과 프레임 여유")
		previous = e.until
		targets[e.target] = e.name
	if play.continuous:
		check(calls.events[0].name=="one" and calls.events[1].name=="two" and calls.events[1].target==play.notes[0].at,"1인 첫 구령")
	else:
		for g in play.patterns.size():
			var first: int = play.phrases[2*g+1][0].at
			check(targets.get(first,"")==("two" if g%2==0 else "ee"),"교대 %d구간 %dms"%[g,first])
			relays += 1
	# 180ms 출력 지연, 124% 속도, 30fps. 같은 시각을 두 번 읽어도 한 번만 난다.
	sounds = 0
	for t in range(0,play.end,41):
		calls.advance(t+223,self)
		calls.advance(t+223,self)
	check(sounds==calls.events.size(),"배속에서 빠지거나 겹친 구령 %d/%d"%[sounds,calls.events.size()])

func arcade(judge: Judge, maze := false) -> void:
	calls.arcade(judge,0,maze)
	if judge is Calls.Claw:
		for g in judge.groups.size():
			var bounds: Array = judge.groups[g]
			if not judge.games.is_empty() and judge.games[g]!="claw":
				continue
			var answer: int = bounds[0]+Calls.Claw.CALL
			var cues := calls.events.filter(func(e): return e.target>=bounds[0] and e.target<bounds[1])
			check(cues.size()==1,"인형마다 한 번")
			check(cues.size()==1 and cues[0].name=="whistle" and cues[0].at==answer-250 and cues[0].target==answer,"인형 시범 뒤 반 박")
	if not judge is Calls.Claw or not judge.games.is_empty():
		check(calls.events.size()>=2 and calls.events[0].name=="one" and calls.events[1].name=="two","오락실 첫 구령")
	if maze:
		check(calls.events.size()==2,"미로는 입장만")
	for e in calls.events:
		check(judge.notes.any(func(n): return n.at==e.target and n.kind!="trap"),"함정을 예고하지 않음")
		check(not judge.notes.any(func(n): return e.at<=n.until and e.until>=n.at),"화음·홀드·함정 보호 %s"%e)
	judge.watch = true
	calls.arcade(judge,0,maze)
	check(calls.events.is_empty(),"자동 시범에서 구령 끄기")

func run() -> void:
	var shows: Array = JSON.parse_string(FileAccess.get_file_as_string(Content.chart(0)))
	var editions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/editions.json"))
	for i in Catalog.CHANNELS+Catalog.DESKS:
		var show: Dictionary = shows[i] if i<Catalog.REGULAR else JSON.parse_string(FileAccess.get_file_as_string(Content.chart(i)))
		broadcast(Round.new(show,false,-1,false,true))
		broadcast(Round.new(show))
		if show.has("cherry"):
			broadcast(Round.new(show,false,-1,true,true))
		broadcast(Round.new(show.merged({"solo_patterns":editions.hard[i].patterns},true),false,-1,false,true))
	for special in editions.specials:
		broadcast(Round.new(special,false,-1,false,true))
		broadcast(Round.new(special.merged({"patterns":special.hard},true),false,-1,false,true))
	var play := Round.new({"patterns":"26 26 246 036 (04) !02 !2"},false,-1,false,true)
	calls.broadcast(play,0)
	var names := calls.events.map(func(e): return e.name)
	check(names.slice(0,6)==["one","two","ho","ee","ring","ding"] and calls.events[4].target==play.phrases[4][0].at,"긴 쉼 뒤 구령, 정박은 하행")
	check("ring" in names.slice(6) and "press" in names and "lift" in names and "whistle" in names,"엇박 상행, 홀드, 짧은 마디")
	sounds = 0
	calls.advance(play.end,self)
	check(sounds==0,"지나간 신호 몰아서 재생하지 않기")
	calls.broadcast(play,play.bar_times[3],2000)
	check(calls.events[0].target==play.bar_times[3] and calls.events[0].at==play.bar_times[3]-1000,"되감기 준비 숫자에서 첫 타 예고")
	play.watch = true
	calls.broadcast(play,0)
	check(calls.events.is_empty(),"방송 시범")
	var moves := Round.new({"patterns":"045 0(46) 26"},false,-1,false,true)
	calls.broadcast(moves,0)
	var cues := {}
	for e in calls.events:
		cues[e.at] = [e.name,e.target]
	check(cues.get(2750)==["rim",3000] and cues.get(2875)==["rim",3000],"마디 중간 연타 앞 나무 두드림")
	check(cues.get(6750)==["press",7000] and cues.get(7250)==["lift",7500],"마디 중간 꾹과 떼기 반 박 전")
	var tmp := "user://calls-%d.cfg"%OS.get_process_id()
	var game: BroadcastGame = preload("res://main.tscn").instantiate()
	game.motion_file = tmp
	game.records = preload("res://game/records.gd").new(tmp+".records")
	game.arcade.shelf = preload("res://game/arcade/shelf.gd").new(tmp+".arcade")
	root.add_child(game)
	game.set_process(false)
	var arc := game.arcade
	for pick in Arcade.VARIABLE:
		arc.pick = pick
		for level in 3:
			for seed_value in 10:
				var course := Course.new(arc.chart(pick),Arcade.GAMES[pick].id,level,seed_value,[])
				arcade(arc.make_judge(course.data,false),pick==Arcade.MAZE)
	for level in 3:
		arcade(Judge.new(arc.chart(Arcade.KEYS),false,level))
	arc.pick = Arcade.REMIX
	for version in 3:
		arc.mix.version = version
		arcade(arc.make_judge(arc.course_data(),false))
	arc.pick = Arcade.WAX
	game.home(0)
	game.settings()
	check(game.hud.calls.on,"차례 소리 기본 켬")
	game.hud.calls.pressed.emit()
	game.sound.calls_enabled = true
	game.load_motion()
	check(not game.sound.calls_enabled,"구령만 끄기 저장")
	game.records.data.set_value(str(Catalog.Track.PUDDING),"rating",75)
	game.home(Catalog.Track.OFFICE)
	check(game.begin(false),"야구 본방 시작")
	check(game.voice.calls.events.is_empty() and game.sound.music.playing,"반주 유지")
	game.sound.stop()
	game.sound.calls_enabled = true
	game.clock.launch(false,6,true)
	var live := game.voice.calls
	game.count_until = Time.get_ticks_msec()+roundi(2*game.play.beat_ms)
	game.clock.update_countdown()
	check(live.next==1 and game.sound.cue_fx.playing,"준비 중 원")
	game.count_until = Time.get_ticks_msec()+roundi(game.play.beat_ms)
	game.clock.update_countdown()
	check(live.next==2,"준비 중 투")
	game.count_until = 0
	game.clock.update_countdown()
	check(live.next==2,"시작할 때 중복 없음")
	game.pause()
	check(not game.sound.cue_fx.playing,"멈추면 차례 소리도 정지")
	game.home(Catalog.Track.PUDDING)
	game.options()
	check(game.hud.coop_tip.text==tr("OPTIONS_SOLO_CALL_TIP"),"푸딩 원곡도 구령 안내")
	game.home(Catalog.Track.OFFICE)
	game.options()
	check(game.hud.coop_tip.text==tr("OPTIONS_SOLO_CALL_TIP"),"야구는 혼자 할 때도 구령 안내")
	game.home(Catalog.Track.PUDDING)
	check(game.begin(false),"푸딩 본방 시작")
	check(game.play.bpm==112 and live.events.size()>=2 and live.events[0].name=="one" and live.events[1].name=="two" and live.events[1].target==game.play.notes[0].at,"푸딩 원곡 첫 타 앞 원·투")
	check(game.sound.hit_sound==load("res://sound/pudding_spoon.wav") and game.sound.response_note(0)==load("res://sound/song0.wav") and game.sound.response_note(1)==load("res://sound/song0b.wav"),"푸딩 숟가락 접점과 탱·글 응답")
	game.records.data.set_value(str(Catalog.Track.MOCHI),"rating",75)
	game.home(Catalog.Track.PENGUIN)
	game.options()
	check(game.hud.coop_tip.text==tr("OPTIONS_SOLO_TIP"),"펭귄 원곡은 구령 안내 생략")
	game.home(Catalog.Track.PENGUIN)
	check(game.begin(false),"펭귄 본방 시작")
	check(game.play.bpm==124 and game.sound.calls_enabled and live.events.is_empty(),"펭귄 원곡의 준비음만 사용")
	check(game.sound.hit_sound==load("res://sound/hit3.wav") and game.sound.note_sound==load("res://sound/tune3.wav"),"펭귄 박수와 관악기 응답")
	game.free()
	for suffix in ["",".records",".arcade"]:
		if FileAccess.file_exists(tmp+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp+suffix))
	await create_timer(.4).timeout
	print("방송 %d개 · 교대 %d회 · 차례 소리 %d개 중 %d개 실패"%[charts,relays,checks,failed])
	quit(int(failed>0))
