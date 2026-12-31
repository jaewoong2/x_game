extends SceneTree

# 맞힘, 놓침, 헛침, 꾹 누르기가 알맞은 소리를 한 번씩만 내는지 확인한다.
const Round = preload("res://game/round.gd")
const Sound = preload("res://game/sound.gd")
var shows = JSON.parse_string(FileAccess.get_file_as_string("res://game/shows.json"))
var sound
var checks := 0
var failed := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

var playing

func fresh(channel: int, watch := false, practice := -1, from := -1):
	playing = Round.new(shows[channel],watch,practice)
	var start: int = playing.start if from<0 else from
	playing.rewind(start)
	sound.setup(channel)
	sound.start(start)
	sound.last = ""
	return playing

func press(play, ms: int, up := false):
	sound.hear(play.tap(ms,1,up))

func heard(ms: int) -> String:
	sound.last = ""
	sound.hear(playing.advance(ms))
	return sound.last

func run():
	sound = Sound.new()
	root.add_child(sound)
	for i in 5:
		var play = fresh(i)
		check(sound.tunes[i].size()==play.total and sound.tune==sound.tunes[i],"%d번 방송의 멜로디 음 수"%(i+1))
		check(sound.tunes[i].all(func(n): return absf(n)<=12),"멜로디가 한 옥타브 안에 있다")
		check(absf(sound.music.stream.get_length()-60)<0.1 and sound.hit_sound.get_length()<0.35,"%d번 음악과 타격음 길이"%(i+1))
	# 연습은 전체 멜로디에서 그 구간의 음을 가져온다.
	var full = fresh(4)
	var skip := 0
	for bar in 5:
		skip += full.patterns[bar].length()
	check(fresh(4,false,5).notes[-1].order==skip+full.patterns[5].length()-1 and playing.notes[0].order==skip,"연습 구간의 멜로디")
	# 떡메치기 첫 응답은 4초와 5초, 꾹 누르기는 24~25초다.
	var play = fresh(2)
	press(play,4010)
	check(sound.last=="shine" or sound.last=="hit","맞히면 타격음")
	check(heard(4125)=="","맞힌 박에는 실패음이 없다")
	press(play,4500)
	check(sound.last=="oops","쉬는 박에 누르면 헛친 소리")
	check(heard(5120)=="" and heard(5121)=="miss" and heard(5140)=="","놓친 박은 판정이 끝난 뒤 한 번만")
	play = fresh(2,false,-1,22000)
	press(play,24000)
	check(sound.pull>=0,"누르는 동안 늘어나는 소리")
	press(play,25000,true)
	check(sound.last=="pop" and sound.pull<0,"제때 떼면 톡")
	play = fresh(2,false,-1,22000)
	press(play,24000)
	press(play,24500,true)
	check(sound.last=="miss" and sound.pull<0,"일찍 떼면 실패음")
	check(heard(25130)=="","일찍 뗀 뒤 다시 울리지 않는다")
	play = fresh(2,false,-1,22000)
	press(play,24000)
	check(heard(25121)=="miss" and sound.pull<0,"너무 오래 누르면 실패음")
	# 늦게 뗀 터치와 화면 갱신이 겹쳐도 한 번만 울린다.
	play = fresh(2,false,-1,22000)
	press(play,24000)
	check(heard(25119)=="","판정이 끝나기 전에는 조용하다")
	press(play,25121,true)
	check(sound.last=="miss" and heard(25125)=="" and heard(25140)=="","늦게 떼도 실패음은 한 번만")
	# 누르는 중에 다른 손가락이 닿아도 이어진다.
	play = fresh(2,false,-1,22000)
	press(play,24000)
	sound.last = ""
	sound.hear(play.tap(24600,2))
	sound.hear(play.tap(24650,2,true))
	check(sound.last=="" and sound.pull>=0,"다른 손가락은 꾹 소리를 끊지 않는다")
	press(play,25000,true)
	check(sound.last=="pop","처음 누른 손으로 떼면 성공")
	# 화면이 밀려도 앞서 놓친 탭이 새로 시작한 꾹을 끊지 않는다. 입력과 화면 갱신의 순서가 바뀌어도 같다.
	for screen_first in [true,false]:
		play = fresh(2,false,9)
		check(heard(40620)=="","탭 판정이 끝나기 직전")
		if screen_first:
			check(heard(41000)=="miss","밀린 실패음")
		press(play,41000)
		check(sound.last=="hit" and play.active>=0 and sound.pull>=0,"앞 박을 놓쳐도 꾹 소리가 이어진다")
		check(heard(41000)=="" and sound.pull>=0,"같은 시각에 다시 불러도 조용하다")
	sound.hear(play.cancel(41050,2))
	check(sound.pull>=0,"다른 손가락의 취소는 무시한다")
	sound.hear(play.cancel(41100,1))
	check(sound.pull<0 and play.active<0,"터치가 취소되면 꾹 소리도 멈춘다")
	# 시간 초과와 기기의 취소가 겹쳐도 순서와 상관없이 시간 초과다.
	for late in [false,true]:
		play = fresh(2,false,5)
		press(play,24000)
		sound.hear(play.cancel(25121 if late else 25120,1))
		check(sound.pull<0 and play.notes[-1].get("release_miss","")==("late" if late else ""),"취소와 시간 초과 구분")
	play = fresh(2,true)
	check(play.advance(12000).size()>2 and heard(12001)=="","자동 보기도 지난 소리를 다시 내지 않는다")
	play.rewind(6000)
	check(heard(7999)=="" and heard(8000)=="hit","되감으면 그 자리부터 다시 들린다")
	sound.ending("win")
	fresh(1)
	check(not sound.jingle.playing,"새 방송을 열면 결과 음악이 멈춘다")
	play = fresh(2,false,-1,22000)
	check(heard(24121)=="miss" and heard(25121)=="","꾹을 통째로 놓치면 한 번만")
	fresh(2,true)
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
func menu_test():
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
