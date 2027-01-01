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
	var safe: int = play.bar_times[1]
	check(play.result(safe).lives==Round.LIVES,"첫 구간은 놓쳐도 그대로")
	var late: Array = answers(play).filter(func(n): return n.at>=safe)
	var first: int = late[0].at+late[0].window_ms+1
	check(play.result(first-1).lives==5 and play.result(first).lives==4,"놓침이 정해지는 순간 하나 줄어듦")
	check(play.result(first+Round.MERCY-1).lives==4,"이어진 실수는 봐줌")
	check(play.result(play.ending_ms).lives==0,"계속 놓치면 모두 잃음")
	# 하나 놓치고 나머지를 맞히면 두 번 만에 돌아온다.
	for i in range(1,late.size()):
		play.tap(late[i].at,1,late[i].kind=="up")
	check(play.result(late[1].at).lives==4 and play.result(late[2].at).lives==5,"두 번 맞히면 하나 회복")
	check(play.result(play.ending_ms).lives==5,"다섯을 넘지 않음")
	play.rewind(safe)
	check(play.result(safe).lives==5,"되감으면 그때의 목숨으로")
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
	# 누르기를 맞히고 너무 일찍 뗀 꾹은 콤보만 끊긴다.
	hold = Round.new(game.shows[2],false,-1,false,true)
	for n in answers(hold):
		if n.at<up.at:
			hold.tap(n.at,1,n.kind=="up")
	var release: Dictionary = hold.tap(up.at-up.window_ms-100,1,true).back()
	# 놓친 박의 콤보는 판정 범위 마지막 시각을 지난 뒤 확정된다.
	var settled := hold.result(up.at+up.window_ms+1)
	check(release.why=="early" and hold.result(up.at).lives==5 and settled.lives==5 and settled.combo==0,"일찍 뗀 꾹은 목숨을 깎지 않음")
	# 헛치기만 해도 줄어든다.
	var mash := Round.new(show,false,-1,false,true)
	for n in answers(mash):
		mash.tap(n.at,1,n.kind=="up")
	var at: int = mash.bar_times[1]
	while answers(mash).any(func(n): return absi(n.at-at)<=Round.NEAR):
		at += 10
	mash.penalties.append(at)
	check(mash.result(at-1).lives==5 and mash.result(at).lives==4,"쉬는 박에 헛치면 하나 줄어듦")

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
		"제작실 리믹스":func(): game.start_studio(false,3),
		"체리 특집":func(): game.home(0); game.cherry_view.open(); game.begin(false),
		"하드":func(): game.home(0); game.editions.open(); game.editions.choose_hard(1); game.editions.go(),
		"출근 체조":func(): game.home(0); game.editions.select(0); game.editions.go(),
		"통역실":func(): game.home(0); game.editions.select(1); game.editions.go(),
		"보스전":func(): game.home(0); game.editions.select(2); game.editions.go()}
	for name in ways:
		ways[name].call()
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
	check(game.next_goal()=="목숨이 다 됐어요. 조금 더!","까닭을 한 줄로 알림")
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
	for i in 11:
		game.records.data.set_value(str(i),"rating",75)
	rules()
	everywhere()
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
