extends SceneTree

const Records = preload("res://game/records.gd")
const Backup = preload("res://game/backup.gd")
const Round = preload("res://game/round.gd")
const Difficulty = preload("res://game/difficulty.gd")
var game: BroadcastGame
var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("실패  ",label)

func _initialize() -> void:
	run.call_deferred()

func complete(skip_act := -1) -> void:
	for n in game.play.notes:
		if n.demo or (skip_act>=0 and game.editions.act_at(n.at)==skip_act):
			continue
		game.play.tap(n.at,1,n.kind=="up")
	game.update_play(game.play.ending_ms)
	game.finish()

# 배지에서 고른 난이도가 홈, 별, 방송 시작까지 이어지는지 본다.
func picks() -> void:
	var view := game.editions
	game.records.data.set_value("edition_0","hard108",55)
	game.home(0)
	game.hud.difficulty.pressed.emit()
	game.hud.edition_types[1].pressed.emit()
	game.hud.rates[2].pressed.emit()
	game.go_back()
	check(game.mode=="home" and game.hud.level.label.ends_with("하드 ×1.08"),"홈 배지에 고른 난이도")
	check(game.hud.level.get_rect().end.x<=game.dial.position.x+8,"긴 배지도 다이얼과 겹치지 않음")
	check(game.hud.goals.stars==1 and game.hud.goals.crownless,"별은 하드 기록")
	game.home(1)
	check(not view.challenge(),"다른 방송은 따로 고른다")
	game.home(0)
	check(view.hard and view.speed==2,"돌아오면 고른 난이도 유지")
	game.session.relay = true
	game.home(0)
	view.go()
	check(game.coop_mode and not view.active,"2인 교대는 본방으로")
	game.home(0)
	view.open()
	check(not game.hud.has("rates"),"2인 교대에서는 빠르기를 숨김")
	game.hud.edition_types[1].pressed.emit()
	check(not view.hard and game.hud.level_tip.text==view.fixed(),"2인 교대에서 하드를 못 고르는 까닭")
	game.session.relay = false
	game.home(0)
	view.go()
	check(view.active and view.hard and is_equal_approx(game.encore_speed,1.08),"방송 시작이 고른 난이도로 시작")
	game.pause()
	view.close()
	check(game.mode=="home" and game.encore_speed==1.0,"멈춘 뒤 홈으로")
	view.open()
	game.hud.edition_types[2].pressed.emit()
	game.go_back()
	check(game.hud.level.label.ends_with("프로 PD") and game.hud.goals.stars==0,"프로 별은 프로 기록")
	view.open()
	game.hud.edition_types[0].pressed.emit()
	game.hud.rates[1].pressed.emit()
	view.close()

