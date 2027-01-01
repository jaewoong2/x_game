extends SceneTree

# 맞힘, 놓침, 헛침, 꾹 누르기가 알맞은 소리를 한 번씩만 내는지 확인한다.
const Round = preload("res://game/round.gd")
const Sound = preload("res://game/sound.gd")
const Catalog = preload("res://game/show_catalog.gd")
# 고정 120 BPM. 첫 두 탭, 6번째 묶음의 꾹, 10번째 묶음의 탭과 꾹을 함께 검사한다.
const PATTERN := {"bpm":120,"patterns":"04 04 02 024 02 (04) 02 02 02 2(46)"}
const ENCORE := {"bpm":128,"patterns":"!0123 !0123"}
var sound: Sound
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

var playing: Round

func fresh(channel: int, show: Dictionary, watch := false, practice := -1, from := -1) -> Round:
	playing = Round.new(show,watch,practice)
	var start: int = playing.start if from<0 else from
	playing.rewind(start)
	sound.setup(channel)
	sound.start(start)
	sound.last = ""
	return playing

func synthetic(watch := false, practice := -1, from := -1) -> Round:
	var play := fresh(Catalog.Track.MOCHI,PATTERN,watch,practice,from)
	# 채보 길이가 바뀌어도 고정 패턴의 모든 응답에 음이 있다.
	sound.tune = []
	sound.tune.resize(play.notes.back().order+1)
	sound.tune.fill(0)
	return play

func press(play: Round, ms: int, up := false) -> void:
	sound.hear(play.tap(ms,1,up))

func heard(ms: int) -> String:
	sound.last = ""
	sound.hear(playing.advance(ms))
	return sound.last

# 실제 채보는 이 검사에서만 읽는다. 입력과 소리 순서 검사는 아래의 합성 채보를 쓴다.
func check_tracks() -> void:
	var shows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://game/shows.json"))
	check(shows.size()==Catalog.REGULAR,"정규 방송 수")
	var tracks: Array = shows.duplicate()
	for name in ["remix"]+Catalog.DESK_FILES:
		tracks.append(JSON.parse_string(FileAccess.get_file_as_string("res://game/%s.json"%name)))
	for place in tracks.size():
		# 제작실은 다이얼 순서와 음원 번호가 다르다.
		var i: int = place if place<Catalog.CHANNELS else Catalog.desk_track(place-Catalog.CHANNELS)
		var play := fresh(i,tracks[place])
		check(sound.music.stream is AudioStreamOggVorbis and not sound.music.stream.loop,"%d번 Vorbis 본방"%i)
		check(absf(sound.music.stream.get_length()*1000-play.end)<2.0,"%d번 채보와 재생 길이"%i)
		check(play.total>0 and play.notes.size()==2*play.total and sound.tune.size()==play.total,"%d번 시범·응답·음높이 수"%i)
		var order := 0
		var valid := true
		for note in play.notes:
			if not note.demo:
				valid = valid and note.order==order and note.order<sound.tune.size()
				order += 1
		check(valid and order==play.total,"%d번 응답 순서와 음높이 인덱스"%i)
		if i>=Catalog.REGULAR:
			continue
		check(sound.tunes[i].size()==play.total and sound.tune==sound.tunes[i],"%d번 방송의 멜로디 음 수"%(i+1))
		check(sound.tunes[i].all(func(n): return absf(n)<=12),"멜로디가 한 옥타브 안에 있다")
		check(absf(sound.music.stream.get_length()-play.end/1000.0)<0.06 and sound.hit_sound.get_length()<0.35,"%d번 음악과 타격음 길이"%(i+1))

	for i in 7:
		var track := i if i<6 else 0
		var play := Round.new(tracks[track],false,-1,i==6,true)
		sound.setup(track,true,i==6)
		var label := "체리" if i==6 else "%d번 연속판"%i
		check(sound.music.stream is AudioStreamOggVorbis and not sound.music.stream.loop,label+" 전용 Vorbis")
		check(absf(sound.music.stream.get_length()*1000-play.end)<2.0,label+" 채보와 재생 길이")
		var order := 0
		for n in play.notes:
			if not n.demo and n.order==order:
				order += 1
		check(order==play.total and order==sound.tune.size(),label+" 타격 순서와 음높이 수")

