extends SceneTree

# 모든 방송의 목숨을 검사한다: 깎이고 돌아오는 규칙, 다 됐을 때의 흐름, 목숨이 없는 판.
const Round = preload("res://game/round.gd")
const Records = preload("res://game/records.gd")
var checks := 0
var failed := 0
var game

func _initialize():
	create_timer(40).timeout.connect(func():
		printerr("실패  40초 안에 끝나지 않음")
		quit(1))
	run.call_deferred()

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",title)

func answers(play) -> Array:
	return play.notes.filter(func(n): return not n.demo)

# 아무것도 누르지 않고 화면처럼 시간을 보낸다.
func idle(until: int) -> void:
	for ms in range(0,until,50):
		if game.mode!="play" or game.play.fell_at>=0:
			return
		game.update_play(ms)

func close() -> void:
	game.play_hud.down_until = 0
	game.tick()

func rules():
	var show: Dictionary = game.shows[0]
	var play := Round.new(show,false,-1,false,true)
	var late := answers(play)
	var first: int = late[0].at+late[0].window_ms+1
	check(play.result(first-1).lives==5 and play.result(first).lives==4,"놓침이 정해지는 순간 하나 줄어듦")
	var second: int = late[1].at+late[1].window_ms+1
	check(play.result(second-1).lives==4 and play.result(second).lives==3,"첫 구간도 한 박마다 차감")
	check(play.result(play.ending_ms).lives==0,"계속 놓치면 모두 잃음")
	# 두 목숨을 잃고도 연속 15타를 치기 전까지는 돌아오지 않는다.
	for i in range(2,late.size()):
		play.tap(late[i].at,1,late[i].kind=="up")
	check(play.result(late[15].at).lives==3,"14콤보까지 회복 없음")
	var fever := play.result(late[16].at)
	check(fever.combo==15 and fever.lives==4 and fever.healed==late[16].at,"피버 진입에 하나 회복")
	check(play.result(late[26].at).lives==4 and play.result(play.ending_ms).lives==4,"슈퍼 피버와 연속 성공은 추가 회복 없음")
	play.hearts = true
	var resume_at := play.resume_at(late[16].at)
	play.pause_at(resume_at,late[16].at)
	check(play.result(resume_at).lives==4,"멈추기 직전 목숨을 유지")
	for n in late:
		if n.at>=resume_at and n.at<=late[16].at:
			play.tap(n.at,1)
	check(play.result(late[16].at).lives==4,"되감은 피버는 두 번 지급하지 않음")
	var replay := Round.new(show,false,-1,false,true)
	replay.hearts = true
	var safe := replay.resume_at(first)
	replay.pause_at(safe,first)
	check(replay.result(safe).lives==4,"멈추고 다시 시작해도 잃은 목숨 유지")
	for n in late:
		replay.tap(n.at,1)
	check(replay.result(late[14].at).lives==5 and replay.result().lives==5,"다시 쳐서 새 피버를 얻으면 최대 다섯")
	var full := Round.new(show,false,-1,false,true)
	full.hearts = true
	var taps := answers(full)
	for i in 20:
		full.tap(taps[i].at,1)
	var lost: int = taps[20].at+taps[20].window_ms+1
	check(full.result(lost).lives==4,"가득 찬 채 피버 후 한 번 놓침")
	var restart := full.resume_at(lost)
	full.pause_at(restart,lost)
	check(full.result(restart).lives==4,"가득 찬 채 지나간 피버를 나중에 지급하지 않음")
	var again := Round.new(show,false,-1,false,true)
	for i in range(2,35):
		if i!=19:
			again.tap(late[i].at,1)
	check(again.result(late[33].at).lives==3 and again.result(late[34].at).lives==4,"끊긴 뒤 다시 피버에 들어가면 하나 회복")
	var failed_run := Round.new(show,false,-1,false,true)
	for n in late.slice(5):
		failed_run.tap(n.at,1)
	check(failed_run.result().combo>=15 and failed_run.result().lives==0,"목숨이 0이면 피버로 살아나지 않음")
	# 처음부터 놓친 꾹은 떼는 박에서 한 번 더 깎지 않는다.
	var hold := Round.new(game.shows[2],false,-1,false,true)
	var down: Dictionary = answers(hold).filter(func(n): return n.kind=="down" and n.at>=hold.bar_times[1])[0]
	var up: Dictionary = hold.notes[hold.notes.find(down)+1]
	for n in answers(hold):
		if n!=down and n!=up:
			hold.tap(n.at,1,n.kind=="up")
	var low := 5
	for ms in range(down.at,hold.ending_ms,20):
		low = mini(low,hold.result(ms).lives)
	check(low==4,"놓친 꾹은 목숨 하나")
	# 일찍 놓는 순간에 확정하고 원래 끝나는 박에는 한 번 더 깎지 않는다.
	hold = Round.new(game.shows[2],false,-1,false,true)
	for n in answers(hold):
		if n.at<up.at:
			hold.tap(n.at,1,n.kind=="up")
	var at: int = up.at-up.window_ms-100
	var release: Dictionary = hold.tap(at,1,true).back()
	check(release.why=="early" and hold.result(at-1).lives==5 and hold.result(at).lives==4 and hold.result(at).combo==0,"조기 떼기 즉시 차감")
	check(hold.advance(up.at+up.window_ms+1).is_empty() and hold.result(up.at+up.window_ms+1).lives==4,"조기 떼기 중복 차감 없음")
	var mash := Round.new(show,false,-1,false,true)
	mash.tap(late[0].at,1)
	for gap in [220,300,350]:
		at = late[0].at+gap
		check(mash.tap(at,1).is_empty() and mash.result(at).lives==5 and mash.result(at).combo==1,"빈 박의 연타는 목숨과 콤보 유지")
	var cherry := Round.new(show,false,-1,true,true)
	at = cherry.notes[0].at
	check(cherry.tap(at,1,false,"right").back().why=="wrong" and cherry.result(at).lives==4,"반대 손짓에 즉시 차감")
	check(cherry.tap(at+1,1,false,"left").is_empty() and cherry.advance(at+121).is_empty() and cherry.result(at+121).lives==4,"같은 동작을 다시 판정하지 않음")
	cherry.rewind(0)
	check(cherry.tap(at,1,false,"left").back().what=="hit" and cherry.result(at).lives==5,"되감으면 오답도 지워짐")
	var rush := Round.new({"patterns":"01234"},false,-1,false,true)
	var last: int = rush.notes[4].at+Round.WINDOW+1
	check(rush.advance(last).size()==5 and rush.result(last-1).lives==1 and rush.result(last).lives==0,"한 프레임에 처리한 다섯 번의 놓침")

	var finish := Round.new({"patterns":"012345"},false,-1,false,true)
	finish.hearts = true
	var events := finish.tap(finish.notes[5].at,1)
	check(events.size()==5 and events.all(func(ev): return ev.what=="miss") and finish.result().hits==0,"다섯 번째 놓침을 처리한 입력은 다음 박으로 넘어가지 않음")