func run() -> void:
	var path := "user://edition-test-%d.cfg"%OS.get_process_id()
	game = preload("res://main.tscn").instantiate()
	game.records = Records.new(path)
	game.motion_file = path+".motion"
	root.add_child(game)
	game.set_process(false)
	var view := game.editions
	game.home(0)
	# 홈에서 숨긴 상태와 무관하게 성적이 없는 채널의 잠금 자체를 검증한다.
	view.open()
	check(game.mode=="editions" and game.hud.rates[2].disabled,"처음에는 기본과 느린 속도")
	view.choose_hard(1)
	check(not view.hard,"하드 잠금")
	for i in 3:
		view.select(i)
		view.start()
		check(game.mode=="editions" and game.hud.launch.disabled,"해금 전 특집 %d"%i)
	view.select(-1)
	view.choose_speed(0)
	view.start()
	check(is_equal_approx(game.sound.music.pitch_scale,0.92),"느린 속도")
	complete()
	check(view.max_speed()==1 and game.records.best(0)==0,"느린 속도 기록 분리")
	view.configure()
	view.choose_speed(1)
	check(not view.challenge(),"일반의 기본 빠르기는 본방")
	view.go()
	game.hud.skip_lessons.pressed.emit()
	check(game.mode=="play" and not view.active,"본방으로 시작")
	complete()
	check(game.mode=="result" and game.records.best(0)==100 and view.max_speed()==2 and view.hard_open(),"본방 완주로 별과 하드, 가속")
	check(view.glow==0,"새로 열리면 배지를 반짝인다")
	game.home(0)
	check(view.glow==-1,"반짝임은 한 번")
	view.open()
	for i in [2,3,4]:
		view.configure()
		view.choose_speed(i)
		view.start()
		check(is_equal_approx(game.encore_speed,view.RATES[i]/100.0) and is_equal_approx(game.sound.music.pitch_scale,game.encore_speed),"배속과 시계 %d"%i)
		check(is_equal_approx(game.count_interval(),game.play.beat_ms/game.encore_speed),"카운트 %d"%i)
		game.pause()
		game.resume()
		check(is_equal_approx(game.sound.music.pitch_scale,game.encore_speed),"재개 %d"%i)
		complete()
		check(view.max_speed()==mini(4,i+1),"속도 해금 %d"%i)
	check(Records.new(path).edition_best("0","live124")==100,"재실행 기록")
	game.hud.back.pressed.emit()
	check(game.mode=="home" and game.picked()==0,"배속 결과에서 방송 선택으로 복귀")
	game.records.data.set_value("tickets","count",5)
	picks()
	for i in 11:
		game.records.data.set_value(str(i),"rating",80)
	for i in 13:
		game.records.data.set_value("tickets","count",5)
		# 번외편은 2인 교대와 프로 PD를 켜 두어도 혼자 기본 판정으로 한다.
		game.session.relay = i>=10
		game.session.tier = Difficulty.Tier.PRO if i>=10 else Difficulty.Tier.NORMAL
		game.home(i if i<10 else 0)
		if i>=10:
			game.hud.extras.pressed.emit()
			check(view.listing and not game.hud.extras[i-10].disabled,"번외편 목록 %d"%i)
			game.hud.extras[i-10].pressed.emit()
		else:
			game.hud.difficulty.pressed.emit()
		var count := 0 if i>=10 else Round.new(game.show_data(),false,-1,false,true).total
		for h in ([0,1] if i>=10 else [1]):
			view.choose_hard(h)
			view.start()
			var label := "%s %d"%[view.key(),h]
			check(game.mode=="play" and not game.coop_mode and game.play.exact_ms==55,label+" 혼자 도전")
			check(absi(roundi(game.sound.music.stream.get_length()*1000)-game.play.end)<=2,label+" 길이")
			check(game.sound.tune.size()==game.play.total,label+" 음높이 수")
			check(game.play.total>count,label+" 하드 타수")
			check(game.play.continuous and game.play.total==game.play.notes.size(),label+" 첫 박부터 입력")
			check(game.play.notes.all(func(n): return not n.demo and game.play.is_responding(n.at) and n in game.play.frame_at(n.at).phrase),label+" 마지막 엇박까지 직접 입력")
			if game.play.is_remix:
				check(game.play.notes.all(func(n): return n.ch==game.play.channel_of(n.at)),label+" 도구와 채널이 바뀌어도 무대와 타격음 일치")
			count = game.play.total
			if i==12:
				check(game.play.end==97500 and game.play.patterns.size()==28,"보스 3막 길이")
			for n in game.play.notes:
				game.update_play(n.at)
				game.stage.queue_redraw()
			view.start()
			complete()
			check(game.mode=="editions" and view.result.rating==100 and view.result.won,label+" 만점")
			check(view.best(view.slot())==100,label+" 저장")
			view.configure()
		if i==12:
			view.start()
			game.play.hearts = false   # 2막 전체를 생략해도 3막 집계까지 검사한다.
			complete(1)
			check(not view.result.won and view.result.acts==[100,0,100],"2막 실패")
		view.close()
		check(game.mode==("editions" if i>=10 else "home"),"번외편은 목록으로, 나머지는 홈으로")
		if i>=10:
			game.go_back()
			check(game.mode=="home" and game.coop_mode and game.session.is_pro(),"기존 설정 복귀")
		check(game.encore_speed==1.0 and not view.active,"빠르기 복귀")
	check(game.records.best(0)==80,"도전 후 본방 유지")
	var transfer := Backup.encode(game.records)
	var loaded := Records.new(path+".empty")
	check(Backup.merge(loaded,transfer) and loaded.edition_best("boss","hard100_win")==1 and loaded.edition_best("0","live124")==100,"도전과 보스 승리 복원")
	var bad = JSON.parse_string(transfer)
	bad.editions.boss.hard100 = 120
	check(not Backup.merge(loaded,JSON.stringify(bad)),"잘못된 도전 점수 차단")
	game.home(1)
	view.open()
	game.records.data.set_value("1","rating",55)
	game.records.data.erase_section("edition_1")
	for i in 3:
		game.records.record_edition("1","live100",55,false)
		check(view.hard_open()==(i==2),"세 번 완주로 하드 열기 %d"%i)
	for i in 3:
		game.records.record_edition("1","hard108",52,false)
		check(view.max_speed()==(3 if i==2 else 2),"세 번 완주로 다음 속도 열기 %d"%i)
	game.sound.stop()
	game.free()
	await create_timer(0.7).timeout
	for file in [path,path+".motion"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("추가 편성 검사 %d개 중 %d개 실패"%[checks,failed])
	quit(1 if failed else 0)