func check_pudding_voices() -> void:
	var voices := [load("res://sound/song0.wav"),load("res://sound/song0b.wav")]
	for mode in ["solo","duo","hard"]:
		sound.setup(Catalog.Track.PUDDING,mode!="duo",false,"_hard0" if mode=="hard" else "")
		var alternating := true
		for order in sound.tune.size():
			alternating = alternating and sound.response_note(order)==voices[order%2]
		check(alternating and sound.use_turn_calls(false),mode+" 푸딩 탱·글과 차례 구령")
		check(sound.hit_sound==load("res://sound/pudding_spoon.wav"),mode+" 푸딩 숟가락 접점만 사용")
		check(sound.sample("miss")==load("res://sound/miss.wav"),mode+" 푸딩 원래 실패음")
	sound.setup(Catalog.Track.PUDDING,true,true)
	check(sound.hit_sound==load("res://sound/hit0.wav"),"체리 특집은 기존 타격음 유지")
	check(sound.response_note(1)==load("res://sound/tune0.wav") and sound.use_turn_calls(true),"체리 특집은 기존 악기와 구령 유지")
	sound.setup(Catalog.Track.REMIX,true)
	check(sound.response_note(0,Catalog.Track.PUDDING)==load("res://sound/tune0.wav"),"리믹스의 푸딩 악기 유지")