func immediate():
	game.home(0)
	game.cherry_view.open()
	game.begin(false)
	var play: Round = game.play
	for i in 5:
		var note := play.notes[i]
		game.play_hud.press(note.at,1,false,"tap")
		check(game.hud.hearts.lives==4-i and play.result(note.at).lives==4-i,"손짓 오답 즉시 하트 표시 %d"%i)
		if i<4:
			check(game.sound.last=="miss","틀린 손짓에 바로 실패음")
			game.update_play(note.at+note.window_ms+1)
			check(game.hud.hearts.lives==4-i,"손짓 시간 초과로 또 깎이지 않음")
	check(play.fell_at==play.notes[4].at and game.hud.has("down"),"마지막 오답을 입력한 시각에 종영")
	close()

# 방송마다 열고, 아무것도 안 치면 도중에 끝나는지 본다.
func everywhere():
	var ways := {
		"푸딩":func(): game.home(0); game.begin(false),
		"직장인":func(): game.home(1); game.begin(false),
		"찹쌀떡":func(): game.home(2); game.begin(false),
		"펭귄":func(): game.home(3); game.begin(false),
		"김밥":func(): game.home(4); game.begin(false),
		"리믹스":func(): game.start_remix(false),
		"음향실":func(): game.start_studio(false,0),
		"자막실":func(): game.start_studio(false,1),
		"컷인실":func(): game.start_studio(false,2),
		"편집실":func(): game.start_studio(false,3),
		"카메라실":func(): game.start_studio(false,4),
		"제작실 리믹스":func(): game.start_studio(false,5),
		"체리 특집":func(): game.home(0); game.cherry_view.open(); game.begin(false),
		"하드":func(): game.home(0); game.editions.open(); game.editions.choose_hard(1); game.editions.go(),
		"응원전":func(): game.home(0); game.editions.select(0); game.editions.go(),
		"통역실":func(): game.home(0); game.editions.select(1); game.editions.go(),
		"보스전":func(): game.home(0); game.editions.select(2); game.editions.go()}
	for name in ways:
		game.records.data.set_value("tickets","count",5)
		ways[name].call()
		if game.hud.has("skip_lessons"):
			game.hud.skip_lessons.pressed.emit()
		check(game.mode=="play" and game.play.hearts and game.hud.hearts.lives==5,name+" 하트 다섯 개로 시작")
		idle(game.play.ending_ms)
		check(game.play.fell_at>0 and game.play.fell_at<game.play.ending_ms and game.hud.has("down") and game.hud.hearts.lives==0,name+" 목숨이 다 되면 멈춤")
		check(not game.sound.music.playing and not game.hud.pause.visible,name+" 음악과 멈춤 단추")
		var at: int = game.play.fell_at
		check(game.play.tap(at+100,1).is_empty() and game.play.advance(at+5000).is_empty(),name+" 끝난 뒤 입력은 세지 않음")
		game.pause()
		game.refresh_ui()
		check(game.mode=="play" and game.play.fell_at==at and game.hud.has("down"),name+" 멈추거나 화면이 바뀌어도 되살아나지 않음")
		close()
		check(game.mode!="play",name+" 결과로 이어짐")
		game.play.hearts = false
	game.editions.active = false