func run() -> void:
	sound = Sound.new()
	root.add_child(sound)
	check_tracks()
	check_pudding_voices()
	check(sound.music.bus==&"BGM" and sound.lobby.bus==&"BGM" and sound.jingle.bus==&"BGM","배경음 버스")
	check(sound.fx.bus==&"SFX" and sound.tap.bus==&"SFX" and sound.fx.stream.polyphony==32,"효과음 버스와 동시 발음")
	check(sound.cue_fx.bus==&"Voice","음성 버스")
	var master := AudioServer.get_bus_index(&"Master")
	check(AudioServer.get_bus_effect(master,0) is AudioEffectHardLimiter and AudioServer.is_bus_effect_enabled(master,0),"마스터 리미터")
	# 연습은 전체 멜로디에서 그 구간의 음을 가져온다.
	var full = synthetic()
	var skip := 0
	for bar in 5:
		skip += full.patterns[bar].length()
	check(synthetic(false,5).notes[-1].order==skip+full.patterns[5].length()-1 and playing.notes[0].order==skip,"연습 구간의 멜로디")
	# 합성 패턴의 첫 응답은 4초와 5초, 꾹 누르기는 24~25초다.
	var play = synthetic()
	press(play,4010)
	check(sound.last=="shine" or sound.last=="hit","맞히면 타격음")
	check(heard(4125)=="","맞힌 박에는 실패음이 없다")
	press(play,4500)
	check(sound.last=="","쉬는 박에는 실패음 없음")
	check(heard(5120)=="" and heard(5121)=="miss" and heard(5140)=="","놓친 박은 판정이 끝난 뒤 한 번만")
	# 시점을 벗어난 탭은 놓침이 확정될 때만 실패음이 난다.
	play = synthetic()
	press(play,4000)
	sound.last = ""
	press(play,4850)
	check(sound.last=="" and heard(5121)=="miss","150ms 빠른 탭 뒤 시간 초과로 한 번만 알림")
	play = synthetic()
	press(play,4150)
	check(sound.last=="miss","150ms 늦은 탭은 놓침 뒤에 헛침을 겹치지 않는다")
	play = synthetic()
	check(heard(4121)=="miss","시간 초과를 화면에서 먼저 알린다")
	sound.last = ""
	press(play,4150)
	check(sound.last=="","화면 다음 입력에서도 같은 실수는 한 번만 울린다")
	# 합성 앙코르의 연속 네 타. 시범과 응답은 각각 강·약·강·약으로 끝난다.
	play = fresh(Catalog.Track.GIMBAP,ENCORE,false,0)
	check(play.notes.map(sound.accent_db)==[0.0,-2.5,0.0,-2.5,0.0,-2.5,0.0,-2.5],"시범과 응답의 엇박 강약")
	check(play.notes.filter(func(n): return n.phrase_end)==[play.notes[3],play.notes[7]],"각 차례의 마지막 타만 강조")
	check(not sound.audience_on(play.notes[-1],14) and sound.audience_on(play.notes[-1],15),"피버가 시작되면 관객이 끝박을 받는다")
	check(not sound.audience_on(play.notes[-2],25) and sound.FX.audience.get_length()<0.17,"슈퍼 피버에서도 연타 중간은 비운다")
	check(sound.FX.miss.get_length()<0.11 and sound.FX.shine.get_length()<0.13,"실패와 반짝임은 짧게")
	play = fresh(Catalog.Track.GIMBAP,ENCORE,false,1)
	check(play.notes[-1].finish and sound.FX.finish.get_length()<0.46,"피니시 폭죽은 마지막 응답 한 박 안에 끝난다")
	check(not sound.audience_on(play.notes[-1],25),"피니시에 관객 박수를 겹치지 않는다")
	play = synthetic(false,-1,22000)
	press(play,24000)
	check(sound.pull>=0,"누르는 동안 늘어나는 소리")
	press(play,25000,true)
	check(sound.last=="pop" and sound.pull<0,"제때 떼면 톡")
	play = synthetic(false,-1,22000)
	press(play,24000)
	press(play,24500,true)
	check(sound.last=="miss" and sound.pull<0,"일찍 떼면 실패음")
	check(heard(25130)=="","일찍 뗀 뒤 다시 울리지 않는다")
	play = synthetic(false,-1,22000)
	press(play,24000)
	check(heard(25180)=="" and sound.pull>=0 and heard(25181)=="pop" and sound.pull<0,"오래 누르면 저절로 톡")
	play = synthetic(false,-1,22000)
	play.apply_profile({"soft_release":false})
	press(play,24000)
	check(heard(25121)=="miss" and sound.pull<0,"프로 PD는 너무 오래 누르면 실패음")
	# 늦게 뗀 터치와 화면 갱신이 겹쳐도 한 번만 울린다.
	play = synthetic(false,-1,22000)
	press(play,24000)
	check(heard(25179)=="","판정이 끝나기 전에는 조용하다")
	press(play,25181,true)
	check(sound.last=="pop" and heard(25185)=="" and heard(25200)=="","늦게 떼도 톡은 한 번만")
	# 누르는 중에 다른 손가락이 닿아도 이어진다.
	play = synthetic(false,-1,22000)
	press(play,24000)
	sound.last = ""
	sound.hear(play.tap(24600,2))
	sound.hear(play.tap(24650,2,true))
	check(sound.last=="" and sound.pull>=0,"다른 손가락은 꾹 소리를 끊지 않는다")
	press(play,25000,true)
	check(sound.last=="pop","처음 누른 손으로 떼면 성공")
	# 화면이 밀려도 앞서 놓친 탭이 새로 시작한 꾹을 끊지 않는다. 입력과 화면 갱신의 순서가 바뀌어도 같다.
	var hold_at := 0
	for screen_first in [true,false]:
		play = synthetic(false,9)
		var response: Array = play.notes.filter(func(n): return not n.demo)
		var first: Dictionary = response.front()
		hold_at = response[1].at
		check(response[1].kind=="down" and hold_at>first.at+Round.WINDOW,"합성 패턴에서 탭 판정 뒤 꾹 시작")
		check(first.kind=="tap" and heard(first.at+Round.WINDOW)=="","탭 판정이 끝나기 직전")
		if screen_first:
			check(heard(hold_at)=="miss","밀린 실패음")
		press(play,hold_at)
		check(sound.last=="hit" and play.active>=0 and sound.pull>=0,"앞 박을 놓쳐도 꾹 소리가 이어진다")
		check(heard(hold_at)=="" and sound.pull>=0,"같은 시각에 다시 불러도 조용하다")
	sound.hear(play.cancel(hold_at+50,2))
	check(sound.pull>=0,"다른 손가락의 취소는 무시한다")
	sound.hear(play.cancel(hold_at+100,1))
	check(sound.pull<0 and play.active<0,"터치가 취소되면 꾹 소리도 멈춘다")
	# 저절로 떨어진 뒤에 기기의 취소가 와도 성공은 그대로다.
	for late in [false,true]:
		play = synthetic(false,5)
		press(play,24000)
		sound.hear(play.cancel(25181 if late else 25180,1))
		check(sound.pull<0 and play.notes[-1].hit==(25180 if late else -1),"취소와 저절로 떼기 구분")
	play = synthetic(true)
	check(play.advance(12000).size()>2 and heard(12001)=="","자동 보기도 지난 소리를 다시 내지 않는다")
	play.rewind(6000)
	check(heard(7999)=="" and heard(8000)=="hit","되감으면 그 자리부터 다시 들린다")
	sound.ending("win")
	fresh(Catalog.Track.OFFICE,PATTERN)
	check(not sound.jingle.playing,"새 방송을 열면 결과 음악이 멈춘다")
	play = synthetic(false,-1,22000)
	check(heard(24121)=="miss" and heard(25121)=="","꾹을 통째로 놓치면 한 번만")
	synthetic(true)
	check(heard(3999)=="" and heard(4000)=="hit","자동 보기는 제시각에 소리")
	sound.stop()
	check(not sound.music.playing and not sound.fx.playing and sound.pull<0,"멈추면 모두 조용해진다")
	await menu_test()
	# 재생하던 소리가 정리될 시간을 준다.
	for i in 20:
		await process_frame
	sound.free()
	await create_timer(0.3).timeout
	print("소리 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)

# 메뉴 음악은 방송을 바꿔도 끊기지 않고, 방송을 열거나 멈추면 함께 멈춘다.
func menu_test() -> void:
	sound.ending("win")
	sound.menu(0)
	check(sound.lobby.playing and not sound.jingle.playing,"메뉴에 오면 결과 음악 대신 메뉴 음악")
	check(sound.menu_ms(400)==0,"소리가 늦는 이어폰에서도 첫 박부터 시작한다")
	var sizes := []
	for i in 6:
		var part: AudioStreamWAV = sound.lobby.stream.get_sync_stream(i)
		sizes.append(part.get_length())
		check(part.loop_mode==AudioStreamWAV.LOOP_FORWARD and part.loop_end==part.mix_rate*32,"메뉴 음악 되풀이 구간 %d"%i)
	check(sizes.all(func(n): return absf(n-32)<0.001),"반주와 멜로디의 길이가 같다")
	await create_timer(0.4).timeout
	var before: int = sound.menu_ms()
	check(before>100 and before<900,"메뉴 시계가 음악을 따라간다 %d"%before)
	sound.menu(3)
	await create_timer(0.4).timeout
	var after: int = sound.menu_ms()
	check(after-before>250 and after-before<900,"방송을 바꿔도 음악이 이어진다 %d"%(after-before))
	check(sound.lobby.stream.get_sync_stream_volume(4)>-0.5 and sound.lobby.stream.get_sync_stream_volume(1)<-50,"멜로디 악기만 바뀐다")
	var backward := false
	for i in 30:
		var last: int = sound.menu_ms()
		await process_frame
		backward = backward or posmod(sound.menu_ms()-last,32000)>16000
	check(not backward,"메뉴 시계가 뒤로 가지 않는다")
	sound.lobby.play(31.8)
	sound.menu_ms()
	await create_timer(0.5).timeout
	check(sound.lobby.playing and sound.menu_ms()<1200,"한 바퀴를 돌면 처음부터 이어진다 %d"%sound.menu_ms())
	check(sound.menu_ms(1500)>30000,"두 바퀴째에는 늦는 만큼 앞 바퀴의 끝이 들린다")
	sound.menu(-1)
	await create_timer(0.4).timeout
	var on := range(1,7).filter(func(i): return sound.lobby.stream.get_sync_stream_volume(i)>-0.5)
	var spoon: AudioStreamWAV = sound.lobby.stream.get_sync_stream(6)
	check(on==[6] and spoon.loop_end==spoon.mix_rate*2,"타이틀에서는 2초마다 되풀이하는 숟가락 소리만 얹는다")
	sound.setup(2)
	check(not sound.lobby.playing and sound.menu_ms()==0,"방송을 열면 메뉴 음악이 멈춘다")
	sound.menu(2)
	sound.metronome()
	check(not sound.lobby.playing,"박자를 맞출 때는 메뉴 음악이 없다")
	sound.menu(2)
	sound.stop()
	check(not sound.lobby.playing,"멈추면 메뉴 음악도 조용해진다")