func results():
	game.home(0)
	game.begin(false)
	idle(game.play.ending_ms)
	var group: int = game.play.group_of(game.play.fell_at)
	close()
	check(game.mode=="result" and game.flopped() and game.sound.last!="","끝난 판도 결과 화면")
	check(game.play.practice_target()<=group,"치지 못한 구간은 연습으로 권하지 않음")
	check(game.next_goal()=="NG로 컷됐어요. 다시 찍어 봐요!","까닭을 한 줄로 알림")
	check(not game.sponsor.due(),"끝난 판 뒤에는 광고 없음")
	game.result_view.retry()
	check(game.mode=="play" and game.play.fell_at<0 and game.hud.hearts.lives==5,"다시 도전하면 다섯 개로")
	# 반을 넘긴 뒤 끝나도 그때까지의 시청률은 남는다.
	game.records.data.clear()
	game.home(0)
	game.begin(false)
	var list := answers(game.play)
	for i in roundi(list.size()*0.6):
		game.press(list[i].at,1,list[i].kind=="up")
	idle(game.play.ending_ms)
	check(game.play.fell_at>0,"앞의 60%만 맞히면 뒤에서 끝남")
	close()
	check(game.records.best(0)>=50 and game.records.unlocked(1),"끝나기 전에 얻은 시청률로 다음 방송이 열림")
	# 마지막 박까지 왔으면 목숨이 비어도 방송을 마친다.
	game.home(0)
	game.begin(false)
	game.update_play(game.play.ending_ms)
	check(game.play.fell_at<0,"결말에 닿으면 끝까지 방송")

func series():
	for i in 5:
		game.records.data.set_value(str(i),"rating",75)
	game.home(0)
	game.series = true
	game.begin(false)
	idle(game.play.ending_ms)
	close()
	check(game.mode=="play" and game.channel==1 and game.play.fell_at<0 and game.hud.hearts.lives==5,"5편 이어서는 다음 편을 새 목숨으로")
	game.series = false

func without():
	game.records.data.set_value("5","rating",75)
	game.home(0)
	game.begin(true)
	check(not game.play.hearts and not game.hud.has("hearts"),"자동 보기에는 목숨 없음")
	game.practice(3)
	game.resume()
	check(not game.play.hearts and not game.hud.has("hearts"),"연습에는 목숨 없음")
	game.start_encore()
	check(not game.play.hearts and not game.hud.has("hearts") and game.effects.encore_lives==3,"앙코르는 제 목숨 셋")

func run():
	var file := "user://lives-test-%d.cfg"%OS.get_process_id()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(file)
	game.motion_file = file+".motion"
	root.add_child(game)
	game.set_process(false)
	for i in 13:
		game.records.data.set_value(str(i),"rating",75)
	rules()
	immediate()
	everywhere()
	game.records.data.set_value("tickets","count",5)
	results()
	series()
	without()
	game.sound.stop()
	game.free()
	await create_timer(0.4).timeout
	for path in [file,file+".motion"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("목숨 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
